local _, ns = ...
local L = ns.L

local ScreenMessages = {}
ns:RegisterModule(ScreenMessages)

-- Intent (oyuncu isteği, 2026-12-03): "Controller modu açıkken, Whisper ve blizzard whisperları
-- ayrıca party ve raid yazılarını ana ekranda büyükçe çıkartma özelliği. Nelerin çıkartılacağı
-- seçilebilsin, whisper ve blizzard whisperları default açık gelsin."
-- Kumandayla oynayan oyuncu ekrandan uzakta oturuyor ve chat'in küçük yazısını okuyamıyor. Gelen
-- fısıltılar (ve seçilirse grup yazıları) ekranın ortasında büyük, solup giden kartlar olarak da
-- gösteriliyor. Chat'e dokunulmuyor; mesaj chat'te de her zamanki gibi duruyor.
--
-- Ne zaman: Sadece oyunun kumanda arayüzü açıkken (ns.IsGamepadUI, Controller.lua). Kip oyun
-- içinde değişince (INPUT_DEVICE_INTERFACE_TRANSITION, kaynak: Blizzard_SharedXML/InputUtil.lua
-- ve InputDocumentation.lua, forever dalı) kartlar kalkıyor ve sohbet olayları bırakılıyor;
-- kumandaya dönünce yeniden dinleniyor.
--
-- Hangi olaylar (kaynak: Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua, forever):
-- CHAT_MSG_WHISPER, CHAT_MSG_BN_WHISPER, CHAT_MSG_PARTY(_LEADER), CHAT_MSG_RAID(_LEADER),
-- CHAT_MSG_INSTANCE_CHAT(_LEADER). Kendi gönderdiğimiz fısıltılar ayrı olaylarla geliyor
-- (..._WHISPER_INFORM); onları hiç dinlemiyoruz. Grup kanallarında kendi mesajımız da aynı olayla
-- geldiği için gönderen biz miyiz diye bakılıyor (IsOwnMessage).
-- CHAT_MSG_RAID_WARNING bilerek yok: oyun onu zaten ekranın ortasında büyük gösteriyor
-- (Blizzard_RaidWarning/RaidWarning.lua, RaidWarningFrameMixin:OnEvent); iki kez çıkmasın.
--
-- Gizli değerler: Bu olayların hepsi belgede "SecretInChatMessagingLockdown" işaretli; sohbet
-- kilidi sırasında (C_ChatInfo.InChatMessagingLockdown) yazı, gönderen adı, GUID ve Battle.net
-- numarası gizli değer olarak gelebiliyor. Gizli bir değerle karşılaştırma, birleştirme ya da
-- hesap yapılmıyor:
--   * Yazı ve ad doğrudan FontString:SetText'e veriliyor. SetText gizli değeri eklenti kodundan
--     da kabul ediyor (SimpleFontStringAPIDocumentation.lua: SecretArguments = "AllowedWhenTainted").
--     Ad ile yazı bu yüzden ayrı FontString'lerde; "Ad: yazı" diye birleştirilmiyor.
--   * Ambiguate, GetPlayerInfoByGUID ve C_ChatInfo.ReplaceIconAndGroupExpressions de gizli değeri
--     kabul ediyor ("AllowedWhenTainted"); dönüşleri yine sadece SetText'e gidiyor.
--   * GUID ya da Battle.net numarası gizliyse sınıf rengi aranmıyor, ad kanal renginde yazılıyor.
--     C_BattleNet.GetAccountInfoByID gizli değeri eklentiden kabul etmiyor ("AllowedWhenUntainted").
--   * Gönderen gizliyse kendi mesajımız mı bilinemiyor; mesaj gösteriliyor (bir takım arkadaşının
--     yazısını saklamaktansa kendi yazımızı bir kez görmek daha az zararlı).
--   * Kartın genişliği yazıya göre ölçülüyor; yazı gizliyse ölçüm de gizli dönüyor
--     (GetUnboundedStringWidth: SecretWhenAnchoringSecret). O zaman ölçüm kullanılmıyor, kart en
--     geniş haliyle çiziliyor. Satırlar ölçü okunmadan, birbirine bağlanarak diziliyor.
--   * Kart bırakılırken yazı ClearText ile siliniyor; Blizzard'ın kendi kodunun notu: gizli yazı
--     silinmeden bağlantılar temizlenirse bağlantılar gizli kalıyor (RaidWarning.lua, ResetString).
--
-- Neden kendi çerçevemiz: Blizzard'ın RaidWarningFrame'ine ya da UIErrorsFrame'ine mesaj eklemek
-- onların listelerine eklenti eliyle yazmak olurdu (Core.lua'daki "dokunma" kuralı) ve oyunun
-- baskın uyarılarıyla karışırdı. Kendi kartlarımız fareyi yakalamıyor, güvenli kod kullanmıyor;
-- savaşta da açılıp kapanabiliyor.
--
-- Görünüş: Her mesaj yuvarlak köşeli koyu bir kart. Üst satırda küçük yazıyla kanal ("Whisper",
-- "Party"...) ve gönderen (sınıf renginde), altında büyük yazıyla mesaj (kanalın chat rengi). En
-- yeni mesaj en üstte duruyor, eskiler aşağı kayıyor; en fazla dört kart. Kartlar kısa bir sürede
-- beliriyor, ayarlanan süre kadar duruyor ve bir saniyede soluyor.

local MAX_MESSAGES = 4
local MAX_LINES = 4
local FADE_IN = 0.15
local FADE_OUT = 1
local PADDING = 10
local ROW_GAP = 6
local HEADER_GAP = 3
local NAME_GAP = 6
local CORNER = 8
-- Kartın en büyük genişliği yazı boyuyla büyüyor (22 punto -> ~600 birim); ekranın %80'ini geçmiyor.
local MAX_WIDTH_PER_SIZE = 28
local MIN_WIDTH_PER_SIZE = 8
local MAX_SCREEN_SHARE = 0.8
local FILL_COLOR = { 0.03, 0.04, 0.06, 0.72 }
local BORDER_ALPHA = 0.55
local TAG_ALPHA = 0.85
-- Intent: Kartlar oyunun pencerelerinin altında ("MEDIUM"): onay kutuları (StaticPopup, "DIALOG")
-- ve açık pencereler kartlarla örtülmesin. Önizleme ayar panelinden ("HIGH") açıldığı için
-- önizleme kartları panelin üstünde ("DIALOG") çiziliyor; yoksa oyuncu onları göremezdi.
local NORMAL_STRATA = "MEDIUM"
local PREVIEW_STRATA = "DIALOG"

-- setting: hangi ayar açıksa gösterilir. chatType: ChatTypeInfo anahtarı (kanalın rengi).
-- groupExpressions: Blizzard grup ifadelerini sadece baskın kanalında açıyor
-- (ChatFrameUtil.CanChatGroupPerformExpressionExpansion).
local KINDS = {
	CHAT_MSG_WHISPER = { setting = "popupWhisper", chatType = "WHISPER", tag = "POPUP_TAG_WHISPER" },
	CHAT_MSG_BN_WHISPER = { setting = "popupBNWhisper", chatType = "BN_WHISPER", tag = "POPUP_TAG_BN_WHISPER", battleNet = true },
	CHAT_MSG_PARTY = { setting = "popupParty", chatType = "PARTY", tag = "POPUP_TAG_PARTY" },
	CHAT_MSG_PARTY_LEADER = { setting = "popupParty", chatType = "PARTY_LEADER", tag = "POPUP_TAG_PARTY_LEADER" },
	CHAT_MSG_RAID = { setting = "popupRaid", chatType = "RAID", tag = "POPUP_TAG_RAID", groupExpressions = true },
	CHAT_MSG_RAID_LEADER = { setting = "popupRaid", chatType = "RAID_LEADER", tag = "POPUP_TAG_RAID_LEADER", groupExpressions = true },
	CHAT_MSG_INSTANCE_CHAT = { setting = "popupInstance", chatType = "INSTANCE_CHAT", tag = "POPUP_TAG_INSTANCE" },
	CHAT_MSG_INSTANCE_CHAT_LEADER = { setting = "popupInstance", chatType = "INSTANCE_CHAT_LEADER", tag = "POPUP_TAG_INSTANCE_LEADER" },
}

-- Önizlemede gösterilen örnekler; ekranda en üstte fısıltı dursun diye sondan başa ekleniyor.
local PREVIEW_SAMPLES = {
	{ event = "CHAT_MSG_WHISPER", text = "POPUP_SAMPLE_WHISPER" },
	{ event = "CHAT_MSG_BN_WHISPER", text = "POPUP_SAMPLE_BN_WHISPER" },
	{ event = "CHAT_MSG_PARTY", text = "POPUP_SAMPLE_PARTY" },
	{ event = "CHAT_MSG_RAID", text = "POPUP_SAMPLE_RAID" },
	{ event = "CHAT_MSG_INSTANCE_CHAT", text = "POPUP_SAMPLE_INSTANCE" },
}

local function IsReadable(value)
	return not (issecretvalue and issecretvalue(value))
end

-------------------------------------------------------------------------------
-- Kumanda kipi
-------------------------------------------------------------------------------

-- Intent: Kip değiştiğinde olayın getirdiği yeni kip kullanılıyor; oyunun "şu anki kip" sorusunun
-- olay sırasında çoktan yeni değeri verdiğini kaynaktan kesinleştiremedik. Olay hiç gelmediyse
-- (girişten beri kip değişmedi) oyunun kendi sorusuna bakılıyor.
local transitionGamepad

local function IsGamepadMode()
	if transitionGamepad ~= nil then
		return transitionGamepad
	end
	return ns.IsGamepadUI()
end

local function IsWanted()
	return ns.active and ns.db.popupMessages and IsGamepadMode()
end

-------------------------------------------------------------------------------
-- Kartlar
-------------------------------------------------------------------------------

local holder = CreateFrame("Frame", nil, UIParent)
holder:SetSize(1, 1)
holder:SetFrameStrata(NORMAL_STRATA)
holder:EnableMouse(false)
holder:Hide()

local rows = {} -- ekrandaki kartlar, en yeni başta
local pool = {}

local function HeaderSize(size)
	return math.max(11, math.floor(size * 0.6 + 0.5))
end

-- Intent: Mesajlar chat yazı tipiyle yazılıyor (ChatFontNormal); oyuncunun dilinin harfleri
-- chat'te nasıl görünüyorsa kartta da öyle görünsün.
local function GetFontFile()
	local file = ChatFontNormal and ChatFontNormal:GetFont()
	return file or STANDARD_TEXT_FONT
end

local function CreateRow()
	local row = CreateFrame("Frame", nil, holder)
	row:EnableMouse(false)
	row.fill = ns.CreateBox(row, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	row.border = ns.CreateBox(row, ns.MEDIA_PATH .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(row.fill, row, CORNER)
	ns.LayoutBox(row.border, row, CORNER)
	ns.SetPiecesColor(row.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], FILL_COLOR[4])
	row.text = row:CreateFontString(nil, "OVERLAY")
	row.tag = row:CreateFontString(nil, "OVERLAY")
	row.name = row:CreateFontString(nil, "OVERLAY")
	for _, fontString in ipairs({ row.text, row.tag, row.name }) do
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(1, -1)
		fontString:SetJustifyH("LEFT")
	end
	row.text:SetJustifyV("TOP")
	row.text:SetWordWrap(true)
	-- Boşluksuz uzun bir yazı (adres gibi) kartın dışına taşmasın, kırılsın.
	if row.text.SetNonSpaceWrap then
		row.text:SetNonSpaceWrap(true)
	end
	row.tag:SetWordWrap(false)
	row.name:SetWordWrap(false)
	row:Hide()
	return row
end

-- Intent: Kartın bütün parçaları mesaj yazısına bağlı: üst satır (kanal ve ad) yazının üstünde,
-- kart çerçevesi yazının çevresinde. Satırlar da birbirine yazılarıyla bağlanıyor. Böylece hiçbir
-- yükseklik okunmuyor; yazı gizli değer olsa da oyun kartı kendisi yerleştiriyor.
local function Style(row)
	local size = ns.db.popupFontSize
	local headerSize = HeaderSize(size)
	local file = GetFontFile()
	row.text:SetFont(file, size, "")
	row.tag:SetFont(file, headerSize, "")
	row.name:SetFont(file, headerSize, "")
	if row.text.SetMaxLines then
		row.text:SetMaxLines(MAX_LINES)
	end
	row.tag:ClearAllPoints()
	row.tag:SetPoint("BOTTOMLEFT", row.text, "TOPLEFT", 0, HEADER_GAP)
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", row.tag, "RIGHT", NAME_GAP, 0)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", row.text, "TOPLEFT", -PADDING, PADDING + headerSize + HEADER_GAP)
	row:SetPoint("BOTTOMRIGHT", row.text, "BOTTOMRIGHT", PADDING, -PADDING)
	row.size = size
end

local function ClearFontString(fontString)
	if fontString.ClearText then
		fontString:ClearText()
	else
		fontString:SetText("")
	end
end

local function Release(row)
	row:Hide()
	-- Önce yazı (ve gizli değer işareti) siliniyor, sonra bağlantılar (RaidWarning.lua'daki sıra).
	ClearFontString(row.text)
	ClearFontString(row.name)
	row.text:ClearAllPoints()
	row.preview = nil
	row.setting = nil
	table.insert(pool, row)
end

local function Acquire()
	local row = table.remove(pool) or CreateRow()
	if row.size ~= ns.db.popupFontSize then
		Style(row)
	end
	return row
end

local function MeasureWidth(fontString)
	if not fontString.GetUnboundedStringWidth then
		return nil
	end
	local width = fontString:GetUnboundedStringWidth()
	if not IsReadable(width) or type(width) ~= "number" then
		return nil
	end
	return width
end

-- Intent: Kısa bir mesaj ("tamam") ekranı boydan boya kaplamasın; kart yazıya göre daralıyor.
-- Ölçüm sadece okunabiliyorsa kullanılıyor (dosya başı: gizli değerler); yoksa en geniş hal.
-- Yazının bağlantıları ölçümden önce temizlenmiş olmalı (Layout), yoksa gizli bir üst satıra
-- bağlı okunabilir bir yazının ölçümü de gizli dönerdi.
local function FitWidth(row)
	local size = ns.db.popupFontSize
	local maxWidth = math.min(size * MAX_WIDTH_PER_SIZE, UIParent:GetWidth() * MAX_SCREEN_SHARE)
	local width = maxWidth
	local textWidth = MeasureWidth(row.text)
	local tagWidth = MeasureWidth(row.tag)
	local nameWidth = MeasureWidth(row.name)
	if textWidth and tagWidth and nameWidth then
		width = math.max(textWidth, tagWidth + NAME_GAP + nameWidth, size * MIN_WIDTH_PER_SIZE) + 2
		width = math.min(width, maxWidth)
	end
	row.text:SetWidth(width)
end

-- En yeni kart en üstte: oyuncunun gözü hep aynı yerde yeni mesajı buluyor, eskiler aşağı kayıp
-- soluyor.
local function Layout(refit)
	for _, row in ipairs(rows) do
		row.text:ClearAllPoints()
	end
	if refit then
		for _, row in ipairs(rows) do
			FitWidth(row)
		end
	end
	local headerHeight = PADDING + HeaderSize(ns.db.popupFontSize) + HEADER_GAP
	for index, row in ipairs(rows) do
		if index == 1 then
			row.text:SetPoint("TOP", holder, "TOP", 0, -headerHeight)
		else
			row.text:SetPoint("TOP", rows[index - 1].text, "BOTTOM", 0, -(PADDING + ROW_GAP + headerHeight))
		end
	end
end

local function UpdateHolder()
	if #rows == 0 then
		holder:Hide()
		return
	end
	local strata = NORMAL_STRATA
	for _, row in ipairs(rows) do
		if row.preview then
			strata = PREVIEW_STRATA
			break
		end
	end
	holder:SetFrameStrata(strata)
	for _, row in ipairs(rows) do
		row:SetFrameStrata(strata)
	end
	holder:Show()
end

-- Intent: Konum ekran yüksekliğinin yüzdesi olarak saklanıyor; arayüz ölçeği ya da çözünürlük
-- değişince kartlar ekranda aynı yere düşüyor. Yatayda hep ortada.
local function PlaceHolder()
	holder:ClearAllPoints()
	local offset = math.floor(UIParent:GetHeight() * ns.db.popupPosition + 0.5)
	holder:SetPoint("TOP", UIParent, "TOP", 0, -offset)
end

-- Solma: Blizzard'ın ortak UIFrameFadeOut listesi kullanılmıyor (Group.lua'daki ad şeridiyle aynı
-- gerekçe: o liste Blizzard'ın kendi pencerelerini de soldurduğu için eklenti oraya yazmıyor).
local function OnUpdate(_, elapsed)
	local hold = ns.db.popupDuration
	local removed = false
	for index = #rows, 1, -1 do
		local row = rows[index]
		row.age = row.age + elapsed
		local age = row.age
		if age < FADE_IN then
			row:SetAlpha(age / FADE_IN)
		elseif age < FADE_IN + hold then
			row:SetAlpha(1)
		elseif age < FADE_IN + hold + FADE_OUT then
			row:SetAlpha(1 - (age - FADE_IN - hold) / FADE_OUT)
		else
			table.remove(rows, index)
			Release(row)
			removed = true
		end
	end
	if removed then
		Layout(false)
		UpdateHolder()
	end
end
holder:SetScript("OnUpdate", OnUpdate)

-- message: tag (okunur yazı), name ve text (gizli olabilir), r/g/b kanal rengi, nameR/G/B (yoksa
-- kanal rengi), setting (hangi ayarın kartı), preview.
local function ShowMessage(message)
	local row = Acquire()
	local r, g, b = message.r, message.g, message.b
	row.tag:SetText(message.tag)
	row.tag:SetTextColor(r, g, b, TAG_ALPHA)
	row.name:SetText(message.name)
	row.name:SetTextColor(message.nameR or r, message.nameG or g, message.nameB or b)
	row.text:SetText(message.text)
	row.text:SetTextColor(r, g, b)
	ns.SetPiecesColor(row.border, r, g, b, BORDER_ALPHA)
	row.age = 0
	row.preview = message.preview
	row.setting = message.setting
	row:SetAlpha(0)
	row.text:ClearAllPoints()
	FitWidth(row)
	-- Arayüz ölçeği ya da çözünürlük son ayardan beri değişmiş olabilir; yer her kartta yeniden.
	PlaceHolder()
	table.insert(rows, 1, row)
	-- En fazla dört kart: fazlası (en eski) beklemeden kalkıyor.
	while #rows > MAX_MESSAGES do
		Release(table.remove(rows))
	end
	row:Show()
	Layout(false)
	UpdateHolder()
end

-------------------------------------------------------------------------------
-- Mesajı hazırlama
-------------------------------------------------------------------------------

-- Kanalın chat rengi: Blizzard'ın chat penceresinin kullandığı tablo (ChatTypeInfo, oyuncu renkleri
-- değiştirdiyse onları da taşıyor). Yoksa oyunun renk sorusu.
local function GetChatColor(chatType)
	local info = ChatTypeInfo and ChatTypeInfo[chatType]
	if info and type(info.r) == "number" then
		return info.r, info.g, info.b
	end
	if C_ChatInfo and C_ChatInfo.GetColorForChatType then
		local color = C_ChatInfo.GetColorForChatType(chatType)
		if color then
			return color.r, color.g, color.b
		end
	end
	return 1, 1, 1
end

-- Sınıf rengi Blizzard'ın chat'teki yoluyla bulunuyor (ChatFrameUtil.GetDecoratedSenderName:
-- GetPlayerInfoByGUID -> RAID_CLASS_COLORS). Gizli ya da boş GUID'de aranmıyor.
local function GetClassColor(guid)
	if not IsReadable(guid) or type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then
		return nil
	end
	local _, englishClass = GetPlayerInfoByGUID(guid)
	if not IsReadable(englishClass) or type(englishClass) ~= "string" then
		return nil
	end
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[englishClass]
	if not color then
		return nil
	end
	return color.r, color.g, color.b
end

-- Battle.net arkadaşı o an bir WoW karakteriyle oyundaysa karakterinin sınıf rengi.
local function GetBattleNetClassColor(bnSenderID)
	if not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then
		return nil
	end
	if not IsReadable(bnSenderID) or type(bnSenderID) ~= "number" then
		return nil
	end
	local info = C_BattleNet.GetAccountInfoByID(bnSenderID)
	local game = info and info.gameAccountInfo
	if not game then
		return nil
	end
	return GetClassColor(game.playerGuid)
end

-- Intent: Grup kanallarında kendi yazdığımız mesaj da aynı olayla geliyor; onu büyük göstermek
-- gereksiz. Önce GUID'e, GUID yoksa ada bakılıyor; ikisi de gizliyse bilinemiyor (dosya başı).
local function IsOwnMessage(kind, guid, playerName)
	if kind.battleNet then
		return false
	end
	if IsReadable(guid) and type(guid) == "string" and guid ~= "" then
		local own = UnitGUID("player")
		return IsReadable(own) and guid == own
	end
	if IsReadable(playerName) and type(playerName) == "string" and playerName ~= "" then
		local name = Ambiguate and Ambiguate(playerName, "none") or playerName
		local own = UnitName("player")
		return IsReadable(name) and IsReadable(own) and name == own
	end
	return false
end

-- Battle.net adı oyunun korumalı ad kodu olarak geliyor; SetText onu arkadaşın adına çeviriyor,
-- olduğu gibi veriliyor. Karakter adında aynı sunucudaysa sunucu adı atılıyor (chat'teki gibi).
local function GetSenderText(kind, playerName)
	if IsReadable(playerName) and type(playerName) ~= "string" then
		return ""
	end
	if kind.battleNet or not Ambiguate then
		return playerName
	end
	return Ambiguate(playerName, "none")
end

-- {rt1} gibi işaretler chat'teki gibi simgeye dönüyor. Blizzard'ın çağrısıyla aynı bayraklar
-- (ChatFrameOverrides.lua): gönderen simgeleri kapattıysa simge yok.
local function GetMessageText(kind, text, suppressRaidIcons)
	if IsReadable(text) and type(text) ~= "string" then
		return ""
	end
	if C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions then
		local ok, replaced = pcall(C_ChatInfo.ReplaceIconAndGroupExpressions, text, suppressRaidIcons == true, not kind.groupExpressions)
		if ok then
			return replaced
		end
	end
	return text
end

local function BuildMessage(kind, sender, text, nameR, nameG, nameB)
	local r, g, b = GetChatColor(kind.chatType)
	return {
		tag = L[kind.tag],
		name = sender,
		text = text,
		r = r,
		g = g,
		b = b,
		nameR = nameR,
		nameG = nameG,
		nameB = nameB,
		setting = kind.setting,
	}
end

-- Olayın alanları belgedeki sırayla (ChatInfoDocumentation.lua): text, playerName, languageName,
-- channelName, playerName2, specialFlags, zoneChannelID, channelIndex, channelBaseName,
-- languageID, lineID, guid, bnSenderID, isMobile, isSubtitle, hideSenderInLetterbox,
-- suppressRaidIcons. Son iki bayrak hiçbir zaman gizli değil (NeverSecret).
local function OnChatMessage(kind, text, playerName, ...)
	local guid, bnSenderID, _, _, hideSenderInLetterbox, suppressRaidIcons = select(10, ...)
	-- Blizzard bu bayraktaki mesajı chat'e de yazmıyor (ara sahne yazısı).
	if hideSenderInLetterbox == true then
		return
	end
	if IsOwnMessage(kind, guid, playerName) then
		return
	end
	local nameR, nameG, nameB
	if kind.battleNet then
		nameR, nameG, nameB = GetBattleNetClassColor(bnSenderID)
	end
	if not nameR then
		nameR, nameG, nameB = GetClassColor(guid)
	end
	ShowMessage(BuildMessage(kind, GetSenderText(kind, playerName), GetMessageText(kind, text, suppressRaidIcons), nameR, nameG, nameB))
end

-------------------------------------------------------------------------------
-- Olaylar
-------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "INPUT_DEVICE_INTERFACE_TRANSITION" then
		local newMode = ...
		local types = Enum and Enum.InputDeviceInterfaceType
		if types and IsReadable(newMode) and newMode ~= nil then
			transitionGamepad = newMode == types.Gamepad
		else
			transitionGamepad = nil
		end
		if ns.active then
			ScreenMessages:Apply()
		end
		return
	end
	local kind = KINDS[event]
	if kind and IsWanted() and ns.db[kind.setting] then
		OnChatMessage(kind, ...)
	end
end)
-- Intent: Olay retail'de ve Forever'da belgede var; yine de başka bir istemcide yoksa kayıt hatası
-- eklentinin geri kalanını durdurmasın.
pcall(events.RegisterEvent, events, "INPUT_DEVICE_INTERFACE_TRANSITION")

-- Ayar panelindeki "Önizleme" düğmesi: seçili türlerden birer örnek kart (hiçbiri seçili değilse
-- bir fısıltı). Kumanda kipinde olmasak da gösteriliyor; oyuncu boyutu ve yeri fareyle ayarlarken
-- görebilsin.
function ns.PreviewScreenMessages()
	if not ns.active then
		return
	end
	local name = UnitName("player")
	local _, classFile = UnitClass("player")
	local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	local samples = {}
	for _, sample in ipairs(PREVIEW_SAMPLES) do
		if ns.db[KINDS[sample.event].setting] then
			table.insert(samples, sample)
		end
	end
	if #samples == 0 then
		samples[1] = PREVIEW_SAMPLES[1]
	end
	for index = math.min(#samples, MAX_MESSAGES), 1, -1 do
		local kind = KINDS[samples[index].event]
		local message = BuildMessage(kind, name, GetMessageText(kind, L[samples[index].text]), color and color.r, color and color.g, color and color.b)
		message.preview = true
		ShowMessage(message)
	end
end

function ScreenMessages:Apply()
	local wanted = IsWanted()
	for event, kind in pairs(KINDS) do
		if wanted and ns.db[kind.setting] then
			events:RegisterEvent(event)
		else
			events:UnregisterEvent(event)
		end
	end
	-- Kip fare / klavyeye döndüyse ya da bir tür kapatıldıysa o kartlar hemen kalkıyor. Önizleme
	-- kartları kendiliğinden solana kadar kalıyor (ayar değiştirirken görünsünler).
	for index = #rows, 1, -1 do
		local row = rows[index]
		if not row.preview and not (wanted and ns.db[row.setting]) then
			table.remove(rows, index)
			Release(row)
		end
	end
	-- Yazı boyu değiştiyse ekrandaki kartlar yeni boya göre yeniden çiziliyor.
	local size = ns.db.popupFontSize
	local restyled = false
	for _, row in ipairs(rows) do
		if row.size ~= size then
			Style(row)
			restyled = true
		end
	end
	PlaceHolder()
	Layout(restyled)
	UpdateHolder()
end

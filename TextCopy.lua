local _, ns = ...
local L = ns.L

local TextCopy = {}
ns:RegisterModule(TextCopy)

-- Chat içinde seçip kopyalama
-- Intent: Blizzard'ın chat penceresinin içinde yerleşik bir "metin seçme" özelliği var
-- (ScrollingMessageFrame:SetTextCopyable). Açıkken mesajların üstünde farenin sol tuşuyla
-- sürükleyince seçilen yer vurgulanıyor; tuşu bırakınca seçilen metin renk ve link kodları
-- temizlenmiş halde panoya kopyalanıyor. Ctrl+V ile her yere yapıştırılabiliyor. Blizzard bu
-- özelliği Topluluklar sohbetinde ve konsolda kullanıyor; normal chat'te kapalı bırakmış.
--
-- Güvenlik: Blizzard'ın kaynağında bu fonksiyon "eklentilerin chat pencerelerini özelleştirmesi
-- için açılmış, eklenti kodundan çağrılsa bile güvenli çalışan" fonksiyonlar listesinde
-- (ScrollingMessageFrameSecureMixin). Seçme ve kopyalama Blizzard'ın kendi koduyla yapılıyor;
-- savaştaki gizli mesajlar da Blizzard tarafında güvenle işleniyor.

local TOAST_HOLD = 0.9
local TOAST_FADE = 0.4
local TOAST_COLOR = { 0.05, 0.06, 0.08, 0.92 }

local toast

local function OnToastUpdate(self, elapsed)
	self.elapsed = self.elapsed + elapsed
	if self.elapsed <= TOAST_HOLD then
		return
	end
	local progress = (self.elapsed - TOAST_HOLD) / TOAST_FADE
	if progress >= 1 then
		self:Hide()
	else
		self:SetAlpha(1 - progress)
	end
end

-- Kısa "Kopyalandı" bildirimi, farenin hemen üstünde.
local function ShowToast(text)
	if not toast then
		toast = CreateFrame("Frame", nil, UIParent)
		toast:SetFrameStrata("TOOLTIP")
		toast:EnableMouse(false)
		toast:SetHeight(20)
		toast.fill = ns.CreatePill(toast, ns.TAB_STYLES.capsule.fill, "BACKGROUND", 1)
		ns.LayoutPill(toast.fill, toast, 20, 0, 0, 0)
		ns.SetPiecesColor(toast.fill, TOAST_COLOR[1], TOAST_COLOR[2], TOAST_COLOR[3], TOAST_COLOR[4])
		toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		toast.text:SetPoint("CENTER")
		toast:SetScript("OnUpdate", OnToastUpdate)
	end
	toast.text:SetText(text)
	toast:SetWidth(toast.text:GetStringWidth() + 20)
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	toast:ClearAllPoints()
	toast:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x / scale, y / scale + 14)
	toast.elapsed = 0
	toast:SetAlpha(1)
	toast:Show()
end

-- Blizzard kopyaladıktan sonra çağırıyor; sadece kaç karakter kopyalandığına bakıyoruz, metnin
-- kendisine dokunmuyoruz (savaşta gizli değer olabilir).
local function OnTextCopied(_, _, numCopied)
	if type(numCopied) ~= "number" or (issecretvalue and issecretvalue(numCopied)) or numCopied <= 0 then
		return
	end
	ShowToast(L.TEXT_COPIED)
end

local copyEnabled = {}
local callbackSet = {}

local function ApplyTextCopy()
	ns.ForEachChatFrame(function(frame)
		if not frame.SetTextCopyable then
			return
		end
		if ns.db.textCopy then
			frame:SetTextCopyable(true)
			copyEnabled[frame] = true
			-- Blizzard ileride kendi bildirimini bağlarsa onu ezmiyoruz.
			if not callbackSet[frame] and frame.SetOnTextCopiedCallback
				and not (frame.GetOnTextCopiedCallback and frame:GetOnTextCopiedCallback()) then
				frame:SetOnTextCopiedCallback(OnTextCopied)
				callbackSet[frame] = true
			end
		elseif copyEnabled[frame] then
			frame:SetTextCopyable(false)
			copyEnabled[frame] = nil
		end
	end)
end

-- Tıklanabilir web linkleri
-- Intent: Mesajdaki web adresleri (https://..., www..., discord.gg/... gibi) mavi renkte,
-- tıklanabilir link olarak gösteriliyor. Tıklayınca farenin yanında küçük bir kutu açılıyor;
-- adres orada seçili duruyor, Ctrl+C ile kopyalanıyor.
--
-- Nasıl: Blizzard'ın mesaj filtresi (ChatFrameUtil.AddMessageEventFilter) mesaj ekrana
-- yazılmadan önce metni değiştirmemize izin veriyor. Midnight'ta bu filtre güvenli şekilde
-- tasarlanmış: gizli (okunamayan) mesajlarda filtre hiç çağrılmıyor ve filtre Blizzard'ın mesaj
-- işleyicisinden yalıtılmış çalışıyor. Link türü "addon": Blizzard bu türe tıklanınca
-- EventRegistry'de "SetItemRef" olayını tetikliyor; eklentiler kendi linklerini bu yolla yakalıyor.
local LINK_COLOR = "ff4da6ff"
local LINK_PREFIX = "addon:MasterChat:url:"

local URL_EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
	"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
	"CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
}

-- Adres kalıpları. "|" WoW'un renk ve link kodlarını başlattığı için adresin parçası sayılmıyor.
local URL_PATTERNS = {
	"%f[%w]https?://[^%s|]+",
	"%f[%w]www%.[%w%-]+%.[^%s|]+",
	"%f[%w][%w%-]+%.[%w%-%.]*%a%a+/[^%s|]*",
}

-- Cümle sonundaki nokta, virgül, parantez adrese dahil edilmiyor.
local TRAILING_PUNCTUATION = "[%.,;:!%?%)%]'\"]+$"

local function FormatUrlLink(url)
	return "|c" .. LINK_COLOR .. "|H" .. LINK_PREFIX .. url .. "|h" .. url .. "|h|r"
end

local function LinkifyPlainText(text)
	local parts = {}
	local position = 1
	while true do
		local matchStart, matchEnd
		for _, pattern in ipairs(URL_PATTERNS) do
			local foundStart, foundEnd = text:find(pattern, position)
			if foundStart and (not matchStart or foundStart < matchStart) then
				matchStart, matchEnd = foundStart, foundEnd
			end
		end
		if not matchStart then
			break
		end
		local url = text:sub(matchStart, matchEnd):gsub(TRAILING_PUNCTUATION, "")
		table.insert(parts, text:sub(position, matchStart - 1))
		if url ~= "" then
			table.insert(parts, FormatUrlLink(url))
			position = matchStart + #url
		else
			table.insert(parts, text:sub(matchStart, matchEnd))
			position = matchEnd + 1
		end
	end
	table.insert(parts, text:sub(position))
	return table.concat(parts)
end

-- Mesajdaki mevcut linklere (eşya, oyuncu, kanal adı) dokunmamak için sadece onların dışında
-- kalan düz metin parçalarında adres aranıyor.
local function LinkifyMessage(message)
	if not message:find("[%./]") then
		return message
	end
	local parts = {}
	local position = 1
	while true do
		local linkStart, linkEnd = message:find("|H.-|h.-|h", position)
		if not linkStart then
			break
		end
		table.insert(parts, LinkifyPlainText(message:sub(position, linkStart - 1)))
		table.insert(parts, message:sub(linkStart, linkEnd))
		position = linkEnd + 1
	end
	table.insert(parts, LinkifyPlainText(message:sub(position)))
	return table.concat(parts)
end

-- Filtre: ilk dönüş değeri "mesajı gizle" (hep false), sonrakiler mesajın yeni hali ve geri
-- kalan bilgiler olduğu gibi. Değişiklik yoksa sadece false dönüyoruz; Blizzard mesajı aynen
-- kullanıyor.
local function UrlFilter(_, _, message, ...)
	if not (ns.active and ns.db.urlLinks) or type(message) ~= "string"
		or (issecretvalue and issecretvalue(message)) then
		return false
	end
	local linked = LinkifyMessage(message)
	if linked == message then
		return false
	end
	return false, linked, ...
end

local function RegisterUrlFilters()
	local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	if not addFilter then
		return
	end
	for _, event in ipairs(URL_EVENTS) do
		addFilter(event, UrlFilter)
	end
end

-- Link kutusu
local popup

local function ClosePopup()
	if popup then
		popup:Hide()
	end
end

local function CreatePopup()
	popup = CreateFrame("Frame", "MasterChatLinkPopup", UIParent)
	popup:SetFrameStrata("DIALOG")
	popup:SetClampedToScreen(true)
	popup:SetHeight(46)
	popup:EnableMouse(true)

	popup.background = ns.CreateBox(popup, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	ns.LayoutBox(popup.background, popup, 8)
	ns.SetPiecesColor(popup.background, TOAST_COLOR[1], TOAST_COLOR[2], TOAST_COLOR[3], 0.95)

	popup.hint = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	popup.hint:SetPoint("TOPLEFT", 10, -6)
	popup.hint:SetText(L.LINK_COPY_HINT)

	-- Görünmez ölçü yazısı: adresin ekranda kaç piksel tuttuğunu ölçmek için.
	popup.measure = popup:CreateFontString(nil, "OVERLAY", "ChatFontNormal")
	popup.measure:Hide()

	local editBox = CreateFrame("EditBox", nil, popup)
	editBox:SetPoint("TOPLEFT", 10, -20)
	editBox:SetPoint("BOTTOMRIGHT", -10, 6)
	editBox:SetFontObject("ChatFontNormal")
	editBox:SetAutoFocus(false)
	editBox:SetScript("OnEscapePressed", ClosePopup)
	editBox:SetScript("OnEnterPressed", ClosePopup)
	editBox:SetScript("OnEditFocusLost", ClosePopup)
	-- Kutu sadece kopyalamak için; yazılan her şey geri alınıyor.
	editBox:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			self:SetText(popup.url)
			self:HighlightText()
		end
	end)
	-- Ctrl+C'ye basılınca kopyalama kutunun kendi işi; hemen arkasından kutuyu kapatıp
	-- "Kopyalandı" gösteriyoruz.
	editBox:SetScript("OnKeyDown", function(_, key)
		if key == "C" and IsControlKeyDown() then
			C_Timer.After(0.05, function()
				ClosePopup()
				ShowToast(L.TEXT_COPIED)
			end)
		end
	end)
	popup.editBox = editBox
	popup:Hide()
end

local function ShowUrlPopup(url)
	if not popup then
		CreatePopup()
	end
	popup.url = url
	popup.editBox:SetText(url)
	-- Kutu adresin uzunluğu kadar geniş, en fazla 420 piksel; daha uzun adresler kutunun içinde kayıyor.
	popup.measure:SetText(url)
	local width = math.max(popup.hint:GetStringWidth(), math.min(420, popup.measure:GetStringWidth())) + 24
	popup:SetWidth(width)
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	popup:ClearAllPoints()
	popup:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale - 12, y / scale + 10)
	popup:Show()
	popup.editBox:SetFocus()
	popup.editBox:HighlightText()
end

local function OnSetItemRef(_, link)
	if type(link) ~= "string" then
		return
	end
	-- Önceki oturumdan geri yüklenen satırlarda linkler eklentinin eski adını (ClearChat) taşıyabiliyor.
	local url = link:match("^" .. LINK_PREFIX:gsub("%p", "%%%0") .. "(.+)$") or link:match("^addon:ClearChat:url:(.+)$")
	if url then
		ShowUrlPopup(url)
	end
end

function TextCopy:Init()
	RegisterUrlFilters()
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", OnSetItemRef, TextCopy)
	end
end

function TextCopy:Apply()
	ApplyTextCopy()
end

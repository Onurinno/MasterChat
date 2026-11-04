local addonName, ns = ...

local Tabs = {}
ns:RegisterModule(Tabs)

local MEDIA_PATH = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local FILL_TEXTURE = MEDIA_PATH .. "TabFill"
local BORDER_TEXTURE = MEDIA_PATH .. "TabBorder"

-- Intent: Ölçüler Blizzard'ın sekme şablonundan türetildi. Sekme 32 piksel yüksek ve yazısı
-- ortanın 5 piksel altında, yani alttan 11. pikselde duruyor. 18 piksellik hap alttan 2 piksel
-- yukarıda başlayınca yazı tam ortasına denk geliyor. Köşe parçası yüksekliğin yarısı olunca
-- 32x32'lik dokunun köşeleri bozulmadan ölçekleniyor.
local PILL_HEIGHT = 18
local CAP_WIDTH = PILL_HEIGHT / 2
local SIDE_INSET = 2
local BOTTOM_OFFSET = 2

local COLORS = {
	general = { 0.22, 0.56, 1.00 },
	combat = { 1.00, 0.55, 0.16 },
	guild = { 0.25, 0.80, 0.32 },
	whisper = { 0.72, 0.42, 1.00 },
	trade = { 1.00, 0.80, 0.18 },
	group = { 0.20, 0.80, 0.85 },
	loot = { 0.95, 0.40, 0.55 },
}

-- Intent: Sekme rengi önce pencerenin kimliğinden (Genel, Combat Log, geçici fısıltı), sonra
-- adından tahmin ediliyor. Adı tanınmayan sekmeler pencere numarasına göre sabit bir renk alır;
-- böylece rastgele değil, her girişte aynı renk görünür.
local NAME_KEYWORDS = {
	{ "guild", "guild" },
	{ "officer", "guild" },
	{ "whisper", "whisper" },
	{ "trade", "trade" },
	{ "party", "group" },
	{ "raid", "group" },
	{ "instance", "group" },
	{ "group", "group" },
	{ "loot", "loot" },
	{ "combat", "combat" },
}
local FALLBACK_COLORS = { COLORS.group, COLORS.loot, COLORS.trade, COLORS.guild, COLORS.whisper }

local BLIZZARD_ART_KEYS = {
	"Left", "Middle", "Right",
	"ActiveLeft", "ActiveMiddle", "ActiveRight",
	"HighlightLeft", "HighlightMiddle", "HighlightRight",
}

local skins = {}

local function GetTabName(frame)
	local name = GetChatWindowInfo(frame:GetID())
	-- Intent: Midnight'ta bazı metinler "gizli değer" olabiliyor ve eklenti kodu bunları
	-- karşılaştıramıyor (hata verir). Kalıcı pencere adları normalde gizli değil ama kontrol
	-- ucuz, hatası pahalı.
	if issecretvalue and issecretvalue(name) then
		return nil
	end
	if type(name) ~= "string" then
		return nil
	end
	return name:lower()
end

local function GetColorForFrame(frame)
	if frame == ChatFrame1 then
		return COLORS.general
	end
	if frame == ChatFrame2 then
		return COLORS.combat
	end
	if frame.isTemporary then
		-- Intent: Geçici fısıltı pencerelerinin adı gizli değer olabilir (Blizzard da bu yüzden
		-- onların genişliğini sabit tutuyor). Adı hiç okumadan sohbet türüne göre renk seçiyoruz.
		local chatType = frame.chatType
		if chatType == "WHISPER" or chatType == "BN_WHISPER" then
			return COLORS.whisper
		elseif chatType == "PET_BATTLE_COMBAT_LOG" then
			return COLORS.combat
		end
		return COLORS.guild
	end

	local name = GetTabName(frame)
	if name then
		for _, entry in ipairs(NAME_KEYWORDS) do
			if name:find(entry[1], 1, true) then
				return COLORS[entry[2]]
			end
		end
	end
	return FALLBACK_COLORS[(frame:GetID() % #FALLBACK_COLORS) + 1]
end

local function Shade(color, factor)
	return color[1] * factor, color[2] * factor, color[3] * factor
end

local function Tint(color, amount)
	return color[1] + (1 - color[1]) * amount,
		color[2] + (1 - color[2]) * amount,
		color[3] + (1 - color[3]) * amount
end

-- Intent: Hap şekli üç parçadan oluşuyor (sol köşe, uzayan orta, sağ köşe). Tek bir doku
-- sekme genişliğine gerilseydi yuvarlak köşeler yazının uzunluğuna göre basılıp bozulurdu.
local function CreatePill(tab, file, subLevel)
	local left = tab:CreateTexture(nil, "BACKGROUND", nil, subLevel)
	left:SetTexture(file)
	left:SetTexCoord(0, 0.5, 0, 1)
	left:SetSize(CAP_WIDTH, PILL_HEIGHT)
	left:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", SIDE_INSET, BOTTOM_OFFSET)

	local right = tab:CreateTexture(nil, "BACKGROUND", nil, subLevel)
	right:SetTexture(file)
	right:SetTexCoord(0.5, 1, 0, 1)
	right:SetSize(CAP_WIDTH, PILL_HEIGHT)
	right:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -SIDE_INSET, BOTTOM_OFFSET)

	local middle = tab:CreateTexture(nil, "BACKGROUND", nil, subLevel)
	middle:SetTexture(file)
	middle:SetTexCoord(0.48, 0.52, 0, 1)
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")

	return { left, middle, right }
end

local function SetPillShown(pieces, shown)
	for _, piece in ipairs(pieces) do
		piece:SetShown(shown)
	end
end

local function SetBlizzardArtAlpha(tab, alpha)
	for _, key in ipairs(BLIZZARD_ART_KEYS) do
		local texture = tab[key]
		if texture then
			texture:SetAlpha(alpha)
		end
	end
end

local function IsSelected(frame)
	if not frame.isDocked then
		return true
	end
	return frame == FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
end

local function Style(tab)
	local skin = skins[tab]
	if not skin or not ns.db.coloredTabs then
		return
	end
	local frame = FCF_GetChatFrameByID(tab:GetID())
	if not frame then
		return
	end

	local color = GetColorForFrame(frame)
	local topR, topG, topB, bottomR, bottomG, bottomB, fillAlpha
	local borderR, borderG, borderB, borderAlpha
	local textR, textG, textB

	if skin.selected then
		topR, topG, topB = Tint(color, 0.25)
		bottomR, bottomG, bottomB = Shade(color, 0.85)
		fillAlpha = 0.95
		borderR, borderG, borderB = Tint(color, 0.5)
		borderAlpha = 0.9
		textR, textG, textB = 1, 1, 1
	else
		local strength = skin.hover and 0.6 or 0.42
		topR, topG, topB = Shade(color, strength)
		bottomR, bottomG, bottomB = Shade(color, strength * 0.6)
		fillAlpha = 0.85
		borderR, borderG, borderB = color[1], color[2], color[3]
		borderAlpha = skin.hover and 0.7 or 0.45
		textR, textG, textB = Tint(color, 0.3)
	end

	local bottomColor = CreateColor(bottomR, bottomG, bottomB, fillAlpha)
	local topColor = CreateColor(topR, topG, topB, fillAlpha)
	for _, piece in ipairs(skin.fill) do
		piece:SetGradient("VERTICAL", bottomColor, topColor)
	end
	for _, piece in ipairs(skin.border) do
		piece:SetVertexColor(borderR, borderG, borderB, borderAlpha)
	end
	tab:GetFontString():SetTextColor(textR, textG, textB)
end

local function CreateSkin(tab)
	local skin = {
		fill = CreatePill(tab, FILL_TEXTURE, 1),
		border = CreatePill(tab, BORDER_TEXTURE, 2),
		selected = false,
		hover = false,
	}
	skins[tab] = skin

	-- Intent: Yazıyı en üst katmana alıyoruz ki yeni çizdiğimiz hap yazının üstüne binmesin.
	tab:GetFontString():SetDrawLayer("OVERLAY")

	tab:HookScript("OnEnter", function(self)
		skins[self].hover = true
		Style(self)
	end)
	tab:HookScript("OnLeave", function(self)
		skins[self].hover = false
		Style(self)
	end)
	return skin
end

-- Intent: Blizzard'ın kendi sekme rengini geri yüklemesi. FCFTab_UpdateColors'ı bizim kodumuzdan
-- çağırmak yerine aynı iki satırı burada yapıyoruz; Blizzard fonksiyonu başka alanlara da yazdığı
-- için onu eklenti kodundan çağırmak gereksiz "taint" (güvenlik kirlenmesi) riski taşır.
local function RestoreBlizzardTextColor(tab)
	local color = tab.selectedColorTable or NORMAL_FONT_COLOR
	tab:GetFontString():SetTextColor(color.r, color.g, color.b)
end

-- Intent: Blizzard sekmeleri fare chat'ten çıkınca %20-40 görünürlüğe soldurur. Bu solma
-- değerleri ChatFrameUtil.SetTabAlphas ile saklanıyor ve Blizzard okurken securecallfunction
-- kullanıyor; yani eklentinin buraya yazması Blizzard tarafından öngörülmüş, güvenli bir yol.
-- Global CHAT_FRAME_TAB_* değişkenlerini değiştirmek de işe yarardı ama o değişkenleri okuyan
-- tüm Blizzard kodunu kirletirdi.
local forcedAlpha = {}

local function ApplyTabAlpha(frame, tab)
	if ns.db.alwaysShowTabs then
		ChatFrameUtil.SetTabAlphas(tab, 1, 1)
		tab:SetAlpha(1)
		forcedAlpha[tab] = true
	elseif forcedAlpha[tab] then
		forcedAlpha[tab] = nil
		local mouseOverAlpha, noMouseAlpha
		if IsSelected(frame) then
			mouseOverAlpha = CHAT_FRAME_TAB_SELECTED_MOUSEOVER_ALPHA
			noMouseAlpha = CHAT_FRAME_TAB_SELECTED_NOMOUSE_ALPHA
		else
			mouseOverAlpha = CHAT_FRAME_TAB_NORMAL_MOUSEOVER_ALPHA
			noMouseAlpha = CHAT_FRAME_TAB_NORMAL_NOMOUSE_ALPHA
		end
		ChatFrameUtil.SetTabAlphas(tab, mouseOverAlpha, noMouseAlpha)
		tab:SetAlpha(frame.hasBeenFaded and mouseOverAlpha or noMouseAlpha)
	end
end

-- Sekme genişliği
-- Intent: Blizzard iki tür sekme kullanıyor. Genel ve Combat Log "sabit" sekmeler, genişlikleri
-- yazıya göre. Sonradan eklenen sekmeler (Raid, Trade...) ise kaydırılabilir bir şeridin içinde
-- ve hepsi aynı genişlikte (60-90 piksel); Blizzard şeridi kaydırırken "her sekme X piksel"
-- hesabı yapıyor. Bu yüzden kaydırılabilir sekmeleri sadece hepsi şeride sığıyorsa ve şeritte
-- taşma oku yoksa daraltıyoruz. O durumda kaydırma hep sıfırda kalıyor ve Blizzard'ın hesabı
-- bozulmuyor. Sığmayan durumda Blizzard'ın eşit genişlikleri olduğu gibi kalıyor.
local TAB_TEXT_PADDING = 20
local MIN_TAB_WIDTH = 28
local TAB_GAP = 1

local fittedWidth = {}
local blizzardSize = {}

-- Intent: Blizzard'ın kendi kuralının aynısı. Fısıltı sekmesinin adı (oyuncu adı) Midnight'ta
-- gizli değer olabiliyor; Blizzard bu sekmelerin genişliğini o yüzden sabit tutuyor. Biz de
-- bunlara hiç dokunmuyoruz, yazı genişliğini ölçmeye bile çalışmıyoruz.
local function HasSecretName(frame)
	return frame.chatTarget and (frame.chatType == "WHISPER" or frame.chatType == "BN_WHISPER")
end

local function GetFittedWidth(frame, tab)
	if HasSecretName(frame) then
		return nil
	end
	local fontString = tab:GetFontString()
	if not fontString then
		return nil
	end
	local textWidth = fontString:GetUnboundedStringWidth()
	if (issecretvalue and issecretvalue(textWidth)) or type(textWidth) ~= "number" then
		return nil
	end
	return math.max(MIN_TAB_WIDTH, math.ceil(textWidth) + TAB_TEXT_PADDING)
end

local function SetTabWidth(tab, width)
	-- Intent: Genişliği Blizzard en son ne yaptıysa onu saklıyoruz ki ayar kapatılınca geri
	-- koyabilelim. Sekme zaten bizim verdiğimiz genişlikteyse bu Blizzard'ın değeri değildir.
	-- Oyun genişliği piksele yuvarlayabildiği için birebir eşitlik yerine yarım piksel pay var.
	local fontString = tab:GetFontString()
	if not fittedWidth[tab] or math.abs(fittedWidth[tab] - tab:GetWidth()) > 0.5 then
		blizzardSize[tab] = { tab:GetWidth(), fontString:GetWidth() }
	end
	-- Blizzard kaydırılabilir sekmelerde yazıya sabit genişlik veriyor; uzun isimler "..." ile
	-- kesilmesin diye yazının genişliğini serbest bırakıyoruz.
	fontString:SetWidth(0)
	tab:SetWidth(width)
	fittedWidth[tab] = width
end

local function RestoreTabWidth(tab)
	local saved = blizzardSize[tab]
	if fittedWidth[tab] and saved then
		tab:SetWidth(saved[1])
		tab:GetFontString():SetWidth(saved[2])
	end
	fittedWidth[tab] = nil
end

local function FitDockedTabs()
	local dock = GENERAL_CHAT_DOCK
	if not (dock and dock.DOCKED_CHAT_FRAMES) then
		return
	end

	local enabled = ns.db.fitTabs
	local dynamicTabs = {}
	for _, frame in ipairs(dock.DOCKED_CHAT_FRAMES) do
		local tab = _G[frame:GetName() .. "Tab"]
		if tab then
			if not enabled then
				RestoreTabWidth(tab)
			elseif frame.isStaticDocked then
				local width = GetFittedWidth(frame, tab)
				if width then
					SetTabWidth(tab, width)
				end
			else
				table.insert(dynamicTabs, { frame = frame, tab = tab })
			end
		end
	end
	if not enabled or #dynamicTabs == 0 then
		return
	end

	local totalWidth = 0
	for _, entry in ipairs(dynamicTabs) do
		entry.width = GetFittedWidth(entry.frame, entry.tab)
		totalWidth = totalWidth + (entry.width or entry.tab:GetWidth()) + TAB_GAP
	end
	local hasOverflow = dock.overflowButton and dock.overflowButton:IsShown()
	local fits = not hasOverflow and totalWidth <= dock.scrollFrame:GetWidth()

	for _, entry in ipairs(dynamicTabs) do
		if fits and entry.width then
			SetTabWidth(entry.tab, entry.width)
		else
			RestoreTabWidth(entry.tab)
		end
	end
end

function Tabs:Init()
	-- Intent: Blizzard sekmeleri her yeniden dizdiğinde (sekme eklendi, silindi, seçildi) ve bir
	-- pencerenin adı değiştiğinde kendi genişliklerini yeniden basıyor. Hemen arkasından bizim
	-- genişliklerimizi geri koyuyoruz. hooksecurefunc Blizzard işini bitirdikten sonra çalışır.
	hooksecurefunc("FCFDock_UpdateTabs", function(dock)
		if ns.active and dock == GENERAL_CHAT_DOCK then
			FitDockedTabs()
		end
	end)
	hooksecurefunc("FCF_SetWindowName", function()
		if ns.active then
			FitDockedTabs()
		end
	end)

	-- Intent: Blizzard seçili sekme değiştiğinde FCFTab_UpdateColors'ı çağırıyor. Hemen
	-- arkasından kendi renklerimizi basıyoruz; seçili sekme bilgisini de buradan öğreniyoruz.
	hooksecurefunc("FCFTab_UpdateColors", function(tab, selected)
		local skin = skins[tab]
		if not skin or not ns.active or not ns.db.coloredTabs then
			return
		end
		skin.selected = selected and true or false
		SetBlizzardArtAlpha(tab, 0)
		Style(tab)
	end)

	-- Intent: Blizzard sekme seçimi ya da uyarı yanıp sönmesi sırasında solma değerlerini
	-- yeniden yazıyor. Her seferinde arkasından "her zaman görünür" değerlerini geri koyuyoruz.
	hooksecurefunc("FCFTab_UpdateAlpha", function(frame)
		if not ns.active or not ns.db.alwaysShowTabs then
			return
		end
		local tab = _G[frame:GetName() .. "Tab"]
		if tab then
			ChatFrameUtil.SetTabAlphas(tab, 1, 1)
			tab:SetAlpha(1)
		end
	end)
end

function Tabs:Apply()
	ns.ForEachChatFrame(function(frame)
		local tab = _G[frame:GetName() .. "Tab"]
		if not tab then
			return
		end

		if ns.db.coloredTabs then
			local skin = skins[tab] or CreateSkin(tab)
			skin.selected = IsSelected(frame)
			SetBlizzardArtAlpha(tab, 0)
			SetPillShown(skin.fill, true)
			SetPillShown(skin.border, true)
			Style(tab)
		elseif skins[tab] then
			local skin = skins[tab]
			SetPillShown(skin.fill, false)
			SetPillShown(skin.border, false)
			SetBlizzardArtAlpha(tab, 1)
			RestoreBlizzardTextColor(tab)
		end

		ApplyTabAlpha(frame, tab)
	end)

	FitDockedTabs()
end

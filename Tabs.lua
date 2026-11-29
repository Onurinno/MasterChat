local _, ns = ...

local Tabs = {}
ns:RegisterModule(Tabs)

-- Intent: Ölçüler Blizzard'ın sekme şablonundan türetildi. Sekme 32 piksel yüksek ve yazısı
-- alttan 11. pikselde duruyor. 18 piksellik hap alttan 2 piksel yukarıda başlayınca yazı tam
-- ortasına denk geliyor. Köşe parçası yüksekliğin yarısı olunca 32x32'lik dokunun köşeleri
-- bozulmadan ölçekleniyor.
local PILL_HEIGHT = 18
local PILL_BOTTOM = 2
local SIDE_INSET = 2

-- "Alt çizgi" stili: yazının hemen altında 2 piksellik çizgi. Sığdırılmış sekmede yazının iki
-- yanında 10'ar piksel boşluk var; çizgi 8 piksel içeriden başlayınca yazıdan biraz taşıyor.
local LINE_HEIGHT = 2
local LINE_BOTTOM = 2
local LINE_INSET = 8

-- Intent: Sekme rengi önce kullanıcının o pencereye verdiği özel renkten, sonra pencerenin
-- kimliğinden (Genel, Combat Log, geçici fısıltı), sonra adından seçiliyor. Adı tanınmayan
-- sekmeler "Diğer kanallar" rengini alıyor. Renklerin hepsi ayarlardan değiştirilebiliyor.
local NAME_KEYWORDS = {
	{ "guild", "colorGuild" },
	{ "officer", "colorGuild" },
	{ "whisper", "colorWhisper" },
	{ "trade", "colorTrade" },
	{ "party", "colorGroup" },
	{ "raid", "colorGroup" },
	{ "instance", "colorGroup" },
	{ "group", "colorGroup" },
	{ "loot", "colorLoot" },
	{ "combat", "colorCombat" },
}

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

local function GetColorKey(frame)
	if frame == ChatFrame1 then
		return "colorGeneral"
	end
	if frame == ChatFrame2 then
		return "colorCombat"
	end
	if frame.isTemporary then
		-- Intent: Geçici fısıltı pencerelerinin adı gizli değer olabilir (Blizzard da bu yüzden
		-- onların genişliğini sabit tutuyor). Adı hiç okumadan sohbet türüne göre renk seçiyoruz.
		local chatType = frame.chatType
		if chatType == "WHISPER" or chatType == "BN_WHISPER" then
			return "colorWhisper"
		elseif chatType == "PET_BATTLE_COMBAT_LOG" then
			return "colorCombat"
		end
		return "colorGuild"
	end

	local name = GetTabName(frame)
	if name then
		for _, entry in ipairs(NAME_KEYWORDS) do
			if name:find(entry[1], 1, true) then
				return entry[2]
			end
		end
	end
	return "colorOther"
end

-- Intent: "Renkli sekmeler" kapalıyken sekmeler Blizzard görünümüne dönmüyor; aynı şekli koruyup
-- tek bir sade renge (ayarlardaki "renksiz sekme rengi") geçiyor.
function ns.GetTabColor(frame)
	if not ns.db.coloredTabs then
		return ns.GetColor("colorNeutral")
	end
	if not frame.isTemporary then
		local custom = ns.GetWindowColor(frame:GetID())
		if custom then
			return custom
		end
	end
	return ns.GetColor(GetColorKey(frame))
end

local function Shade(color, factor)
	return color[1] * factor, color[2] * factor, color[3] * factor
end

local function Tint(color, amount)
	return color[1] + (1 - color[1]) * amount,
		color[2] + (1 - color[2]) * amount,
		color[3] + (1 - color[3]) * amount
end

-- Hapı sekmenin altına göre yerleştirir. Sekmenin kendi yüksekliği değişse bile hap ile yazı
-- arasındaki ilişki (ikisi de alta göre konumlu) bozulmuyor.
local function LayoutBottomPill(pieces, tab, height, inset, bottom)
	local left, middle, right = pieces[1], pieces[2], pieces[3]
	local capWidth = height / 2
	left:ClearAllPoints()
	left:SetSize(capWidth, height)
	left:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", inset, bottom)
	right:ClearAllPoints()
	right:SetSize(capWidth, height)
	right:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -inset, bottom)
	middle:ClearAllPoints()
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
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

-- Alt çizgi stili: kutu yok, sadece yazı ve seçili sekmenin altında renkli bir çizgi.
local function StyleUnderline(skin, tab, color, opacity)
	ns.SetPiecesShown(skin.fill, false)
	ns.SetPiecesShown(skin.border, false)

	local lineAlpha = 0
	if skin.selected then
		lineAlpha = 0.5 + 0.5 * opacity
	elseif skin.hover then
		lineAlpha = 0.25 + 0.25 * opacity
	end
	local r, g, b = Tint(color, 0.15)
	ns.SetPiecesColor(skin.line, r, g, b, lineAlpha)
	ns.SetPiecesShown(skin.line, lineAlpha > 0)

	if skin.selected then
		tab:GetFontString():SetTextColor(1, 1, 1)
	else
		tab:GetFontString():SetTextColor(Tint(color, skin.hover and 0.55 or 0.3))
	end
end

-- Kapsül ve kutu stilleri: dolgulu hap. Seçili sekme rengin kendisiyle dolu, diğerleri koyu
-- ve yarı saydam, kenarları renkli. Saydamlık ayarı dolgunun ve kenarın görünürlüğünü
-- çarpıyor; yazı her zaman tam görünür kalıyor ki okunabilsin.
local function StyleFilled(skin, tab, color, opacity)
	ns.SetPiecesShown(skin.line, false)
	ns.SetPiecesShown(skin.fill, true)
	ns.SetPiecesShown(skin.border, true)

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
		local strength = skin.hover and 0.5 or 0.32
		topR, topG, topB = Shade(color, strength)
		bottomR, bottomG, bottomB = Shade(color, strength * 0.6)
		fillAlpha = 0.8
		borderR, borderG, borderB = color[1], color[2], color[3]
		borderAlpha = skin.hover and 0.75 or 0.45
		textR, textG, textB = Tint(color, skin.hover and 0.5 or 0.3)
	end

	local bottomColor = CreateColor(bottomR, bottomG, bottomB, fillAlpha * opacity)
	local topColor = CreateColor(topR, topG, topB, fillAlpha * opacity)
	for _, piece in ipairs(skin.fill) do
		piece:SetGradient("VERTICAL", bottomColor, topColor)
	end
	ns.SetPiecesColor(skin.border, borderR, borderG, borderB, borderAlpha * opacity)
	tab:GetFontString():SetTextColor(textR, textG, textB)
end

local function HideSkin(skin)
	ns.SetPiecesShown(skin.fill, false)
	ns.SetPiecesShown(skin.border, false)
	ns.SetPiecesShown(skin.line, false)
end

local function Style(tab)
	local skin = skins[tab]
	if not skin or not ns.db.modernTabs then
		return
	end
	local frame = FCF_GetChatFrameByID(tab:GetID())
	if not frame then
		return
	end
	-- Chat grubundaki sekme: kutu ve çizgi yok, yerine nokta (Group.lua).
	if ns.groupDots[tab] then
		HideSkin(skin)
		ns.StyleGroupDot(tab, frame, skin.selected, skin.hover)
		return
	end
	ns.HideGroupDot(tab)

	local color = ns.GetTabColor(frame)
	if ns.GetTabStyle().underline then
		StyleUnderline(skin, tab, color, ns.db.tabOpacity)
	else
		StyleFilled(skin, tab, color, ns.db.tabOpacity)
	end
end

-- Intent: Stil ayardan değişince sekmeleri yeniden yaratmak yerine sadece dokularını
-- değiştiriyoruz; şekil parçalarının yeri ve kancalar aynı kalıyor.
local function UpdateSkinTextures(skin)
	local style = ns.GetTabStyle()
	if skin.style ~= style then
		ns.SetPiecesTexture(skin.fill, style.fill)
		ns.SetPiecesTexture(skin.border, style.border)
		skin.style = style
	end
end

local function CreateSkin(tab)
	local style = ns.GetTabStyle()
	local skin = {
		fill = ns.CreatePill(tab, style.fill, "BACKGROUND", 1),
		border = ns.CreatePill(tab, style.border, "BACKGROUND", 2),
		line = ns.CreatePill(tab, ns.TAB_STYLES.capsule.fill, "BACKGROUND", 3),
		style = style,
		selected = false,
		hover = false,
	}
	LayoutBottomPill(skin.fill, tab, PILL_HEIGHT, SIDE_INSET, PILL_BOTTOM)
	LayoutBottomPill(skin.border, tab, PILL_HEIGHT, SIDE_INSET, PILL_BOTTOM)
	LayoutBottomPill(skin.line, tab, LINE_HEIGHT, LINE_INSET, LINE_BOTTOM)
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

-- Intent: Sekmenin saydamlığını zorlamamız gereken üç durum var: chat gizliyken (HideChat.lua) ve
-- Combat Log sekmesi gizliyken (CombatLog.lua) sekme tamamen görünmez (0), "her zaman göster"
-- açıkken tam görünür (1). Hiçbiri yoksa Blizzard'ın kendi solma değerleri geri konuyor.
-- Combat Log sekmesi gizlenirken %1 boyuta küçültülüyor; sadece küçültmek yazısını ve
-- çizgisini birkaç piksellik "noktalar" olarak + butonunun üstünde bırakıyordu, bu yüzden
-- saydamlığı da sıfırlanıyor.
local function GetForcedTabAlpha(frame)
	if ns.IsChatHidden and ns.IsChatHidden() then
		return 0
	end
	if frame == ChatFrame2 and ns.IsCombatLogTabHidden and ns.IsCombatLogTabHidden() then
		return 0
	end
	if ns.db.alwaysShowTabs then
		return 1
	end
	return nil
end

local function ApplyTabAlpha(frame, tab)
	local forced = GetForcedTabAlpha(frame)
	if forced then
		ChatFrameUtil.SetTabAlphas(tab, forced, forced)
		tab:SetAlpha(forced)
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
	local groupActive = ns.IsGroupActive()
	local dynamicTabs = {}
	for _, frame in ipairs(dock.DOCKED_CHAT_FRAMES) do
		local tab = _G[frame:GetName() .. "Tab"]
		if tab then
			if frame.isStaticDocked then
				local width = enabled and GetFittedWidth(frame, tab)
				if width then
					SetTabWidth(tab, width)
				else
					RestoreTabWidth(tab)
				end
			else
				-- Intent: Chat grubundaki pencereler isim yerine nokta olarak çiziliyor; sekmeleri
				-- noktanın genişliğine iniyor (Group.lua). "Sığdır" ayarı kapalı olsa bile.
				local isDot = groupActive and ns.IsGroupMember(frame)
				table.insert(dynamicTabs, { frame = frame, tab = tab, dot = isDot })
			end
		end
	end

	local totalWidth = 0
	for _, entry in ipairs(dynamicTabs) do
		if entry.dot then
			entry.width = ns.DOT_TAB_WIDTH
		elseif enabled then
			entry.width = GetFittedWidth(entry.frame, entry.tab)
		end
		totalWidth = totalWidth + (entry.width or entry.tab:GetWidth()) + TAB_GAP
	end
	local hasOverflow = dock.overflowButton and dock.overflowButton:IsShown()
	local fits = not hasOverflow and totalWidth <= dock.scrollFrame:GetWidth()

	-- Intent: Nokta listesi her seferinde baştan kuruluyor. Durumu değişen sekmeler (noktaya
	-- dönen ya da noktadan çıkan) hemen yeniden boyanıyor; şeritten ayrılan eski bir nokta
	-- sekmesi de Blizzard'ın genişliğine geri dönüyor.
	local previousDots = ns.groupDots
	local dots = {}
	for _, entry in ipairs(dynamicTabs) do
		if fits and entry.width then
			SetTabWidth(entry.tab, entry.width)
		else
			RestoreTabWidth(entry.tab)
		end
		if fits and entry.dot then
			dots[entry.tab] = true
		end
	end
	ns.groupDots = dots

	for tab in pairs(previousDots) do
		if not dots[tab] then
			-- Bu turda başka bir genişlik almadıysa (örneğin şeritten ayrıldıysa) hâlâ nokta
			-- genişliğinde kalmıştır; Blizzard'ın genişliğine geri dönüyor.
			if fittedWidth[tab] == ns.DOT_TAB_WIDTH then
				RestoreTabWidth(tab)
			end
			Style(tab)
		end
	end
	for tab in pairs(dots) do
		if not previousDots[tab] then
			Style(tab)
		end
	end
	ns.RefreshGroup()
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
		if not skin or not ns.active or not ns.db.modernTabs then
			return
		end
		skin.selected = selected and true or false
		SetBlizzardArtAlpha(tab, 0)
		Style(tab)
	end)

	-- Intent: Blizzard sekme seçimi ya da uyarı yanıp sönmesi sırasında solma değerlerini
	-- yeniden yazıyor. Her seferinde arkasından "her zaman görünür" değerlerini geri koyuyoruz.
	hooksecurefunc("FCFTab_UpdateAlpha", function(frame)
		if not ns.active then
			return
		end
		local tab = _G[frame:GetName() .. "Tab"]
		local forced = GetForcedTabAlpha(frame)
		if tab and forced then
			ChatFrameUtil.SetTabAlphas(tab, forced, forced)
			tab:SetAlpha(forced)
		end
	end)
end

-- Başka modüller (Combat Log, chat gizleme) durum değiştirince tek bir sekmenin saydamlığını
-- yeniden hesaplatabiliyor.
function ns.RefreshTabAlpha(frame)
	local tab = frame and _G[frame:GetName() .. "Tab"]
	if tab then
		ApplyTabAlpha(frame, tab)
	end
end

function Tabs:Apply()
	ns.ForEachChatFrame(function(frame)
		local tab = _G[frame:GetName() .. "Tab"]
		if not tab then
			return
		end

		if ns.db.modernTabs then
			local skin = skins[tab] or CreateSkin(tab)
			UpdateSkinTextures(skin)
			skin.selected = IsSelected(frame)
			SetBlizzardArtAlpha(tab, 0)
			Style(tab)
		elseif skins[tab] then
			HideSkin(skins[tab])
			ns.HideGroupDot(tab)
			SetBlizzardArtAlpha(tab, 1)
			RestoreBlizzardTextColor(tab)
		end

		ApplyTabAlpha(frame, tab)
	end)

	FitDockedTabs()
end

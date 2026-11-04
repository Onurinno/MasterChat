local _, ns = ...
local L = ns.L

local NewWindow = {}
ns:RegisterModule(NewWindow)

-- Intent: Sekmelerin sonundaki "+" butonu.
--
-- Neden doğrudan "yeni pencere aç" fonksiyonunu çağırmıyoruz: Blizzard'ın yeni pencere akışı
-- (FCF_NewChatWindow, isim sorma penceresi, FCF_OpenNewWindow) eklenti kodundan başlatılırsa
-- yeni pencerenin kanal ve fısıltı listeleri "eklenti eliyle yazılmış" (tainted) olarak kalıyor.
-- Blizzard'ın mesaj işleyicisi her kanal mesajında bu listeleri okuyor; Midnight'ta savaş
-- sırasında gelen gizli isimlerle karşılaştırma yaparken bu kirli okuma hata verdirebilir.
-- (Kanıt: StaticPopup_OnClick dialog.which alanını okuyor ve o alan StaticPopup_Show'u kim
-- çağırdıysa onun izini taşıyor; ChatFrame mesaj işleyicisi self.channelList ve
-- self.privateMessageList'i okuyor.)
--
-- Güvenli yol: Buton, Blizzard'ın güvenli düğme şablonunu (SecureActionButtonTemplate) kullanıyor
-- ve tıklanınca oyunun kendi "/click" komutunu çalıştırıyor. Bu komut, Genel sekmesine sağ
-- tıklanmış gibi davranıp Blizzard'ın sekme menüsünü açıyor. Menüdeki "Create New Window" ile
-- açılan pencere tamamen Blizzard koduyla, temiz şekilde kuruluyor. Bedeli bir ek tık.
local PLUS_TEXTURE = ns.MEDIA_PATH .. "IconPlus"
local OPEN_TAB_MENU_MACRO = "/click ChatFrame1Tab RightButton"

-- Ölçüler sekme haplarına göre seçildi (Tabs.lua): hap 18 piksel yüksek, sekmenin altından
-- 2 piksel yukarıda başlıyor (ortası alttan 11. piksel) ve sekme kenarından 2 piksel içeride
-- bitiyor. İki hap arasında 5 piksel boşluk var; + butonu da sonuncu haptan 5 piksel sonra
-- başlıyor ki sıranın devamı gibi görünsün.
local BUTTON_SIZE = 18
local ICON_SIZE = 12
local GAP_AFTER_TAB = 3
local PILL_CENTER_FROM_TAB_BOTTOM = 11
local POLL_INTERVAL = 0.2

-- Intent: + butonu sekmelerle aynı "cam" görünümde: koyu yarı saydam dolgu, kenarı sekmelerin
-- renksiz rengiyle çiziliyor. Saydamlık ayarı sekmelerle birlikte butonu da etkiliyor.
local FILL_COLOR = { 0.08, 0.09, 0.11 }
local FILL_ALPHA = { idle = 0.8, hover = 0.95 }
local BORDER_ALPHA = { idle = 0.5, hover = 0.9 }
local ICON_ALPHA = { idle = 0.6, hover = 1 }

local button
local hovering = false
local pendingApply = false
local lastX, lastY
local driver = CreateFrame("Frame")

-- Intent: Modern sekmeler kapalıysa (Blizzard sekmeleri) + butonu en sade haliyle, yuvarlak köşeli
-- kutu olarak kalıyor; açıksa seçilen sekme stilini izliyor.
local function GetButtonStyle()
	if not ns.db.modernTabs then
		return ns.TAB_STYLES.box, 1
	end
	return ns.GetTabStyle(), ns.db.tabOpacity
end

-- Intent: Hover efekti butonun kendi saydamlığıyla değil, dokularının rengiyle yapılıyor.
-- Güvenli düğmeler savaş sırasında eklenti kodundan değiştirilemiyor; dokular ise
-- değiştirilebiliyor. Böylece efekt ve stil değişimi savaşta da hatasız çalışıyor.
local function UpdateVisual()
	if not button then
		return
	end
	local style, opacity = GetButtonStyle()
	if button.styleFile ~= style.fill then
		ns.SetPiecesTexture(button.fill, style.fill)
		ns.SetPiecesTexture(button.border, style.border)
		button.styleFile = style.fill
	end

	-- "Alt çizgi" stilinde sekmelerin kutusu olmadığı için + da sadece simge olarak duruyor.
	local showShape = not style.underline
	ns.SetPiecesShown(button.fill, showShape)
	ns.SetPiecesShown(button.border, showShape)

	local state = hovering and "hover" or "idle"
	local neutral = ns.GetColor("colorNeutral")
	ns.SetPiecesColor(button.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], FILL_ALPHA[state] * opacity)
	ns.SetPiecesColor(button.border, neutral[1], neutral[2], neutral[3], BORDER_ALPHA[state] * opacity)
	button.icon:SetVertexColor(1, 1, 1, ICON_ALPHA[state])
end

-- Hızlı menü: sekme rengi
-- Intent: Her pencerenin sekmesine ayrı renk verilebiliyor. Blizzard'ın kendi renk seçicisi
-- açılıyor; renk değiştikçe sekme anında boyanıyor, "Cancel" eski rengi geri koyuyor.
-- Renkli sekmeler kapalıyken renk seçmek, renkleri görmek istendiği anlamına geldiği için o ayarı
-- da açıyoruz.
local GetWindowName = ns.GetWindowName

local function AddWindowColorSwatch(submenu, frame, name)
	local windowID = frame:GetID()
	local color = ns.GetTabColor(frame)
	local previous = ns.db.windowColors[windowID]
	local info = { r = color[1], g = color[2], b = color[3] }
	info.swatchFunc = function()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		ns.db.coloredTabs = true
		ns.SetWindowColor(windowID, ns.ToHexColor(r, g, b))
	end
	info.cancelFunc = function()
		ns.SetWindowColor(windowID, previous)
	end
	submenu:CreateColorSwatch(name, function()
		ColorPickerFrame:SetupColorPickerAndShow(info)
	end, info)
end

local function AddTabColorMenu(rootDescription)
	local submenu = rootDescription:CreateButton(L.TAB_COLORS_MENU)
	-- Blizzard'ın "açık pencere" tanımıyla aynı: ekranda görünen ya da sekme şeridine bağlı olan.
	for windowID = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local frame = _G["ChatFrame" .. windowID]
		local name = GetWindowName(windowID)
		if frame and name and (frame:IsShown() or frame.isDocked) then
			AddWindowColorSwatch(submenu, frame, name)
		end
	end
	submenu:CreateDivider()
	submenu:CreateButton(L.TAB_COLORS_RESET, function()
		ns.db.windowColors = {}
		ns:ApplyAll()
	end)
end

-- Hızlı menü: chat grubu
-- Intent: Gruba hangi pencerelerin gireceği burada seçiliyor; sadece şeride bağlı, sonradan
-- açılmış pencereler listeleniyor (Genel ve Combat Log sabit sekmeler, gruba giremiyor; neden
-- Group.lua'da yazıyor). En üstteki kutu tüm grubu bir tıkla kapatıp açıyor, üyelikler silinmiyor.
local function AddChatGroupMenu(rootDescription)
	local submenu = rootDescription:CreateButton(L.CHAT_GROUP_MENU)
	submenu:CreateCheckbox(L.CHAT_GROUP_SHOW, function()
		return ns.db.chatGroup
	end, function()
		ns:Set("chatGroup", not ns.db.chatGroup)
	end)
	submenu:CreateDivider()

	local listed = false
	for windowID = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local frame = _G["ChatFrame" .. windowID]
		local name = GetWindowName(windowID)
		if frame and name and frame.isDocked and not frame.isStaticDocked then
			listed = true
			submenu:CreateCheckbox(name, function()
				return ns.db.groupMembers[windowID] == true
			end, function()
				ns.db.groupMembers[windowID] = (not ns.db.groupMembers[windowID]) or nil
				ns:ApplyAll()
			end)
		end
	end
	if not listed then
		submenu:CreateTitle(L.CHAT_GROUP_EMPTY)
	end
end

local function AddTabStyleMenu(rootDescription)
	local submenu = rootDescription:CreateButton(L.TAB_STYLE)
	local function IsSelected(styleKey)
		return ns.db.tabStyle == styleKey
	end
	local function SetSelected(styleKey)
		ns:Set("tabStyle", styleKey)
	end
	for _, styleKey in ipairs(ns.TAB_STYLE_ORDER) do
		submenu:CreateRadio(L["TAB_STYLE_" .. styleKey:upper()], IsSelected, SetSelected, styleKey)
	end
end

-- Intent: Sağ tık menüsü ClearChat'in en çok kullanılan ayarlarını tek tıkla açıp kapatıyor.
-- Combat Log gizleme ayarı panelin içinde gözden kaçtığı için en üstte duruyor.
local function OpenQuickMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
		rootDescription:CreateTitle("ClearChat")
		local function AddToggle(label, key)
			rootDescription:CreateCheckbox(label, function()
				return ns.db[key]
			end, function()
				ns:Set(key, not ns.db[key])
			end)
		end
		AddToggle(L.HIDE_COMBAT_LOG, "hideCombatLog")
		AddToggle(L.SHOW_TIMESTAMPS, "showTimestamps")
		AddToggle(L.COLORED_TABS, "coloredTabs")
		AddToggle(L.FIT_TABS, "fitTabs")
		AddToggle(L.STYLE_EDITBOX, "styleEditBox")
		if ns.db.modernTabs then
			rootDescription:CreateDivider()
			AddChatGroupMenu(rootDescription)
			AddTabStyleMenu(rootDescription)
			AddTabColorMenu(rootDescription)
		end
		rootDescription:CreateDivider()
		rootDescription:CreateButton(L.OPEN_SETTINGS, function()
			ns.OpenSettings()
		end)
	end)
end

local function OnEnter(self)
	hovering = true
	UpdateVisual()
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.NEW_WINDOW_TOOLTIP_TITLE)
	GameTooltip:AddLine(L.NEW_WINDOW_TOOLTIP_LEFT, 1, 1, 1, true)
	GameTooltip:AddLine(L.NEW_WINDOW_TOOLTIP_RIGHT, 1, 1, 1, true)
	GameTooltip:Show()
end

local function OnLeave()
	hovering = false
	UpdateVisual()
	GameTooltip:Hide()
end

-- Intent: PostClick, güvenli düğmenin kendi işi (sol tıktaki /click) bittikten sonra çalışan
-- normal eklenti kodu. Sağ tık için düğmeye hiçbir güvenli eylem atanmadı, yani sağ tıkta
-- sadece bizim menümüz açılıyor.
local function OnPostClick(self, mouseButton)
	if mouseButton == "RightButton" then
		GameTooltip:Hide()
		OpenQuickMenu(self)
	end
end

local function CreateButton()
	button = CreateFrame("Button", "ClearChatNewWindowButton", UIParent, "SecureActionButtonTemplate")
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:SetFrameStrata("MEDIUM")
	-- Intent: Oyunun "tuşa basınca çalıştır" ayarı açıksa güvenli düğmeler fare bırakılınca değil
	-- basılınca çalışmak ister ve sadece bırakmayı dinleyen bir düğme hiç tepki vermez.
	-- useOnKeyDown=false ile düğme her zaman fare bırakılınca çalışıyor.
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	-- "*" öneki: Shift/Ctrl/Alt basılıyken de aynı eylem çalışsın.
	button:SetAttribute("*type1", "macro")
	button:SetAttribute("*macrotext1", OPEN_TAB_MENU_MACRO)

	local style = GetButtonStyle()
	button.fill = ns.CreatePill(button, style.fill, "BACKGROUND", 1)
	button.border = ns.CreatePill(button, style.border, "BACKGROUND", 2)
	button.styleFile = style.fill
	-- Hap yüksekliği genişliğe eşit olunca orta parça sıfır genişlikte kalıyor; kapsül stilinde
	-- şekil tam daire, kutu stilinde yuvarlak köşeli kare oluyor.
	ns.LayoutPill(button.fill, button, BUTTON_SIZE, 0, 0, 0)
	ns.LayoutPill(button.border, button, BUTTON_SIZE, 0, 0, 0)

	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetTexture(PLUS_TEXTURE)
	button.icon:SetSize(ICON_SIZE, ICON_SIZE)
	button.icon:SetPoint("CENTER")

	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	button:SetScript("PostClick", OnPostClick)
	button:Hide()
	UpdateVisual()
end

-- Sıradaki en sağdaki sekmeyi bulur. Gizlenmiş Combat Log sekmesi (ölçeği %1) atlanıyor.
-- Sekmeler şeride sığmayınca Blizzard bir taşma oku gösteriyor; o durumda + okun sağına geçiyor.
local function FindAnchor()
	local dock = GENERAL_CHAT_DOCK
	if dock.overflowButton and dock.overflowButton:IsShown() then
		return dock.overflowButton, true
	end
	local best, bestRight
	for _, frame in ipairs(dock.DOCKED_CHAT_FRAMES) do
		local tab = _G[frame:GetName() .. "Tab"]
		if tab and tab:IsVisible() and tab:GetScale() > 0.5 then
			local right = tab:GetRight()
			if right then
				right = right * tab:GetEffectiveScale()
				if not bestRight or right > bestRight then
					best, bestRight = tab, right
				end
			end
		end
	end
	return best, false
end

-- Intent: Buton chat sekmelerine değil, doğrudan ekrana (UIParent) bağlı ve konumu sayıyla
-- veriliyor. Güvenli bir düğme bir çerçeveye bağlanırsa o çerçeve de savaşta "kilitli" sayılır;
-- chat sekmelerini kilitlemek Blizzard'ın ve diğer eklentilerin sekme düzenini bozabilirdi.
-- Bedeli: konum savaş dışında, 0.2 saniyede bir kontrol edilerek güncelleniyor. Savaşta yeni bir
-- sekme açılırsa + butonu savaş bitince yerine kayıyor.
local function UpdatePosition()
	if not button or InCombatLockdown() then
		return
	end
	local anchor, isOverflow = FindAnchor()
	if not ns.db.newWindowButton or not anchor or not GeneralDockManager:IsVisible() then
		button:Hide()
		return
	end

	local anchorScale = anchor:GetEffectiveScale()
	local uiScale = UIParent:GetEffectiveScale()
	local right = anchor:GetRight()
	local centerY
	if isOverflow then
		local _, overflowCenterY = anchor:GetCenter()
		centerY = overflowCenterY
	else
		centerY = anchor:GetBottom() + PILL_CENTER_FROM_TAB_BOTTOM
	end
	local x = right * anchorScale / uiScale + GAP_AFTER_TAB + BUTTON_SIZE / 2
	local y = centerY * anchorScale / uiScale

	if not button:IsShown() then
		button:Show()
	end
	if lastX and math.abs(x - lastX) < 0.5 and math.abs(y - lastY) < 0.5 then
		return
	end
	lastX, lastY = x, y
	button:ClearAllPoints()
	button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

local function OnDriverUpdate(self, elapsed)
	self.elapsed = (self.elapsed or 0) + elapsed
	if self.elapsed < POLL_INTERVAL then
		return
	end
	self.elapsed = 0
	UpdatePosition()
end

function NewWindow:Init()
	-- Intent: Ayar savaş sırasında değiştirilirse ya da oyun savaşta yeniden yüklenirse güvenli
	-- düğme o an oluşturulamıyor/gösterilemiyor. İşi savaş bitimine erteliyoruz.
	driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	driver:SetScript("OnEvent", function()
		if pendingApply then
			NewWindow:Apply()
		end
	end)
end

function NewWindow:Apply()
	-- Görünüm (doku ve renkler) savaşta da değişebiliyor; sadece göster/gizle ve konum bekliyor.
	UpdateVisual()
	if InCombatLockdown() then
		pendingApply = true
		return
	end
	pendingApply = false
	if not button then
		CreateButton()
	end
	if ns.db.newWindowButton then
		lastX = nil
		driver:SetScript("OnUpdate", OnDriverUpdate)
		UpdatePosition()
	else
		driver:SetScript("OnUpdate", nil)
		button:Hide()
	end
end

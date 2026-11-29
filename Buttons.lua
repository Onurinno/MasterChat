local _, ns = ...

local Buttons = {}
ns:RegisterModule(Buttons)

-- Intent: Bir şeyi "gizlemek" için Hide() yerine görünmez bir ebeveyne taşıyoruz. Blizzard'ın
-- solma fonksiyonu (UIFrameFadeIn) her seferinde Show() çağırdığı için Hide() kalıcı olmaz;
-- gizli bir ebeveynin çocuğu ise Show() çağrılsa bile ekranda görünmez.
-- Ebeveyni UIParent: taşınan çerçeveler arayüz ölçeğini korusun, boyutları değişmesin.
local hiddenParent = CreateFrame("Frame", nil, UIParent)
hiddenParent:Hide()

-- Butonları sağ alt köşede tutan kutu ve köşenin chat çerçevesine göre konumu.
-- Intent: Chat'in sağ kenarında Blizzard'ın kaydırma çubuğu ve "en alta in" butonu var
-- (arka plan çerçevenin 15 piksel sağına taşıyor). Butonları onların dışına, chat'in sağ alt
-- köşesinin hemen yanına koyuyoruz ki mesaj yazılarının ve linklerin üstüne binip tıklamayı
-- engellemesinler. Kullanıcı ayarlardan kaydırma değerleriyle yerini ince ayarlayabilir.
local BASE_OFFSET_X = 18
local BASE_OFFSET_Y = -6
local BUTTON_GAP = 2
local FADE_SPEED = 6
local UPDATE_INTERVAL = 0.05

local holder
local savedState = {}

-- Intent: Apply her pencere değişikliğinde yeniden çalışıyor. Ebeveyn zaten doğruysa
-- SetParent'ı tekrar çağırmıyoruz; aynı ebeveyne yeniden bağlamak çerçeve katmanını
-- gereksiz yere sıfırlayabiliyor.
local function SetParentIfNeeded(frame, parent)
	if frame:GetParent() ~= parent then
		frame:SetParent(parent)
	end
end

-- Intent: Butonu köşeye taşımadan önce eski yerini, ebeveynini ve boyutunu saklıyoruz. Ayar
-- kapatılınca buton Blizzard'ın koyduğu yere ve boyuta birebir geri dönüyor.
local function SaveState(frame)
	if savedState[frame] then
		return
	end
	local width, height = frame:GetSize()
	local state = { parent = frame:GetParent(), points = {}, width = width, height = height }
	for index = 1, frame:GetNumPoints() do
		state.points[index] = { frame:GetPoint(index) }
	end
	savedState[frame] = state
end

local function RestoreState(frame)
	local state = savedState[frame]
	if not state then
		return
	end
	frame:SetParent(state.parent)
	frame:ClearAllPoints()
	for _, point in ipairs(state.points) do
		frame:SetPoint(unpack(point))
	end
	frame:SetSize(state.width, state.height)
	savedState[frame] = nil
end

-- Sade ikonlar
-- Intent: Blizzard'ın butonlarında koyu, yuvarlak bir arka plan dokusu ve üstünde simge var.
-- "Olabildiğince saydam" görünüm için arka planı (normal, basılı ve parlama dokuları) görünmez
-- yapıp sadece beyaz simgeyi bırakıyoruz. Dokuları silmek yerine saydamlıklarını sıfırlıyoruz;
-- ayar kapanınca saydamlığı geri açmak yetiyor.
local MINIMAL_BUTTON_SIZE = 20
local MINIMAL_ICON_SIZE = 16
local VOICE_ICON_DEFAULT_SIZE = 15 -- Blizzard'ın şablonundaki fixedIconWidth/Height değeri.
local CHAT_ICON_TEXTURE = ns.MEDIA_PATH .. "IconChat"

local menuIcon

local function GetMinimalButtons()
	return { ChatFrameMenuButton, ChatFrameChannelButton, ChatFrameToggleVoiceDeafenButton, ChatFrameToggleVoiceMuteButton }
end

local function SetButtonArtAlpha(button, alpha)
	local normal = button:GetNormalTexture()
	local pushed = button:GetPushedTexture()
	local highlight = button:GetHighlightTexture()
	if normal then
		normal:SetAlpha(alpha)
	end
	if pushed then
		pushed:SetAlpha(alpha)
	end
	if highlight then
		highlight:SetAlpha(alpha)
	end
end

local function IsMinimal()
	return ns.db.compactButtons and ns.db.minimalIcons
end

-- Intent: Chat menüsü butonunun simgesi arka planla tek bir doku olarak çizilmiş, ayırmak
-- mümkün değil. Bu yüzden onun için kendi beyaz konuşma balonumuzu çiziyoruz. Basınca 1 piksel
-- aşağı kayıyor ki tıklandığı hissedilsin.
local function GetMenuIcon()
	if menuIcon then
		return menuIcon
	end
	menuIcon = ChatFrameMenuButton:CreateTexture(nil, "OVERLAY")
	menuIcon:SetTexture(CHAT_ICON_TEXTURE)
	menuIcon:SetSize(MINIMAL_ICON_SIZE, MINIMAL_ICON_SIZE)
	menuIcon:SetPoint("CENTER")
	ChatFrameMenuButton:HookScript("OnMouseDown", function()
		menuIcon:SetPoint("CENTER", 0, -1)
	end)
	ChatFrameMenuButton:HookScript("OnMouseUp", function()
		menuIcon:SetPoint("CENTER", 0, 0)
	end)
	return menuIcon
end

local hookedEnter = {}

local function StyleButton(button, minimal)
	SetButtonArtAlpha(button, minimal and 0 or 1)

	-- Intent: Ses butonları durum değişince (sesli kanala girince) parlama dokusunu yeniden
	-- atayabiliyor. Fare üstüne geldiğinde saydamlığı yeniden sıfırlayarak eski parlamanın geri
	-- gelmesini engelliyoruz. HookScript Blizzard'ın kendi OnEnter'ını bozmaz, arkasından çalışır.
	if not hookedEnter[button] then
		hookedEnter[button] = true
		button:HookScript("OnEnter", function(self)
			if ns.active and IsMinimal() then
				SetButtonArtAlpha(self, 0)
			end
		end)
	end

	if minimal then
		button:SetSize(MINIMAL_BUTTON_SIZE, MINIMAL_BUTTON_SIZE)
	elseif savedState[button] then
		button:SetSize(savedState[button].width, savedState[button].height)
	end

	if button.Icon then
		local iconSize = minimal and MINIMAL_ICON_SIZE or VOICE_ICON_DEFAULT_SIZE
		button.Icon:SetSize(iconSize, iconSize)
		button.Icon:SetDesaturated(minimal)
	end
end

-- Sosyal buton
-- Intent: Sosyal butonun (arkadaş listesi) arkadaş simgesi de koyu yuvarlak arka planla tek bir
-- doku. Chat menüsündeki gibi o dokuyu görünmez yapıp yerine kendi beyaz arkadaş simgemizi
-- koyuyoruz. Simgemiz Blizzard'ın "grup bulundu" dokusunun (QueueButton) altında duruyor: biri
-- gruba çağırdığında Blizzard o dokuyu kısa bir süre gösteriyor ve bizim simgemizin üstünü
-- kapatıyor; bildirim bitince sade görünüm kendiliğinden geri geliyor.
-- Çevrimiçi arkadaş sayısı simgenin altına sığmadığı için sağ yanına taşınıyor.
local FRIENDS_ICON_TEXTURE = ns.MEDIA_PATH .. "IconFriends"
local socialIcon
local friendCountPoints

local function GetSocialIcon()
	if socialIcon then
		return socialIcon
	end
	local button = QuickJoinToastButton
	socialIcon = button:CreateTexture(nil, "BACKGROUND", nil, 1)
	socialIcon:SetTexture(FRIENDS_ICON_TEXTURE)
	socialIcon:SetSize(MINIMAL_ICON_SIZE, MINIMAL_ICON_SIZE)
	socialIcon:SetPoint("CENTER")
	button:HookScript("OnMouseDown", function()
		socialIcon:SetPoint("CENTER", 0, -1)
	end)
	button:HookScript("OnMouseUp", function()
		socialIcon:SetPoint("CENTER", 0, 0)
	end)
	return socialIcon
end

local function MoveFriendCount(button, minimal)
	local count = button.FriendCount
	if not count then
		return
	end
	if minimal then
		if not friendCountPoints then
			friendCountPoints = {}
			for index = 1, count:GetNumPoints() do
				friendCountPoints[index] = { count:GetPoint(index) }
			end
		end
		count:ClearAllPoints()
		count:SetPoint("LEFT", button, "RIGHT", -2, 0)
	elseif friendCountPoints then
		count:ClearAllPoints()
		for _, point in ipairs(friendCountPoints) do
			count:SetPoint(unpack(point))
		end
		friendCountPoints = nil
	end
end

local function StyleSocialButton(minimal)
	local button = QuickJoinToastButton
	if not button then
		return
	end
	StyleButton(button, minimal)
	-- Blizzard fareye basınca bu dokuya SetAtlas ile yeni resim veriyor; saydamlık SetAtlas'tan
	-- etkilenmediği için bir kez sıfırlamak yetiyor.
	if button.FriendsButton then
		button.FriendsButton:SetAlpha(minimal and 0 or 1)
	end
	MoveFriendCount(button, minimal)
	if minimal then
		GetSocialIcon():Show()
	elseif socialIcon then
		socialIcon:Hide()
	end
end

local function ApplyMinimalIcons()
	local minimal = IsMinimal()
	for _, button in ipairs(GetMinimalButtons()) do
		if button then
			StyleButton(button, minimal)
		end
	end
	if minimal then
		GetMenuIcon():Show()
	elseif menuIcon then
		menuIcon:Hide()
	end
	StyleSocialButton(minimal and not ns.db.hideSocialButton)
end

-- Köşedeki sıralama, alttan yukarıya. Sesli sohbet düğmeleri sadece bir ses kanalındayken
-- görünür; boşluk kalmasın diye en üste konuyorlar.
local function GetStackOrder()
	local order = {}
	-- Chat'i gizle butonu (HideChat.lua) chat açıkken dizinin en altında duruyor.
	if ns.hideChatButton and ns.IsHideButtonStacked() then
		table.insert(order, ns.hideChatButton)
	end
	table.insert(order, ChatFrameMenuButton)
	table.insert(order, ChatFrameChannelButton)
	if not ns.db.hideSocialButton then
		table.insert(order, QuickJoinToastButton)
	end
	table.insert(order, ChatFrameToggleVoiceDeafenButton)
	table.insert(order, ChatFrameToggleVoiceMuteButton)
	return order
end

-- Intent: Fare kontrolü saniyede 20 kez çalışıyor. Her seferinde yeni liste üretip çöp
-- toplayıcıyı yormamak için liste sadece Apply'da (ayar ya da pencere değişince) yenileniyor.
local currentStack = {}

local function IsAnyButtonHovered()
	for _, button in ipairs(currentStack) do
		if button and button:IsVisible() and button:IsMouseOver() then
			return true
		end
	end
	-- Intent: Chat menüsü açıkken fare menünün üstüne gider; buton o sırada sönükleşmesin.
	if ChatFrameMenuButton.IsMenuOpen and ChatFrameMenuButton:IsMenuOpen() then
		return true
	end
	return false
end

-- Intent: Fare üstüne gelince yumuşak açılıp kapanan saydamlık. Olaylarla (OnEnter/OnLeave)
-- yapmak yerine saniyede 20 kez kısa bir kontrol yapıyoruz, çünkü menü açıkken ve butonlar
-- arasında gezerken OnLeave yanlış anda tetikleniyor. Kontrol çok ucuz (birkaç IsMouseOver).
local function OnHolderUpdate(self, elapsed)
	self.elapsed = (self.elapsed or 0) + elapsed
	if self.elapsed < UPDATE_INTERVAL then
		return
	end
	local delta = self.elapsed
	self.elapsed = 0

	local target = IsAnyButtonHovered() and 1 or ns.db.buttonIdleAlpha
	local current = self:GetAlpha()
	if math.abs(target - current) < 0.01 then
		if current ~= target then
			self:SetAlpha(target)
		end
		return
	end
	local step = delta * FADE_SPEED
	if target > current then
		self:SetAlpha(math.min(target, current + step))
	else
		self:SetAlpha(math.max(target, current - step))
	end
end

local function PositionHolder()
	holder:ClearAllPoints()
	holder:SetPoint(
		"BOTTOMLEFT",
		ChatFrame1,
		"BOTTOMRIGHT",
		BASE_OFFSET_X + ns.db.buttonOffsetX,
		BASE_OFFSET_Y + ns.db.buttonOffsetY
	)
end

local function StackButtons()
	currentStack = GetStackOrder()
	local previous
	for _, button in ipairs(currentStack) do
		if button then
			SaveState(button)
			SetParentIfNeeded(button, holder)
			button:ClearAllPoints()
			if previous then
				button:SetPoint("BOTTOM", previous, "TOP", 0, BUTTON_GAP)
			else
				button:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
			end
			previous = button
		end
	end
end

local function RestoreButtons()
	RestoreState(ChatFrameMenuButton)
	RestoreState(ChatFrameChannelButton)
	RestoreState(ChatFrameToggleVoiceDeafenButton)
	RestoreState(ChatFrameToggleVoiceMuteButton)
	if not ns.db.hideSocialButton then
		RestoreState(QuickJoinToastButton)
	end
end

local function ApplySideColumns(compact)
	ns.ForEachChatFrame(function(frame)
		local column = frame.buttonFrame
		if column then
			SetParentIfNeeded(column, compact and hiddenParent or frame)
		end
	end)
end

-- Intent: Chat'in sağ kenarındaki kaydırma çubuğu. Gizlemek için sol sütundaki gibi görünmez
-- ebeveyne taşıyoruz: Blizzard mesaj sayısına göre çubuğa Show/SetShown çağırıyor ve fare
-- gelince UIFrameFadeIn ile açıyor; gizli ebeveynin çocuğu bunların hiçbiriyle görünmüyor.
-- Fare tekerleğiyle kaydırma chat penceresinin kendisinde olduğu için çalışmaya devam ediyor.
-- Yazı kutusu sağ kenarını çubuğa göre hizalıyor; konum bağlantıları ebeveynden bağımsız olduğu
-- için kutunun genişliği değişmiyor. "En alta in" oku ayrı bir buton, o yerinde kalıyor.
local function ApplyScrollBars()
	local show = ns.db.showScrollBar
	ns.ForEachChatFrame(function(frame)
		local scrollBar = frame.ScrollBar
		if scrollBar then
			SetParentIfNeeded(scrollBar, show and frame or hiddenParent)
		end
	end)
end

-- "En alta in" oku
-- Intent: Chat'in sağ altındaki çift aşağı ok, yukarı kaydırılmışken en yeni mesaja dönmek için
-- var. En alttayken işe yaramıyor ama Blizzard fare chat'in üstüne gelince onu yine gösteriyor.
-- En alttayken oku görünmez ebeveyne taşıyoruz, yukarı kaydırılınca geri koyuyoruz. Kaydırma her
-- değiştiğinde Blizzard SetScrollOffset'i çağırıyor (tekerlek, yeni mesaj, en alta inme);
-- hooksecurefunc onun arkasından çalışıyor ve Blizzard'ın kaydırmasına karışmıyor. Okun yanıp
-- sönmesi ve fareyle belirmesi Blizzard'ın kendi kodunda kalıyor.
local scrollHooked = {}

local function UpdateBottomArrow(frame)
	local arrow = frame.ScrollToBottomButton
	if not arrow then
		return
	end
	local atBottom = frame.GetScrollOffset and frame:GetScrollOffset() == 0
	local hide = ns.active and ns.db.hideBottomArrow and atBottom
	SetParentIfNeeded(arrow, hide and hiddenParent or frame)
end

local function ApplyBottomArrows()
	ns.ForEachChatFrame(function(frame)
		if not frame.ScrollToBottomButton then
			return
		end
		if not scrollHooked[frame] and frame.SetScrollOffset then
			scrollHooked[frame] = true
			hooksecurefunc(frame, "SetScrollOffset", UpdateBottomArrow)
		end
		UpdateBottomArrow(frame)
	end)
end

local function ApplySocialButton()
	if not QuickJoinToastButton then
		return
	end
	if ns.db.hideSocialButton then
		SaveState(QuickJoinToastButton)
		SetParentIfNeeded(QuickJoinToastButton, hiddenParent)
	elseif not ns.db.compactButtons then
		RestoreState(QuickJoinToastButton)
	end
end

function Buttons:Init()
	-- Intent: Kutu GeneralDockManager'a bağlı. ChatFrame1'e bağlasaydık başka bir sekme
	-- seçildiğinde ChatFrame1 gizlenir ve butonlar da kaybolurdu. GeneralDockManager hep görünür
	-- ve Blizzard tam ekran pencerelerde onu chat ile birlikte taşıyor.
	holder = CreateFrame("Frame", "MasterChatButtonHolder", GeneralDockManager)
	holder:SetFrameStrata("MEDIUM")
	holder:SetSize(32, 32)
	holder:SetAlpha(ns.db.buttonIdleAlpha)
	holder:SetScript("OnUpdate", OnHolderUpdate)
end

function Buttons:Apply()
	local compact = ns.db.compactButtons

	-- Sıra önemli: sol sütunu gizlemeden önce içindeki butonları dışarı taşımalıyız, yoksa
	-- sütunla birlikte onlar da kaybolur.
	if compact then
		StackButtons()
		PositionHolder()
		-- Chat gizliyken köşe butonları da chat'le birlikte gizli (HideChat.lua).
		holder:SetShown(not ns.IsChatHidden())
	else
		RestoreButtons()
		holder:Hide()
	end

	-- Intent: İkon stili, butonlar yerleştikten sonra uygulanıyor; boyut değişimi StackButtons'un
	-- kurduğu dizilimi bozmuyor çünkü butonlar birbirine alt-orta noktalarından bağlı.
	ApplyMinimalIcons()
	ApplySocialButton()
	ApplySideColumns(compact)
	ApplyScrollBars()
	ApplyBottomArrows()
end

local _, ns = ...

local Buttons = {}
ns:RegisterModule(Buttons)

-- Intent: Bir şeyi "gizlemek" için Hide() yerine görünmez bir ebeveyne taşıyoruz. Blizzard'ın
-- solma fonksiyonu (UIFrameFadeIn) her seferinde Show() çağırdığı için Hide() kalıcı olmaz;
-- gizli bir ebeveynin çocuğu ise Show() çağrılsa bile ekranda görünmez.
local hiddenParent = CreateFrame("Frame")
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

local function SaveState(frame)
	if savedState[frame] then
		return
	end
	local state = { parent = frame:GetParent(), points = {} }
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
	savedState[frame] = nil
end

-- Köşedeki sıralama, alttan yukarıya. Sesli sohbet düğmeleri sadece bir ses kanalındayken
-- görünür; boşluk kalmasın diye en üste konuyorlar.
local function GetStackOrder()
	local order = { ChatFrameMenuButton, ChatFrameChannelButton }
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
	holder = CreateFrame("Frame", "SadeChatButtonHolder", GeneralDockManager)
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
		holder:Show()
	else
		RestoreButtons()
		holder:Hide()
	end

	ApplySocialButton()
	ApplySideColumns(compact)
end

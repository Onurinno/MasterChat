local _, ns = ...
local L = ns.L

local Controller = {}
ns:RegisterModule(Controller)

-- Intent (oyuncu isteği, 2026-11-30): "Controller ayarı açıksa chat tamamen controller ile
-- kontrol edilebilir olsun, özellikle Master Controller ile."
--
-- Oyunun kendi kumanda desteği (WoW Forever, kumanda modu açıkken): Yazmaya başlayınca
-- (OPENCHAT tuşu) Blizzard chat'e kumanda odağı veriyor ve şu tuşları kendisi bağlıyor
-- (Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua: CreateFooter ve
-- FloatingChatFrameDockMixin:SetUpGamepad):
--   LB / RB: önceki / sonraki sekme. Grup noktaları gerçek Blizzard sekmeleri olduğu için
--            (Group.lua) onlar da bu sırayla geziliyor.
--   X: kanallar, Y: sekme menüsü, A: gönder, B: çık. Sol çubuk mesajları kaydırıyor.
-- Bunlara dokunmuyoruz; Blizzard'ın kodu olduğu gibi çalışıyor.
--
-- Bu dosyanın ekledikleri:
--   1. Master Controller'ın seçici listesinde "Araçlar > Master ClearChat" başlığı.
--   2. Tuş atama menüsü (Bindings.xml) ve makrolar için iki eylem: chat'i gizle / göster,
--      Master ClearChat menüsü.
--   3. Kumanda gezinmesi: Master ClearChat'in kendi pencereleri (hızlı panel, grup penceresi)
--      açıkken D-pad satır seçiyor, A çalıştırıyor, B kapatıyor.
--   4. Chat stili ipucu (imleç yazı kutusunda kalıyor hatası).

-------------------------------------------------------------------------------
-- Kumanda modu
-------------------------------------------------------------------------------

-- Intent: İstemcinin kumanda arayüzü var mı (WoW Forever'da var). Ayar panelindeki kumanda
-- bölümü ve hızlı paneldeki kumandaya özel satırlar buna bakıyor; kumanda arayüzü olmayan
-- istemcide işe yaramayacak seçenek gösterilmiyor.
function ns.HasGamepadUI()
	return type(InputUtil) == "table" and type(InputUtil.IsGamepadUIEnabled) == "function"
end

-- Kaynak (Gethe/wow-ui-source, forever dalı, Blizzard_SharedXML/Mainline/InputUtil.lua):
-- IsGamepadUIEnabled = C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad.
-- Yani kumandanın takılı olması değil, oyunun "kumanda arayüzü" ayarı.
function ns.IsGamepadUI()
	return ns.HasGamepadUI() and InputUtil.IsGamepadUIEnabled() == true
end

-- Intent: Kumanda gezinmesi ayardan kapatılabiliyor. Başka bir kumanda eklentisi aynı tuşları
-- isterse oyuncu Master ClearChat'in pencerelerini fareyle kullanmaya dönebilsin.
function ns.IsPadNavigationOn()
	return ns.active and ns.db.controllerNavigation and ns.IsGamepadUI()
end

-------------------------------------------------------------------------------
-- Kumanda gezinmesi
-------------------------------------------------------------------------------

-- Intent: Yöntem Master Controller'ın kendi pencerelerinde oyunda denenmiş olanı
-- (MasterController UI/Kit.lua): pencere açıkken kumanda tuşlarını kendisi okuyor
-- (EnableGamePadButton + OnGamePadButtonDown), modal bir menü gibi. Oyunun pencere gezinmesine
-- (SmartNavigation) ve tuş takımlarına (InputBindingManager) kayıt olmuyoruz: ikisi de Blizzard'ın
-- korumalı kumanda kodu ve eklenti kodundan dokunulunca "blocked" uyarısı çıkıyordu
-- (QuickPanel.lua başlığı).
--
-- Klavyeyi açmıyoruz (EnableKeyboard yok); klavye tuşları oyuna gitmeye devam ediyor. Kumanda
-- tuşları pencere açıkken oyuna geçmiyor: bunu çerçevenin "tuşu geçir" bayrağı belirliyor
-- (SetPropagateKeyboardInput, kumanda tuşları için de geçerli) ve varsayılanı kapalı. O bayrağı
-- hiç değiştirmiyoruz; savaşta değiştirilemiyor (API belgesi: HasRestrictions).
-- EnableGamePadButton sadece korumalı çerçevelerde savaşta kısıtlı; bizim pencerelerimiz düz
-- çerçeve, yani savaşta açılınca da çalışıyor. Yine de savaş başlayınca pencereler kapanıyor:
-- kumanda tuşlarını tutan bir pencere açık kalırsa oyuncu yeteneklerine basamazdı.
--
-- Tuşlar (Master Controller'ın pencereleriyle aynı şema):
--   D-pad yukarı / sol: önceki satır, aşağı / sağ: sonraki satır
--   A: çalıştır (yazı kutusunda yazmaya başla), B: kapat
local PAD_PREVIOUS = { PADDUP = true, PADDLEFT = true }
local PAD_NEXT = { PADDDOWN = true, PADDRIGHT = true }
local PAD_ACCEPT = "PAD1"
local PAD_BACK = "PAD2"

local HIGHLIGHT_COLOR = { 0.3, 0.65, 1 }
local HIGHLIGHT_FILL_ALPHA = 0.14
local HIGHLIGHT_BORDER_ALPHA = 0.95
local HIGHLIGHT_CORNER = 6

local navigators = {}

local Navigator = {}
Navigator.__index = Navigator

-- Satırlar pencerenin doğrudan çocukları; pencere açıkken kendi "gösteriliyor" bayrakları
-- yetiyor. IsVisible pencerenin açılış anında (OnShow) henüz doğru cevap vermeyebiliyor.
local function IsUsable(widget)
	if not widget:IsShown() then
		return false
	end
	return not (widget.IsEnabled and not widget:IsEnabled())
end

function Navigator:Items()
	local items = {}
	for _, widget in ipairs(self.getItems()) do
		if IsUsable(widget) then
			table.insert(items, widget)
		end
	end
	return items
end

-- Intent: Seçili satırın etrafında mavi bir çerçeve. İşaret kutusunun yazısı kutunun sağında
-- durduğu için çerçeve pencerenin sağ kenarına kadar uzuyor. Konum ekran koordinatıyla değil
-- bağlantı noktalarıyla veriliyor; pencere açıldığı karede düzen henüz hesaplanmamış olabiliyor.
function Navigator:Place(items)
	local widget = items[self.index]
	local highlight = self.highlight
	if not widget then
		highlight:Hide()
		return
	end
	highlight:ClearAllPoints()
	local objectType = widget:GetObjectType()
	if objectType == "CheckButton" then
		local _, _, _, offsetX = widget:GetPoint(1)
		local width = self.frame:GetWidth() - (offsetX or 0) - 6
		highlight:SetPoint("TOPLEFT", widget, "TOPLEFT", -4, 2)
		highlight:SetPoint("BOTTOMRIGHT", widget, "BOTTOMLEFT", width, -2)
	elseif objectType == "EditBox" then
		-- InputBoxTemplate kenar dokusunu kutunun 5 piksel soluna taşıyor.
		highlight:SetPoint("TOPLEFT", widget, "TOPLEFT", -9, 3)
		highlight:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 3, -3)
	else
		highlight:SetPoint("TOPLEFT", widget, "TOPLEFT", -4, 4)
		highlight:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 4, -4)
	end
	highlight:SetFrameLevel(self.frame:GetFrameLevel() + 20)
	highlight:Show()
end

function Navigator:Refresh()
	if not self.active then
		return
	end
	local items = self:Items()
	if self.index > #items then
		self.index = #items
	end
	if self.index < 1 then
		self.index = 1
	end
	self:Place(items)
end

-- Pencere her açıldığında (ya da açıkken baştan dizildiğinde) seçim başa dönüyor.
function Navigator:Reset()
	self.index = self.initial and self.initial() or 1
	self:Refresh()
end

function Navigator:Start()
	if not ns.IsPadNavigationOn() or not self.frame.EnableGamePadButton then
		self:Stop()
		return
	end
	if not self.active then
		self.frame:EnableGamePadButton(true)
		self.active = true
	end
	self:Reset()
end

function Navigator:Stop()
	if self.active and self.frame.EnableGamePadButton then
		self.frame:EnableGamePadButton(false)
	end
	self.active = false
	self.highlight:Hide()
end

function Navigator:Move(step)
	local items = self:Items()
	if #items == 0 then
		return
	end
	-- Yazı kutusundan başka satıra geçince yazma bitiyor; yoksa kumanda satır değiştirirken
	-- klavye hâlâ kutuya yazardı.
	local current = items[self.index]
	if current and current:GetObjectType() == "EditBox" and current:HasFocus() then
		current:ClearFocus()
	end
	self.index = ((self.index - 1 + step) % #items) + 1
	self:Place(items)
end

function Navigator:Accept()
	local items = self:Items()
	local widget = items[self.index]
	if not widget then
		return
	end
	if widget:GetObjectType() == "EditBox" then
		widget:SetFocus()
		widget:HighlightText()
	else
		widget:Click()
	end
	-- Tıklama pencereyi kapatmış ya da baştan dizmiş olabilir (örneğin bir grup silindi).
	if self.active and self.frame:IsShown() then
		self:Refresh()
	end
end

function Navigator:OnPad(button)
	if not self.active then
		return
	end
	if PAD_PREVIOUS[button] then
		self:Move(-1)
	elseif PAD_NEXT[button] then
		self:Move(1)
	elseif button == PAD_ACCEPT then
		self:Accept()
	elseif button == PAD_BACK then
		self.frame:Hide()
	end
end

local function CreateHighlight(frame)
	local highlight = CreateFrame("Frame", nil, frame)
	highlight:EnableMouse(false)
	highlight.fill = ns.CreateBox(highlight, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	highlight.border = ns.CreateBox(highlight, ns.MEDIA_PATH .. "TabBorder", "OVERLAY", 1)
	ns.LayoutBox(highlight.fill, highlight, HIGHLIGHT_CORNER)
	ns.LayoutBox(highlight.border, highlight, HIGHLIGHT_CORNER)
	local r, g, b = HIGHLIGHT_COLOR[1], HIGHLIGHT_COLOR[2], HIGHLIGHT_COLOR[3]
	ns.SetPiecesColor(highlight.fill, r, g, b, HIGHLIGHT_FILL_ALPHA)
	ns.SetPiecesColor(highlight.border, r, g, b, HIGHLIGHT_BORDER_ALPHA)
	highlight:Hide()
	return highlight
end

-- frame: Master ClearChat'in kendi penceresi. getItems: sıralı satır listesini döndürüyor
-- (düğme, işaret kutusu, yazı kutusu); görünmeyen ve kapalı olanlar atlanıyor.
-- initial: isteğe bağlı, pencere açılınca seçilecek satırın sırası.
function ns.AttachPadNavigation(frame, getItems, initial)
	local nav = setmetatable({ frame = frame, getItems = getItems, initial = initial, index = 1, active = false }, Navigator)
	nav.highlight = CreateHighlight(frame)
	frame:HookScript("OnShow", function()
		nav:Start()
	end)
	frame:HookScript("OnHide", function()
		nav:Stop()
	end)
	if frame.EnableGamePadButton then
		frame:SetScript("OnGamePadButtonDown", function(_, button)
			nav:OnPad(button)
		end)
	end
	table.insert(navigators, nav)
	return nav
end

local combatWatcher = CreateFrame("Frame")
combatWatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
combatWatcher:SetScript("OnEvent", function()
	for _, nav in ipairs(navigators) do
		if nav.active then
			nav.frame:Hide()
		end
	end
end)

-------------------------------------------------------------------------------
-- Tuşa atanabilen eylemler
-------------------------------------------------------------------------------

-- Intent: Tuş atama menüsü (Bindings.xml) ve makrolar (/run MasterClearChat.ToggleChat()) için
-- tek açık global. Gövdeler sadece Master ClearChat'in kendi işini yapıyor.
MasterClearChat = {
	ToggleChat = function()
		if ns.active then
			ns.ToggleChatHidden()
		end
	end,
	ToggleMenu = function()
		if ns.active then
			ns.ToggleQuickPanel()
		end
	end,
}

-- Intent: Master Controller bir eyleme "click" türüyle bağlanınca tuşa basıldığında düğmeye
-- adıyla tıklıyor (MasterController Bars/Engine.lua). Menü için ekranda düğme olmadığından
-- görünmeyen bir düğme açıyoruz. Dosya yüklenirken oluşturuluyor: Master Controller tuşları
-- girişte bağlarken düğmeyi adıyla arıyor (_G[target]) ve bu, bizim giriş kurulumumuzdan önce
-- olabiliyor. Simgesini Master Controller mcIcon alanından okuyor.
-- Tuş basılınca ve bırakılınca ayrı ayrı tıklama geliyor; sadece bırakmayı dinliyoruz ki menü
-- açılıp hemen kapanmasın.
local menuButton = CreateFrame("Button", "MasterChatMenuButton", UIParent)
menuButton:RegisterForClicks("AnyUp")
menuButton.mcIcon = ns.MEDIA_PATH .. "Logo"
menuButton:SetScript("OnClick", function()
	MasterClearChat.ToggleMenu()
end)
menuButton:Hide()

-------------------------------------------------------------------------------
-- Master Controller
-------------------------------------------------------------------------------

-- Intent: Master Controller (aynı ailenin kumanda eklentisi) seçici listesinin "Araçlar"
-- sayfasında eylemleri başlık başlık gösteriyor; bunun kapısı MasterController.RegisterAssignable
-- (MasterController Core/Modules.lua). Master ClearChat oraya kendi başlığıyla giriyor; oyuncu
-- chat'le ilgili her şeyi tek yerde bulup kumandanın bir tuşuna koyabiliyor.
--   * Chat'e yaz, cevap ver, kaydır, en yeniye in: Blizzard'ın kendi tuş komutları ("command").
--     Master Controller tuşu doğrudan o komuta bağlıyor; çalışan kod Blizzard'ın kendi kodu.
--     Kaydırma komutları Master Controller'ın kendi listesinde yoktu.
--   * Chat'i gizle / göster ve Master ClearChat menüsü: bizim adlı düğmelerimiz ("click").
-- Master Controller yüklü değilse ya da bu kapı değişmişse sessizce atlanıyor. TOC'taki
-- OptionalDeps, Master Controller'ın bizden önce yüklenmesini sağlıyor.
local function CommandAction(label, binding, icon)
	return {
		label = label,
		icon = icon,
		desc = function()
			return { kind = "command", binding = binding, label = L[label] }
		end,
	}
end

local function ClickAction(label, target, icon)
	return {
		label = label,
		icon = icon,
		desc = function()
			return { kind = "click", target = target, label = L[label] }
		end,
	}
end

local CONTROLLER_ACTIONS = {
	CommandAction("MC_OPEN_CHAT", "OPENCHAT", "Interface\\Icons\\INV_Letter_15"),
	CommandAction("MC_REPLY", "REPLY", "Interface\\Icons\\INV_Letter_15"),
	CommandAction("MC_PAGE_UP", "CHATPAGEUP", "Interface\\Icons\\misc_arrowlup"),
	CommandAction("MC_PAGE_DOWN", "CHATPAGEDOWN", "Interface\\Icons\\misc_arrowdown"),
	CommandAction("MC_NEWEST", "CHATBOTTOM", "Interface\\Icons\\misc_arrowdown"),
	ClickAction("MC_TOGGLE_CHAT", "MasterChatHideButton", ns.MEDIA_PATH .. "IconEyeOff"),
	ClickAction("MC_MENU", "MasterChatMenuButton", ns.MEDIA_PATH .. "Logo"),
	-- Düğme Letters.lua'da (o dosya bundan sonra yükleniyor; Master Controller düğmeyi adıyla
	-- tuşları bağlarken, girişte arıyor).
	ClickAction("MC_LETTER", "MasterChatLetterButton", ns.MEDIA_PATH .. "IconLetter"),
}

local function IsActive()
	return ns.active
end

local masterController = _G.MasterController
if type(masterController) == "table" and type(masterController.RegisterAssignable) == "function" then
	for _, action in ipairs(CONTROLLER_ACTIONS) do
		local labelKey = action.label
		masterController.RegisterAssignable({
			group = ns.DISPLAY_NAME,
			label = function()
				return L[labelKey]
			end,
			icon = action.icon,
			desc = action.desc,
			shown = IsActive,
		})
	end
end

-------------------------------------------------------------------------------
-- Chat stili ipucu
-------------------------------------------------------------------------------

-- Intent (hata bildirimi): "Bir şey yazıp Enter'a basınca imleç yazı kutusunda kalıyor."
-- Kanıt: WoW Forever'ın kodu (Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua, ClearChat):
-- chat stili "IM" iken kumanda modu açıksa Blizzard mesajı gönderdikten sonra kutuyu bilerek
-- açık ve odakta bırakıyor (kumandayla art arda yazabilmek için); kutu B ya da Esc ile kapanıyor.
-- Retail'de bu dal yok, orada kutu gönderince kapanıyor. "Classic" stilde Forever da kutuyu
-- gönderince kapatıyor.
-- Neden eklenti kendisi düzeltmiyor: Kutunun odağını eklenti kodundan bırakmak (ClearFocus) ya
-- da chat stilini eklentiden değiştirmek (SetCVar) Blizzard'ın kumanda odağı kodunu
-- (FrameControlsManager) eklenti eliyle çalıştırıyor; menülerde yaşadığımız "blocked" uyarısının
-- aynısı çıkar. Oyuncu ayarı oyunun kendi menüsünden değiştirince her şey Blizzard'ın kodunda
-- kalıyor. Bu yüzden eklenti yolu gösteriyor: girişte bir kez sohbete yazıyor, hızlı panelde de
-- duruyor.
local TIP_DELAY = 5

function ns.ShouldSuggestClassicStyle()
	return ns.IsGamepadUI() and GetCVar("chatStyle") == "im"
end

function Controller:Init()
	if ns.db.chatStyleTipShown or not ns.ShouldSuggestClassicStyle() then
		return
	end
	-- Giriş mesajlarının arasında kaybolmasın diye biraz sonra yazılıyor.
	C_Timer.After(TIP_DELAY, function()
		if ns.ShouldSuggestClassicStyle() then
			ns.Print(L.CHAT_STYLE_TIP)
			ns.db.chatStyleTipShown = true
		end
	end)
end

function Controller:Apply()
	-- Ayar kapatıldıysa açık pencerenin kumandayı tutmayı bırakması lazım.
	for _, nav in ipairs(navigators) do
		if nav.active and not ns.IsPadNavigationOn() then
			nav:Stop()
		end
	end
end

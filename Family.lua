local addonName, ns = ...
local L = ns.L

-- Intent (oyuncu, 2026-12-07: "Master clearchat ayarlarını da master forever ortak ayarları
-- içine taşıyalım"): Master Forever ailesinden bir eklenti yüklüyken (Master Controller, Master
-- Bars, Master Skins...) Master ClearChat'in ayarları ailenin ortak ayar penceresinde, kendi
-- başlığı altında duruyor. O pencere ailenin kendi penceresi: kumandayla da gezilir, fare /
-- klavye kipinde masaüstü düzenine geçer, arama kutusu ve dil seçimi var. Aile yokken (retail
-- dahil) hiçbir şey değişmez: ayarlar oyunun Ayarlar > AddOns panelinde (Settings.lua).
--
-- Master ClearChat ailenin ortak çekirdeğini (MasterCore) taşımıyor; kendi deposu, retail'de de
-- çalışıyor. Aileye çekirdeğin paylaşılan global tablosundan giriyor (fısıltı mektuplarının
-- düzenleme kipine girdiği yol, Letters.lua). Kullanılan sözleşme (MasterController deposu,
-- MasterCore/Loader.lua ve UI/Settings.lua, UI/Kit.lua):
--   MasterCore.RegisterSettingsGroup({ id, title, order, pages })   sol menüde başlık
--   MasterCore.RegisterSettingsPageFor(eklenti, { id, title, group, build })   sayfa
--   MasterCore.LOCALES.tr / .en   pencerenin okuduğu metin tabloları (anahtar -> metin)
--   MasterCore.L   seçili dile bakan vekil
--   MasterCore.Settings.OpenAddon / ToggleAddon / Close, Settings.window
--   sayfa: AddHeader, AddNote, AddToggle, AddChoice, AddSlider, AddAction, AddInfo;
--   satır: ShowWhen(fn) (koşul false iken satır görünmez)
-- Pencere girişte bir kez kuruluyor ve sayfaları o an okuyor; bu yüzden kayıt girişten önce,
-- eklentiler yüklenirken yapılıyor (her ADDON_LOADED'da çekirdek var mı diye bakılıyor: Master
-- ClearChat alfabede ailenin çoğundan önce yükleniyor). Pencere çoktan kurulduysa kayıt
-- yapılmıyor ve oyunun paneli kalıyor.
--
-- Alternatifler: çekirdeği Master ClearChat'e gömmek (retail'de çalışan, tek dosyalık bir
-- eklentiye ailenin bütün çekirdeği; iki depoda sürüm eşlemesi) ve oyunun panelini aile
-- yüklüyken de tam bırakmak (aynı ayarın iki ayrı penceresi). İkisi de seçilmedi.
--
-- Bağımlı ayarlar oyunun panelinde gri duruyordu; burada üst ayar kapalıyken satır hiç
-- görünmüyor (ShowWhen). Renk kutusu ortak pencerede yok: renk satırı rengi adının yanında
-- küçük bir kareyle gösteriyor, düğmesi oyunun renk seçicisini açıyor. Kumanda arayüzünde
-- oyunun pencerelerini eklenti kodundan açmıyoruz (QuickPanel.lua'daki kanıt); renk satırları
-- o kipte görünmüyor, yerine bir not var.

local Family = {}
ns.Family = Family

local GROUP_ID = "master_clearchat"
-- Sol menüdeki yer: ailenin eklentilerinden sonra (Master Skins 510 ... Master Bars 560).
local GROUP_ORDER = 570
local PAGE_TABS, PAGE_WINDOW, PAGE_CONTROLLER, PAGE_LETTERS = "mcc_tabs", "mcc_window", "mcc_controller", "mcc_letters"

local registered = false

local function Core()
	local core = _G.MasterCore
	if type(core) == "table" and type(core.RegisterSettingsPageFor) == "function"
		and type(core.RegisterSettingsGroup) == "function" and type(core.LOCALES) == "table" then
		return core
	end
	return nil
end

-- Ailenin ayar penceresi kurulmuş mu (sayfalarımız içinde mi).
local function SharedSettings()
	local core = Core()
	local settings = core and core.Settings
	if registered and type(settings) == "table" and settings.window and type(settings.OpenAddon) == "function" then
		return settings
	end
	return nil
end

function Family.IsRegistered()
	return registered
end

-- Intent (yayın öncesi denetim, 2026-12-07; ailenin eski sürümlerinin çekirdeğiyle denendi):
-- ailenin 2 Aralık 2026'dan eski sürümünde (Master Controller 0.4.0, çekirdek 2) kayıt kapıları
-- var ama ortak pencere yok (Settings.OpenAddon yok, pencere MC'nin kendi penceresi). Kayıt
-- girişten önce yapıldığı için o an bilinemiyor; Master ClearChat'i güncelleyip aileyi eski
-- bırakan oyuncuda oyunun panelinde sadece yönlendirme kalıyor, /mcc de hiçbir yere
-- varmıyordu. Girişten sonra (pencere kurulmuş olmalı) bakılır: açamayacağımız bir pencereye
-- kaydolduysak kayıt yok sayılır, çağıran oyunun panelini tam kurar ve komut, menü, hızlı panel
-- oraya gider. Dönüş: ayarlar ortak pencerede mi.
function Family.Confirm()
	if registered and not SharedSettings() then
		registered = false
	end
	return registered
end

-- Intent: Oyunun ayar panelini kurmadan önce (Core.lua, ADDON_LOADED) ailenin yüklenip
-- yüklenmeyeceğini bilmek gerekiyor: yüklenecekse oyunun paneline sadece bir yönlendirme
-- konuyor. Çekirdek zaten yüklüyse cevap belli; değilse oyunun eklenti listesine bakılıyor:
-- TOC'unda "## X-MasterCore:" satırı olan ve bu karakterde yüklenebilir bir eklenti var mı
-- (çekirdeğin kendi taraması da aynı soruyu böyle soruyor: MasterCore/Loader.lua C.Scan).
-- Tarama yanılırsa (eklenti açık ama yüklenmedi) girişte oyunun paneli yine tam kurulur.
function Family.Expected()
	if Core() then
		return true
	end
	local api = C_AddOns
	if not (api and api.GetNumAddOns and api.GetAddOnMetadata) then
		return false
	end
	local guid = UnitGUID and UnitGUID("player") or nil
	local okCount, count = pcall(api.GetNumAddOns)
	for index = 1, okCount and tonumber(count) or 0 do
		local okMeta, meta = pcall(api.GetAddOnMetadata, index, "X-MasterCore")
		if okMeta and tonumber(meta) then
			local loadable = true
			if api.IsAddOnLoadable then
				local okLoad, result
				if guid then
					okLoad, result = pcall(api.IsAddOnLoadable, index, guid)
				else
					okLoad, result = pcall(api.IsAddOnLoadable, index)
				end
				loadable = not okLoad or result and true or false
			end
			if loadable then
				return true
			end
		end
	end
	return false
end

-------------------------------------------------------------------------------
-- Pencereyi açma, kapama, yenileme
-------------------------------------------------------------------------------

-- Ortak pencereyi Master ClearChat'in bölümünde açar. Dönüş: açıldı mı (aile yoksa false;
-- çağıran o zaman oyunun paneline gider).
function Family.Open()
	local settings = SharedSettings()
	if not settings then
		return false
	end
	settings.OpenAddon(addonName)
	return true
end

-- Komut (/mcc): bölüm açıksa kapatır, değilse açar (ailenin öteki komutları gibi).
function Family.Toggle()
	local settings = SharedSettings()
	if not settings then
		return false
	end
	if type(settings.ToggleAddon) == "function" then
		settings.ToggleAddon(addonName)
	else
		settings.OpenAddon(addonName)
	end
	return true
end

function Family.Close()
	local settings = SharedSettings()
	if settings and type(settings.Close) == "function" then
		settings.Close()
	end
end

-- Açık pencerenin satırlarını yeniden okutur (renk seçicisi ve sıfırlama onayı pencerenin
-- kendi tıklaması dışında değer değiştiriyor).
function Family.Refresh()
	local settings = SharedSettings()
	local window = settings and settings.window
	if window and window.frame and window.frame:IsShown() and type(window.Refresh) == "function" then
		pcall(window.Refresh, window)
	end
end

-- Eklentinin sürümü (TOC; paketleyici yazar). Geliştirme kopyasında yer tutucu kalır.
local function Version()
	local api = C_AddOns
	if api and api.GetAddOnMetadata then
		local ok, value = pcall(api.GetAddOnMetadata, addonName, "Version")
		if ok and type(value) == "string" and value ~= "" and not value:find("@", 1, true) then
			return value
		end
	end
	return "dev"
end
Family.Version = Version

-- Ortak pencerenin o an seçili dildeki metni (etiketi fonksiyon olan satırlar için).
local function Text(key)
	local core = Core()
	local shared = core and core.L
	local text = shared and shared[key]
	if type(text) == "string" and text ~= key then
		return text
	end
	return ns.FAMILY_TEXTS.en[key] or key
end

-------------------------------------------------------------------------------
-- Satır yardımcıları
-------------------------------------------------------------------------------

local function Percent(value)
	return ("%d%%"):format(math.floor((tonumber(value) or 0) * 100 + 0.5))
end

local function Pixels(value)
	return ("%d px"):format(math.floor((tonumber(value) or 0) + 0.5))
end

local function Whole(value)
	return ("%d"):format(math.floor((tonumber(value) or 0) + 0.5))
end

local function Seconds(value)
	return Text("MCC_SECONDS"):format(math.floor((tonumber(value) or 0) + 0.5))
end

-- Koşul: satır sadece fn true iken görünür. Eski bir çekirdekte ShowWhen yoksa satır hep
-- görünür (ayar yine çalışır, sadece üst ayar kapalıyken etkisi olmaz).
local function When(row, fn)
	if type(row) == "table" and type(row.ShowWhen) == "function" then
		row:ShowWhen(fn)
	end
	return row
end

local function Flag(key)
	return function()
		return ns.db[key] and true or false
	end
end

local function Toggle(page, label, key)
	return page:AddToggle(label, Flag(key), function(value)
		ns:Set(key, value and true or false)
	end)
end

local function Slider(page, label, key, low, high, step, format)
	return page:AddSlider(label, low, high, step, function()
		return tonumber(ns.db[key]) or ns.defaults[key] or low
	end, function(value)
		ns:Set(key, value)
	end, format)
end

local function Choice(page, label, key, options)
	return page:AddChoice(label, options, function()
		return ns.db[key]
	end, function(value)
		ns:Set(key, value)
	end)
end

-------------------------------------------------------------------------------
-- Renkler
-------------------------------------------------------------------------------

-- Rengin adının başına o renkte küçük bir kare (oyunun doku kaçışı; son üç sayı 0-255 renk).
local function Swatch(key, labelKey)
	local color = ns.GetColor(key)
	return ("|TInterface\\Buttons\\WHITE8X8:14:14:0:0:8:8:0:8:0:8:%d:%d:%d|t  %s"):format(
		math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5), Text(labelKey))
end

-- Oyunun renk seçicisi (+ düğmesinin "Tab colors" menüsündeki yol: NewWindow.lua). Renk
-- değiştikçe sekmeler anında boyanır; "Cancel" eski kaydı (yoksa varsayılanı) geri koyar.
function Family.PickColor(key)
	local picker = _G.ColorPickerFrame
	if ns.IsGamepadUI() or not (picker and picker.SetupColorPickerAndShow) then
		return false
	end
	local color = ns.GetColor(key)
	local previous = rawget(ns.db, key)
	local info = { r = color[1], g = color[2], b = color[3], hasOpacity = false }
	info.swatchFunc = function()
		local r, g, b = picker:GetColorRGB()
		ns:Set(key, ns.ToHexColor(r, g, b))
		Family.Refresh()
	end
	info.cancelFunc = function()
		ns:Set(key, previous)
		Family.Refresh()
	end
	picker:SetupColorPickerAndShow(info)
	return true
end

local function ColorRow(page, key, labelKey, shown)
	local row = page:AddAction(function()
		return Swatch(key, labelKey)
	end, function()
		Family.PickColor(key)
	end, "MCC_BTN_PICK")
	return When(row, function()
		return not ns.IsGamepadUI() and shown()
	end)
end

-------------------------------------------------------------------------------
-- Sayfalar
-------------------------------------------------------------------------------

local function Modern()
	return ns.db.modernTabs and true or false
end

local function Coloring()
	return ns.db.modernTabs and ns.db.coloredTabs and true or false
end

local function Grouping()
	return ns.db.modernTabs and ns.db.chatGroup and true or false
end

local TAB_STYLE_TEXT = { underline = "MCC_TAB_STYLE_UNDERLINE", capsule = "MCC_TAB_STYLE_CAPSULE", box = "MCC_TAB_STYLE_BOX" }

-- Sıfırlama iki basışla: ilki satırın yazısını soruya çevirir (dört saniye).
local resetArmed = false

local function BuildTabs(page)
	page:AddHeader("MCC_PAGE_TABS")
	page:AddNote("MCC_NOTE_ABOUT")
	-- Combat Log gizleme en çok aranan ayar; oyunun panelindeki gibi en üstte.
	Toggle(page, "MCC_HIDE_COMBAT_LOG", "hideCombatLog")
	Toggle(page, "MCC_MODERN_TABS", "modernTabs")
	local styles = {}
	for _, styleKey in ipairs(ns.TAB_STYLE_ORDER) do
		styles[#styles + 1] = { value = styleKey, text = TAB_STYLE_TEXT[styleKey] or styleKey }
	end
	When(Choice(page, "MCC_TAB_STYLE", "tabStyle", styles), Modern)
	When(Toggle(page, "MCC_COLORED_TABS", "coloredTabs"), Modern)
	When(Slider(page, "MCC_TAB_OPACITY", "tabOpacity", 0.1, 1, 0.05, Percent), Modern)
	Toggle(page, "MCC_FIT_TABS", "fitTabs")
	Toggle(page, "MCC_ALWAYS_SHOW_TABS", "alwaysShowTabs")
	Toggle(page, "MCC_NEW_WINDOW_BUTTON", "newWindowButton")
	page:AddNote("MCC_NOTE_PLUS")

	page:AddHeader("MCC_SECTION_GROUPS")
	When(Toggle(page, "MCC_CHAT_GROUP", "chatGroup"), Modern)
	When(page:AddNote("MCC_NOTE_GROUPS"), Modern)
	-- Grup menüsü kumanda arayüzünde Master ClearChat'in kendi paneli, fare / klavyede oyunun
	-- açılır menüsü (Group.lua). İkisi de ayar penceresinin üstünde değil, yerine açılır:
	-- pencere kumandayı kendisi okuyor, iki pencere aynı tuşları istemesin.
	When(page:AddAction("MCC_GROUP_MANAGE", function()
		Family.Close()
		ns.OpenChatGroupMenu(UIParent)
	end, "MCC_BTN_MANAGE"), Grouping)
	When(Toggle(page, "MCC_GROUP_NAME_LABEL", "groupNameLabel"), Grouping)

	page:AddHeader("MCC_SECTION_COLORS")
	When(page:AddNote("MCC_NOTE_COLORS"), Modern)
	When(page:AddNote("MCC_NOTE_COLORS_PAD"), function()
		return Modern() and ns.IsGamepadUI()
	end)
	ColorRow(page, "colorGeneral", "MCC_COLOR_GENERAL", Coloring)
	ColorRow(page, "colorCombat", "MCC_COLOR_COMBAT", Coloring)
	ColorRow(page, "colorGuild", "MCC_COLOR_GUILD", Coloring)
	ColorRow(page, "colorWhisper", "MCC_COLOR_WHISPER", Coloring)
	ColorRow(page, "colorTrade", "MCC_COLOR_TRADE", Coloring)
	ColorRow(page, "colorGroup", "MCC_COLOR_GROUP", Coloring)
	ColorRow(page, "colorLoot", "MCC_COLOR_LOOT", Coloring)
	ColorRow(page, "colorOther", "MCC_COLOR_OTHER", Coloring)
	ColorRow(page, "colorNeutral", "MCC_COLOR_NEUTRAL", Modern)

	page:AddHeader("MCC_SECTION_RESET")
	page:AddAction(function()
		return Text(resetArmed and "MCC_RESET_SURE" or "MCC_RESET")
	end, function()
		if not resetArmed then
			resetArmed = true
			C_Timer.After(4, function()
				if resetArmed then
					resetArmed = false
					Family.Refresh()
				end
			end)
			return
		end
		resetArmed = false
		ns:ResetToDefaults()
		ns.Print(L.RESET_DONE)
	end, "MCC_BTN_RESET")
	page:AddInfo("MCC_VERSION", Version)
end

local function BuildWindow(page)
	page:AddHeader("MCC_PAGE_WINDOW")
	local function Background()
		return ns.db.modernBackground and true or false
	end
	Toggle(page, "MCC_MODERN_BACKGROUND", "modernBackground")
	When(Slider(page, "MCC_BACKGROUND_OPACITY", "backgroundOpacity", 0, 1, 0.05, Percent), Background)
	Toggle(page, "MCC_SHOW_SCROLLBAR", "showScrollBar")
	Toggle(page, "MCC_HIDE_BOTTOM_ARROW", "hideBottomArrow")
	Toggle(page, "MCC_TEXT_COPY", "textCopy")
	page:AddNote("MCC_NOTE_COPY")
	Toggle(page, "MCC_URL_LINKS", "urlLinks")
	local history = {}
	for _, count in ipairs(ns.CHAT_HISTORY_CHOICES) do
		history[#history + 1] = { value = count, text = function()
			if count == 0 then
				return Text("MCC_CHAT_HISTORY_OFF")
			end
			return Text("MCC_CHAT_HISTORY_LINES"):format(count)
		end }
	end
	Choice(page, "MCC_CHAT_HISTORY", "chatHistoryLines", history)
	page:AddNote("MCC_NOTE_HISTORY")
	Toggle(page, "MCC_HIDE_CHAT_BUTTON", "hideChatButton")
	Toggle(page, "MCC_STYLE_EDITBOX", "styleEditBox")
	Toggle(page, "MCC_ARROW_HISTORY", "arrowHistory")

	page:AddHeader("MCC_SECTION_BUTTONS")
	local function Compact()
		return ns.db.compactButtons and true or false
	end
	-- Sosyal düğme sadece retail'de var; WoW Forever'da oyun onu hiç yüklemiyor (Settings.lua).
	When(Toggle(page, "MCC_HIDE_SOCIAL", "hideSocialButton"), function()
		return _G.QuickJoinToastButton ~= nil
	end)
	Toggle(page, "MCC_COMPACT_BUTTONS", "compactButtons")
	page:AddNote("MCC_NOTE_COMPACT")
	When(Toggle(page, "MCC_MINIMAL_ICONS", "minimalIcons"), Compact)
	When(Slider(page, "MCC_BUTTON_IDLE_ALPHA", "buttonIdleAlpha", 0, 1, 0.05, Percent), Compact)
	When(Slider(page, "MCC_BUTTON_OFFSET_X", "buttonOffsetX", -100, 100, 1, Pixels), Compact)
	When(Slider(page, "MCC_BUTTON_OFFSET_Y", "buttonOffsetY", -100, 100, 1, Pixels), Compact)

	page:AddHeader("MCC_SECTION_TIMESTAMPS")
	Toggle(page, "MCC_SHOW_TIMESTAMPS", "showTimestamps")
	local formats = {}
	for _, entry in ipairs(ns.TIMESTAMP_FORMATS) do
		formats[#formats + 1] = { value = entry.key, text = function()
			return ns.GetTimestampLabel(entry)
		end }
	end
	When(Choice(page, "MCC_TIMESTAMP_FORMAT", "timestampFormat", formats), function()
		return ns.db.showTimestamps and true or false
	end)
end

local function BuildController(page)
	page:AddHeader("MCC_PAGE_CONTROLLER")
	Toggle(page, "MCC_CONTROLLER_NAVIGATION", "controllerNavigation")
	page:AddNote("MCC_NOTE_PAD")

	page:AddHeader("MCC_SECTION_POPUPS")
	local function Popups()
		return ns.db.popupMessages and true or false
	end
	Toggle(page, "MCC_POPUP_MESSAGES", "popupMessages")
	page:AddNote("MCC_NOTE_POPUPS")
	When(Toggle(page, "MCC_POPUP_WHISPER", "popupWhisper"), Popups)
	When(Toggle(page, "MCC_POPUP_BN_WHISPER", "popupBNWhisper"), Popups)
	When(Toggle(page, "MCC_POPUP_PARTY", "popupParty"), Popups)
	When(Toggle(page, "MCC_POPUP_RAID", "popupRaid"), Popups)
	When(Toggle(page, "MCC_POPUP_INSTANCE", "popupInstance"), Popups)
	When(Slider(page, "MCC_POPUP_DURATION", "popupDuration", 3, 30, 1, Seconds), Popups)
	When(Slider(page, "MCC_POPUP_FONT_SIZE", "popupFontSize", 14, 36, 1, Whole), Popups)
	When(Slider(page, "MCC_POPUP_POSITION", "popupPosition", 0.05, 0.8, 0.05, Percent), Popups)
	-- Önizleme pencere açıkken gösterilir: boy ve yer kaydırıcılarla denenirken görülsün.
	When(page:AddAction("MCC_POPUP_PREVIEW", function()
		ns.PreviewScreenMessages()
	end, "MCC_BTN_PREVIEW"), Popups)
end

local function BuildLetters(page)
	page:AddHeader("MCC_PAGE_LETTERS")
	local function Letters()
		return ns.db.whisperLetters and true or false
	end
	Toggle(page, "MCC_LETTERS_ENABLE", "whisperLetters")
	page:AddNote("MCC_NOTE_LETTERS")
	-- Boy kayıtta ayrı tabloda (letterPlace): okuma / yazma mektup modülününkiler.
	When(page:AddSlider("MCC_LETTERS_SCALE", 0.6, 1.8, 0.05, function()
		return ns.Letters.GetScale()
	end, function(value)
		ns.Letters.SetScale(value)
	end, Percent), Letters)
	-- İki düğme ekranda bir şey gösteriyor; pencere kendi penceremiz olduğu için önce
	-- kapatılıyor (oyunun panelinde kapatamıyorduk, ipucu "pencereyi kapat" diyordu). Taşıma
	-- ailenin düzenleme kipini mektuplar seçili açar; kip bitince pencere geri gelir.
	When(page:AddAction("MCC_LETTERS_MOVE", function()
		Family.Close()
		ns.MoveLetters()
	end, "MCC_BTN_MOVE"), Letters)
	When(page:AddAction("MCC_LETTERS_PREVIEW", function()
		Family.Close()
		ns.PreviewLetter()
	end, "MCC_BTN_SAMPLE"), Letters)
end

-------------------------------------------------------------------------------
-- Kayıt
-------------------------------------------------------------------------------

-- Intent: Metinler ailenin ortak tablosuna eklenir (var olan anahtarın üstüne yazılmaz).
-- Pencere bir dilde bulamadığı anahtarı Türkçe tabloda, orada da yoksa anahtarın kendisinde
-- arıyor; bu yüzden iki dil de dolduruluyor.
local function AddTexts(core)
	for language, texts in pairs(ns.FAMILY_TEXTS) do
		local target = core.LOCALES[language]
		if type(target) == "table" then
			for key, text in pairs(texts) do
				if target[key] == nil then
					target[key] = text
				end
			end
		end
	end
end

-- Dönüş: sayfalar ortak pencereye kaydoldu mu.
function Family.Register()
	if registered then
		return true
	end
	local core = Core()
	if not core then
		return false
	end
	-- Pencere kurulduysa sayfa eklemenin yolu yok: oyunun paneli kalır.
	if type(core.Settings) == "table" and core.Settings.window then
		return false
	end
	registered = true
	AddTexts(core)
	local pages = { PAGE_TABS, PAGE_WINDOW }
	-- Kumanda sayfası sadece kumanda arayüzü olan istemcide (WoW Forever); Settings.lua ile aynı koşul.
	if ns.HasGamepadUI() then
		pages[#pages + 1] = PAGE_CONTROLLER
	end
	pages[#pages + 1] = PAGE_LETTERS
	core.RegisterSettingsGroup({ id = GROUP_ID, title = "MCC_TITLE", order = GROUP_ORDER, pages = pages })
	local builders = {
		[PAGE_TABS] = { "MCC_PAGE_TABS", BuildTabs },
		[PAGE_WINDOW] = { "MCC_PAGE_WINDOW", BuildWindow },
		[PAGE_CONTROLLER] = { "MCC_PAGE_CONTROLLER", BuildController },
		[PAGE_LETTERS] = { "MCC_PAGE_LETTERS", BuildLetters },
	}
	for _, id in ipairs(pages) do
		local entry = builders[id]
		core.RegisterSettingsPageFor(addonName, { id = id, title = entry[1], group = GROUP_ID, build = entry[2] })
	end
	Family.pages = pages
	return true
end

-- Her eklenti yüklendiğinde bakılır (kendi yüklenişimiz dahil). Kayıt olunca ya da girişte
-- dinleme biter: girişten sonra pencere kurulmuş olur, geç gelen çekirdeğe sayfa eklenemez.
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" or Family.Register() then
		self:UnregisterEvent("ADDON_LOADED")
		self:UnregisterEvent("PLAYER_LOGIN")
	end
end)

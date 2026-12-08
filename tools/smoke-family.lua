-- Master ClearChat duman testi, "aile var" senaryosu (tools/smoke.js çalıştırır; önce
-- wowmock.lua ve smoke-mocks.lua yüklenir).
--
-- Intent: Master Forever ailesi yüklüyken Master ClearChat'in ayarları ailenin ortak ayar
-- penceresine giriyor (Family.lua). Burada ailenin GERÇEK ortak çekirdeği (kardeş depodaki
-- MasterCore klasörü, MasterCore.xml sırasıyla) sahte bir aile eklentisinin ("MasterHost")
-- içinde yüklenir: sayfaların kaydı, metinler, satırlar, koşullar, pencereyi açma ve kapama
-- çekirdeğin gerçek koduyla sınanır. Çekirdeğin sözleşmesi değişirse burada görülür.
-- Yükleme sırası oyundaki gibi: Master ClearChat alfabede ailenin çoğundan önce yüklenir, yani
-- kendi dosyaları bittiğinde çekirdek henüz yoktur.
-- Sınanmayan (sadece oyun kanıtlar): pencerenin ekrandaki görünüşü, oyunun renk seçicisi,
-- oyunun ayar panelindeki yönlendirme satırı (Settings.lua bu testte yüklenmiyor).

---------------------------------------------------------------------------
-- Oyun: kumanda arayüzü olan istemci ve eklenti listesi
---------------------------------------------------------------------------

Mock.gamepadUI = false
InputUtil = { IsGamepadUIEnabled = function() return Mock.gamepadUI end }

-- Oyunun eklenti listesi: Master ClearChat ve çekirdek taşıyan bir aile eklentisi.
Mock.hostLoadable = true
local installed = { { "MasterChat" }, { "MasterHost", 9 } }
C_AddOns = {
	GetNumAddOns = function() return #installed end,
	GetAddOnInfo = function(index)
		local name = installed[index][1]
		return name, name, "", true, "", "secure"
	end,
	GetAddOnMetadata = function(addon, field)
		local name = addon
		if type(addon) == "number" then
			name = installed[addon] and installed[addon][1]
		end
		if field == "X-MasterCore" then
			for _, entry in ipairs(installed) do
				if entry[1] == name and entry[2] then
					return tostring(entry[2])
				end
			end
			return nil
		end
		if field == "Version" then
			return name == "MasterChat" and "1.2.3" or "0.1.0-test"
		end
		return nil
	end,
	IsAddOnLoadable = function(addon)
		local name = type(addon) == "number" and installed[addon][1] or addon
		if name == "MasterHost" then
			return Mock.hostLoadable
		end
		return true
	end,
	IsAddOnLoaded = function() return false end,
}

-- Oyunun renk seçicisi: açılınca verilen bilgi saklanır, seçilen renk testten gelir.
Mock.picked = { 1, 0, 0 }
ColorPickerFrame = {
	SetupColorPickerAndShow = function(_, info) Mock.picker = info end,
	GetColorRGB = function() return Mock.picked[1], Mock.picked[2], Mock.picked[3] end,
}

---------------------------------------------------------------------------
-- Yükleme: önce Master ClearChat, sonra çekirdeği taşıyan aile eklentisi
---------------------------------------------------------------------------

local steps = 0
local function Step(title, fn)
	local ok, err = pcall(fn)
	if not ok then
		error("ADIM BAŞARISIZ: " .. title .. "\n  " .. tostring(err), 0)
	end
	steps = steps + 1
	print("  ok  " .. title)
end

local function Eq(got, want, what)
	if got ~= want then
		error(("%s: beklenen %s, gelen %s"):format(what, tostring(want), tostring(got)), 2)
	end
end

local ns = {}
for index, name in ipairs(ADDON_FILES) do
	local chunk, err = load(ADDON_SOURCES[index], "@" .. name)
	assert(chunk, err)
	chunk("MasterChat", ns)
end
-- Bu testte yüklenmeyen modüllerin (ChatHistory.lua, Timestamps.lua) ayar sayfalarınca okunan
-- listeleri; değerler o dosyalardakiyle aynı biçimde.
ns.CHAT_HISTORY_CHOICES = { 0, 20, 50, 100, 150, 200 }
ns.TIMESTAMP_FORMATS = { { key = "hm", format = "%H:%M " }, { key = "hms_styled", format = "%H:%M:%S ", styled = true } }
ns.GetTimestampLabel = function(entry) return "12:34 (" .. entry.key .. ")" end
local created = { full = 0, pointer = 0 }
ns.CreateSettings = function() created.full = created.full + 1 end
ns.CreateSettingsPointer = function() created.pointer = created.pointer + 1 end
local Family = ns.Family
local L = ns.L

assert(_G.MasterCore == nil, "Master ClearChat yüklenirken çekirdek henüz yok")
Mock.Fire("ADDON_LOADED", "MasterChat")

Step("aile bekleniyorsa oyunun paneli girişe kalır (eklenti listesinden okunur)", function()
	Eq(created.full, 0, "tam panel hemen kurulmaz")
	assert(ns.settingsDeferred == true, "panel girişe ertelendi")
	assert(not Family.IsRegistered(), "çekirdek yokken kayıt yok")
	-- Aile eklentisi bu karakterde yüklenemiyorsa beklenmez.
	Mock.hostLoadable = false
	assert(not Family.Expected(), "yüklenemeyen aile eklentisi sayılmaz")
	Mock.hostLoadable = true
	assert(Family.Expected(), "X-MasterCore satırı olan yüklenebilir eklenti")
end)

-- Aile eklentisi: çekirdeğin dosyaları ve kendi kurulumu (ailenin her eklentisinin Init.lua'sı gibi).
local host = {}
for index, name in ipairs(CORE_FILES) do
	local chunk, err = load(CORE_SOURCES[index], "@MasterCore\\" .. name)
	assert(chunk, err)
	chunk("MasterHost", host)
end
MasterCore.LOCALES.tr.HOST_TITLE, MasterCore.LOCALES.en.HOST_TITLE = "Aile eklentisi", "Family add-on"
host.Setup({ title = "HOST_TITLE", prefix = "Host: ", db = "MasterHostDB", charDB = "MasterHostCharDB",
	defaults = { schema = 1 }, charDefaults = { schema = 1 }, priority = 10 })
host.RegisterSettingsGroup({ id = "host", title = "HOST_TITLE", order = 560, pages = { "host_page" } })
host.RegisterSettingsPage({ id = "host_page", title = "HOST_TITLE", group = "host", build = function(page)
	page:AddHeader("HOST_TITLE")
end })
Mock.Fire("ADDON_LOADED", "MasterHost")

Step("çekirdek yüklenince sayfalar ve başlık kaydolur (girişten önce)", function()
	assert(Family.IsRegistered(), "kayıt")
	local group
	for index, entry in ipairs(MasterCore.SettingsGroups) do
		if entry.id == "master_clearchat" then
			group = entry
			assert(MasterCore.SettingsGroups[index + 1].id == "addon", "ailenin eklentilerinden sonra, \"Eklenti\" başlığından önce")
		end
	end
	assert(group and group.title == "MCC_TITLE", "sol menüde başlık")
	Eq(table.concat(group.pages, ","), "mcc_tabs,mcc_window,mcc_controller,mcc_letters", "sayfa sırası")
	local ours = 0
	for _, spec in ipairs(MasterCore.SettingsPages) do
		if spec.id:find("^mcc_") then
			ours = ours + 1
			assert(spec.addon == "MasterChat" and spec.group == "master_clearchat" and type(spec.build) == "function", spec.id)
		end
	end
	Eq(ours, 4, "dört sayfa")
end)

Step("metinler ailenin tablosunda iki dilde, eksiksiz ve çakışmasız", function()
	local en, tr = ns.FAMILY_TEXTS.en, ns.FAMILY_TEXTS.tr
	local count = 0
	for key, text in pairs(en) do
		count = count + 1
		assert(key:find("^MCC_"), "önek: " .. key)
		assert(type(text) == "string" and text ~= "" and text ~= key, "İngilizce metin: " .. key)
		assert(type(tr[key]) == "string" and tr[key] ~= "", "Türkçe metin eksik: " .. key)
		Eq(MasterCore.LOCALES.en[key], text, "ailenin İngilizce tablosu " .. key)
		Eq(MasterCore.LOCALES.tr[key], tr[key], "ailenin Türkçe tablosu " .. key)
		assert(not tr[key]:find("—", 1, true) and not text:find("—", 1, true), "uzun tire yok: " .. key)
	end
	for key in pairs(tr) do
		assert(en[key], "İngilizce metin eksik: " .. key)
	end
	assert(count > 80, "metin sayısı " .. count)
	Eq(en.MCC_MODERN_TABS, L.MODERN_TABS, "İngilizce ad oyunun panelindekiyle aynı")
	Eq(tr.MCC_PAGE_TABS, "Sekmeler", "Türkçe sayfa adı")
end)

local realHandler = geterrorhandler
geterrorhandler = function() return function(err) error("OLAY HATASI: " .. tostring(err) .. " | " .. debug.traceback(), 0) end end
local okLogin, errLogin = xpcall(function() Mock.Fire("PLAYER_LOGIN") end, function(e) return tostring(e) .. " | " .. debug.traceback() end)
assert(okLogin, errLogin)
geterrorhandler = realHandler
Mock.Advance(5)
Mock.Fire("PLAYER_ENTERING_WORLD")
assert(ns.active, "eklenti girişte açılmadı")

local Settings = MasterCore.Settings
local window = Settings.window
assert(window, "ailenin ayar penceresi girişte kuruldu")

local function Page(id)
	for _, page in ipairs(window.pages) do
		if page.id == id then
			return page
		end
	end
	error("sayfa yok: " .. id, 2)
end

-- Sayfadaki satır: etiketi anahtar olan satır anahtarla, etiketi fonksiyon olan metniyle bulunur.
local function Row(page, label)
	for _, row in ipairs(page.rows) do
		local spec = row.spec
		if spec.label == label then
			return row
		end
		if type(spec.label) == "function" and spec.label():find(label, 1, true) then
			return row
		end
	end
	error("satır yok: " .. tostring(label), 2)
end

local function Shown(row)
	local fn = row.spec.shown
	return type(fn) ~= "function" or fn() ~= false
end

local function Language(code)
	host.db.ui.language = code
	host.ApplyLanguage()
end

Step("girişte oyunun paneline yönlendirme kurulur, tam panel kurulmaz", function()
	Eq(created.pointer, 1, "yönlendirme")
	Eq(created.full, 0, "tam panel")
	assert(ns.settingsDeferred == nil)
end)

Step("pencerede dört sayfa; her satırın metni iki dilde de var", function()
	for _, id in ipairs({ "mcc_tabs", "mcc_window", "mcc_controller", "mcc_letters" }) do
		local page = Page(id)
		Eq(page.addon, "MasterChat", "sayfanın sahibi")
		assert(#page.rows > 3, id .. " satırları: " .. #page.rows)
		for _, code in ipairs({ "tr", "en" }) do
			Language(code)
			assert(MasterCore.L[page.titleKey] ~= page.titleKey, "sayfa adı " .. code .. ": " .. tostring(page.titleKey))
			for _, row in ipairs(page.rows) do
				for _, field in ipairs({ "label", "button" }) do
					local value = row.spec[field]
					if type(value) == "string" then
						assert(MasterCore.L[value] ~= value, ("%s %s: %s"):format(id, code, value))
					elseif type(value) == "function" then
						local text = value()
						assert(type(text) == "string" and text ~= "" and not text:find("^MCC_"), id .. " etiket fonksiyonu")
					end
				end
				for _, option in ipairs(row.spec.options or {}) do
					local text = option.text
					if type(text) == "function" then
						text = text()
					else
						assert(MasterCore.L[text] ~= text, "seçenek metni " .. tostring(text))
						text = MasterCore.L[text]
					end
					assert(type(text) == "string" and text ~= "", "seçenek")
				end
			end
		end
	end
	Language("tr")
	Eq(MasterCore.L.MCC_PAGE_WINDOW, "Sohbet penceresi", "Türkçe")
	Language("en")
	Eq(MasterCore.L.MCC_PAGE_WINDOW, "Chat window", "İngilizce")
end)

Step("satırlar ayarı okur ve yazar (anahtar, kaydırıcı, seçim)", function()
	local tabs = Page("mcc_tabs")
	local combat = Row(tabs, "MCC_HIDE_COMBAT_LOG")
	Eq(combat.kind, "toggle", "tür")
	Eq(combat.spec.get(), ns.db.hideCombatLog and true or false, "okur")
	local before = ns.db.hideCombatLog
	combat.spec.set(not before)
	Eq(ns.db.hideCombatLog, not before, "yazar")
	combat.spec.set(before)
	local opacity = Row(tabs, "MCC_TAB_OPACITY")
	Eq(opacity.kind, "slider", "kaydırıcı")
	opacity.spec.set(0.4)
	Eq(ns.db.tabOpacity, 0.4, "kaydırıcı yazar")
	Eq(opacity.spec.format(0.4), "40%", "yüzde")
	ns.db.tabOpacity = nil
	local style = Row(tabs, "MCC_TAB_STYLE")
	Eq(#style.spec.options, #ns.TAB_STYLE_ORDER, "stil sayısı")
	style.spec.set("box")
	Eq(ns.db.tabStyle, "box", "seçim yazar")
	ns.db.tabStyle = nil
	-- Geçmiş satırları: sayı metne çevrilir.
	local history = Row(Page("mcc_window"), "MCC_CHAT_HISTORY")
	Language("tr")
	Eq(history.spec.options[1].text(), "Kapalı", "geçmiş kapalı")
	Eq(history.spec.options[2].text(), "Son 20 satır", "geçmiş satır sayısı")
	Language("en")
	Eq(history.spec.options[2].text(), "Last 20 lines", "İngilizce")
	-- Mektup boyu mektup modülünün kaydından.
	local scale = Row(Page("mcc_letters"), "MCC_LETTERS_SCALE")
	scale.spec.set(1.25)
	Eq(ns.Letters.GetScale(), 1.25, "mektup boyu")
	Eq(scale.spec.get(), 1.25, "okur")
	ns.Letters.SetScale(1)
	Eq(Row(Page("mcc_controller"), "MCC_POPUP_DURATION").spec.format(7), "7 s", "saniye")
	Language("tr")
	Eq(Row(Page("mcc_controller"), "MCC_POPUP_DURATION").spec.format(7), "7 sn", "saniye, Türkçe")
	Language("en")
	Eq(Row(tabs, "MCC_VERSION").spec.value(), "1.2.3", "sürüm TOC'tan")
end)

Step("bağlı satır üst ayar kapalıyken görünmez", function()
	local tabs = Page("mcc_tabs")
	ns.db.modernTabs, ns.db.coloredTabs, ns.db.chatGroup = true, true, true
	assert(Shown(Row(tabs, "MCC_TAB_STYLE")) and Shown(Row(tabs, "MCC_GROUP_MANAGE")) and Shown(Row(tabs, MasterCore.L.MCC_COLOR_GUILD)), "hepsi açıkken")
	ns.db.chatGroup = false
	assert(not Shown(Row(tabs, "MCC_GROUP_MANAGE")) and not Shown(Row(tabs, "MCC_GROUP_NAME_LABEL")), "gruplar kapalı")
	ns.db.coloredTabs = false
	assert(not Shown(Row(tabs, MasterCore.L.MCC_COLOR_GUILD)) and Shown(Row(tabs, MasterCore.L.MCC_COLOR_NEUTRAL)), "renkli sekmeler kapalı: sadece düz renk")
	ns.db.modernTabs = false
	assert(not Shown(Row(tabs, "MCC_TAB_STYLE")) and not Shown(Row(tabs, MasterCore.L.MCC_COLOR_NEUTRAL)) and not Shown(Row(tabs, "MCC_CHAT_GROUP")),
		"modern sekmeler kapalı")
	assert(Shown(Row(tabs, "MCC_FIT_TABS")), "bağımsız satır hep görünür")
	ns.db.modernTabs, ns.db.coloredTabs, ns.db.chatGroup = nil, nil, nil
	local window2 = Page("mcc_window")
	ns.db.compactButtons = false
	assert(not Shown(Row(window2, "MCC_MINIMAL_ICONS")) and not Shown(Row(window2, "MCC_BUTTON_OFFSET_X")), "düğmeler")
	ns.db.compactButtons = nil
	assert(not Shown(Row(window2, "MCC_HIDE_SOCIAL")), "sosyal düğme bu istemcide yok")
	ns.db.showTimestamps = false
	assert(not Shown(Row(window2, "MCC_TIMESTAMP_FORMAT")), "saat biçimi")
	ns.db.showTimestamps = nil
	local pad = Page("mcc_controller")
	ns.db.popupMessages = false
	assert(not Shown(Row(pad, "MCC_POPUP_WHISPER")) and not Shown(Row(pad, "MCC_POPUP_PREVIEW")), "büyük mesajlar")
	ns.db.popupMessages = nil
	local letters = Page("mcc_letters")
	ns.db.whisperLetters = false
	assert(not Shown(Row(letters, "MCC_LETTERS_MOVE")) and not Shown(Row(letters, "MCC_LETTERS_SCALE")), "mektuplar kapalı")
	ns.db.whisperLetters = nil
end)

Step("renk satırı: adın yanında renk karesi, düğme oyunun renk seçicisini açar; kumanda arayüzünde yok", function()
	local tabs = Page("mcc_tabs")
	ns.db.modernTabs, ns.db.coloredTabs = true, true
	Language("tr")
	local row = Row(tabs, "Lonca ve subay")
	local label = row.spec.label()
	assert(label:find("|TInterface\\Buttons\\WHITE8X8", 1, true), "renk karesi: " .. label)
	local color = ns.GetColor("colorGuild")
	assert(label:find((":%d:%d:%d|t"):format(math.floor(color[1] * 255 + 0.5), math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5)), 1, true),
		"karenin rengi kayıttaki renk: " .. label)
	Language("en")
	assert(Row(tabs, L.COLOR_GUILD) == row, "İngilizce ad oyunun panelindeki")
	assert(rawget(ns.db, "colorGuild") == nil, "kayıtta renk yok (varsayılan)")
	Mock.picker = nil
	row.spec.run()
	assert(Mock.picker and Mock.picker.r == color[1] and Mock.picker.hasOpacity == false, "seçici açıldı, şimdiki renkle")
	Mock.picked = { 1, 0, 0 }
	Mock.picker.swatchFunc()
	Eq(ns.db.colorGuild, "ffff0000", "seçilen renk yazıldı")
	assert(row.spec.label():find(":255:0:0|t", 1, true), "kare yeni renkte")
	Mock.picker.cancelFunc()
	assert(rawget(ns.db, "colorGuild") == nil, "vazgeçince eski kayıt (varsayılan) geri gelir")
	-- Kumanda arayüzünde oyunun pencereleri eklenti kodundan açılmaz.
	Mock.gamepadUI = true
	Mock.picker = nil
	assert(not Shown(row) and Shown(Row(tabs, "MCC_NOTE_COLORS_PAD")), "kumandada renk satırı yerine not")
	assert(Family.PickColor("colorGuild") == false and Mock.picker == nil, "seçici açılmaz")
	Mock.gamepadUI = false
	assert(Shown(row) and not Shown(Row(tabs, "MCC_NOTE_COLORS_PAD")), "fare / klavyede geri")
	ns.db.modernTabs, ns.db.coloredTabs = nil, nil
end)

Step("komut ve menü ortak pencereyi Master ClearChat'in bölümünde açar; ikinci komut kapatır", function()
	assert(not window.frame:IsShown(), "kapalı başlar")
	local blizzard = 0
	rawset(_G, "Settings", { OpenToCategory = function() blizzard = blizzard + 1 end })
	ns.settingsCategory = { GetID = function() return 7 end }
	SlashCmdList.MASTERCHAT("")
	assert(window.frame:IsShown(), "komut pencereyi açar")
	Eq(window:CurrentPage().id, "mcc_tabs", "Master ClearChat'in ilk sayfası")
	Eq(blizzard, 0, "oyunun paneli açılmaz")
	SlashCmdList.MASTERCHAT("")
	assert(not window.frame:IsShown(), "ikinci komut kapatır")
	-- Menüdeki "ayarları aç" (ns.OpenSettings) açar; kumanda arayüzünde de.
	Mock.gamepadUI = true
	local chat = #Mock.chat
	ns.OpenSettings()
	assert(window.frame:IsShown() and window:CurrentPage().addon == "MasterChat", "kumanda arayüzünde de ortak pencere")
	Eq(#Mock.chat, chat, "panelin yolunu söyleyen yazı yok")
	Mock.gamepadUI = false
	Family.Close()
	assert(not window.frame:IsShown(), "kapanır")
	ns.settingsCategory = nil
	rawset(_G, "Settings", nil)
end)

Step("sayfalar pencerede hatasız açılır (her biri, iki dilde)", function()
	for _, code in ipairs({ "tr", "en" }) do
		Language(code)
		for _, id in ipairs({ "mcc_tabs", "mcc_window", "mcc_controller", "mcc_letters" }) do
			Settings.Open(id)
			Eq(window:CurrentPage().id, id, "açık sayfa")
			window:Refresh()
		end
	end
	Settings.Close()
end)

Step("sıfırlama iki basışla; ilk basış sadece sorar", function()
	local tabs = Page("mcc_tabs")
	Language("en")
	local row = Row(tabs, ns.FAMILY_TEXTS.en.MCC_RESET)
	ns.db.fitTabs = not ns.defaults.fitTabs
	row.spec.run()
	Eq(row.spec.label(), ns.FAMILY_TEXTS.en.MCC_RESET_SURE, "soru")
	assert(rawget(ns.db, "fitTabs") ~= nil, "ilk basış sıfırlamaz")
	Mock.Advance(5)
	Eq(row.spec.label(), ns.FAMILY_TEXTS.en.MCC_RESET, "dört saniye sonra vazgeçilir")
	row.spec.run()
	row.spec.run()
	assert(rawget(ns.db, "fitTabs") == nil, "ikinci basış sıfırlar")
	Eq(row.spec.label(), ns.FAMILY_TEXTS.en.MCC_RESET, "yazı eski haline döner")
end)

Step("mektup düğmeleri pencereyi kapatır: taşıma ailenin düzenleme kipini mektuplarla açar", function()
	local letters = Page("mcc_letters")
	ns.db.whisperLetters = true
	ns:ApplyAll()
	Settings.Open("mcc_letters")
	assert(window.frame:IsShown())
	Row(letters, "MCC_LETTERS_PREVIEW").spec.run()
	assert(not window.frame:IsShown(), "örnek mektup pencereyi kapatır")
	Eq(#MasterChatCharDB.letters, 1, "örnek mektup düştü")
	Settings.Open("mcc_letters")
	Row(letters, "MCC_LETTERS_MOVE").spec.run()
	assert(not window.frame:IsShown(), "taşıma pencereyi kapatır")
	local edit = MasterCore.EditMode
	assert(edit.IsActive() and edit.Current().spec.id == "masterchat_letters", "düzenleme kipi mektuplar seçili")
	edit.Stop()
	ns.db.whisperLetters = nil
	ns:ApplyAll()
end)

Step("takımlar mektupları kipin dışında taşır: kutu kancası ve çekirdeğin MoveTo'su (gerçek çekirdek)", function()
	local edit = MasterCore.EditMode
	-- Eski çekirdekte (MCC_CORE_DIR ile sınanan) MoveTo / PartRect yok: kanca okunmaz, iş yok.
	if type(edit.MoveTo) ~= "function" or type(edit.PartRect) ~= "function" then
		return
	end
	ns.db.whisperLetters = true
	ns:ApplyAll()
	assert(not edit.IsActive(), "düzenleme kipi kapalı olmalı")
	-- Sahte çerçeve ölçeği saklamıyor (GetEffectiveScale hep 1): örnek zarfta saklansın, çünkü
	-- çekirdek taşırken birimi çerçevenin efektif ölçeğinden okuyor (sınanan şey bu).
	local ghost
	for _, spec in ipairs(edit.Movables()) do
		if spec.id == "masterchat_letters" then
			ghost = spec.frame()
		end
	end
	assert(ghost, "mektup parçası kayıtlı değil")
	rawset(ghost, "SetScale", function(self, value) self.__scale = value end)
	rawset(ghost, "GetScale", function(self) return self.__scale or 1 end)
	rawset(ghost, "GetEffectiveScale", function(self) return self.__scale or 1 end)
	local left, bottom, right, top = edit.PartRect("masterchat_letters")
	assert(left and right > left and top > bottom, "kipin dışında kutu yok")
	-- Sağ alt köşe istenen noktaya gider; boy 1 değilken de (birim uyuşmazlığı burada çıkar).
	for _, scale in ipairs({ 1, 1.5, 0.8 }) do
		ns.Letters.SetScale(scale)
		assert(edit.MoveTo("masterchat_letters", "BOTTOMRIGHT", 300, 400), "taşınmadı (boy " .. scale .. ")")
		left, bottom, right, top = edit.PartRect("masterchat_letters")
		assert(math.abs(right - 300) <= scale and math.abs(bottom - 400) <= scale,
			("boy %s: köşe %.2f, %.2f (300, 400 beklenir)"):format(scale, right, bottom))
		assert(math.abs((right - left) - 48 * scale) < 1e-6, "kutunun eni: " .. (right - left))
	end
	ns.Letters.ResetPlace()
	ns.db.whisperLetters = nil
	ns:ApplyAll()
	Eq(edit.PartRect("masterchat_letters"), nil, "özellik kapalıyken kutu yok")
	assert(not edit.MoveTo("masterchat_letters", "BOTTOMRIGHT", 300, 400), "kapalı parça taşınmaz")
end)

Step("kumanda arayüzündeki hızlı panel: aile yüklüyken ayarlar düğmesi olabilir (kayıt bilgisi)", function()
	assert(Family.IsRegistered() and Family.Open(), "panelin sorduğu iki cevap")
	Family.Close()
end)

print(("  %d adım"):format(steps))

local addonName, ns = ...
local L = ns.L

-- Intent: Ayar paneli oyunun kendi Ayarlar > AddOns ekranına ekleniyor (ayrı bir pencere
-- çizmiyoruz). Böylece görünüm, arama ve en alttaki "Defaults" düğmesi bedavaya geliyor.
-- RegisterProxySetting ile her ayarın değeri doğrudan MasterChatDB'den okunup yazılıyor; ayrı
-- bir kopya tutulmadığı için /mcc reset ile panel hep aynı veriyi gösterir.
-- Renk kutuları Blizzard'ın kendi ayar şablonu (Settings.CreateColorSwatch); değeri "ffRRGGBB"
-- yazısı olarak okuyup yazıyor. Kullanılan çağrılar oyunun güncel arayüz kaynağında doğrulandı.

local category

local function AddHeader(text)
	Settings.RegisterInitializer(category, Settings.CreateElementInitializer("SettingsListSectionHeaderTemplate", { name = text }))
end

local function RegisterSetting(key, varType, label)
	return Settings.RegisterProxySetting(
		category,
		"MASTERCHAT_" .. key:upper(),
		varType,
		label,
		ns.defaults[key],
		function()
			return ns.db[key]
		end,
		function(value)
			ns:Set(key, value)
		end
	)
end

local function AddCheckbox(key, label, tooltip)
	local setting = RegisterSetting(key, Settings.VarType.Boolean, label)
	return Settings.CreateCheckbox(category, setting, tooltip)
end

-- Intent: Settings.CreateSlider diğer fonksiyonlardan farklı olarak iki değer döndürüyor
-- (ayar, kutu). Bağımlılık için kutu gerektiği için ikincisini alıyoruz.
local function AddSlider(key, label, tooltip, minValue, maxValue, step, formatter)
	local setting = RegisterSetting(key, Settings.VarType.Number, label)
	local options = Settings.CreateSliderOptions(minValue, maxValue, step)
	options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
	local _, initializer = Settings.CreateSlider(category, setting, options, tooltip)
	return initializer
end

local function AddDropdown(key, label, tooltip, getOptions)
	local setting = RegisterSetting(key, Settings.VarType.String, label)
	return Settings.CreateDropdown(category, setting, getOptions, tooltip)
end

local function AddColor(key, label, tooltip)
	local setting = RegisterSetting(key, Settings.VarType.String, label)
	return Settings.CreateColorSwatch(category, setting, tooltip)
end

-- Intent: Bir ayar başka bir ayara bağlıysa (örneğin saat biçimi, saat açık değilse anlamsız)
-- gri ve kilitli görünsün. Koşul ya tek bir ayarın adı ya da birden çok ayara bakan bir
-- fonksiyon olabiliyor (renkler hem "modern sekmeler" hem "renkli sekmeler" açıkken anlamlı).
-- Eski istemcilerde bu fonksiyon yoksa sessizce atlıyoruz.
local function DependsOn(initializer, parentInitializer, condition)
	if not (initializer and initializer.SetParentInitializer) then
		return
	end
	local predicate = condition
	if type(condition) == "string" then
		predicate = function()
			return ns.db[condition]
		end
	end
	initializer:SetParentInitializer(parentInitializer, predicate)
end

local function FormatPercent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
end

local function FormatSeconds(value)
	return L.POPUP_SECONDS:format(math.floor(value + 0.5))
end

local function FormatNumber(value)
	return ("%d"):format(math.floor(value + 0.5))
end

local function FormatPixels(value)
	return ("%d px"):format(value)
end

local function GetTimestampOptions()
	local container = Settings.CreateControlTextContainer()
	for _, entry in ipairs(ns.TIMESTAMP_FORMATS) do
		container:Add(entry.key, ns.GetTimestampLabel(entry))
	end
	return container:GetData()
end

local function GetTabStyleOptions()
	local container = Settings.CreateControlTextContainer()
	for _, styleKey in ipairs(ns.TAB_STYLE_ORDER) do
		container:Add(styleKey, L["TAB_STYLE_" .. styleKey:upper()])
	end
	return container:GetData()
end

local function GetHistoryOptions()
	local container = Settings.CreateControlTextContainer()
	for _, count in ipairs(ns.CHAT_HISTORY_CHOICES) do
		container:Add(count, count == 0 and L.CHAT_HISTORY_OFF or L.CHAT_HISTORY_LINES:format(count))
	end
	return container:GetData()
end

local function IsColoringUsed()
	return ns.db.modernTabs and ns.db.coloredTabs
end

function ns:CreateSettings()
	category = Settings.RegisterVerticalLayoutCategory(ns.DISPLAY_NAME)

	-- Intent: Combat Log gizleme en çok aranan ayar; sekmeler bölümünün en üstüne alındı ki
	-- paneli açan kişi ilk bakışta görsün.
	AddHeader(L.SECTION_TABS)
	AddCheckbox("hideCombatLog", L.HIDE_COMBAT_LOG, L.HIDE_COMBAT_LOG_TIP)
	local modern = AddCheckbox("modernTabs", L.MODERN_TABS, L.MODERN_TABS_TIP)
	DependsOn(AddDropdown("tabStyle", L.TAB_STYLE, L.TAB_STYLE_TIP, GetTabStyleOptions), modern, "modernTabs")
	local colored = AddCheckbox("coloredTabs", L.COLORED_TABS, L.COLORED_TABS_TIP)
	DependsOn(colored, modern, "modernTabs")
	DependsOn(AddSlider("tabOpacity", L.TAB_OPACITY, L.TAB_OPACITY_TIP, 0.1, 1, 0.05, FormatPercent), modern, "modernTabs")
	AddCheckbox("fitTabs", L.FIT_TABS, L.FIT_TABS_TIP)
	AddCheckbox("alwaysShowTabs", L.ALWAYS_SHOW_TABS, L.ALWAYS_SHOW_TABS_TIP)
	AddCheckbox("newWindowButton", L.NEW_WINDOW_BUTTON, L.NEW_WINDOW_BUTTON_TIP)
	local group = AddCheckbox("chatGroup", L.CHAT_GROUP, L.CHAT_GROUP_TIP)
	DependsOn(group, modern, "modernTabs")
	local function IsGroupUsable()
		return ns.db.modernTabs and ns.db.chatGroup
	end
	-- Intent: Grup oluşturma ve düzenleme ayar panelinden de açılabilsin. Tıklanınca "Grup oluştur"
	-- ve mevcut grupları içeren menü açılıyor. Aynı menü + butonunun sağ tık menüsünde ve
	-- /mcc group komutunda da var.
	-- Buton şablonu yoksa (eski ya da değişmiş istemci) panelin geri kalanı yine de kurulsun.
	if CreateSettingsButtonInitializer then
		local chooseWindows = CreateSettingsButtonInitializer(L.CHAT_GROUP_WINDOWS, L.CHAT_GROUP_CHOOSE, function(button)
			ns.OpenChatGroupMenu(button)
		end, L.CHAT_GROUP_WINDOWS_TIP, true)
		Settings.RegisterInitializer(category, chooseWindows)
		DependsOn(chooseWindows, group, IsGroupUsable)
	end
	DependsOn(AddCheckbox("groupNameLabel", L.GROUP_NAME_LABEL, L.GROUP_NAME_LABEL_TIP), group, IsGroupUsable)

	-- Intent: Renkler kendi bölümünde; her biri bir sohbet türüne ait. Tek bir sekmeye özel renk
	-- + butonunun sağ tık menüsünden veriliyor, bu bölümün açıklamasında da yazıyor.
	AddHeader(L.SECTION_TAB_COLORS)
	DependsOn(AddColor("colorGeneral", L.COLOR_GENERAL, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorCombat", L.COLOR_COMBAT, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorGuild", L.COLOR_GUILD, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorWhisper", L.COLOR_WHISPER, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorTrade", L.COLOR_TRADE, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorGroup", L.COLOR_GROUP, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorLoot", L.COLOR_LOOT, L.COLOR_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorOther", L.COLOR_OTHER, L.COLOR_OTHER_TIP), colored, IsColoringUsed)
	DependsOn(AddColor("colorNeutral", L.COLOR_NEUTRAL, L.COLOR_NEUTRAL_TIP), modern, "modernTabs")

	AddHeader(L.SECTION_WINDOW)
	local background = AddCheckbox("modernBackground", L.MODERN_BACKGROUND, L.MODERN_BACKGROUND_TIP)
	DependsOn(AddSlider("backgroundOpacity", L.BACKGROUND_OPACITY, L.BACKGROUND_OPACITY_TIP, 0, 1, 0.05, FormatPercent), background, "modernBackground")
	AddCheckbox("showScrollBar", L.SHOW_SCROLLBAR, L.SHOW_SCROLLBAR_TIP)
	AddCheckbox("hideBottomArrow", L.HIDE_BOTTOM_ARROW, L.HIDE_BOTTOM_ARROW_TIP)
	AddCheckbox("textCopy", L.TEXT_COPY, L.TEXT_COPY_TIP)
	AddCheckbox("urlLinks", L.URL_LINKS, L.URL_LINKS_TIP)
	do
		local setting = RegisterSetting("chatHistoryLines", Settings.VarType.Number, L.CHAT_HISTORY)
		Settings.CreateDropdown(category, setting, GetHistoryOptions, L.CHAT_HISTORY_TIP)
	end
	AddCheckbox("hideChatButton", L.HIDE_CHAT_BUTTON, L.HIDE_CHAT_BUTTON_TIP)
	AddCheckbox("styleEditBox", L.STYLE_EDITBOX, L.STYLE_EDITBOX_TIP)
	AddCheckbox("arrowHistory", L.ARROW_HISTORY, L.ARROW_HISTORY_TIP)

	AddHeader(L.SECTION_BUTTONS)
	-- Intent: Sosyal buton (arkadaş ve hızlı katılım) sadece normal oyunda (retail) var; WoW Forever'da
	-- Blizzard o butonu hiç yüklemiyor. İşe yaramayacak seçeneği göstermemek için panel açılırken
	-- butonun gerçekten var olup olmadığına bakılıyor. Oyun türü numarasına (WOW_PROJECT_ID)
	-- bakmıyoruz: Forever'ın kaynağında kendine ait bir numara tanımlı değil. Kodun geri kalanı
	-- butonun yokluğuna zaten dayanıklı.
	local social = AddCheckbox("hideSocialButton", L.HIDE_SOCIAL, L.HIDE_SOCIAL_TIP)
	if social and social.AddShownPredicate then
		social:AddShownPredicate(function()
			return QuickJoinToastButton ~= nil
		end)
	end
	local compact = AddCheckbox("compactButtons", L.COMPACT_BUTTONS, L.COMPACT_BUTTONS_TIP)
	DependsOn(AddCheckbox("minimalIcons", L.MINIMAL_ICONS, L.MINIMAL_ICONS_TIP), compact, "compactButtons")
	DependsOn(AddSlider("buttonIdleAlpha", L.BUTTON_IDLE_ALPHA, L.BUTTON_IDLE_ALPHA_TIP, 0, 1, 0.05, FormatPercent), compact, "compactButtons")
	DependsOn(AddSlider("buttonOffsetX", L.BUTTON_OFFSET_X, L.BUTTON_OFFSET_X_TIP, -100, 100, 1, FormatPixels), compact, "compactButtons")
	DependsOn(AddSlider("buttonOffsetY", L.BUTTON_OFFSET_Y, L.BUTTON_OFFSET_Y_TIP, -100, 100, 1, FormatPixels), compact, "compactButtons")

	AddHeader(L.SECTION_TIMESTAMPS)
	local timestamps = AddCheckbox("showTimestamps", L.SHOW_TIMESTAMPS, L.SHOW_TIMESTAMPS_TIP)
	DependsOn(AddDropdown("timestampFormat", L.TIMESTAMP_FORMAT, L.TIMESTAMP_FORMAT_TIP, GetTimestampOptions), timestamps, "showTimestamps")

	-- Intent: Kumanda gezinmesi sadece WoW Forever'ın kumanda modunda var (Controller.lua).
	-- Normal oyunda (retail) bu kumanda katmanı (InputUtil) yok; işe yaramayacak bölümü hiç
	-- kurmuyoruz. Açıklaması tuş atama yolunu ve Master Controller'daki yerini de söylüyor;
	-- kumandacı bunu başka bir yerden bulamazdı.
	if ns.HasGamepadUI() then
		AddHeader(L.SECTION_CONTROLLER)
		AddCheckbox("controllerNavigation", L.CONTROLLER_NAVIGATION, L.CONTROLLER_NAVIGATION_TIP)

		-- Intent: Ekranda büyük mesajlar da sadece kumanda arayüzünde çalışıyor (ScreenMessages.lua);
		-- aynı koşulun içinde kendi başlığıyla duruyor. Ana anahtar kapalıyken alttakiler gri.
		-- Önizleme düğmesi örnek kartları ayar panelinin üstünde gösteriyor; oyuncu boyu ve yeri
		-- kimse ona yazmadan deneyebilsin.
		AddHeader(L.SECTION_SCREEN_MESSAGES)
		local popups = AddCheckbox("popupMessages", L.POPUP_MESSAGES, L.POPUP_MESSAGES_TIP)
		DependsOn(AddCheckbox("popupWhisper", L.POPUP_WHISPER, L.POPUP_WHISPER_TIP), popups, "popupMessages")
		DependsOn(AddCheckbox("popupBNWhisper", L.POPUP_BN_WHISPER, L.POPUP_BN_WHISPER_TIP), popups, "popupMessages")
		DependsOn(AddCheckbox("popupParty", L.POPUP_PARTY, L.POPUP_PARTY_TIP), popups, "popupMessages")
		DependsOn(AddCheckbox("popupRaid", L.POPUP_RAID, L.POPUP_RAID_TIP), popups, "popupMessages")
		DependsOn(AddCheckbox("popupInstance", L.POPUP_INSTANCE, L.POPUP_INSTANCE_TIP), popups, "popupMessages")
		DependsOn(AddSlider("popupDuration", L.POPUP_DURATION, L.POPUP_DURATION_TIP, 3, 30, 1, FormatSeconds), popups, "popupMessages")
		DependsOn(AddSlider("popupFontSize", L.POPUP_FONT_SIZE, L.POPUP_FONT_SIZE_TIP, 14, 36, 1, FormatNumber), popups, "popupMessages")
		DependsOn(AddSlider("popupPosition", L.POPUP_POSITION, L.POPUP_POSITION_TIP, 0.05, 0.8, 0.05, FormatPercent), popups, "popupMessages")
		if CreateSettingsButtonInitializer then
			local preview = CreateSettingsButtonInitializer(L.POPUP_PREVIEW, L.POPUP_PREVIEW_BUTTON, function()
				ns.PreviewScreenMessages()
			end, L.POPUP_PREVIEW_TIP, true)
			Settings.RegisterInitializer(category, preview)
			DependsOn(preview, popups, "popupMessages")
		end
	end

	-- Intent: Fısıltı mektupları (Letters.lua) fareyle kullanılan bir özellik; iki arayüz
	-- kipinde de çalıştığı için kumanda koşulunun dışında, kendi başlığıyla duruyor. Boy
	-- kayıtta ayrı tabloda durduğu için (letterPlace) kaydırıcının okuma / yazma fonksiyonları
	-- mektup modülününkiler. İki düğme ayar penceresi açıkken ekranda bir şey gösteriyor;
	-- açıklamaları pencereyi kapatmayı söylüyor (pencereyi eklenti kodundan kapatmıyoruz:
	-- QuickPanel.lua'daki gerekçe).
	AddHeader(L.SECTION_LETTERS)
	local letters = AddCheckbox("whisperLetters", L.LETTERS_ENABLE, L.LETTERS_ENABLE_TIP)
	do
		local setting = Settings.RegisterProxySetting(
			category,
			"MASTERCHAT_LETTERSCALE",
			Settings.VarType.Number,
			L.LETTERS_SCALE,
			1,
			function()
				return ns.Letters.GetScale()
			end,
			function(value)
				ns.Letters.SetScale(value)
			end
		)
		local options = Settings.CreateSliderOptions(0.6, 1.8, 0.05)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, FormatPercent)
		local _, scale = Settings.CreateSlider(category, setting, options, L.LETTERS_SCALE_TIP)
		DependsOn(scale, letters, "whisperLetters")
	end
	if CreateSettingsButtonInitializer then
		local move = CreateSettingsButtonInitializer(L.LETTERS_MOVE, L.LETTERS_MOVE_BUTTON, function()
			ns.MoveLetters()
		end, L.LETTERS_MOVE_TIP, true)
		Settings.RegisterInitializer(category, move)
		DependsOn(move, letters, "whisperLetters")
		local sample = CreateSettingsButtonInitializer(L.LETTERS_PREVIEW, L.LETTERS_PREVIEW_BUTTON, function()
			ns.PreviewLetter()
		end, L.LETTERS_PREVIEW_TIP, true)
		Settings.RegisterInitializer(category, sample)
		DependsOn(sample, letters, "whisperLetters")
	end

	Settings.RegisterAddOnCategory(category)
	ns.settingsCategory = category
end

-- Intent: Master Forever ailesi yüklüyken ayarlar ailenin ortak penceresinde (Family.lua).
-- Oyunun Ayarlar > AddOns listesinde Master ClearChat'i eski yerinde arayan oyuncu boş
-- dönmesin diye burada tek satırlık bir yönlendirme kalıyor. Düğme yok: oyunun paneli açıkken
-- üstüne kendi penceremizi açmıyoruz (kumanda arayüzünde iki pencere aynı tuşları isterdi) ve
-- oyunun panelini eklenti kodundan kapatmıyoruz (QuickPanel.lua'daki gerekçe).
function ns:CreateSettingsPointer()
	category = Settings.RegisterVerticalLayoutCategory(ns.DISPLAY_NAME)
	AddHeader(L.SETTINGS_MOVED)
	Settings.RegisterAddOnCategory(category)
	ns.settingsCategory = category
	ns.settingsPointer = true
end

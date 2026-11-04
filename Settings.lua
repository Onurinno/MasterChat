local addonName, ns = ...
local L = ns.L

-- Intent: Ayar paneli oyunun kendi Ayarlar > AddOns ekranına ekleniyor (ayrı bir pencere
-- çizmiyoruz). Böylece görünüm, arama ve en alttaki "Defaults" düğmesi bedavaya geliyor.
-- RegisterProxySetting ile her ayarın değeri doğrudan SadeChatDB'den okunup yazılıyor; ayrı
-- bir kopya tutulmadığı için /sadechat reset ile panel hep aynı veriyi gösterir.
-- Kullanılan API çağrıları, 12.0.7 ile güncel olan kurulu eklentilerdeki kullanımla doğrulandı.

local category

local function AddHeader(text)
	Settings.RegisterInitializer(category, Settings.CreateElementInitializer("SettingsListSectionHeaderTemplate", { name = text }))
end

local function RegisterSetting(key, varType, label)
	return Settings.RegisterProxySetting(
		category,
		"SADECHAT_" .. key:upper(),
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

local function AddSlider(key, label, tooltip, minValue, maxValue, step, formatter)
	local setting = RegisterSetting(key, Settings.VarType.Number, label)
	local options = Settings.CreateSliderOptions(minValue, maxValue, step)
	options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, formatter)
	return Settings.CreateSlider(category, setting, options, tooltip)
end

local function AddDropdown(key, label, tooltip, getOptions)
	local setting = RegisterSetting(key, Settings.VarType.String, label)
	return Settings.CreateDropdown(category, setting, getOptions, tooltip)
end

-- Intent: Bir ayar başka bir ayara bağlıysa (örneğin saat biçimi, saat açık değilse anlamsız)
-- gri ve kilitli görünsün. Eski istemcilerde bu fonksiyon yoksa sessizce atlıyoruz.
local function DependsOn(initializer, parentInitializer, key)
	if initializer and initializer.SetParentInitializer then
		initializer:SetParentInitializer(parentInitializer, function()
			return ns.db[key]
		end)
	end
end

local function FormatPercent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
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

function ns:CreateSettings()
	category = Settings.RegisterVerticalLayoutCategory(addonName)

	-- Intent: Combat Log gizleme en çok aranan ayar; sekmeler bölümünün en üstüne alındı ki
	-- paneli açan kişi ilk bakışta görsün.
	AddHeader(L.SECTION_TABS)
	AddCheckbox("hideCombatLog", L.HIDE_COMBAT_LOG, L.HIDE_COMBAT_LOG_TIP)
	AddCheckbox("coloredTabs", L.COLORED_TABS, L.COLORED_TABS_TIP)
	AddCheckbox("fitTabs", L.FIT_TABS, L.FIT_TABS_TIP)
	AddCheckbox("alwaysShowTabs", L.ALWAYS_SHOW_TABS, L.ALWAYS_SHOW_TABS_TIP)
	AddCheckbox("newWindowButton", L.NEW_WINDOW_BUTTON, L.NEW_WINDOW_BUTTON_TIP)

	AddHeader(L.SECTION_WINDOW)
	AddCheckbox("hideBackground", L.HIDE_BACKGROUND, L.HIDE_BACKGROUND_TIP)
	AddCheckbox("styleEditBox", L.STYLE_EDITBOX, L.STYLE_EDITBOX_TIP)

	AddHeader(L.SECTION_BUTTONS)
	AddCheckbox("hideSocialButton", L.HIDE_SOCIAL, L.HIDE_SOCIAL_TIP)
	local compact = AddCheckbox("compactButtons", L.COMPACT_BUTTONS, L.COMPACT_BUTTONS_TIP)
	DependsOn(AddCheckbox("minimalIcons", L.MINIMAL_ICONS, L.MINIMAL_ICONS_TIP), compact, "compactButtons")
	DependsOn(AddSlider("buttonIdleAlpha", L.BUTTON_IDLE_ALPHA, L.BUTTON_IDLE_ALPHA_TIP, 0, 1, 0.05, FormatPercent), compact, "compactButtons")
	DependsOn(AddSlider("buttonOffsetX", L.BUTTON_OFFSET_X, L.BUTTON_OFFSET_X_TIP, -100, 100, 1, FormatPixels), compact, "compactButtons")
	DependsOn(AddSlider("buttonOffsetY", L.BUTTON_OFFSET_Y, L.BUTTON_OFFSET_Y_TIP, -100, 100, 1, FormatPixels), compact, "compactButtons")

	AddHeader(L.SECTION_TIMESTAMPS)
	local timestamps = AddCheckbox("showTimestamps", L.SHOW_TIMESTAMPS, L.SHOW_TIMESTAMPS_TIP)
	DependsOn(AddDropdown("timestampFormat", L.TIMESTAMP_FORMAT, L.TIMESTAMP_FORMAT_TIP, GetTimestampOptions), timestamps, "showTimestamps")

	Settings.RegisterAddOnCategory(category)
	ns.settingsCategory = category
end

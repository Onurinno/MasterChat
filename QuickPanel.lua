local _, ns = ...
local L = ns.L

-- Intent: Kumanda (gamepad) modu için MasterChat'in kendi küçük paneli.
--
-- Kanıt (WoW Forever, taint.log): MasterChat kendi kodundan Blizzard'ın açılır menüsünü ya da ayar
-- panelini açınca, Forever'ın kumanda katmanı yeni bir tuş takımı ekliyor
-- (InputBindingManager:AddBindingSet). Ekleme MasterChat'in kodu içinde yapıldığı için "eklenti
-- eliyle" sayılıyor ve hemen arkasından Blizzard'ın kumanda etkileşim hedefini güncelleyen korumalı
-- çağrısı (SetPreferredGamepadInteractTarget, MainActionBarFrame.lua:373) engelleniyor. Oyun
-- "MasterChat has been blocked from an action only available to the Blizzard UI" uyarısını veriyor.
--
-- Çözüm: Kumanda modu açıkken MasterChat Blizzard menüsü ve ayar paneli açmıyor; bunun yerine bu
-- paneli açıyor. Bu panel MasterChat'in kendi penceresi, Blizzard'ın kumanda sistemine kayıtlı değil
-- ve tuş takımına dokunmuyor. Normal oyunda (retail) kumanda katmanı olmadığı için orada her şey
-- eskisi gibi Blizzard menüleriyle çalışıyor.
--
-- Kumandayla kullanım (Controller.lua): D-pad satır seçiyor, A çalıştırıyor, B kapatıyor. Panel
-- tuş atama menüsünden ya da Master Controller'dan "Master ClearChat menu" eylemiyle de açılıyor.

local WIDTH = 260
local PADDING = 14
local BUTTON_HEIGHT = 22
local ROW_GAP = 4
local CHECK_SIZE = 24
local BACKGROUND_COLOR = { 0.05, 0.06, 0.08, 0.95 }
local TIP_COLOR = { 1, 0.82, 0.25 }

-- Panelden tek tıkla açılıp kapatılabilen ayarlar; geri kalanı Blizzard'ın Ayarlar menüsünde.
-- available: isteğe bağlı; false dönerse satır gösterilmiyor.
-- Intent: Ekranda büyük mesajlar kumandacının özelliği (ScreenMessages.lua) ve bu panel
-- kumandayla açılan tek menü; oyuncu özelliği oyunun Ayarlar menüsüne gitmeden açıp kapatabilsin.
-- Kumanda arayüzü olmayan istemcide satır yok.
local TOGGLES = {
	{ key = "hideCombatLog", label = "HIDE_COMBAT_LOG" },
	{ key = "showTimestamps", label = "SHOW_TIMESTAMPS" },
	{ key = "coloredTabs", label = "COLORED_TABS" },
	{ key = "chatGroup", label = "CHAT_GROUP_SHOW" },
	{ key = "popupMessages", label = "POPUP_MESSAGES_SHORT", available = function()
		return ns.HasGamepadUI()
	end },
}

local panel
local buttons = {}
local checks = {}

local function GetButton(index)
	local button = buttons[index]
	if not button then
		button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		button:SetSize(WIDTH - 2 * PADDING, BUTTON_HEIGHT)
		buttons[index] = button
	end
	return button
end

local function GetCheck(index)
	local check = checks[index]
	if not check then
		check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		check:SetSize(CHECK_SIZE, CHECK_SIZE)
		check.Text:SetFontObject("GameFontHighlight")
		check:SetScript("OnClick", function(self)
			ns:Set(self.settingKey, self:GetChecked() and true or false)
		end)
		checks[index] = check
	end
	return check
end

-- Kumanda gezinmesinin sırası: önce düğmeler, sonra işaret kutuları (ekrandaki sırayla).
local function GetNavigationItems()
	local items = {}
	for _, button in ipairs(buttons) do
		table.insert(items, button)
	end
	for _, check in ipairs(checks) do
		table.insert(items, check)
	end
	return items
end

local function CreatePanel()
	panel = CreateFrame("Frame", "MasterChatQuickPanel", UIParent)
	panel:SetWidth(WIDTH)
	panel:SetFrameStrata("DIALOG")
	panel:SetToplevel(true)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	panel:SetMovable(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", panel.StartMoving)
	panel:SetScript("OnDragStop", panel.StopMovingOrSizing)

	panel.background = ns.CreateBox(panel, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	ns.LayoutBox(panel.background, panel, 10)
	ns.SetPiecesColor(panel.background, BACKGROUND_COLOR[1], BACKGROUND_COLOR[2], BACKGROUND_COLOR[3], BACKGROUND_COLOR[4])
	panel.edge = ns.CreateBox(panel, ns.MEDIA_PATH .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(panel.edge, panel, 10)

	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	panel.title:SetPoint("TOPLEFT", PADDING, -14)
	panel.title:SetText(ns.DISPLAY_NAME)

	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	-- Kumanda modunda imleç yazı kutusunda kalıyorsa çözümü (Controller.lua, chat stili ipucu).
	panel.tip = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	panel.tip:SetWidth(WIDTH - 2 * PADDING)
	panel.tip:SetJustifyH("LEFT")
	panel.tip:SetTextColor(TIP_COLOR[1], TIP_COLOR[2], TIP_COLOR[3])
	panel.tip:SetText(L.CHAT_STYLE_TIP)

	panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.hint:SetWidth(WIDTH - 2 * PADDING)
	panel.hint:SetJustifyH("LEFT")

	panel.nav = ns.AttachPadNavigation(panel, GetNavigationItems)
	panel:Hide()
end

-- Panel her açılışta baştan diziliyor; gruplar değişmiş olabilir.
local function Layout()
	local y = -40
	local actions = {}
	-- Chat'i gizle / göster en üstte: kumandayla en sık kullanılan iş.
	table.insert(actions, { ns.IsChatHidden() and L.SHOW_CHAT or L.HIDE_CHAT, function()
		ns.ToggleChatHidden()
	end })
	if ns.db.modernTabs then
		table.insert(actions, { L.GROUP_CREATE, function()
			ns.OpenGroupDialog()
		end })
		for index, group in ipairs(ns.db.groups) do
			table.insert(actions, { L.GROUP_EDIT_NAMED:format(group.name), function()
				ns.OpenGroupDialog(index)
			end })
		end
	end

	-- Intent: Master Forever ailesi yüklüyken ayarlar ailenin ortak penceresinde; o pencere
	-- kumandayla kullanılıyor ve oyunun paneli değil, bu yüzden buradan açılabiliyor
	-- (aile yokken kumandacıya sadece panelin yolu söylenebiliyordu).
	local family = ns.Family.IsRegistered()
	if family then
		table.insert(actions, { L.OPEN_SETTINGS, function()
			ns.OpenSettings()
		end })
	end

	for index, action in ipairs(actions) do
		local button = GetButton(index)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", PADDING, y)
		button:SetText(action[1])
		local onClick = action[2]
		button:SetScript("OnClick", function()
			panel:Hide()
			onClick()
		end)
		button:Show()
		y = y - BUTTON_HEIGHT - ROW_GAP
	end
	for index = #actions + 1, #buttons do
		buttons[index]:Hide()
	end

	y = y - 6
	local shownChecks = 0
	for _, toggle in ipairs(TOGGLES) do
		if not toggle.available or toggle.available() then
			shownChecks = shownChecks + 1
			local check = GetCheck(shownChecks)
			check:ClearAllPoints()
			check:SetPoint("TOPLEFT", PADDING - 4, y)
			check.settingKey = toggle.key
			check.Text:SetText(L[toggle.label])
			check:SetChecked(ns.db[toggle.key] and true or false)
			check:Show()
			y = y - CHECK_SIZE
		end
	end
	for index = shownChecks + 1, #checks do
		checks[index]:Hide()
	end

	y = y - 8
	if ns.ShouldSuggestClassicStyle() then
		panel.tip:ClearAllPoints()
		panel.tip:SetPoint("TOPLEFT", PADDING, y)
		panel.tip:Show()
		y = y - panel.tip:GetStringHeight() - 8
	else
		panel.tip:Hide()
	end

	local hint = family and L.QUICK_PANEL_HINT_FAMILY or L.QUICK_PANEL_HINT
	if ns.IsPadNavigationOn() then
		hint = L.PAD_HINT .. "\n" .. hint
	end
	panel.hint:SetText(hint)
	panel.hint:ClearAllPoints()
	panel.hint:SetPoint("TOPLEFT", PADDING, y)
	panel:SetHeight(-y + panel.hint:GetStringHeight() + PADDING)

	local neutral = ns.GetColor("colorNeutral")
	ns.SetPiecesColor(panel.edge, neutral[1], neutral[2], neutral[3], 0.6)
end

-- Intent: Panel bir sahibin (+ butonu) hemen üstünde açılıyor. Sahip verilmezse (tuş atamasıyla
-- açıldı) + butonu görünüyorsa onun üstünde, yoksa ekranın ortasında.
local function FindOwner(owner)
	if owner and owner ~= UIParent and owner.IsVisible and owner:IsVisible() then
		return owner
	end
	local plus = _G.MasterChatNewWindowButton
	if owner == nil and plus and plus:IsVisible() then
		return plus
	end
	return nil
end

function ns.OpenQuickPanel(owner)
	if not panel then
		CreatePanel()
	end
	Layout()
	panel:ClearAllPoints()
	local anchor = FindOwner(owner)
	if anchor then
		panel:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 6)
	else
		panel:SetPoint("CENTER")
	end
	if panel:IsShown() then
		-- Zaten açıksa OnShow yeniden gelmiyor; gezinmeyi yeni düzene göre baştan kur.
		panel.nav:Start()
	else
		panel:Show()
	end
end

function ns.ToggleQuickPanel(owner)
	if panel and panel:IsShown() then
		panel:Hide()
	else
		ns.OpenQuickPanel(owner)
	end
end

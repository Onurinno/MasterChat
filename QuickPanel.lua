local _, ns = ...
local L = ns.L

-- Intent: Kumanda (gamepad) modu için ClearChat'in kendi küçük paneli.
--
-- Kanıt (WoW Forever, taint.log): ClearChat kendi kodundan Blizzard'ın açılır menüsünü ya da ayar
-- panelini açınca, Forever'ın kumanda katmanı yeni bir tuş takımı ekliyor
-- (InputBindingManager:AddBindingSet). Ekleme ClearChat'in kodu içinde yapıldığı için "eklenti
-- eliyle" sayılıyor ve hemen arkasından Blizzard'ın kumanda etkileşim hedefini güncelleyen korumalı
-- çağrısı (SetPreferredGamepadInteractTarget, MainActionBarFrame.lua:373) engelleniyor. Oyun
-- "ClearChat has been blocked from an action only available to the Blizzard UI" uyarısını veriyor.
--
-- Çözüm: Kumanda modu açıkken ClearChat Blizzard menüsü ve ayar paneli açmıyor; bunun yerine bu
-- paneli açıyor. Bu panel ClearChat'in kendi penceresi, Blizzard'ın kumanda sistemine kayıtlı değil
-- ve tuş takımına dokunmuyor. Normal oyunda (retail) kumanda katmanı olmadığı için orada her şey
-- eskisi gibi Blizzard menüleriyle çalışıyor.

function ns.IsGamepadUI()
	return type(InputUtil) == "table"
		and type(InputUtil.IsGamepadUIEnabled) == "function"
		and InputUtil.IsGamepadUIEnabled() == true
end

local WIDTH = 260
local PADDING = 14
local BUTTON_HEIGHT = 22
local ROW_GAP = 4
local CHECK_SIZE = 24
local BACKGROUND_COLOR = { 0.05, 0.06, 0.08, 0.95 }

-- Panelden tek tıkla açılıp kapatılabilen ayarlar; geri kalanı Blizzard'ın Ayarlar menüsünde.
local TOGGLES = {
	{ key = "hideCombatLog", label = "HIDE_COMBAT_LOG" },
	{ key = "showTimestamps", label = "SHOW_TIMESTAMPS" },
	{ key = "coloredTabs", label = "COLORED_TABS" },
	{ key = "chatGroup", label = "CHAT_GROUP_SHOW" },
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

local function CreatePanel()
	panel = CreateFrame("Frame", "ClearChatQuickPanel", UIParent)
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
	panel.title:SetText("ClearChat")

	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	panel.hint:SetWidth(WIDTH - 2 * PADDING)
	panel.hint:SetJustifyH("LEFT")
	panel.hint:SetText(L.QUICK_PANEL_HINT)

	panel:Hide()
end

-- Panel her açılışta baştan diziliyor; gruplar değişmiş olabilir.
local function Layout()
	local y = -40
	local actions = {}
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
	table.insert(actions, { L.COPY_CHAT, function()
		ns.OpenCopyWindow()
	end })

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
	for index, toggle in ipairs(TOGGLES) do
		local check = GetCheck(index)
		check:ClearAllPoints()
		check:SetPoint("TOPLEFT", PADDING - 4, y)
		check.settingKey = toggle.key
		check.Text:SetText(L[toggle.label])
		check:SetChecked(ns.db[toggle.key] and true or false)
		check:Show()
		y = y - CHECK_SIZE
	end

	y = y - 8
	panel.hint:ClearAllPoints()
	panel.hint:SetPoint("TOPLEFT", PADDING, y)
	panel:SetHeight(-y + panel.hint:GetStringHeight() + PADDING)

	local neutral = ns.GetColor("colorNeutral")
	ns.SetPiecesColor(panel.edge, neutral[1], neutral[2], neutral[3], 0.6)
end

-- owner verilirse panel onun hemen üstünde açılıyor (+ butonu gibi); yoksa ekranın ortasında.
function ns.OpenQuickPanel(owner)
	if not panel then
		CreatePanel()
	end
	Layout()
	panel:ClearAllPoints()
	if owner and owner ~= UIParent and owner.IsVisible and owner:IsVisible() then
		panel:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 6)
	else
		panel:SetPoint("CENTER")
	end
	panel:Show()
end

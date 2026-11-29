local _, ns = ...
local L = ns.L

-- Intent: Chat grubu oluşturma ve düzenleme penceresi: üstte grubun adı, altında mevcut
-- pencerelerin işaret kutuları. Blizzard'ın hazır "StaticPopup" penceresini kullanmıyoruz; o
-- pencereler oyunun her yerinde ortak kullanılıyor ve eklenti kodundan açılınca başka Blizzard
-- pencerelerini de kirletebiliyor (+ butonu için yaptığımız araştırma). Kendi küçük penceremiz
-- sadece MasterChat'in verisine yazıyor.
--
-- Kumandayla kullanım (Controller.lua): D-pad satır seçiyor, A işaret kutusunu açıp kapatıyor ya
-- da düğmeye basıyor, ad kutusunda A yazmaya başlatıyor, B pencereyi kapatıyor.

local WIDTH = 300
local PADDING = 16
local ROW_HEIGHT = 24
local HEADER_HEIGHT = 112
local FOOTER_HEIGHT = 56
local MAX_NAME_LETTERS = 24

local BACKGROUND_COLOR = { 0.05, 0.06, 0.08, 0.95 }
local ERROR_COLOR = { 1, 0.35, 0.35 }

local dialog
local editingIndex
local rows = {}

local function SetError(text)
	dialog.errorText:SetText(text or "")
end

local function GetRow(index)
	local row = rows[index]
	if row then
		return row
	end
	row = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
	row:SetSize(ROW_HEIGHT, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", dialog, "TOPLEFT", PADDING, -HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
	row.Text:SetFontObject("GameFontHighlight")
	row:SetScript("OnClick", function()
		SetError(nil)
	end)
	rows[index] = row
	return row
end

-- Intent: Grup adında "|" karakteri WoW'un renk ve link kodlarını başlatıyor; adı gösterdiğimiz
-- yerlerde yazıyı bozmasın diye kaldırılıyor.
local function CleanName(text)
	-- gsub iki değer döndürüyor (yazı ve değişiklik sayısı); sayı strtrim'e gitmesin diye ayrı satır.
	local cleaned = (text or ""):gsub("|", "")
	return strtrim(cleaned)
end

local function Save()
	local name = CleanName(dialog.nameBox:GetText())
	if name == "" then
		SetError(L.GROUP_ERROR_NAME)
		dialog.nameBox:SetFocus()
		return
	end
	local members = {}
	for _, row in ipairs(rows) do
		if row:IsShown() and row:GetChecked() then
			members[row.windowID] = true
		end
	end
	if next(members) == nil then
		SetError(L.GROUP_ERROR_WINDOWS)
		return
	end
	ns.SaveGroup(editingIndex, name, members)
	dialog:Hide()
end

local function Delete()
	if editingIndex then
		ns.DeleteGroup(editingIndex)
	end
	dialog:Hide()
end

-- Kumanda gezinmesinin sırası: ad kutusu, pencereler, sonra alttaki düğmeler soldan sağa.
local function GetNavigationItems()
	local items = { dialog.nameBox }
	for _, row in ipairs(rows) do
		table.insert(items, row)
	end
	table.insert(items, dialog.deleteButton)
	table.insert(items, dialog.cancelButton)
	table.insert(items, dialog.saveButton)
	return items
end

-- Intent: Ad hazır geldiği için ("Group 1") seçim ilk pencereden başlıyor; kumandacı önce
-- pencereleri işaretleyip "Create"e iniyor. Gruplanacak pencere yoksa ad kutusundan.
local function GetInitialIndex()
	if rows[1] and rows[1]:IsShown() then
		return 2
	end
	return 1
end

local function CreateButton(text, onClick)
	local button = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	button:SetSize(90, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

local function CreateDialog()
	dialog = CreateFrame("Frame", "MasterChatGroupDialog", UIParent)
	dialog:SetSize(WIDTH, HEADER_HEIGHT + FOOTER_HEIGHT)
	dialog:SetPoint("CENTER")
	dialog:SetFrameStrata("DIALOG")
	dialog:SetToplevel(true)
	dialog:SetClampedToScreen(true)
	dialog:EnableMouse(true)
	-- Pencere başlığından tutulup sürüklenebiliyor.
	dialog:SetMovable(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)

	-- Sekmelerle aynı dilde koyu, köşeleri yuvarlak bir kutu.
	dialog.background = ns.CreateBox(dialog, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	ns.LayoutBox(dialog.background, dialog, 10)
	ns.SetPiecesColor(dialog.background, BACKGROUND_COLOR[1], BACKGROUND_COLOR[2], BACKGROUND_COLOR[3], BACKGROUND_COLOR[4])
	dialog.edge = ns.CreateBox(dialog, ns.MEDIA_PATH .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(dialog.edge, dialog, 10)
	local neutral = ns.GetColor("colorNeutral")
	ns.SetPiecesColor(dialog.edge, neutral[1], neutral[2], neutral[3], 0.6)

	dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	dialog.title:SetPoint("TOPLEFT", PADDING, -14)

	local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	local nameLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	nameLabel:SetPoint("TOPLEFT", PADDING, -40)
	nameLabel:SetText(L.GROUP_NAME)

	-- InputBoxTemplate kutunun kenar dokusunu 5 piksel sola taşıyor; o yüzden kutu 5 piksel içeride.
	dialog.nameBox = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
	dialog.nameBox:SetSize(WIDTH - 2 * PADDING - 6, 22)
	dialog.nameBox:SetPoint("TOPLEFT", PADDING + 5, -54)
	dialog.nameBox:SetAutoFocus(false)
	dialog.nameBox:SetMaxLetters(MAX_NAME_LETTERS)
	dialog.nameBox:SetScript("OnEnterPressed", Save)
	dialog.nameBox:SetScript("OnEscapePressed", function()
		dialog:Hide()
	end)
	dialog.nameBox:SetScript("OnTextChanged", function(_, userInput)
		if userInput then
			SetError(nil)
		end
	end)

	local windowsLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	windowsLabel:SetPoint("TOPLEFT", PADDING, -92)
	windowsLabel:SetText(L.GROUP_WINDOWS)

	dialog.emptyText = dialog:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	dialog.emptyText:SetPoint("TOPLEFT", PADDING, -HEADER_HEIGHT - 4)
	dialog.emptyText:SetWidth(WIDTH - 2 * PADDING)
	dialog.emptyText:SetJustifyH("LEFT")
	dialog.emptyText:SetText(L.GROUP_NO_WINDOWS)

	dialog.errorText = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	dialog.errorText:SetPoint("BOTTOMLEFT", PADDING, FOOTER_HEIGHT - 16)
	dialog.errorText:SetTextColor(ERROR_COLOR[1], ERROR_COLOR[2], ERROR_COLOR[3])

	dialog.saveButton = CreateButton(L.GROUP_SAVE, Save)
	dialog.saveButton:SetPoint("BOTTOMRIGHT", -PADDING, 14)
	dialog.cancelButton = CreateButton(CANCEL, function()
		dialog:Hide()
	end)
	dialog.cancelButton:SetPoint("RIGHT", dialog.saveButton, "LEFT", -6, 0)
	dialog.deleteButton = CreateButton(L.GROUP_DELETE, Delete)
	dialog.deleteButton:SetPoint("BOTTOMLEFT", PADDING, 14)

	-- Kumanda tuşlarının kısa açıklaması, başlığın sağında. Sadece kumanda gezinmesi açıkken.
	dialog.padHint = dialog:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	dialog.padHint:SetPoint("TOPRIGHT", -30, -16)
	dialog.padHint:SetText(L.PAD_HINT_SHORT)

	dialog.nav = ns.AttachPadNavigation(dialog, GetNavigationItems, GetInitialIndex)
	dialog:Hide()
end

-- index verilirse o grup düzenleniyor, verilmezse yeni grup oluşturuluyor.
function ns.OpenGroupDialog(index)
	if not dialog then
		CreateDialog()
	end
	local group = index and ns.db.groups[index]
	editingIndex = group and index or nil

	dialog.title:SetText(group and L.GROUP_DIALOG_EDIT or L.GROUP_DIALOG_CREATE)
	dialog.saveButton:SetText(group and L.GROUP_SAVE or L.GROUP_CREATE_BUTTON)
	dialog.deleteButton:SetShown(group ~= nil)
	SetError(nil)

	local windows = ns.GetGroupableWindows()
	for rowIndex, window in ipairs(windows) do
		local row = GetRow(rowIndex)
		row.windowID = window.id
		-- Başka bir gruptaki pencere de seçilebiliyor; kaydedince o gruptan bu gruba geçiyor.
		local otherGroup = ns.GetGroupOfWindow(window.id)
		local suffix = ""
		if otherGroup and otherGroup ~= group then
			suffix = "  |cff888888(" .. otherGroup.name .. ")|r"
		end
		row.Text:SetText(window.name .. suffix)
		row:SetChecked(group ~= nil and group.members[window.id] == true)
		row:Show()
	end
	for rowIndex = #windows + 1, #rows do
		rows[rowIndex]:Hide()
	end
	dialog.emptyText:SetShown(#windows == 0)

	local listHeight = math.max(#windows, 1) * ROW_HEIGHT + 8
	dialog:SetHeight(HEADER_HEIGHT + listHeight + FOOTER_HEIGHT)

	-- Yeni grupta "Group 1" gibi bir ad hazır geliyor ve seçili duruyor; yazmaya başlayınca değişiyor.
	local name = group and group.name or L.GROUP_DEFAULT_NAME:format(#ns.db.groups + 1)
	dialog.nameBox:SetText(name)

	-- Intent: Kumanda modunda ad kutusu kendiliğinden yazmaya açılmıyor; kutu klavyeyi tutarsa
	-- kumandacı önce ondan çıkmak zorunda kalırdı. Ad hazır; değiştirmek isteyen ad kutusuna gelip
	-- A'ya basıyor.
	local padNavigation = ns.IsPadNavigationOn()
	dialog.padHint:SetShown(padNavigation)
	if dialog:IsShown() then
		-- Zaten açıksa OnShow yeniden gelmiyor; gezinmeyi yeni satırlara göre baştan kur.
		dialog.nav:Start()
	else
		dialog:Show()
	end
	if not padNavigation then
		dialog.nameBox:SetFocus()
		dialog.nameBox:HighlightText()
	end
end

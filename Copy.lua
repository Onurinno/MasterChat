local _, ns = ...
local L = ns.L

local Copy = {}
ns:RegisterModule(Copy)

-- Intent: Mesaj ve link kopyalama. WoW'un chat penceresinde yazı seçilemiyor. Bu yüzden seçili
-- chat penceresinin mesajlarını bir yazı kutusuna koyan küçük bir pencere açıyoruz; orada fareyle
-- istenen kısım seçilip Ctrl+C ile kopyalanıyor. Mesajdaki web adresleri (linkler) de düz yazı
-- olarak orada duruyor.
--
-- Neden mesajları değiştirmiyoruz (tıklanabilir link eklemek gibi): Bunun için gelen her mesaja
-- filtre koymak gerekir. Midnight'ta savaş sırasında mesajlar gizli değer olabiliyor ve eklenti
-- kodu onları okuyamıyor; filtre Blizzard'ın mesaj işleyicisinin içinde çalıştığı için hata
-- verirse mesajın kendisi de bozulur. Kopyalama penceresi mesajlara sadece okumak için bakıyor.

local WIDTH = 560
local HEIGHT = 340
local PADDING = 14
local SCROLL_STEP = 40
local BACKGROUND_COLOR = { 0.05, 0.06, 0.08, 0.95 }
local COPY_ICON = ns.MEDIA_PATH .. "IconCopy"

local window
local content = ""

-- Intent: Kopyalanan yazı oyun dışında (tarayıcı, Discord) da okunur olsun diye WoW'un renk,
-- simge ve link kodları temizleniyor. "[Thunderfury]" gibi link adları köşeli parantezleriyle
-- kalıyor. |K...|k kodları Battle.net arkadaşlarının gizli tutulan gerçek adı; düz yazıya
-- çevrilemiyor, yerine "?" yazılıyor.
local function StripCodes(text)
	text = text:gsub("||", "\1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|c[nN][^:]-:", "")
	text = text:gsub("|r", "")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|T.-|t", "")
	text = text:gsub("|A.-|a", "")
	text = text:gsub("|K.-|k", "?")
	text = text:gsub("|n", "\n")
	text = text:gsub("\1", "|")
	return text
end

-- Intent: Mesajlar sadece okunuyor. Midnight'ta savaş sırasında gelen bir mesaj gizli değer
-- olabilir; onu okumaya çalışmak hata verir. O satırın yerine "(gizli mesaj)" yazıyoruz.
local function CollectText(frame)
	local lines = {}
	local count = frame:GetNumMessages()
	if type(count) ~= "number" or (issecretvalue and issecretvalue(count)) then
		return ""
	end
	for index = 1, count do
		local text = frame:GetMessageInfo(index)
		if issecretvalue and issecretvalue(text) then
			table.insert(lines, L.COPY_HIDDEN_LINE)
		elseif type(text) == "string" then
			table.insert(lines, StripCodes(text))
		end
	end
	return table.concat(lines, "\n")
end

local function GetSourceFrame()
	return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) or DEFAULT_CHAT_FRAME
end

local function ScrollToBottom()
	window.scroll:SetVerticalScroll(window.scroll:GetVerticalScrollRange())
end

-- İmleç (klavyeyle ya da seçerken) görünür alanın dışına çıkarsa kaydırma onu takip ediyor.
local function OnCursorChanged(_, _, y, _, cursorHeight)
	local scroll = window.scroll
	local top = -y
	local viewHeight = scroll:GetHeight()
	local current = scroll:GetVerticalScroll()
	if top < current then
		scroll:SetVerticalScroll(top)
	elseif top + cursorHeight > current + viewHeight then
		scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(), top + cursorHeight - viewHeight))
	end
end

local function CreateWindow()
	window = CreateFrame("Frame", "ClearChatCopyWindow", UIParent)
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)

	window.background = ns.CreateBox(window, ns.MEDIA_PATH .. "TabFill", "BACKGROUND", 1)
	ns.LayoutBox(window.background, window, 10)
	ns.SetPiecesColor(window.background, BACKGROUND_COLOR[1], BACKGROUND_COLOR[2], BACKGROUND_COLOR[3], BACKGROUND_COLOR[4])
	window.edge = ns.CreateBox(window, ns.MEDIA_PATH .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(window.edge, window, 10)

	window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	window.title:SetPoint("TOPLEFT", PADDING, -12)

	local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", window.title, "RIGHT", 10, 0)
	hint:SetText(L.COPY_HINT)

	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	-- Intent: Kaydırma çubuğu yok; fare tekerleği ve imleç takibi yetiyor. Blizzard'ın kaydırma
	-- şablonları sürümden sürüme değişiyor, kendi küçük kaydırmamız her sürümde aynı çalışıyor.
	window.scroll = CreateFrame("ScrollFrame", nil, window)
	window.scroll:SetPoint("TOPLEFT", PADDING, -36)
	window.scroll:SetPoint("BOTTOMRIGHT", -PADDING, 44)
	window.scroll:EnableMouse(true)
	window.scroll:EnableMouseWheel(true)
	window.scroll:SetScript("OnMouseWheel", function(self, delta)
		local target = self:GetVerticalScroll() - delta * SCROLL_STEP
		self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), target)))
	end)

	local editBox = CreateFrame("EditBox", nil, window.scroll)
	editBox:SetMultiLine(true)
	editBox:SetAutoFocus(false)
	editBox:SetFontObject("ChatFontNormal")
	editBox:SetWidth(WIDTH - 2 * PADDING)
	editBox:SetMaxLetters(0)
	editBox:SetScript("OnEscapePressed", function()
		window:Hide()
	end)
	-- Intent: Kutu sadece okumak ve kopyalamak için. Yazılan her şey geri alınıp mesajlar
	-- olduğu gibi kalıyor.
	editBox:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			self:SetText(content)
		end
	end)
	editBox:SetScript("OnCursorChanged", OnCursorChanged)
	window.scroll:SetScrollChild(editBox)
	window.scroll:SetScript("OnMouseDown", function()
		editBox:SetFocus()
	end)
	window.editBox = editBox

	local selectAll = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	selectAll:SetSize(110, 22)
	selectAll:SetText(L.COPY_SELECT_ALL)
	selectAll:SetPoint("BOTTOMLEFT", PADDING, 12)
	selectAll:SetScript("OnClick", function()
		editBox:SetFocus()
		editBox:HighlightText()
	end)

	local closeButton = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	closeButton:SetSize(90, 22)
	closeButton:SetText(CLOSE)
	closeButton:SetPoint("BOTTOMRIGHT", -PADDING, 12)
	closeButton:SetScript("OnClick", function()
		window:Hide()
	end)

	window:Hide()
end

function ns.OpenCopyWindow()
	if not window then
		CreateWindow()
	end
	local neutral = ns.GetColor("colorNeutral")
	ns.SetPiecesColor(window.edge, neutral[1], neutral[2], neutral[3], 0.6)

	local frame = GetSourceFrame()
	local name = ns.GetWindowName(frame:GetID()) or ""
	window.title:SetText(L.COPY_TITLE:format(name))
	content = CollectText(frame)
	window.editBox:SetText(content)
	window:Show()
	window.editBox:SetFocus()
	-- Yazı kutusunun yüksekliği yazı yerleştikten sonra belli oluyor; en alta (en yeni mesaja)
	-- bir kare sonra iniyoruz.
	C_Timer.After(0, ScrollToBottom)
end

-- Köşe butonu
-- Intent: Kopyalama butonu diğer köşe butonlarıyla aynı sade görünümde (sadece simge) ve
-- Buttons.lua onları dizerken bunu da sıraya koyuyor. Sıradan çıkarılınca gizleniyor.
local function CreateCopyButton()
	local button = CreateFrame("Button", "ClearChatCopyButton", UIParent)
	button:SetSize(20, 20)
	button.icon = button:CreateTexture(nil, "OVERLAY")
	button.icon:SetTexture(COPY_ICON)
	button.icon:SetSize(15, 15)
	button.icon:SetPoint("CENTER")
	button:SetScript("OnMouseDown", function(self)
		self.icon:SetPoint("CENTER", 0, -1)
	end)
	button:SetScript("OnMouseUp", function(self)
		self.icon:SetPoint("CENTER", 0, 0)
	end)
	button:SetScript("OnClick", function()
		ns.OpenCopyWindow()
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L.COPY_BUTTON_TOOLTIP)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:Hide()
	return button
end

function Copy:Init()
	-- Buttons.lua'nın Apply'ı bundan sonra çalışıyor ve butonu köşe sırasına koyuyor.
	ns.copyButton = CreateCopyButton()
end

function Copy:Apply() end

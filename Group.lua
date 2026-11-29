local _, ns = ...
local L = ns.L

local Group = {}
ns:RegisterModule(Group)

-- Intent: Chat grupları. Kullanıcı bir grup oluşturup ona isim veriyor ve içine mevcut
-- pencerelerden istediklerini koyuyor (GroupDialog.lua). Gruptaki pencerelerin sekmeleri isim
-- yerine küçük renkli noktalara dönüşüyor ve aynı gruptakiler tek bir ortak kutuda duruyor:
-- [● ● ●]. Bir noktaya tıklayınca o pencereye geçiliyor; adı chat'in en üst satırının üstünde iki
-- saniye görünüp kayboluyor. Bir pencereye yeni mesaj gelince noktasının altında küçük bir
-- parıltı yanıp sönüyor, pencereye geçince sönüyor.
--
-- Neden noktalar Blizzard'ın gerçek sekmeleri: Sekmeleri gizleyip yerine kendi butonlarımızı
-- koysaydık, pencere değiştirmek için Blizzard'ın seçim fonksiyonunu eklenti kodundan çağırmamız
-- gerekirdi. Bu, yazı kutusunun hangi pencereye yazdığını tutan Blizzard verisini "eklenti eliyle
-- yazılmış" yapabilirdi. Gerçek sekmeyi küçültüp üstüne nokta çizince tıklama, sürükleme ve sağ
-- tık menüsü Blizzard'ın kendi koduyla çalışmaya devam ediyor.
--
-- Neden grup toplu taşınamıyor: Sekmeleri yer değiştirmek ya da şeritten ayırmak Blizzard'ın
-- FCF_DockFrame / FCF_UnDockFrame fonksiyonlarıyla yapılıyor ve bunlar pencerenin isDocked alanına
-- ve şeridin DOCKED_CHAT_FRAMES listesine yazıyor. Bu liste her pencere seçiminde ve gelen her
-- fısıltı penceresinde Blizzard tarafından okunuyor. Eklenti kodundan yazılırsa Midnight'ta savaş
-- sırasındaki gizli isimlerle çalışan Blizzard kodu hata verebilir. Sekmeler tek tek Blizzard'ın
-- kendi sürüklemesiyle taşınıyor; yan yana kaldıkça ortak kutu onları kendiliğinden sarıyor.
--
-- Sınır: Sekmeler şeride sığmayınca Blizzard bir taşma oku gösteriyor ve şeridi "her sekme aynı
-- genişlikte" hesabıyla kaydırıyor. O durumda sekme genişliklerine dokunmak kaydırmayı bozacağı
-- için gruplar geçici olarak normal sekmelere dönüyor (Tabs.lua, FitDockedTabs).

-- Nokta sekmesi 16 piksel geniş; nokta tam ortada, yazının durduğu yükseklikte (alttan 11. piksel).
ns.DOT_TAB_WIDTH = 16
local DOT_CENTER_FROM_BOTTOM = 11
local DOT_SIZE = 7
local DOT_SELECTED_SIZE = 8
local HALO_SIZE = 14

-- Bildirim parıltısı: Blizzard'ın normal sekmelerde kullandığı "yeni mesaj" dokusunun küçüğü,
-- noktanın hemen altında. Blizzard'ın kendi parıltısı 16 piksellik sekmeye sığmıyor (sekmenin
-- iki yanından 8 ve 24 piksel içeride başlıyor), bu yüzden kendimiz çiziyoruz.
local ALERT_TEXTURE = "Interface\\ChatFrame\\ChatFrameTab-NewMessage"
local ALERT_WIDTH = 16
local ALERT_HEIGHT = 8
local ALERT_CENTER_FROM_BOTTOM = 4

-- Ortak kutu sekme haplarıyla aynı ölçüde: 18 piksel yüksek, sekmenin altından 2 piksel yukarıda.
local BOX_HEIGHT = 18
local BOX_BOTTOM = 2
local BOX_FILL = { 0.08, 0.09, 0.11, 0.35 }
local BOX_BORDER_ALPHA = 0.55

-- Pencere adı şeridi: 2 saniye tam görünür, sonra yarım saniyede kaybolur.
local LABEL_HOLD = 2
local LABEL_FADE = 0.5
local LABEL_PADDING = 8
local LABEL_FILL = { 0.04, 0.05, 0.07, 0.92 }

local CIRCLE_TEXTURE = ns.TAB_STYLES.capsule.fill
local BORDER_TEXTURE = ns.TAB_STYLES.capsule.border

-- O an nokta olarak çizilen sekmeler. Tabs.lua her sekme düzeninde bu tabloyu baştan kuruyor.
ns.groupDots = {}

function ns.IsGroupActive()
	return ns.db.modernTabs and ns.db.chatGroup
end

-- Grup verisi
-- Kayıt biçimi: ns.db.groups = { { name = "Kanallar", members = { [5] = true, [6] = true } }, ... }
-- Bir pencere aynı anda tek bir grupta olabiliyor.
function ns.GetGroupOfWindow(windowID)
	for index, group in ipairs(ns.db.groups) do
		if group.members[windowID] then
			return group, index
		end
	end
	return nil
end

-- Intent: Gruba sadece sonradan açılan, şeride bağlı kalıcı pencereler girebiliyor. Genel ve
-- Combat Log "sabit" sekmeler; Blizzard onları kaydırılabilir şeridin dışında tutuyor ve ortak
-- kutu iki farklı şeride yayılamıyor. Geçici fısıltı pencereleri de giremiyor, çünkü numaraları
-- her açılışta değişiyor ve adları gizli değer olabiliyor.
function ns.IsGroupMember(frame)
	if frame.isStaticDocked or frame.isTemporary then
		return false
	end
	return ns.GetGroupOfWindow(frame:GetID()) ~= nil
end

function ns.GetGroupableWindows()
	local windows = {}
	for windowID = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local frame = _G["ChatFrame" .. windowID]
		local name = ns.GetWindowName(windowID)
		if frame and name and frame.isDocked and not frame.isStaticDocked then
			table.insert(windows, { id = windowID, name = name, frame = frame })
		end
	end
	return windows
end

-- Intent: Kaydederken seçilen pencereler başka gruplardan çıkarılıyor (bir pencere tek grupta).
-- Böylece boşalan bir grup kalırsa o da siliniyor; listede boş grup birikmiyor.
function ns.SaveGroup(index, name, members)
	local groups = ns.db.groups
	for otherIndex, group in ipairs(groups) do
		if otherIndex ~= index then
			for windowID in pairs(members) do
				group.members[windowID] = nil
			end
		end
	end
	if index and groups[index] then
		groups[index].name = name
		groups[index].members = members
	else
		table.insert(groups, { name = name, members = members })
	end
	for groupIndex = #groups, 1, -1 do
		if next(groups[groupIndex].members) == nil then
			table.remove(groups, groupIndex)
		end
	end
	ns:ApplyAll()
end

function ns.DeleteGroup(index)
	table.remove(ns.db.groups, index)
	ns:ApplyAll()
end

-- Grup menüsü
-- Intent: Aynı menü üç yerden açılıyor: + butonunun sağ tık menüsü, ayar panelindeki buton ve
-- /masterchat group komutu. En üstte "Grup oluştur", altında mevcut gruplar (düzenle / sil).
function ns.AddChatGroupEntries(description)
	description:CreateButton(L.GROUP_CREATE, function()
		ns.OpenGroupDialog()
	end)
	local groups = ns.db.groups
	if #groups > 0 then
		description:CreateDivider()
		for index, group in ipairs(groups) do
			local submenu = description:CreateButton(group.name)
			submenu:CreateButton(L.GROUP_EDIT, function()
				ns.OpenGroupDialog(index)
			end)
			submenu:CreateButton(L.GROUP_DELETE, function()
				ns.DeleteGroup(index)
			end)
		end
	end
	description:CreateDivider()
	description:CreateCheckbox(L.CHAT_GROUP_SHOW, function()
		return ns.db.chatGroup
	end, function()
		ns:Set("chatGroup", not ns.db.chatGroup)
	end)
end

function ns.OpenChatGroupMenu(owner)
	-- Kumanda modunda Blizzard menüsü yerine MasterChat'in kendi paneli (QuickPanel.lua).
	if ns.IsGamepadUI() then
		ns.OpenQuickPanel(owner)
		return
	end
	MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
		rootDescription:CreateTitle(L.CHAT_GROUP_MENU)
		ns.AddChatGroupEntries(rootDescription)
	end)
end

-- Okunmamış mesaj
-- Intent: Gruptaki gizli (o an seçili olmayan) bir pencereye mesaj eklenince işaretliyoruz.
-- hooksecurefunc pencerenin AddMessage'ı bittikten sonra çalışıyor ve Blizzard'ın mesaj
-- yazmasına karışmıyor. Mesajın kendisine hiç bakılmıyor (Midnight'ta gizli değer olabilir);
-- sadece pencerenin o an görünüp görünmediği soruluyor.
local unread = {}
local hookedFrames = {}
local dots = {}

local function UpdateAlert(tab, frame)
	local dot = dots[tab]
	if not dot then
		return
	end
	if ns.groupDots[tab] and unread[frame] then
		dot.alert:Show()
		if not dot.alertAnim:IsPlaying() then
			dot.alertAnim:Play()
		end
	else
		dot.alertAnim:Stop()
		dot.alert:Hide()
	end
end

local function OnMemberMessage(frame)
	if not ns.active or frame:IsShown() then
		return
	end
	local tab = _G[frame:GetName() .. "Tab"]
	if tab and ns.groupDots[tab] and not unread[frame] then
		unread[frame] = true
		UpdateAlert(tab, frame)
	end
end

local function HookMemberFrame(frame)
	if not hookedFrames[frame] then
		hookedFrames[frame] = true
		hooksecurefunc(frame, "AddMessage", OnMemberMessage)
	end
end

-- Noktalar
local function OnDotEnter(tab)
	if not ns.groupDots[tab] then
		return
	end
	local name = ns.GetWindowName(tab:GetID())
	if name then
		GameTooltip:SetOwner(tab, "ANCHOR_TOP")
		GameTooltip:SetText(name)
		local group = ns.GetGroupOfWindow(tab:GetID())
		if group then
			GameTooltip:AddLine(group.name, 0.7, 0.7, 0.7)
		end
		GameTooltip:Show()
	end
end

local function OnDotLeave(tab)
	if GameTooltip:IsOwned(tab) then
		GameTooltip:Hide()
	end
end

local function GetDot(tab)
	local dot = dots[tab]
	if dot then
		return dot
	end
	dot = {
		halo = tab:CreateTexture(nil, "ARTWORK", nil, 1),
		fill = tab:CreateTexture(nil, "ARTWORK", nil, 2),
		alert = tab:CreateTexture(nil, "ARTWORK", nil, 3),
	}
	for _, key in ipairs({ "halo", "fill" }) do
		dot[key]:SetTexture(CIRCLE_TEXTURE)
		dot[key]:SetPoint("CENTER", tab, "BOTTOM", 0, DOT_CENTER_FROM_BOTTOM)
	end
	dot.halo:SetSize(HALO_SIZE, HALO_SIZE)

	dot.alert:SetTexture(ALERT_TEXTURE)
	dot.alert:SetBlendMode("ADD")
	dot.alert:SetSize(ALERT_WIDTH, ALERT_HEIGHT)
	dot.alert:SetPoint("CENTER", tab, "BOTTOM", 0, ALERT_CENTER_FROM_BOTTOM)
	dot.alert:Hide()
	-- Intent: Yanıp sönme kendi animasyonumuz. Blizzard'ın ortak "eşzamanlı parlama" listesine
	-- kayıt olmuyoruz; o liste Blizzard sekmelerinin parlamasını da yönettiği için eklenti
	-- yazarsa onları kirletebilirdi.
	dot.alertAnim = dot.alert:CreateAnimationGroup()
	dot.alertAnim:SetLooping("REPEAT")
	local fadeIn = dot.alertAnim:CreateAnimation("Alpha")
	fadeIn:SetFromAlpha(0.25)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(0.8)
	fadeIn:SetOrder(1)
	local fadeOut = dot.alertAnim:CreateAnimation("Alpha")
	fadeOut:SetFromAlpha(1)
	fadeOut:SetToAlpha(0.25)
	fadeOut:SetDuration(0.8)
	fadeOut:SetOrder(2)

	-- Intent: Nokta adı göstermediği için üstüne gelince pencerenin ve grubun adı ipucu olarak çıkıyor.
	tab:HookScript("OnEnter", OnDotEnter)
	tab:HookScript("OnLeave", OnDotLeave)
	dots[tab] = dot
	return dot
end

-- Seçili pencerenin noktası biraz daha büyük ve etrafında aynı renkte yumuşak bir hale var.
function ns.StyleGroupDot(tab, frame, selected, hover)
	local dot = GetDot(tab)
	HookMemberFrame(frame)
	local color = ns.GetTabColor(frame)
	tab:GetFontString():SetAlpha(0)

	local size = selected and DOT_SELECTED_SIZE or DOT_SIZE
	local alpha = (selected or hover) and 1 or 0.6
	dot.fill:SetSize(size, size)
	dot.fill:SetVertexColor(color[1], color[2], color[3], alpha)
	dot.fill:Show()

	if selected or hover then
		dot.halo:SetVertexColor(color[1], color[2], color[3], selected and 0.35 or 0.18)
		dot.halo:Show()
	else
		dot.halo:Hide()
	end

	if selected then
		unread[frame] = nil
	end
	UpdateAlert(tab, frame)
end

function ns.HideGroupDot(tab)
	local dot = dots[tab]
	if dot then
		dot.fill:Hide()
		dot.halo:Hide()
		dot.alertAnim:Stop()
		dot.alert:Hide()
	end
	tab:GetFontString():SetAlpha(1)
end

-- Ortak kutu
-- Intent: Kutu, nokta sekmelerinin içinde durduğu kaydırılabilir şeridin bir parçası; böylece
-- şeritle birlikte hareket ediyor ve şeridin kenarında onunla birlikte kırpılıyor. Sekmelerin
-- arkasında çizilsin diye çerçeve seviyesi şeridin kendi seviyesine eşitleniyor. Fareyi
-- yakalamıyor, tıklamalar alttaki sekmelere gidiyor.
local boxes = {}

local function GetBox(index, parent)
	local box = boxes[index]
	if not box then
		box = CreateFrame("Frame", nil, parent)
		box:EnableMouse(false)
		box:SetHeight(BOX_HEIGHT)
		box.fill = ns.CreatePill(box, CIRCLE_TEXTURE, "BACKGROUND", 1)
		box.border = ns.CreatePill(box, BORDER_TEXTURE, "BACKGROUND", 2)
		ns.LayoutPill(box.fill, box, BOX_HEIGHT, 0, 0, 0)
		ns.LayoutPill(box.border, box, BOX_HEIGHT, 0, 0, 0)
		boxes[index] = box
	end
	if box:GetParent() ~= parent then
		box:SetParent(parent)
	end
	box:SetFrameLevel(parent:GetFrameLevel())
	return box
end

-- Intent: Aynı gruptan yan yana duran nokta sekmeleri tek bir kutuya giriyor. Araya başka bir
-- sekme ya da başka bir grubun noktası girerse yeni kutu başlıyor. Sekme sırasını kullanıcı
-- sürükleyerek değiştiriyor; sırayı eklenti kodundan değiştirmek Blizzard'ın sekme listesine
-- yazmak olurdu (yukarıdaki açıklama).
function ns.RefreshGroup()
	local runs = {}
	local current
	for _, frame in ipairs(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES) do
		local tab = _G[frame:GetName() .. "Tab"]
		local group = tab and ns.groupDots[tab] and ns.GetGroupOfWindow(frame:GetID())
		if group then
			if current and current.group == group then
				current.last = tab
			else
				current = { group = group, first = tab, last = tab }
				table.insert(runs, current)
			end
		else
			current = nil
		end
	end

	local opacity = ns.db.tabOpacity
	local neutral = ns.GetColor("colorNeutral")
	for index, run in ipairs(runs) do
		local box = GetBox(index, run.first:GetParent())
		box:ClearAllPoints()
		box:SetPoint("BOTTOMLEFT", run.first, "BOTTOMLEFT", 0, BOX_BOTTOM)
		box:SetPoint("BOTTOMRIGHT", run.last, "BOTTOMRIGHT", 0, BOX_BOTTOM)
		ns.SetPiecesColor(box.fill, BOX_FILL[1], BOX_FILL[2], BOX_FILL[3], BOX_FILL[4] * opacity)
		ns.SetPiecesColor(box.border, neutral[1], neutral[2], neutral[3], BOX_BORDER_ALPHA * opacity)
		box:Show()
	end
	for index = #runs + 1, #boxes do
		boxes[index]:Hide()
	end
end

-- Pencere adı şeridi
local label

local function OnLabelUpdate(self, elapsed)
	self.elapsed = self.elapsed + elapsed
	if self.elapsed <= LABEL_HOLD then
		return
	end
	local progress = (self.elapsed - LABEL_HOLD) / LABEL_FADE
	if progress >= 1 then
		self:Hide()
	else
		self:SetAlpha(1 - progress)
	end
end

-- Intent: Şerit fareyi yakalamıyor; görünürken bile alttaki satırdaki linklere tıklanabiliyor.
-- Solma için Blizzard'ın ortak UIFrameFadeOut listesini kullanmıyoruz; o liste Blizzard'ın kendi
-- pencerelerini de soldurduğu için eklentinin oraya yazması onları kirletebilir.
local function CreateLabel()
	label = CreateFrame("Frame", nil, UIParent)
	label:SetFrameStrata("MEDIUM")
	label:EnableMouse(false)
	label.fill = ns.CreatePill(label, CIRCLE_TEXTURE, "BACKGROUND", 1)
	ns.SetPiecesColor(label.fill, LABEL_FILL[1], LABEL_FILL[2], LABEL_FILL[3], LABEL_FILL[4])
	label.dot = label:CreateTexture(nil, "ARTWORK")
	label.dot:SetTexture(CIRCLE_TEXTURE)
	label.dot:SetSize(DOT_SELECTED_SIZE, DOT_SELECTED_SIZE)
	label.dot:SetPoint("LEFT", label, "LEFT", LABEL_PADDING, 0)
	label.text = label:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
	label.text:SetPoint("LEFT", label.dot, "RIGHT", 5, 0)
	label.text:SetJustifyH("LEFT")
	label:SetScript("OnUpdate", OnLabelUpdate)
	label:Hide()
end

-- Intent: Şerit chat penceresinin en üst satırını kaplıyor (isteğe göre tasarım). Yüksekliği
-- pencerenin yazı boyutundan hesaplanıyor; yazı büyütülünce şerit de büyüyor ve tam bir satırı
-- örtüyor. Yazı "Grup adı · Pencere adı" biçiminde, grup adı soluk.
local function ShowNameLabel(frame)
	local name = ns.GetWindowName(frame:GetID())
	if not name then
		return
	end
	if not label then
		CreateLabel()
	end
	local fontFile, fontSize, fontFlags = frame:GetFont()
	fontSize = (type(fontSize) == "number" and fontSize > 0) and fontSize or 14
	local height = math.floor(fontSize + 6)

	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2)
	label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)
	label:SetHeight(height)
	ns.LayoutPill(label.fill, label, height, 0, 0, 0)
	if fontFile then
		label.text:SetFont(fontFile, fontSize, fontFlags)
	end

	local color = ns.GetTabColor(frame)
	local r = color[1] + (1 - color[1]) * 0.35
	local g = color[2] + (1 - color[2]) * 0.35
	local b = color[3] + (1 - color[3]) * 0.35
	label.dot:SetVertexColor(color[1], color[2], color[3], 1)
	local group = ns.GetGroupOfWindow(frame:GetID())
	local prefix = group and ("|cff9aa3b5" .. group.name .. "  ·  |r") or ""
	label.text:SetText(prefix .. name)
	label.text:SetTextColor(r, g, b)

	label.elapsed = 0
	label:SetAlpha(1)
	label:Show()
end

local function HideNameLabel()
	if label then
		label:Hide()
	end
end

function Group:Init()
	-- Intent: Pencere seçimi değişince (noktaya tıklandı ya da başka bir sekmeye geçildi)
	-- Blizzard FCFDock_SelectWindow'u çağırıyor. Arkasından, seçilen pencere gruptaysa adını
	-- gösteriyoruz ve bildirimini söndürüyoruz; grupta değilse açık kalmış şeridi kapatıyoruz.
	hooksecurefunc("FCFDock_SelectWindow", function(dock, frame)
		if not ns.active or dock ~= GENERAL_CHAT_DOCK or not frame then
			return
		end
		unread[frame] = nil
		local tab = _G[frame:GetName() .. "Tab"]
		if tab then
			UpdateAlert(tab, frame)
		end
		if ns.db.groupNameLabel and tab and ns.groupDots[tab] and not ns.IsChatHidden() then
			ShowNameLabel(frame)
		else
			HideNameLabel()
		end
	end)
end

function Group:Apply()
	-- Noktalar ve kutu Tabs.lua'nın sekme düzeninde çiziliyor; burada sadece ayar kapandıysa
	-- açık kalmış ad şeridini kapatıyoruz.
	if not (ns.IsGroupActive() and ns.db.groupNameLabel) or ns.IsChatHidden() then
		HideNameLabel()
	end
end

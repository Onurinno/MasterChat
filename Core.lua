local addonName, ns = ...
local L = ns.L

-- Intent: Mimari karar. MasterChat chat'i sıfırdan çizmez, Blizzard'ın kendi chat pencerelerini
-- yeniden giydirir. Alternatif (Chattynator gibi tamamen yeni bir pencere) linkler, kanallar,
-- fısıltı sekmeleri, Edit Mode ve Midnight'taki gizli mesaj kuralları gibi her şeyi yeniden
-- yazmayı gerektirirdi. Giydirme yaklaşımında oyunun tüm chat özellikleri olduğu gibi çalışır.

-- Intent: Ayarların tek kaynağı. Yeni bir ayar eklerken önce varsayılanını buraya yaz; InitDB
-- eksik anahtarları buradan doldurduğu için eski sürümü kullananların kayıtları bozulmaz.
-- Renkler Blizzard'ın renk seçicisinin kullandığı "ffRRGGBB" yazısı olarak saklanıyor; ayar
-- panelindeki renk kutusu bu biçimi doğrudan okuyup yazıyor.
ns.defaults = {
	-- Sekmeler
	hideCombatLog = false,
	modernTabs = true,
	tabStyle = "underline",
	coloredTabs = true,
	tabOpacity = 0.6,
	fitTabs = true,
	alwaysShowTabs = true,
	newWindowButton = true,
	chatGroup = true,
	groupNameLabel = true,
	-- Sekme renkleri
	colorGeneral = "ff388fff",
	colorCombat = "ffff8c29",
	colorGuild = "ff40cc52",
	colorWhisper = "ffb86bff",
	colorTrade = "ffffcc2e",
	colorGroup = "ff33ccd9",
	colorLoot = "fff2668c",
	colorOther = "ff4dd9a6",
	colorNeutral = "ff9aa3b5",
	-- Pencere
	modernBackground = true,
	backgroundOpacity = 0,
	showScrollBar = false,
	styleEditBox = true,
	arrowHistory = true,
	textCopy = true,
	urlLinks = true,
	hideBottomArrow = true,
	chatHistoryLines = 20,
	hideChatButton = true,
	chatHidden = false,
	-- Butonlar
	hideSocialButton = true,
	compactButtons = true,
	minimalIcons = true,
	buttonIdleAlpha = 0.25,
	buttonOffsetX = 0,
	buttonOffsetY = 0,
	-- Zaman damgası
	showTimestamps = false,
	timestampFormat = "hms_styled",
	-- Kumanda (Controller.lua)
	controllerNavigation = true,
	-- Ekranda büyük mesajlar (ScreenMessages.lua). Oyuncunun isteği: fısıltı ve Battle.net
	-- fısıltısı açık gelsin; grup kanalları kalabalık olabildiği için kapalı. Konum ekran
	-- yüksekliğinin yüzdesi (üstten), süre saniye, boy punto.
	popupMessages = true,
	popupWhisper = true,
	popupBNWhisper = true,
	popupParty = false,
	popupRaid = false,
	popupInstance = false,
	popupDuration = 8,
	popupFontSize = 22,
	-- Ailenin ortak yerleşim planı (Master Controller docs/yerlesim, 2026-12-03): orta üst,
	-- nefes sayacının altı; %25 kaydırıcının adımına oturuyor (plan %23 diyor).
	popupPosition = 0.25,
	-- Fısıltı mektupları (Letters.lua). Oyuncunun isteği "opsiyonel"; oyunda görülmeden
	-- varsayılan yapılmıyor, kapalı geliyor. Yer ve boy ayrı tabloda (letterPlace, InitDB).
	whisperLetters = false,
	-- Ayar değil, hatırlatma: kumanda modundaki chat stili ipucu girişte bir kez yazıldı mı.
	chatStyleTipShown = false,
}

ns.modules = {}

-- Intent: Klasör ve dosya adı boşluksuz "MasterChat" (WoW eklenti klasörlerinde boşluk kullanılmıyor);
-- oyunda görünen ad "Master ClearChat".
ns.DISPLAY_NAME = "Master ClearChat"

ns.MEDIA_PATH = "Interface\\AddOns\\" .. addonName .. "\\Media\\"

-- Intent: Sekme stilleri ve kullandıkları dokular tek yerde. Sekmeler (Tabs.lua) ve + butonu
-- (NewWindow.lua) aynı tabloyu okuyor; böylece stil değişince ikisi hep birlikte değişiyor.
-- "underline" stilinde kutu yok, seçili sekmenin altında ince bir renk çizgisi var; çizgi de
-- kapsül dokusuyla çiziliyor ki uçları yuvarlak olsun.
ns.TAB_STYLES = {
	capsule = { fill = ns.MEDIA_PATH .. "CapsuleFill", border = ns.MEDIA_PATH .. "CapsuleBorder" },
	box = { fill = ns.MEDIA_PATH .. "TabFill", border = ns.MEDIA_PATH .. "TabBorder" },
	underline = { fill = ns.MEDIA_PATH .. "CapsuleFill", border = ns.MEDIA_PATH .. "CapsuleBorder", underline = true },
}
ns.TAB_STYLE_ORDER = { "underline", "capsule", "box" }

function ns.GetTabStyle()
	return ns.TAB_STYLES[ns.db.tabStyle] or ns.TAB_STYLES.capsule
end

-- Renkler
-- Intent: Ayarlardan gelen renk yazısı ("ffRRGGBB") her sekme çiziminde yeniden çözülmesin
-- diye önbellekte tutuluyor; yazı değişince önbellek kendiliğinden yenileniyor. Bozuk bir
-- kayıt (elle düzenlenmiş dosya) eklentiyi çökertmesin, varsayılan renge düşsün.
function ns.ParseHexColor(hex)
	if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x%x%x$") then
		return nil
	end
	return {
		tonumber(hex:sub(3, 4), 16) / 255,
		tonumber(hex:sub(5, 6), 16) / 255,
		tonumber(hex:sub(7, 8), 16) / 255,
	}
end

function ns.ToHexColor(r, g, b)
	local function Byte(value)
		return math.max(0, math.min(255, math.floor(value * 255 + 0.5)))
	end
	return ("ff%02x%02x%02x"):format(Byte(r), Byte(g), Byte(b))
end

local colorCache = {}

local function GetCachedColor(cacheKey, hex, fallbackHex)
	local cached = colorCache[cacheKey]
	if cached and cached.hex == hex then
		return cached
	end
	local color = ns.ParseHexColor(hex) or ns.ParseHexColor(fallbackHex) or { 1, 1, 1 }
	color.hex = hex
	colorCache[cacheKey] = color
	return color
end

function ns.GetColor(key)
	return GetCachedColor(key, ns.db[key], ns.defaults[key])
end

-- Intent: Kullanıcı tek bir sekmeye kendi rengini verebiliyor (+ butonunun sağ tık menüsü).
-- Kalıcı pencereler 1-10 arası numaralarıyla saklanıyor; geçici fısıltı pencerelerinin numarası
-- her açılışta değiştiği için onlara pencere rengi verilmiyor.
function ns.GetWindowColor(windowID)
	local hex = ns.db.windowColors[windowID]
	if not hex then
		return nil
	end
	return GetCachedColor("window" .. windowID, hex, nil)
end

function ns.SetWindowColor(windowID, hex)
	ns.db.windowColors[windowID] = hex
	ns:ApplyAll()
end

-- Intent: Pencere adı birçok yerde gösteriliyor (+ menüsü, grup ipucu, ad şeridi). Midnight'ta
-- ad gizli değer olabileceği için okuma tek yerde ve korumalı yapılıyor.
function ns.GetWindowName(windowID)
	local name = GetChatWindowInfo(windowID)
	if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name == "" then
		return nil
	end
	return name
end

-- Hap şekli
-- Intent: Sekmeler, yazı kutusu ve + butonu aynı yuvarlak "hap" şeklini kullanıyor. Şekil üç
-- parçadan oluşuyor (sol köşe, uzayan orta, sağ köşe). Tek parça doku genişliğe gerilseydi
-- yuvarlak köşeler basılıp bozulurdu. Ortak yardımcı, her modülün aynı kesim oranlarını
-- kullanmasını garanti ediyor.
local PILL_TEXCOORDS = { { 0, 0.5 }, { 0.48, 0.52 }, { 0.5, 1 } }

function ns.CreatePill(parent, file, layer, subLevel)
	local pieces = {}
	for index, coords in ipairs(PILL_TEXCOORDS) do
		local texture = parent:CreateTexture(nil, layer, nil, subLevel)
		texture:SetTexture(file)
		texture:SetTexCoord(coords[1], coords[2], 0, 1)
		pieces[index] = texture
	end
	return pieces
end

-- Hapı ebeveynin içine, dikeyde ortalı yerleştirir. Köşe parçası yüksekliğin yarısı olunca
-- 32x32'lik dokunun köşeleri bozulmadan ölçekleniyor.
function ns.LayoutPill(pieces, parent, height, insetLeft, insetRight, offsetY)
	local left, middle, right = pieces[1], pieces[2], pieces[3]
	local capWidth = height / 2
	left:ClearAllPoints()
	left:SetSize(capWidth, height)
	left:SetPoint("LEFT", parent, "LEFT", insetLeft, offsetY)
	right:ClearAllPoints()
	right:SetSize(capWidth, height)
	right:SetPoint("RIGHT", parent, "RIGHT", -insetRight, offsetY)
	middle:ClearAllPoints()
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
end

function ns.SetPiecesShown(pieces, shown)
	for _, piece in ipairs(pieces) do
		piece:SetShown(shown)
	end
end

function ns.SetPiecesColor(pieces, r, g, b, a)
	for _, piece in ipairs(pieces) do
		piece:SetVertexColor(r, g, b, a)
	end
end

function ns.SetPiecesTexture(pieces, file)
	for _, piece in ipairs(pieces) do
		piece:SetTexture(file)
	end
end

-- Yuvarlak köşeli kutu
-- Intent: Chat arka planı her yöne uzayabilen bir kutu; bunun için dokuyu dokuz parçaya
-- bölüyoruz: dört köşe sabit boyutta kalıyor, kenarlar ve orta uzuyor. Blizzard'ın tek dokulu
-- "nine-slice" yöntemi de var ama köşenin ekranda kaç piksel çizileceğini oyunda denemeden
-- bilemiyoruz; dokuz parçada köşe boyutunu biz veriyoruz.
local BOX_TEXCOORDS = {
	{ 0, 0.5, 0, 0.5 }, -- sol üst köşe
	{ 0.48, 0.52, 0, 0.5 }, -- üst kenar
	{ 0.5, 1, 0, 0.5 }, -- sağ üst köşe
	{ 0, 0.5, 0.48, 0.52 }, -- sol kenar
	{ 0.48, 0.52, 0.48, 0.52 }, -- orta
	{ 0.5, 1, 0.48, 0.52 }, -- sağ kenar
	{ 0, 0.5, 0.5, 1 }, -- sol alt köşe
	{ 0.48, 0.52, 0.5, 1 }, -- alt kenar
	{ 0.5, 1, 0.5, 1 }, -- sağ alt köşe
}

function ns.CreateBox(parent, file, layer, subLevel)
	local pieces = {}
	for index, coords in ipairs(BOX_TEXCOORDS) do
		local texture = parent:CreateTexture(nil, layer, nil, subLevel)
		texture:SetTexture(file)
		texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		pieces[index] = texture
	end
	return pieces
end

function ns.LayoutBox(pieces, target, corner)
	local topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight = unpack(pieces)
	for _, piece in ipairs(pieces) do
		piece:ClearAllPoints()
	end
	topLeft:SetSize(corner, corner)
	topLeft:SetPoint("TOPLEFT", target, "TOPLEFT")
	topRight:SetSize(corner, corner)
	topRight:SetPoint("TOPRIGHT", target, "TOPRIGHT")
	bottomLeft:SetSize(corner, corner)
	bottomLeft:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT")
	bottomRight:SetSize(corner, corner)
	bottomRight:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT")
	top:SetPoint("TOPLEFT", topLeft, "TOPRIGHT")
	top:SetPoint("BOTTOMRIGHT", topRight, "BOTTOMLEFT")
	bottom:SetPoint("TOPLEFT", bottomLeft, "TOPRIGHT")
	bottom:SetPoint("BOTTOMRIGHT", bottomRight, "BOTTOMLEFT")
	left:SetPoint("TOPLEFT", topLeft, "BOTTOMLEFT")
	left:SetPoint("BOTTOMRIGHT", bottomLeft, "TOPRIGHT")
	right:SetPoint("TOPLEFT", topRight, "BOTTOMLEFT")
	right:SetPoint("BOTTOMRIGHT", bottomRight, "TOPRIGHT")
	center:SetPoint("TOPLEFT", topLeft, "BOTTOMRIGHT")
	center:SetPoint("BOTTOMRIGHT", bottomRight, "TOPLEFT")
end

-- Intent: Çakışan bir eklenti varsa (aynı butonları ve pencereleri o da taşıyor) MasterChat hiçbir
-- şeye dokunmaz. İki eklentinin aynı çerçeveyi sırayla çekiştirmesi, sebebi zor bulunan görsel
-- hatalar üretir; açıkça uyarmak daha dürüst. "SadeChat" ve "ClearChat" bu eklentinin eski adları: eski klasör
-- AddOns'ta unutulursa ikisi aynı anda çalışmasın.
ns.active = false
local CONFLICTING_ADDONS = { "Chattynator", "SadeChat", "ClearChat" }

function ns.Print(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cff4da6ff" .. ns.DISPLAY_NAME .. "|r: " .. message)
end

function ns:RegisterModule(module)
	table.insert(self.modules, module)
end

-- Intent: CHAT_FRAMES, Blizzard'ın açtığı her chat penceresinin listesi. Sonradan açılan geçici
-- fısıltı pencereleri (ChatFrame11 ve sonrası) de buraya eklendiği için 1-10 arası sabit bir
-- döngü yerine bu liste kullanılıyor.
function ns.ForEachChatFrame(callback)
	for _, frameName in ipairs(CHAT_FRAMES) do
		local frame = _G[frameName]
		if frame then
			callback(frame)
		end
	end
end

-- Intent: Her modül kendi Apply fonksiyonunda ayarları okuyup durumu baştan kurar (aç ya da geri
-- al). Böylece ayar değiştiğinde, pencere eklendiğinde ya da giriş yapıldığında aynı tek fonksiyon
-- çağrılıyor. Bir modülün hatası diğerlerini durdurmasın diye her biri ayrı korunuyor; hata yine
-- de oyunun hata penceresine (veya BugSack'e) düşer, sessizce yutulmaz.
function ns:ApplyAll()
	if not self.active then
		return
	end
	local handler = geterrorhandler()
	for _, module in ipairs(self.modules) do
		xpcall(function()
			module:Apply()
		end, handler)
	end
end

function ns:Set(key, value)
	self.db[key] = value
	self:ApplyAll()
end

-- Intent: Sıfırlamak, kayıttaki değerleri silmek demek; silinen her ayar otomatik olarak
-- varsayılanına düşüyor (aşağıdaki metatable).
function ns:ResetToDefaults()
	for key in pairs(self.defaults) do
		self.db[key] = nil
	end
	self.db.windowColors = {}
	self.db.groups = {}
	-- Mektupların yeri ve boyu (iki arayüz kipinin kaydı da bu tablonun içinde).
	self.db.letterPlace = {}
	self:ApplyAll()
end

-- Intent: Kayıt dosyasına sadece kullanıcının değiştirdiği ayarlar yazılıyor; değiştirilmemiş
-- bir ayar okunduğunda metatable onu varsayılanlar tablosundan veriyor. Böylece yeni bir sürümde
-- bir varsayılanı değiştirirsek (örneğin sekme stili), o ayara hiç dokunmamış herkes yeni
-- varsayılanı otomatik alıyor. Oyun kayıt dosyasını yazarken metatable'ı yok sayar, yani
-- varsayılanlar dosyaya karışmaz.
local DB_VERSION = 2

local function InitDB()
	if type(MasterChatDB) ~= "table" then
		MasterChatDB = { dbVersion = DB_VERSION }
	end
	local db = MasterChatDB

	-- Intent: İlk MasterChat sürümü (32d34bd) bütün varsayılanları kayda yazıyordu. O kayıtta
	-- varsayılana eşit duran değerler büyük ihtimalle kullanıcının seçimi değil; onları silip yeni
	-- varsayılanlara düşmelerini sağlıyoruz. O sürümde sekme stilinin varsayılanı "capsule" idi.
	if not db.dbVersion then
		if db.tabStyle == "capsule" then
			db.tabStyle = nil
		end
		for key, value in pairs(ns.defaults) do
			if db[key] == value then
				db[key] = nil
			end
		end
		db.dbVersion = DB_VERSION
	end

	-- Pencereye özel renkler ve chat grupları ayrı tablolar; varsayılanlar listesinde olmadıkları
	-- için burada açılıyorlar. Pencereler numarasıyla saklanıyor.
	if type(db.windowColors) ~= "table" then
		db.windowColors = {}
	end
	if type(db.groups) ~= "table" then
		db.groups = {}
	end
	-- Yazı kutusunda ok tuşlarıyla geri getirilen gönderilmiş mesajlar (EditBox.lua). Kayıtta
	-- duruyor ki /reload ve oyuna yeniden girişten sonra da geri getirilebilsinler.
	if type(db.inputHistory) ~= "table" then
		db.inputHistory = {}
	end
	-- Fısıltı mektuplarının yeri ve boyu (Letters.lua): { x, y, scale }; boşken sohbetin üstü.
	if type(db.letterPlace) ~= "table" then
		db.letterPlace = {}
	end
	-- Intent: Bir önceki sürümde tek, isimsiz bir grup vardı (groupMembers). İçinde pencere varsa
	-- "Group 1" adıyla yeni gruplar listesine taşınıyor ki kurulan grup kaybolmasın.
	if type(db.groupMembers) == "table" then
		if next(db.groupMembers) ~= nil and #db.groups == 0 then
			table.insert(db.groups, { name = L.GROUP_DEFAULT_NAME:format(1), members = db.groupMembers })
		end
		db.groupMembers = nil
	end
	setmetatable(db, { __index = ns.defaults })
	ns.db = db

	-- Intent: Son konuşmalar karaktere özel kaydediliyor (ChatHistory.lua); farklı karakterlerin
	-- loncası ve kanalları farklı olduğu için bir karakterin mesajları ötekinde görünmesin.
	if type(MasterChatCharDB) ~= "table" then
		MasterChatCharDB = {}
	end
	if type(MasterChatCharDB.chatHistory) ~= "table" then
		MasterChatCharDB.chatHistory = {}
	end
	-- Fısıltı mektupları: konuşmalar karaktere özel (Letters.lua).
	if type(MasterChatCharDB.letters) ~= "table" then
		MasterChatCharDB.letters = {}
	end
	ns.charDB = MasterChatCharDB
end

local function FindConflict()
	for _, name in ipairs(CONFLICTING_ADDONS) do
		if C_AddOns.IsAddOnLoaded(name) then
			return name
		end
	end
	return nil
end

local function OnLogin()
	local conflict = FindConflict()
	if conflict then
		ns.Print(L.CONFLICT:format(conflict, conflict))
		return
	end

	ns.active = true
	local handler = geterrorhandler()
	for _, module in ipairs(ns.modules) do
		if module.Init then
			xpcall(function()
				module:Init()
			end, handler)
		end
	end
	ns:ApplyAll()

	-- Intent: Yeni fısıltı sekmesi açıldığında ya da pencere düzeni değiştiğinde yeni çıkan
	-- sekmeler de aynı görünümü alsın. hooksecurefunc Blizzard fonksiyonu bittikten sonra çalışır
	-- ve onun güvenli çalışmasını bozmaz; doğrudan fonksiyonu değiştirmek bozardı.
	hooksecurefunc("FCF_OpenTemporaryWindow", function()
		ns:ApplyAll()
	end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= addonName then
			return
		end
		self:UnregisterEvent("ADDON_LOADED")
		InitDB()
		-- Intent: Master Forever ailesi yüklenecekse ayarlar ailenin ortak penceresinde durur
		-- (Family.lua) ve oyunun paneline sadece bir yönlendirme konur. Ailenin gerçekten gelip
		-- gelmediği girişte belli olduğu için o durumda panel girişte kurulur. Aile yoksa
		-- (retail dahil) panel eskisi gibi hemen, tam kurulur.
		if ns.Family.Expected() then
			ns.settingsDeferred = true
		else
			ns:CreateSettings()
		end
	elseif event == "PLAYER_LOGIN" then
		if ns.settingsDeferred then
			-- Intent: Karar bir kare sonra verilir. Ailenin penceresi de girişte kuruluyor ve
			-- hangi eklentinin giriş olayını önce aldığı belli değil; ayrıca ailenin eski bir
			-- sürümünde kayıt tutmuş ama açabileceğimiz ortak pencere olmayabilir
			-- (Family.Confirm). Ancak pencere gerçekten açılabiliyorsa oyunun paneline
			-- yönlendirme konur; yoksa panel tam kurulur.
			C_Timer.After(0, function()
				ns.settingsDeferred = nil
				if ns.Family.Confirm() then
					ns:CreateSettingsPointer()
				else
					ns:CreateSettings()
				end
			end)
		end
		OnLogin()
		if ns.active then
			self:RegisterEvent("UPDATE_CHAT_WINDOWS")
			self:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS")
		end
	else
		ns:ApplyAll()
	end
end)

function ns.OpenSettings()
	-- Master Forever ailesi yüklüyse ayarlar ailenin ortak penceresinde (Family.lua). O pencere
	-- ailenin kendi penceresi, kumandayla da kullanılıyor; oyunun paneli açılmıyor.
	if ns.Family.Open() then
		return
	end
	-- Kumanda modunda ayar paneli eklenti kodundan açılmıyor (neden: QuickPanel.lua); oyuncuya
	-- panelin yolunu söylüyoruz, paneli kendisi Blizzard'ın menüsünden açıyor.
	if ns.IsGamepadUI() then
		ns.Print(L.SETTINGS_GAMEPAD_HINT)
		return
	end
	if ns.settingsCategory then
		Settings.OpenToCategory(ns.settingsCategory:GetID())
	end
end

-- Intent: Combat Log gizleme en çok aranan ayar ama ayar panelinin içinde kalınca gözden
-- kaçabiliyor. Paneli açmadan tek komutla açıp kapatılabilsin ve ne olduğu sohbete yazılsın.
function ns.ToggleCombatLog()
	ns:Set("hideCombatLog", not ns.db.hideCombatLog)
	ns.Print(ns.db.hideCombatLog and L.COMBAT_LOG_HIDDEN or L.COMBAT_LOG_SHOWN)
end

-- Intent: Komutlar eklentinin adına (Master ClearChat) uyuyor: kısa /mcc ve uzun /masterclearchat.
-- Önceki adın komutları (/masterchat, /mchat) eski alışkanlıklar bozulmasın diye çalışmaya devam
-- ediyor ama yardım metinlerinde geçmiyor.
SLASH_MASTERCHAT1 = "/mcc"
SLASH_MASTERCHAT2 = "/masterclearchat"
SLASH_MASTERCHAT3 = "/masterchat"
SLASH_MASTERCHAT4 = "/mchat"
SlashCmdList.MASTERCHAT = function(message)
	local command = strtrim(message or ""):lower()
	if command == "reset" then
		ns:ResetToDefaults()
		ns.Print(L.RESET_DONE)
	elseif command == "help" then
		ns.Print(L.SLASH_HELP)
	elseif command == "combatlog" then
		ns.ToggleCombatLog()
	elseif command == "hide" then
		ns.ToggleChatHidden()
	elseif command == "group" then
		-- Menü fare imlecinin olduğu yerde açılıyor.
		ns.OpenChatGroupMenu(UIParent)
	elseif command == "letters" then
		-- Fısıltı mektuplarının yerini ayarla (Letters.lua): ailenin düzenleme kipi ya da kendi
		-- taşıma kipimiz.
		ns.MoveLetters()
	elseif command == "menu" then
		-- Master ClearChat'in kendi hızlı paneli; kumandayla da kullanılıyor (QuickPanel.lua).
		MasterClearChat.ToggleMenu()
	else
		-- Aile yüklüyken komut ailenin öteki komutları gibi: bölüm açıksa kapatır.
		if not ns.Family.Toggle() then
			ns.OpenSettings()
		end
	end
end

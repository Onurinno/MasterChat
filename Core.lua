local addonName, ns = ...
local L = ns.L

-- Intent: Mimari karar. SadeChat chat'i sıfırdan çizmez, Blizzard'ın kendi chat pencerelerini
-- yeniden giydirir. Alternatif (Chattynator gibi tamamen yeni bir pencere) linkler, kanallar,
-- fısıltı sekmeleri, Edit Mode ve Midnight'taki gizli mesaj kuralları gibi her şeyi yeniden
-- yazmayı gerektirirdi. Giydirme yaklaşımında oyunun tüm chat özellikleri olduğu gibi çalışır.

-- Intent: Ayarların tek kaynağı. Yeni bir ayar eklerken önce varsayılanını buraya yaz; InitDB
-- eksik anahtarları buradan doldurduğu için eski sürümü kullananların kayıtları bozulmaz.
ns.defaults = {
	coloredTabs = true,
	fitTabs = true,
	alwaysShowTabs = true,
	hideCombatLog = false,
	newWindowButton = true,
	hideBackground = true,
	styleEditBox = true,
	hideSocialButton = true,
	compactButtons = true,
	minimalIcons = true,
	buttonIdleAlpha = 0.25,
	buttonOffsetX = 0,
	buttonOffsetY = 0,
	showTimestamps = false,
	timestampFormat = "hms_styled",
}

ns.modules = {}

ns.MEDIA_PATH = "Interface\\AddOns\\" .. addonName .. "\\Media\\"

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

-- Intent: Çakışan bir eklenti varsa (aynı butonları ve pencereleri o da taşıyor) SadeChat hiçbir
-- şeye dokunmaz. İki eklentinin aynı çerçeveyi sırayla çekiştirmesi, sebebi zor bulunan görsel
-- hatalar üretir; açıkça uyarmak daha dürüst.
ns.active = false
local CONFLICTING_ADDONS = { "Chattynator" }

function ns.Print(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cff4da6ffSadeChat|r: " .. message)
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

function ns:ResetToDefaults()
	for key, value in pairs(self.defaults) do
		self.db[key] = value
	end
	self:ApplyAll()
end

local function InitDB()
	if type(SadeChatDB) ~= "table" then
		SadeChatDB = {}
	end
	for key, value in pairs(ns.defaults) do
		if SadeChatDB[key] == nil then
			SadeChatDB[key] = value
		end
	end
	ns.db = SadeChatDB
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
		ns:CreateSettings()
	elseif event == "PLAYER_LOGIN" then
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

SLASH_SADECHAT1 = "/sadechat"
SlashCmdList.SADECHAT = function(message)
	local command = strtrim(message or ""):lower()
	if command == "reset" then
		ns:ResetToDefaults()
		ns.Print(L.RESET_DONE)
	elseif command == "help" then
		ns.Print(L.SLASH_HELP)
	elseif command == "combatlog" then
		ns.ToggleCombatLog()
	else
		ns.OpenSettings()
	end
end

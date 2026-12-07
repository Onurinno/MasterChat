-- Master ClearChat duman testi, "aile var ama eski" senaryosu (tools/smoke.js çalıştırır; önce
-- wowmock.lua ve smoke-mocks.lua yüklenir).
--
-- Intent: Oyuncu Master ClearChat'i güncelleyip ailenin geri kalanını eski bırakabilir. Ailenin
-- 2 Aralık 2026'dan eski sürümünde (Master Controller 0.4.0, çekirdek 2) sayfa kayıt kapıları
-- var ama ortak "Master Forever" penceresi yok: Settings.OpenAddon yok, pencere MC'nin kendi
-- penceresi. O durumda ayarlar oyunun panelinde TAM kalmalı ve /mcc oraya gitmeli; yoksa
-- oyuncu ayarlara hiç ulaşamaz (yayın öncesi denetimde gerçek 0.4.0 çekirdeğiyle görüldü).
-- Eski çekirdek burada küçük bir taklit: depoda eski sürümün kopyası durmuyor. Gerçek eski
-- çekirdekle denemek için: `git archive v0.5.0 MasterCore` ile çıkar, MCC_CORE_DIR ile göster
-- (o yol "aile var" senaryosunu o çekirdekle çalıştırır).

Mock.gamepadUI = false
InputUtil = { IsGamepadUIEnabled = function() return Mock.gamepadUI end }

-- Oyunun eklenti listesi: Master ClearChat ve eski çekirdek taşıyan bir aile eklentisi.
local installed = { { "MasterChat" }, { "MasterHost", 2 } }
C_AddOns = {
	GetNumAddOns = function() return #installed end,
	GetAddOnMetadata = function(addon, field)
		local entry = type(addon) == "number" and installed[addon] or nil
		if field == "X-MasterCore" then
			return entry and entry[2] and tostring(entry[2]) or nil
		end
		return nil
	end,
	IsAddOnLoadable = function() return true end,
	IsAddOnLoaded = function() return false end,
}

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
local created = { full = 0, pointer = 0 }
ns.CreateSettings = function() created.full = created.full + 1 end
ns.CreateSettingsPointer = function() created.pointer = created.pointer + 1 end
local Family = ns.Family

Mock.Fire("ADDON_LOADED", "MasterChat")

-- Eski çekirdek: kayıt kapıları ve metin tabloları var; ayar penceresi kendi penceresi
-- (Open / Toggle / Close), bir eklentinin bölümünü açan kapı (OpenAddon) yok.
local pages, groups = {}, 0
MasterCore = {
	LOCALES = { tr = {}, en = {} },
	L = setmetatable({}, { __index = function(_, key) return key end }),
	RegisterSettingsGroup = function() groups = groups + 1 end,
	RegisterSettingsPageFor = function(addon, spec) pages[#pages + 1] = { addon = addon, spec = spec } end,
	Settings = { Open = function() end, Toggle = function() end, Close = function() end },
}
Mock.Fire("ADDON_LOADED", "MasterHost")

Step("eski çekirdek: kayıt kapıları olduğu için sayfalar kaydolur, panel girişe kalır", function()
	assert(Family.Expected(), "aile bekleniyor")
	assert(Family.IsRegistered(), "kayıt")
	Eq(groups, 1, "başlık")
	assert(#pages >= 3, "sayfalar: " .. #pages)
	Eq(created.full + created.pointer, 0, "panel henüz kurulmadı")
end)

Mock.Fire("PLAYER_LOGIN")
-- Eski çekirdek penceresini girişte kurdu.
MasterCore.Settings.window = { frame = { IsShown = function() return false end } }
Mock.Fire("PLAYER_ENTERING_WORLD")
assert(ns.active, "eklenti girişte açılmadı")

Step("giriş olayının içinde karar verilmez (ailenin penceresi o an kurulmamış olabilir)", function()
	Eq(created.full + created.pointer, 0, "panel bir kare sonra")
end)

Mock.Advance(0.1)

Step("açılamayan pencere: oyunun paneli TAM kurulur, yönlendirme konmaz, kayıt yok sayılır", function()
	Eq(created.full, 1, "tam panel")
	Eq(created.pointer, 0, "yönlendirme")
	assert(ns.settingsDeferred == nil)
	assert(not Family.IsRegistered(), "kayıt yok sayılır (hızlı panel de oyunun yolunu söyler)")
	assert(not Family.Open() and not Family.Toggle(), "ortak pencere açılamaz")
end)

Step("komut oyunun paneline gider", function()
	local opened = 0
	Settings = { OpenToCategory = function() opened = opened + 1 end }
	ns.settingsCategory = { GetID = function() return 7 end }
	SlashCmdList.MASTERCHAT("")
	Eq(opened, 1, "oyunun paneli")
	ns.OpenSettings()
	Eq(opened, 2, "menüdeki ayarlar düğmesi de")
	ns.settingsCategory = nil
end)

Step("fısıltı mektupları eski çekirdekte de açılır (düzenleme kipi yoksa kendi taşıma kipi)", function()
	ns:Set("whisperLetters", true)
	ns.PreviewLetter()
	ns.MoveLetters()
	Mock.Advance(1)
end)

print(("  %d adım"):format(steps))

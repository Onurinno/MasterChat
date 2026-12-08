-- Master ClearChat duman testinin adımları (tools/smoke.js çalıştırır; sahte oyun ortamı
-- Master Controller deposunun wowmock.lua dosyası, bu dosyadan önce yüklenir).
--
-- Intent: Fısıltı mektuplarının mantığını oyuna girmeden sınamak; Master Forever ailesi
-- yokken ayarların oyunun panelinde kaldığını da. Sahte oyun parçaları tools/smoke-mocks.lua'da
-- (bu dosyadan önce yüklenir). Aile yüklüyken ortak ayar penceresi: tools/smoke-family.lua.

---------------------------------------------------------------------------
-- Eklentiyi yükle
---------------------------------------------------------------------------

local ns = {}
for index, name in ipairs(ADDON_FILES) do
	local chunk, err = load(ADDON_SOURCES[index], "@" .. name)
	assert(chunk, err)
	chunk("MasterChat", ns)
end
-- Ayar paneli (Settings.lua) yüklenmiyor; Core.lua onu ADDON_LOADED'da kuruyor. Kaç kez ve
-- hangisinin (tam panel / yönlendirme) kurulduğu sayılır.
local created = { full = 0, pointer = 0 }
ns.CreateSettings = function() created.full = created.full + 1 end
ns.CreateSettingsPointer = function() created.pointer = created.pointer + 1 end
Mock.Fire("ADDON_LOADED", "MasterChat")
Mock.Fire("PLAYER_LOGIN")
Mock.Fire("PLAYER_ENTERING_WORLD")
assert(ns.active, "eklenti girişte açılmadı")

local Letters = ns.Letters
local L = ns.L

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

local function Convs() return MasterChatCharDB.letters end

-- Fısıltı olayı, belgedeki alan sırasıyla (17 alan).
local function Whisper(event, text, name, guid, bnID, lineID, flags)
	Mock.Fire(event, text, name, "", "", "", flags or "", 0, 0, "", 0, lineID or 1, guid or "", bnID or 0, false, false, false, false)
end

local function Cursor(x, y) Mock.cursorPos = { x, y } end

-- Zarfın üstünde fare düğmesi: bas, (isteğe bağlı) imleci gezdir, bırak.
local function Press(letter, button, x, y)
	Cursor(x, y)
	Mock.mouseDown[button] = true
	letter:GetScript("OnMouseDown")(letter, button)
end
local function Release(letter, button)
	Mock.mouseDown[button] = false
	letter:GetScript("OnMouseUp")(letter, button)
end
local function Click(letter, button)
	Press(letter, button or "LeftButton", 100, 100)
	Release(letter, button or "LeftButton")
end
local function Drag(letter, toX, toY)
	Press(letter, "LeftButton", 100, 100)
	Cursor(toX, toY)
	Mock.Update(0.05)
	Release(letter, "LeftButton")
end

---------------------------------------------------------------------------
-- Adımlar
---------------------------------------------------------------------------

Step("aile yokken ayarlar oyunun panelinde: tam panel hemen kurulur, ortak pencere yok", function()
	assert(_G.MasterCore == nil, "bu senaryoda ortak çekirdek yok")
	assert(not ns.Family.Expected(), "aile beklenmiyor")
	Eq(created.full, 1, "tam panel")
	Eq(created.pointer, 0, "yönlendirme")
	assert(ns.settingsDeferred == nil, "panel girişe ertelenmedi")
	assert(not ns.Family.IsRegistered() and not ns.Family.Open() and not ns.Family.Toggle(), "ortak pencere açılamaz")
	-- Komut oyunun paneline gider (kumanda arayüzü yokken; kategori bu testte kurulmadı).
	local opened = 0
	Settings = { OpenToCategory = function() opened = opened + 1 end }
	ns.settingsCategory = { GetID = function() return 7 end }
	SlashCmdList.MASTERCHAT("")
	Eq(opened, 1, "oyunun paneli")
	ns.settingsCategory = nil
end)

Step("mektuplar varsayılan kapalı: fısıltı zarf açmaz", function()
	Eq(ns.db.whisperLetters, false, "varsayılan")
	Whisper("CHAT_MSG_WHISPER", "selam", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 0, "konuşma sayısı")
end)

Step("çekirdek yokken kendi taşıma kipi: sürükle taşır, tık bitirir, sağ tık varsayılan", function()
	ns.MoveLetters()
	Eq(#Mock.chat > 0 and Mock.chat[#Mock.chat]:find(L.LETTERS_OFF_HINT, 1, true) ~= nil, true, "kapalıyken uyarı")
	ns:Set("whisperLetters", true)
	Eq(ns.db.letterPlace.x, nil, "taşınmamış yer")
	ns.MoveLetters()
	-- Örnek zarf: en son yaratılan, fareyi dinleyen çerçeve.
	local ghost
	for _, frame in ipairs(Mock.frames) do
		if frame.hint and frame:IsShown() then ghost = frame end
	end
	assert(ghost, "örnek zarf görünmedi")
	-- Varsayılan yer: sohbetin sağ üst köşesi (440, 230) + sekme payı 34.
	local point, _, relative, x, y = ghost:GetPoint(1)
	Eq(point, "BOTTOMRIGHT", "çapa")
	Eq(relative, "BOTTOMLEFT", "ekran köşesi")
	Eq(x, 440, "varsayılan x")
	Eq(y, 264, "varsayılan y")
	Cursor(500, 300)
	ghost:GetScript("OnMouseDown")(ghost, "LeftButton")
	Cursor(560, 340)
	Mock.Update(0.05)
	Eq(ns.db.letterPlace.x, 500, "taşınan x")
	Eq(ns.db.letterPlace.y, 304, "taşınan y")
	ghost:GetScript("OnMouseUp")(ghost, "LeftButton")
	Eq(ghost:IsShown(), true, "sürükleme bitince kip açık kalır")
	ghost:GetScript("OnMouseUp")(ghost, "RightButton")
	Eq(ns.db.letterPlace.x, nil, "sağ tık varsayılana döndürür")
	ghost:GetScript("OnMouseDown")(ghost, "LeftButton")
	ghost:GetScript("OnMouseUp")(ghost, "LeftButton")
	Eq(ghost:IsShown(), false, "tık kipi bitirir")
end)

local ayla

Step("gelen fısıltı: kişi başına bir zarf, düşerek gelir, okunmamış sayılır", function()
	Whisper("CHAT_MSG_WHISPER", "selam {rt1}", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 1, "konuşma sayısı")
	ayla = Convs()[1]
	Eq(ayla.key, "W:ayla", "anahtar (görünen ad, küçük harf)")
	Eq(ayla.name, "Ayla", "görünen ad")
	Eq(ayla.target, "Ayla-Deneme", "gönderme hedefi tam ad")
	Eq(ayla.class, "ROGUE", "sınıf")
	Eq(ayla.unread, 1, "okunmamış")
	Eq(ayla.lines[1].text, "selam <yıldız>", "işaret simgeye döner")
	local letter, window = Letters.Frames(ayla)
	assert(letter and letter:IsShown(), "zarf görünmüyor")
	Eq(window, nil, "pencere kendiliğinden açılmaz")
	Eq(letter:GetAlpha(), 0, "geliş: saydam başlar")
	local _, _, _, x, y = letter:GetPoint(1)
	Eq(x, 440, "sıranın ilk yeri x")
	Eq(y, 264 + 46, "geliş: yukarıdan başlar")
	Mock.Update(0.25)
	Mock.Update(0.25)
	Mock.Update(0.25)
	Eq(letter:GetAlpha(), 1, "geliş bitti")
	_, _, _, x, y = letter:GetPoint(1)
	Eq(y, 264, "geliş: yerine oturdu")
	Whisper("CHAT_MSG_WHISPER", "orada mısın", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 1, "aynı kişi aynı zarf")
	Eq(ayla.unread, 2, "okunmamış artar")
	Mock.Update(0.4)
end)

Step("giden fısıltı: zarfı olan konuşmaya eklenir, yeni zarf açmaz", function()
	Whisper("CHAT_MSG_WHISPER_INFORM", "kimse yok mu", "Yabanci-Baska", "Player-1-X")
	Eq(#Convs(), 1, "giden fısıltı zarf açmaz")
	Whisper("CHAT_MSG_WHISPER_INFORM", "buradayım", "Ayla-Deneme", "Player-1-BEN")
	Eq(#ayla.lines, 3, "satır eklendi")
	Eq(ayla.lines[3].out, true, "giden diye işaretli")
	Eq(ayla.unread, 2, "giden okunmamış sayılmaz")
	Eq(ayla.class, "ROGUE", "giden mesaj sınıfı değiştirmez")
end)

Step("gizli, GM ve sansürlü mesaj", function()
	Whisper("CHAT_MSG_WHISPER", SECRET, SECRET, SECRET)
	Whisper("CHAT_MSG_WHISPER", "gm yazısı", "Gm-Deneme", "Player-1-GM", 0, 1, "GM")
	Eq(#Convs(), 1, "gizli ve GM zarf açmaz")
	Whisper("CHAT_MSG_WHISPER", "kaba söz", "Ayla-Deneme", "Player-1-AYLA", 0, 99)
	Eq(ayla.lines[#ayla.lines].text, L.LETTERS_CENSORED, "sansürlü satır olduğu gibi gösterilmez")
end)

Step("basılı tutmak açmaz; bırakış açar, ikinci tık kapatır", function()
	local letter = Letters.Frames(ayla)
	Press(letter, "LeftButton", 100, 100)
	for _ = 1, 20 do Mock.Update(0.1) end
	local _, window = Letters.Frames(ayla)
	Eq(window, nil, "basılı tutarken pencere yok")
	Release(letter, "LeftButton")
	_, window = Letters.Frames(ayla)
	assert(window and window:IsShown(), "bırakınca pencere açılmadı")
	Eq(ayla.unread, 0, "açılınca okunmuş")
	-- Zarfın resmi: kapak kareleri sırayla oynar, sonunda açık zarf (sayfanın son karesi).
	assert(letter.icon:GetTexture():find("LetterOpenW", 1, true), "fısıltıda pembe mühürlü sayfa: " .. tostring(letter.icon:GetTexture()))
	assert(letter.flap and letter.artSheet == "open" and letter.artFrame < 8, "kapak açılmaya başladı")
	for _ = 1, 6 do Mock.Update(0.1) end
	Eq(letter.flap, nil, "kapak animasyonu bitti")
	Eq(letter.artFrame, 8, "açık zarf")
	Eq(table.concat({ letter.icon:GetTexCoord() }, " "), "0.75 1.0 0.5 1.0", "son karenin kesimi")
	-- Açıkken gelen mesaj okunmamış sayılmaz.
	Whisper("CHAT_MSG_WHISPER", "geldim", "Ayla-Deneme", "Player-1-AYLA")
	Eq(ayla.unread, 0, "açıkken okunmamış artmaz")
	Click(letter)
	_, window = Letters.Frames(ayla)
	Eq(window, nil, "ikinci tık kapatır")
	Eq(#Convs(), 1, "kapatmak konuşmayı silmez")
end)

Step("sürükleme pencere açmaz: serbest yere bırakılır, sıranın yanına bırakılınca geri oturur", function()
	local letter = Letters.Frames(ayla)
	-- Eşiğin altında oynama tıktır.
	Press(letter, "LeftButton", 100, 100)
	Cursor(104, 97)
	Mock.Update(0.05)
	Release(letter, "LeftButton")
	local _, window = Letters.Frames(ayla)
	assert(window, "küçük oynama tık sayılmadı")
	Click(letter)
	-- Eşiğin üstü sürüklemedir.
	Drag(letter, 700, 600)
	_, window = Letters.Frames(ayla)
	Eq(window, nil, "sürükleme pencere açmaz")
	Eq(ayla.x, 440 + 600, "bırakılan yer x")
	Eq(ayla.y, 264 + 500, "bırakılan yer y")
	local _, _, _, x, y = letter:GetPoint(1)
	Eq(x, 1040, "zarf bırakılan yerde")
	Eq(y, 764, "zarf bırakılan yerde")
	-- Serbest zarfı sıranın ilk yerine yakın bırak: köşe (1040, 764) -> (450, 270).
	Press(letter, "LeftButton", 1000, 780)
	Cursor(410, 286)
	Mock.Update(0.05)
	Release(letter, "LeftButton")
	Eq(ayla.x, nil, "sıraya geri oturdu")
	_, _, _, x, y = letter:GetPoint(1)
	Eq(x, 440, "sıradaki yerinde")
end)

Step("yazı kutusundan cevap: oyunun gönderme fonksiyonu; kilitte gönderilmez, yazı kutuda kalır", function()
	local letter = Letters.Frames(ayla)
	Click(letter)
	local _, window = Letters.Frames(ayla)
	window.input:SetText("  merhaba  ")
	window.input:GetScript("OnEnterPressed")(window.input)
	local sent = Mock.sent[#Mock.sent]
	Eq(sent[1], "chat", "gönderme yolu")
	Eq(sent[2], "merhaba", "yazı kırpıldı")
	Eq(sent[3], "WHISPER", "tür")
	Eq(sent[4], "Ayla-Deneme", "hedef tam ad")
	Eq(window.input:GetText(), "", "kutu boşaldı")
	window.input:SetText("   ")
	local before = #Mock.sent
	window.input:GetScript("OnEnterPressed")(window.input)
	Eq(#Mock.sent, before, "boş yazı gönderilmez")
	Mock.lockdown = true
	window.input:SetText("kilitte")
	window.input:GetScript("OnEnterPressed")(window.input)
	Eq(#Mock.sent, before, "kilitte gönderme yok")
	Eq(#Mock.handed, 0, "oyunun yazı kutusu eklentiden açılmaz")
	Eq(window.input:GetText(), "kilitte", "yazı kutuda kaldı")
	Eq(Mock.chat[#Mock.chat]:find(L.LETTERS_SEND_LOCKED, 1, true) ~= nil, true, "neden sohbete yazıldı")
	Mock.lockdown = false
	Click(letter)
end)

Step("sohbete bırakmak: sekme sırasına hap olarak oturur, konuşma sohbetin yerinde açılır", function()
	local letter = Letters.Frames(ayla)
	Mock.overChat = true
	Drag(letter, 300, 150)
	Mock.overChat = false
	Eq(#Mock.tabs, 0, "oyunun pencere açma kodu çağrılmaz")
	Eq(ayla.tab, true, "konuşma sekme halinde")
	Eq(ayla.x, nil, "serbest yer silindi")
	Eq(#Convs(), 1, "konuşma duruyor")
	Eq(letter.tabSkin, true, "hap görünüşü")
	Eq(letter.icon:IsShown(), false, "zarf ikonu gizli")
	Eq(letter.tabName:GetText(), "Ayla", "hapta ad")
	-- Genel sekmesinin sağı 90 + boşluk 5 = hapın solu. Genişlik: 8 + ikon 12 + 4 + ad (4 harf x 6) + 9.
	local width, height = letter:GetSize()
	Eq(height, 18, "hap yüksekliği sekmelerinki")
	Eq(width, 57, "hap genişliği ada göre")
	local point, _, _, x, y = letter:GetPoint(1)
	Eq(point, "BOTTOMRIGHT", "çapa")
	Eq(x, 95 + 57, "sekme sırasının sonunda")
	Eq(y, 230 + 11 - 9, "sekmelerin hizasında")
	-- Tık: konuşma seçili sohbet penceresinin yerinde.
	Click(letter)
	local _, window = Letters.Frames(ayla)
	assert(window and window:IsShown(), "konuşma açılmadı")
	local _, relative = window:GetPoint(1)
	Eq(relative, ChatFrame1, "sohbet penceresinin yerinde")
	Eq(window:GetNumPoints(), 2, "sohbetin boyunu alır")
	-- Oyunun bir sekmesine tıklanınca kapanır (kanca).
	FCF_Tab_OnClick(ChatFrame1Tab, "LeftButton")
	Eq(Mock.tabClicks, 1, "oyunun kendi tıklaması çalıştı")
	_, window = Letters.Frames(ayla)
	Eq(window, nil, "oyunun sekmesine tıklanınca konuşma kapanır")
	-- Seçili pencere değişince de kapanır (kumandayla sekme değiştirme).
	Click(letter)
	Mock.selectedChat = ChatFrame2
	Mock.Update(0.25)
	_, window = Letters.Frames(ayla)
	Eq(window, nil, "seçili pencere değişince konuşma kapanır")
	Mock.selectedChat = ChatFrame1
	-- Sekme sırası uzayınca hap izler.
	Mock.tabRight = 190
	Mock.Update(0.25)
	_, _, _, x = letter:GetPoint(1)
	Eq(x, 195 + 57, "hap sıranın yeni sonunda")
	Mock.tabRight = nil
	Mock.Update(0.25)
	-- Sekme halindeyken gelen mesaj okunmamış sayılır; yeni zarf açmaz.
	Whisper("CHAT_MSG_WHISPER", "sekmedeyim", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 1, "aynı konuşma")
	Eq(ayla.unread, 1, "okunmamış")
	Mock.Update(0.1)
	-- Sohbetten dışarı sürüklenince yeniden zarf.
	Drag(letter, 900, 700)
	Eq(ayla.tab, nil, "sekme hali bitti")
	Eq(letter.tabSkin, false, "zarf görünüşü")
	Eq(type(ayla.x), "number", "bırakılan yerde")
	width, height = letter:GetSize()
	Eq(width, 48, "zarf hücresi")
	Letters.Remove(ayla)
	-- Oyunun kendi açtığı fısıltı sekmesi olan kişiye zarf açılmaz (fısıltı modu "yeni sekme").
	Mock.dedicated["whisper;;ayla-deneme"] = 1
	Whisper("CHAT_MSG_WHISPER", "sekmedeyim", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 0, "oyunun sekmesi olana zarf açılmaz")
	Mock.dedicated = {}
end)

Step("sağ tık konuşmayı tamamen kapatır", function()
	Whisper("CHAT_MSG_WHISPER", "yine ben", "Ayla-Deneme", "Player-1-AYLA")
	Eq(#Convs(), 1, "yeni zarf")
	local conv = Convs()[1]
	local letter = Letters.Frames(conv)
	Click(letter)
	Click(letter, "RightButton")
	Eq(#Convs(), 0, "konuşma silindi")
	Eq(letter:IsShown(), false, "zarf kalktı")
	Eq(Letters.Frames(conv), nil, "pencere ve zarf bırakıldı")
end)

Step("Battle.net: anahtar BattleTag, ad kodu oturumda, cevap hesap numarasına", function()
	Whisper("CHAT_MSG_BN_WHISPER", "naber", "|Kq7|k", "", 7)
	Eq(#Convs(), 1, "konuşma")
	local conv = Convs()[1]
	Eq(conv.key, "B:Kedi#1234", "anahtar BattleTag")
	Eq(conv.name, "Kedi", "kayıttaki ad kısa BattleTag")
	Eq(conv.class, "MAGE", "oyundaki karakterin sınıfı")
	Eq(conv.target, nil, "ad kodu kayda yazılmaz")
	local letter = Letters.Frames(conv)
	Eq(letter.name:GetText(), "|Kq7|k", "oturumda ad kodu gösterilir")
	Click(letter)
	local _, window = Letters.Frames(conv)
	window.input:SetText("iyiyim")
	window.input:GetScript("OnEnterPressed")(window.input)
	local sent = Mock.sent[#Mock.sent]
	Eq(sent[1], "bnet", "Battle.net yolu")
	Eq(sent[3], 7, "hesap numarası")
	Whisper("CHAT_MSG_BN_WHISPER_INFORM", "iyiyim", "|Kq7|k", "", 7)
	Eq(#conv.lines, 2, "giden satır aynı konuşmada")
	Click(letter)
end)

Step("kayıt: düz veri, örnek ve oturumluk konuşma girmez; yeniden girişte arkadaş listesinden bulunur", function()
	ns.PreviewLetter()
	Whisper("CHAT_MSG_BN_WHISPER", "etiketsiz", "|Kq9|k", "", 9)
	Eq(#Convs(), 3, "üç zarf")
	Eq(Convs()[3].session, true, "BattleTag'siz konuşma oturumluk")
	Mock.Fire("PLAYER_LOGOUT")
	Eq(#Convs(), 1, "kayıtta sadece gerçek konuşma")
	local function Plain(value, where)
		local kind = type(value)
		assert(kind ~= "function" and kind ~= "userdata", "kayıtta veri olmayan değer: " .. where)
		if kind == "table" then
			assert(getmetatable(value) == nil, "kayıtta çerçeve / metatablolu tablo: " .. where)
			for key, inner in pairs(value) do
				Plain(inner, where .. "." .. tostring(key))
			end
		end
	end
	Plain(Convs(), "letters")
	local conv = Convs()[1]
	Eq(conv.key, "B:Kedi#1234", "kalan konuşma")
	-- Yeni oturum taklidi: ad kodu ve numara unutuldu, arkadaş listesinde yeni numarayla duruyor.
	Letters.Remove(conv)
	MasterChatCharDB.letters[1] = { key = "B:Kedi#1234", kind = "BN_WHISPER", name = "Kedi", battleTag = "Kedi#1234",
		lines = { { t = 1, text = "naber" }, "bozuk satır" }, unread = 1 }
	MasterChatCharDB.letters[2] = { key = 5, kind = "WHISPER", lines = {} }
	Letters:Init()
	Eq(#Convs(), 1, "bozuk konuşma atıldı")
	conv = Convs()[1]
	Eq(#conv.lines, 1, "bozuk satır atıldı")
	ns:ApplyAll()
	local letter = Letters.Frames(conv)
	assert(letter and letter:IsShown(), "kayıttaki zarf geri gelmedi")
	Eq(letter:GetAlpha(), 1, "geri gelen zarf animasyonsuz")
	Eq(letter.name:GetText(), "Kedi", "ad kodu yokken kısa BattleTag")
	Mock.friends[2] = { bnetAccountID = 21, accountName = "|Kq21|k", battleTag = "Kedi#1234", gameAccountInfo = {} }
	Click(letter)
	local _, window = Letters.Frames(conv)
	window.input:SetText("döndüm")
	window.input:GetScript("OnEnterPressed")(window.input)
	local sent = Mock.sent[#Mock.sent]
	Eq(sent[1], "bnet", "Battle.net yolu")
	Eq(sent[3], 21, "arkadaş listesinden bulunan yeni hesap numarası")
	-- Sekme hali de kayda girer ve geri gelir.
	conv.tab = true
	ns:ApplyAll()
	Eq(letter.tabSkin, true, "kayıttaki sekme hali")
	Eq(#Mock.tabs, 0, "oyunun pencere açma kodu hiç çağrılmadı")
	Letters.Remove(conv)
end)

Step("sınır: on ikiden fazla konuşmada en eski gider; zarflar sola dizilir, dolunca üst sıraya", function()
	for index = 1, 13 do
		Whisper("CHAT_MSG_WHISPER", "mesaj", "Oyuncu" .. index .. "-Deneme", "")
	end
	Eq(#Convs(), 12, "en fazla on iki")
	Eq(Convs()[1].name, "Oyuncu2", "en eski gitti")
	for _ = 1, 6 do Mock.Update(0.1) end
	local function Corner(index)
		local letter = Letters.Frames(Convs()[index])
		local _, _, _, x, y = letter:GetPoint(1)
		return x, y
	end
	local x1, y1 = Corner(1)
	local x2, y2 = Corner(2)
	Eq(x1, 440, "ilk yer")
	Eq(x2, 440 - 54, "ikinci yer solda (48 + 6)")
	Eq(y2, y1, "aynı sıra")
	-- (440 - 8 + 6) / 54 = 8 zarf bir sıraya sığar.
	local x9, y9 = Corner(9)
	Eq(x9, 440, "dokuzuncu üst sıranın başında")
	Eq(y9, 264 + 56, "üst sıra (50 + 6)")
	for index = #Convs(), 1, -1 do
		Letters.Remove(Convs()[index])
	end
end)

Step("zarfın resmi: gelirken gelme kareleri, sonra kapalı zarf; kapak açılır ve geri kapanır; Battle.net camgöbeği", function()
	Eq(table.concat({ Letters.FrameCoords(1) }, " "), "0.0 0.25 0.0 0.5", "ilk kare sol üst")
	Eq(table.concat({ Letters.FrameCoords(5) }, " "), "0.0 0.25 0.5 1.0", "beşinci kare ikinci satır")
	-- Yeni konuşma: zarf düşerken gelme sayfasının kareleri ilerler.
	Whisper("CHAT_MSG_WHISPER", "resim", "Resimci-Deneme", "Player-1-RESIM")
	local conv
	for _, entry in ipairs(Convs()) do
		if entry.key == "W:resimci" then
			conv = entry
		end
	end
	assert(conv, "konuşma açıldı")
	local letter = Letters.Frames(conv)
	assert(letter.anim and letter.anim.kind == "arrive", "geliş animasyonu")
	assert(letter.icon:GetTexture():find("LetterArriveW", 1, true) and letter.artFrame == 1, "gelme sayfası, ilk kare")
	Mock.Update(0.3)
	assert(letter.artSheet == "arrive" and letter.artFrame > 1 and letter.artFrame <= 8, "kareler ilerliyor: " .. tostring(letter.artFrame))
	for _ = 1, 5 do Mock.Update(0.1) end
	Eq(letter.anim, nil, "geliş bitti")
	assert(letter.icon:GetTexture():find("LetterOpenW", 1, true), "duran zarf açılma sayfasında")
	Eq(letter.artFrame, 1, "kapalı zarf")
	Eq(({ letter.icon:GetVertexColor() })[1], 1, "resim boyanmaz")
	-- Aç: kareler ileri; yarıda kapat: bulunduğu kareden geri döner.
	Click(letter)
	Mock.Update(0.12)
	local mid = letter.artFrame
	assert(mid > 1 and mid < 8 and letter.flap, "kapak yarıda: " .. tostring(mid))
	Click(letter)
	Eq(letter.flap.to, 1, "yön değişti")
	Eq(letter.flap.from, mid, "bulunduğu kareden")
	for _ = 1, 5 do Mock.Update(0.1) end
	Eq(letter.artFrame, 1, "kapalı zarfa döndü")
	Eq(letter.flap, nil, "animasyon bitti")
	-- Geliş sürerken açılırsa zarf yerine oturur ve kapak ilk kareden açılır.
	Letters.Remove(conv)
	Whisper("CHAT_MSG_BN_WHISPER", "selam", "|Kq7|k", "", 7)
	local bnet
	for _, entry in ipairs(Convs()) do
		if entry.kind == "BN_WHISPER" then
			bnet = entry
		end
	end
	local bnLetter = Letters.Frames(bnet)
	assert(bnLetter.icon:GetTexture():find("LetterArriveB", 1, true), "Battle.net'te camgöbeği mühürlü gelme sayfası")
	Click(bnLetter)
	Eq(bnLetter.anim, nil, "açılınca geliş kesilir")
	assert(bnLetter.icon:GetTexture():find("LetterOpenB", 1, true) and bnLetter.flap and bnLetter.flap.from == 1, "kapak ilk kareden açılır")
	for _ = 1, 5 do Mock.Update(0.1) end
	Eq(bnLetter.artFrame, 8, "açık zarf")
	Letters.Remove(bnet)
end)

Step("tuşla açma: okunmamış en yeni zarf açılır, ikinci basış kapatır", function()
	Whisper("CHAT_MSG_WHISPER", "bir", "Bir-Deneme", "")
	Whisper("CHAT_MSG_WHISPER", "iki", "Iki-Deneme", "")
	local first, second = Convs()[1], Convs()[2]
	Click((Letters.Frames(second)))
	Click((Letters.Frames(second)))
	Eq(second.unread, 0, "ikinci okundu")
	MasterClearChat.ToggleLetter()
	local _, window = Letters.Frames(first)
	assert(window, "okunmamışı olan zarf açılmadı")
	MasterChatLetterButton:Click()
	_, window = Letters.Frames(first)
	Eq(window, nil, "ikinci basış kapatır")
	MasterClearChat.ToggleLetter()
	_, window = Letters.Frames(second)
	assert(window, "okunmamış yokken en yeni zarf açılmadı")
	MasterClearChat.ToggleLetter()
end)

Step("boy: adımına yuvarlanır ve sınırlanır", function()
	Letters.SetScale(1.23)
	Eq(Letters.GetScale(), 1.25, "adım")
	Letters.SetScale(9)
	Eq(Letters.GetScale(), 1.8, "üst sınır")
	Letters.SetScale(0.1)
	Eq(Letters.GetScale(), 0.6, "alt sınır")
	Letters.ResetPlace()
	Eq(Letters.GetScale(), 1, "sıfırlama")
end)

Step("ailenin düzenleme kipi: çekirdek varsa parça olarak kaydolur", function()
	local spec, started
	MasterCore = { EditMode = {
		Register = function(value) spec = value end,
		Start = function(id) started = id end,
		IsActive = function() return false end,
	} }
	ns:ApplyAll()
	assert(spec, "düzenleme kipine kaydolmadı")
	Eq(spec.id, "masterchat_letters", "parça kimliği")
	Eq(spec.title(), L.LETTERS_EDIT_TITLE, "başlık")
	Eq(spec.shown(), true, "özellik açıkken listelenir")
	spec.enter()
	local ghost = spec.frame()
	Eq(ghost:IsShown(), true, "kipte örnek zarf görünür")
	spec.nudge(10, -4)
	local place = spec.place.db()
	Eq(place, ns.db.letterPlace, "yer kaydı")
	Eq(place.x, 450, "taşınan x")
	Eq(place.y, 260, "taşınan y")
	local _, _, _, x, y = ghost:GetPoint(1)
	Eq(x, 450, "örnek zarf yeni yerde")
	local letter = Letters.Frames(Convs()[1])
	_, _, _, x, y = letter:GetPoint(1)
	Eq(x, 450, "zarflar da yeni yerde")
	spec.size.set(1.5)
	Eq(spec.size.get(), 1.5, "boy")
	Eq(place.scale, 1.5, "boy kayıtta")
	spec.reset()
	Eq(place.x, nil, "sıfırlama yeri siler")
	Eq(place.scale, nil, "sıfırlama boyu siler")
	spec.leave()
	Eq(ghost:IsShown(), false, "kip kapanınca örnek gizlenir")
	-- Kutu kancası (takımlar): kipin dışında da sıranın ilk yerini verir; örnek zarfın ölçeği
	-- gizliyken de kayıtlı boyda (çekirdek taşırken birimi ondan okur).
	assert(type(spec.rect) == "function", "kutu kancası yok")
	-- Sahte çerçeve ölçeği saklamıyor (GetScale hep 1): bu çerçevede saklansın.
	rawset(ghost, "SetScale", function(self, value) self.__scale = value end)
	rawset(ghost, "GetScale", function(self) return self.__scale or 1 end)
	spec.nudge(10, -4)
	spec.size.set(1.5)
	local left, bottom, right, top = spec.rect()
	Eq(right, place.x, "kutunun sağı sıranın başlangıcı")
	Eq(bottom, place.y, "kutunun altı sıranın başlangıcı")
	Eq(right - left, 48 * 1.5, "kutunun eni bir zarf (boyla)")
	Eq(top - bottom, 50 * 1.5, "kutunun boyu bir zarf (boyla)")
	Eq(ghost:GetScale(), 1.5, "gizli örnek zarfın ölçeği kayıtlı boyda")
	spec.size.set(1)
	Eq(ghost:GetScale(), 1, "boy değişince gizli örneğin ölçeği de değişir")
	ns:Set("whisperLetters", false)
	Eq(spec.rect(), nil, "özellik kapalıyken kutu yok")
	ns:Set("whisperLetters", true)
	spec.reset()
	ns.MoveLetters()
	Eq(started, "masterchat_letters", "ayarlardaki düğme ailenin kipini bizim parçayla açar")
	ns:ApplyAll()
	local again
	MasterCore.EditMode.Register = function() again = true end
	ns:ApplyAll()
	Eq(again, nil, "ikinci kez kaydolmaz")
end)

Step("kapatınca zarflar kalkar, kayıt durur; açınca geri gelir", function()
	local conv = Convs()[1]
	local letter = Letters.Frames(conv)
	ns:Set("whisperLetters", false)
	Eq(letter:IsShown(), false, "zarf kalktı")
	Eq(#Convs(), 2, "kayıt duruyor")
	Whisper("CHAT_MSG_WHISPER", "kapalıyken", "Bir-Deneme", "")
	Eq(#conv.lines, 1, "kapalıyken dinlenmez")
	ns:Set("whisperLetters", true)
	letter = Letters.Frames(conv)
	assert(letter and letter:IsShown(), "zarf geri gelmedi")
	ns:ResetToDefaults()
	Eq(ns.db.whisperLetters, false, "sıfırlama özelliği kapatır")
	Eq(next(ns.db.letterPlace), nil, "sıfırlama yeri siler")
end)

print(("%d adım geçti"):format(steps))

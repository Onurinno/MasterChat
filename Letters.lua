local _, ns = ...
local L = ns.L

local Letters = {}
ns:RegisterModule(Letters)
ns.Letters = Letters

-- Intent (oyuncu isteği, 2026-12-07): "Whisper veya battlenet whisper geldiğinde, chatbox'ın
-- üstüne animasyon ile bir mektup gelsin. (bu lokasyonu edit mode'umuzda istediğimiz gibi
-- değiştirebilelim.) mektuba tıklayınca açılır pencerede yeni whisper konuşması olsun, tekrar
-- tıklanınca kapalı mektuba geri dönsün (simge durumu gibi) Böylece mektuplar halinde konuşmaları
-- saklayıp görüntüleyebilelim. Edit mode'da belirlenen lokasyonu default lokasyon olsun, edit
-- mode dışında da istendiği gibi sürüklenebilsin. Ancak sürükleme eylemini düzgün kurgula.
-- Sürükleyecem diye üstüne mouse hold yaptığımızda açılmasın. Sağ click tamamen kapasın, ya da
-- mektubu sürükleyip chat'e getirirsek, Chat'e sekme olarak eklensin. Sürüklemek için ... ayrı
-- bir sürükleme tutma yeri yapamazsın."
--
-- Ne yapıyor: Gelen her fısıltı konuşması (kişi başına bir tane) sohbetin üstünde küçük bir zarf
-- olur. Zarf yukarıdan düşerek gelir; okunmamış mesaj varken parlar ve sayısını gösterir.
--   * Sol tık (bas ve bırak): konuşma penceresi açılır / kapanır. Pencere zarfa bağlıdır.
--   * Basılı tutup çekmek: zarf imleçle taşınır. Tutma yeri yok, zarfın kendisi tutulur.
--     Tık ile sürükleme farkı: düğme basılıyken imleç DRAG_THRESHOLD biriminden fazla oynarsa
--     sürüklemedir ve bırakınca pencere açılmaz; oynamadıysa bırakış tıktır. Basılı tutmak tek
--     başına hiçbir şey açmaz (pencere sadece bırakışta açılır).
--   * Sohbetin üstüne bırakmak: konuşma sohbetin sekme sırasına oturur (aşağıda, "Sekme hali").
--   * Sıranın yakınına bırakmak: zarf sıraya geri oturur. Başka yere bırakmak: orada kalır.
--   * Sağ tık: konuşma tamamen kapanır ve unutulur.
-- Sohbete dokunulmuyor: fısıltılar chat'te her zamanki gibi görünmeye devam eder.
--
-- Yer: Sıranın başlangıcı (ilk zarfın sağ alt köşesi) varsayılan olarak sohbet penceresinin sağ
-- üst köşesinin üstü; zarflar sola doğru dizilir, yer bitince üst sıraya geçer. Sağdan
-- başlamasının nedeni ailenin yerleşim planı (Master Controller docs/yerlesim): sohbetin sol
-- üstünde Master Class'ın blokları duruyor. Yer ve boy ailenin düzenleme kipinden değişir:
-- Master eklentilerinden biri yüklüyse ortak çekirdeğin düzenleme kipine parça olarak kaydolur
-- (MasterCore.EditMode.Register; kumanda ve fare / klavye kipinde ayrı yer). Master ClearChat
-- çekirdeği taşımıyor (kendi deposu, retail'de de çalışıyor); çekirdek yoksa aynı iş için kendi
-- küçük taşıma kipi var (ayarlardaki düğme, /mcc letters).
--
-- Kayıt: Konuşmalar karaktere özel kayıtta (MasterChatCharDB.letters) durur; /reload ve yeniden
-- girişten sonra zarflar geri gelir. Battle.net konuşmasının anahtarı BattleTag: oturum numarası
-- ve korumalı ad kodu her girişte değiştiği için kaydedilmez, gerektiğinde arkadaş listesinden
-- yeniden bulunur.
--
-- Hangi olaylar (kaynak: Gethe/wow-ui-source, forever dalı,
-- Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua): CHAT_MSG_WHISPER,
-- CHAT_MSG_BN_WHISPER (gelen) ve ..._INFORM (bizim gönderdiğimiz). Giden mesaj sadece zarfı olan
-- bir konuşmaya eklenir; kendi başlattığımız fısıltı zarf açmaz (oyuncu "geldiğinde" dedi).
--
-- Gizli değerler: Bu olaylar "SecretInChatMessagingLockdown". Sohbet kilidinde yazı ve gönderen
-- gizli değer gelir; gizli değerle anahtar kurulamaz, karşılaştırma yapılamaz, kayda yazılamaz.
-- O mesajlar için zarf açılmaz (mesaj chat'te yine görünür). ScreenMessages.lua gizli yazıyı
-- doğrudan SetText'e verebiliyor çünkü saklamıyor; burada konuşma saklandığı için atlanıyor.
--
-- Sekme hali: Sohbete bırakılan konuşma sekme sırasının sonunda (+ düğmesinden sonra) küçük bir
-- hap olur, sekmelerin stiliyle çizilir. Tıklanınca konuşma sohbet penceresinin yerinde açılır;
-- yine tıklanınca ya da oyunun bir sekmesine geçilince kapanır. Hap sohbetten dışarı
-- sürüklenirse yeniden zarf olur.
-- Neden oyunun kendi fısıltı sekmesi değil: O sekmeyi açan fonksiyon (FCF_OpenTemporaryWindow,
-- Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua) eklenti kodundan çağrılırsa pencerenin
-- alanları (isTemporary, chatType, chatTarget) eklenti eliyle yazılmış kalır; oyunun mesaj
-- işleyicisi ve sekme şeridi bu alanları her fısıltıda ve her şerit güncellemesinde okur.
-- Midnight'ta gizli adlarla karşılaştırırken hata verebilir, kumanda arayüzünde korumalı
-- çağrıları engelleyebilir (aynı sınıf sorun: NewWindow.lua ve QuickPanel.lua'nın başlıkları).
-- Eklentinin kuralı oyunun pencere açma koduna hiç girmemek; + düğmesi bunu güvenli bir tıkla
-- oyunun kendi menüsünü açarak çözüyor, fısıltı sekmesi için öyle bir güvenli yol yok (bırakma
-- hareketi bir tık değil ve o menü sadece sohbetteki bir ada sağ tıklanınca çıkıyor). Bu yüzden
-- sekme bizim çerçevemiz; oyunun sohbet pencerelerine hiçbir şey yazılmıyor.
--
-- Oyunun arayüzüne dokunuşlar (dar ve belgeli):
--   1. Kendi yazı kutumuzdan gönderme: C_ChatInfo.SendChatMessage / C_BattleNet.SendWhisper
--      (oyunun yazı kutusunun çağırdığı fonksiyonlar, Shared/ChatFrameEditBox.lua SendText).
--      Enter basışının içinden çağrılıyor. Sohbet kilidinde gönderilmiyor; oyuncuya sohbetten
--      yazması söyleniyor. Oyunun yazı kutusunu eklenti kodundan açmıyoruz (Controller.lua'daki
--      gerekçe: kumanda arayüzünde oyunun odak kodunu eklenti eliyle çalıştırır).
--   2. FCF_Tab_OnClick'e hooksecurefunc: oyunun bir sekmesine tıklanınca sohbetin yerinde açık
--      duran konuşmamız kapanır (tıklanan sekme görünsün). Sonradan çalışan, oyunun kodunu
--      değiştirmeyen kanca (Core.lua'daki FCF_OpenTemporaryWindow kancası gibi).
--   3. Oyunun pencerelerinden sadece okuma: ChatFrame1'in yeri (varsayılan yer), sekme şeridinin
--      sonu (GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES, NewWindow.lua'nın yolu), seçili sohbet
--      penceresi (FCFDock_GetSelectedWindow), imlecin hangi sohbet penceresinin üstünde olduğu,
--      FCFManager_GetNumDedicatedFrames (o kişinin oyunun açtığı bir fısıltı sekmesi varsa zarf
--      açılmaz; fısıltı modu "yeni sekme" olanlar için).

local MEDIA = ns.MEDIA_PATH

-- Zarfın hücresi: üstte ikon, altında gönderenin adı. Ölçüler UIParent birimi, boy 1 iken.
local CELL_W, CELL_H = 48, 50
local ICON_SIZE = 42
local CELL_GAP = 6

-- Intent (oyuncu, 2026-12-07: "mektup ikonu ve mektup animasyonu işi için higgsfielddan
-- faydalanalım"): zarfın resmi Higgsfield ile üretilen iki sayfadan geliyor; her sayfa sekiz
-- kare (4 sütun x 2 satır, 128'lik kareler), tools/make-letter-art.py kaynak GIF'lerden kurar.
--   open    kapalı zarftan (1. kare) açık zarfa (8. kare): kapak mühürle kalkar, mektup çıkar.
--           Duran zarf bu sayfanın ilk ya da son karesi; konuşma açılırken kareler sırayla,
--           kapanırken tersine oynar.
--   arrive  gelen zarf: eğik gelir, sallanır, konarken basılıp esner, mühürde parıltı. Zarf
--           düşerken (StepAnimation) bir kez oynar, bitince "open" sayfasının ilk karesine
--           geçilir (betik iki sayfadaki duran zarfı aynı yere hizalar).
-- Mührün rengi sohbetin rengi: fısıltıda pembe, Battle.net fısıltısında camgöbeği (eski tek
-- renkli ikon sohbet rengine boyanıyordu; renkli resim boyanamaz, o yüzden iki ayrı dosya).
-- Kareler oyunun FlipBook animasyonuyla değil, zarfların zaten çalışan saatiyle elle
-- değiştiriliyor (SetTexCoord): geri oynatma ve yarıda kesme aynı kodla, sahte oyunda sınanabilir.
-- Sekme halindeki küçük ikon (12 birim) eski tek renkli simge: resim o boyda okunmuyor.
local ART_COLUMNS, ART_ROWS, ART_FRAMES = 4, 2, 8
local ART = {
	WHISPER = { open = "LetterOpenW", arrive = "LetterArriveW" },
	BN_WHISPER = { open = "LetterOpenB", arrive = "LetterArriveB" },
}
-- Kapalı zarfın kare içindeki yeri (sol, üst, sağ, alt; betiğin yazdırdığı oranlar). Karenin
-- üst kısmı açılan kapağın yeri; rozet ve ışık zarfın gövdesine göre yerleşir.
local ART_BODY = { 0.063, 0.292, 0.963, 0.908 }
-- Kare hücrenin üstünden bu kadar taşar: kapalı zarf hücrenin üstüne yakın dursun, açılan
-- kapak hücrenin dışına uzasın (ad satırıyla çakışmasın).
local ICON_LIFT = 7
-- Kapağın tam açılma süresi (yedi kare).
local FLAP_TIME = 0.28
local SCALE_MIN, SCALE_MAX, SCALE_STEP = 0.6, 1.8, 0.05
-- Tık ile sürüklemeyi ayıran mesafe. Küçük olursa titreyen el tıkı sürüklemeye çevirir, büyük
-- olursa sürükleme geç başlar; oyunun kendi sürükleme eşiği de bu civarda.
local DRAG_THRESHOLD = 6
-- Gelme animasyonu sekiz kare, yaklaşık 70 ms'lik karelerle üretildi.
local ARRIVE_TIME = 0.6
local ARRIVE_HEIGHT = 46
local HOP_TIME = 0.3
local HOP_HEIGHT = 8
local MAX_CONVERSATIONS = 12
local MAX_LINES = 80
local WINDOW_W, WINDOW_H = 320, 214
local WINDOW_GAP = 6
-- Sohbet penceresinin üst kenarından yukarı: sekme sırasının (32 birim) üstü.
local CHAT_GAP = 34
local DOCK_SNAP = 40
local SCREEN_MARGIN = 8
local FILL_COLOR = { 0.03, 0.04, 0.06, 0.92 }
-- Sohbetin yerinde açılan konuşma arkadaki sohbet yazısını örtmeli.
local DOCKED_FILL_ALPHA = 0.98
-- Sekme hali: sekme sırasındaki hap. Ölçüler sekmelerin hapıyla aynı (Tabs.lua: 18 yüksek,
-- ortası sekmenin altından 11; NewWindow.lua: + düğmesi).
local TAB_HEIGHT = 18
local TAB_ICON = 12
local TAB_GAP = 5
local TAB_MIN_W, TAB_MAX_W = 46, 120
local TAB_CENTER_FROM_BOTTOM = 11
-- Sekme sırası oyunun: yeri değişince (yeni sekme, ad, sığdırma) haplar izlesin diye bakılır.
local TAB_POLL = 0.2
-- Sohbete bırakma alanı pencerenin üstünde sekme sırasının bu kadarını da sayar. Sıranın
-- tamamı (32) sayılmıyor: zarfların varsayılan yeri sıranın hemen üstü; arada pay kalmazsa
-- zarfı biraz aşağı çekmek istemeden sekmeye çevirirdi.
local DROP_TAB_BAND = 24
local BADGE_COLOR = { 0.86, 0.22, 0.27 }
local EDIT_ID = "masterchat_letters"

-- incoming: zarf açabilir ve okunmamış sayılır. Diğerleri bizim gönderdiklerimiz.
local EVENTS = {
	CHAT_MSG_WHISPER = { kind = "WHISPER", incoming = true },
	CHAT_MSG_WHISPER_INFORM = { kind = "WHISPER" },
	CHAT_MSG_BN_WHISPER = { kind = "BN_WHISPER", incoming = true },
	CHAT_MSG_BN_WHISPER_INFORM = { kind = "BN_WHISPER" },
}
local KIND_TAGS = { WHISPER = "LETTERS_TAG_WHISPER", BN_WHISPER = "LETTERS_TAG_BN_WHISPER" }

local function IsReadable(value)
	return not (issecretvalue and issecretvalue(value))
end

local function IsText(value)
	return IsReadable(value) and type(value) == "string" and value ~= ""
end

local function Clamp(value, low, high)
	if high < low then
		high = low
	end
	return math.max(low, math.min(high, value))
end

local function Trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function IsWanted()
	return ns.active and ns.db and ns.db.whisperLetters == true
end

-------------------------------------------------------------------------------
-- Kayıt
-------------------------------------------------------------------------------

-- Yer ve boy kendi tablosunda (MasterChatDB.letterPlace = { x, y, scale }): ailenin düzenleme
-- kipi iki arayüz kipinin yerini aynı tablonun modePlace alanında tutuyor ve "bir tabloda tek
-- parçanın yeri durur" diyor (MasterCore UI/EditMode.lua, KİPE GÖRE YER).
local function Place()
	local place = ns.db.letterPlace
	if type(place) ~= "table" then
		place = {}
		ns.db.letterPlace = place
	end
	return place
end

-- Konuşmalar: sıralı liste, en eski başta. Her biri düz veri (kayda olduğu gibi yazılır):
--   key, kind ("WHISPER" | "BN_WHISPER"), name (görünen ad), target (fısıltıda tam ad),
--   battleTag, class (sınıf dosya adı), lines = { { t, out, text } }, unread,
--   x, y (sıradan çıkarılıp bırakıldıysa sağ alt köşesinin yeri), tab (sohbetin sekme sırasında),
--   session (anahtarı oturuma bağlı: kayda girmez), preview (örnek: kayda girmez).
local function List()
	local list = ns.charDB.letters
	if type(list) ~= "table" then
		list = {}
		ns.charDB.letters = list
	end
	return list
end

-- Kayda girmeyen, oturuma ait bilgiler: konuşma -> { letter, window, token, bnID, openedAt }.
local live = {}

local function Live(conv)
	local info = live[conv]
	if not info then
		info = {}
		live[conv] = info
	end
	return info
end

local function FindByKey(key)
	for _, conv in ipairs(List()) do
		if conv.key == key then
			return conv
		end
	end
	return nil
end

-------------------------------------------------------------------------------
-- Yer hesabı
-------------------------------------------------------------------------------

local function Scale()
	return Clamp(tonumber(Place().scale) or 1, SCALE_MIN, SCALE_MAX)
end

local function ScreenSize()
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	if type(width) ~= "number" or width <= 0 then
		width = 1024
	end
	if type(height) ~= "number" or height <= 0 then
		height = 768
	end
	return width, height
end

-- İmlecin yeri, UIParent biriminde (sol alttan).
local function CursorXY()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	if type(scale) ~= "number" or scale <= 0 then
		scale = 1
	end
	return (x or 0) / scale, (y or 0) / scale
end

-- Bir zarfın sağ alt köşesi ekranda kalsın.
local function ClampCorner(x, y)
	local width, height = ScreenSize()
	local scale = Scale()
	return Clamp(x, CELL_W * scale + SCREEN_MARGIN, width - SCREEN_MARGIN),
		Clamp(y, SCREEN_MARGIN, height - CELL_H * scale - SCREEN_MARGIN)
end

-- Varsayılan başlangıç: sohbet penceresinin sağ üst köşesinin üstü. Sohbet nereye taşındıysa
-- zarflar da oradadır; pencerenin yeri okunamıyorsa (henüz yerleşmedi) sol altta sabit bir yer.
local function DefaultAnchor()
	local chat = ChatFrame1 or DEFAULT_CHAT_FRAME
	if chat and chat.GetRight and chat.GetTop then
		local right, top = chat:GetRight(), chat:GetTop()
		local chatScale, uiScale = chat:GetEffectiveScale(), UIParent:GetEffectiveScale()
		if type(right) == "number" and type(top) == "number" and type(chatScale) == "number"
			and type(uiScale) == "number" and uiScale > 0 then
			local ratio = chatScale / uiScale
			return right * ratio, top * ratio + CHAT_GAP
		end
	end
	return 440, 240
end

-- Sıranın başlangıcı: ilk zarfın sağ alt köşesi (UIParent birimi).
local function AnchorXY()
	local place = Place()
	if type(place.x) == "number" and type(place.y) == "number" then
		return ClampCorner(place.x, place.y)
	end
	return ClampCorner(DefaultAnchor())
end

-- Sıradaki index numaralı yerin sağ alt köşesi. Zarflar sola dizilir; ekranın sol kenarına
-- gelince bir üst sıraya geçer.
local function SlotXY(index)
	local anchorX, anchorY = AnchorXY()
	local scale = Scale()
	local stepX = (CELL_W + CELL_GAP) * scale
	local stepY = (CELL_H + CELL_GAP) * scale
	local perRow = math.max(1, math.floor((anchorX - SCREEN_MARGIN + CELL_GAP * scale) / stepX))
	local column = (index - 1) % perRow
	local row = math.floor((index - 1) / perRow)
	return anchorX - column * stepX, anchorY + row * stepY
end

-------------------------------------------------------------------------------
-- Görünüş yardımcıları
-------------------------------------------------------------------------------

local function ChatColor(kind)
	local info = ChatTypeInfo and ChatTypeInfo[kind]
	if info and type(info.r) == "number" then
		return info.r, info.g, info.b
	end
	if kind == "BN_WHISPER" then
		return 0, 0.92, 0.96
	end
	return 1, 0.5, 1
end

local function ClassColor(conv)
	local color = conv.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[conv.class]
	if color then
		return color.r, color.g, color.b
	end
	return nil
end

local function ColorCode(r, g, b)
	return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- Mesajlar chat yazı tipiyle (ScreenMessages.lua'daki gerekçe: oyuncunun dilinin harfleri).
local function FontFile()
	local file = ChatFontNormal and ChatFontNormal:GetFont()
	return file or STANDARD_TEXT_FONT
end

-- Battle.net arkadaşının adı oturumdayken oyunun korumalı ad kodu (yazıya konunca oyun gerçek
-- adı çizer); kod yoksa (yeni giriş, henüz mesaj gelmedi) kayıttaki kısa BattleTag.
local function DisplayName(conv)
	local info = live[conv]
	if conv.kind == "BN_WHISPER" and info and IsText(info.token) then
		return info.token
	end
	return conv.name or "?"
end

local function LineText(conv, line)
	local who
	if line.out then
		who = "|cffb9bec8" .. L.LETTERS_YOU .. "|r"
	else
		local r, g, b = ClassColor(conv)
		if not r then
			r, g, b = ChatColor(conv.kind)
		end
		who = ColorCode(r, g, b) .. DisplayName(conv) .. "|r"
	end
	return "|cff7f8795" .. date("%H:%M", line.t or 0) .. "|r " .. who .. ": " .. (line.text or "")
end

-------------------------------------------------------------------------------
-- Zarflar
-------------------------------------------------------------------------------

local letterPool = {}
local windowPool = {}
-- Fare düğmesi bir zarfın üstünde basılı: { letter, button, x, y, offX, offY, moved, upFrames }.
local press
local dragLetter
local dropHint
local driver = CreateFrame("Frame")
driver:Hide()

-- Sekme halindeki hap sekme sırasının boyunda kalır; zarfın boyu ayarlanabilir.
local function LetterScale(letter)
	return letter.tabSkin and 1 or Scale()
end

local function PlaceLetter(letter)
	local scale = LetterScale(letter)
	letter:SetScale(scale)
	letter:ClearAllPoints()
	letter:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", letter.baseX / scale, (letter.baseY + (letter.lift or 0)) / scale)
end

-- Sekme halinin rengi sekmelerin fısıltı rengi (ayarlardan değişir); renkli sekmeler kapalıysa
-- düz sekme rengi. Stil de sekmelerinki; modern sekmeler kapalıyken + düğmesi gibi sade kutu.
local function TabLook()
	local style = ns.db.modernTabs and ns.GetTabStyle() or ns.TAB_STYLES.box
	local color = ns.GetColor(ns.db.coloredTabs and "colorWhisper" or "colorNeutral")
	return style, color, ns.db.modernTabs and (ns.db.tabOpacity or 1) or 1
end

local function Lighten(value, amount)
	return value + (1 - value) * amount
end

-- Hapın rengi. wave: okunmamış mesaj varken 0-1 arası nabız (saatten); yokken nil.
local function StyleTab(letter, open, wave)
	local style, color, opacity = TabLook()
	if letter.pillStyle ~= style then
		ns.SetPiecesTexture(letter.pillFill, style.fill)
		ns.SetPiecesTexture(letter.pillBorder, style.border)
		letter.pillStyle = style
	end
	local r, g, b = color[1], color[2], color[3]
	if style.underline then
		-- "Alt çizgi" stilinde sekmelerin kutusu yok: hap da sadece ikon ve ad, açıkken altında
		-- çizgi; okunmamış varken çizgi nabız gibi atar.
		ns.SetPiecesShown(letter.pillFill, false)
		ns.SetPiecesShown(letter.pillBorder, false)
		ns.SetPiecesShown(letter.pillLine, open or wave ~= nil)
		ns.SetPiecesColor(letter.pillLine, Lighten(r, 0.15), Lighten(g, 0.15), Lighten(b, 0.15),
			open and (0.5 + 0.5 * opacity) or (0.25 + 0.6 * (wave or 0)))
	else
		ns.SetPiecesShown(letter.pillFill, true)
		ns.SetPiecesShown(letter.pillBorder, true)
		ns.SetPiecesShown(letter.pillLine, false)
		local shade = open and 0.85 or 0.32
		ns.SetPiecesColor(letter.pillFill, r * shade, g * shade, b * shade, (open and 0.95 or 0.8) * opacity)
		local borderAlpha = open and 0.9 or 0.45
		if wave then
			borderAlpha = 0.45 + 0.5 * wave
		end
		ns.SetPiecesColor(letter.pillBorder, r, g, b, borderAlpha * opacity)
	end
	local textR, textG, textB = 1, 1, 1
	if not open then
		local amount = wave and 0.6 or 0.3
		textR, textG, textB = Lighten(r, amount), Lighten(g, amount), Lighten(b, amount)
	end
	letter.tabName:SetTextColor(textR, textG, textB)
	letter.tabIcon:SetVertexColor(textR, textG, textB, 1)
end

-- Hapın genişliği ada göre. Ölçüm okunamıyorsa (oyun Battle.net adının genişliğini gizli
-- verebilir) orta bir genişlik; ad her durumda hapın içinde kırpılır.
local function TabWidth(letter)
	local name = letter.tabName
	local width = name.GetUnboundedStringWidth and name:GetUnboundedStringWidth() or name:GetStringWidth()
	if not IsReadable(width) or type(width) ~= "number" then
		width = 60
	end
	return Clamp(8 + TAB_ICON + 4 + width + 9, TAB_MIN_W, TAB_MAX_W)
end

-- Sayfadaki bir karenin doku kesimi (kareler soldan sağa, üstten alta).
local function FrameCoords(frame)
	local column = (frame - 1) % ART_COLUMNS
	local row = math.floor((frame - 1) / ART_COLUMNS)
	return column / ART_COLUMNS, (column + 1) / ART_COLUMNS, row / ART_ROWS, (row + 1) / ART_ROWS
end
Letters.FrameCoords = FrameCoords

local function ArtFile(kind, sheet)
	return MEDIA .. (ART[kind] or ART.WHISPER)[sheet]
end

-- Zarfın resmini bir sayfanın bir karesine getirir.
local function ShowArt(letter, sheet, frame)
	local file = ArtFile(letter.conv and letter.conv.kind, sheet)
	if letter.artFile ~= file then
		letter.icon:SetTexture(file)
		letter.artFile = file
	end
	letter.icon:SetTexCoord(FrameCoords(frame))
	letter.artSheet, letter.artFrame = sheet, frame
end

-- Kapağı açık ya da kapalı hale getirir: instant ise hemen, değilse kareler sırayla oynar
-- (StepFlap). Yarıda yön değişirse bulunduğu kareden döner.
local function SetFlap(letter, open, instant)
	local target = open and ART_FRAMES or 1
	if instant or not letter.artFrame then
		letter.flap = nil
		ShowArt(letter, "open", target)
		return
	end
	if letter.flap and letter.flap.to == target then
		return
	end
	local from = letter.artSheet == "open" and letter.artFrame or 1
	if from == target then
		letter.flap = nil
		ShowArt(letter, "open", target)
		return
	end
	letter.flap = { from = from, to = target, t = 0 }
	ShowArt(letter, "open", from)
end

local function StepFlap(letter, elapsed)
	local flap = letter.flap
	flap.t = flap.t + elapsed
	local duration = FLAP_TIME * math.abs(flap.to - flap.from) / (ART_FRAMES - 1)
	local p = duration > 0 and math.min(1, flap.t / duration) or 1
	ShowArt(letter, "open", math.floor(flap.from + (flap.to - flap.from) * p + 0.5))
	if p >= 1 then
		letter.flap = nil
	end
end

-- Rozetin yeri: kapalı zarfın sağ üst köşesi (karenin sağ üstü değil; ART_BODY).
local BADGE_X = -((1 - ART_BODY[3]) * ICON_SIZE + 2)
local BADGE_Y = -(ART_BODY[2] * ICON_SIZE + 1)
-- Zarfın gövdesinin ortası karenin ortasından bu kadar aşağıda (ışık ve taşıma örneği için).
local BODY_DROP = ((ART_BODY[2] + ART_BODY[4]) / 2 - 0.5) * ICON_SIZE

-- Zarfın iki görünüşü aynı çerçevede: zarf hali (ikon, altında ad) ve sekme hali (hap).
local function SetSkin(letter, tab)
	letter.tabSkin = tab
	letter.glow:SetShown(not tab)
	letter.icon:SetShown(not tab)
	letter.name:SetShown(not tab)
	letter.tabIcon:SetShown(tab)
	letter.tabName:SetShown(tab)
	if not tab then
		ns.SetPiecesShown(letter.pillFill, false)
		ns.SetPiecesShown(letter.pillBorder, false)
		ns.SetPiecesShown(letter.pillLine, false)
	end
	letter.badge:ClearAllPoints()
	if tab then
		letter.badge:SetSize(13, 13)
		letter.badge:SetPoint("CENTER", letter, "TOPRIGHT", -2, -1)
	else
		letter.badge:SetSize(16, 16)
		letter.badge:SetPoint("CENTER", letter.icon, "TOPRIGHT", BADGE_X, BADGE_Y)
	end
end

local function PaintLetter(letter)
	local conv = letter.conv
	if not conv then
		return
	end
	local info = Live(conv)
	local unread = conv.unread or 0
	local open = info.window ~= nil
	local tab = conv.tab == true
	-- Zarf başka bir konuşmaya geçtiyse ya da görünüşü değiştiyse resim animasyonsuz kurulur.
	local fresh = letter.artConv ~= conv or letter.tabSkin ~= tab
	letter.artConv = conv
	if letter.tabSkin ~= tab then
		SetSkin(letter, tab)
	end
	if tab then
		letter.tabName:SetText(DisplayName(conv))
		letter.tabIcon:SetTexture(MEDIA .. (open and "IconLetterOpen" or "IconLetter"))
		letter.tabWidth = TabWidth(letter)
		letter:SetSize(letter.tabWidth, TAB_HEIGHT)
		StyleTab(letter, open, nil)
	else
		local r, g, b = ChatColor(conv.kind)
		letter:SetSize(CELL_W, CELL_H)
		-- Resim: geliş sürerken gelme sayfası (kareleri StepAnimation ilerletir), yoksa kapak.
		if letter.anim and letter.anim.kind == "arrive" then
			letter.flap = nil
			if letter.artSheet ~= "arrive" then
				ShowArt(letter, "arrive", 1)
			end
		else
			SetFlap(letter, open, fresh)
		end
		-- Resim renkli, boyanmaz; okunmuş ve kapalı zarf biraz soluk durur.
		letter.icon:SetVertexColor(1, 1, 1, (unread > 0 or open) and 1 or 0.86)
		letter.glow:SetVertexColor(r, g, b)
		if unread <= 0 then
			letter.glow:SetAlpha(0)
		end
		letter.name:SetText(DisplayName(conv))
		local nameR, nameG, nameB = ClassColor(conv)
		if nameR then
			letter.name:SetTextColor(nameR, nameG, nameB)
		else
			letter.name:SetTextColor(0.9, 0.92, 0.96)
		end
	end
	letter.badge:SetShown(unread > 0)
	letter.badgeText:SetShown(unread > 0)
	if unread > 0 then
		letter.badgeText:SetText(unread > 9 and "9+" or tostring(unread))
	end
end

local OnLetterDown, OnLetterUp, OnLetterEnter, OnLetterLeave
local CloseWindow

local function CreateLetter()
	local letter = CreateFrame("Frame", nil, UIParent)
	letter:SetSize(CELL_W, CELL_H)
	letter:SetFrameStrata("MEDIUM")
	letter:EnableMouse(true)

	-- Okunmamış mesaj varken ikonun arkasında nabız gibi atan yumuşak ışık.
	letter.glow = letter:CreateTexture(nil, "BACKGROUND")
	letter.glow:SetTexture(MEDIA .. "CapsuleFill")
	letter.glow:SetSize(ICON_SIZE + 10, ICON_SIZE + 10)
	letter.glow:SetAlpha(0)

	letter.icon = letter:CreateTexture(nil, "ARTWORK")
	letter.icon:SetSize(ICON_SIZE, ICON_SIZE)
	letter.icon:SetPoint("TOP", letter, "TOP", 0, ICON_LIFT)
	letter.icon:SetTexture(ArtFile("WHISPER", "open"))
	letter.icon:SetTexCoord(FrameCoords(1))
	letter.glow:SetPoint("CENTER", letter.icon, "CENTER", 0, -BODY_DROP)

	letter.name = letter:CreateFontString(nil, "OVERLAY")
	letter.name:SetFont(FontFile(), 10, "")
	letter.name:SetShadowColor(0, 0, 0, 1)
	letter.name:SetShadowOffset(1, -1)
	letter.name:SetWordWrap(false)
	letter.name:SetJustifyH("CENTER")
	-- Ad hücreden biraz taşabilir; uzun ad kırpılır (oyun sonuna üç nokta koyar).
	letter.name:SetWidth(CELL_W + CELL_GAP - 2)
	letter.name:SetPoint("BOTTOM", letter, "BOTTOM", 0, 1)

	-- Okunmamış sayısı: ikonun sağ üst köşesinde kırmızı yuvarlak. Yuvarlak ikonla aynı katmanda
	-- bir üst sırada, sayı bir üst katmanda (yazıya alt sıra verilemiyor).
	letter.badge = letter:CreateTexture(nil, "ARTWORK", nil, 2)
	letter.badge:SetTexture(MEDIA .. "CapsuleFill")
	letter.badge:SetSize(16, 16)
	letter.badge:SetPoint("CENTER", letter.icon, "TOPRIGHT", BADGE_X, BADGE_Y)
	letter.badge:SetVertexColor(BADGE_COLOR[1], BADGE_COLOR[2], BADGE_COLOR[3], 1)
	letter.badgeText = letter:CreateFontString(nil, "OVERLAY")
	letter.badgeText:SetFont(FontFile(), 9, "")
	letter.badgeText:SetPoint("CENTER", letter.badge, "CENTER", 0, 0)
	letter.badgeText:SetTextColor(1, 1, 1)

	-- Sekme halinin parçaları (dosya başı, "Sekme hali"): hap, küçük zarf ikonu, ad.
	local style = TabLook()
	letter.pillFill = ns.CreatePill(letter, style.fill, "BACKGROUND", 1)
	letter.pillBorder = ns.CreatePill(letter, style.border, "BACKGROUND", 2)
	letter.pillLine = ns.CreatePill(letter, ns.TAB_STYLES.capsule.fill, "BACKGROUND", 3)
	letter.pillStyle = style
	ns.LayoutPill(letter.pillFill, letter, TAB_HEIGHT, 0, 0, 0)
	ns.LayoutPill(letter.pillBorder, letter, TAB_HEIGHT, 0, 0, 0)
	ns.LayoutPill(letter.pillLine, letter, 2, 8, 8, 1 - TAB_HEIGHT / 2)
	letter.tabIcon = letter:CreateTexture(nil, "ARTWORK")
	letter.tabIcon:SetTexture(MEDIA .. "IconLetter")
	letter.tabIcon:SetSize(TAB_ICON, TAB_ICON)
	letter.tabIcon:SetPoint("LEFT", letter, "LEFT", 8, 0)
	letter.tabName = letter:CreateFontString(nil, "OVERLAY")
	letter.tabName:SetFont(FontFile(), 11, "")
	letter.tabName:SetShadowColor(0, 0, 0, 1)
	letter.tabName:SetShadowOffset(1, -1)
	letter.tabName:SetWordWrap(false)
	letter.tabName:SetJustifyH("LEFT")
	letter.tabName:SetPoint("LEFT", letter.tabIcon, "RIGHT", 4, 0)
	letter.tabName:SetPoint("RIGHT", letter, "RIGHT", -8, 0)
	SetSkin(letter, false)

	letter:SetScript("OnMouseDown", OnLetterDown)
	letter:SetScript("OnMouseUp", OnLetterUp)
	letter:SetScript("OnEnter", OnLetterEnter)
	letter:SetScript("OnLeave", OnLetterLeave)
	letter:Hide()
	return letter
end

local function AcquireLetter(conv)
	local info = Live(conv)
	if info.letter then
		return info.letter, false
	end
	local letter = table.remove(letterPool) or CreateLetter()
	letter.conv = conv
	letter.anim = nil
	letter.flap = nil
	letter.lift = 0
	letter.baseX, letter.baseY = SlotXY(1)
	letter:SetFrameStrata("MEDIUM")
	letter:SetAlpha(1)
	info.letter = letter
	PaintLetter(letter)
	letter:Show()
	return letter, true
end

local function ReleaseLetter(conv)
	local info = live[conv]
	local letter = info and info.letter
	if not letter then
		return
	end
	if press and press.letter == letter then
		press = nil
	end
	if dragLetter == letter then
		dragLetter = nil
		if dropHint then
			dropHint:Hide()
		end
	end
	if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(letter) then
		GameTooltip:Hide()
	end
	letter:Hide()
	letter.conv = nil
	letter.anim = nil
	letter.flap = nil
	letter.artConv = nil
	info.letter = nil
	table.insert(letterPool, letter)
end

local UpdateDriver, PlaceGhost, PlaceWindow

-- Bir çerçevenin sağ kenarı ve dikey ortası, UIParent biriminde (okunamıyorsa nil).
local function RightAndCenter(frame)
	local right = frame:GetRight()
	local _, centerY = frame:GetCenter()
	local scale, uiScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(right) ~= "number" or type(centerY) ~= "number" or type(scale) ~= "number"
		or type(uiScale) ~= "number" or uiScale <= 0 then
		return nil
	end
	return right * scale / uiScale, centerY * scale / uiScale
end

-- Sekme sırasının sonu: ilk hapın sol kenarı ve hapların dikey ortası (UIParent birimi). Sıra
-- görünmüyorsa (sohbet gizli, şerit yok) nil. Sıra: + düğmesi görünüyorsa onun sağı; sekmeler
-- sığmayıp oyunun taşma oku çıktıysa okun sağı; yoksa en sağdaki sekme (NewWindow.lua'nın yolu;
-- gizlenmiş Combat Log sekmesi ölçeği %1 olduğu için atlanır). Sadece okuma.
local function TabRowStart()
	if ns.IsChatHidden and ns.IsChatHidden() then
		return nil
	end
	local dock = GENERAL_CHAT_DOCK
	if type(dock) ~= "table" then
		return nil
	end
	if GeneralDockManager and GeneralDockManager.IsVisible and not GeneralDockManager:IsVisible() then
		return nil
	end
	local plus = _G.MasterChatNewWindowButton
	if plus and plus:IsShown() then
		local right, centerY = RightAndCenter(plus)
		if right then
			return right + TAB_GAP, centerY
		end
	end
	local overflow = dock.overflowButton
	if overflow and overflow.IsShown and overflow:IsShown() then
		local right, centerY = RightAndCenter(overflow)
		if right then
			return right + TAB_GAP, centerY
		end
	end
	local uiScale = UIParent:GetEffectiveScale()
	if type(dock.DOCKED_CHAT_FRAMES) ~= "table" or type(uiScale) ~= "number" or uiScale <= 0 then
		return nil
	end
	local bestRight, bestBottom
	for _, frame in ipairs(dock.DOCKED_CHAT_FRAMES) do
		local tab = _G[frame:GetName() .. "Tab"]
		if tab and tab:IsVisible() and tab:GetScale() > 0.5 then
			local right, bottom, scale = tab:GetRight(), tab:GetBottom(), tab:GetEffectiveScale()
			if type(right) == "number" and type(bottom) == "number" and type(scale) == "number" then
				right, bottom = right * scale / uiScale, bottom * scale / uiScale
				if not bestRight or right > bestRight then
					bestRight, bestBottom = right, bottom
				end
			end
		end
	end
	if not bestRight then
		return nil
	end
	return bestRight + TAB_GAP, bestBottom + TAB_CENTER_FROM_BOTTOM
end

-- Seçili sohbet penceresi (sekme halindeki konuşma onun yerinde açılır). Sadece okuma.
local function SelectedChat()
	if type(FCFDock_GetSelectedWindow) == "function" and GENERAL_CHAT_DOCK then
		local ok, frame = pcall(FCFDock_GetSelectedWindow, GENERAL_CHAT_DOCK)
		if ok and type(frame) == "table" then
			return frame
		end
	end
	return ChatFrame1 or DEFAULT_CHAT_FRAME
end

-- Bütün zarfları yerine koyar: sıradakiler kayıt sırasıyla, bırakılmış olanlar kendi yerinde,
-- sekme halindekiler sohbetin sekme sırasının sonunda (sıra görünmüyorsa gizli).
-- Sürüklenen zarf imleçtedir; yeri onun için tutulur ki bırakana kadar öbürleri kaymasın.
function Letters.Layout()
	if not (ns.db and ns.charDB) then
		return
	end
	local slot = 0
	local tabX, tabY = TabRowStart()
	for _, conv in ipairs(List()) do
		local info = live[conv]
		local letter = info and info.letter
		if letter then
			local dragged = letter == dragLetter
			if conv.tab then
				local width = letter.tabWidth or TAB_MIN_W
				if tabX then
					if not dragged then
						letter.baseX, letter.baseY = tabX + width, tabY - TAB_HEIGHT / 2
						letter:Show()
						PlaceLetter(letter)
					end
					tabX = tabX + width + TAB_GAP
				elseif not dragged then
					-- Sekme sırası yok (sohbet gizli): hap ve açık konuşması da gizlenir.
					CloseWindow(conv)
					letter:Hide()
				end
			else
				local free = type(conv.x) == "number" and type(conv.y) == "number"
				if not free then
					slot = slot + 1
				end
				if not dragged then
					if free then
						letter.baseX, letter.baseY = ClampCorner(conv.x, conv.y)
					else
						letter.baseX, letter.baseY = SlotXY(slot)
					end
					letter:Show()
					PlaceLetter(letter)
				end
			end
			if info.window then
				PlaceWindow(info.window, letter)
			end
		end
	end
	PlaceGhost()
	UpdateDriver()
end

-------------------------------------------------------------------------------
-- Konuşma penceresi
-------------------------------------------------------------------------------

-- Pencere zarfa bağlı: yer varsa zarfın üstünde, yoksa altında; sağa sığmıyorsa sağ kenarları
-- hizalanır. Zarf taşınınca pencere onunla gelir. Sekme halinde konuşma seçili sohbet
-- penceresinin yerinde açılır (bir sekme gibi) ve onun boyunu alır.
function PlaceWindow(window, letter)
	local conv = letter.conv
	window:ClearAllPoints()
	if conv and conv.tab then
		local chat = SelectedChat()
		Live(conv).dockedOver = chat
		ns.SetPiecesColor(window.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], DOCKED_FILL_ALPHA)
		-- Üstte sekmelerin altına girmesin diye pay küçük.
		window:SetPoint("TOPLEFT", chat, "TOPLEFT", -4, 2)
		window:SetPoint("BOTTOMRIGHT", chat, "BOTTOMRIGHT", 4, -4)
		return
	end
	ns.SetPiecesColor(window.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], FILL_COLOR[4])
	window:SetSize(WINDOW_W, WINDOW_H)
	local width, height = ScreenSize()
	local scale = LetterScale(letter)
	local above = letter.baseY + CELL_H * scale + WINDOW_GAP + WINDOW_H <= height - SCREEN_MARGIN
	local leftEdge = letter.baseX - CELL_W * scale
	local side = (leftEdge + WINDOW_W <= width - SCREEN_MARGIN) and "LEFT" or "RIGHT"
	if above then
		window:SetPoint("BOTTOM" .. side, letter, "TOP" .. side, 0, WINDOW_GAP)
	else
		window:SetPoint("TOP" .. side, letter, "BOTTOM" .. side, 0, -WINDOW_GAP)
	end
end

local Send

local function UpdatePlaceholder(input)
	input.placeholder:SetShown(input:GetText() == "" and not input:HasFocus())
end

local function CreateWindow()
	local window = CreateFrame("Frame", nil, UIParent)
	window:SetSize(WINDOW_W, WINDOW_H)
	window:SetFrameStrata("MEDIUM")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	-- Pencerenin boş yerine tıklamak arkadaki dünyaya geçmesin.
	window:EnableMouse(true)

	window.fill = ns.CreateBox(window, MEDIA .. "TabFill", "BACKGROUND", 1)
	window.border = ns.CreateBox(window, MEDIA .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(window.fill, window, 8)
	ns.LayoutBox(window.border, window, 8)
	ns.SetPiecesColor(window.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], FILL_COLOR[4])

	window.title = window:CreateFontString(nil, "OVERLAY")
	window.title:SetFont(FontFile(), 13, "")
	window.title:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -9)
	window.title:SetJustifyH("LEFT")
	window.title:SetWordWrap(false)
	window.tag = window:CreateFontString(nil, "OVERLAY")
	window.tag:SetFont(FontFile(), 10, "")
	window.tag:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -11)
	window.tag:SetJustifyH("RIGHT")
	window.title:SetPoint("RIGHT", window.tag, "LEFT", -8, 0)

	window.divider = window:CreateTexture(nil, "ARTWORK")
	window.divider:SetColorTexture(1, 1, 1, 0.12)
	window.divider:SetHeight(1)
	window.divider:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -28)
	window.divider:SetPoint("TOPRIGHT", window, "TOPRIGHT", -10, -28)

	-- Yazı kutusu: gerçek bir kutu (fare ve klavyeyle yazılır). Odak kendiliğinden alınmaz;
	-- pencere açılınca klavye oyunda kalır, yazmak için kutuya tıklanır.
	local input = CreateFrame("EditBox", nil, window)
	window.input = input
	input:SetAutoFocus(false)
	input:SetFont(FontFile(), 12, "")
	input:SetHeight(22)
	input:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 10, 8)
	input:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -10, 8)
	input:SetTextInsets(10, 10, 0, 0)
	input:SetMaxLetters(255)
	input.fill = ns.CreatePill(input, MEDIA .. "CapsuleFill", "BACKGROUND", 1)
	input.border = ns.CreatePill(input, MEDIA .. "CapsuleBorder", "BORDER", 1)
	ns.LayoutPill(input.fill, input, 22, 0, 0, 0)
	ns.LayoutPill(input.border, input, 22, 0, 0, 0)
	ns.SetPiecesColor(input.fill, 1, 1, 1, 0.06)
	input.placeholder = input:CreateFontString(nil, "OVERLAY")
	input.placeholder:SetFont(FontFile(), 12, "")
	input.placeholder:SetPoint("LEFT", input, "LEFT", 10, 0)
	input.placeholder:SetTextColor(0.6, 0.63, 0.7, 0.8)
	input.placeholder:SetText(L.LETTERS_REPLY)
	input:SetScript("OnEnterPressed", function(self)
		local conv = window.conv
		if conv and Send(conv, self:GetText()) then
			self:SetText("")
		end
		-- Gönderince klavye oyuna döner (oyunun "Classic" chat stili gibi).
		self:ClearFocus()
	end)
	input:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	input:SetScript("OnEditFocusGained", UpdatePlaceholder)
	input:SetScript("OnEditFocusLost", UpdatePlaceholder)
	input:SetScript("OnTextChanged", UpdatePlaceholder)

	local messages = CreateFrame("ScrollingMessageFrame", nil, window)
	window.messages = messages
	messages:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -34)
	messages:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", -2, 8)
	messages:SetFont(FontFile(), 12, "")
	messages:SetJustifyH("LEFT")
	messages:SetFading(false)
	messages:SetMaxLines(MAX_LINES + 20)
	if messages.SetIndentedWordWrap then
		messages:SetIndentedWordWrap(true)
	end
	messages:EnableMouseWheel(true)
	messages:SetScript("OnMouseWheel", function(self, delta)
		if delta > 0 then
			self:ScrollUp()
		else
			self:ScrollDown()
		end
	end)
	-- Mesajdaki bağlantılar (eşya, başarım...) chat'teki gibi tıklanır: oyunun kendi bağlantı
	-- işleyicisi, varsayılan sohbet penceresi adına.
	messages:SetHyperlinksEnabled(true)
	messages:SetScript("OnHyperlinkClick", function(_, link, text, button)
		if type(SetItemRef) == "function" then
			pcall(SetItemRef, link, text, button, DEFAULT_CHAT_FRAME)
		end
	end)

	window:Hide()
	return window
end

local function PaintWindow(window)
	local conv = window.conv
	local r, g, b = ChatColor(conv.kind)
	ns.SetPiecesColor(window.border, r, g, b, 0.6)
	ns.SetPiecesColor(window.input.border, r, g, b, 0.45)
	window.title:SetText(DisplayName(conv))
	local nameR, nameG, nameB = ClassColor(conv)
	window.title:SetTextColor(nameR or r, nameG or g, nameB or b)
	window.tag:SetText(L[KIND_TAGS[conv.kind]])
	window.tag:SetTextColor(r, g, b, 0.85)
end

local function FillWindow(window)
	local conv = window.conv
	local r, g, b = ChatColor(conv.kind)
	window.messages:Clear()
	for _, line in ipairs(conv.lines) do
		local shade = line.out and 0.82 or 1
		window.messages:AddMessage(LineText(conv, line), r * shade, g * shade, b * shade)
	end
	if window.messages.ScrollToBottom then
		window.messages:ScrollToBottom()
	end
end

local function OpenWindow(conv)
	local info = Live(conv)
	local letter = info.letter
	-- Zarfı ekranda olmayan konuşma açılmaz (sekme halinde ve sohbet gizli).
	if info.window or not letter or not letter:IsShown() then
		return
	end
	local window = table.remove(windowPool) or CreateWindow()
	window.conv = conv
	info.window = window
	info.openedAt = GetTime()
	conv.unread = 0
	-- Geliş animasyonu sürerken açıldıysa zarf yerine otursun; pencere ona bağlı.
	letter.anim = nil
	letter.lift = 0
	letter:SetAlpha(1)
	PlaceLetter(letter)
	PaintWindow(window)
	FillWindow(window)
	window.input:SetText("")
	UpdatePlaceholder(window.input)
	PlaceWindow(window, letter)
	window:Show()
	PaintLetter(letter)
end

function CloseWindow(conv)
	local info = live[conv]
	local window = info and info.window
	if not window then
		return
	end
	window.input:ClearFocus()
	window:Hide()
	window.messages:Clear()
	window.conv = nil
	info.window = nil
	info.openedAt = nil
	info.dockedOver = nil
	table.insert(windowPool, window)
	if info.letter then
		PaintLetter(info.letter)
	end
end

function Letters.Toggle(conv)
	if Live(conv).window then
		CloseWindow(conv)
	else
		OpenWindow(conv)
	end
end

-- Teşhis ve test için: konuşmanın ekrandaki zarfı ve (açıksa) penceresi.
function Letters.Frames(conv)
	local info = live[conv]
	if not info then
		return nil
	end
	return info.letter, info.window
end

-- Konuşmayı tamamen kapatır: pencere, zarf ve kayıttaki mesajlar gider.
function Letters.Remove(conv)
	CloseWindow(conv)
	ReleaseLetter(conv)
	live[conv] = nil
	local list = List()
	for index = #list, 1, -1 do
		if list[index] == conv then
			table.remove(list, index)
		end
	end
	Letters.Layout()
end

-------------------------------------------------------------------------------
-- Mesaj ekleme
-------------------------------------------------------------------------------

local function StartAnimation(letter, kind)
	letter.anim = { kind = kind, t = 0 }
	if kind == "arrive" then
		letter.lift = ARRIVE_HEIGHT * Scale()
		letter:SetAlpha(0)
		PlaceLetter(letter)
	end
	UpdateDriver()
end

local function AddLine(conv, text, outgoing)
	local lines = conv.lines
	local line = { t = time(), text = text }
	if outgoing then
		line.out = true
	end
	lines[#lines + 1] = line
	while #lines > MAX_LINES do
		table.remove(lines, 1)
	end
	local info = Live(conv)
	if info.window then
		local r, g, b = ChatColor(conv.kind)
		local shade = outgoing and 0.82 or 1
		info.window.messages:AddMessage(LineText(conv, line), r * shade, g * shade, b * shade)
	elseif not outgoing then
		conv.unread = (conv.unread or 0) + 1
	end
	return line
end

-- Yeni konuşma. Sınır dolduysa en eski konuşma gider (örnek ve okunmamışı olan dahil: sınır
-- kaydın büyümesini durdurmak için, on iki açık zarf zaten ekranı doldurur).
local function NewConversation(key, kind)
	local list = List()
	while #list >= MAX_CONVERSATIONS do
		Letters.Remove(list[1])
	end
	local conv = { key = key, kind = kind, lines = {}, unread = 0 }
	list[#list + 1] = conv
	return conv
end

-- Zarfı gösterir; yeni açıldıysa düşerek gelir, vardıysa yeni mesajda küçük bir zıplama.
local function ShowLetter(conv, hop)
	local letter, created = AcquireLetter(conv)
	Letters.Layout()
	if created then
		StartAnimation(letter, "arrive")
	elseif hop and letter ~= dragLetter and not Live(conv).window and not letter.anim then
		StartAnimation(letter, "hop")
	end
	PaintLetter(letter)
end

-- {rt1} gibi işaretler chat'teki gibi simgeye döner (ScreenMessages.lua'daki çağrının aynısı).
-- Oyunun sansürlediği satır (yabancıdan gelen, oyuncu onaylayana kadar gizli) olduğu gibi
-- gösterilmez: chat'te onaylanır.
local function MessageText(text, lineID, suppressRaidIcons)
	if C_ChatInfo and C_ChatInfo.IsChatLineCensored and IsReadable(lineID) and type(lineID) == "number" then
		local ok, censored = pcall(C_ChatInfo.IsChatLineCensored, lineID)
		if ok and censored == true then
			return L.LETTERS_CENSORED
		end
	end
	if C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions then
		local ok, replaced = pcall(C_ChatInfo.ReplaceIconAndGroupExpressions, text, suppressRaidIcons == true, true)
		if ok and IsText(replaced) then
			return replaced
		end
	end
	return text
end

-- O kişinin oyunun kendi fısıltı sekmesi var mı (fısıltı modu "yeni sekme" ise oyun kendisi
-- açıyor; bizim sekmeye çevirdiğimiz konuşmalar da burada sayılır). Sadece okuma.
local function HasDedicatedTab(kind, target)
	if type(FCFManager_GetNumDedicatedFrames) ~= "function" or not IsText(target) then
		return false
	end
	local ok, count = pcall(FCFManager_GetNumDedicatedFrames, kind, target)
	return ok and type(count) == "number" and count > 0
end

local function ClassOfGUID(guid)
	if not IsText(guid) or not GetPlayerInfoByGUID then
		return nil
	end
	local _, class = GetPlayerInfoByGUID(guid)
	if IsText(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
		return class
	end
	return nil
end

-- Battle.net göndereninin BattleTag'i ve (oyundaysa) karakterinin sınıfı.
local function BattleNetInfo(bnSenderID)
	if not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then
		return nil
	end
	if not IsReadable(bnSenderID) or type(bnSenderID) ~= "number" or bnSenderID <= 0 then
		return nil
	end
	local account = C_BattleNet.GetAccountInfoByID(bnSenderID)
	if type(account) ~= "table" then
		return nil
	end
	local battleTag = IsText(account.battleTag) and account.battleTag or nil
	local game = account.gameAccountInfo
	return battleTag, type(game) == "table" and ClassOfGUID(game.playerGuid) or nil
end

-- Olayın alanları belgedeki sırayla (ChatInfoDocumentation.lua): text, playerName, languageName,
-- channelName, playerName2, specialFlags, zoneChannelID, channelIndex, channelBaseName,
-- languageID, lineID, guid, bnSenderID, isMobile, isSubtitle, hideSenderInLetterbox,
-- suppressRaidIcons.
local function OnWhisper(spec, text, playerName, _, _, _, specialFlags, _, _, _, _, lineID, guid, bnSenderID, _, _, hideSender, suppressRaidIcons)
	-- Sohbet kilidinde yazı ve gönderen gizli: anahtar kurulamaz, saklanamaz (dosya başı).
	if not IsText(text) or not IsText(playerName) then
		return
	end
	-- Oyun yöneticisi fısıltıları oyunun kendi penceresinde (FloatingChatFrameManager_OnEvent).
	if specialFlags == "GM" or hideSender == true then
		return
	end
	local key, name, battleTag, class, session
	if spec.kind == "BN_WHISPER" then
		battleTag, class = BattleNetInfo(bnSenderID)
		if battleTag then
			key = "B:" .. battleTag
			name = battleTag:match("^([^#]+)") or battleTag
		elseif IsReadable(bnSenderID) and type(bnSenderID) == "number" then
			-- BattleTag okunamadı: konuşma oturum numarasıyla tutulur ve kayda girmez.
			key = "B:#" .. bnSenderID
			name = L.LETTERS_TAG_BN_WHISPER
			session = true
		else
			return
		end
	else
		local short = Ambiguate and Ambiguate(playerName, "none") or playerName
		if not IsText(short) then
			short = playerName
		end
		key = "W:" .. short:lower()
		name = short
		class = ClassOfGUID(guid)
	end

	local conv = FindByKey(key)
	if not conv then
		if not spec.incoming or HasDedicatedTab(spec.kind, playerName) then
			return
		end
		conv = NewConversation(key, spec.kind)
	end
	conv.name = name
	conv.battleTag = battleTag
	conv.session = session
	if spec.kind == "WHISPER" then
		conv.target = playerName
	end
	-- Giden mesajın GUID'i bizim; sınıf sadece gelen mesajdan öğrenilir.
	if spec.incoming and class then
		conv.class = class
	end
	local info = Live(conv)
	if spec.kind == "BN_WHISPER" then
		info.token = playerName
		info.bnID = bnSenderID
	end
	AddLine(conv, MessageText(text, lineID, suppressRaidIcons), not spec.incoming)
	ShowLetter(conv, spec.incoming)
end

-------------------------------------------------------------------------------
-- Gönderme
-------------------------------------------------------------------------------

-- Battle.net arkadaşının oturum numarası ve korumalı ad kodu: son mesajdan biliniyorsa o,
-- yoksa arkadaş listesinde BattleTag'i aranır.
local function ResolveFriend(conv)
	local info = Live(conv)
	if info.bnID and info.token then
		return info.bnID, info.token
	end
	if not (IsText(conv.battleTag) and C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNGetNumFriends) then
		return info.bnID, info.token
	end
	local total = BNGetNumFriends()
	if not IsReadable(total) or type(total) ~= "number" then
		return info.bnID, info.token
	end
	for index = 1, total do
		local account = C_BattleNet.GetFriendAccountInfo(index)
		if type(account) == "table" and IsText(account.battleTag) and account.battleTag == conv.battleTag then
			if IsReadable(account.bnetAccountID) and type(account.bnetAccountID) == "number" then
				info.bnID = account.bnetAccountID
			end
			if IsText(account.accountName) then
				info.token = account.accountName
			end
			break
		end
	end
	return info.bnID, info.token
end

local function InLockdown()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() == true
end

-- Döner: yazı gönderildi mi; gönderilmediyse kutudaki yazı kalır ve nedeni sohbete yazılır.
function Send(conv, text)
	text = Trim(text or "")
	if text == "" then
		return false
	end
	if conv.preview then
		-- Örnek zarf: hiçbir yere gönderilmez, sadece pencerede görünür.
		AddLine(conv, text, true)
		return true
	end
	-- Sohbet kilidinde eklenti mesaj gönderemez (dosya başı, dokunuş 1).
	if InLockdown() then
		ns.Print(L.LETTERS_SEND_LOCKED)
		return false
	end
	if conv.kind == "WHISPER" then
		local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
		if type(send) == "function" and IsText(conv.target) and pcall(send, text, "WHISPER", nil, conv.target) then
			return true
		end
	else
		local bnID = ResolveFriend(conv)
		local send = (C_BattleNet and C_BattleNet.SendWhisper) or BNSendWhisper
		if bnID and type(send) == "function" and pcall(send, bnID, text) then
			return true
		end
	end
	ns.Print(L.LETTERS_SEND_FAILED)
	return false
end

-------------------------------------------------------------------------------
-- Sohbete bırakma
-------------------------------------------------------------------------------

-- İmlecin altındaki görünen sohbet penceresi. Pencerenin kendi alanı ve üstündeki sekme
-- sırasının alt kısmı sayılır (DROP_TAB_BAND).
local function ChatUnderCursor()
	if type(CHAT_FRAMES) ~= "table" then
		return nil
	end
	for _, frameName in ipairs(CHAT_FRAMES) do
		local frame = _G[frameName]
		if frame and frame.IsVisible and frame:IsVisible() and frame:IsMouseOver(DROP_TAB_BAND, 0, 0, 0) then
			return frame
		end
	end
	return nil
end

local function DropHint()
	if dropHint then
		return dropHint
	end
	dropHint = CreateFrame("Frame", nil, UIParent)
	dropHint:SetFrameStrata("HIGH")
	dropHint:EnableMouse(false)
	dropHint.fill = ns.CreateBox(dropHint, MEDIA .. "TabFill", "BACKGROUND", 1)
	dropHint.border = ns.CreateBox(dropHint, MEDIA .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(dropHint.fill, dropHint, 8)
	ns.LayoutBox(dropHint.border, dropHint, 8)
	dropHint.text = dropHint:CreateFontString(nil, "OVERLAY")
	dropHint.text:SetFont(FontFile(), 13, "")
	dropHint.text:SetPoint("CENTER", dropHint, "CENTER", 0, 0)
	dropHint.text:SetText(L.LETTERS_DROP_HINT)
	dropHint:Hide()
	return dropHint
end

local function ShowDropHint(chatFrame, kind)
	if not chatFrame then
		if dropHint then
			dropHint:Hide()
		end
		return
	end
	local hint = DropHint()
	local r, g, b = ChatColor(kind)
	ns.SetPiecesColor(hint.fill, r, g, b, 0.16)
	ns.SetPiecesColor(hint.border, r, g, b, 0.9)
	hint.text:SetTextColor(r, g, b)
	hint:ClearAllPoints()
	hint:SetAllPoints(chatFrame)
	hint:Show()
end

-------------------------------------------------------------------------------
-- Tık ve sürükleme
-------------------------------------------------------------------------------

-- Bırakılan zarf sıradaki yerlerden birine yakın mı (sıradaki zarflar ve bir sonraki boş yer).
local function NearDock(letter)
	local docked = 0
	for _, conv in ipairs(List()) do
		local info = live[conv]
		if info and info.letter and info.letter ~= letter and type(conv.x) ~= "number" and not conv.tab then
			docked = docked + 1
		end
	end
	local reach = DOCK_SNAP * Scale()
	for index = 1, docked + 1 do
		local x, y = SlotXY(index)
		if math.abs(letter.baseX - x) <= reach and math.abs(letter.baseY - y) <= reach then
			return true
		end
	end
	return false
end

local function StartDrag(letter)
	-- Sekme halinde konuşma sohbetin yerinde açık: hap sürüklenirken orada asılı kalmasın.
	-- Zarf halinde pencere zarfa bağlı, onunla birlikte taşınır.
	if letter.conv and letter.conv.tab then
		CloseWindow(letter.conv)
	end
	dragLetter = letter
	letter.anim = nil
	letter.lift = 0
	letter:SetAlpha(1)
	letter:SetFrameStrata("DIALOG")
	if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(letter) then
		GameTooltip:Hide()
	end
end

local function FinishDrag(letter)
	local conv = letter.conv
	dragLetter = nil
	letter:SetFrameStrata("MEDIUM")
	ShowDropHint(nil)
	if not conv then
		return
	end
	if ChatUnderCursor() then
		-- Sohbete bırakıldı: sekme sırasına oturur.
		conv.tab = true
		conv.x, conv.y = nil, nil
	elseif NearDock(letter) then
		conv.tab = nil
		conv.x, conv.y = nil, nil
	else
		conv.tab = nil
		conv.x, conv.y = ClampCorner(letter.baseX, letter.baseY)
	end
	PaintLetter(letter)
	Letters.Layout()
end

function OnLetterDown(letter, button)
	if not letter.conv then
		return
	end
	local x, y = CursorXY()
	press = {
		letter = letter,
		button = button,
		x = x,
		y = y,
		offX = letter.baseX - x,
		offY = letter.baseY - y,
		moved = false,
		upFrames = 0,
	}
	UpdateDriver()
end

function OnLetterUp(letter, button)
	local current = press
	if not current or current.letter ~= letter or current.button ~= button then
		return
	end
	press = nil
	if current.moved then
		FinishDrag(letter)
		return
	end
	local conv = letter.conv
	if not conv then
		return
	end
	if button == "LeftButton" then
		Letters.Toggle(conv)
	elseif button == "RightButton" then
		Letters.Remove(conv)
	end
end

function OnLetterEnter(letter)
	local conv = letter.conv
	if not conv or press or not GameTooltip then
		return
	end
	GameTooltip:SetOwner(letter, "ANCHOR_TOP")
	GameTooltip:SetText(DisplayName(conv))
	GameTooltip:AddLine(L.LETTERS_TIP_CLICK, 0.8, 0.82, 0.86)
	GameTooltip:AddLine(conv.tab and L.LETTERS_TIP_DRAG_TAB or L.LETTERS_TIP_DRAG, 0.8, 0.82, 0.86)
	GameTooltip:AddLine(L.LETTERS_TIP_RIGHT, 0.8, 0.82, 0.86)
	GameTooltip:Show()
end

function OnLetterLeave(letter)
	if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(letter) then
		GameTooltip:Hide()
	end
end

-------------------------------------------------------------------------------
-- Düzenleme kipi: sıranın başlangıcı
-------------------------------------------------------------------------------

-- Yer düzenlenirken sıranın ilk yerinde duran örnek zarf. Ailenin düzenleme kipinde çekirdek
-- kutusunu bu çerçevenin üstüne çizer ve taşımayı Nudge ile bildirir; kendi taşıma kipimizde
-- (çekirdek yokken) çerçeve fareyi kendisi dinler: sürükle taşı, tık bitir, sağ tık varsayılan.
local ghost
local ghostOwners = {}
local moverPress

local function Ghost()
	if ghost then
		return ghost
	end
	ghost = CreateFrame("Frame", nil, UIParent)
	ghost:SetSize(CELL_W, CELL_H)
	-- Ölçeği yaratılırken de kayıtlı boyda (aşağıda PlaceGhost ve kutu kancasının notu).
	if ns.db then
		ghost:SetScale(Scale())
	end
	ghost:SetFrameStrata("HIGH")
	ghost.fill = ns.CreateBox(ghost, MEDIA .. "TabFill", "BACKGROUND", 1)
	ghost.border = ns.CreateBox(ghost, MEDIA .. "TabBorder", "BORDER", 1)
	ns.LayoutBox(ghost.fill, ghost, 8)
	ns.LayoutBox(ghost.border, ghost, 8)
	ns.SetPiecesColor(ghost.fill, FILL_COLOR[1], FILL_COLOR[2], FILL_COLOR[3], 0.75)
	ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
	ghost.icon:SetTexture(ArtFile("WHISPER", "open"))
	ghost.icon:SetTexCoord(FrameCoords(1))
	ghost.icon:SetSize(ICON_SIZE, ICON_SIZE)
	ghost.icon:SetPoint("CENTER", ghost, "CENTER", 0, BODY_DROP)
	ghost.hint = ghost:CreateFontString(nil, "OVERLAY")
	ghost.hint:SetFont(FontFile(), 11, "")
	ghost.hint:SetShadowColor(0, 0, 0, 1)
	ghost.hint:SetShadowOffset(1, -1)
	ghost.hint:SetPoint("BOTTOMRIGHT", ghost, "TOPRIGHT", 0, 4)
	ghost.hint:SetJustifyH("RIGHT")
	ghost.hint:SetText(L.LETTERS_MOVER_HINT)
	ghost:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then
			return
		end
		local x, y = CursorXY()
		local anchorX, anchorY = AnchorXY()
		moverPress = { x = x, y = y, anchorX = anchorX, anchorY = anchorY, moved = false }
	end)
	ghost:SetScript("OnMouseUp", function(_, button)
		local current = moverPress
		moverPress = nil
		if button == "RightButton" then
			Letters.ResetPlace()
		elseif button == "LeftButton" and current and not current.moved then
			Letters.ShowGhost(false, "mover")
		end
	end)
	ghost:Hide()
	return ghost
end

function PlaceGhost()
	if not ghost then
		return
	end
	-- Intent: örnek zarfın ölçeği gizliyken de kayıtlı boyda dursun. Ailenin çekirdeği bir
	-- parçayı taşırken farkı "çerçevenin kendi biriminde" verir ve o birimi çerçevenin efektif
	-- ölçeğinden okur (MasterCore UI/EditMode.lua MoveTo, ratio); Nudge de dx'i Scale() ile
	-- çarpıyor. Ölçek sadece çerçeve görünürken yazılırsa, kipin dışındaki taşımada (takımlar)
	-- ikisi ayrı birimde kalır ve mektuplar boyu 1 değilken yanlış yere gider.
	local scale = Scale()
	ghost:SetScale(scale)
	if not ghost:IsShown() then
		return
	end
	local x, y = SlotXY(1)
	local r, g, b = ChatColor("WHISPER")
	-- Zarfın resmi renkli, boyanmaz; kutunun kenarı fısıltı renginde.
	ghost.icon:SetVertexColor(1, 1, 1, 1)
	ns.SetPiecesColor(ghost.border, r, g, b, 0.8)
	ghost:SetScale(scale)
	ghost:ClearAllPoints()
	ghost:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

-- owner: "family" (ailenin düzenleme kipi) | "mover" (kendi taşıma kipimiz).
function Letters.ShowGhost(shown, owner)
	ghostOwners[owner] = shown and true or nil
	local frame = Ghost()
	local any = next(ghostOwners) ~= nil
	-- Ailenin kipinde fareyi çekirdeğin kutusu tutar; ipucu yazısı da onun işi.
	frame:EnableMouse(ghostOwners.mover == true)
	frame.hint:SetShown(ghostOwners.mover == true)
	if not ghostOwners.mover then
		moverPress = nil
	end
	frame:SetShown(any)
	PlaceGhost()
	UpdateDriver()
end

function Letters.GetScale()
	return Scale()
end

function Letters.SetScale(value)
	local scale = math.floor((tonumber(value) or 1) / SCALE_STEP + 0.5) * SCALE_STEP
	Place().scale = Clamp(math.floor(scale * 100 + 0.5) / 100, SCALE_MIN, SCALE_MAX)
	Letters.Layout()
end

function Letters.ScaleBy(delta)
	Letters.SetScale(Scale() + (delta or 0))
end

-- dx, dy parçanın kendi biriminde (çekirdeğin düzenleme kipi sözleşmesi); kayıt ekran biriminde.
function Letters.Nudge(dx, dy)
	local place = Place()
	local x, y = AnchorXY()
	local scale = Scale()
	place.x, place.y = ClampCorner(x + (dx or 0) * scale, y + (dy or 0) * scale)
	Letters.Layout()
end

-- Varsayılan: sohbetin üstü, boy %100.
function Letters.ResetPlace()
	local place = Place()
	place.x, place.y, place.scale = nil, nil, nil
	Letters.Layout()
end

local function FamilyEditMode()
	local core = _G.MasterCore
	local edit = type(core) == "table" and core.EditMode or nil
	if type(edit) == "table" and type(edit.Register) == "function" then
		return edit
	end
	return nil
end

-- Intent: Master ClearChat ortak çekirdeği taşımıyor; ailenin düzenleme kipine çekirdeğin
-- paylaşılan tablosundan (MasterCore.EditMode) giriyor. Girişte kaydolur: o zamana kadar
-- çekirdeği taşıyan eklentilerin hepsi yüklenmiştir (Master ClearChat alfabede çoğundan önce
-- yükleniyor, dosya yüklenirken çekirdek henüz olmayabilir). Sözleşme çekirdeğin
-- UI/EditMode.lua başlığındaki kayıt tablosu; çekirdek yoksa hiçbir şey olmaz.
local registered = false

local function RegisterWithFamily()
	if registered then
		return true
	end
	local edit = FamilyEditMode()
	if not edit then
		return false
	end
	registered = true
	edit.Register({
		id = EDIT_ID,
		title = function()
			return L.LETTERS_EDIT_TITLE
		end,
		shown = IsWanted,
		enter = function()
			Letters.ShowGhost(true, "family")
		end,
		leave = function()
			Letters.ShowGhost(false, "family")
		end,
		frame = Ghost,
		-- Intent (2026-12-08, oyuncu: "Evet, ekle"): parçanın kutusu, UIParent biriminde (sol,
		-- alt, sağ, üst): sıranın ilk yeri, yani örnek zarfın durduğu hücre. Çerçevemiz sadece
		-- düzenleme kipinde görünüyor; çekirdek kutusu olmayan parçayı ne taşır ne de başka
		-- parçaya çapa yapar (UI/EditMode.lua "PARÇANIN KUTUSU"). Master Forever'ın takımları
		-- (ör. Sol panel: mektuplar panelin üstüne) mektupları kipin dışında da yerine
		-- koyabilsin diye kutuyu kayıttan veriyoruz. Özellik kapalıyken nil: parça yer tutmaz.
		-- Alternatif örnek zarfı hep görünür tutmaktı: ekranda boş bir zarf dururdu.
		-- Eski çekirdek bu alanı okumaz, zararı yok.
		rect = function()
			if not IsWanted() then
				return nil
			end
			local x, y = AnchorXY()
			local scale = Scale()
			-- Çekirdek ölçeği kancadan hemen sonra çerçeveden okur: o an güncel olsun.
			Ghost():SetScale(scale)
			return x - CELL_W * scale, y, x, y + CELL_H * scale
		end,
		nudge = Letters.Nudge,
		scale = Letters.ScaleBy,
		-- Boy değişince sabit kalan köşe bizim çapamız (sağ alt); çekirdek köşe tutmasın.
		size = {
			get = Letters.GetScale, set = Letters.SetScale,
			min = SCALE_MIN, max = SCALE_MAX, step = SCALE_STEP,
			corner = false,
		},
		reset = Letters.ResetPlace,
		-- Yer ve boy iki arayüz kipinde ayrı (çekirdek takas eder).
		place = {
			db = function()
				return ns.db and Place() or nil
			end,
			keys = { "x", "y", "scale" },
			apply = function()
				Letters.Layout()
			end,
		},
	})
	return true
end

-- Ayarlardaki "Yeri ayarla" düğmesi ve /mcc letters: ailenin kipi varsa onu bizim parçamız
-- seçili açar, yoksa kendi taşıma kipimizi açar / kapatır.
function ns.MoveLetters()
	if not IsWanted() then
		ns.Print(L.LETTERS_OFF_HINT)
		return
	end
	local edit = RegisterWithFamily() and FamilyEditMode()
	if edit and type(edit.Start) == "function" then
		if type(edit.IsActive) == "function" and edit.IsActive() then
			return
		end
		edit.Start(EDIT_ID)
		return
	end
	local on = not ghostOwners.mover
	Letters.ShowGhost(on, "mover")
	if on then
		ns.Print(L.LETTERS_MOVER_START)
	end
end

-------------------------------------------------------------------------------
-- Saat: animasyon, sürükleme, nabız
-------------------------------------------------------------------------------

-- Hedefi biraz aşıp geri gelen yumuşatma: zarf yerine "konar".
local function EaseOutBack(p)
	local c1 = 1.70158
	local c3 = c1 + 1
	local q = p - 1
	return 1 + c3 * q * q * q + c1 * q * q
end

local function StepAnimation(letter, elapsed)
	local anim = letter.anim
	anim.t = anim.t + elapsed
	if anim.kind == "arrive" then
		local p = math.min(1, anim.t / ARRIVE_TIME)
		letter.lift = (1 - EaseOutBack(p)) * ARRIVE_HEIGHT * Scale()
		letter:SetAlpha(math.min(1, p / 0.4))
		-- Gelme sayfasının kareleri düşüşle birlikte bir kez oynar (zarf halinde).
		if not letter.tabSkin and p < 1 then
			ShowArt(letter, "arrive", math.min(ART_FRAMES, math.floor(p * ART_FRAMES) + 1))
		end
		if p >= 1 then
			letter.anim = nil
			letter.lift = 0
			letter:SetAlpha(1)
			if not letter.tabSkin then
				SetFlap(letter, false, true)
			end
		end
	else
		local p = math.min(1, anim.t / HOP_TIME)
		letter.lift = math.sin(p * math.pi) * HOP_HEIGHT * Scale()
		if p >= 1 then
			letter.anim = nil
			letter.lift = 0
		end
	end
	PlaceLetter(letter)
end

local function StepPress()
	local current = press
	if not current then
		return
	end
	local letter = current.letter
	-- Düğmenin bırakılışı çerçeveye ulaşmadıysa (oyun odağı kaybetti) sürükleme askıda kalmasın.
	-- İki kare beklenir: bırakış betiği bu saatten sonra çalışıyorsa tık kaybolmasın.
	if IsMouseButtonDown and not IsMouseButtonDown(current.button) then
		current.upFrames = current.upFrames + 1
		if current.upFrames >= 2 then
			press = nil
			if current.moved then
				FinishDrag(letter)
			end
			return
		end
	else
		current.upFrames = 0
	end
	if current.button ~= "LeftButton" then
		return
	end
	local x, y = CursorXY()
	if not current.moved then
		if math.abs(x - current.x) <= DRAG_THRESHOLD and math.abs(y - current.y) <= DRAG_THRESHOLD then
			return
		end
		current.moved = true
		StartDrag(letter)
	end
	letter.baseX, letter.baseY = ClampCorner(x + current.offX, y + current.offY)
	PlaceLetter(letter)
	ShowDropHint(ChatUnderCursor(), letter.conv and letter.conv.kind or "WHISPER")
end

local function StepMover()
	local current = moverPress
	if not current then
		return
	end
	local x, y = CursorXY()
	if not current.moved then
		if math.abs(x - current.x) <= DRAG_THRESHOLD and math.abs(y - current.y) <= DRAG_THRESHOLD then
			return
		end
		current.moved = true
	end
	local place = Place()
	place.x, place.y = ClampCorner(current.anchorX + x - current.x, current.anchorY + y - current.y)
	Letters.Layout()
end

-- Sekme halindeki konuşmalar oyunun sekme sırasını izler: sıranın sonu ya da seçili sohbet
-- penceresi değiştiyse yeniden dizilir; oyunun başka bir sekmesine geçildiyse sohbetin yerinde
-- açık duran konuşma kapanır.
local lastRowX, lastRowY
local pollElapsed = 0

local function PollTabs(elapsed)
	pollElapsed = pollElapsed + elapsed
	if pollElapsed < TAB_POLL then
		return
	end
	pollElapsed = 0
	local any = false
	local selected
	for conv, info in pairs(live) do
		if conv.tab and info.letter then
			any = true
			if info.window and info.dockedOver then
				selected = selected or SelectedChat()
				if selected ~= info.dockedOver then
					CloseWindow(conv)
				end
			end
		end
	end
	if not any then
		lastRowX, lastRowY = nil, nil
		return
	end
	local x, y = TabRowStart()
	if x ~= lastRowX or y ~= lastRowY then
		lastRowX, lastRowY = x, y
		Letters.Layout()
	end
end

driver:SetScript("OnUpdate", function(_, elapsed)
	StepPress()
	StepMover()
	PollTabs(elapsed)
	local now = GetTime()
	for _, info in pairs(live) do
		local letter = info.letter
		if letter then
			if letter.anim then
				StepAnimation(letter, elapsed)
			end
			if letter.flap then
				StepFlap(letter, elapsed)
			end
			local conv = letter.conv
			if conv and (conv.unread or 0) > 0 then
				local wave = 0.5 + 0.5 * math.sin(now * 4)
				if letter.tabSkin then
					StyleTab(letter, info.window ~= nil, wave)
				else
					letter.glow:SetAlpha(0.04 + 0.22 * wave)
				end
			end
		end
	end
end)

-- Saat sadece işi varken çalışır: ekranda zarf ya da taşıma örneği varken.
function UpdateDriver()
	local busy = press ~= nil or (ghost ~= nil and ghost:IsShown())
	if not busy then
		for _, info in pairs(live) do
			if info.letter then
				busy = true
				break
			end
		end
	end
	driver:SetShown(busy)
end

-------------------------------------------------------------------------------
-- Örnek, tuşla açma, olaylar
-------------------------------------------------------------------------------

-- Ayarlardaki "Örnek zarf" düğmesi: gerçek bir fısıltı beklemeden zarfı, pencereyi ve
-- sürüklemeyi denemek için. Hiçbir yere mesaj gitmez, kayda girmez.
function ns.PreviewLetter()
	if not IsWanted() then
		ns.Print(L.LETTERS_OFF_HINT)
		return
	end
	local conv = FindByKey("preview")
	if not conv then
		conv = NewConversation("preview", "WHISPER")
		conv.preview = true
		local _, class = UnitClass("player")
		conv.class = class
	end
	conv.name = L.LETTERS_SAMPLE_NAME
	AddLine(conv, L.LETTERS_SAMPLE_TEXT, false)
	ShowLetter(conv, true)
end

-- Tuş ataması ve Master Controller eylemi: açık pencere varsa en son açılanı kapatır; yoksa
-- okunmamış mesajı olan en yeni zarfı, o da yoksa en yeni zarfı açar.
function Letters.ToggleNewest()
	if not IsWanted() then
		return
	end
	local list = List()
	local newestOpen
	for _, conv in ipairs(list) do
		local info = live[conv]
		if info and info.window and (not newestOpen or (info.openedAt or 0) >= (live[newestOpen].openedAt or 0)) then
			newestOpen = conv
		end
	end
	if newestOpen then
		CloseWindow(newestOpen)
		return
	end
	local pick
	for index = #list, 1, -1 do
		local conv = list[index]
		if live[conv] and live[conv].letter then
			if (conv.unread or 0) > 0 then
				pick = conv
				break
			end
			pick = pick or conv
		end
	end
	if pick then
		OpenWindow(pick)
	end
end

-- Intent: Controller.lua'daki öbür eylemlerle aynı yol: tuş atama menüsü ve makro için
-- MasterClearChat tablosuna bir giriş, Master Controller'ın "click" eylemi için adlı ve
-- görünmeyen bir düğme (dosya yüklenirken; gerekçesi Controller.lua'da).
if type(MasterClearChat) == "table" then
	MasterClearChat.ToggleLetter = function()
		if ns.active then
			Letters.ToggleNewest()
		end
	end
end
local letterButton = CreateFrame("Button", "MasterChatLetterButton", UIParent)
letterButton:RegisterForClicks("AnyUp")
letterButton.mcIcon = MEDIA .. "IconLetter"
letterButton:SetScript("OnClick", function()
	if ns.active then
		Letters.ToggleNewest()
	end
end)
letterButton:Hide()

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_LOGOUT" then
		-- Örnek zarf ve oturuma bağlı konuşmalar kayda girmez.
		if ns.charDB and type(ns.charDB.letters) == "table" then
			local list = ns.charDB.letters
			for index = #list, 1, -1 do
				if list[index].preview or list[index].session then
					table.remove(list, index)
				end
			end
		end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		-- Çekirdek girişte hazır değildiyse (karışık sürümler) düzenleme kipine şimdi kaydolunur;
		-- sohbet penceresi de artık yerinde, varsayılan yer yeniden hesaplanır.
		if IsWanted() then
			RegisterWithFamily()
			Letters.Layout()
		end
		return
	end
	local spec = EVENTS[event]
	if spec and IsWanted() then
		OnWhisper(spec, ...)
	end
end)
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_ENTERING_WORLD")

-- Kayıttan gelen liste elle bozulmuş olabilir: beklenen biçimde olmayan konuşma atılır.
local function Sanitize()
	local list = List()
	for index = #list, 1, -1 do
		local conv = list[index]
		local valid = type(conv) == "table" and type(conv.key) == "string" and KIND_TAGS[conv.kind] ~= nil
			and type(conv.lines) == "table" and not conv.preview and not conv.session
		if valid then
			if type(conv.name) ~= "string" then
				conv.name = "?"
			end
			if type(conv.unread) ~= "number" then
				conv.unread = 0
			end
			if conv.tab ~= true then
				conv.tab = nil
			end
			for lineIndex = #conv.lines, 1, -1 do
				local line = conv.lines[lineIndex]
				if type(line) ~= "table" or type(line.text) ~= "string" then
					table.remove(conv.lines, lineIndex)
				end
			end
		else
			table.remove(list, index)
		end
	end
end

local hooked = false

function Letters:Init()
	Sanitize()
	-- Oyunun bir sekmesine tıklanınca sohbetin yerinde açık duran konuşmamız kapanır (dosya
	-- başı, dokunuş 2). Seçili sekmeye yeniden tıklamak seçimi değiştirmediği için saatteki
	-- bakış bunu göremez; kanca o yüzden var.
	if not hooked and type(FCF_Tab_OnClick) == "function" then
		hooked = true
		hooksecurefunc("FCF_Tab_OnClick", function(_, button)
			if button == "RightButton" or button == "MiddleButton" or not ns.charDB then
				return
			end
			for _, conv in ipairs(List()) do
				if conv.tab then
					CloseWindow(conv)
				end
			end
		end)
	end
end

function Letters:Apply()
	local wanted = IsWanted()
	for event in pairs(EVENTS) do
		if wanted then
			events:RegisterEvent(event)
		else
			events:UnregisterEvent(event)
		end
	end
	if not wanted then
		-- Özellik kapalı: ekrandaki her şey kalkar, kayıttaki konuşmalar durur (yeniden açılınca
		-- zarflar geri gelir).
		for _, conv in ipairs(ns.charDB and List() or {}) do
			CloseWindow(conv)
			ReleaseLetter(conv)
		end
		if ghost then
			ghostOwners.mover = nil
			Letters.ShowGhost(ghostOwners.family == true, "family")
		end
		UpdateDriver()
		return
	end
	RegisterWithFamily()
	-- Var olan zarflar da yeniden boyanır: sekme stili, renkleri ve saydamlığı ayardan
	-- değişmiş olabilir (hap onları izliyor).
	for _, conv in ipairs(List()) do
		PaintLetter((AcquireLetter(conv)))
	end
	Letters.Layout()
end

local _, ns = ...
local L = ns.L

-- Intent: Master ClearChat'in ayarları, Master Forever ailesinden bir eklenti (Master
-- Controller, Master Bars, Master Skins...) yüklüyken ailenin ortak ayar penceresinde duruyor
-- (Family.lua). O pencere ailenin dil seçimine uyuyor (Türkçe / İngilizce) ve metinleri
-- anahtarla, ailenin ortak dil tablosundan okuyor; bu dosya o tabloya eklenecek metinleri
-- tutuyor. Master ClearChat'in kendi arayüzü (oyunun ayar paneli, menüler, sohbet yazıları)
-- İngilizce kalıyor (Locales.lua'daki gerekçe); Türkçe sadece ortak pencere için.
-- Anahtarlar MCC_ önekiyle başlıyor: ailenin öteki eklentilerinin anahtarlarıyla çakışmasın.
-- İngilizce satırlar mümkün olan her yerde Locales.lua'daki metni kullanıyor ki iki pencerede
-- aynı ayarın adı aynı olsun. Ortak pencerede satır ipucu yok; oyunun panelindeki uzun
-- ipuçlarının gerekli olanları burada kısa notlara çevrildi.
local en, tr = {}, {}
ns.FAMILY_TEXTS = { en = en, tr = tr }

en.MCC_TITLE = "Master ClearChat"
tr.MCC_TITLE = "Master ClearChat"

-- Sayfalar
en.MCC_PAGE_TABS = L.SECTION_TABS
tr.MCC_PAGE_TABS = "Sekmeler"
en.MCC_PAGE_WINDOW = L.SECTION_WINDOW
tr.MCC_PAGE_WINDOW = "Sohbet penceresi"
en.MCC_PAGE_CONTROLLER = L.SECTION_CONTROLLER
tr.MCC_PAGE_CONTROLLER = "Kumanda"
en.MCC_PAGE_LETTERS = L.SECTION_LETTERS
tr.MCC_PAGE_LETTERS = "Fısıltı mektupları"

-- Sekmeler
en.MCC_NOTE_ABOUT = "A clean, see-through look for the game's own chat window. Every change can be turned off on its own."
tr.MCC_NOTE_ABOUT = "Oyunun kendi sohbet penceresine sade, saydam bir görünüş. Her değişiklik tek tek kapatılabilir."
en.MCC_HIDE_COMBAT_LOG = L.HIDE_COMBAT_LOG
tr.MCC_HIDE_COMBAT_LOG = "Combat Log sekmesini gizle"
en.MCC_MODERN_TABS = L.MODERN_TABS
tr.MCC_MODERN_TABS = "Modern sekmeler"
en.MCC_TAB_STYLE = L.TAB_STYLE
tr.MCC_TAB_STYLE = "Sekme stili"
en.MCC_TAB_STYLE_UNDERLINE = L.TAB_STYLE_UNDERLINE
tr.MCC_TAB_STYLE_UNDERLINE = "Alt çizgi"
en.MCC_TAB_STYLE_CAPSULE = L.TAB_STYLE_CAPSULE
tr.MCC_TAB_STYLE_CAPSULE = "Kapsül"
en.MCC_TAB_STYLE_BOX = L.TAB_STYLE_BOX
tr.MCC_TAB_STYLE_BOX = "Yuvarlak kutu"
en.MCC_COLORED_TABS = L.COLORED_TABS
tr.MCC_COLORED_TABS = "Renkli sekmeler"
en.MCC_TAB_OPACITY = L.TAB_OPACITY
tr.MCC_TAB_OPACITY = "Sekme opaklığı"
en.MCC_FIT_TABS = L.FIT_TABS
tr.MCC_FIT_TABS = "Sekmeleri adlarına göre daralt"
en.MCC_ALWAYS_SHOW_TABS = L.ALWAYS_SHOW_TABS
tr.MCC_ALWAYS_SHOW_TABS = "Sekmeler hep görünsün"
en.MCC_NEW_WINDOW_BUTTON = L.NEW_WINDOW_BUTTON
tr.MCC_NEW_WINDOW_BUTTON = "+ düğmesini göster"
en.MCC_NOTE_PLUS = "Left-click the + button for the chat window menu (Create New Window). Right-click it for chat groups, a color for a single tab and quick options."
tr.MCC_NOTE_PLUS = "+ düğmesine sol tık sohbet penceresi menüsünü açar (Yeni Pencere Oluştur). Sağ tık sohbet gruplarını, tek bir sekmeye renk vermeyi ve hızlı seçenekleri açar."

-- Sohbet grupları
en.MCC_SECTION_GROUPS = L.CHAT_GROUP
tr.MCC_SECTION_GROUPS = "Sohbet grupları"
en.MCC_CHAT_GROUP = L.CHAT_GROUP_SHOW
tr.MCC_CHAT_GROUP = "Grupları nokta olarak göster"
en.MCC_NOTE_GROUPS = "Windows in a chat group show as small colored dots in one shared box. Click a dot to switch to that window; a soft glow under a dot means new messages. Grouped tabs should sit next to each other."
tr.MCC_NOTE_GROUPS = "Bir sohbet grubundaki pencereler tek bir kutuda küçük renkli noktalar olarak görünür. Noktaya tıklayınca o pencereye geçilir; noktanın altındaki ışık yeni mesaj demektir. Gruptaki sekmeler yan yana durmalı."
en.MCC_GROUP_MANAGE = L.CHAT_GROUP_WINDOWS
tr.MCC_GROUP_MANAGE = "Sohbet grupların"
en.MCC_BTN_MANAGE = L.CHAT_GROUP_CHOOSE
tr.MCC_BTN_MANAGE = "Yönet"
en.MCC_GROUP_NAME_LABEL = L.GROUP_NAME_LABEL
tr.MCC_GROUP_NAME_LABEL = "Pencere değişince adını göster"

-- Sekme renkleri
en.MCC_SECTION_COLORS = L.SECTION_TAB_COLORS
tr.MCC_SECTION_COLORS = "Sekme renkleri"
en.MCC_NOTE_COLORS = "A tab takes the color of the chat type in its window name, for example \"Raid\" or \"My Guild\". To give one tab a color of its own, right-click the + button and open Tab colors."
tr.MCC_NOTE_COLORS = "Sekme, penceresinin adındaki sohbet türünün rengini alır (ör. \"Raid\" ya da \"My Guild\"). Tek bir sekmeye kendi rengini vermek için + düğmesine sağ tıkla ve Tab colors'ı aç."
en.MCC_NOTE_COLORS_PAD = "Colors are picked with the mouse. Switch to the mouse and keyboard interface to change them."
tr.MCC_NOTE_COLORS_PAD = "Renkler fareyle seçilir. Değiştirmek için fare / klavye arayüzüne geç."
en.MCC_BTN_PICK = "Pick"
tr.MCC_BTN_PICK = "Seç"
en.MCC_COLOR_GENERAL = L.COLOR_GENERAL
tr.MCC_COLOR_GENERAL = "Genel"
en.MCC_COLOR_COMBAT = L.COLOR_COMBAT
tr.MCC_COLOR_COMBAT = "Combat Log"
en.MCC_COLOR_GUILD = L.COLOR_GUILD
tr.MCC_COLOR_GUILD = "Lonca ve subay"
en.MCC_COLOR_WHISPER = L.COLOR_WHISPER
tr.MCC_COLOR_WHISPER = "Fısıltılar"
en.MCC_COLOR_TRADE = L.COLOR_TRADE
tr.MCC_COLOR_TRADE = "Ticaret"
en.MCC_COLOR_GROUP = L.COLOR_GROUP
tr.MCC_COLOR_GROUP = "Parti, raid ve zindan grubu"
en.MCC_COLOR_LOOT = L.COLOR_LOOT
tr.MCC_COLOR_LOOT = "Yağma"
en.MCC_COLOR_OTHER = L.COLOR_OTHER
tr.MCC_COLOR_OTHER = "Öteki pencereler"
en.MCC_COLOR_NEUTRAL = L.COLOR_NEUTRAL
tr.MCC_COLOR_NEUTRAL = "Düz sekme rengi"

-- Varsayılanlara dönüş
en.MCC_SECTION_RESET = "Defaults"
tr.MCC_SECTION_RESET = "Varsayılanlar"
en.MCC_RESET = "Put every Master ClearChat setting back to its default"
tr.MCC_RESET = "Master ClearChat'in bütün ayarlarını varsayılana döndür"
en.MCC_RESET_SURE = "Sure? Press again to reset"
tr.MCC_RESET_SURE = "Emin misin? Sıfırlamak için yeniden bas"
en.MCC_BTN_RESET = "Reset"
tr.MCC_BTN_RESET = "Sıfırla"
en.MCC_VERSION = "Version"
tr.MCC_VERSION = "Sürüm"

-- Sohbet penceresi
en.MCC_MODERN_BACKGROUND = L.MODERN_BACKGROUND
tr.MCC_MODERN_BACKGROUND = "Modern sohbet zemini"
en.MCC_BACKGROUND_OPACITY = L.BACKGROUND_OPACITY
tr.MCC_BACKGROUND_OPACITY = "Zemin opaklığı"
en.MCC_SHOW_SCROLLBAR = L.SHOW_SCROLLBAR
tr.MCC_SHOW_SCROLLBAR = "Kaydırma çubuğunu göster"
en.MCC_HIDE_BOTTOM_ARROW = L.HIDE_BOTTOM_ARROW
tr.MCC_HIDE_BOTTOM_ARROW = "En alttaki \"en yeniye git\" okunu gizle"
en.MCC_TEXT_COPY = L.TEXT_COPY
tr.MCC_TEXT_COPY = "Sohbet yazısını seç ve kopyala"
en.MCC_NOTE_COPY = "Hold the left mouse button on a message and drag to select it. Letting go copies the text without color codes; paste it with Ctrl+V."
tr.MCC_NOTE_COPY = "Bir mesajın üstünde sol fare tuşunu basılı tutup sürükleyerek seç. Bırakınca yazı renk kodları olmadan kopyalanır; Ctrl+V ile yapıştır."
en.MCC_URL_LINKS = L.URL_LINKS
tr.MCC_URL_LINKS = "Tıklanabilir web bağlantıları"
en.MCC_CHAT_HISTORY = L.CHAT_HISTORY
tr.MCC_CHAT_HISTORY = "Son mesajları sakla"
en.MCC_CHAT_HISTORY_OFF = L.CHAT_HISTORY_OFF
tr.MCC_CHAT_HISTORY_OFF = "Kapalı"
en.MCC_CHAT_HISTORY_LINES = L.CHAT_HISTORY_LINES
tr.MCC_CHAT_HISTORY_LINES = "Son %d satır"
en.MCC_NOTE_HISTORY = "The last messages of each chat window come back after a reload or your next login with this character, above a faint \"previous session\" line."
tr.MCC_NOTE_HISTORY = "Her sohbet penceresinin son mesajları, arayüz yeniden yüklenince ya da bu karakterle bir sonraki girişte soluk bir \"previous session\" çizgisinin üstünde geri gelir."
en.MCC_HIDE_CHAT_BUTTON = L.HIDE_CHAT_BUTTON
tr.MCC_HIDE_CHAT_BUTTON = "Sohbeti gizle düğmesini göster"
en.MCC_STYLE_EDITBOX = L.STYLE_EDITBOX
tr.MCC_STYLE_EDITBOX = "Modern yazı kutusu"
en.MCC_ARROW_HISTORY = L.ARROW_HISTORY
tr.MCC_ARROW_HISTORY = "Ok tuşları gönderilen mesajlarda gezinir"

-- Düğmeler
en.MCC_SECTION_BUTTONS = L.SECTION_BUTTONS
tr.MCC_SECTION_BUTTONS = "Düğmeler"
en.MCC_HIDE_SOCIAL = L.HIDE_SOCIAL
tr.MCC_HIDE_SOCIAL = "Sosyal düğmesini gizle"
en.MCC_COMPACT_BUTTONS = L.COMPACT_BUTTONS
tr.MCC_COMPACT_BUTTONS = "Derli toplu sohbet düğmeleri"
en.MCC_NOTE_COMPACT = "Hides the button column on the left of the chat and moves its buttons to the bottom right corner. They stay faded until you hover them."
tr.MCC_NOTE_COMPACT = "Sohbetin solundaki düğme sütununu gizler ve düğmeleri sağ alt köşeye taşır. Fare üstüne gelene kadar soluk dururlar."
en.MCC_MINIMAL_ICONS = L.MINIMAL_ICONS
tr.MCC_MINIMAL_ICONS = "Sade düğme simgeleri"
en.MCC_BUTTON_IDLE_ALPHA = L.BUTTON_IDLE_ALPHA
tr.MCC_BUTTON_IDLE_ALPHA = "Fare üstünde değilken düğme opaklığı"
en.MCC_BUTTON_OFFSET_X = L.BUTTON_OFFSET_X
tr.MCC_BUTTON_OFFSET_X = "Düğmelerin yeri (sol / sağ)"
en.MCC_BUTTON_OFFSET_Y = L.BUTTON_OFFSET_Y
tr.MCC_BUTTON_OFFSET_Y = "Düğmelerin yeri (aşağı / yukarı)"

-- Saat
en.MCC_SECTION_TIMESTAMPS = L.SECTION_TIMESTAMPS
tr.MCC_SECTION_TIMESTAMPS = "Saat"
en.MCC_SHOW_TIMESTAMPS = L.SHOW_TIMESTAMPS
tr.MCC_SHOW_TIMESTAMPS = "Mesajların başında saat göster"
en.MCC_TIMESTAMP_FORMAT = L.TIMESTAMP_FORMAT
tr.MCC_TIMESTAMP_FORMAT = "Saat biçimi"

-- Kumanda
en.MCC_CONTROLLER_NAVIGATION = L.CONTROLLER_NAVIGATION
tr.MCC_CONTROLLER_NAVIGATION = "Master ClearChat pencerelerini kumandayla kullan"
en.MCC_NOTE_PAD = "In the controller interface the Master ClearChat menu and the chat group window work with the controller: D-pad to move, A to choose, B to close. To put chat actions on a button, open Master Controller's action list and look under Tools, Master ClearChat, or use Key Bindings > AddOns."
tr.MCC_NOTE_PAD = "Kumanda arayüzünde Master ClearChat menüsü ve sohbet grubu penceresi kumandayla kullanılır: yön tuşları gezer, A seçer, B kapatır. Sohbet işlerini bir tuşa koymak için Master Controller'ın eylem listesinde Araçlar, Master ClearChat'e bak ya da Tuş Atamaları > Eklentiler'i kullan."
en.MCC_SECTION_POPUPS = L.SECTION_SCREEN_MESSAGES
tr.MCC_SECTION_POPUPS = "Ekranda büyük mesajlar"
en.MCC_POPUP_MESSAGES = L.POPUP_MESSAGES
tr.MCC_POPUP_MESSAGES = "Mesajları ekranda büyük göster"
en.MCC_NOTE_POPUPS = "While the controller interface is on, whispers and the chat types you pick below also appear in large text in the middle of the screen, so you can read them from the couch. They stay in the chat as usual. Up to four show at once and each fades out after a few seconds."
tr.MCC_NOTE_POPUPS = "Kumanda arayüzü açıkken fısıltılar ve aşağıda seçtiğin sohbet türleri ekranın ortasında büyük yazıyla da görünür; koltuktan okunur. Sohbette her zamanki gibi dururlar. Aynı anda en çok dört mesaj görünür, her biri birkaç saniye sonra söner."
en.MCC_POPUP_WHISPER = L.POPUP_WHISPER
tr.MCC_POPUP_WHISPER = "Fısıltılar"
en.MCC_POPUP_BN_WHISPER = L.POPUP_BN_WHISPER
tr.MCC_POPUP_BN_WHISPER = "Battle.net fısıltıları"
en.MCC_POPUP_PARTY = L.POPUP_PARTY
tr.MCC_POPUP_PARTY = "Parti"
en.MCC_POPUP_RAID = L.POPUP_RAID
tr.MCC_POPUP_RAID = "Raid"
en.MCC_POPUP_INSTANCE = L.POPUP_INSTANCE
tr.MCC_POPUP_INSTANCE = "Zindan grubu (Instance)"
en.MCC_POPUP_DURATION = L.POPUP_DURATION
tr.MCC_POPUP_DURATION = "Ekranda kalma süresi"
en.MCC_SECONDS = L.POPUP_SECONDS
tr.MCC_SECONDS = "%d sn"
en.MCC_POPUP_FONT_SIZE = L.POPUP_FONT_SIZE
tr.MCC_POPUP_FONT_SIZE = "Yazı boyu"
en.MCC_POPUP_POSITION = L.POPUP_POSITION
tr.MCC_POPUP_POSITION = "Üstten uzaklık"
en.MCC_POPUP_PREVIEW = "Show a sample of each type you picked"
tr.MCC_POPUP_PREVIEW = "Seçtiğin her türden bir örnek göster"
en.MCC_BTN_PREVIEW = L.POPUP_PREVIEW_BUTTON
tr.MCC_BTN_PREVIEW = "Önizle"

-- Fısıltı mektupları
en.MCC_LETTERS_ENABLE = L.LETTERS_ENABLE
tr.MCC_LETTERS_ENABLE = "Fısıltıları mektuba çevir"
en.MCC_NOTE_LETTERS = "When someone whispers you, in game or over Battle.net, a small envelope drops in above the chat, one per person. Click it to open the conversation and reply there; click again to fold it back. Drag it anywhere, or drop it on the chat to dock it as a tab. Right-click closes it for good. Whispers still show in the chat as usual."
tr.MCC_NOTE_LETTERS = "Biri sana fısıldayınca (oyunda ya da Battle.net'ten) sohbetin üstüne küçük bir zarf düşer, kişi başına bir tane. Tıklayınca konuşma açılır ve oradan cevap yazılır; yeniden tıklayınca zarfa geri döner. İstediğin yere sürükle ya da sohbetin üstüne bırakıp sekme yap. Sağ tık konuşmayı tamamen kapatır. Fısıltılar sohbette her zamanki gibi görünmeye devam eder."
en.MCC_LETTERS_SCALE = L.LETTERS_SCALE
tr.MCC_LETTERS_SCALE = "Mektup boyu"
en.MCC_LETTERS_MOVE = L.LETTERS_MOVE
tr.MCC_LETTERS_MOVE = "Mektupların geldiği yer"
en.MCC_BTN_MOVE = L.LETTERS_MOVE_BUTTON
tr.MCC_BTN_MOVE = "Taşı"
en.MCC_LETTERS_PREVIEW = "Drop in a sample letter to try it (nothing is sent to anyone)"
tr.MCC_LETTERS_PREVIEW = "Denemek için örnek bir mektup düşür (kimseye bir şey gönderilmez)"
en.MCC_BTN_SAMPLE = L.LETTERS_PREVIEW_BUTTON
tr.MCC_BTN_SAMPLE = "Örnek mektup"

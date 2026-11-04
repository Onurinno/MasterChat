local _, ns = ...

-- Intent: WoW'un Türkçe istemcisi yok (Türk oyuncularda da GetLocale() "enUS" döner) ve eklenti
-- uluslararası paylaşılacak. Bu yüzden arayüz metinleri İngilizce. Başka bir dil eklemek için
-- dosyanın sonuna "if GetLocale() == "deDE" then ... end" gibi bir blok yazıp aynı anahtarları
-- çevirmek yeterli. Eksik çeviri olursa metatable anahtarın kendisini döndürür, eklenti çökmez.
local L = setmetatable({}, {
	__index = function(_, key)
		return key
	end,
})
ns.L = L

-- Genel
L.CONFLICT = "%s is enabled. SadeChat styles the default chat window, so it stays off while %s is running. Disable one of them and type /reload."
L.RESET_DONE = "Settings were reset to their defaults."
L.SLASH_HELP = "Type /sadechat to open the settings, or /sadechat reset to restore the defaults."
L.COMBAT_LOG_UNDOCKED = "The Combat Log tab can only be hidden while it is docked to the main chat window."

-- Ayar paneli başlıkları
L.SECTION_TABS = "Tabs"
L.SECTION_WINDOW = "Chat window"
L.SECTION_BUTTONS = "Buttons"
L.SECTION_TIMESTAMPS = "Timestamps"

-- Sekmeler
L.COLORED_TABS = "Colored tabs"
L.COLORED_TABS_TIP = "Replaces the default tab art with rounded, color-coded tabs. The selected tab is filled, the others are dimmed."
L.ALWAYS_SHOW_TABS = "Always show tabs"
L.ALWAYS_SHOW_TABS_TIP = "Keeps the tabs fully visible instead of fading them out when the mouse leaves the chat."
L.HIDE_COMBAT_LOG = "Hide the Combat Log tab"
L.HIDE_COMBAT_LOG_TIP = "Removes the Combat Log tab from the tab row. The log keeps recording in the background; turn this off to get the tab back."

-- Pencere
L.HIDE_BACKGROUND = "Hide chat background"
L.HIDE_BACKGROUND_TIP = "Removes the dark background and border behind the chat messages, even when you hover the chat."

-- Butonlar
L.HIDE_SOCIAL = "Hide the social button"
L.HIDE_SOCIAL_TIP = "Hides the friends and quick join button that sits next to the chat."
L.COMPACT_BUTTONS = "Compact chat buttons"
L.COMPACT_BUTTONS_TIP = "Hides the button column on the left of the chat and moves the chat channels and chat menu buttons to the bottom right corner. They stay faded until you hover them."
L.BUTTON_IDLE_ALPHA = "Button opacity when not hovered"
L.BUTTON_IDLE_ALPHA_TIP = "How visible the corner buttons are while the mouse is away. 0% hides them completely until you hover the spot."
L.BUTTON_OFFSET_X = "Button position (left / right)"
L.BUTTON_OFFSET_X_TIP = "Moves the corner buttons sideways, in pixels."
L.BUTTON_OFFSET_Y = "Button position (down / up)"
L.BUTTON_OFFSET_Y_TIP = "Moves the corner buttons up or down, in pixels."

-- Zaman damgası
L.SHOW_TIMESTAMPS = "Show timestamps"
L.SHOW_TIMESTAMPS_TIP = "Adds the time in front of every chat message. SadeChat controls this instead of the game's own timestamp option."
L.TIMESTAMP_FORMAT = "Timestamp format"
L.TIMESTAMP_FORMAT_TIP = "How the time looks in front of each message."
L.FORMAT_SUFFIX_STYLED = "(gray, with divider)"

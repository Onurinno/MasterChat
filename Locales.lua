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
L.CONFLICT = "%s is enabled. Master ClearChat styles the default chat window, so it stays off while %s is running. Disable one of them and type /reload."
L.RESET_DONE = "Settings were reset to their defaults."
L.SLASH_HELP = "Type /mcc to open the settings, /mcc hide to hide or show the chat, /mcc group for chat groups, /mcc menu for the quick menu, /mcc letters to move the whisper letters, /mcc combatlog to hide or show the Combat Log tab, or /mcc reset to restore the defaults."
L.COMBAT_LOG_UNDOCKED = "The Combat Log tab can only be hidden while it is docked to the main chat window."
L.COMBAT_LOG_HIDDEN = "The Combat Log tab is hidden. Type /mcc combatlog again to bring it back."
L.COMBAT_LOG_SHOWN = "The Combat Log tab is visible again."
L.OPEN_SETTINGS = "Open Master ClearChat settings"
-- Master Forever ailesi yüklüyken ayarlar ailenin ortak penceresinde (Family.lua); oyunun
-- panelinde bu satır kalıyor.
L.SETTINGS_MOVED = "Moved to the Master Forever settings: type /mcc"

-- + butonu
L.NEW_WINDOW_TOOLTIP_TITLE = "Chat windows"
L.NEW_WINDOW_TOOLTIP_LEFT = "Left-click: open the chat window menu, then choose Create New Window."
L.NEW_WINDOW_TOOLTIP_RIGHT = "Right-click: create a chat group and Master ClearChat quick options."
L.TAB_COLORS_MENU = "Tab colors"
L.TAB_COLORS_RESET = "Reset tab colors"

-- Ayar paneli başlıkları
L.SECTION_TABS = "Tabs"
L.SECTION_TAB_COLORS = "Tab colors"
L.SECTION_WINDOW = "Chat window"
L.SECTION_BUTTONS = "Buttons"
L.SECTION_TIMESTAMPS = "Timestamps"
L.SECTION_CONTROLLER = "Controller"

-- Sekmeler
L.HIDE_COMBAT_LOG = "Hide the Combat Log tab"
L.HIDE_COMBAT_LOG_TIP = "Removes the Combat Log tab from the tab row. The log keeps recording in the background; turn this off to get the tab back. You can also toggle it by right-clicking the + button or by typing /mcc combatlog."
L.MODERN_TABS = "Modern tabs"
L.MODERN_TABS_TIP = "Replaces the game's tab art with Master ClearChat's see-through tabs. Turn this off to get the original Blizzard tabs back."
L.TAB_STYLE = "Tab style"
L.TAB_STYLE_TIP = "Underline: no box, a colored line under the selected tab. Capsule: rounded glass tabs. Rounded box: tabs with softly rounded corners."
L.TAB_STYLE_CAPSULE = "Capsule"
L.TAB_STYLE_UNDERLINE = "Underline"
L.TAB_STYLE_BOX = "Rounded box"
L.COLORED_TABS = "Colored tabs"
L.COLORED_TABS_TIP = "Gives each tab a color that matches its chat type. When this is off, the tabs keep their shape and all use the plain tab color."
L.TAB_OPACITY = "Tab opacity"
L.TAB_OPACITY_TIP = "How solid the tab boxes and the + button look. Lower is more see-through. Tab names always stay fully readable."
L.FIT_TABS = "Fit tabs to their names"
L.FIT_TABS_TIP = "Makes each tab only as wide as its name. If the tabs would not all fit in the tab row, they keep the game's equal widths."
L.ALWAYS_SHOW_TABS = "Always show tabs"
L.ALWAYS_SHOW_TABS_TIP = "Keeps the tabs fully visible instead of fading them out when the mouse leaves the chat."
L.NEW_WINDOW_BUTTON = "Show the + button"
L.NEW_WINDOW_BUTTON_TIP = "Adds a + button after the last tab. Left-click opens the chat window menu with Create New Window. Right-click opens Master ClearChat's quick options."

-- Chat grupları
L.CHAT_GROUP = "Chat groups"
L.CHAT_GROUP_TIP = "Windows in a chat group show as small colored dots in one shared box. Click a dot to switch to that window, hover it to see its name. A soft glow under a dot means new messages. Create groups by right-clicking the + button. Grouped tabs should sit next to each other; drag the tabs one by one to reorder them. While the tabs do not fit in the tab row, groups show normal tabs."
L.GROUP_NAME_LABEL = "Show the window name when switching"
L.GROUP_NAME_LABEL_TIP = "When you switch to a grouped window, the group and window name appear over the top line of the chat for two seconds."
L.CHAT_GROUP_WINDOWS = "Your chat groups"
L.CHAT_GROUP_CHOOSE = "Manage"
L.CHAT_GROUP_WINDOWS_TIP = "Create a new chat group, or rename, change or delete one. The same menu opens when you right-click the + button or type /mcc group."
L.CHAT_GROUP_MENU = "Chat groups"
L.CHAT_GROUP_SHOW = "Show groups as dots"
L.GROUP_CREATE = "Create chat group..."
L.GROUP_EDIT = "Edit..."
L.GROUP_DELETE = "Delete group"
L.GROUP_DEFAULT_NAME = "Group %d"
L.GROUP_DIALOG_CREATE = "Create chat group"
L.GROUP_DIALOG_EDIT = "Edit chat group"
L.GROUP_NAME = "Group name"
L.GROUP_WINDOWS = "Windows in this group"
L.GROUP_NO_WINDOWS = "No windows to group yet. Left-click the + button and choose Create New Window first. General and Combat Log can't join a group."
L.GROUP_CREATE_BUTTON = "Create"
L.GROUP_SAVE = "Save"
L.GROUP_ERROR_NAME = "Give the group a name."
L.GROUP_ERROR_WINDOWS = "Pick at least one window."

-- Chat içinde kopyalama ve linkler
L.TEXT_COPY = "Select and copy chat text"
L.TEXT_COPY_TIP = "Hold the left mouse button on a message and drag to select it. When you let go, the selected text is copied without color codes; paste it anywhere with Ctrl+V."
L.TEXT_COPIED = "Copied"
L.URL_LINKS = "Clickable web links"
L.URL_LINKS_TIP = "Shows web addresses in messages as blue links. Click one to get the address in a small box, ready to copy with Ctrl+C."
L.LINK_COPY_HINT = "Press Ctrl+C to copy, Esc to close."
L.HIDE_BOTTOM_ARROW = "Hide the jump-to-newest arrow at the bottom"
L.HIDE_BOTTOM_ARROW_TIP = "The arrow at the bottom right of the chat only shows while you have scrolled up. At the newest message it stays hidden."

-- Son konuşmalar
L.CHAT_HISTORY = "Keep recent messages"
L.CHAT_HISTORY_TIP = "How many of the last messages in each chat window are kept when you reload or log out. They come back the next time you log in with this character, above a faint 'previous session' line. Messages that were hidden during combat in Midnight can't be read, so they aren't kept."
L.CHAT_HISTORY_OFF = "Off"
L.CHAT_HISTORY_LINES = "Last %d lines"
L.HISTORY_SEPARATOR = "previous session"

-- Chat'i gizle
L.HIDE_CHAT_BUTTON = "Show the hide chat button"
L.HIDE_CHAT_BUTTON_TIP = "Adds an eye button under the corner buttons. Click it to hide the whole chat; the button then moves to the bottom left corner of the screen. Click it again to bring the chat back. You can also type /mcc hide."
L.HIDE_CHAT = "Hide chat"
L.SHOW_CHAT = "Show chat"

-- Kumanda (gamepad) modu
L.QUICK_PANEL_HINT = "More options: game menu, Options, AddOns, Master ClearChat. In gamepad mode Master ClearChat opens this panel instead of the game's menus, so the gamepad keeps working."
L.QUICK_PANEL_HINT_FAMILY = "In gamepad mode Master ClearChat opens this panel instead of the game's menus, so the gamepad keeps working."
L.GROUP_EDIT_NAMED = "Edit group: %s"
L.SETTINGS_GAMEPAD_HINT = "In gamepad mode, open the Master ClearChat settings from the game menu: Options, AddOns, Master ClearChat. Right-click the + button for quick options."

-- Kumanda desteği (Controller.lua)
L.CONTROLLER_NAVIGATION = "Use Master ClearChat windows with the controller"
L.CONTROLLER_NAVIGATION_TIP = "In WoW Forever's controller mode, the Master ClearChat menu and the chat group window work with the controller: D-pad to move, A to choose, B to close. While the chat is open for typing, the game's own controls apply: LB and RB switch tabs and group dots, A sends, B closes.\n\nTo put chat actions on a button: Options, Key Bindings, AddOns, Master ClearChat. With Master Controller, open its action list and look under Tools, Master ClearChat."
L.PAD_HINT = "D-pad: move   A: choose   B: close"
L.PAD_HINT_SHORT = "A: choose   B: close"
L.CHAT_STYLE_TIP = "Controller mode tip: the game keeps the input box open after you send a message until you press B or Esc. To close it after every message, open the game menu, Options, Social, and set Chat Style to Classic."

-- Master Controller'ın eylem listesi (Araçlar > Master ClearChat)
L.MC_OPEN_CHAT = "Type in chat"
L.MC_REPLY = "Reply to the last whisper"
L.MC_PAGE_UP = "Scroll chat up"
L.MC_PAGE_DOWN = "Scroll chat down"
L.MC_NEWEST = "Jump to the newest message"
L.MC_TOGGLE_CHAT = "Hide or show the chat"
L.MC_MENU = "Master ClearChat menu"
L.MC_LETTER = "Open or close the newest whisper letter"

-- Oyunun tuş atama menüsü (Bindings.xml). Oyun bu adları global olarak arıyor.
BINDING_HEADER_MASTERCLEARCHAT = "Master ClearChat"
BINDING_NAME_MASTERCLEARCHAT_TOGGLECHAT = L.MC_TOGGLE_CHAT
BINDING_NAME_MASTERCLEARCHAT_MENU = L.MC_MENU
BINDING_NAME_MASTERCLEARCHAT_LETTER = L.MC_LETTER

-- Ekranda büyük mesajlar (ScreenMessages.lua)
L.SECTION_SCREEN_MESSAGES = "Messages on screen"
L.POPUP_MESSAGES = "Show messages big on the screen"
L.POPUP_MESSAGES_TIP = "While the game's controller mode is on, whispers and the other chat types you pick below also appear in large text in the middle of the screen, so you can read them from the couch. They stay in the chat as usual. Each message fades out after a few seconds; up to four show at once, the newest on top. Your own messages don't show. In mouse and keyboard mode nothing changes."
L.POPUP_MESSAGES_SHORT = "Show messages big on the screen"
L.POPUP_WHISPER = "Whispers"
L.POPUP_WHISPER_TIP = "Whispers from other players."
L.POPUP_BN_WHISPER = "Battle.net whispers"
L.POPUP_BN_WHISPER_TIP = "Whispers from your Battle.net friends."
L.POPUP_PARTY = "Party"
L.POPUP_PARTY_TIP = "Party chat, including the party leader."
L.POPUP_RAID = "Raid"
L.POPUP_RAID_TIP = "Raid chat, including the raid leader. Raid warnings are left out: the game already shows them in the middle of the screen."
L.POPUP_INSTANCE = "Instance"
L.POPUP_INSTANCE_TIP = "Instance chat, used by groups from the dungeon or raid finder and in battlegrounds."
L.POPUP_DURATION = "Time on screen"
L.POPUP_DURATION_TIP = "How many seconds a message stays before it fades out."
L.POPUP_SECONDS = "%d s"
L.POPUP_FONT_SIZE = "Text size"
L.POPUP_FONT_SIZE_TIP = "Size of the message text. The channel and the sender's name above it grow along."
L.POPUP_POSITION = "Distance from the top"
L.POPUP_POSITION_TIP = "Where the messages start, measured from the top of the screen. New messages appear there, older ones move down."
L.POPUP_PREVIEW = "Try it"
L.POPUP_PREVIEW_BUTTON = "Preview"
L.POPUP_PREVIEW_TIP = "Shows a sample message for each type you picked, on top of this panel, so you can check the size and the position. Works in mouse and keyboard mode too."
L.POPUP_TAG_WHISPER = "Whisper"
L.POPUP_TAG_BN_WHISPER = "Battle.net"
L.POPUP_TAG_PARTY = "Party"
L.POPUP_TAG_PARTY_LEADER = "Party leader"
L.POPUP_TAG_RAID = "Raid"
L.POPUP_TAG_RAID_LEADER = "Raid leader"
L.POPUP_TAG_INSTANCE = "Instance"
L.POPUP_TAG_INSTANCE_LEADER = "Instance leader"
L.POPUP_SAMPLE_WHISPER = "Hi! Are you up for a dungeon later?"
L.POPUP_SAMPLE_BN_WHISPER = "I'm online now, join me when you're done."
L.POPUP_SAMPLE_PARTY = "Ready? Pulling in five seconds."
L.POPUP_SAMPLE_RAID = "Stack on {rt1} after the first phase."
L.POPUP_SAMPLE_INSTANCE = "Thanks for the group, see you next time."

-- Fısıltı mektupları (Letters.lua)
L.SECTION_LETTERS = "Whisper letters"
L.LETTERS_ENABLE = "Turn whispers into letters"
L.LETTERS_ENABLE_TIP = "When someone whispers you (in game or over Battle.net), a small envelope drops in above the chat, one per person. Click it to open the conversation in a small window and reply there; click it again to fold it back into the envelope. Drag the envelope anywhere, or drop it on the chat to dock it as a tab at the end of the tab row; a docked conversation opens in place of the chat. Drag the tab off the chat to get the envelope back. Right-click closes it for good.\n\nWhispers still show in the chat as usual. Letters are kept per character when you reload or log out. Messages the game hides from addons (during boss fights in Midnight) can't be read, so they don't get a letter."
L.LETTERS_SCALE = "Letter size"
L.LETTERS_SCALE_TIP = "How big the envelopes are."
L.LETTERS_MOVE = "Where letters arrive"
L.LETTERS_MOVE_BUTTON = "Move"
L.LETTERS_MOVE_TIP = "Shows a sample envelope where new letters arrive, so you can drag it to another spot. With a Master add-on installed (Master Controller, Master Bars...), this opens their shared edit mode with the letters selected. You can also type /mcc letters. Close this window to see the envelope."
L.LETTERS_PREVIEW = "Try it"
L.LETTERS_PREVIEW_BUTTON = "Sample letter"
L.LETTERS_PREVIEW_TIP = "Drops in a sample letter so you can try clicking, dragging and closing it. Nothing is sent to anyone. Close this window to see it."
L.LETTERS_OFF_HINT = "Whisper letters are turned off. Turn them on in the Master ClearChat settings first."
L.LETTERS_EDIT_TITLE = "Whisper letters"
L.LETTERS_MOVER_HINT = "Drag: move   Click: done   Right-click: default spot"
L.LETTERS_MOVER_START = "Drag the sample envelope to where new letters should arrive. Click it when you are done; right-click puts it back above the chat."
L.LETTERS_TAG_WHISPER = "Whisper"
L.LETTERS_TAG_BN_WHISPER = "Battle.net"
L.LETTERS_YOU = "You"
L.LETTERS_REPLY = "Reply..."
L.LETTERS_CENSORED = "(The game is holding this message back. You can show it from the chat.)"
L.LETTERS_TIP_CLICK = "Click: open or close the conversation"
L.LETTERS_TIP_DRAG = "Drag: move it. Drop it on the chat to dock it as a tab"
L.LETTERS_TIP_DRAG_TAB = "Drag it off the chat to turn it back into a letter"
L.LETTERS_TIP_RIGHT = "Right-click: close this conversation for good"
L.LETTERS_DROP_HINT = "Drop here to dock it as a tab"
L.LETTERS_SEND_FAILED = "The message could not be sent from the letter. Your text is still in the box."
L.LETTERS_SEND_LOCKED = "The game is restricting chat for addons right now, so the letter can't send. Reply from the chat instead; your text is still in the box."
L.LETTERS_SAMPLE_NAME = "Sample"
L.LETTERS_SAMPLE_TEXT = "Hi! This is what a whisper looks like as a letter."

-- Sekme renkleri
L.COLOR_GENERAL = "General"
L.COLOR_COMBAT = "Combat Log"
L.COLOR_GUILD = "Guild and officer"
L.COLOR_WHISPER = "Whispers"
L.COLOR_TRADE = "Trade"
L.COLOR_GROUP = "Party, raid and instance"
L.COLOR_LOOT = "Loot"
L.COLOR_OTHER = "Other windows"
L.COLOR_NEUTRAL = "Plain tab color"
L.COLOR_TIP = "Tabs get this color when their window name contains the chat type, for example \"Raid\" or \"My Guild\". To give one tab its own color, right-click the + button and open Tab colors."
L.COLOR_OTHER_TIP = "Color for tabs whose name does not match any chat type above. To give one tab its own color, right-click the + button and open Tab colors."
L.COLOR_NEUTRAL_TIP = "Used for every tab while Colored tabs is off, and for the edge of the + button."

-- Pencere
L.MODERN_BACKGROUND = "Modern chat background"
L.MODERN_BACKGROUND_TIP = "Replaces the game's dark box and border behind the messages with Master ClearChat's own background. Set how visible it is below."
L.BACKGROUND_OPACITY = "Background opacity"
L.BACKGROUND_OPACITY_TIP = "How dark the background behind the messages is. 0% shows no background at all."
L.SHOW_SCROLLBAR = "Show the scroll bar"
L.SHOW_SCROLLBAR_TIP = "Shows the game's scroll bar on the right edge of the chat while you hover it. Without it you can still scroll with the mouse wheel, and the arrow that jumps back to the newest message keeps working."
L.ARROW_HISTORY = "Arrow keys browse sent messages"
L.ARROW_HISTORY_TIP = "While typing, Up and Down go through the messages you sent before, and Left and Right move the cursor. Without this, the game needs Alt plus the arrow keys, and plain arrow keys turn your character."
L.STYLE_EDITBOX = "Modern input box"
L.STYLE_EDITBOX_TIP = "Replaces the frame of the box you type in with a rounded, see-through box. Its border takes the color of the current chat type."

-- Butonlar
L.HIDE_SOCIAL = "Hide the social button"
L.HIDE_SOCIAL_TIP = "Hides the friends and quick join button that sits next to the chat."
L.COMPACT_BUTTONS = "Compact chat buttons"
L.COMPACT_BUTTONS_TIP = "Hides the button column on the left of the chat and moves the chat channels, chat menu and social buttons to the bottom right corner. They stay faded until you hover them."
L.MINIMAL_ICONS = "Minimal button icons"
L.MINIMAL_ICONS_TIP = "Removes the dark round backgrounds of the corner buttons and shows only their icons. The social button shows the number of online friends next to its icon."
L.BUTTON_IDLE_ALPHA = "Button opacity when not hovered"
L.BUTTON_IDLE_ALPHA_TIP = "How visible the corner buttons are while the mouse is away. 0% hides them completely until you hover the spot."
L.BUTTON_OFFSET_X = "Button position (left / right)"
L.BUTTON_OFFSET_X_TIP = "Moves the corner buttons sideways, in pixels."
L.BUTTON_OFFSET_Y = "Button position (down / up)"
L.BUTTON_OFFSET_Y_TIP = "Moves the corner buttons up or down, in pixels."

-- Zaman damgası
L.SHOW_TIMESTAMPS = "Show timestamps"
L.SHOW_TIMESTAMPS_TIP = "Adds the time in front of every chat message. Master ClearChat controls this instead of the game's own timestamp option."
L.TIMESTAMP_FORMAT = "Timestamp format"
L.TIMESTAMP_FORMAT_TIP = "How the time looks in front of each message."
L.FORMAT_SUFFIX_STYLED = "(gray, with divider)"

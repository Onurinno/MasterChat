# Master ClearChat

A clean, see-through, colorful skin for the default World of Warcraft chat window.

Master ClearChat does not replace the chat. It restyles Blizzard's own chat frames, so links, channels, whisper tabs, Edit Mode and every other built-in chat feature keep working exactly as before. Every change can be turned on or off in the settings panel.

## Features

- **Modern tabs:** see-through tabs in three styles: Underline (a colored line under the selected tab, the default), Capsule (rounded glass) and Rounded box. Turn the option off to get the Blizzard tabs back.
- **Tab colors:** each chat type has its own color (General, Combat Log, Guild, Whispers, Trade, Party and raid, Loot, other windows), and every color can be changed in the settings. Right-click the + button to give a single tab its own color. With colors turned off, the tabs keep their look in one plain color.
- **Chat groups:** right-click the + button and choose Create chat group. Name the group and tick the windows that belong in it. Grouped windows become small colored dots inside one shared box. Click a dot to switch windows; the group and window name show over the top line of the chat for two seconds. A soft glow under a dot means new messages. General and Combat Log can't join, grouped tabs are moved one by one, and while the tabs don't fit in the tab row groups show normal tabs.
- **Select and copy in the chat:** hold the left mouse button on a message and drag. When you let go, the selected text is copied (without color codes); paste it with Ctrl+V. This uses the text selection Blizzard built into its chat frames.
- **Clickable web links:** web addresses in messages show as blue links. Click one to get it in a small box, ready for Ctrl+C.
- **Arrow keys:** while typing, Up brings back the messages and commands you sent before (also after /reload), Down goes forward again.
- **Keep recent messages:** the last 20, 50, 100, 150 or 200 lines of each chat window come back after a reload or the next login with the same character. Default 20.
- **Hide chat button:** an eye button under the corner buttons hides the whole chat; it then waits in the bottom left corner of the screen. Click it again to bring the chat back.
- **Jump-to-newest arrow:** only shows while you have scrolled up.
- **Tab opacity:** one slider sets how solid the tabs and the + button look. Tab names always stay readable.
- **Tabs fit their names:** a tab named "G" stays small, a tab named "Services" gets the room it needs. When the tabs would not all fit, they keep the game's equal widths.
- **Always visible tabs:** tabs no longer fade out when the mouse leaves the chat.
- **Hide the Combat Log tab:** the log keeps recording in the background, and the tab comes back when you turn the option off.
- **+ button:** sits after the last tab. Left-click opens the chat window menu with Create New Window. Right-click opens quick options, tab style and tab colors.
- **Modern background:** replaces the dark box and border behind the messages with a softly rounded background. Its opacity is adjustable, from fully hidden to dark.
- **No scroll bar:** the scroll bar on the right edge of the chat is hidden by default. Scrolling with the mouse wheel and the jump-to-newest arrow keep working. It can be turned back on in the settings.
- **Modern input box:** the box you type in becomes a rounded, see-through box whose border takes the color of the current chat type.
- **Compact buttons:** hides the button column on the left and moves the chat channels, chat menu and social buttons to the bottom right corner. They stay faded until you hover them. Opacity and position are adjustable.
- **Minimal icons:** the corner buttons lose their dark round backgrounds and show only their icons. The social button shows the number of online friends next to its icon.
- **Hide the social button:** removes the friends and quick join button completely.
- **Timestamps:** off by default. Pick a format in the settings, including a gray `01:41:37 |` style.
- **Controller (WoW Forever):** while you type, the game's own controller controls apply (LB / RB switch tabs and group dots, A sends, B closes). The Master ClearChat menu and the chat group window work with the D-pad, A and B. Two key bindings (hide or show the chat, Master ClearChat menu) are under Options, Key Bindings, AddOns. With Master Controller, every chat action is under Tools, Master ClearChat. In controller mode the game keeps the input box open after sending until B or Esc; set Options, Social, Chat Style to Classic to close it after every message.
- **Messages big on the screen (controller mode):** while the game's controller mode is on, incoming whispers and Battle.net whispers also show in large text in the middle of the screen (sender in class color, text in the chat color), fade out after a few seconds and stack up to four, newest on top. Party, raid and instance chat can be added in the settings (off by default); raid warnings are left out because the game already shows them big. Your own messages don't show. Time on screen, text size and the distance from the top are adjustable, and a Preview button shows sample messages.

- **Whisper letters (optional, off by default):** each whisper and Battle.net whisper conversation becomes a small envelope that drops in above the chat, one per person, with an unread count. Click it to open the conversation in a small window with its own reply box, click again to fold it back. Drag it anywhere (holding the button never opens it, only a click does), drop it on the chat to dock it as a tab at the end of the tab row, where the conversation opens in place of the chat. Right-click closes it for good. Letters are kept per character across reloads and logins. Where they arrive and their size are adjustable: in the shared edit mode of the Master add-ons when one is installed (separately for controller and mouse and keyboard mode), otherwise with the Move button in the settings or `/mcc letters`. Whispers still show in the chat as usual.

## Usage

- `/mcc` (or the long `/masterclearchat`) opens the settings. You can also find them under Options, AddOns, Master ClearChat. With another Master add-on installed (Master Controller, Master Bars, Master Skins...), the settings live in their shared Master Forever settings window instead, under a Master ClearChat heading; that window works with the controller too and `/mcc` opens it there.
- `/mcc hide` hides or shows the chat.
- `/mcc group` creates, edits or deletes chat groups.
- `/mcc menu` opens the quick menu (also usable with the controller).
- `/mcc letters` moves the spot where whisper letters arrive.
- `/mcc combatlog` hides or shows the Combat Log tab.
- `/mcc reset` restores the defaults.

The + button does not create the window by itself on purpose. If addon code starts the game's "new window" flow, the new window's channel lists are marked as written by an addon, and Blizzard's chat code can then fail on hidden names during combat in Midnight. Opening the game's own tab menu keeps the new window fully Blizzard-made. For the same reason a whisper letter dropped on the chat becomes Master ClearChat's own tab and not one of the game's whisper tabs: there is no way for addon code to open such a tab without marking it.

## Installation

1. Download the latest zip from the [Releases](https://github.com/Onurinno/MasterChat/releases) page.
2. Extract it into `World of Warcraft/_retail_/Interface/AddOns/`, so that the folder is named `MasterChat`.
3. Restart the game or type `/reload`. For WoW Forever, use its own folder: `World of Warcraft/_forever_/Interface/AddOns/`.

## Compatibility

- Works in the retail client (Midnight, patch 12.1.5 or later) and in WoW Forever (1.60). WoW Forever has no social button, so that option is not shown there.
- Master ClearChat turns itself off when **Chattynator** is enabled, because both addons move the same chat buttons. Use one of them.
- Other addons that also hide the Combat Log tab or move the chat buttons can conflict. Turn the matching option off in one of the two addons.

## The Master Forever family

Master ClearChat is part of the Master Forever family of add-ons for World of Warcraft: Forever. Every add-on works on its own; installed together they share one settings window (`/master`) and one edit mode for the screen layout, and the Forever add-ons also share one set of profiles (Master ClearChat keeps its own settings). Nothing requires anything else. Master ClearChat is the one member that also runs on the retail client.

- [Master Forever](https://www.curseforge.com/wow/addons/master-forever): the whole family in one download, with ready-made layouts for the whole screen.
- [Master Controller](https://www.curseforge.com/wow/addons/master-controller): controller-first action bars, button sets, rings and bindings.
- [Master Bars](https://www.curseforge.com/wow/addons/master-bars): action bars for mouse and keyboard, with stance, pet and menu bars.
- [Master Skins](https://www.curseforge.com/wow/addons/master-skins): XP bar, cast bar, damage meter, tooltip and button looks.
- [Master Class](https://www.curseforge.com/wow/addons/master-class): class toolkit for every class: buff and dispel radars, supplies, consumables and class rings.
- [Master Bags](https://www.curseforge.com/wow/addons/master-bags): one bag and bank window, sorted into categories.
- [Master Fishing](https://www.curseforge.com/wow/addons/master-fishing): a fishing mode with one-button casting.
- [Master Quick Loot](https://www.curseforge.com/wow/addons/master-quick-loot): fast looting, loot text and the roll window.
- **Master ClearChat** ([CurseForge](https://www.curseforge.com/wow/addons/master-clearchat)): this add-on.

With another Master add-on installed, Master ClearChat's settings move into the shared Master Forever settings window, and the whisper letters join the family's edit mode and layouts.

## Contributing

Bug reports and pull requests are welcome. Each feature lives in its own file (`Tabs.lua`, `CombatLog.lua`, `Background.lua`, `EditBox.lua`, `Buttons.lua`, `NewWindow.lua`, `Timestamps.lua`, `ScreenMessages.lua`, `Letters.lua`). New settings get their default value in `Core.lua` and their control in two places: `Settings.lua` (the game's settings panel) and `Family.lua` (the page in the Master add-ons' shared settings window, with its English and Turkish text in `FamilyLocales.lua`). Translations go into `Locales.lua`. The textures in `Media` are generated by `node tools/make-media.js`; the envelope art of the whisper letters (`Media/Letter*.tga`) is built by `python tools/make-letter-art.py` from the two source animations in `tools/art` (needs Pillow). `node tools/smoke.js` checks the Lua syntax, runs the whisper letter logic against a mock of the game, and loads the Master add-ons' real shared core to check the settings pages in their window; it needs the Master Controller repository checked out next to this one.

To publish a release, push a tag such as `v1.0.0` (a tag containing `beta` or `alpha` is marked as such). The release workflow packages the addon with the BigWigs packager, uploads it to CurseForge (project id in the TOC, `CF_API_TOKEN` repository secret) and attaches the zip to a GitHub release. The player-facing changelog is `CHANGELOG.md`; the CurseForge page text and logo are in `docs`. The logo was made with Higgsfield (Recraft V4.1, vector); `docs/logo.svg` is the source, `docs/logo.png` (400x400) and `Media/Logo.tga` (64x64, the icon in the in-game addon list) are drawn from it.

## Türkçe

Master ClearChat, oyunun varsayılan chat penceresini sadeleştiren, saydamlaştıran ve renklendiren bir eklentidir. Chat'i baştan yazmaz, Blizzard'ın kendi pencerelerini giydirir. Bu yüzden oyunun tüm chat özellikleri çalışmaya devam eder. Her özellik ayarlar panelinden açılıp kapatılabilir. Ayarlar için oyunda `/mcc` yazın.

## License

MIT. See [LICENSE](LICENSE).

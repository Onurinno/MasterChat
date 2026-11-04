# SadeChat

A clean, colorful skin for the default World of Warcraft chat window.

SadeChat does not replace the chat. It restyles Blizzard's own chat frames, so links, channels, whisper tabs, Edit Mode and every other built-in chat feature keep working exactly as before. Every change can be turned on or off in the settings panel.

*Sade* means "plain, uncluttered" in Turkish.

## Features

- **Colored tabs:** rounded, color-coded tabs. The selected tab is filled and the others are dimmed. General is blue, Combat Log is orange, Guild is green, whispers are purple.
- **Tabs fit their names:** a tab named "G" stays small, a tab named "Services" gets the room it needs. When the tabs would not all fit, they keep the game's equal widths.
- **Always visible tabs:** tabs no longer fade out when the mouse leaves the chat.
- **Hide the Combat Log tab:** the log keeps recording in the background, and the tab comes back when you turn the option off.
- **+ button:** sits after the last tab. Left-click opens the chat window menu with Create New Window. Right-click opens quick options, including hiding the Combat Log tab.
- **No background:** removes the dark box and border behind chat messages.
- **Modern input box:** the box you type in becomes a rounded, see-through box whose border takes the color of the current chat type.
- **Hide the social button:** removes the friends and quick join button next to the chat.
- **Compact buttons:** hides the button column on the left and moves the chat channels and chat menu buttons to the bottom right corner. They stay faded until you hover them. Opacity and position are adjustable.
- **Minimal icons:** the corner buttons lose their dark round backgrounds and show only their icons.
- **Timestamps:** off by default. Pick a format in the settings, including a gray `01:41:37 |` style.

## Usage

- `/sadechat` opens the settings. You can also find them under Options, AddOns, SadeChat.
- `/sadechat combatlog` hides or shows the Combat Log tab.
- `/sadechat reset` restores the defaults.

The + button does not create the window by itself on purpose. If addon code starts the game's "new window" flow, the new window's channel lists are marked as written by an addon, and Blizzard's chat code can then fail on hidden names during combat in Midnight. Opening the game's own tab menu keeps the new window fully Blizzard-made.

## Installation

1. Download the latest zip from the [Releases](https://github.com/Onurinno/SadeChat/releases) page.
2. Extract it into `World of Warcraft/_retail_/Interface/AddOns/`, so that the folder is named `SadeChat`.
3. Restart the game or type `/reload`.

## Compatibility

- Requires the retail client (Midnight, patch 12.1.5 or later).
- SadeChat turns itself off when **Chattynator** is enabled, because both addons move the same chat buttons. Use one of them.
- Other addons that also hide the Combat Log tab or move the chat buttons can conflict. Turn the matching option off in one of the two addons.

## Contributing

Bug reports and pull requests are welcome. Each feature lives in its own file (`Tabs.lua`, `CombatLog.lua`, `Background.lua`, `Buttons.lua`, `Timestamps.lua`). New settings get their default value in `Core.lua` and their control in `Settings.lua`. Translations go into `Locales.lua`.

To publish a release, push a tag such as `v0.1.0`. The release workflow packages the addon and attaches the zip to a GitHub release.

## Türkçe

SadeChat, oyunun varsayılan chat penceresini sadeleştiren ve renklendiren bir eklentidir. Chat'i baştan yazmaz, Blizzard'ın kendi pencerelerini giydirir. Bu yüzden oyunun tüm chat özellikleri çalışmaya devam eder. Her özellik ayarlar panelinden açılıp kapatılabilir. Ayarlar için oyunda `/sadechat` yazın.

## License

MIT. See [LICENSE](LICENSE).

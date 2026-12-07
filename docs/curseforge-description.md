<!--
CurseForge proje sayfası için metinler. Bu dosya oyuna giden pakete girmiyor (.pkgmeta: ignore docs).

Summary (CurseForge'daki kısa özet alanı):
A clean, see-through skin for the default chat: modern tabs, chat groups, copy, history and more.

Aşağıdaki her şey "Description" alanına yapıştırılacak (editörü Markdown'a çevirerek).
-->

# Master ClearChat

**A clean, see-through, colorful skin for the default World of Warcraft chat.**

Master ClearChat does not replace your chat. It restyles Blizzard's own chat windows, so links, channels, whisper tabs, Edit Mode and every other built-in chat feature keep working exactly as before. Every change can be turned on or off in the settings.

## Features

### Tabs
- **Modern tabs** in three styles: Underline, Capsule and Rounded box
- **Color-coded** by chat type (General, Guild, Whispers, Trade, Party and raid, Loot...). Every color can be changed, and any single tab can get its own color
- **Adjustable opacity** for tabs
- **Tabs fit their names**: short names stay small
- **Hide the Combat Log tab**; it keeps recording in the background
- **+ button** after the last tab for a new window and quick options

### Chat groups
- Put several windows into one **named group**, for example Trade, Services and LFG
- Grouped windows show as **small colored dots** in one shared box
- Click a dot to switch; the window name appears briefly over the top line of the chat
- A soft glow under a dot shows **new messages**

### Messages
- **Select text with the mouse to copy it**: hold the left button on a message and drag. When you let go, the text is copied without color codes. Paste with Ctrl+V
- **Clickable web links**: web addresses show as blue links; click one and it is ready to copy with Ctrl+C
- **Arrow keys**: Up brings back the messages and commands you sent before, also after a reload
- **Keep recent messages**: the last 20 to 200 lines of each window come back after a reload or the next login (per character)
- **Timestamps** in several formats, off by default

### Whisper letters (optional)
- Each whisper and Battle.net whisper conversation becomes a **small envelope** that drops in above the chat, one per person, with an unread count
- **Click** it to open the conversation in a small window with its own reply box; click again to fold it back
- **Drag** it anywhere, or **drop it on the chat** to dock it as a tab at the end of the tab row
- **Right-click** closes it for good. Letters are kept per character across reloads and logins
- A hand-painted envelope with a wax seal in the chat color (pink for whispers, teal for Battle.net); it tumbles in when it arrives and opens its flap with the conversation
- Off by default; turn it on in the settings. Whispers still show in the chat as usual

### Window
- **See-through background** with adjustable opacity
- **Modern input box** whose border takes the color of the current chat type
- **Hide chat button**: hide the whole chat with one click, bring it back with another
- **Compact corner buttons** with minimal icons that fade until you hover them
- Optional **hidden scroll bar** and a jump-to-newest arrow that only shows when you scrolled up

### Controller (WoW Forever)
- While you type, the game's own controller controls work as usual: **LB / RB** switch tabs and group dots, **A** sends, **B** closes
- The **Master ClearChat menu** and the **chat group window** work with the controller: D-pad to move, A to choose, B to close
- **Key bindings** under Options, Key Bindings, AddOns, Master ClearChat: hide or show the chat, open the Master ClearChat menu
- **Master Controller** users find every chat action under **Tools, Master ClearChat**: type in chat, reply, scroll up and down, jump to the newest message, hide the chat and the Master ClearChat menu
- Tip: in controller mode the game keeps the input box open after you send, until you press B or Esc. To close it after every message, set **Options, Social, Chat Style** to **Classic**
- **Messages big on the screen**: incoming whispers and Battle.net whispers also show in large text in the middle of the screen, sender in class color, and fade out after a few seconds. Party, raid and instance chat can be added in the settings. Time on screen, text size and position are adjustable, with a Preview button

## Usage
- `/mcc` or `/masterclearchat` opens the settings (also under Options, AddOns, Master ClearChat). With another Master add-on installed they live in the shared Master Forever settings window, which works with the controller too
- `/mcc hide` hides or shows the chat
- `/mcc group` creates, edits or deletes chat groups
- `/mcc menu` opens the quick menu
- `/mcc letters` moves the spot where whisper letters arrive
- `/mcc combatlog` hides or shows the Combat Log tab
- `/mcc reset` restores the defaults

## Compatibility
- **Retail (Midnight)** and **WoW Forever**
- Built to respect the game's protected UI: Master ClearChat never calls Blizzard's own window creation or tab ordering code, so it stays safe with Midnight's combat chat rules. In gamepad mode on WoW Forever it uses its own small panel instead of Blizzard menus.
- Turns itself off when **Chattynator** is enabled, because both addons move the same chat buttons.

## Feedback
Bug reports and ideas are welcome in the comments.

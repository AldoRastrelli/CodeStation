<p align="center">
  <img src="assets/codestation.jpg" alt="CodeStation" width="600"/>
</p>

---

A macOS terminal multiplexer built with **SwiftUI** and **SwiftTerm**.

## How to download

1. Go to the [Releases](../../releases) page
2. Find the latest release and click on it
3. Under **Assets**, download the `.dmg` file
4. Open the `.dmg` and drag **CodeStation.app** to your Applications folder
5. Open CodeStation and enjoy!

> **"CodeStation is damaged and can't be opened"?**
> macOS quarantines apps downloaded from the internet that aren't notarized by Apple. To fix it, run this in Terminal after dragging the app to Applications:
> ```sh
> xattr -cr /Applications/CodeStation.app
> ```
> Then open the app normally.

## How to update

CodeStation saves your setup automatically, so most updates keep everything in place. When you want to move to a newer build safely, or carry your setup to another Mac, use a settings backup:

1. In CodeStation, open **Accounts and Settings > Backup** and click **Export Settings Backup**. Save the `.json` file somewhere safe.
2. Download the new release `.dmg` from the [Releases](../../releases) page and drag **CodeStation.app** into your Applications folder, replacing the old one.
3. Open the new version, go to **Accounts and Settings > Backup**, and click **Import Settings Backup**. Pick the file you exported.

Your environments, terminals (and their layout), folders, accounts, custom prompt buttons, and notification preferences are all restored. Logins are not part of the backup; they stay in each account's Claude config folder.

> Importing replaces the current configuration and closes any open terminals, so export first if you want to keep what you have.

## Features

### Environments

Organize your work into separate **environments**, each with its own set of up to **8 terminal sessions** displayed in a grid layout. Switch between environments from the sidebar to keep different projects or workflows isolated.

### Accounts

Run different Claude accounts side by side, for example a work login and a personal one. Add an account in **Accounts and Settings > Accounts** and check **Show group**: the sidebar gets a group with the account's name, and every terminal created inside it starts `claude` with that login.

- Select a group or a folder before creating a folder or an environment and it lands there.
- To log in, click **Log in** next to the account: your browser opens, and you sign in with the Claude account that group should use. If the browser is already signed in to another Claude account, sign out of claude.ai there first. The row then shows who is logged in. Running `claude` in a terminal of the group and logging in there works too.
- Each account keeps its own Claude config folder (`~/.claude-<name>` by default), so it starts without your other account's settings, memory and history.
- Move folders and environments between accounts from their context menu, or drag an environment onto a group. An environment with a Claude session running stays put until you exit Claude; after the move, the next `claude` uses the new account.
- With a single account, **Show group** only decides whether the group header is visible.

Switching account without restarting the terminal needs zsh. In other shells a terminal keeps the account it started with.

### Themes

Pick one of 10 themes in **Accounts and Settings > Themes**: 5 light (Paper, Sand, Mint, Sky, Blossom) and 5 dark (Graphite, Midnight, Forest, Plum, Ember). The window, the sidebar, the top bar and the terminal headers all take the theme's colors.

- **Top bar and sidebar**: *Liquid glass* (see-through: what is behind the window shows through the theme color) or *Solid*. The opacity slider goes from 10% to 100%: at 100% it switches to *Solid*, below that to *Liquid glass*. Picking *Liquid glass* returns to the last opacity you used, 40% the first time. On macOS 26 and later the sidebar is the system's own glass, so what is behind it shows blurred.
- **Terminal background**: *Light*, *Dark*, *Use theme's*, or *Custom* with a color of your own.
- **Text color**: pick any color for the terminal text, or *Automatic* to go back to the one that fits the background.
- **Terminal font**: any fixed-width font installed on the Mac, plus three that ship with the app: Monaspace Neon, Comic Mono and Montserrat. Montserrat and Comic Sans are not fixed-width, so the terminal gives each letter the same cell and they show with uneven gaps.
- **Recent colors**: the last 5 colors you used. Click one to use it as background or as text color.

A preview under the options shows the result, and open terminals change as you pick.

Until you pick a theme, CodeStation follows the system's light or dark appearance.

### Custom Prompt Buttons

Create reusable command buttons that appear on every terminal header. Define a title, pick a color, and set the prompt text — then tap the button to instantly send that command to the terminal. Buttons are saved across sessions and shared across all terminals. Expand or collapse the buttons bar independently on each terminal.

https://github.com/user-attachments/assets/6b0bbe8e-02b4-4cd9-802a-24b416dab889

### Smart Notifications

Stay on top of your AI agents and long-running tasks. CodeStation notifies you when:

- A **command finishes** running — no need to keep watching the terminal
- A terminal is **waiting for input** — know immediately when your AI agent needs assistance

The sidebar badge for each environment turns **red** when a terminal transitions from *cooking* to *ready* or *waiting*, so you can spot activity at a glance even while working in a different environment. The badge clears automatically when you switch to that environment.

Configure notification sounds and toggle individual notification types from Accounts and Settings.

<p align="center">
  <image src="assets/notifications.png" width="500" >
</p>

### Drag & Drop

In grid layout (5+ terminals), drag terminals to rearrange them. Drop a terminal onto an empty slot to move it there, or onto another terminal to swap their positions.

https://github.com/user-attachments/assets/48ab2d6c-11be-490b-a160-c6658f9c317d

### Resizable Panels

Drag the dividers between terminals to resize them. **Double-click** any divider to snap all panels back to equal sizes:

- **Vertical dividers** — double-click to equalize column widths
- **Horizontal divider** (grid layout) — double-click to reset the 50/50 row split

### Search in a Terminal

Press **⌘ F** to find text in the focused terminal, including what has scrolled off screen. Every match is highlighted and the bar shows which one you are on. **Enter** or **⌘ G** goes to the next match, **⇧ Enter** or **⇧ ⌘ G** to the previous one, and **Esc** closes the search.

### Settings Backup

Export your entire configuration to a single file from **Accounts and Settings > Backup**, and import it later. A backup captures your environments, terminals (and their layout), folders, accounts, custom prompt buttons, and notification preferences. Use it to move between machines or to preserve your setup across reinstalls and updates.

### Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| ⌘ N | New terminal (new environment if current is full) |
| ⌘ E | New environment |
| ⌘ W | Close focused terminal |
| ⌘ 1–8 | Focus terminal by number |
| ⌘ F | Find text in the focused terminal |
| ⌘ G / ⇧ ⌘ G | Next / previous match |
| ⌘ + / − / 0 | Zoom in / out / reset |

## What's coming up?
- **Dragging files to the terminals**

## Buy me a coffee

[Cafecito App](https://cafecito.app/aldo)

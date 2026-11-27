# ❄️ SnowDesk

**Let it snow on your Mac.** Snow falls over your desktop and piles up on top of your real windows. Move a window and the snow tumbles down onto the windows below. Little snowmen pop up on your windows, and a tiny red tractor plows the snow along the bottom of the screen.

Free, open source, one small Swift file, built right on your Mac.

## What it does

- 🌨️ Snow falls over everything; clicks go straight through, so you can keep working
- 🪟 Snow piles up on top of your open windows and slides off the edges
- 💥 Drag or close a window and its snow falls onto whatever is underneath
- ⛄ Snowmen appear on your windows. Knock one off and it smashes into a pile of snow
- 🚜 A little tractor pushes the ground snow into a heap and dumps it at the edge of the screen
- 🏔️ Comes with a cozy winter cabin wallpaper

## Install (easiest: let Claude do it)

Copy this and paste it into **Claude** (the Claude desktop app with access to your computer, or Claude Code):

```
Install SnowDesk on my Mac from https://github.com/rysbkly/snowdesk : clone the repo and run "bash install.sh". If it says Apple's Command Line Tools are missing, wait for me to click Install, then run it again.
```

## Install (by hand, in Terminal)

Open **Terminal** (press ⌘ Space, type `Terminal`, press Enter) and paste:

```
git clone https://github.com/rysbkly/snowdesk.git ~/snowdesk && bash ~/snowdesk/install.sh
```

> First time? macOS may pop up a window asking to install the **Command Line Tools**. Click **Install**, wait for it to finish, then paste the line again.

When it's done, a **❄︎** appears in your menu bar (top right).

## The ❄︎ menu

| Item | What it does |
|---|---|
| Snow / Heavy snow | Turn the snowfall on or off, or make it a blizzard |
| Snowmen | Show snowmen on your windows |
| Snow tractor | The little plow at the bottom |
| Shake snow off windows | Everything on your windows falls at once |
| Knock snowmen down | Watch them fall and smash |
| Clear all snow | Start fresh |
| Set winter wallpaper | Sets the cozy cabin background |
| Quit SnowDesk | Stops the snow |

**Start it automatically:** System Settings → General → Login Items → **+** → pick `SnowDesk` from your Applications folder.

## Uninstall

```
bash ~/snowdesk/uninstall.sh
```

## FAQ

**Is it safe?** The whole app is one readable file (`main.swift`) and it's built on your own Mac. It only looks at where your windows are, never what's inside them, so it needs no permissions.

**Requirements:** macOS 12 or newer, on Apple Silicon or Intel.

---

Made by [@rys.founder](https://instagram.com/rys.founder) ✨ Follow for more AI builds.

# SnowDesk: notes for Claude

SnowDesk is a small macOS menu-bar app (one Swift file, `main.swift`) that draws snow over the desktop.

To install it for the user:
1. Run `bash install.sh` from the repo folder. It compiles the app with `xcrun swiftc`, installs it to `~/Applications/SnowDesk.app` and launches it.
2. If it says the Command Line Tools are missing, a macOS install window has popped up: tell the user to click **Install**, wait for it to finish, then run `bash install.sh` again.
3. When it finishes, tell the user to look for the ❄︎ icon in the menu bar (top right) and that "Set winter wallpaper" in that menu sets the cabin wallpaper.

To uninstall: `bash uninstall.sh`.
No special permissions are needed: the app only reads window positions, never window contents.

<img src="RedSky%20MyE911%20Icon.png" alt="RedSky MyE911" width="128">

# RedSky MyE911
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![language][language-bash-shield]

**macOS** scripts for use in **Jamf** that install and remove RedSky MyE911 alongside Cisco Jabber.

---

## Overview

| Script | Removes App & Processes | Removes LaunchDaemon & BPF Group | Creates LaunchDaemon & BPF Group | Writes User Preferences | Opens App | Needs Logged-in User |
|--------|-------------------------|----------------------------------|----------------------------------|-------------------------|-----------|----------------------|
| [Uninstall Redsky MyE911](Uninstall%20Redsky%20MyE911.zsh) | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ |
| [Install Redsky MyE911 Properties](Install%20Redsky%20MyE911%20Properties.zsh) | ❌ | ❌ | ❌ | ✅ | ❌ | ✅ |
| [postinstall](postinstall.sh) | ❌ | ❌ | ✅ | ❌ | ✅ | ❌ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Removes old versions of MyE911 before Cisco Jabber installs the new one
- Sets the RedSky API URL in the user's MyE911 preferences before first launch
- Uninstalls MyE911 on its own in the RedSky and Jabber uninstall policies
- Cleans up both the old LaunchAgent and the new LaunchDaemon
- Removes the `mye911_bpf` group the package creates
- Sets up LLDP access and opens MyE911 after the package installs (`postinstall.sh`)

---

## Where It Looks

**MyE911 app:**
```
/Applications/MyE911.app
```

**System-level paths:**
- `/Library/LaunchAgents/com.example.redskylaunch.plist` (old style)
- `/Library/LaunchDaemons/com.redsky.mye911.lldp.plist` (new style)
- `/Groups/mye911_bpf` (local directory group)
- `/dev/bpf*` (read by the LLDP feature)
- `/Applications/MyE911.app/Contents/Resources/scripts/com.redsky.mye911.lldp.plist` (copied by `postinstall.sh`)
- `/Applications/MyE911.app/Contents/Resources/scripts/mye911-lldp.sh` (run by `postinstall.sh`)

**User paths (logged-in user only):**
- `~/Library/Preferences/com.redsky.mye911.plist`

**Log file:**
```
~/Library/Logs/ORG/Uninstall Redsky MyE911 <date>.log
~/Library/Logs/ORG/Install Redsky MyE911 Properties <date>.log
```

---

## How It Works

1. **Uninstall Redsky MyE911**
   - Stops the `redsky-mye911` and `MyE911` processes
   - Deletes `MyE911.app`
   - Deletes the old LaunchAgent plist
   - Boots out the LaunchDaemon, then deletes its plist
   - Deletes the `mye911_bpf` group
   - Keeps going if anything is missing or fails, and always exits 0

2. **Install Redsky MyE911 Properties**
   - Skips cleanly if no one is logged in
   - Writes the `api` key to `com.redsky.mye911` as the logged-in user
   - Converts the plist to XML and sets it to `user:staff` with `0644`

3. **postinstall**
   - Runs from inside the RedSky package after it installs
   - Creates the `mye911_bpf` group if it's missing
   - Adds the console user (or the user passed as the first argument) to the group so the LLDP feature can read `/dev/bpf*`; skips this if no one is logged in
   - Copies the LaunchDaemon into `/Library/LaunchDaemons`, sets it to `root:wheel`, and runs `mye911-lldp.sh`
   - Opens MyE911 in the logged-in user's session

---

## Usage

Intended to be deployed as Jamf policies:

- Must be run as root
- Both scripts run **Before** in the Cisco Jabber policy that installs the RedSky package
- Uninstall Redsky MyE911 also runs in the RedSky and Jabber uninstall policies
- Install Redsky MyE911 Properties requires a logged-in user (exits 0 without one)
- `postinstall.sh` isn't deployed separately; it runs automatically from the RedSky package

**Parameters:**

| Parameter | Variable | Description | Default |
|-----------|----------|-------------|---------|
| 4 | `api_url` | RedSky API URL written to the user's MyE911 preferences (Install Redsky MyE911 Properties) | `https://anywhere.e911cloud.com` |

---

## Notes for Developers

- `postinstall.sh` ships inside the RedSky package and isn't ours to edit; it's kept in the repo for reference
- The uninstall leaves the user's `com.redsky.mye911.plist` alone on purpose; Jamf runs Before scripts alphabetically, so Uninstall would wipe the prefs Install just wrote
- The `mye911_bpf` group is removed on uninstall and recreated by `postinstall.sh` on reinstall
- The old LaunchAgent is deleted but not booted out of the user's session; killing the process covers it
- The API URL is written with `sudo -u` so it goes through the user's preferences instead of root's

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[language-bash-shield]: https://img.shields.io/badge/language-bash-green

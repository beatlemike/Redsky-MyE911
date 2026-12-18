#!/bin/zsh --no-rcs

####################################################################################################
#
# Uninstall Redsky MyE911
#
####################################################################################################
#
# Description
#
#   Removes RedSky MyE911 by stopping its processes, deleting the app, and removing the old
#   LaunchAgent and new LaunchDaemon. Runs before the Cisco Jabber install to clear old versions,
#   and on its own in the RedSky and Jabber uninstall policies.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# RedSky
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

process_names=("redsky-mye911" "MyE911")                                    # Old and new process names
app_path="/Applications/MyE911.app"                                         # The app itself
launch_agent="/Library/LaunchAgents/com.example.redskylaunch.plist"             # Old style LaunchAgent
launch_daemon="/Library/LaunchDaemons/com.redsky.mye911.lldp.plist"         # New style LaunchDaemon
bpf_group="mye911_bpf"                                                      # Group for /dev/bpf* access

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Uninstall Redsky MyE911 $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Uninstall Redsky MyE911 Complete" "banner"
	else
		logMe " ❌ Uninstall Redsky MyE911 Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# RedSky Removal
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Stops every RedSky process that's running
stopProcesses() {
	for proc in "${process_names[@]}"; do
		if /usr/bin/killall "$proc" >/dev/null 2>&1; then
			logSuccess "Stopped process: $proc"
		else
			logMe "Process not running: $proc"
		fi
	done
}

# Deletes a file or folder if it's there (keeps going if it fails)
removeItem() {
	local item="$1"

	if [[ ! -e "$item" ]]; then
		logMe "Not found: $item"
		return
	fi

	if /bin/rm -rf "$item"; then
		logSuccess "Removed: $item"
	else
		logError "Failed to remove (continuing): $item"
	fi
}

# Boots the LaunchDaemon out of launchd, then deletes its plist
removeLaunchDaemon() {
	if [[ ! -f "$launch_daemon" ]]; then
		logMe "Not found: $launch_daemon"
		return
	fi

	if /bin/launchctl bootout system "$launch_daemon" >/dev/null 2>&1; then
		logSuccess "Booted out LaunchDaemon"
	else
		logMe "LaunchDaemon not loaded (continuing)"
	fi

	removeItem "$launch_daemon"
}

# Deletes the group postinstall made for /dev/bpf* access
removeBpfGroup() {
	if ! /usr/bin/dscl . -read "/Groups/$bpf_group" >/dev/null 2>&1; then
		logMe "Group not found: $bpf_group"
		return
	fi

	if /usr/sbin/dseditgroup -q -o delete "$bpf_group"; then
		logSuccess "Removed group: $bpf_group"
	else
		logError "Failed to remove group (continuing): $bpf_group"
	fi
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Uninstall Redsky MyE911" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Stop Processes
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Stop RedSky Processes" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

stopProcesses
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove App
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove MyE911 App" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeItem "$app_path"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove LaunchAgent
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove Old LaunchAgent" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeItem "$launch_agent"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove LaunchDaemon
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove LaunchDaemon" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeLaunchDaemon
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove BPF Group
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove BPF Group" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeBpfGroup

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0

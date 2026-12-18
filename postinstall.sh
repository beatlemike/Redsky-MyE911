#!/bin/bash

# script to setup access to /dev/bpf* files needed by MyE911 LLDP feature.

GROUP_NAME=mye911_bpf
PLIST_FILE=com.redsky.mye911.lldp.plist
LLDP_SCRIPT=mye911-lldp.sh
BPF_USER=

# Use arg if given, else current console user
if [ $# -ge 1 ]; then
    BPF_USER="$1"
else
    BPF_USER=$(/usr/bin/stat -f%Su /dev/console 2>/dev/null)
fi

cd `dirname $0`

dscl . -read /Groups/$GROUP_NAME > /dev/null 2>&1 || dseditgroup -q -o create $GROUP_NAME

if [ -n "$BPF_USER" ] && [ "$BPF_USER" != "root" ]; then
    dseditgroup -q -o edit -a "$BPF_USER" -t user $GROUP_NAME
else
    echo "No non-root logged-in user detected; skipping group membership step."
fi

# setup launch daemon
cp -p /Applications/MyE911.app/Contents/Resources/scripts/$PLIST_FILE /Library/LaunchDaemons
chown root:wheel /Library/LaunchDaemons/$PLIST_FILE
/Applications/MyE911.app/Contents/Resources/scripts/$LLDP_SCRIPT

# launch the app in the current GUI session (Self Service case)
CONSOLE_UID="$(/usr/bin/stat -f %u /dev/console)"
/bin/launchctl asuser "$CONSOLE_UID" /usr/bin/open -na "/Applications/MyE911.app"
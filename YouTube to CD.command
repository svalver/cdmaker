#!/bin/bash
# Double-click this file in Finder: it asks for a YouTube playlist link and
# downloads all tracks as MP3 into ~/Downloads/<playlist name>/.
cd "$(dirname "$0")"

URL=$(osascript -e 'text returned of (display dialog "Paste the YouTube playlist link:" default answer "" with title "YouTube to CD" buttons {"Cancel", "Download"} default button "Download")' 2>/dev/null) || exit 0
[ -z "$URL" ] && exit 0

/bin/bash ./yt2cd.sh "$URL"
status=$?
if [ $status -eq 0 ]; then
  osascript -e 'display notification "MP3s are ready in your Downloads folder." with title "YouTube to CD"'
fi
echo
read -n 1 -s -r -p "Press any key to close this window…"

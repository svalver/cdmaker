#!/bin/bash
# Double-click this file in Finder: it asks for a YouTube playlist link and
# downloads all tracks as MP3 into ~/Downloads/<playlist name>/.
cd "$(dirname "$0")"

URL=$(osascript -e 'text returned of (display dialog "Paste the YouTube playlist link:" default answer "" with title "YouTube to CD" buttons {"Cancel", "Download"} default button "Download")' 2>/dev/null) || exit 0
[ -z "$URL" ] && exit 0

/bin/bash ./yt2cd.sh "$URL"
status=$?

# Some tracks need a YouTube login (age-restricted, or YouTube asked to sign in):
# offer to retry them using the login saved in the user's web browser.
if [ $status -eq 3 ]; then
  BROWSER=$(osascript -e 'button returned of (display dialog "Some tracks need a YouTube login (for example age-restricted videos).\n\nRetry them using the YouTube login of your web browser? You must be logged in to youtube.com there." with title "YouTube to CD" buttons {"No", "Chrome", "Safari"} default button "Safari")' 2>/dev/null)
  case "$BROWSER" in
    Safari|Chrome)
      b=$(echo "$BROWSER" | tr 'A-Z' 'a-z')
      echo; echo "→ Retrying with your $BROWSER login…"
      /bin/bash ./yt2cd.sh -c "$b" "$URL"
      status=$? ;;
  esac
fi

if [ $status -eq 0 ]; then
  osascript -e 'display notification "MP3s are ready in your Downloads folder." with title "YouTube to CD"'
fi
echo
read -n 1 -s -r -p "Press any key to close this window…"

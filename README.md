# cdmaker

**YouTube playlist → MP3s for a music CD**

Downloads every track of a YouTube playlist as MP3 into `~/Downloads/<playlist name>/`, numbered in playlist order (`01 - Title.mp3`, …). No YouTube Premium or account needed.

## Install (one time, on the Mac with the CD burner)

1. AirDrop `YouTube-to-CD.zip` to the Mac. It lands in **Downloads**.
2. Double-click the zip. A folder named **YouTube to CD** appears. Move it wherever you like (e.g. Documents).
3. macOS blocks scripts received by AirDrop. To unblock them once, open **Terminal** (Spotlight: ⌘-Space, type "Terminal") and type the following, with a space at the end:

   ```bash
   xattr -dr com.apple.quarantine 
   ```

   Then drag the **YouTube to CD** folder onto the Terminal window and press Return.

   *(Alternative without Terminal: double-click `YouTube to CD.command`, click **Done** on the warning, then open System Settings → Privacy & Security, scroll down and click **Open Anyway**. Do this for each script it complains about.)*

That's it. The first run takes a few extra minutes while it downloads its tools (needs internet).

## Use

**Double-click** `YouTube to CD.command`, paste the playlist link, done.

Or from Terminal:

```bash
./yt2cd.sh "https://www.youtube.com/playlist?list=XXXXXXXX"
```

Options: `-o <folder>` to choose another output folder, `-n 15` to take only the first 15 tracks.

## Works on a fresh Mac

Nothing to install first. The first run downloads standalone copies of `yt-dlp`, `ffmpeg`/`ffprobe` and `deno` (≈250 MB) into `~/Library/Application Support/yt2cd/bin`; no Homebrew or admin password needed. If those tools are already installed (e.g. via Homebrew) they are used instead. Works on Apple Silicon and Intel, with macOS's built-in bash.
## Burning the CD

At the end the script prints the total length and warns if it is over 80 minutes (the limit of one audio CD). To burn:

1. Open the **Music** app → File → New → **Playlist**, and give it a name.
2. Drag all the MP3s from the folder into the playlist. Sort it by name so the 01, 02… order is kept.
3. Insert a blank CD-R, then File → **Burn Playlist to Disc** → choose **Audio CD** → **Burn**.

Use CD-R discs, not CD-RW: some car and home stereos can't play CD-RW.

Re-running on the same playlist only downloads new tracks. Private, deleted or region-blocked videos are skipped.

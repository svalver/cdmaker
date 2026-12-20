# cdmaker

**YouTube playlist → MP3s for a music CD**

Downloads every track of a YouTube playlist as MP3 into `~/Downloads/<playlist name>/`, numbered in playlist order (`01 - Title.mp3`, …). No YouTube Premium or account needed.

## Install (one time, on the Mac with the CD burner)

Open **Terminal** (Spotlight: ⌘-Space, type "Terminal"), paste this line and press Return:

```bash
cd ~/Documents && curl -fsSL https://github.com/svalver/cdmaker/archive/refs/heads/main.tar.gz | tar -xz && rm -rf "YouTube to CD" && mv cdmaker-main "YouTube to CD" && open "YouTube to CD"
```

A **YouTube to CD** folder opens in Documents, ready to use. Nothing needs unblocking. To update to the latest version later, run the same line again. Your downloaded music in Downloads is not touched.

The first run takes a few extra minutes while it downloads its tools (needs internet).

<details>
<summary>Other way: download the ZIP from GitHub</summary>

On the GitHub page click **Code → Download ZIP** and double-click the zip in Downloads. macOS blocks scripts downloaded with a browser, so unblock them once. In Terminal, type `xattr -dr com.apple.quarantine ` (with a space at the end), drag the unzipped folder onto the window and press Return. Or double-click `YouTube to CD.command`, click **Done** on the warning, then open System Settings → Privacy & Security and click **Open Anyway**.
</details>

## Use

**Double-click** `YouTube to CD.command`, paste the playlist link, done.

Or from Terminal:

```bash
./yt2cd.sh "https://www.youtube.com/playlist?list=XXXXXXXX"
```

Options:
- `-o <folder>`: save to another folder
- `-n 15`: take only the first 15 tracks
- `-c safari` (or `chrome`, `firefox`, `edge`, `brave`): use your browser's YouTube login (see below)

## Works on a fresh Mac

Nothing to install first. The first run downloads standalone copies of `yt-dlp`, `ffmpeg`/`ffprobe` and `deno` (≈250 MB) into `~/Library/Application Support/yt2cd/bin`; no Homebrew or admin password needed. If those tools are already installed (e.g. via Homebrew) they are used instead. Works on Apple Silicon and Intel, with macOS's built-in bash.
## Burning the CD

At the end the script prints the total length and warns if it is over 80 minutes (the limit of one audio CD). Use either app below.

### With Burn (free app by Kiwi Fruitware)

1. Open **Burn** and choose the **Audio** tab. Don't use Data: Audio makes a normal music CD that plays in any CD player or car stereo, and Burn converts the MP3s by itself.
2. Drag the MP3s from the download folder into the window. Check that the list is in name order (01, 02, 03…) so the CD follows the playlist.
3. Check that the total time shown is under 80 minutes. If it's over, remove some tracks.
4. Insert a blank CD-R, click **Burn**, and choose a slow speed if Burn asks.

The **MP3** disc option fits many hours of music, but only plays in players that support MP3 CDs. If macOS blocks Burn the first time you open it, go to System Settings → Privacy & Security and click **Open Anyway**.

### With the Music app

1. Open the **Music** app → File → New → **Playlist**, and give it a name.
2. Drag all the MP3s from the folder into the playlist. Sort it by name so the 01, 02… order is kept.
3. Insert a blank CD-R, then File → **Burn Playlist to Disc** → choose **Audio CD** → **Burn**.

Use CD-R discs, not CD-RW: some car and home stereos can't play CD-RW.

## When some tracks fail

At the end the script lists each track that could not be downloaded, with the reason. The list is also saved as `failed-tracks.txt` in the music folder. Re-running on the same playlist only retries the missing tracks.

| Reason shown | What to do |
|---|---|
| private video / deleted or no longer available / blocked in your country / channel members only | Nothing can be done. Skip it or find another upload of the song. |
| age-restricted, or YouTube asked to sign in | Retry with your browser's YouTube login (below). |
| network/temporary error | Just run it again. |

**Retry with your browser login.** The double-click launcher offers this automatically when it would help. Choose Safari or Chrome. From Terminal: `./yt2cd.sh -c safari "<link>"`. You need to be logged in to youtube.com in that browser. A free account is enough.
- **Safari:** macOS only lets Terminal read Safari's login if Terminal has Full Disk Access: System Settings → Privacy & Security → Full Disk Access → turn on **Terminal**.
- **Chrome:** macOS asks once for your Mac password to unlock Chrome's saved logins ("Chrome Safe Storage"). Click **Always Allow**.

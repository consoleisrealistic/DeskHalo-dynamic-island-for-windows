<div align="center">

<img src="assets/icon.png" width="128" alt="DeskHalo icon">

# DeskHalo

**The Dynamic Island for Windows.**
Music, AI answers, a pet, search, notifications, timers, clipboard and live stats, right at the top of your screen. Free, in 58 languages.

[![Latest release](https://img.shields.io/github/v/release/consoleisrealistic/DeskHalo-dynamic-island-for-windows?label=release&color=6c63ff)](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest)
[![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078d4?logo=windows&logoColor=white)](#system-requirements)
[![License: Freeware](https://img.shields.io/badge/license-freeware-ec48be)](LICENSE)

[**Download**](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest/download/IslandSetup.exe) &nbsp;·&nbsp; [**Microsoft Store**](https://apps.microsoft.com/detail/9N1NRZLGGZ8M) &nbsp;·&nbsp; [**Watch the demo**](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest/download/Island-demo.mp4) &nbsp;·&nbsp; [**Website**](https://deskhalo.online) &nbsp;·&nbsp; [**Release notes**](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases)

<a href="https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest/download/Island-demo.mp4"><img src="assets/demo.gif" width="760" alt="DeskHalo demo: hovering over the island opens the now playing view"></a>

<sub>Click the preview to watch the full two-minute demo.</sub>

</div>

---

## What's new in 1.7.2

- Uses far less memory: in our tests about 170 MB went down to 30 to 45 MB while the island is closed. Nothing was removed
- Lighter on the processor: the bars and the glow next to your music no longer keep the rest of the app busy, and scores are only fetched often while you follow a match
- New Year: the last minute of the year counts down in the island, then a greeting waits until you close it. It comes every year and is gone after 2 January. You can turn it off in Settings
- Fixed: AI agents had to wait for DeskHalo to load at every step
- Fixed: phone pairing could be guessed. Codes now have six digits, and after five wrong tries pairing waits
- Fixed: Nearby share could stop working after a faulty message from another device
- Fixed: notifications now start by themselves when you allow them later in Windows, without a restart
- Simplified Chinese is almost complete and reads properly now: more than 3,000 texts translated and checked by lingfengyannnnn
- Fixed: 21 texts stayed in English in every language. Thanks to lingfengyannnnn for finding them
- Saved logos, covers and the crash log no longer grow without a limit

---

## What's new in 1.7.1

- Fixed: Windows could write to the disk all the time while DeskHalo was running, on some PCs 20 to 50 MB every second. DeskHalo now reads your notifications only when one comes or goes. Thanks to aherrea for the detailed report
- The first start after an install or an update is much quicker, because every page comes ready made
- The welcome window no longer stutters while Settings loads in the background
- Fixed: DeskHalo did not close when Windows or an installer asked it to
- Fixed: Alt + F4 made the island disappear while DeskHalo kept running. Now it only folds the island
- New: report an answer. Tell us when an answer in Ask is wrong or harmful, with the flag under it or in Settings, Ask & Translate
- Smaller and tidier: code that DeskHalo no longer used is gone
- DeskHalo has a new address on GitHub. Your updates keep working

---

## What's new in 1.7.0

The biggest update so far. Everything in it, one by one:

### New

- **A pet of your own**: pick a cat, dog, panda or hamster, choose its colour and name, and hear its voice. It gets hungry, tired and bored in real time and grows up as you care for it. Feed it, stroke it, play, put it to bed, dress it, and drag it out onto your desktop
- **Lyric video**: pick a few lines of a song and save them as a vertical video for stories and reels, in five looks, with the sound of the song
- **Lyrics on the wallpaper**: while a song plays, its lyrics move behind your desktop icons in the colours of the cover. Four looks, and your own wallpaper comes back when the music stops
- **Song finder**: press Ctrl + Alt + N and DeskHalo names the song playing in a video, a reel or the room, with its cover and buttons for Spotify and YouTube. It checks the words against real lyrics and says so when it is only a guess. Uses your free Gemini key, and a free AudioTag key makes it compare the sound too
- **Tell DeskHalo**: one line, several jobs. "Chrome and VS Code side by side, play lo-fi, 25 min focus" opens, arranges, plays and starts. Type it in Search, or press Ctrl + Alt + J and say it, in English or Hinglish
- **Circle and ask**: press Ctrl + Alt + O and draw around anything on the screen. DeskHalo says what it is, translates it, explains an error or solves it, and you can keep asking
- **Voice typing in about 160 languages**: press Ctrl + Alt + D in any app, speak, press it again. Choose what you speak and what it writes, from the same language to a translation into any other. Voice notes follow it too
- **Search**: one box for apps, files, notes, clipboard, tasks, settings, emoji and sums. Ctrl + Alt + K opens it from anywhere
- **Windows**: Ctrl + Alt + W shows live pictures of every open window. Switch, close, or put them in halves, thirds and quarters, also from the keyboard
- **Authenticator**: 2FA codes like Google Authenticator. Add accounts by scanning the QR code on your screen, a picture, a setup key or a Google Authenticator export. Encrypted by Windows, opened with Windows Hello, with encrypted backups
- **Sign-in codes**: an OTP in a notification shows in big digits with a Copy button, and stays out of the clipboard history
- **Teleprompter**: your script scrolls right under the webcam, hidden from screen sharing. Keep many scripts, set a speed or a length, use Space and the arrow keys, or let the text follow your voice, offline and in any language. Ctrl + Alt + P starts and pauses it
- **Screenshots on a line**: a new screenshot drops out of the island and is pegged onto a cotton line next to your last ones. Copy, edit, show or delete one right there, or drag it into a chat
- **Second bubble**: when two things are going on, like music and a timer, the second one gets its own small bubble next to the pill. Click it to swap
- **Mini player**: a bar, a cover, or a tall card with lyrics and the next songs. It floats over every window, drag it anywhere
- **Playing next**: see the coming Spotify songs in full-screen music and in the mini player, jump to one or move it to the top. Needs Spotify Premium and your own free client ID, with every step explained
- **Music lock**: Ctrl + Alt + L shows the cover, clock and lyrics, and the first key press locks Windows
- **Song on the Windows lock screen**: the lock screen picture can become the song that plays, and your own picture comes back after
- **Full art**: a new full-screen music look. The cover fills the screen, with lyrics or the next songs beside it, and folds into a small card. Songs dissolve into each other
- **Six new full-screen lyric styles**: Karaoke, Typewriter, Vinyl, Neon, Cinema and Credits
- **Album art theme**: the island takes its colours from the cover of the song
- **Text shortcuts**: type ;addr and your full address takes its place, in any app. Off until you turn it on
- **Calls**: while you are on a call, the pill shows the app and the time. Point at it to mute the microphone or jump to the call
- **Flights**: follow a flight in Live and see how far it is and when it lands
- **News in Live**: what people in your country are searching for right now, plus top stories, world, tech, business, sport and movies
- Real team logos in scores, cricket included. Coins, companies, indices and currencies have their logos and flags too
- **Birthdays**: reminders on the day and before, with a wish ready in English, Hinglish or Hindi
- **Welcome back**: return to the PC after a while and one card sums up missed calls, notifications, downloads and more
- **Weekly recap**: screen time, top apps, music and focus on one page, with a picture to save or share
- **Bluetooth**: see your paired devices and their battery, connect or disconnect headphones and speakers
- **OBS Studio**: recording time in the pill, with pause and stop
- Prayer times, worked out on your PC, on the Calendar page and as a pop-up
- **Calendars by link**: add any .ics or webcal calendar without signing in. The Calendar page shows each day's plan
- Breaks for your eyes and back that wait during calls and restart after time away, and your own reminders by time or rhythm
- **DeskHalo in 58 languages**: pick one in Settings › General, in the first-run window or in Setup, and texts, dates and day names change right away. It starts in the language of your Windows, and what is not translated yet stays in English
- **Donate**: a new page in Settings with a QR code and address for Bitcoin, Ethereum, USDT, Solana and Litecoin

### Improved

- **New Setup window**: one clean page with the app, a preview, your options and a single Install button that turns into the progress bar and then Open
- Setup follows light and dark mode, stays sharp at every display scale and speaks the same 58 languages
- Setup closes a running DeskHalo by itself, and updating keeps your start-up and shortcut choices
- **Desktop widgets**: ten new ones (world clocks, photo, visualizer, coming up, focus timer, live score, GitHub, quick launch, water, daily line) and more than sixty new looks, each in ten colours
- **Desktop widgets in Settings**: a live preview of every look, and an All button that shows every widget together
- **Apps, redesigned**: a clean grid with the apps you really use, Microsoft Store apps included. Filter by kind, see what is running, switch to a list, and right-click an app to pin or hide it
- **Tasks, redesigned**: Today, Upcoming with a strip of the next seven days, All, and your own lists with icons and colours. Late tasks move to today with one click
- **Water, redesigned**: glasses that fill and the last seven days
- **Live, redesigned in your theme's colours**: a scoreboard that reacts to goals, price graphs you can point at, flights on an arc and a radar for nearby PCs
- GitHub, redesigned, with a contribution graph in your theme's colours
- System and Stats are one page now, with bigger graphs. Readings your PC does not have are left out
- **Pop-ups, redesigned**: solid icons, readable app names, two lines for longer messages, and a small ring that counts down and closes the pop-up
- **Copied text has a new slim pop-up**: the app it came from, the text on one line and how many copies are kept
- Notifications are grouped by app
- **A calmer look across every page**: easier to read text, one set of colours and corners
- **Tab bar**: every page stays in the bar as before. Or turn on the All pages button and choose what sits in the bar, in the grid, or in both
- **Glow at the full speed of your screen**: 60, 144 or 240 Hz, drawn on the graphics side of Windows, so a busy app no longer makes it stutter
- **Flared and Wide flare notch**: larger, rounder curves in the right colour on every theme, and the glow follows them
- Every lyric style now colours words with a soft edge
- **A new greeting when DeskHalo starts**: a small sky that matches the hour, with the sun rising, setting, or a moon and stars
- **Settings is faster**: pages open at once, scrolling follows the wheel smoothly and the window needs about half the drawing work
- **New switches**: the knob stretches like a drop on its way and pulls the green with it
- **Save buttons**: every box for a key or a code now has one beside it, with a tick once it is saved
- Island sounds are off from the start on a new install. Turn them on in Settings, UI sounds
- The sounds when the island opens and closes have their own switch
- **No more freezes**: everything DeskHalo reads or saves now happens in the background, so a slow or sleeping drive, a cloud folder or a virus scan no longer holds up the window

### Fixed

- DeskHalo could stop responding while Settings was open, while hotspot status was read and while app icons were loading
- On some PCs DeskHalo never finished starting and stayed invisible
- DeskHalo no longer makes Antigravity ask for permission before every tool
- A damaged settings or data file no longer stops DeskHalo from starting. It uses what is still readable
- Shelves are kept after a restart
- 12-hour and 24-hour time is now the same everywhere, in desktop clocks, weather, reminders, notifications, meetings and Screen Time
- The Calendar showed the day and week of the year one too high, and the Controls desktop widget was cut off at the bottom
- Song titles, messages, notes and tasks are always shown exactly as they are

Earlier versions: [release notes](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases).

## Contents

- [What's new in 1.7.2](#whats-new-in-172)
- [What's new in 1.7.1](#whats-new-in-171)
- [What's new in 1.7.0](#whats-new-in-170)
- [Shortcuts](#shortcuts)
- [Features](#features)
- [Screenshots](#screenshots)
- [System requirements](#system-requirements)
- [Install](#install)
- [Update](#update)
- [Uninstall](#uninstall)
- [Troubleshooting](#troubleshooting)
- [Privacy](#privacy)
- [License](#license)
- [Credits](#credits)

## Features

| | |
| --- | --- |
| **Pet** | A cat, dog, panda or hamster that gets hungry, plays, sleeps and grows up, in the island or on your desktop. |
| **Search** | One box for apps, files, notes, clipboard, tasks, settings, emoji and sums. |
| **Tell DeskHalo** | One line with several jobs, typed or spoken, in English or Hinglish. |
| **Song finder** | Names the song playing on your PC or in the room, checked against real lyrics. |
| **Circle and ask** | Draw around anything on the screen to explain, translate or solve it. |
| **Voice typing** | Speak in any app, in about 160 languages, and write in the same or another one. |
| **Lyric videos and wallpaper lyrics** | Save a few lines as a vertical video with the sound of the song, or let lyrics move behind your desktop icons. |
| **Windows** | Live pictures of every open window. Switch, close, or put them in halves, thirds and quarters. |
| **Authenticator** | 2FA codes from a QR code or a setup key, encrypted by Windows and opened with Windows Hello. |
| **Teleprompter** | A script under the webcam, hidden from screen sharing, that can follow your voice. |
| **Mini player and playing next** | A floating player, and the coming Spotify songs (needs Spotify Premium and your own free client ID). |
| **Welcome back and weekly recap** | What you missed while you were away, and your week on one page. |
| **Birthdays, flights, news, prayer times** | Reminders with a wish ready, flights to follow, what your country is searching for, and prayer times worked out on your PC. |
| **Now playing** | Album art, a live visualiser, playback controls and time-synced lyrics for Spotify and any app that uses Windows media controls. Optional Hinglish lyrics for Punjabi, Hindi and Haryanvi songs. |
| **Ask** | Ask Gemini anything from the island, with optional web results. Bring your own free key from Google AI Studio; DeskHalo picks a working model and falls back to another one when a limit is reached. |
| **Translate** | Translate between 160 languages, with auto-detect. |
| **Copy text from the screen** | Press **Ctrl + Alt + T**, drag over anything and the text is copied. Uses offline Windows OCR, or Gemini if you turn on smart OCR. |
| **Quick maths and currency** | Type sums, percentages or "500 usd to inr" and get the answer instantly. Understands k, lakh and crore. |
| **AI Agents** | Watch Claude Code, Codex, Cursor, Gemini CLI and other coding agents work, see what they change and approve their permission requests right from the island. |
| **Tasks, water and speed test** | Tasks with your own lists, water and breaks, an internet speed test and screenshots with a built-in editor. |
| **Ambient mode** | **Ctrl + Alt + F** turns the screen into full-screen lyrics with 19 styles, 3D album art and an animated edge light. |
| **Stays off your tabs** | Choose what happens when the island covers browser tabs: shrink to a slim line, move to a corner, keep a strip free at the top, or turn see-through when you reach for a tab. |
| **Hover to open** | The pill expands into a control centre when you glide over it and tucks away when you leave. |
| **Smart pop-ups** | Volume, brightness, track changes, USB devices, battery and network events slide in and out. |
| **Notifications** | Messages from your apps are mirrored into the island, with a feed of recent ones. |
| **Clipboard history** | Every copy is confirmed and kept. Pin what matters, search the rest. |
| **Focus timers** | Pomodoro-style focus and break timers that stay visible in the pill, with a chime when time is up. |
| **Quick notes and reminders** | Jot things down, set one-off or repeating reminders. |
| **Performance** | CPU, memory, GPU, network, drives, battery and top processes at a glance. |
| **Sound and brightness** | Switch output and input devices, set volume and screen brightness. |
| **App launcher** | Search and launch every installed app. |
| **Weather and calendar** | Current conditions, hourly and five-day forecast, and your month. |
| **Meeting Quick Join** | Upcoming Google Calendar meetings with one-click join for Meet, Zoom and Teams. |
| **Gaming mode** | Shrinks into a tiny HUD with FPS, CPU, GPU, temperature, RAM and ping. FPS is counted with Windows' own event tracing; nothing is injected into games. |
| **Glow** | An animated edge light that reacts to music. Wave, breathe, steady or colour cycle, in your colours. |
| **Lightweight** | About 0.2% CPU and 80 MB of RAM while idle on a typical laptop. |
| **Built-in updates** | Checks for new versions and installs them safely, or leaves it to the Store or WinGet when that is how you installed. |
| **Desktop widgets** | More than 100 widget looks for your desktop: clocks, world clocks, weather, music, system, calendar, screen time, battery, drives, network, sticky notes, tasks, tickers, countdowns, progress and moon phases. Pin any island page to the desktop too. |
| **Idle bar** | Choose what the closed island shows on the left, centre and right: clock, date, weather, battery, CPU, RAM, network, ping, FPS, tasks, music, timer, GitHub streak, AI limits or rotating info, always or only on hover. |
| **Eye characters** | Ten characters whose eyes follow your pointer and blink. |
| **Themes and styles** | 29 themes with a live preview gallery, one that follows the album art, solid and glass looks, notch and pill shapes, and glow light styles like Comet, Twin comets, Breathe and Music. |
| **Place it anywhere** | Top, bottom, left or right edge, or drag it anywhere. On the sides it shrinks into a small circle when idle. |
| **Your Home, your tabs** | Build Home from widgets, app shortcuts, now playing, quick controls and volume, and reorder the island's tabs. |
| **Phone link** | Scan a QR code and your phone becomes a remote: send files both ways, control media, volume, brightness, windows and per-app volume, push text to the phone and set a music sleep timer. It stays on your Wi-Fi and asks for a PIN the first time. |
| **Control Center and quick toggles** | Volume, output and input pickers, brightness, night light, lock, display off and sleep, plus Wi-Fi, Bluetooth, hotspot, airplane mode, dark mode and microphone mute. |
| **Live** | Cricket and football scores, stock and crypto prices, camera and microphone in-use dots, earbuds battery, download progress and nearby share between PCs. |
| **Timers hub** | Pomodoro with breaks and focus sounds, timers, a stopwatch with laps, countdowns, reminders, tasks and water tracking in one place. Focus sessions can block the apps you pick. |
| **Summarize and Rewrite** | Summarize any text, webpage or PDF, and rewrite selected text in 13 styles with Gemini. |
| **Image converter** | Resize photos and turn them into JPG, PNG, WEBP, PDF or ICO, or squeeze them under a size limit, fully offline. |
| **GitHub** | Search repositories and see pull requests, issues, Actions runs, releases and commits, plus your contribution heatmap, streak, notifications and assigned work. |
| **AI usage limits** | 5-hour and weekly limits for Claude Code and Codex, with a warning at 50, 75, 90 and 100%. Read on your PC only. |
| **Focus hold** | While you game or watch something full screen (or, if you like, while music plays), alerts wait and come back as one summary. Calls, timers and reminders still show. |
| **Holidays** | Public holidays on the Calendar for your country, with the next one shown. |
| **Music pill** | Show lyrics, the song title and artist, or just the cover while music plays. |
| **Sounds** | Soft UI sounds with Classic, Soft, Bright or Silent notification tones. |
| **Backup and Look Codes** | Back up and restore every setting, and share your look with a short Look Code. |
| **Cursor packs** | 24 original pointer packs, or import your own Windows or Linux pack. Your pointers come back when you close DeskHalo or press Restore. |
| **Screen Time** | Every minute of your day by app and by hour, kept on your PC. |
| **Links for your scripts** | Your own scripts and bots can show a pop-up or open a page with `deskhalo://` links or `DeskHalo --peek "text"`. Off until you turn it on in Settings. |

## Shortcuts

Every shortcut can be changed in **Settings › Shortcuts**.

| Keys | What it does |
| --- | --- |
| **Ctrl + Alt + Space** | Open DeskHalo |
| **Ctrl + Alt + H** | Hide or show |
| **Ctrl + Alt + K** | Search |
| **Ctrl + Alt + J** | Tell DeskHalo |
| **Ctrl + Alt + N** | Name the song |
| **Ctrl + Alt + O** | Circle and ask |
| **Ctrl + Alt + D** | Voice typing |
| **Ctrl + Alt + W** | Windows |
| **Ctrl + Alt + P** | Start or pause the teleprompter |
| **Ctrl + Alt + L** | Music lock |
| **Ctrl + Alt + F** | Full-screen lyrics |
| **Ctrl + Alt + A** | Ask |
| **Ctrl + Alt + T** | Copy text from the screen |
| **Ctrl + Alt + C** | Pick a colour |
| **Ctrl + Alt + G** | Gaming mode |

## Screenshots

<table>
<tr>
<td><img src="docs/media/ui/pet.webp" alt="Pet"><br><sub>Pet</sub></td>
<td><img src="docs/media/ui/reel.webp" alt="Lyric video"><br><sub>Lyric video</sub></td>
</tr>
<tr>
<td><img src="docs/media/ui/song.webp" alt="Song finder"><br><sub>Song finder</sub></td>
<td><img src="docs/media/ui/find.webp" alt="Search"><br><sub>Search</sub></td>
</tr>
<tr>
<td><img src="docs/media/ui/wins.webp" alt="Windows"><br><sub>Windows</sub></td>
<td><img src="docs/media/ui/codes.webp" alt="Authenticator"><br><sub>Authenticator</sub></td>
</tr>
<tr>
<td><img src="docs/media/ui/live.webp" alt="Markets"><br><sub>Markets</sub></td>
<td><img src="docs/media/ui/git.webp" alt="GitHub"><br><sub>GitHub</sub></td>
</tr>
<tr>
<td><img src="docs/media/ui/todo.webp" alt="Tasks"><br><sub>Tasks</sub></td>
<td><img src="docs/media/ui/water.webp" alt="Water and breaks"><br><sub>Water and breaks</sub></td>
</tr>
<tr>
<td colspan="2"><img src="docs/media/ui/line.webp" alt="Screenshots on a line"><br><sub>Screenshots on a line</sub></td>
</tr>
</table>

## System requirements

| | |
| --- | --- |
| **Windows** | Windows 10 version 1809 or later, or Windows 11 |
| **Architecture** | 64-bit (x64) |
| **Disk** | About 200 MB |
| **Other** | Nothing else. Python, Git and developer tools are **not** needed. |

## Install

### Option 1: one command (recommended)

Open **PowerShell** and run:

```powershell
irm https://raw.githubusercontent.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/main/install.ps1 | iex
```

The script checks your Windows version, downloads the latest official installer from this repository's releases, verifies its SHA-256 checksum (and its signature, once releases are signed), then runs it. It never runs a file that fails a check. [Read the script](install.ps1) before running it if you like.

### Option 2: download the installer

1. Download **[IslandSetup.exe](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest/download/IslandSetup.exe)** from the [latest release](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/latest).
2. Optional: compare its SHA-256 with `SHA256SUMS.txt` in the same release:
   ```powershell
   Get-FileHash .\IslandSetup.exe -Algorithm SHA256
   ```
3. Run it. DeskHalo installs for your user account (no admin rights needed) and can start with Windows.

> [!NOTE]
> DeskHalo releases are not code-signed yet, so Windows SmartScreen may show **"Windows protected your PC"**. Choose **More info**, then **Run anyway**. The checksum is how you confirm the file is genuine.

### Option 3: portable

Download **Island-portable.zip** from [1.7.1](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/releases/tag/v1.7.1) (the portable 1.7.2 follows later), extract it anywhere and run `Island.exe`. The portable copy tells you about new versions but does not install them.

### Microsoft Store

Get DeskHalo from the **[Microsoft Store](https://apps.microsoft.com/detail/9N1NRZLGGZ8M)**. There is no security warning, and the Store keeps it up to date. The Store version has every feature, cursor packs included.

### WinGet

DeskHalo is not in WinGet yet. This section will list the `winget install` command once it is published.

## Update

DeskHalo checks for updates at start-up and every 8 hours (you can turn this off). To check by hand, open the island, go to **Settings › Updates** and press **Check for updates**.

| Installed with | How updates arrive |
| --- | --- |
| DeskHalo installer or the PowerShell command | **Download and install** in Settings › Updates. DeskHalo downloads the official installer, verifies it, updates itself and restarts. Your settings are kept. |
| Portable zip | Settings › Updates opens the new release; download and replace the folder. |
| WinGet (when available) | `winget upgrade --id consoleisrealistic.Island -e` |
| Microsoft Store | The Store updates DeskHalo automatically. |

## Uninstall

Open **Settings › Apps › Installed apps**, find **DeskHalo**, choose **Uninstall**.

The uninstaller removes the program, its shortcuts and its start-up entry. It then asks whether to delete your settings and data as well (notes, clipboard history, reminders). Choose **No** to keep them for a future install. Your data lives in `%APPDATA%\island`.

## Troubleshooting

<details>
<summary><b>The island doesn't appear</b></summary>

- Look for the DeskHalo icon next to the clock. Right-click it and choose **Hide or show**.
- Press **Ctrl + Alt + H** (or **Ctrl + Shift + H** if another app owns the first shortcut) to show or hide it.
- If another "dynamic island" app is running, quit it. Two islands fight over the same spot.
- Settings › General › **Hide in fullscreen** hides it while a full-screen app is focused.
</details>

<details>
<summary><b>Music or lyrics don't show</b></summary>

- DeskHalo reads Windows media controls. The player must show up in the Windows volume flyout's media panel.
- Lyrics come from the free lrclib.net database. Songs without time-synced lyrics there show none.
</details>

<details>
<summary><b>FPS shows as "--" in gaming mode</b></summary>

- Windows only lets administrators or members of **Performance Log Users** read frame events. Open Settings › Gaming and press **Allow** next to *FPS counter*, approve the prompt, then sign out and back in once.
- DirectX 9 to 12 games are supported. Vulkan and OpenGL games are not counted.
</details>

<details>
<summary><b>SmartScreen or antivirus warns about the installer</b></summary>

New, unsigned apps are flagged until they build a reputation. Verify the file's SHA-256 against `SHA256SUMS.txt` in the release. If it matches, it is the official build.
</details>

<details>
<summary><b>Something else</b></summary>

Logs are in `%APPDATA%\island\island.log` and `crash.log`. Please [open an issue](https://github.com/consoleisrealistic/DeskHalo-dynamic-island-for-windows/issues) and attach them.
</details>

## Privacy

DeskHalo runs on your PC and sends **no analytics or telemetry**. It only goes online for features you use:

| Feature | Service | What is sent |
| --- | --- | --- |
| Lyrics | lrclib.net | Song title, artist and length |
| Weather | open-meteo.com | The city you choose, or coordinates from IP-based location (ipapi.co or ipwho.is) when you pick *Detect automatically* |
| Meeting Quick Join (optional) | Google Calendar | Read-only access you grant; tokens are encrypted with Windows DPAPI on your PC |
| Ask, Translate, OCR fallback (optional) | Google Gemini API, with your own key | The text, question or screenshot area you send; the key is encrypted with Windows DPAPI |
| Currency conversion | open.er-api.com | A request for exchange rates |
| Speed test | Cloudflare, Hetzner, OVH or Linode test servers | Test data only, when you start a test |
| Agent icons | Google or DuckDuckGo favicon services | The website of each coding agent you connect |
| Update checks | github.com | A request for `version.json` |
| Live scores | ESPN | A request for the matches you follow |
| Markets | Yahoo Finance and Binance | The symbols you add |
| Hinglish lyrics and some translations | Google Translate | The lyric line or text being converted |
| Album art (optional) | Apple iTunes and Deezer | Song title and artist, to find a sharper cover |
| GitHub page (optional) | api.github.com | Your searches, and with your own token (encrypted with Windows DPAPI) your activity and notifications |
| Song finder (optional) | Google Gemini API with your own key, LRCLIB, Apple iTunes, Deezer, and AudioTag or AudD if you add their key | A few seconds of the recording you start, and the words heard in it |
| Circle and ask, Tell DeskHalo, voice typing (optional) | Google Gemini API with your own key | The part of the screen you circle, the line you give, or the recording you make |
| Playing next (optional) | Spotify Web API with your own client ID | Requests for your queue and playback, after you sign in; the token is encrypted with DPAPI |
| News | Google Trends, Sky News, Al Jazeera, CBS News, Sky Sports, NDTV and other public news feeds | A request for the latest headlines of your country |
| Flights | adsb.lol, adsb.fi and adsbdb.com | The flight number you follow |
| Logos | ESPN, CoinCap, flagcdn.com and Financial Modeling Prep | The team, coin, currency or company shown |
| Calendars by link | The address you add | A request for that calendar |
| Phone link and nearby share | Your own Wi-Fi only | Files and actions you send between your own devices |

Full details: [PRIVACY.md](PRIVACY.md).

## License

DeskHalo is **freeware**: free to use on any number of your own PCs, for personal or commercial work. The source code is here to read, but it is not open source: copying, changing or redistributing it needs written permission. See [LICENSE](LICENSE).

This repository holds the source code ([src](src)), the website, documentation, translations, the installer script and the release downloads.

**Website:** [deskhalo.online](https://deskhalo.online) · **Support:** [deskhalo.online/support](https://deskhalo.online/support) or [consoleisrealistic@gmail.com](mailto:consoleisrealistic@gmail.com) · **Privacy:** [deskhalo.online/privacy](https://deskhalo.online/privacy)

## Credits

Made by **[@consoleisrealistic](https://github.com/consoleisrealistic)**.

Simplified Chinese translation by **lingfengyannnnn**.

Built with [Qt for Python (PySide6)](https://doc.qt.io/qtforpython/), [psutil](https://github.com/giampaolo/psutil), [pycaw](https://github.com/AndreMiras/pycaw), [PyWinRT](https://github.com/pywinrt/pywinrt), lyrics from [LRCLIB](https://lrclib.net) and weather from [Open-Meteo](https://open-meteo.com). Packaged with [PyInstaller](https://pyinstaller.org) and [Inno Setup](https://jrsoftware.org/isinfo.php).

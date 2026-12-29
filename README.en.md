# MusicBar

**English** · [Tiếng Việt](README.md)

The taskbar has sat still for thirty years. Let it sing.

> **Fork:** this build is detached from the original author's website — updates come from tuantao/music-bar's GitHub Releases, and the online gallery runs on this repo's static site.

**Download:** [installer](https://github.com/tuantao/music-bar/releases/latest/download/MusicBar-2.4.0-Setup.exe)
or [portable zip](https://github.com/tuantao/music-bar/releases/latest/download/MusicBar-2.4.0-portable.zip)
(Windows 10 2004 or later, or Windows 11, 64-bit; no .NET to install).

**Skins:** 10 sample skins are built into the app, with 138 more skins and presets in Settings' Online gallery, one click to install; the gallery is also on the [web](https://tuantao.github.io/music-bar/).

**What's new**

**2.4.0** · 29 Dec 2026
- [x] Custom lyric styles can draw down into the empty taskbar space (add `bar` to the `stage` line), or live entirely inside the taskbar
- [x] Position and height sliders for custom lyric styles; a window hides the lyrics only when it covers the words themselves
- [x] Applying a heavy skin the first time now says "Getting it ready…" and the skin appears by itself
- [x] Clicking many skins in a row no longer balloons RAM, the skin list shows instantly, only visible tiles animate

**2.3.0** · 24 Dec 2026
- [x] Lyrics float above the taskbar in 8 styles: 9X karaoke, chat bubbles, LED sign, neon, tape, vinyl, split-flap, danmaku; live demo preview in Settings → Lyrics, and lyrics can stay on one screen only
- [x] Custom lyric styles from a single .hlsl file, with 7 samples built in: bouncing bubbles, falling-letter tree, burning letters, standing water, movie subtitles, million-view subtitles, orbit ring
- [x] Gallery tiles show a skin's full headroom like a miniature taskbar, and new-engine skins run properly in their tiles
- [x] Fixed opening Spotify when it is minimized to the system tray

**2.1.0** · 15 Dec 2026
- [x] Decor skins run with no music playing, staying on the taskbar like a living picture; still hidden in full screen
- [x] Skins filed into tabs by kind (progress, visualizer, LED, decor); 4 new decor skins in the gallery, 138 skins and presets in total
- [x] Decor skins follow your real clock: morning, midday, dusk, lights on at night
- [x] No more black tiles in the online gallery while live previews load
- [x] Fixed a skin over Classic freezing when music is paused

**2.0.5** · 4 Dec 2026
- [x] Online gallery in the app: 134 skins and presets with previews, one click to install; 10 sample skins stay built in to keep it light
- [x] Opacity and Style intensity sliders take effect right away, skins included
- [x] Separate lyrics and title toggles: turn off Show song title and the lyrics area stays empty when there are no lyrics
- [x] Smoother slider drags and Skins tab
- [x] Lighter sign-in: starting with Windows waits 30 seconds before the bar appears; opening by hand is instant
- [x] Steps aside in full screen: full-screen video and borderless games hide the bar and its buttons completely

**2.0.4** · 3 Dec 2026
- [x] 50 sample skins built into the app; they install themselves on first run
- [x] 3 built-in sample presets: Lime Summer, Lavender Lightsticks, Golden Hour Silk

**2.0.3** · 30 Nov 2026
- [x] Share skins with animations to the gallery from the app; their files go along
- [x] The website takes skins with animations too
- [x] The gallery checks every Lottie, SVG and picture file before taking it

**2.0.2** · 29 Nov 2026
- [x] Girl on Cloud in the gallery: a girl on a broom flies along with the song, the sky turns day to night, sun and rain
- [x] Gallery skins can carry animations; Apply downloads the whole thing
- [x] Downloading a skin in a browser gives a zip that already has the animations

**2.0.1** · 27 Nov 2026
- [x] Skins can carry Lottie, SVG and picture animations and make a progress bar
- [x] A new installer; uninstall asks whether to delete settings too
- [x] No more quitting in the middle of a song

Older releases are in the [CHANGELOG](https://github.com/tuantao/music-bar/blob/main/CHANGELOG.md).

![A flaming katana sits in the taskbar, then bursts out of it, followed by lasers, lanterns and lava](docs/skins-2.0.gif)

The 2.0 promo film (67 seconds, turn the sound on): [download the mp4](https://github.com/tuantao/music-bar/releases/download/v2.0.3/musicbar-promo-2.0.mp4).

Music plays all day, and all the taskbar shows is a clock. MusicBar turns the whole width of the
taskbar into a progress bar that changes colour with the cover and dances to real music, puts the
cover with ⏮ ⏯ ⏭ buttons next to the system tray, and runs karaoke lyrics across the empty part
of the taskbar. The taskbar still clicks, drags and pins apps as before; MusicBar just lives
underneath it.

It follows whatever app is playing through the Windows Media Session: Spotify, YouTube in a
browser, Media Player, Apple Music… VLC doesn't tell Windows, so turn on **Read VLC** in
Settings → General and MusicBar reads VLC directly. With no music it disappears and the taskbar
goes back to normal.

## What it does

- **A progress bar across the whole taskbar**, under the icons. Fourteen styles (table below),
each taking its colours from the cover, the app that's playing, Windows' accent colour or a
colour you pick. It runs in 4 directions: left to right, right to left, out from the middle, or
in from both ends. If you don't want it running through the icons, turn on **Only in the empty
space**: the bar avoids Start, app icons and the system tray, running from one empty stretch to
the next, fading out at the edges of icons.
- **Or a visualizer instead of a progress bar:** 6 styles that only dance to the music, 60 fps,
and 10 **RGB LED strip** effects, like a gaming LED strip under the screen. Each style remembers
its own palette, and you can make your own skin (below). In Settings they sit in 4 tabs:
Progress bar, Visualizer, RGB LED strip, Skin; hovering over a box describes it below.
- **Or a decoration skin:** it stays pretty with no music playing and stays put when you stop it. Skins know
  the real time, so morning, noon, evening and night follow your PC's clock. Get them in the gallery's Skin tab.
- **The taskbar wherever it is:** bottom, top, or vertical on the left / right. On a vertical
taskbar the progress bar runs bottom to top, the cover and the ⏮ ⏯ ⏭ buttons stack, the lyrics
show one word per line, and the song card and Control Center open to the side.
- **Multiple screens:** choose the progress bar on the main screen, all of them or one, and a
separate screen for the player and lyrics (Settings → General → Screen).
- **Minimal if you like:** hide the player but keep the lyrics (they move into the biggest empty
stretch), or hide both and keep just the progress bar (Settings → Player).
- **A living face on the taskbar** (below): it sings along into a mic, gets sleepy at night,
laughs when poked, gets angry when poked too much, wears a Santa hat at Christmas, and keeps
Pomodoro time for you.
- **A year in music** (below): top songs, your favourite artist, golden hours, what kind of
listener you are, packed into a picture to share.
- **A first-run tour:** walks through the bar style, taskbar background, player, lyrics, face and
a few habits; whatever you pick, the taskbar changes right away (with no music, a sample song
plays to try it out). Skip any step; each step says where to change it in Settings. See it again
in Settings → About.
- **Tells you about updates:** opening the app (or the machine) checks tuantao/music-bar's GitHub Releases for a new version and asks one question in a corner of the screen.
- **A transparent, light or dark background:** the taskbar is transparent by default, with the bar
right under the icons. For a background, pick dark, light, *Follow Windows* (changes as soon as
Windows changes mode) or *Follow Windows, tinted with the song*. With a light background, the
lyrics, buttons and face turn dark so Windows' black icons stay clear. With a transparent taskbar
(or a very faint background), MusicBar looks at the wallpaper right behind the taskbar: light
wallpaper means dark text, dark means white text, including live wallpapers from Wallpaper Engine.
- **Dances to real music.** The animated styles listen to the sound actually coming out of the
speakers (WASAPI loopback), processed on your machine, sent nowhere. Turn that off and they dance
to a simulated beat.
- **Synced lyrics** from [LRCLIB](https://lrclib.net), karaoke-coloured word by word, 8 line-change
effects (scroll, fade, sweep, zoom, bouncing words, typing, ticker…). Lyrics find the biggest
empty stretch of the taskbar, or slide out beside the cover. Downloaded lyrics are saved as
`.lrc`, so next time no network is needed. If they are off, scroll over the lyrics to shift them
early / late by 0.25 seconds for each song. Clicking the lyrics opens the whole song's lyrics (below).
- **Your own typeface:** size, colour, weight, outline (small is sharp, large is a soft glow), and 10
free fonts with full Vietnamese diacritics: Be Vietnam Pro, Lexend, Montserrat, Quicksand, Nunito,
Comfortaa, Playfair Display, Lora, Dancing Script, Pacifico.
- **A quiet zone around the lyrics:** just under the line showing now, the progress bar calms to
about 30%, its length following each line, so the words stay readable.
- **A transparent Windows 11 taskbar**, done by itself, nothing else to install (below).
- **Its own control center:** clicking the speaker in the tray opens a panel with notifications,
quick settings, volume and the output device. The speaker list, Wi-Fi networks and Bluetooth
devices slide out to the side; pick one and it switches right away.
- **Windows taskbar settings:** small / medium size (reads Windows 11's new *Taskbar size* setting),
Start and icons centred. Also works with the Windows 10-style taskbar of
[ExplorerPatcher](https://github.com/valinet/ExplorerPatcher).
- **A song info card:** hold the mouse over the cover for a large image, artist, album, year, genre.
- **English and Vietnamese:** the interface defaults to English; switch to Vietnamese in the language
box at the top left of the settings window. It switches right away, no restart.
- **Seven ⏮ ⏯ ⏭ button styles** (Settings → Player → Control button style, or right-click the
widget): Glow Disc, Minimal, Candy, Progress Ring (the ring around the play button follows the
song), Vinyl (the disc spins while playing, its label is the cover), Cassette Keys (keys that press
down, with a light) and Bubble (press and it wobbles like jelly).

## 14 outfits

Pick in **Settings → Progress bar** (the preview plays along with the song that's playing) or
right-click → Progress bar style.

![The taskbar wearing the Aurora outfit on a stage](docs/outfits.jpg)

| Style | What it looks like |
| --- | --- |
| Aurora (default) | Three glowing ribbons bending to the song's palette, amplitude following the music |
| Colour Grid | Big colour patches from the cover drifting slowly, blending into each other, swelling with each frequency band |
| Silk Threads | 14 fine threads twisting around each other, joining into one at the playhead |
| Metallic | Glitter paper changing hue around the song's colour, a streak of light sweeping across it |
| Soft Lights | Bokeh dots near and far, each blinking with a frequency band |
| Ink Wash | Watercolour spreading behind the playhead, ink drops still blooming after it passes |
| Cover Strip | Each column of the cover's colours laid out as a strip, revealed as the song goes on |
| Cinema | The cover deeply blurred, drifting slowly like a film scene |
| Neon Tube | A neon tube along the edge, flickering, casting light onto the taskbar |
| Liquid | A liquid surface rippling at the playhead, tiny bubbles |
| Spectrum | True audio spectrum columns, the played part coloured |
| Waveform | A SoundCloud-style waveform, drawing the true waveform as it plays |
| LED Grid | A grid of sparkling squares, the playhead column doubling as a level meter |
| Classic | Colour wash and glow at the playhead |

Animated styles draw 20–30 frames a second while playing. Spectrum, the visualizers and skins
draw at the screen's refresh rate (60 fps) on mains power, about 30 on battery to save power. On
pause they drift slowly in place, the dance to the music settling into a gentle breathing; to stop
them altogether, turn off **Keep moving while paused** in Settings → Progress bar.

### Visualizer

Don't care where the song is, just want the taskbar to dance? Pick a visualizer on the same page:

| Style | What it looks like |
| --- | --- |
| Wave Columns | Music columns across the taskbar, bass in the middle, treble out to the ends, with a slowly falling peak line |
| Horizon | The spectrum as a mountain range reflected on a bright line |
| Oscilloscope | The actual waveform, one bright line running across, steady rather than jumpy |
| Halo | Soft glows swelling with each part of the music, flashing on the beat |
| Fireflies | Glowing dots rising from the edge of the screen, more of them the louder the music, bursting on each beat |
| LED | The spectrum as a matrix of lights, cool to hot, with a peak line |

### RGB LED strip

A strip of light running along the edge of the screen, its glow spreading softly onto the taskbar
like an LED strip with a diffuser, effects like a gaming LED controller but dancing to the music:

| Effect | What it looks like |
| --- | --- |
| Rainbow | A rainbow running along the strip, faster and brighter the more the music builds |
| Spectrum Rainbow | Each stretch of the strip is a frequency band: red bass in the middle, violet treble out to the ends |
| Breathing | The whole strip breathes with the music, drifting through the palette's three colours |
| Ripples | Each drum beat drops a ripple that spreads along the strip |
| Scanner | A bright eye sweeping back and forth, leaving a fading trail; faster when the music is loud |
| Twinkles | Lights twinkling at random, denser in loud passages, flaring up on the beat |
| Fire | Fire flickering along the strip, bass making sparks fly |
| Shooting Stars | One shooting star per beat racing across, its sparkling tail fading away |
| Chaser | Three-coloured bands of light chasing each other, surging on the beat |
| VU Meter | Green, yellow then red from the middle outwards with the loudness, with a peak line |

Rainbow, spectrum rainbow, fire and VU meter have their own colours; the rest follow the palette
you pick.

### Palettes

Each style (visualizers and skins included) remembers its own colours: **From the song** (default),
one of 11 ready-made palettes (Sunset, Ocean, Aurora, Neon, Cotton Candy, Cherry, Forest, Ember,
Gold, Ice, Silver), or **Custom** with three colours. Pick right under the style library.

### Make your own skin

A skin is a small `.hlsl` file: a pixel shader that draws the bar on the graphics card, Shadertoy
style. MusicBar feeds it the time, progress, loudness, beat, spectrum, waveform and the palette's
three colours. A skin only draws; it doesn't read files or go online. A skin can also carry
**Lottie, SVG or picture animations** as layers, in front of or behind the shader, even making the
progress bar itself (a character flying along with the song; needs Direct3D 11). **Add sample skins**
gives you 4 skins (Liquid Chrome, Comet, Plasma, Synthwave); **Import skin…** adds one of yours.
Don't know how to write a shader? Paste the [skin guide](docs/skins.md) into ChatGPT / Claude / Gemini
with a description of what you want: it has a ready-made prompt to paste.

The `//! kind` line at the top of the file puts a skin in its tab: `progress`, `visualizer`, `led` (the
LED strip) or `skin`, a decoration that runs with no music too. Add `//! daytime` and the skin can read the
PC's time of day (`daytime()`), to turn day into night with the real clock.

**Skin renderer** (Settings → General): **Auto** by default — skins that fit pixel shader 3.0 are
drawn with WPF effects as before (lightest), skins too big for that switch to **Direct3D 11** on their
own (shader model 5, almost no size limit, about 35 MB extra RAM only while that skin runs). You can
pick Always Direct3D 11 or Old way only.

## Install

- **Installer** (`MusicBar-2.0.3-Setup.exe`): installs for your account only, into
  `%LOCALAPPDATA%\Programs\MusicBar` (changeable under *Customise folder, shortcuts*), no admin
  rights asked, an entry in Start (desktop shortcut if you want) and uninstallable in
  Settings → Apps; uninstalling offers to delete settings and downloaded skins too. Installing over
  or removing it tells MusicBar to quit first, so the taskbar and tray go back the way Windows
  arranges them.
- **Uninstall puts it back as it was:** the first time it runs, before touching anything, MusicBar
  records how Windows is (taskbar light / dark mode, taskbar size, centred or left-aligned, the
  ExplorerPatcher taskbar style) in `%LOCALAPPDATA%\MusicBar\windows-before.json`. Uninstalling
  returns anything MusicBar changed to how it was, unless you changed it yourself afterwards (then
  your choice is kept). Quitting the app normally only returns what MusicBar holds while running
  (transparent taskbar, merged tray, light / dark mode it changed itself); the taskbar size and
  alignment you picked in MusicBar stay, because those are your choices.
- **Portable** (`MusicBar-2.0.3-portable.zip`): unzip anywhere and run `MusicBar.exe`.

**Updates:** from 1.4, MusicBar checks for a new version every time it runs (from tuantao/music-bar's GitHub Releases)
(and once a day while running). When there is one, a card appears at the top of the tray:
*Update* downloads it, checks its SHA-256, installs it quietly and reopens the app; *Later* asks
again next time; ticking *Skip this version* stays quiet until the next version after that. The
portable build's button opens the download page instead. Turn it off in **Settings → About**. On
1.3 or older, download 1.4 by hand once; from then on it tells you itself.

Coming from 1.1 or older, restart Explorer (or log out and back in) once, so the new transparency
module replaces the old one. Without that, MusicBar still runs, just with a dim overlay on
multi-screen setups instead of transparency, and Settings will remind you.

Both builds are the same app, with .NET 10 already packed in, so nothing else to install, and while
playing music it uses about 50 MB of RAM (Task Manager's Memory column, measured on the test machine),
not growing over time. The first run opens the tour; after that, click the tray icon to open
Settings. To run it with Windows, turn on **Start with Windows** in Settings. Settings, lyrics
and logs live in `%LOCALAPPDATA%\MusicBar` for both builds.

The app isn't code-signed yet, so SmartScreen will stop it the first time: click **More info → Run anyway**.

Command line, if you like:

```powershell
MusicBar.exe --demo       # a sample song with lyrics, no player needed
MusicBar.exe --settings   # open Settings (even while the app is running)
MusicBar.exe --welcome    # open the first-run tour
MusicBar.exe --recap      # show the year-in-review banner now, without waiting for 24 Dec
MusicBar.exe --exit       # quit, returning the taskbar to normal
```

## Transparent taskbar

Windows doesn't let you draw "into" the taskbar, so the progress bar is a separate window held
right under the taskbar, and you can only see through it when the taskbar is transparent. Turn it
on in **Settings → Taskbar → Make the taskbar transparent**. Once on, every screen's taskbar is
transparent, including screens with no bar and when no music is playing. If
[TranslucentTB](https://github.com/TranslucentTB/TranslucentTB) is running, MusicBar leaves it to that.

With the taskbar set to **auto-hide**, MusicBar keeps Windows' background and puts a dim overlay on
top: when the taskbar slides up, what's behind it is an app window, not the wallpaper, so making it
transparent would put the app's text over the icons and lyrics. The bar, player and face slide up
and down with the taskbar.

- **Windows 10-style taskbar** (Windows 10, ExplorerPatcher): sets the taskbar window's DWM
  attribute, and sets it again whenever Explorer changes the background itself (opening Start,
  changing theme).
- **Native Windows 11 taskbar:** the background is a XAML element inside Explorer. MusicBar loads
a small module (`MusicBar.TaskbarTap.dll`, embedded in the app) into Explorer the way
TranslucentTB does, written independently. The module uses the public XAML diagnostics API to
fade the background layer to 0 (it doesn't touch the background colour, so Windows still changes
it when light / dark mode changes). It only holds the background transparent while MusicBar is
alive: if MusicBar quits or is killed (even from Task Manager), the taskbar gets its background
back by itself. A new build tells the old one in Explorer to step aside, so updating doesn't need
an Explorer restart.
- **Windows icons change colour with the background:** with a light MusicBar background while Windows
is dark, the tray icons, clock, Wi-Fi and speaker would be white on a light background. MusicBar
switches Windows' taskbar mode to match, and returns it on exit (if killed, the module in Explorer
returns it). Turn it off in **Settings → Taskbar → Windows taskbar icons change colour with the background**.

| Layer mode | When |
| --- | --- |
| Auto (default) | If the taskbar can be transparent, sit under the icons; otherwise overlay it dimly |
| Under the icons | The taskbar is already transparent: looks like the taskbar's own background |
| Dim overlay on the taskbar | The taskbar isn't transparent: overlays it, keeping itself faint enough that the icons stay clear |

## Control center

![MusicBar's control panel: notifications, quick settings, volume, the speaker list sliding out to the left](docs/control-center.jpg)

While MusicBar runs, the network / volume button (Windows 11) or the Control Center button
(ExplorerPatcher) opens MusicBar's panel, from the top down:

- **Windows notifications:** click to open the sending app, × to drop one, *Clear all* to empty them.
- **Quick settings:** Wi-Fi, Bluetooth, Night Light, Live Captions, switched for real. *Project
  screen* (like Win+P) and *Cast screen* (Miracast) open lists sliding out to the side.
- **Wi-Fi:** the arrow next to the Wi-Fi box opens the network list. Click a network to connect
  (enter the password, with a show-password button, tick *Connect automatically*), right-click to
  connect / disconnect / forget a network. From Windows 11 24H2, Windows only lets an app see the
  Wi-Fi list when location is allowed; with location off, MusicBar opens Windows' own Wi-Fi list.
- **Bluetooth:** paired devices and devices nearby. Pair (the PIN shows right in the panel),
  connect / disconnect headphones and speakers, remove devices, also with a right-click menu.
- **Screen brightness** (laptop, or an external screen that takes DDC/CI over the cable): drag or
  scroll like the bar in Windows' Quick Settings. On a machine that can't adjust brightness, this
  row hides itself.
- **Volume** and **output device**: the speaker list slides out; pick one and it switches right
  away. Scroll over the volume row, or right over the network / speaker button in the taskbar, to
  change it by 2% per notch, like Windows.

**Win + A** opens MusicBar's panel (press again to close); turn it off in **Settings → Taskbar**.
Win + N is still Windows' notifications panel. Turn the feature off or quit MusicBar and the tray
goes back to how Windows arranges it. With a new notification, the tray button shows a number; for
something tidier, turn on **Red dot for new notifications** in **Settings → Taskbar** for just a
small red dot.

## The face

People liked the face in the promo film so much that it now lives on the taskbar, next to the
player (move it in **Settings → Face**).

- **8 faces:** Classic (the one in the film), Classic Female, Anime Female, Anime Male, Alien,
  Robot (LED eyes, mouth a music spectrum column), Cat, Goofy.
- **Your own face:** a picture, GIF or WebP (animated too) for each mood: normal, playing, paused,
  asleep, bored, happy, dizzy, worried, focused. Only the *Normal* picture is needed; moods
  without one borrow the closest. Pictures are kept to 256 px at most to stay light, and still
  bounce, tilt and jump with the music like the drawn faces. Pick in **Settings → Face → Your face**.
- **Alive with what's happening:** with music it bounces to the beat and sings along, a new song
  makes its eyes go starry, pausing makes it look around and wait, music stopping after a long
  session makes it tear up.
- **Alive with the time of day:** yawning and stretching in the morning, hungry near noon, nodding
off after lunch, startled on the hour, eyelids drooping late at night, asleep (with Zzz) when you
leave the machine, waking when you come back.
- **Never still:** blinking, glancing side to side, humming, winking, sticking its tongue out,
  eyes following the cursor when it comes near.
- **Teasable:** click and it laughs, click again and again and it gets annoyed, then angry, then
  sulks and turns away; hold and drag back and forth (or move the cursor back and forth over it)
  and it laughs until it cries, then blows kisses; double-click for starry eyes; scroll for
dizziness; poke it while it's asleep and it startles.
- **The mic is back:** with music, the mic from the promo film pops out and it sings into it;
  on pause it puts it away.
- **Hats, glasses, headphones:** a cap (coloured with the song), a beanie, a crown, round glasses,
  sunglasses, pixel "deal with it" glasses, headphones. At festival time the hat changes by itself:
  apricot blossom for Tết, rabbit ears for Mid-Autumn Festival (by the lunar calendar), a witch hat
  for Halloween, a Santa hat for Christmas.
- **Focus timer (Pomodoro):** right-click the face → *Start focusing*. It frowns and works along
  with you, with a small clock beside it; when time's up it says so in a speech bubble, reminding
you to stand up, stretch, drink water. Every 4 rounds gets a long break. Change the minutes in
  **Settings → Face**.
- **Watching the machine:** CPU running flat out makes it sweat and steam, losing the network
  panics it, getting it back delights it, plugging in the charger pleases it, low battery makes
  it listless.
- **Going for a walk:** with nothing to do and no music, it sometimes strolls along the empty
  stretch of taskbar, looks around and comes back. It never walks over the player or the lyrics.
- Right-click it to change the style, put on a hat, set a timer or hide it. With no music and
  MusicBar hidden, the face still stays behind, nodding off (turn that off if you like).

## Lyrics

![Karaoke lyrics on the taskbar in Playfair Display](docs/karaoke.jpg)

Searched in this order: a `.lrc` file in the lyrics folder (`%LOCALAPPDATA%\MusicBar\Lyrics`, named
`Artist - Song.lrc`; drop your own files in too), then LRCLIB by song name, artist, album and length,
then NetEase (on by default, can be turned off). A song with no lyrics is remembered for a day so it
isn't asked about again (with NetEase on, it asks again right away). If the network needs a proxy,
fill it in at **Settings → Lyrics → Proxy**.

- **The right artist:** a song with the same name but a different artist is dropped, unless it's
  exactly as long as the song playing (same recording, just the artist written differently).
  Better to report none than to show another song's lyrics.
- **Karaoke to the word:** LRCLIB now keeps a time for each word. For songs that have them, each
  word is coloured exactly when the singer sings it, instead of estimating by the length of the
  line. Not many songs have them yet.
- **Send lyrics to LRCLIB:** if you have a `.lrc` file of yours that LRCLIB doesn't have, or you've
  fixed lyrics that were off, click *Send to LRCLIB* in the lyrics panel. Fix the song and artist
  names if needed, click *Send*. MusicBar solves LRCLIB's anti-spam puzzle itself (a few seconds)
  and sends it; the corrected timing becomes a new version of the right song on LRCLIB, without
  creating a duplicate song. From then on, everyone using LRCLIB has it.
- **NetEase as a backup:** the **Settings → Lyrics → Also search NetEase** switch. When LRCLIB has
  no synced lyrics (or is down), MusicBar asks NetEase Cloud Music, strong on Korean, Chinese and
  Japanese music. It only takes the right artist and the right length, never a live / remix / cover
  version. NetEase results also show in the manual search box. New installs have it on; people
  upgrading from older builds keep what they picked (it was off before). This is an unofficial
  source and can stop working at any time.

- **Long YouTube titles are cleaned up:** "HIEUTHUHAI - Không Thể Say (prod. by Kewtiie) | Album
  'Ai Cũng Phải Bắt Đầu Từ Đâu Đó'" is split on `-` and `|`, dropping the Album, OST, prod., Official
  MV, Lyrics Video, track number and hashtag parts, recognising which part is the channel name,
  leaving "Không Thể Say". If LRCLIB still has nothing, MusicBar goes on trying shorter and
  shorter names, and the song name without the artist (a label's channel is usually not the artist).
- **The whole song's lyrics:** click the lyrics next to the cover (or right-click → Lyrics → Whole
  song's lyrics). The line being sung lights up and stays in the middle; click a line to play from
  there; there are buttons to shift early / late (hold to shift continuously, speeding up), and a
  *Find other lyrics* button when the wrong song came up: type a name, pick the right result (a ✓
  when it's as long as the song playing), and MusicBar remembers that pick for next time.
- **The offset reads like a film subtitle:** *Lyrics late +0.50 seconds* means the lyrics show
  late, *Lyrics early −0.50 seconds* means they show early. In a `.lrc` file, the `[offset:]` tag
  still follows the LRC standard (positive is early) so other players read it right.
- **Karaoke to the singing rhythm:** for a line with no per-word times, the colouring speed is
  estimated from the syllable count (Vietnamese one syllable per word, Chinese / kana / Hangul one
  per character), no longer stretching to the next line, so the colour follows the voice.
- **Korean, Japanese, Chinese romanization:** under each line, or replacing the original lyrics
  (**Settings → Lyrics → Romanization**), and in the whole-song lyrics panel. Korean follows the
  standard romanization (with sound changes), Chinese comes out as pinyin with tone marks, Japanese
  as romaji. Japanese kanji only reads on Windows with Japanese installed; without it, kana still
  comes out as romaji and kanji stays as it is.

## Year in review

MusicBar counts what you listen to: songs, artists, minutes, days, hours and apps, saved in a small
file per year in `%LOCALAPPDATA%\MusicBar\Stats`. Sent nowhere; turn it off in **Settings → About**.
A song counts as a play after half a minute of listening; listening on repeat counts extra plays.

From 24 Dec to 7 Jan, a banner in the corner of the screen invites you to see the year in review
(at most once a day; tick *Don't remind me again this year* and it stops). Outside that season,
see it any time: right-click → *Year in music*. The card has total hours, top 5 songs, your
favourite artist, the day you listened most, golden hours, your longest listening streak, the apps
you use most, and what kind you are: Night Owl, Early Bird, Chill Office Listener, Hardcore Repeater,
New Music Hunter or Versatile Listener. *Save image* exports a 1080 × 1350 PNG (Facebook's portrait
size), *Copy image* pastes it straight into a post.

## Build

Needs the .NET 10 SDK, and MSVC (Visual Studio or Build Tools, workload "Desktop development with
C++") for the Windows 11 taskbar module.

```powershell
dotnet build src/MusicBar/MusicBar.csproj
dotnet run --project src/MusicBar -- --demo
.\installer\build.ps1 -Version 2.0.3     # outputs to artifacts\: Setup.exe (install window + Inno Setup 6) and portable.zip
```

## Inside

```
src/MusicBar/
  App.xaml(.cs)                 startup, one instance only, system tray, --uninstall
  Models/AppSettings.cs         every setting (%LOCALAPPDATA%\MusicBar\settings.json)
  Services/MediaService.cs      follows the session, interpolates playback position, controls
  Services/LyricsService.cs     .lrc cache + LRCLIB;  LrcParser.cs reads LRC
  Services/TitleCleaner.cs      cleans YouTube titles, the song-name guesses tried in turn
  Services/Lyricsfile.cs        reads LRCLIB's Lyricsfile (per-word times)
  Services/NetEaseLyrics.cs     NetEase Cloud Music as a backup lyrics source
  Services/WallpaperTone.cs     brightness of the wallpaper behind the taskbar, so text changes colour
  Services/Romanizer.cs         Korean / Japanese / Chinese romanization (pinyin from Unihan data)
  Services/ListeningStats.cs    counts listening hours for the year in review;  YearRecap.cs works it out
  Services/UpdateService.cs     checks for new versions (tuantao/music-bar's GitHub Releases), downloads, checks SHA-256, installs quietly
  Services/SkinLibrary.cs       compiles skins (HLSL) with the shader compiler already in Windows
  Services/SystemSnapshot.cs    Windows before MusicBar, restored on uninstall
  Services/FocusTimer.cs        Pomodoro timer;  SystemSense.cs CPU, network, battery for the face
  Services/AudioOutputs.cs      output devices, volume, changing the default speaker
  Services/NotificationFeed.cs  reads / dismisses Windows notifications
  Services/WifiNetworks.cs      scans, connects, forgets Wi-Fi networks (wlanapi)
  Services/BluetoothDevices.cs  Bluetooth devices, pairing;  BluetoothAudioLink.cs connects headphones
  Interop/TaskbarTracker.cs     taskbar position (vertical and auto-hidden taskbars too), finding empty space
  Interop/TaskbarAutomation.cs  reads the taskbar's buttons through UI Automation COM, without leaking memory
  Services/Community.cs         online gallery (off: with no server, browse/download/share return empty); sponsor banners (off)
  Services/LookPresets.cs       built-in presets and presets in the local presets folder (bar style, three colours, weight, direction; no code)
  Interop/XamlTaskbar.cs        loads the module that makes the Windows 11 taskbar transparent
  Interop/TrayMerge.cs          hides the volume / bell icons, merges the tray, restores them
  Views/SkinGpu.cs              skins on Direct3D 11;  SkinLayers.cs Lottie / SVG / picture layers (Skia)
  Views/SeekRenderer.cs         14 progress bar styles, the visualizers, 4 directions;
                                SeekRenderer.Leds.cs RGB LED strip
  Views/CpuRendering.cs         the windows on the taskbar drawn on the CPU (saves up to 200 MB of driver memory)
  Views/LyricsPresenter.cs      lyrics and their effects;  WordStackPresenter.cs for vertical taskbars
  Views/TaskbarOverlay.cs       orchestrates: layers, colours, lyrics, menu
  Views/TaskbarOverlays.cs      one overlay per chosen taskbar
  Views/LyricsPanelWindow       whole-song lyrics panel, manual lyric search
  Views/RecapWindow             year-in-review card;  RecapBannerWindow end-of-year banner
  Views/Face/                   the face: FaceBrain (moods), FaceRig (movement), FacePainters (8 styles),
                                FaceProps (hats, glasses, mic), FaceSeasons (seasonal hats, lunar calendar)
src/MusicBar.TaskbarTap/        C++ module running in Explorer (built with MSVC along with the app)
installer/                      Inno Setup + build.ps1;  SetupUI/ install window (WPF)
```

## Promo film

The 2.0 promo film (67 seconds, Vietnamese with subtitles), the mp4 is in the
[release](https://github.com/tuantao/music-bar/releases/download/v2.0.3/musicbar-promo-2.0.mp4). The skins, year-in-review
card (with made-up numbers for the film) and settings window in the film are all drawn by the app's own
code; the assistant and the room are a 3D scene built with three.js, rendered on the GPU, then put
together with [HyperFrames](https://hyperframes.heygen.com). The film editing isn't in this repo.

## Honestly

- Only tested thoroughly on Windows 11 (build 26300), both the native taskbar and ExplorerPatcher's.
  Windows 10 has code for it, and the icons and fonts have fallbacks already on Windows 10, but it
  hasn't been tried on a real Windows 10 machine. On Windows 10, if something goes wrong, please send
  the `%LOCALAPPDATA%\MusicBar\musicbar.log` file.
- The Live Captions box only exists from Windows 11 22H2; older machines won't see it.
- The Windows 11 taskbar module stays in Explorer until Explorer restarts, even after uninstalling
  MusicBar. It does nothing while MusicBar isn't running. Antivirus software may notice a DLL being
  loaded into Explorer.
- Not code-signed yet, so SmartScreen will ask the first time.
- Multiple screens were only tested from users' logs; the machine the app is made on has one screen.
  The vertical taskbar has been run for real on the test machine (docked left).
- The Bluetooth list hasn't been tried with a real device (the test machine has no Bluetooth). Connecting
  / disconnecting headphones sends commands straight to the Bluetooth audio driver, because Windows has
  no public API for that. If something goes wrong, please send the log file.
- On Windows 11, the network / volume button is recognised by its display name (English and
  Vietnamese Windows).
- The Night Light box writes a CloudStore value with no documentation (format decoded by the community).
  MusicBar doesn't write when it meets something strange.
- Clicking the taskbar makes Windows bring it to the front. MusicBar puts the order back right away, and
  checks again every 250 ms.
- NetEase is an unofficial source. Called too often, NetEase returns nothing but unrelated songs;
  MusicBar then reports no lyrics rather than showing wrong ones, but that also means NetEase
  sometimes "sleeps" for a while. Sending lyrics to LRCLIB is the lasting way to fill out the
  V-pop lyrics library.
- Chinese romanization reads each character with one fixed sound, so characters with several sounds
  (长, 地, 得, 行…) sometimes come out wrong. Japanese kanji needs Windows with Japanese installed
  (the machine the app is made on doesn't have it, so that part was only tried on made-up data).
- The battery reactions haven't been tried on a real laptop (the test machine is a desktop). The
  year-in-review banner was tried with `--recap`; nobody has actually waited until 24 Dec.
- Automatic updates only run from 1.4 onwards: older versions don't know how to ask GitHub.
- The brightness bar was only tried on a desktop with a screen that doesn't take DDC/CI (the row hid
  itself correctly); the laptop part (through WMI, like Windows) hasn't been tried on a real laptop.
- Win + A is caught with a keyboard hook; MusicBar slips an invisible key in between so Windows doesn't
  open Start when the Windows key is released, the way PowerToys does it.
- Skins run on the graphics card (pixel shader 3.0, or Direct3D 11 for big skins). Machines without
  Direct3D 11 (some virtual machines, Remote Desktop) only use pixel shader 3.0, and skins too big
  won't run; machines with only software graphics only run older shaders, and long skins may not
  compile; then MusicBar keeps the progress bar style already chosen.
- Reading VLC uses VLC's own web interface: MusicBar turns it on in VLC's settings file (`vlcrc`,
  keeping a copy as `vlcrc.musicbar-backup`), listening only on this machine (127.0.0.1), port 47328,
  with a random password; a port or password you set yourself is kept. VLC reads that file when it
  starts, so open it again once. While another app is playing music, MusicBar prefers that app,
  unless you've pinned VLC.
- Hovering over a YouTube video makes the browser play a preview: MusicBar waits 2.5 seconds to see
  whether the song really changed before changing the lyrics, so clicking to a new song in the browser
  makes the lyrics follow a few seconds late.

## Thanks

[TranslucentTB](https://github.com/TranslucentTB/TranslucentTB) showed the way into the Windows 11
taskbar's XAML background. [LRCLIB](https://lrclib.net) for the lyrics.
[ExplorerPatcher](https://github.com/valinet/ExplorerPatcher) keeps the old-style taskbar alive.
Fonts from [Google Fonts](https://fonts.google.com). Installer built with
[Inno Setup](https://jrsoftware.org/isinfo.php). Skin layers drawn with
[SkiaSharp](https://github.com/mono/SkiaSharp) (Skottie for Lottie) and
[Svg.Skia](https://github.com/wieslawsoltes/Svg.Skia).

## License

[MIT](LICENSE). The bundled fonts use the SIL Open Font License; their licenses are in
`Assets/Fonts/licenses` next to the app. The pinyin table comes from Unicode's Unihan database,
its license is in `Assets/Data/licenses`, along with the licenses for Skia, SkiaSharp and Svg.Skia.

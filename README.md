<p align="center"><img src="docs/img/pip.webp" width="150" alt="Pip, a round coral clock with two white eyes"></p>
<h1 align="center">Simple Timer</h1>
<p align="center">Type a time. Get to work.<br><a href="https://sbodine-lab.github.io/simple-timer/">See it in action</a> · <a href="https://github.com/sbodine-lab/simple-timer/releases/latest/download/Simple-Timer.zip">Download for Mac</a></p>

A small Mac timer that floats over your windows. Pip, the round one, can bring you back when you drift off.

- **Type it any way you like.** `25`, `1h 30m`, `until 3pm` or `25 outline the essay`.
- **Pip brings you back.** Open YouTube during a timer and Pip asks if it's for this. Say no and Pip carries your mouse pointer back to your work. Move the mouse and Pip lets go. This is off until you turn it on.
- **Block the sites you waste time on.** Open one and your own reminder takes its place, whenever Simple Timer is open or only during timers.
- **Two extra themes every week.** They come on top of the eight that are always there and change every Monday. Use one for a session of 10 minutes or more that week and you keep it.
- **You can't knock Pip over.** Tap Pip or pick Pip up and let go. Pip always rocks back upright.
- **Your sessions build a town.** Work for 10 minutes or more and a building goes up. Longer sessions build bigger ones. It's night in the town when it's night for you, and the seasons change too.
- **Pip counts the days to your deadlines.** Type one in or let Pip find them in your calendar.

You don't need an account and there are no ads or tracking. Nothing leaves your Mac.

## Install

You need macOS 14 or newer.

1. [Download it](https://github.com/sbodine-lab/simple-timer/releases/latest/download/Simple-Timer.zip), open the zip and drag Simple Timer into Applications.
2. Open it once. Your Mac will say it can't check the app. Click Done.
3. In System Settings, open Privacy & Security, scroll down and click Open Anyway. The button is there for about an hour after step 2.

The warning is there because Simple Timer isn't registered with Apple. That costs money every year, and this is free.

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`), not Xcode. An app you build yourself opens without the warning.

```
git clone https://github.com/sbodine-lab/simple-timer.git
cd simple-timer
./build.sh
open "build/Simple Timer.app"
```

- `./build.sh all` makes one app for Apple silicon and Intel.
- `./test.sh` checks everything that has no window, like reading times.
- `./test.sh app` opens the app, uses it and presses everything.
- `./test.sh all <folder>` runs every check and saves a picture of every page and theme. The top of the file lists the rest.

## What it asks your Mac for

Only if you turn these on:

- **Your browser**, so Simple Timer can read the web addresses of your tabs, to bring you back to work and to block sites. It never reads what's on the pages. Works with Chrome, Safari, Edge, Brave, Arc, Vivaldi and Dia, not Firefox.
- **Your calendar**, so Pip can find deadlines in it.

## Where things are

| | |
| --- | --- |
| **The app** | |
| `App.swift` | Starting up, and what each action does |
| `Menus.swift`, `HotKeys.swift` | The menu bar, right-click and Dock menus, and the Control-Option shortcuts |
| `Backups.swift` | A dated copy of the town each day, the last 14, in `~/Library/Application Support/Simple Timer/Backups` |
| **The timer** | |
| `TimerModel.swift` | Counting, saving and restoring |
| `Understand.swift` | Reads typed times such as "54min and 2sec" |
| `TimerView.swift`, `Controls.swift` | Layout, typing, mouse, scroll and pinch, and the capsule buttons |
| `Backgrounds.swift`, `Look.swift` | The themes on the timer, and what each does to the windows |
| `Weekly.swift` | The two themes of the week, and the ones you kept |
| `Placing.swift` | Where the timer is and how large: snapping, resizing, staying on the screen |
| **The windows** | |
| `Window.swift` | The plain window they all are |
| `Welcome.swift`, `Practice.swift` | The five-page welcome, and the timer to practice on |
| `Today.swift`, `TimeEntry.swift`, `Street.swift` | The home window with Today, Town and Pip, its time field, and the day's plots |
| `SettingsWindow.swift`, `News.swift` | Settings, and What's New |
| `Motion.swift` | The sliding between pages |
| **What they are made of** | |
| `Touch.swift` | Keys, wells, shadows, the accent color, the trackpad |
| `Feel.swift` | Springs and soft entrances |
| `Buttons.swift`, `Tiles.swift` | Everything you press, and everything you pick from |
| `Icons.swift`, `Sounds.swift` | The 3D icons, and the clicks and alarms, which are made in code |
| **Pip and the town** | |
| `Pip.swift` | Pip's moods, how Pip rocks, turns and nods off, and the presents and when each is earned |
| `Game.swift` | Sessions (10 minutes, or 3 for a goal reached; ending early counts), labels, streaks, presents |
| `Aims.swift`, `Deadlines.swift` | Goals ("25 outline the essay") and how long they really take, and the big days coming up |
| `Focus.swift`, `Browser.swift`, `Carry.swift` | Which app or website is in front, asking the browser, and Pip taking the pointer back to your work |
| `Block.swift` | The sites that stay shut, and the page you see instead |
| `Town.swift`, `TownArt.swift` | The living island, and its pictures |
| `Weather.swift`, `Holiday.swift` | Time of day, seasons and the moon, and each holiday with its greeting and outfit |

All of these are in `Sources`. The checks are in `Tests`. `Art/make-icons.py` and `Art/make-town.py` render the pictures in Blender (`~n` is night, `~s` snow, `~sn` both), and `build.sh` turns the town into small HEIC files.

## How it feels

The pictures are small clay things under one lamp, so everything you press belongs to the same world. Not glass.

- Light comes from above, and nearer means a longer, softer shadow. Fields are pressed into the page, and each page has one thick key in the theme's accent.
- Down is instant, up is a spring. Words never move.
- Buttons and tiles only move when you point at them or press them. Pip and the town also move on their own.
- For a new button, subclass `SoftButton` and give it a `Thing`, `QuietFace` or `KeyCap` from `Touch.swift`. `Pill` is the shortest example. To pick from pictures, use `StandingButton` in `Tiles.swift`.

## Good to know

- Writing words for the app or the page? Read [VOICE.md](VOICE.md) first.
- The town and the icons were made in Blender by the scripts in `Art`, and every sound is made in code. Jingle Bells is an old tune that belongs to everyone.
- The town and the timers on the website are drawn by the app itself: run `Art/page/make.sh` after changing them.
- Every version starts at the top of `CHANGELOG.md`. The app takes its version from there.
- Buttons act when pressed, not after release, and sounds play on their own queue, so a click never waits.
- The tests keep their own settings. They never look at your screen, move your pointer or touch your town.
- Blocking changes nothing on the Mac. While a browser is in front, Simple Timer checks its tabs about once a second and sends blocked ones to a page in `~/Library/Application Support/Simple Timer/Blocked`. With the app closed, nothing is blocked.
- Every theme but Classic is flat color with at most one extra touch, like Horizon's sun. Leave Classic as it is. A new one needs a case and a name in `Theme`, its colors in `Backgrounds.swift` and those of the windows in `Look.swift`. One that is always there also goes in `Theme.originals`. Weekly ones go in a set in `Weekly.swift` and in `pairs` in `docs/page.js`. For its picture on the website, add it to the list in `Art/page/main.swift` and run `Art/page/make.sh`.

## License

[MIT](LICENSE). Take it and make it yours.

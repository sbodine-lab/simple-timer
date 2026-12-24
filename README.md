<p align="center"><img src="docs/img/pip.webp" width="150" alt="Pip, a round coral clock with two white eyes"></p>
<h1 align="center">Simple Timer</h1>
<p align="center">Type a time. Get to work.<br><a href="https://sbodine-lab.github.io/simple-timer/">See it in action</a> · <a href="https://github.com/sbodine-lab/simple-timer/releases/latest/download/Simple-Timer.zip">Download for Mac</a></p>

A small timer that floats on your screen, and Pip, who helps you finish.

- **Type it any way you like.** `25`, `1h 30m`, `until 3pm`, or `25 outline the essay`.
- **Pip notices.** Open YouTube halfway through and Pip asks if it's for this. Say no, and Pip carries you back. You decide if you want that on.
- **Every session builds your town.** The longer you stay with it, the bigger the building. The town keeps your hours and your seasons.
- **Pip keeps count.** Add a deadline and Pip knows how many days are left.

No account, no ads, no tracking. Nothing leaves your Mac.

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

- **Your browser**, so Pip can see which website is in front during a session. Works with Chrome, Safari and similar.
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
| `Backgrounds.swift` | The themes |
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
| `Pip.swift` | Moods, the slow breath and the hop, presents and when each is earned |
| `Game.swift` | Sessions (10 minutes, or 3 for a goal reached; ending early counts), labels, streaks, presents |
| `Aims.swift`, `Deadlines.swift` | Goals ("25 outline the essay") and the question halfway, and the big days coming up |
| `Focus.swift`, `Browser.swift`, `Carry.swift` | Which app or website is in front, asking the browser, and Pip carrying you back |
| `Town.swift`, `TownArt.swift` | The living island, and its pictures |
| `Weather.swift`, `Holiday.swift` | Time of day, seasons and the moon, and each holiday with its greeting and outfit |

All of these are in `Sources`. The checks are in `Tests`. `Art/make-icons.py` and `Art/make-town.py` render the pictures in Blender (`~n` is night, `~s` snow, `~sn` both), and `build.sh` turns the town into small HEIC files.

## How it feels

The pictures are small clay things under one lamp, so everything you press belongs to the same world. Not glass.

- Light comes from above, and nearer means a longer, softer shadow. Fields are pressed into the page, and each page has one thick coral key.
- Down is instant, up is a spring. Words never move.
- Nothing starts moving because of this. With the pointer still there is nothing to draw.
- For a new button, subclass `SoftButton` and give it a `Thing`, `QuietFace` or `KeyCap` from `Touch.swift`. `Pill` is the shortest example. To pick from pictures, use `StandingButton` in `Tiles.swift`.

## Good to know

- Writing words for the app or the page? Read [VOICE.md](VOICE.md) first.
- The town and the icons were made in Blender by the scripts in `Art`, and every sound is made in code. Jingle Bells is an old tune that belongs to everyone.
- The town on the website is drawn by the app itself: run `Art/page/make.sh` after changing it.
- Every version starts at the top of `CHANGELOG.md`. The app takes its version from there.
- Buttons act when pressed, not after release, and sounds play on their own queue, so a click never waits.
- The tests keep their own settings and never look at your screen or touch your town.

## License

[MIT](LICENSE). Take it and make it yours.

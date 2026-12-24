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
- `./test.sh` checks the timer logic.
- `./test.sh ui` opens the app for a moment and presses every button and shortcut.
- `./test.sh gallery <folder>` saves a picture of every state in every theme.
- `./test.sh sounds <folder>` writes every sound to a file.

## What it asks your Mac for

Only if you turn these on:

- **Your browser**, so Pip can see which website is in front during a session. Works with Chrome, Safari and similar.
- **Your calendar**, so Pip can find deadlines in it.

## Where things are

| File | What it does |
| --- | --- |
| `Sources/TimerModel.swift` | Counting, reading typed times, saving and restoring |
| `Sources/App.swift` | The window, focus, snapping, resizing, what each action does |
| `Sources/TimerView.swift` | Layout, typing, mouse, scroll and pinch |
| `Sources/Backgrounds.swift` | The themes |
| `Sources/Controls.swift` | The capsule buttons |
| `Sources/Menus.swift` | Menu bar, right-click and Dock menus |
| `Sources/Sounds.swift` | Clicks and the five alarms, generated in code |
| `Sources/HotKeys.swift` | Control-Option shortcuts |
| `Sources/Welcome.swift` | Small parts the welcome is made of |
| `Sources/Pip.swift` | Pip the round clock: moods, the slow breath and the hop, presents and when each is earned |
| `Sources/Focus.swift` | Staying on task: which app or website is in front, and what to do about it |
| `Sources/Understand.swift` | Reads typed times such as "54min and 2sec" |
| `Sources/Aims.swift` | Goals: something to finish ("25 outline the essay"), the question halfway, moving on when stuck, how long things take next to the guess |
| `Sources/Carry.swift` | Pip carrying you back to the app or tab you were working in |
| `Sources/Deadlines.swift` | Deadlines, typed or picked from the Mac's calendar |
| `Sources/News.swift` | What's New, About. Add every version to the top of `CHANGELOG.md`; `test.sh ui` checks it matches `build.sh` |
| `Sources/Backups.swift` | A dated copy of the town each day, the last 14, in `~/Library/Application Support/Simple Timer/Backups` |
| `Sources/Town.swift` | The living island: weather and time of day, buildings, roads, visitors, zoom and pan |
| `Sources/Holiday.swift` | The holidays: when each one is, its greeting, outfit and decorations |
| `Sources/Feel.swift` | Springs, soft entrances and buttons that give a little |
| `Art/make-town.py` | Renders every town piece in Blender to `Art/town` (day, `~n` night, `~s` snow, `~sn` both). `build.sh` turns them into small HEIC files |
| `Sources/Motion.swift` | The sliding between Today, Town and Pip |
| `Sources/Game.swift` | The day's sessions, finished sessions (10 minutes, or 3 for a goal reached; ending early counts), labels, streaks (one day off in seven is free), the town, presents |
| `Art/make-icons.py` | Renders the 3D icons with Blender into `Art/icons` |
| `Sources/Icons.swift` | Loads those icons |
| `Sources/Tour.swift` | The five-page welcome, with something to do on every page |
| `Sources/Today.swift` | The home window: Today, Town and Pip |
| `Sources/Setup.swift` | The settings window |
| `Sources/Settings.swift` | Window place |

## Good to know

- Writing words for the app or the page? Read [VOICE.md](VOICE.md) first.
- The town and the icons were made in Blender by the scripts in `Art`, and every sound is made in code. Jingle Bells is an old tune that belongs to everyone.
- The town on the website is drawn by the app itself: run `Art/page/make.sh` after changing it.
- Add every version to the top of `CHANGELOG.md`.

## License

[MIT](LICENSE). Take it and make it yours.

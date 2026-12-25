<p align="center"><img src="docs/img/pip.webp" width="150" alt="Pip, a round coral ball with two white eyes"></p>
<h1 align="center">Pip the Timer</h1>
<p align="center">Type a time. Get to work.<br><a href="https://sbodine-lab.github.io/pip-the-timer/">See it in action</a> · <a href="https://github.com/sbodine-lab/pip-the-timer/releases/latest/download/Pip-the-Timer.zip">Download for Mac</a></p>

A free Mac timer that floats over your windows, with Pip, a ball who can carry your mouse pointer back to work when you wander off.

- **Type it any way you like.** `25`, `1h30`, `until 3pm` or `25 outline the essay`.
- **Pip can bring you back.** Open YouTube during a timer and he asks if it’s for this. Say no, or don’t answer, and he carries your pointer back to your work. Move the mouse and he lets go. This is off until you turn on “Keep me on task” in Settings.
- **Block the sites that pull you in.** Open one and you see your own reminder instead. Block them whenever the app is open, or only during timers.
- **Pip saves the news for breaks.** Pick topics and he brings you up to five real headlines, each with its source and a link. There are none until you pick.
- **Work builds a town.** Finish a session of 10 minutes or more and a building goes up. Longer sessions build bigger ones. The town changes every month, and it’s night there when it’s night for you.
- **You get presents for finishing your work.** Most have two things in them. Pick one for Pip, and the other turns up again later.
- **Two extra themes every week.** They change on Monday. Finish a session with one and you keep it.
- **Pip counts the days to your deadlines.** Type one in, or let him find them in your calendar.

There’s more, but it’s better if you find it yourself. The code gives all of it away.

You don’t need an account, and there are no ads or tracking. Pip only goes online for headlines, and only if you pick topics. The news sites see a visit from your Mac, like any other, and nothing else about you. Your work, your town, your sites and your calendar stay on your Mac.

## Install

You need macOS 14 or newer.

1. [Download it](https://github.com/sbodine-lab/pip-the-timer/releases/latest/download/Pip-the-Timer.zip), open the zip and drag Pip the Timer into Applications.
2. Open it once. Your Mac will say it can’t check the app. Click Done, not Move to Trash.
3. In System Settings, open Privacy & Security, scroll down and click Open Anyway. The button is there for about an hour. Your Mac may ask for your password.

The warning is there because Pip the Timer isn’t registered with Apple. That costs money every year, and this is free.

If you had Simple Timer, your town, sessions and settings come along. Open the new app once, then put the old one in the Trash.

## Build it yourself

You need Apple's Command Line Tools (`xcode-select --install`), not Xcode. An app you build yourself opens without the warning.

```
git clone https://github.com/sbodine-lab/pip-the-timer.git
cd pip-the-timer
./build.sh
open "build/Pip the Timer.app"
```

- `./build.sh all` makes one app for Apple silicon and Intel.
- `./test.sh` checks everything that has no window, like reading times.
- `./test.sh app` opens the app, uses it and presses everything.
- `./test.sh all <folder>` runs every check and saves a picture of every page and theme. The top of the file lists the rest.

## What it asks your Mac for

Only if you turn these on:

- **Your browser**, so Pip can read the web addresses of your tabs, to bring you back to work and to block sites. He never reads what’s on the pages. It works with Chrome, Safari, Edge, Brave, Arc, Vivaldi and Dia, but not Firefox.
- **Your calendar**, so Pip can find deadlines in it.

Pip can also tell when your microphone or camera is on. That’s how he guesses you’re on a call. Your Mac doesn’t ask you about this one. He only knows whether they’re on, and can’t hear or see anything.

## Where things are

| | |
| --- | --- |
| **The app** | |
| `App.swift` | Starting up, and what each action does |
| `Menus.swift`, `HotKeys.swift` | The menu bar, right-click and Dock menus, and the Control-Option shortcuts |
| `Backups.swift` | A dated copy of the town each day, the last 14, in `~/Library/Application Support/Pip the Timer/Backups` (moved from the old Simple Timer folder on first launch) |
| **The timer** | |
| `TimerModel.swift` | Counting, saving and restoring |
| `Understand.swift` | Reads typed times such as "54min and 2sec" |
| `TimerView.swift`, `Controls.swift` | Layout, typing, mouse, scroll and pinch, and the capsule buttons |
| `Backgrounds.swift`, `Look.swift` | The themes on the timer, and what each does to the windows |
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
| `Pip.swift`, `Finish.swift` | Who Pip is, his moods, the rock, the turn, nodding off, and how he takes the end of a session |
| `Game.swift` | Sessions (10 minutes, or 3 for a goal reached; ending early counts), labels, streaks |
| `Kinds.swift`, `Names.swift` | The kinds of work and their buildings, and what you and the town are called |
| `Presents.swift` | What Pip has, and what he has on |
| `Present.swift`, `Wardrobe.swift` | The box with its two things to pick from, and the page where you dress him |
| `Soon.swift`, `Postcard.swift` | What is near, a record on the day it happens, and the picture of a month |
| `Aims.swift`, `Deadlines.swift` | Goals ("25 outline the essay") and how long they really take, and the big days coming up |
| `Focus.swift`, `Browser.swift`, `Carry.swift` | Which app or website is in front, asking the browser, and Pip taking the pointer back to your work |
| `Places.swift` | The list of places people drift to, what they are called, and which part of a site is work |
| `Calls.swift` | Whether you are on a call |
| `Thoughts.swift` | A thought to hold, and the short list that gives them back |
| `Weekly.swift` | The two themes of the week, and the ones you kept |
| `Paper.swift`, `Moments.swift` | Headlines on breaks, and the real days such as a Fed decision. |
| `Block.swift` | The sites that stay shut, and the page you see instead |
| `Town.swift`, `TownArt.swift` | The living island, and its pictures |
| `TownWorld.swift` | How the town of each month is laid out |
| `Weather.swift`, `Holiday.swift` | Time of day, seasons and the moon, and each holiday with its greeting and outfit |

All of these are in `Sources`. A few files are left out here, because their names give something away. The checks are in `Tests`. `Art/make-icons.py` and `Art/make-town.py` render the pictures in Blender (`~n` is night, `~s` snow, `~sn` both), and `build.sh` turns the town into small HEIC files.

## Surprises

A lot of this app is there to be found, so the app never gives it away. It says that something is near, never what. Lists show only what someone already has, with no count of the rest, no gray shapes and no locks. Please keep it that way, and keep it out of this file and the changelog too.

## What goes online

Only the headlines, and only if you pick topics for them. Without topics the app never goes online.

- With topics picked, it asks the news sites for their public feeds when a break starts or you open the paper. Never during a session, and each feed at most once an hour.
- The sites see a visit from your internet address, by "NewsReader/1.0". No cookies, no account, nothing about you or what you work on.
- Headlines are kept only while the app is open. A click opens the article in your browser.
- Your town, goals, calendar, tabs and settings stay on your Mac.

## How it feels

The pictures are small clay things under one lamp, so everything you press belongs to the same world.

- Light comes from above, and nearer means a longer, softer shadow. Fields are pressed into the page, and each page has one thick key in the theme's accent.
- Down is instant, up is a spring. Words never move.
- Nothing starts moving because of this. With the pointer still there is nothing to draw.
- For a new button, subclass `SoftButton` and give it a `Thing`, `QuietFace` or `KeyCap` from `Touch.swift`. `Pill` is the shortest example. To pick from pictures, use `StandingButton` in `Tiles.swift`.

## Good to know

- The bar moves once a second and the words redraw only when they change.
- Buttons act when pressed, not after release. Only the pages of the home window slide, on the screen's own clock. They share one height because resizing a window cannot be made smooth.
- A flag on a home means its goal was reached. "Goal" is only used for those; a day has sessions.
- `./test.sh sounds <folder>` writes every sound to a file. Clicks are soft, dry taps. Only a finished session, a finished day and the alarm have notes.
- Start is tock, tick and pause is tick, tock. `damping` in `Sounds.swift` is what makes them wood, and each click has 4 to 10 takes so it never repeats exactly.
- Pip has only eyes; they carry every mood (`eyes` in `Art/make-icons.py`). Pip is a plain ball.
- Sounds play on their own queue, so a click never waits for the speakers.
- Who Pip is, and what Pip would and wouldn't do, is in `VOICE.md`. The rock and the turn are `rock` and `lap` in `Pip.swift`; `./test.sh moves D` draws them frame by frame.
- On the timer the only animations are the glow, one hop when Pip asks something and one turn when time is up. In the big windows Pip breathes slowly, which the screen does by itself (0.1% of a core).
- Settings live under `local.simpletimer`.
- The icon is Pip (`Art/icons/head.png`) and is drawn by `make-icon.swift`; see the top of that file.
- Clicking the icon always calls `openHome` in `App.swift`: the welcome until it is finished, then Today. Open with `--quiet` to start without a window.
- Staying on task reads the address of the front tab in Chrome or Safari with one Apple Event, which macOS asks about once per browser and again after each new build (the app is signed without a developer account). Chrome tab groups are not visible to other apps. Tests never look at the real screen (`focus.looks` and `blocker.looks` are false) and never move the real pointer (`StillHands`).
- Pip moves the pointer with `CGWarpMouseCursorPosition`, which needs no permission, and lets go when the Mac reports a hand on the mouse or a key, when a call begins, or when the reason is gone.
- Every time Pip wants the pointer, `Carrier.moment` decides: never on a call or once the reason is gone, and only after your hands have been still for a moment. `Tests/WorkTests.swift` plays all of it with a pretend clock, hands and screen, and its windows never appear.
- `standing` in `App.swift` is the building this session already has. More time makes it bigger (`Game.grow`) instead of building another.
- Blocking works while the app is open: it looks at the tabs about once a second while a browser is in front, and sends a blocked one to a page in `~/Library/Application Support/Pip the Timer/Blocked`. Nothing on the Mac is changed, so with the app closed or deleted nothing is blocked. Chrome's family and Safari only, not Firefox.
- A theme is flat color with at most one idea, and Classic is never changed. A new one needs a case in `Theme`, its colors in `Backgrounds.swift` and those of the windows in `Look.swift`. Old names go to the closest one in `Theme.named`. The weekly ones also go in a set in `Weekly.swift`, and the set in its table of months. `./test.sh sheets <folder>` draws them side by side.
- The website is plain HTML, CSS and JavaScript in `docs`, with nothing to build. After changing Pip's pictures run `python3 Art/page/cut.py`, after changing the town's `python3 Art/page/town.py`. Its themes, weeks and months are in `docs/js/clock.js` and `docs/js/spoilers.js` and have to match the app.
- Every version starts at the top of `CHANGELOG.md`. The app takes its version from there.

## License

[MIT](LICENSE). Take it and make it yours.

# Speedy Window Manager for Alfred

An [Alfred](https://www.alfredapp.com) workflow that moves and sizes windows with short codes. Type `wm l` and the active window takes the left half. The window directly behind it slides into the right half, and every other window stays where it is. Nothing runs in the background.

![Animated example of two overlapping windows moving into halves, then thirds, and back](docs/demo.gif)

Try it with two windows. Run `wm l` in Alfred for an even split, then `wm ftt` to give the front window two thirds of the display. Run `wm undo` twice to return to your original layout.

## What it does

- **Layouts from short codes:** halves, thirds, two thirds, quarters, corners, sixths, centre, maximise and more.
- **Fill:** when a layout leaves a gap, the window directly behind fills it. Middle layouts fill both sides.
- **Displays:** `wm md` sends the window to another display, with or without a layout (`wm md l`). `wm mdas` swaps every window between your two displays.
- **Switch:** `ws` brings any window to the front without moving it.
- **Undo:** puts back every window the last action moved, up to 20 steps.
- **Alfred Remote:** a page of tiles for your iPhone or iPad.

It talks to windows directly through macOS Accessibility, so moves feel instant. The `wm` list answers in about 6 ms per keystroke.

## Requirements

- macOS 14 Sonoma or later
- [Alfred](https://www.alfredapp.com) 5 or later with the Powerpack
- Accessibility access for Alfred: System Settings › Privacy & Security › Accessibility › turn on Alfred
- Apple's Command Line Tools, to compile the tool on first run. If they're missing, the workflow tells you. To install them:

  ```
  xcode-select --install
  ```

## Install and first run

1. Download `Speedy-Window-Manager.alfredworkflow` from the [latest release](https://github.com/ShowerThoughtAlchemist/alfred-speedy-window-manager/releases/latest).
2. Double-click it and click **Import** in Alfred.
3. Type `wm`. The first time, Alfred shows "Setting up Speedy Window Manager…" for 10 to 20 seconds while the tool compiles. After that it starts at once.

The workflow ships as Swift source, not a prebuilt program, so there's nothing unsigned to trust and you can read every line. Nothing is downloaded at run time. The compiled tool lives in Alfred's workflow data folder and is rebuilt only when the workflow is updated.

## `wm`, `wp`, `ws` and `md`

The keywords stand for **w**indow **m**ove, **w**indow **p**ush and **w**indow **s**witch. `md` is **m**ove **d**isplay.

| Type | What moves | Everyone else |
|---|---|---|
| `wm` + code | The active window goes to that spot | The window directly behind fills the gap |
| `wp` + code | Only the active window ("push") | Stays put |
| `ws` | Nothing: the window you pick comes to the front and becomes active | Stays put |
| `wm md` | The active window goes to another display | The window behind fills the display you left |

In `wm`, the key you press with Return changes what happens:

- **Return:** place the window and fill the gap.
- **⌘Return:** choose which window fills the gap from a list. With only one other window on the display, it fills straight away.
- **⌥Return:** move only the active window, the same as `wp`.

A common pattern: `ws` to bring a buried window forward, then `wm` or `wp` to put it in place.

## Quick reference

Type `wm`, a space and the code. Type `wm ?` (or `wm help`) to open the [User Guide](docs/User-Guide.md) from Alfred. Where a code's letters aren't simply the initials of its name, Alfred spells them out in brackets, e.g. `(mdvs = move display, visible, swap)`. The User Guide has [the pattern behind the codes](docs/User-Guide.md#the-pattern-behind-the-codes).

| Type | The active window goes to | The gap is filled by |
|---|---|---|
| `wm l` / `wm r` | Left / right half | The window behind: right / left half |
| `wm ft` / `wm ct` / `wm lt` | First / centre / last third | `ft`: right two thirds. `lt`: left two thirds. `ct`: both sides\* |
| `wm ftt` / `wm ctt` / `wm ltt` | First / centre / last two thirds | `ftt`: last third. `ltt`: first third. `ctt`: both sides\* |
| `wm lq` / `wm lqq` / `wm lqqq` | Left quarter / second quarter / left three quarters | `lq`: right three quarters. `lqqq`: right quarter. `lqq`: both sides\* |
| `wm rq` / `wm rqq` / `wm rqqq` | Right quarter / third quarter / right three quarters | `rq`: left three quarters. `rqqq`: left quarter. `rqq`: both sides\* |
| `wm tl` `tr` `bl` `br` | Top-left / top-right / bottom-left / bottom-right quarter | – |
| `wm up` / `wm dwn` | Top / bottom half, keeping its width | The other half, same width |
| `wm c` | Centre, same size | – |
| `wm cp` | Centre Prominently: centred, a little above the middle | – |
| `wm am` | Almost maximise: 90% of the screen, centred | – |
| `wm max` | Maximise | – |
| `wm mh` | Maximise height: full height, same width and place | – |
| `wm nd` / `wm pd` | Next / previous display, same relative place and size | – |
| `wm md` | Another display, full size. With 3+ displays, pick one from a list | The window behind fills the display you left |
| `wm mdl` `mdr` `mdu` `mdd` | The display to the left / right / above / below | The window behind fills the display you left |
| `wm md l`, `wm mdr ltt`… | Any layout code after `md`: that layout on the new display | The top window there takes the rest. The window behind fills the display you left |
| `wm mdv` / `mdvs` / `mdvm` | Every window you can see on this display, layout scaled to fit | Windows you can see there: `mdv` leaves them underneath, `mdvs` swaps them over here, `mdvm` sends them to the Dock |
| `wm mda` / `mdas` / `mdam` | Every window on this display, layout scaled to fit | Every window there: `mda` leaves them underneath, `mdas` swaps them over here (a full swap), `mdam` sends them to the Dock |
| `wm vm` / `wm vm mail` | Lists minimised windows (add a word to filter by app or title). Return brings one back | – |
| `wm undo` | Puts back every window the last action moved | – |
| `wm top half` / `wm bottom half` | Top / bottom half, full width | The other half |
| `wm centre half` | The middle half | Both sides\* |
| `wm sixth` | Six sixths: Top Left Sixth to Bottom Right Sixth | – |
| `wm smaller` / `wm bigger` | 30 px smaller / bigger; edges against the screen stay there | – |
| `wm move left` / `right` / `up` / `down` | That edge of the screen, same size | – |
| `wm minimise` | The Dock | – |
| `wm tile` | Tile All Windows: every window on this display in a grid | – |
| `wm cascade` | Cascade All Windows, or Cascade Active App for this app's windows | – |

\* Middle layouts leave a gap on each side. The window directly behind takes the right side and the next one back takes the left.

- `wp` takes every code above, e.g. `wp tr`, `wp ltt`, `wp mdr`.
- Named actions (the rows without a short code) match any word of their name, in any spelling: centre or center, maximise or maximize.
- On a portrait display, thirds and two thirds run top to bottom.

## Moving several windows at once

Two letters after `md` pick the group: `v` for the windows you can see, or `a` for all of them. Then nothing (the windows already there stay underneath), `s` to swap them, or `m` to send them to the Dock. These work the same in `wm` and `wp`, and `wm swap` lists both swaps.

| | Theirs stay underneath | Swap | Theirs go to the Dock |
|---|---|---|---|
| **Windows you can see** | `mdv` | `mdvs` | `mdvm` |
| **All windows** | `mda` | `mdas` | `mdam` |

`wp mdv` moves every window you can see to your other display. Each one keeps its place and size relative to the screen, so a split stays a split. Windows already on that display stay underneath.

![wp mdv: two windows from the laptop land on the external display in the same layout](docs/images/wp-mdv.gif)

`wp mdvs` swaps the windows you can see on the two displays. `wp mdvm` sends the other display's visible windows to the Dock instead.

![wp mdvs: the two displays swap their visible windows](docs/images/wp-mdvs.gif)

`wp mda` moves every window on the display, including the ones you can't see. `wp mdas` swaps every window on the two displays, so both sets trade places completely. `wp mdam` sends every window already on the other display to the Dock.

| `wp mdv` | `wp mda` |
|---|---|
| ![wp mdv leaves the hidden window behind](docs/images/wp-mdv-leave.gif) | ![wp mda takes every window](docs/images/wp-mda.gif) |

**Full swap.** Run `wp mdas` to exchange both layouts. Run `wm undo` to put them back.

![Animated example of four windows swapping between a laptop and an external display and returning](docs/images/wp-mdas.gif)

## Layouts at a glance

**A** is the active window, **B** the window directly behind it, **C** the next one back.

```
 wm l              wm r
┌──────┬───────┐  ┌──────┬───────┐
│  A   │   B   │  │  B   │   A   │
└──────┴───────┘  └──────┴───────┘

 wm ft             wm ct             wm lt
┌────┬─────────┐  ┌────┬────┬────┐  ┌─────────┬────┐
│ A  │    B    │  │ C  │ A  │ B  │  │    B    │ A  │
└────┴─────────┘  └────┴────┴────┘  └─────────┴────┘

 wm ftt            wm ctt            wm ltt
┌─────────┬────┐  ┌──┬────────┬──┐  ┌────┬─────────┐
│    A    │ B  │  │C │   A    │B │  │ B  │    A    │
└─────────┴────┘  └──┴────────┴──┘  └────┴─────────┘

 wm lq             wm lqq            wm lqqq
┌───┬──────────┐  ┌───┬───┬──────┐  ┌──────────┬───┐
│ A │    B     │  │ C │ A │  B   │  │    A     │ B │
└───┴──────────┘  └───┴───┴──────┘  └──────────┴───┘

 wm rq             wm rqq            wm rqqq
┌──────────┬───┐  ┌──────┬───┬───┐  ┌───┬──────────┐
│    B     │ A │  │  C   │ A │ B │  │ B │    A     │
└──────────┴───┘  └──────┴───┴───┘  └───┴──────────┘

 wm tl/tr/bl/br    wm max            wm am
┌──────┬───────┐  ┌──────────────┐  ┌──────────────┐
│  tl  │  tr   │  │              │  │ ┌──────────┐ │
├──────┼───────┤  │      A       │  │ │    A     │ │
│  bl  │  br   │  │              │  │ └──────────┘ │
└──────┴───────┘  └──────────────┘  └──────────────┘
```

## Undo

Each action is one Undo step: the window you placed plus every window that filled a gap, made room, was minimised or came back from the Dock. `wm undo`, or the Undo tile on the Remote page, puts them all back. Run it again to go further back, up to 20 steps. With nothing left to undo, you hear a short low "nope" sound.

## Alfred Remote

In Alfred's preferences, open the **Remote** tab, click **+** at the bottom of the page list and choose **Speedy Window Manager** under Workflows. The page is five tiles wide:

| Row | Tiles |
|---|---|
| Arrange | `l` · `ftt` · `ctt` · `ltt` · `r` |
| Push | `wp l` · `wp ftt` · `wp ctt` · `wp ltt` · `wp r` |
| Move display | `md` · `md l` · `md ctt` · `md r` · Undo |
| Switch | Back 1 · Back 2 · Back 3 · Back 4 · Back 5 |
| Whole screen | `c` · `am` · Maximise · Minimise · Unminimise |

- Arrange and move tiles work like Return: the window behind fills the gap.
- Push tiles move only the active window.
- **Back 1** brings forward the window you used before this one, so tapping it again flips between your last two windows. **Back 2** is the one before that, and so on.
- **Unminimise** reopens the window you minimised last, or any minimised window.
- A tile with nothing to act on plays the "nope" sound.
- With three or more displays, the `md` tiles go to the next display, left to right, rather than opening a list on the Mac.

## Settings

In Alfred, open the workflow and click **Configure Workflow**.

- **3+ displays** (on by default): with three or more displays, `wm md` shows a list of displays named Left, Right, Top and Bottom. Off: `wm md` moves to the next display, left to right. With two displays, `md` always goes straight to the other one.
- **Stage Manager** (off by default): tick it if you use Stage Manager, so windows leave room for its strip of recent apps.
- **Leave space for the Dock** (default: only when the Dock stays visible): macOS keeps the Dock's strip clear even when the Dock hides itself. By default, windows use that strip when the Dock hides, so they reach the edge of the screen. Choose Always to keep it clear, or Never to ignore the Dock.
- **When it won't fit** (Give way a little, by default): some apps won't go below or above a certain size. When the window filling the gap can't fit, the window you placed can **give way a little** (up to the percentage below), **always give way**, or **keep my layout**, in which case the other window sits partly underneath yours.
- **Give way up to (%)** (25 by default): how far the window you placed may end up from the size you asked for. 25 lets a half become anything from 37.5% to 62.5% of the screen.
- **Faster picker (test)** (off by default): opens the ⌘ fill list and the display list through Alfred's own link instead of AppleScript.

If you use [Rectangle](https://github.com/rxhanson/Rectangle) and have set a window gap there, Speedy Window Manager uses the same gap. Rectangle doesn't need to be installed or running.

## Limits

- Full-screen windows are left alone.
- When a command can't act (no window in front, a full-screen window, an app that doesn't answer), you hear the "nope" sound. A line saying why goes to `trouble.log` in the workflow's cache folder (`~/Library/Caches/com.runningwithcrayons.Alfred/Workflow Data/com.showerthoughtalchemist.speedy-window-manager/`). It holds app names and window sizes only, and is handy to paste into a bug report.
- If a sheet, popup or bubble is in front (a save dialog, a browser's address-bar list), the command acts on the window it belongs to.
- `ws`, the ⌘ fill list and the Back tiles see windows on the current Space only.
- Some apps set a minimum or maximum window size. When the window filling the gap can't fit, the window you placed gives way by up to 25% of its size, so a half may come out a little more or less than half. Past that, the other window sits partly underneath yours. Both are in Settings.
- A middle layout (`ct`, `ctt`, …) on a window that can't be that narrow keeps it centred.
- ⌘ on a middle layout fills the right side from the list; the left side stays empty.
- `wp` and ⌥ with `md` and a layout (`wp md l`): the display you left stays as it is, but the top window on the new display still takes the rest.

## Build from source

```
./build.sh         # builds dist/Speedy-Window-Manager.alfredworkflow
./build.sh check   # compiles the Swift source, lints the plists and runs the tests
```

## Versions

What changed in each version is in the [changelog](CHANGELOG.md).

## Support

Speedy Window Manager is free. If it saves you time, you can [buy me a coffee on Ko-fi](https://ko-fi.com/showerthoughtalchemist).

## Credits

Window layouts are based on [Rectangle](https://github.com/rxhanson/Rectangle) by Ryan Hanson, used under the MIT licence. Code adapted from Rectangle keeps its MIT notice in `workflow/wmtool.swift`. Thanks to Rectangle for years of reliable window logic.

## Licence

MIT © ShowerThoughtAlchemist. See [LICENSE](LICENSE).

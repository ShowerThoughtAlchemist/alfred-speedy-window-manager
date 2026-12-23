# Speedy Window Manager: User Guide

Arrange the active window via the `wm` keyword: type `wm`, a space, then a short code, and press <kbd>↩&#xFE0E;</kbd>. Open this guide from Alfred with `wm ?` or `wm help`.

## Try a split screen

Open two windows. In Alfred, run `wm l` to put the front window on the left and fill the right half with the other one. Run `wm ftt` to widen the first window. One `wm undo` brings back the even split. A second restores the original positions.

![Animated example of moving two windows into halves, then thirds, and back](demo.gif)

## The most useful codes

| Type | What happens |
|---|---|
| `wm l` | Left half. The window behind takes the right half. |
| `wm r` | Right half. The window behind takes the left half. |
| `wm ftt` | First two thirds. Another window takes the last third. |
| `wm ltt` | Last two thirds. Another window takes the first third. |
| `wm am` | Almost full screen, centred. |
| `wm c` | Centre the window, same size. |
| `wm max` | Maximise the window. |
| `wm md` | Send the window to your other display. |
| `wm md l` | Send it to the left half of the other display. |
| `ws` | Pick any window and bring it to the front. |
| `wp tr` | Push only the active window to the top-right quarter. Nothing else moves. |
| <kbd>⌘</kbd><kbd>↩&#xFE0E;</kbd> | Choose which window fills the gap. |
| <kbd>⌥</kbd><kbd>↩&#xFE0E;</kbd> | Place only this window, like `wp`. |
| `wm undo` | Put back every window the last action moved. |

On your phone, the Alfred Remote page has tiles for the most common layouts, pushes and display moves, plus Back tiles for switching. See [Alfred Remote](#alfred-remote).

## The pattern behind the codes

Once you know the letters, you can guess most codes. In Alfred, codes whose letters aren't simply the row's initials say what they stand for in brackets: `(mdvs = move display, visible, swap)`.

- **wm / wp / ws** = window move, window push, window switch: the three keywords.
- **l / r** = left / right. `l` is the left half, `r` the right half.
- **h** = half, at the full width or height of the screen. Say which half first: `th` top, `bh` bottom, `ch` centre. `lh` and `rh` work too, and do the same as `l` and `r`.
- **t** = third. Put **f**, **c** or **l** in front for first, centre or last: `ft`, `ct`, `lt`.
- **tt** = two thirds. Double the t: `ftt`, `ctt`, `ltt`.
- **q** = quarter, starting from a side. `lq` is the left quarter. `lqq` steps one quarter in. `lqqq` is three quarters wide. The same goes from the right: `rq`, `rqq`, `rqqq`.
- **tl / tr / bl / br** = corners: top-left, top-right, bottom-left, bottom-right. Each is a quarter of the screen, so you can add the q if you like: `tlq`, `trq`, `blq`, `brq`.
- **s** = sixth. Top or bottom first, then left, centre or right: `tls`, `tcs`, `trs`, `bls`, `bcs`, `brs`.
- **md** = move display. Add a direction: `mdl` left, `mdr` right, `mdu` up, `mdd` down. Then add any half, third, quarter, corner or sixth if you like: `md l`, `mdr ltt`, `md brq`.
- **md + v / a** = move display, with a group of windows: **v** the visible ones, **a** all of them. A last letter says what happens to the windows already there: **s** swap them over here, **m** minimise them to the Dock, or nothing (they stay underneath). So `mdvs` is move display, visible, swap, and `mdam` is move display, all, minimise.
- **up / dwn** = top or bottom half, keeping the window's width.
- **c** = centre. **cp** = centre prominently. **am** = almost maximise. **max** = maximise. **mh** = maximise height. **nd / pd** = next / previous display.
- **ta** = tile all. **ca** = cascade all. **caa** = cascade active app.
- **vm** = view minimised windows.

## Every code

"Fills the gap" means the window directly behind on that display moves into the space left over. Every other window stays where it is. Press <kbd>⌘</kbd><kbd>↩&#xFE0E;</kbd> to choose a different window.

| Code | What moves where | What fills the gap |
|---|---|---|
| `l` or `lh` | Front window to the left half | A window takes the right half |
| `r` or `rh` | Front window to the right half | A window takes the left half |
| `th` | Top half, full width | A window takes the bottom half |
| `bh` | Bottom half, full width | A window takes the top half |
| `ch` | Centre half | A window takes the right quarter, the next one the left quarter |
| `c` | Centred, same size | Nothing |
| `ft` | First third | A window takes the right two thirds |
| `ct` | Centre third | A window takes the right third, the next one the left third |
| `lt` | Last third | A window takes the left two thirds |
| `ftt` | First two thirds | A window takes the last third |
| `ctt` | Centre two thirds | A window takes the right sixth, the next one the left sixth |
| `ltt` | Last two thirds | A window takes the first third |
| `lq` | Left quarter | A window takes the right three quarters |
| `lqq` | Second quarter from the left | A window takes the right half, the next one the left quarter |
| `lqqq` | Left three quarters | A window takes the right quarter |
| `rq` | Right quarter | A window takes the left three quarters |
| `rqq` | Second quarter from the right | A window takes the right quarter, the next one the left half |
| `rqqq` | Right three quarters | A window takes the left quarter |
| `tl` `tr` `bl` `br` or `tlq` `trq` `blq` `brq` | That corner quarter | Nothing |
| `tls` `tcs` `trs` | Top-left, top-centre or top-right sixth | Nothing |
| `bls` `bcs` `brs` | Bottom-left, bottom-centre or bottom-right sixth | Nothing |
| `up` | Top half, same width | A window takes the bottom half, same width |
| `dwn` | Bottom half, same width | A window takes the top half, same width |
| `am` | 90% of the screen, centred | Nothing |
| `mh` | Full height, same width | Nothing |
| `max` | Maximise | Nothing |
| `cp` | Centre Prominently: centred, a little above the middle | Nothing |
| `vm` | Lists minimised windows; type more to filter (`vm mail`); pick one to bring it back | Nothing |
| `nd` / `pd` | Next / previous display, same relative place and size | Nothing |
| `md` | Other display, full size (see below for 3+ displays) | The window behind fills the old display |
| `mdl` `mdr` `mdu` `mdd` | Display on that side, full size | The window behind fills the old display |
| `md` + code | That half, third, quarter, corner or sixth on the new display | The top window there takes the rest (not after a corner or sixth). The window behind fills the old display. |
| `mdv` `mdvs` `mdvm` `mda` `mdas` `mdam` | Move or swap every visible window, or every window, with the other display (see Moving between displays) | Set by the code |

Every layout has a code. A few actions that aren't layouts don't, so type part of the name: `wm smaller`, `wm bigger`, `wm minimise`, `wm undo`, `wm move left`. Names work for every other row too: `wm bottom half`, `wm sixth`, `wm tile`. Any spelling works: centre or center, maximise or maximize, minimise or minimize.

- **Undo** puts back every window the last action moved (the placed window and any that filled the gap). Run it again to go back further, up to 20 steps. It also undoes Minimise and bringing a window back with `vm`. With nothing left to undo, you hear a short low "nope" sound.
- **Tile All** (`ta`) lays out every window on this display in a grid.
- **Cascade All** (`ca`) fans out every window on this display. **Cascade Active App** (`caa`) does the same for the front app's windows.

## Pictures of the main layouts

Each box is your screen. **A** is the front window. **B** is the window that fills the gap. **C** is the next window back, which takes the other side of a middle layout.

Halves: `l` and `r`

```
 wm l                     wm r
┌───────────┬───────────┐ ┌───────────┬───────────┐
│           │           │ │           │           │
│     A     │     B     │ │     B     │     A     │
│           │           │ │           │           │
└───────────┴───────────┘ └───────────┴───────────┘
```

Thirds: `ft`, `ct`, `lt`

```
 wm ft                    wm ct                    wm lt
┌───────┬───────────────┐ ┌───────┬───────┬───────┐ ┌───────────────┬───────┐
│       │               │ │       │       │       │ │               │       │
│   A   │       B       │ │   C   │   A   │   B   │ │       B       │   A   │
│       │               │ │       │       │       │ │               │       │
└───────┴───────────────┘ └───────┴───────┴───────┘ └───────────────┴───────┘
```

Two thirds: `ftt`, `ctt`, `ltt`

```
 wm ftt                   wm ctt                   wm ltt
┌───────────────┬───────┐ ┌───┬───────────────┬───┐ ┌───────┬───────────────┐
│               │       │ │   │               │   │ │       │               │
│       A       │   B   │ │ C │       A       │ B │ │   B   │       A       │
│               │       │ │   │               │   │ │       │               │
└───────────────┴───────┘ └───┴───────────────┴───┘ └───────┴───────────────┘
```

Quarters from the left: `lq`, `lqq`, `lqqq` (from the right, `rq`, `rqq` and `rqqq` mirror these)

```
 wm lq                    wm lqq                   wm lqqq
┌─────┬─────────────────┐ ┌─────┬─────┬───────────┐ ┌─────────────────┬─────┐
│     │                 │ │     │     │           │ │                 │     │
│  A  │        B        │ │  C  │  A  │     B     │ │        A        │  B  │
│     │                 │ │     │     │           │ │                 │     │
└─────┴─────────────────┘ └─────┴─────┴───────────┘ └─────────────────┴─────┘
```

Corners: `tl`, `tr`, `bl`, `br`

```
┌───────────┬───────────┐
│    tl     │    tr     │
├───────────┼───────────┤
│    bl     │    br     │
└───────────┴───────────┘
```

Sixths: `tls`, `tcs`, `trs`, `bls`, `bcs`, `brs`

```
┌───────┬───────┬───────┐
│  tls  │  tcs  │  trs  │
├───────┼───────┼───────┤
│  bls  │  bcs  │  brs  │
└───────┴───────┴───────┘
```

On a portrait display, thirds and two thirds run top to bottom instead.

## Filling the gap

When a layout leaves one clean gap, the window directly behind on that display fills it. Only those two windows move.

**Minimum and maximum sizes.** Some apps won't go below or above a certain size (System Settings has both). When the filling window can't shrink enough, the window you placed gives way. When it can't grow enough, it sits against the screen edge and your window grows to meet it. Either way, the two meet with no gap and no overlap, so `wm l` might give a little more or less than an exact half.

Windows sit as high as they can. If a window can't reach as far down as its space goes, it stays at the top of that space, right under the menu bar or the window above it. Any space left over ends up at the bottom of the screen, never between two windows.

**Growing into empty space.** Corners (`tl`, `bl`…) and sixths, and any layout with `wp` or <kbd>⌥</kbd><kbd>↩&#xFE0E;</kbd> (where nothing fills the gap), stretch to meet the windows next to them instead of leaving a sliver. An edge only moves if there's a window that way and it's no more than a quarter of the screen away, so `bl` on an empty screen is still the bottom-left quarter.

By default your window gives way by up to 25% of the size you asked for. Past that it stops, and the other window sits partly underneath it (or a gap is left). In the Workflow’s Configuration you can change the 25%, or pick **Always give way** or **Keep my layout** instead.

A window that can't be as narrow as a middle layout (`ct` on Alfred Preferences, say) stays centred where the layout would be.

Middle layouts (`ct`, `ctt`, `lqq`, `rqq`, `ch`) leave a gap on each side. The window directly behind takes the right side and the next one back takes the left. With only one other window on the display, it takes the right side.

## Modifiers

* <kbd>↩&#xFE0E;</kbd> Place the window and fill the gap.
* <kbd>⌘</kbd><kbd>↩&#xFE0E;</kbd> Choose which window fills the gap.
* <kbd>⌥</kbd><kbd>↩&#xFE0E;</kbd> Move only the active window.

With <kbd>⌘</kbd><kbd>↩&#xFE0E;</kbd>:

- A list opens. This display's windows come first, then an "On Another Display" line, then the rest.
- Each row shows the app, the window title, and where the window sits with its size (e.g. "left, 960×1055"), so look-alike windows such as several Terminals are easy to tell apart.
- Pick one and press <kbd>↩&#xFE0E;</kbd>. Press <kbd>esc</kbd> to leave the gap empty.
- With only one other window on this display, there's nothing to choose: it fills the gap straight away.
- On a middle layout (`ct`, `ctt`, `lqq`, `rqq`, `ch`), the list fills the right side. The left side stays empty.

With <kbd>⌥</kbd><kbd>↩&#xFE0E;</kbd>:

- With a layout code, only the front window moves. No fill.
- With `md` and its friends, the window moves but the window behind it does not fill the old display. With a layout (`md l`), the top window on the new display still takes the rest.

## Pushing one window with `wp`

`wp` takes every `wm` code, but only the active window moves. Nothing fills the gap and nothing else changes size. Good for tidying one window into a spot: `wp tr`, `wp ltt`, `wp mdr`. The one exception is `md` with a layout (`wp md l`): the display you left stays as it is, but the top window on the new display still takes the rest.

A common pattern: `ws` to pick a window that's buried, then `wp` and a code to put it where you want it.

## Bringing back minimised windows

Type `wm vm` to list every minimised window. Type more to filter by app or window title (`wm vm mail`). It works with any app: nothing is set up in advance, it reads the minimised windows of every running app each time. Press <kbd>↩&#xFE0E;</kbd> and that window comes back from the Dock as the active window. `wm minimise`, or the Minimise tile on the Remote page, sends a window there.

## The `ws` switcher

Search your other windows via the `ws` keyword. This display's windows come first, then a divider, then other displays. Type to filter by app or window title. Press <kbd>↩&#xFE0E;</kbd> to bring that window to the front. It stays where it is and becomes the active window, so `wm` or `wp` straight after acts on it.

## Moving between displays

**Two displays.** `wm md` sends the front window to the other display, full size. The window that was behind it fills the display you left.

**Three or more displays.** With the setting on (the default), `wm md` opens a list named by where each display sits: Left, Right, Top, Bottom. With it off, `wm md` goes to the next display, left to right. The `md` tiles on the Remote page always go to the next display, so you don't have to pick from a list on the Mac.

**A display on one side.** `mdl`, `mdr`, `mdu` and `mdd` go straight to the display on that side, with no list.

**Add a layout.** Put any half, third, quarter, corner or sixth after the move: `wm md l`, `wm mdr ltt`, `wm md brq`. The window takes that layout on the new display, and the top window already there takes the space left over. Corners and sixths leave the windows there where they are.

**Move or swap several windows at once.** These move a group of windows from the display you're on. Each window keeps its place and size relative to the screen, scaled to fit the new one, and they land on top in the same order. With 3+ displays they pick the display the same way `wm md` does. They work the same with `wm` and `wp`, and `wm swap` lists both swaps.

The letter after `md` picks the group: `v` for the windows you can see (any window showing at least 2.5% of itself), `a` for every window. A last letter says what happens to the windows already on the other display: nothing (they stay underneath), `s` (they swap over here) or `m` (they go to the Dock).

| Code | What moves | Windows already on the other display |
|---|---|---|
| `mdv` | The windows you can see on this display | Stay where they are, underneath |
| `mdvs` | The windows you can see | The ones you can see there come here, keeping their layout (a swap) |
| `mdvm` | The windows you can see | The ones you can see there go to the Dock |
| `mda` | Every window on this display | Stay where they are, underneath |
| `mdas` | Every window on this display | Every one of them comes here, keeping its layout (a full swap) |
| `mdam` | Every window on this display | All go to the Dock |

Undo puts them all back, and brings back any it sent to the Dock.

![wp mdv: two windows from the laptop land on the external display in the same layout](images/wp-mdv.gif)

![wp mdvs: the two displays swap their visible windows](images/wp-mdvs.gif)

For a full swap, run `wp mdas`. It takes the windows behind the visible ones too. Run `wm undo` to reverse the swap.

![Animated example of both layouts changing displays and returning](images/wp-mdas.gif)

**`nd` and `pd`** move the window to the next or previous display and keep its relative place and size. They don't backfill.

## When nothing happens

If a command can't act, you hear a short low "nope" sound instead of silence. That happens when no window is in front, the window is full screen, there's no display in the direction you asked for, or the app doesn't answer.

Each time, one line saying why is added to `trouble.log` in the workflow's cache folder:

```
~/Library/Caches/com.runningwithcrayons.Alfred/Workflow Data/com.showerthoughtalchemist.speedy-window-manager/trouble.log
```

It keeps the last 60 lines, holds app names and window sizes only, and never leaves your Mac. Paste the last few lines into a bug report.

Two things it handles for you:

- **Something small in front.** If a sheet, popup or bubble is in front (a save dialog, a browser's address-bar list), the command acts on the window it belongs to.
- **Windows that change after a display move.** Some apps (Chrome is one) adjust their window a moment after it lands on a display of another size. The workflow looks once more and puts the window back where you asked.

## Alfred Remote

Add the page in Alfred Preferences → Remote → **+** → Workflows → **Speedy Window Manager**.

```
┌──────┬──────┬──────┬──────┬──────┐
│  l   │ ftt  │ ctt  │ ltt  │  r   │   arrange: the window behind fills the gap
├──────┼──────┼──────┼──────┼──────┤
│ wp l │wp ftt│wp ctt│wp ltt│ wp r │   push: only the active window moves
├──────┼──────┼──────┼──────┼──────┤
│  md  │ md l │md ctt│ md r │ undo │   move to the other display, or undo the last action
├──────┼──────┼──────┼──────┼──────┤
│back 1│back 2│back 3│back 4│back 5│   switch windows
├──────┼──────┼──────┼──────┼──────┤
│  c   │  am  │ max  │ min  │unmin │   whole screen, minimise and unminimise
└──────┴──────┴──────┴──────┴──────┘
```

- **Arrange and move tiles** work like the codes: the window directly behind fills the gap.
- **Push tiles** work like `wp`: only the active window moves.
- **Undo** puts back every window the last action moved, including windows that filled a gap. Tap it again to go back further (up to 20 steps).
- **Bottom row:** centre, almost maximise, maximise, minimise (to the Dock) and Unminimise, which reopens the window you minimised last (or any minimised window). If nothing is minimised, you hear the short "nope" sound.
- **Back tiles** switch windows without moving them. Back 1 is the window you used before this one, so tapping it again flips between your last two windows. Back 2 is the one before that, and so on. If there's no window that far back, your Mac plays a short low "nope" sound.

## Workflow’s Configuration

Open the workflow in Alfred and click **Configure Workflow** to set these options.

- **3+ displays** (on by default): shows the display list for `wm md` when you have three or more displays. Off: `wm md` goes to the next display, left to right.
- **Stage Manager** (off by default): tick it if you use Stage Manager, so windows leave room for its strip.
- **Leave space for the Dock** (default: only when the Dock stays visible): macOS keeps the Dock's strip clear even when the Dock is set to hide. By default, windows use that strip when the Dock hides, so layouts reach the edge of the screen. Always keeps the strip clear; Never ignores the Dock.
- **When it won't fit** (Give way a little, by default): what the window you placed does when the window filling the gap can't fit. **Give way a little** (up to the percentage below), **Always give way**, or **Keep my layout**, where the other window sits partly underneath yours.
- **Give way up to (%)** (25 by default): how far the window you placed may end up from the size you asked for. 25 lets a half become anything from 37.5% to 62.5% of the screen.
- **Faster picker (test)** (off by default): opens the <kbd>⌘</kbd><kbd>↩&#xFE0E;</kbd> fill list and the display list through Alfred's own link instead of AppleScript.

If you use [Rectangle](https://github.com/rxhanson/Rectangle) and have set a window gap there, Speedy Window Manager uses the same gap. Rectangle doesn't need to be installed or running.

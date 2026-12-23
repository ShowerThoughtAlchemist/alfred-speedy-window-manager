# Changelog

From 1.0.0 the codes are meant to stay put. The first number goes up only if an existing code changes or goes away, the middle one for new codes, settings or changed behaviour, and the last one for fixes. Versions before 1.0.0 followed `0.feature.fix`.

## 1.1.0 (23 December 2026)

- Every layout now has a short code. All the codes from 1.0.0 still do the same thing.
  - Halves: `bh` for Bottom Half and `ch` for Centre Half, alongside `th`.
  - Sixths: `tls`, `tcs`, `trs`, `bls`, `bcs` and `brs` (top or bottom, then left, centre or right, then s for sixth).
  - `ta` tiles every window, `ca` cascades them all and `caa` cascades the active app's.
- Some layouts have a second spelling, so all the halves can end in h and all the quarters in q: `lh` and `rh` for `l` and `r`, and `tlq`, `trq`, `blq` and `brq` for `tl`, `tr`, `bl` and `br`.
- Corners, sixths and the new halves work after `md` too, such as `wm md brq` for the bottom-right quarter of your other display.

## 1.0.0 (23 December 2026)

- The first stable version: every code in it is meant to stay put.
- New code `th` for Top Half: `wm th` puts the window in the top half and the window behind fills the bottom half. It works with `wp` and after `md` too (`wm md th`). Typing "top half" still finds it.

## 0.5.2 (22 December 2026)

- The workflow's About text, the README and the User Guide now follow Alfred's style guide: Setup first, then Usage, with shortcuts shown as keys. Nothing about how the workflow behaves has changed.

## 0.5.1 (21 December 2026)

- Moving a window to another display with a layout (`wm md l`) no longer risks stopping partway when a window there can't fit its space.
- `wm nd` and `wm pd` play the "nope" sound when there's only one display, like the other display moves.
- The README and User Guide have animated examples of a split and of a full swap.

## 0.5.0 (11 December 2026)

- New code `mdas` swaps every window on the two displays: all of this display's windows go there and all of that display's windows come here, each keeping its layout scaled to the new screen. Undo swaps them back.
- The group moves (`mdv`, `mdvs`, `mdvm`, `mda`, `mdas`, `mdam`) now show in `wm` as well as `wp`. They work the same in both.
- Typing `wm swap` lists both swaps, visible windows first. "Screens", "trade" and "switch" find them too.
- Make Larger is now Bigger and Make Smaller is now Smaller, so `wm big` and `wm sm` find them. "Larger" still works.
- Rows say what their letters stand for when they aren't simply the row's initials, e.g. `mdvs = move display, visible, swap` and `lqq = left, second quarter`. The keywords do too: wm, wp and ws are window move, push and switch.
- When the Dock is set to hide, windows now use the strip macOS kept clear for it, so layouts reach the bottom (or side) of the screen. A new setting, Leave space for the Dock, can keep the strip clear always or never.
- Windows sit as high as they can. A window that can't reach the bottom of its space (an app's maximum height) stays at the top of it, so any space left over is at the bottom of the screen instead of between two windows.
- Corners, sixths, and layouts placed with `wp` or ⌥ grow to meet the windows next to them, so there's no gap between, say, `tl` and `bl`. An edge only grows towards a window, and by no more than a quarter of the screen.

## 0.4.1 (8 December 2026)

- `ws` and the Remote's Back tiles bring forward only the window you pick. Before, every window of that app came forward with it.

## 0.4.0 (7 December 2026)

- New `wp` codes that move a group of windows to the other display, each keeping its layout scaled to the new screen:
  - `wp mdv` moves the windows you can see; windows already there stay underneath.
  - `wp mdvs` swaps the windows you can see on each display.
  - `wp mdvm` moves the windows you can see and sends the ones you could see there to the Dock.
  - `wp mda` moves every window on the display; windows already there stay underneath.
  - `wp mdam` moves every window and sends every window already there to the Dock.
- Undo puts the whole group back.

## 0.3.2 (7 December 2026)

- Faster: the window filling the gap now moves at the same time as the window you place, instead of after it. With `wm md`, the window left behind fills its display at the same time too. (Windows of the same app still take turns.)
- `ws`, the ⌘ fill list and the Remote's Back tiles no longer count a popup or bubble as a window.

## 0.3.1 (7 December 2026)

- `wm cp` is the code for Centre Prominently.
- Moving a window to another display: it is sized before it moves, then checked again a moment after it lands and put back if the app changed it. Its top is never placed under the menu bar.
- If a sheet, popup or bubble is in front, the command acts on the window it belongs to instead of doing nothing.
- When a command can't act, you hear the "nope" sound and a line saying why goes to `trouble.log` in the workflow's cache folder.
- `wm m` lists Maximise first, then the display moves.

## 0.3.0 (6 December 2026)

- Renamed to Speedy Window Manager.
- New codes: `wm max` (Maximise), `wm vm` (view minimised windows, replacing `maxi`), `wm ?` and `wm help` (open the User Guide).
- Settings for when the window filling the gap can't fit: give way a little (up to 25% by default), always give way, or keep my layout.
- Middle layouts stay centred when an app won't go that narrow.
- British spelling in titles; US and Canadian spellings find the same rows.
- Undo works when no window is showing. `wp` rows that move several windows keep their own descriptions.
- The first-run compile recovers at once if it is stopped, and is pinned to Swift 5 language mode.

## Earlier (not versioned)

- The first standalone build: `wm` with fill from the window behind, `wp`, `ws`, `md` with layouts, the ⌘ fill picker, the Alfred Remote page, an icon for every row.
- Undo for every window an action moved, up to 20 steps.
- Windows with a minimum or maximum size share the space so they meet with no gap.

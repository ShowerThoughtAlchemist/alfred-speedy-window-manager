// Speedy Window Manager: wmtool
// Moves and sizes windows for the Speedy Window Manager Alfred workflow (keywords wm, wp and ws).
//
//   wmtool list <query> [push] `wm` results (Alfred script filter JSON); with push, the `wp` results
//   wmtool arrange <action>    place the front window; the window directly behind fills the space left over
//   wmtool choose <action>     the same, but pick which window fills it (⌘)
//   wmtool move <action>       place the front window only (⌥, and every `wp` row)
//   wmtool pick | fill <json>  the fill picker, and filling the gap with the picked window
//   wmtool display-list | display-to <index>
//   wmtool move group:<mode>  move a group of windows to another display (mdv, mdvs, mdvm, mda, mdas, mdam)
//   wmtool switch-list | focus <json>
//   wmtool remote <command>    Alfred Remote tiles
//   wmtool resolve <code>      print the action a typed code runs: the top row of the `wm` list
//                              (used by the tests, and to compile the tool ahead of time)
//   wmtool give-way <side> <plan> <wanted>   print how far the placed window may give way (tests)
//   wmtool target <front> <windows>          print which of an app's windows an action is for (tests)
//   wmtool is-window <frame> <windows>       print whether a listed window is one the app reports (tests)
//   wmtool top-layer <windows> | scaled <window> <from> <to>   the visible windows, and a frame scaled between displays (tests)
//   wmtool usable <frame> <visible> <1|0>    print a display's usable area, with or without room for the Dock (tests)
//   wmtool grow <layout> <area> <windows>  print a layout grown into the empty space next to it (tests)
//   wmtool lift <window> <top>               print where a lower window that came up short moves up to (tests)
//
// The launcher script `wmtool` next to this file compiles it on first run.
// Everything goes through Accessibility and CoreGraphics directly: no helper apps, no AppleScript
// except the call that opens the fill picker or display list in Alfred.
// When an action can't act, it plays a short "nope" sound and adds a line to trouble.log in the cache folder.
//
// Copyright (c) 2026 ShowerThoughtAlchemist. MIT licence (see LICENSE).
// Some window calculations are adapted from Rectangle; that section keeps Rectangle's MIT notice.

import AppKit
import ApplicationServices

let bundleID = "com.showerthoughtalchemist.speedy-window-manager"
let guideURL = "https://github.com/ShowerThoughtAlchemist/alfred-speedy-window-manager/blob/main/docs/User-Guide.md"
let env = ProcessInfo.processInfo.environment

func setting(_ key: String, _ fallback: Bool) -> Bool {
  guard let v = env[key]?.lowercased(), !v.isEmpty else { return fallback }
  return v == "1" || v == "true" || v == "yes"
}

// Per-user scratch files: Alfred's cache folder for this workflow, else the user's temp folder.
let cacheDir = env["alfred_workflow_cache"] ?? (NSTemporaryDirectory() as NSString).appendingPathComponent(bundleID)
let statePath = cacheDir + "/fill.json"
let displayStatePath = cacheDir + "/display.txt"
let historyPath = cacheDir + "/undo.json"
let minimisedPath = cacheDir + "/minimised.json"
func writeCache(_ data: Data, _ path: String) {
  try? FileManager.default.createDirectory(atPath: cacheDir, withIntermediateDirectories: true)
  try? data.write(to: URL(fileURLWithPath: path), options: .atomic)
}

struct Win: Codable { var pid: Int32; var app: String; var X: Double; var Y: Double; var W: Double; var H: Double; var here: Bool
  var rect: CGRect { CGRect(x: X, y: Y, width: W, height: H) } }
struct Space: Codable { var x: Double; var y: Double; var w: Double; var h: Double
  var rect: CGRect { CGRect(x: x, y: y, width: w, height: h) } }
struct State: Codable { var rect: Space; var keepWidth: Bool; var label: String; var others: [Win]
  var frontPid: Int32? = nil; var front: Space? = nil; var plan: Space? = nil } // the placed window, so it can make room for the pick

// Where each directly placed action puts the front window: axis and span as fractions of the screen.
let spans: [String: (axis: Character, a: Double, b: Double)] = [
  "left-half": ("x", 0, 0.5), "right-half": ("x", 0.5, 1), "center-half": ("x", 0.25, 0.75),
  "first-third": ("x", 0, 1.0 / 3), "center-third": ("x", 1.0 / 3, 2.0 / 3), "last-third": ("x", 2.0 / 3, 1),
  "first-two-thirds": ("x", 0, 2.0 / 3), "center-two-thirds": ("x", 1.0 / 6, 5.0 / 6), "last-two-thirds": ("x", 1.0 / 3, 1),
  "first-fourth": ("x", 0, 0.25), "second-fourth": ("x", 0.25, 0.5), "third-fourth": ("x", 0.5, 0.75), "last-fourth": ("x", 0.75, 1),
  "first-three-fourths": ("x", 0, 0.75), "last-three-fourths": ("x", 0.25, 1),
  "top-half": ("y", 0, 0.5), "bottom-half": ("y", 0.5, 1),
]

// MARK: screens (top-left coordinates, as Accessibility and CoreGraphics use)
// Loaded on first use, so the `wm` list (which needs no display info) starts faster.
enum Displays {
  // Connecting as an app first makes macOS report each display's usable area correctly: without it, a second
  // display's menu bar is left out of visibleFrame and windows get placed under it (about 4 ms).
  static let all: [NSScreen] = { _ = NSApplication.shared; return NSScreen.screens }()
  static let primaryHeight = all.first?.frame.height ?? 0
  static let frames = all.map { tl($0.frame) }
  static let usable = all.map { usableArea(tl($0.frame), tl($0.visibleFrame), leaveDock: Dock.leaveSpace) }
}

// The Dock: macOS keeps the Dock's strip out of the usable area even when the Dock hides itself.
// Setting dock_space: auto (the default) uses that strip when the Dock hides, always keeps it clear, never ignores it.
enum Dock {
  static let hides = (CFPreferencesCopyAppValue("autohide" as CFString, "com.apple.dock" as CFString) as? Bool) == true
  static let leaveSpace: Bool = {
    switch env["dock_space"]?.lowercased() ?? "" {
    case "always": return true
    case "never": return false
    default: return !hides
    }
  }()
}
// A display's usable area: its visible frame, or without room for the Dock, the whole display below the menu bar.
func usableArea(_ frame: CGRect, _ visible: CGRect, leaveDock: Bool) -> CGRect {
  leaveDock ? visible : CGRect(x: frame.minX, y: visible.minY, width: frame.width, height: frame.maxY - visible.minY)
}
var screens: [NSScreen] { Displays.all }
var screenFrames: [CGRect] { Displays.frames }
func tl(_ r: NSRect) -> CGRect { CGRect(x: r.minX, y: Displays.primaryHeight - r.maxY, width: r.width, height: r.height) }

// The display a window belongs to: the one holding most of it (Rectangle's rule), else the nearest.
func screenIndex(_ b: CGRect) -> Int {
  var best = -1, bestArea: CGFloat = 0
  for (i, f) in screenFrames.enumerated() {
    let r = f.intersection(b)
    if !r.isNull, r.width * r.height > bestArea { bestArea = r.width * r.height; best = i }
  }
  if best >= 0 || screenFrames.isEmpty { return max(best, 0) }
  let c = CGPoint(x: b.midX, y: b.midY)
  return screenFrames.indices.min { hypot(screenFrames[$0].midX - c.x, screenFrames[$0].midY - c.y)
    < hypot(screenFrames[$1].midX - c.x, screenFrames[$1].midY - c.y) } ?? 0
}

// Stage Manager: when the setting is on and Stage Manager shows its strip, leave room for it (Rectangle's 190 px).
enum Stage {
  static let inset: CGFloat = {
    guard setting("stage_manager", false) else { return 0 }
    let wm = "com.apple.WindowManager" as CFString
    guard (CFPreferencesCopyAppValue("GloballyEnabled" as CFString, wm) as? Bool) == true,
          (CFPreferencesCopyAppValue("AutoHide" as CFString, wm) as? Bool) != true else { return 0 }
    return 190
  }()
  static let onRight = (CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String) == "left"
}

func visible(_ i: Int) -> CGRect {
  guard i >= 0, i < screens.count else { return screenFrames.first ?? .zero }
  var v = Displays.usable[i]
  if Stage.inset > 0 {
    if !Stage.onRight { v.origin.x += Stage.inset }
    v.size.width -= Stage.inset
  }
  return v
}

// Rectangle's gap setting, only if Rectangle has one saved.
enum Gap { static let size: Double = (CFPreferencesCopyAppValue("gapSize" as CFString, "com.knollsoft.Rectangle" as CFString) as? NSNumber)?.doubleValue ?? 0 }
var gap: Double { Gap.size }

// A part of the visible frame given as fractions, with a full gap at screen edges and half a gap between windows.
func part(_ v: CGRect, x: (Double, Double), y: (Double, Double)) -> CGRect {
  let l = x.0 == 0 ? gap : gap / 2, r = x.1 == 1 ? gap : gap / 2
  let t = y.0 == 0 ? gap : gap / 2, b = y.1 == 1 ? gap : gap / 2
  return CGRect(x: v.minX + x.0 * v.width + l, y: v.minY + y.0 * v.height + t,
                width: (x.1 - x.0) * v.width - l - r, height: (y.1 - y.0) * v.height - t - b)
}
func spanRect(_ v: CGRect, _ axis: Character, _ a: Double, _ b: Double) -> CGRect {
  axis == "x" ? part(v, x: (a, b), y: (0, 1)) : part(v, x: (0, 1), y: (a, b))
}
// Thirds run top to bottom on a portrait screen, as in Rectangle.
func axisFor(_ action: String, _ axis: Character, _ v: CGRect) -> Character {
  action.contains("third") && v.height > v.width ? "y" : axis
}

// MARK: windows
func cgWindows() -> [[String: Any]] {
  let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
  let skip: Set<String> = ["Alfred", "Window Server", "Dock"]
  return list.filter { w in
    guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowAlpha as String] as? Double ?? 1) > 0 else { return false }
    let b = bounds(w)
    return b.width > 100 && b.height > 100 && !skip.contains(w[kCGWindowOwnerName as String] as? String ?? "")
  }
}
func bounds(_ w: [String: Any]) -> CGRect {
  guard let d = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: d) else { return .zero }
  return r
}
func pidOf(_ w: [String: Any]) -> pid_t { w[kCGWindowOwnerPID as String] as? Int32 ?? 0 }
func winOf(_ w: [String: Any], home: Int) -> Win {
  let b = bounds(w)
  return Win(pid: pidOf(w), app: w[kCGWindowOwnerName as String] as? String ?? "",
             X: b.minX, Y: b.minY, W: b.width, H: b.height, here: screenIndex(b) == home)
}

func axWindows(_ pid: pid_t) -> [AXUIElement] {
  var v: CFTypeRef?
  guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &v) == .success,
        let arr = v as? [AXUIElement] else { return [] }
  return arr
}
func axFrame(_ w: AXUIElement) -> CGRect? {
  var p: CFTypeRef?, s: CFTypeRef?
  guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &p) == .success,
        AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &s) == .success,
        let pv = p, let sv = s, CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(sv) == AXValueGetTypeID() else { return nil }
  var pt = CGPoint.zero, sz = CGSize.zero
  AXValueGetValue(pv as! AXValue, .cgPoint, &pt)
  AXValueGetValue(sv as! AXValue, .cgSize, &sz)
  return CGRect(origin: pt, size: sz)
}
func axTitle(_ w: AXUIElement) -> String {
  var t: CFTypeRef?
  AXUIElementCopyAttributeValue(w, kAXTitleAttribute as CFString, &t)
  return t as? String ?? ""
}
func isFullScreen(_ w: AXUIElement) -> Bool {
  var v: CFTypeRef?
  return AXUIElementCopyAttributeValue(w, "AXFullScreen" as CFString, &v) == .success && (v as? Bool) == true
}
func isMinimised(_ w: AXUIElement) -> Bool {
  var v: CFTypeRef?
  return AXUIElementCopyAttributeValue(w, kAXMinimizedAttribute as CFString, &v) == .success && (v as? Bool) == true
}
func near(_ a: CGRect, _ b: CGRect) -> Bool {
  abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
}
// How far apart two frames are: the differences in position and size, added up.
func offBy(_ a: CGRect, _ b: CGRect) -> CGFloat {
  abs(a.minX - b.minX) + abs(a.minY - b.minY) + abs(a.width - b.width) + abs(a.height - b.height)
}
// The app's Accessibility window for a window the system lists at r: the one with that frame, else the closest
// (a few apps report a frame slightly different from the one the system draws).
func findAX(_ pid: pid_t, _ r: CGRect) -> AXUIElement? {
  let wins = axWindows(pid).compactMap { w in axFrame(w).map { (w, $0) } }
  if let hit = wins.first(where: { near($0.1, r) }) { return hit.0 }
  return wins.filter { offBy($0.1, r) <= 60 }.min { offBy($0.1, r) < offBy($1.1, r) }?.0
}
func axString(_ el: AXUIElement, _ attribute: String) -> String {
  var v: CFTypeRef?
  AXUIElementCopyAttributeValue(el, attribute as CFString, &v)
  return v as? String ?? ""
}
func appWindow(_ pid: pid_t, _ attribute: String) -> AXUIElement? {
  var v: CFTypeRef?
  guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), attribute as CFString, &v) == .success,
        let el = v, CFGetTypeID(el) == AXUIElementGetTypeID() else { return nil }
  return (el as! AXUIElement)
}

// MARK: trouble log
// When an action can't do what was asked, it plays the "nope" sound and adds one line saying why to trouble.log
// in the workflow's cache folder (the last 60 lines are kept). App names and window frames only.
func show(_ r: CGRect) -> String { "[\(Int(r.minX)) \(Int(r.minY)) \(Int(r.width)) \(Int(r.height))]" }
func note(_ text: String) {
  let path = cacheDir + "/trouble.log"
  var lines = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
  lines.append("\(ISO8601DateFormatter().string(from: Date())) \(cmd) \(a2.prefix(60)): \(text)")
  writeCache(Data((lines.suffix(60).joined(separator: "\n") + "\n").utf8), path)
}
func trouble(_ reason: String, _ front: [String: Any]) {
  let why = AXIsProcessTrusted() ? reason : "Alfred has no Accessibility access (System Settings › Privacy & Security › Accessibility)"
  let windows = axWindows(pidOf(front)).map { w in
    (axFrame(w).map(show) ?? "[?]") + " " + axString(w, kAXSubroleAttribute) + (isFullScreen(w) ? " full-screen" : "") + (isMinimised(w) ? " minimised" : "")
  }
  note("\(why). In front: \(front[kCGWindowOwnerName as String] as? String ?? "?") \(show(bounds(front))). "
    + "Its windows: \(windows.isEmpty ? "none reported" : windows.joined(separator: ", ")). "
    + "Displays: \(screens.indices.map { show(visible($0)) }.joined(separator: " "))")
  nope()
}

// MARK: the window to act on
// What Accessibility says about one of the front app's windows.
struct Candidate { var frame: CGRect; var standard: Bool; var main: Bool; var focused: Bool; var minimised: Bool }

// Which of the front app's windows an action is for, given the frame `b` of whatever the system lists in front.
// Usually that is a normal window and the frames match. But the thing in front can belong to a window (a sheet,
// a popup list, a browser's bubble), or the app can report another frame: then the action is for the app's main
// window, instead of silently doing nothing.
func chooseTarget(_ b: CGRect, _ c: [Candidate]) -> Int? {
  let live = c.indices.filter { !c[$0].minimised }
  let exact = live.first { near(c[$0].frame, b) }
  if let e = exact, c[e].standard || c[e].main || c[e].focused { return e }
  if let m = live.first(where: { c[$0].main }) { return m }
  if let e = exact { return e }
  if let f = live.first(where: { c[$0].focused }) { return f }
  return live.filter { offBy(c[$0].frame, b) <= 60 }.min { offBy(c[$0].frame, b) < offBy(c[$1].frame, b) }
}

// The front window as Accessibility sees it, with its frame. nil, after a "nope" and a line in the trouble log,
// when there is nothing an action can move: an app that doesn't answer, or a full-screen window.
func frontTarget(_ front: [String: Any]) -> (AXUIElement, CGRect)? {
  let pid = pidOf(front), b = bounds(front)
  var wins = axWindows(pid)
  if wins.isEmpty { // a busy app gets one longer chance to answer
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 3.0)
    wins = axWindows(pid)
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)
  }
  let framed = wins.compactMap { w in axFrame(w).map { (w, $0) } }
  let standard = { (w: AXUIElement) in axString(w, kAXSubroleAttribute) == kAXStandardWindowSubrole }
  var hit = framed.first { near($0.1, b) && standard($0.0) } // the usual case, found with the fewest questions
  if hit == nil {
    let main = appWindow(pid, kAXMainWindowAttribute), focused = appWindow(pid, kAXFocusedWindowAttribute)
    let candidates = framed.map { (w, frame) in
      Candidate(frame: frame, standard: standard(w), main: main.map { CFEqual($0, w) } ?? false,
                focused: focused.map { CFEqual($0, w) } ?? false, minimised: isMinimised(w))
    }
    hit = chooseTarget(b, candidates).map { framed[$0] }
  }
  guard let (w, frame) = hit else { trouble("No window to act on", front); return nil }
  guard !isFullScreen(w) else { trouble("The window is full screen", front); return nil }
  return (w, frame)
}

// Each window this run moves, for Undo. kind: nil = moved, "min" = minimised, "unmin" = brought back from the Dock.
struct Move: Codable { var pid: Int32; var before: Space; var after: Space; var kind: String? = nil }
var moves: [Move] = []
func space(_ r: CGRect) -> Space { Space(x: r.minX, y: r.minY, w: r.width, h: r.height) }

// "Enhanced user interface" is turned off while a window moves, as Rectangle does (with it on, some apps animate slowly).
func plainly<T>(_ pid: pid_t, _ body: () -> T) -> T {
  let app = AXUIElementCreateApplication(pid), key = "AXEnhancedUserInterface" as CFString
  var e: CFTypeRef?
  let enhanced = AXUIElementCopyAttributeValue(app, key, &e) == .success && (e as? Bool) == true
  if enhanced { AXUIElementSetAttributeValue(app, key, kCFBooleanFalse) }
  defer { if enhanced { AXUIElementSetAttributeValue(app, key, kCFBooleanTrue) } }
  return body()
}

// Ask for a frame and return the one the window ends up with. If the app keeps another size (it has a minimum or
// a maximum), the window is pulled back inside the screen instead of spilling off it.
// sizeFirst: for a move to another display. The window is sized before it moves, so it already fits when it lands,
// then sized again there (the first size can be limited by the display it is leaving). Rectangle does the same.
func apply(_ w: AXUIElement, _ want: CGRect, sizeFirst: Bool, keepIn v: CGRect) -> CGRect {
  var pt = want.origin, sz = want.size
  guard let pv = AXValueCreate(.cgPoint, &pt), let sv = AXValueCreate(.cgSize, &sz) else { return want }
  if sizeFirst { AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sv) }
  AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, pv)
  AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, sv)
  guard let f = axFrame(w), !near(f, want) else { return want }
  var o = pt // the resize nudged it, or the app refused the size
  // A plan that touches neither screen edge (a middle layout such as ct) keeps its centre, so a window with a
  // larger minimum (or smaller maximum) size spreads evenly either side instead of sliding towards one edge.
  let tol = gap + 2
  if want.minX - v.minX > tol && v.maxX - want.maxX > tol { o.x = max(v.minX, (want.midX - f.width / 2).rounded()) }
  if want.minY - v.minY > tol && v.maxY - want.maxY > tol { o.y = max(v.minY, (want.midY - f.height / 2).rounded()) }
  if o.x + f.width > v.maxX { o.x = max(v.minX, v.maxX - f.width) }
  if o.y + f.height > v.maxY { o.y = max(v.minY, v.maxY - f.height) }
  if let p2 = AXValueCreate(.cgPoint, &o) { AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, p2) }
  return CGRect(origin: o, size: f.size)
}

// The front window and the windows filling the gaps can move at the same time, on two threads. This guards the
// two lists both add to (moves and landings).
let ledger = NSLock()

// Windows that have just landed on another display. Each is looked at once more before the tool exits (settle).
struct Landing { var window: AXUIElement; var pid: pid_t; var asked: CGRect; var expect: CGRect; var area: CGRect; var at: Date }
var landings: [Landing] = []

// Move and resize; returns the frame the app accepted.
@discardableResult
func setFrame(_ w: AXUIElement, pid: pid_t, _ r: CGRect, from: CGRect, keepIn v: CGRect, record: Bool = true) -> CGRect {
  // The top never goes above the usable area. Most apps refuse that themselves; a few (Chrome is one) would
  // slide under the menu bar.
  let want = CGRect(x: r.minX.rounded(), y: max(r.minY, v.minY).rounded(), width: r.width.rounded(), height: r.height.rounded())
  let crossing = screenIndex(from) != screenIndex(want)
  let result = plainly(pid) { apply(w, want, sizeFirst: crossing, keepIn: v) }
  ledger.lock()
  if let k = landings.firstIndex(where: { CFEqual($0.window, w) }) { landings[k].asked = want; landings[k].expect = result }
  else if crossing { landings.append(Landing(window: w, pid: pid, asked: want, expect: result, area: v, at: Date())) }
  if record { moves.append(Move(pid: pid, before: space(from), after: space(result))) }
  ledger.unlock()
  return result
}

// Some apps (Chrome is one) adjust their window again a moment after it lands on a display of another size or
// scale, and can leave it the wrong size or with its top under the menu bar. So, just before the tool exits, each
// window that changed display is looked at once more and, if it has drifted, put back where it was asked to go.
// This runs after every other window has moved, so it adds no wait to what you see.
func settle() {
  for l in landings {
    let wait = 0.1 - Date().timeIntervalSince(l.at)
    if wait > 0 { usleep(UInt32(wait * 1_000_000)) }
    guard let found = axFrame(l.window), !near(found, l.expect) || found.minY < l.area.minY - 1 else { continue }
    var now = plainly(l.pid) { apply(l.window, l.asked, sizeFirst: false, keepIn: l.area) }
    usleep(60_000)
    if var f = axFrame(l.window) {
      if f.minY < l.area.minY - 1 { // still under the menu bar: slide it down
        var o = CGPoint(x: f.minX, y: l.area.minY)
        if let p = AXValueCreate(.cgPoint, &o) { AXUIElementSetAttributeValue(l.window, kAXPositionAttribute as CFString, p) }
        f.origin = o
      }
      now = f
    }
    if let k = moves.lastIndex(where: { $0.pid == l.pid && near($0.after.rect, l.expect) }) { moves[k].after = space(now) } // Undo still finds it
    note("A window changed after landing on another display: asked for \(show(l.asked)), found \(show(found)), now \(show(now))")
  }
  landings = []
}

// The space left over, adjusted by however far the placed window went past its plan (minimum size: the space
// shrinks) or stopped short of it (maximum size: the space grows).
func trimmed(_ left: CGRect, side: String, planned: CGRect, actual: CGRect) -> CGRect {
  var r = left
  switch side {
  case "right": let d = actual.maxX - planned.maxX; if abs(d) > 1 { r.origin.x += d; r.size.width -= d }
  case "left": let d = planned.minX - actual.minX; if abs(d) > 1 { r.size.width -= d }
  case "bottom": let d = actual.maxY - planned.maxY; if abs(d) > 1 { r.origin.y += d; r.size.height -= d }
  default: let d = planned.minY - actual.minY; if abs(d) > 1 { r.size.height -= d }
  }
  return r
}

// Layouts grow into empty space. Each inner edge of r (one not against the screen's edge) moves out to meet the
// nearest window on that side, if that window is no more than a quarter of the screen away. With no window that
// way, the edge stays where the layout put it: `bl` on an empty screen is still the bottom-left quarter. Edges go
// one at a time, each stopping at the nearest window along it, so the result overlaps nothing it grew into.
func grown(_ r0: CGRect, in v: CGRect, others: [CGRect], spacing g: CGFloat) -> CGRect {
  var r = r0
  let reachX = v.width / 4, reachY = v.height / 4
  let acrossX = { (o: CGRect) in min(o.maxX, r.maxX) - max(o.minX, r.minX) > 1 } // shares some of r's width
  let acrossY = { (o: CGRect) in min(o.maxY, r.maxY) - max(o.minY, r.minY) > 1 } // shares some of r's height
  if r.minY > v.minY + g + 1, let e = others.filter({ acrossX($0) && $0.maxY <= r.minY + 1 }).map({ $0.maxY }).max() {
    let d = r.minY - max(e + g, v.minY + g); if d > 1, d <= reachY { r.origin.y -= d; r.size.height += d }
  }
  if r.maxY < v.maxY - g - 1, let e = others.filter({ acrossX($0) && $0.minY >= r.maxY - 1 }).map({ $0.minY }).min() {
    let d = min(e - g, v.maxY - g) - r.maxY; if d > 1, d <= reachY { r.size.height += d }
  }
  if r.minX > v.minX + g + 1, let e = others.filter({ acrossY($0) && $0.maxX <= r.minX + 1 }).map({ $0.maxX }).max() {
    let d = r.minX - max(e + g, v.minX + g); if d > 1, d <= reachX { r.origin.x -= d; r.size.width += d }
  }
  if r.maxX < v.maxX - g - 1, let e = others.filter({ acrossY($0) && $0.minX >= r.maxX - 1 }).map({ $0.minX }).min() {
    let d = min(e - g, v.maxX - g) - r.maxX; if d > 1, d <= reachX { r.size.width += d }
  }
  return r
}
// The windows you can see on display si, other than the one being placed (pid, at fb).
func neighbours(_ si: Int, besides pid: pid_t, at fb: CGRect) -> [CGRect] {
  let rs = cgWindows().filter { screenIndex(bounds($0)) == si && !(pidOf($0) == pid && near(bounds($0), fb)) }.map(bounds)
  return topLayer(rs).map { rs[$0] }
}

// Windows sit as high as they can. When the lower window of a top/bottom pair is shorter than its space (an app's
// maximum height) and the window above couldn't grow down to meet it, it moves up to meet that window, so the
// space left over ends up at the bottom of the screen instead of between the two. top: the highest the lower
// window may go (the bottom of the window above plus the gap, or the top of its own space when nothing is above).
func liftedY(_ lower: CGRect, top: CGFloat) -> CGFloat? { lower.minY > top + 1 ? top.rounded() : nil }
@discardableResult
func lift(_ w: AXUIElement, pid: pid_t, _ r: CGRect, top: CGFloat) -> CGRect {
  guard let y = liftedY(r, top: top) else { return r }
  var o = CGPoint(x: r.minX, y: y)
  if let v = AXValueCreate(.cgPoint, &o) { AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, v) }
  let now = axFrame(w) ?? CGRect(origin: o, size: r.size)
  ledger.lock()
  if let k = moves.lastIndex(where: { $0.pid == pid && near($0.after.rect, r) }) { moves[k].after = space(now) } // Undo still finds it
  ledger.unlock()
  return now
}

// A window that stopped short of its planned size (it has a maximum size) moves to the outer end of its plan
// (the screen edge), so the slack ends up next to the window it shares the screen with, which can take it.
// outer: "right" or "bottom"; a window already sits at the left or top end of its plan.
func toOuterEdge(_ w: AXUIElement, pid: pid_t, _ got: CGRect, plan: CGRect, outer: String) -> CGRect {
  var o = got.origin
  if outer == "right", got.width < plan.width - 1 { o.x = plan.maxX - got.width }
  else if outer == "bottom", got.height < plan.height - 1 { o.y = plan.maxY - got.height }
  else { return got }
  if let v = AXValueCreate(.cgPoint, &o) { AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, v) }
  let now = CGRect(origin: o, size: got.size)
  ledger.lock()
  if let k = moves.lastIndex(where: { $0.pid == pid && near($0.after.rect, got) }) { moves[k].after = space(now) }
  if let k = landings.firstIndex(where: { CFEqual($0.window, w) }) { landings[k].asked = now; landings[k].expect = now }
  ledger.unlock()
  return now
}

// MARK: steps
// rect/side: the gap the window behind fills. rect2/side2: a second gap (middle layouts), filled by the next window.
// window, pid, from, frame: the placed window, where it was and where it ended up. plan: where it was asked to go.
// area: the usable part of its display.
struct Placed { var rect: CGRect; var keepWidth: Bool; var side: String; var rect2: CGRect? = nil; var side2: String = ""
  var window: AXUIElement? = nil; var pid: pid_t = 0; var from: CGRect = .zero; var frame: CGRect = .zero; var plan: CGRect = .zero; var area: CGRect = .zero }
let multiWindow: Set<String> = ["tile-all", "cascade-all", "cascade-active-app"]

// Where a layout puts a window with frame fb on a display with usable area v, and the gap or gaps it leaves for
// other windows. outer: a window that stops short of its plan (it has a maximum size) moves to this end of it,
// the screen edge, so the slack ends up next to the window it shares the screen with. nil: not a layout.
struct Layout { var rect: CGRect; var gap: CGRect; var side: String; var keepWidth = false
  var gap2: CGRect? = nil; var side2 = ""; var outer: String? = nil }
func layout(_ action: String, _ fb: CGRect, _ v: CGRect) -> Layout? {
  if action.hasPrefix("vhalf:") { // top or bottom half, keeping the window's x and width
    let half = (v.height / 2).rounded(.down), top = action == "vhalf:top"
    return Layout(rect: CGRect(x: fb.minX, y: top ? v.minY : v.minY + half, width: fb.width, height: half),
                  gap: CGRect(x: fb.minX, y: top ? v.minY + half : v.minY, width: fb.width, height: v.height - half),
                  side: top ? "bottom" : "top", keepWidth: true, outer: top ? nil : "bottom")
  }
  guard let s = spans[action] else { return nil }
  let axis = axisFor(action, s.axis, v), rect = spanRect(v, axis, s.a, s.b)
  if s.a > 0 && s.b < 1 { // a middle span leaves a gap on each side: right (or bottom) first, then left (or top)
    return Layout(rect: rect, gap: spanRect(v, axis, s.b, 1), side: axis == "x" ? "right" : "bottom",
                  gap2: spanRect(v, axis, 0, s.a), side2: axis == "x" ? "left" : "top")
  }
  guard (s.a == 0) != (s.b == 1) else { return Layout(rect: rect, gap: .zero, side: "") }
  let (a, b) = s.a == 0 ? (s.b, 1.0) : (0.0, s.a)
  let side = axis == "x" ? (a == 0 ? "left" : "right") : (a == 0 ? "top" : "bottom")
  return Layout(rect: rect, gap: spanRect(v, axis, a, b), side: side, outer: side == "left" ? "right" : side == "top" ? "bottom" : nil)
}

// Place the front window. Returns the space left over, if the action leaves one clean gap.
// alongside: work to do on another thread while the front window moves (the windows behind filling the gaps).
@discardableResult
// grow: the layout grows into empty space next to it (`wp` and ⌥, where nothing fills the gap; corners and sixths always).
func place(_ action: String, front: [String: Any]?, alongside: ((Layout, CGRect, pid_t) -> Void)? = nil, grow: Bool = false) -> Placed? {
  if action == "undo" { undo(); return nil }
  guard let f = front else { nope(); return nil }
  if multiWindow.contains(action) { arrangeAll(action, front: f, screen: screenIndex(bounds(f))); return nil }
  guard let (w, fb) = frontTarget(f) else { return nil }
  let pid = pidOf(f), si = screenIndex(fb), v = visible(si)

  if action == "minimize" {
    AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
    moves.append(Move(pid: pid, before: space(fb), after: space(fb), kind: "min"))
    let win = Win(pid: pid, app: f[kCGWindowOwnerName as String] as? String ?? "", X: fb.minX, Y: fb.minY, W: fb.width, H: fb.height, here: false)
    if let d = try? JSONEncoder().encode(Array((loadMinimised() + [win]).suffix(20))) { writeCache(d, minimisedPath) }
    return nil
  }
  if action == "next-display" || action == "previous-display" { nextPrevDisplay(w, pid: pid, fb, si, next: action == "next-display"); return nil }

  if let l = layout(action, fb, v) {
    let other = DispatchGroup()
    if let work = alongside { DispatchQueue.global(qos: .userInteractive).async(group: other) { work(l, fb, pid) } }
    let want = grow ? grown(l.rect, in: v, others: neighbours(si, besides: pid, at: fb), spacing: gap) : l.rect
    var got = setFrame(w, pid: pid, want, from: fb, keepIn: v)
    if let outer = l.outer { got = toOuterEdge(w, pid: pid, got, plan: want, outer: outer) }
    other.wait()
    var p = Placed(rect: trimmed(l.gap, side: l.side, planned: l.rect, actual: got), keepWidth: l.keepWidth, side: l.side,
                   rect2: l.gap2.map { trimmed($0, side: l.side2, planned: l.rect, actual: got) }, side2: l.side2)
    p.window = w; p.pid = pid; p.from = fb; p.frame = got; p.plan = l.rect; p.area = v
    return p
  }
  if let r = singleRect(action, fb, v) {
    let edged = corners[action] != nil || sixths[action] != nil // corners and sixths grow; centred and sized ones don't
    setFrame(w, pid: pid, edged ? grown(r, in: v, others: neighbours(si, besides: pid, at: fb), spacing: gap) : r, from: fb, keepIn: v)
  }
  return nil
}

// Only the front window moves (⌥, `wp`). Nothing fills the space above a lower window, so if it came up short of
// its space it stays at the top of it.
func placeOnly(_ action: String) {
  if let p = place(action, front: cgWindows().first, grow: true), p.side == "top", let fw = p.window { lift(fw, pid: p.pid, p.frame, top: p.plan.minY) }
}

// The window directly behind on this display fills the gap; every other window stays where it is.
// `choose`: open the picker instead when more than one other window could fill it.
func arrange(_ action: String, choose: Bool = false) {
  if action == "undo" { undo(); return } // before looking for a front window: Undo must work when none is showing
  let ws = cgWindows()
  // Every other window, front to back. (If a popup or sheet was in front, the placed window is further down the
  // list, so it is left out here.)
  func behind(_ from: CGRect, _ pid: pid_t) -> [Win] {
    let home = screenIndex(from)
    return ws.dropFirst().filter { !(pidOf($0) == pid && near(bounds($0), from)) }.map { winOf($0, home: home) }
  }
  // Speed: while the front window moves, the windows behind start filling the gaps the layout is due to leave.
  // Not when one of them belongs to the front window's app (it would only queue up), or when the picker will ask.
  var early: [Int: (gap: CGRect, result: (CGRect, CGRect)?)] = [:]
  let work: ((Layout, CGRect, pid_t) -> Void)? = choose ? nil : { l, from, pid in
    let here = behind(from, pid).filter { $0.here }
    let gaps: [(CGRect, String, Bool)] = [(l.gap, l.side, l.keepWidth)] + (l.gap2.map { [($0, l.side2, false)] } ?? [])
    let n = min(gaps.count, here.count)
    guard !here.prefix(n).contains(where: { $0.pid == pid }) else { return }
    for k in 0..<n where gaps[k].0.width >= 60 && gaps[k].0.height >= 60 {
      early[k] = (gaps[k].0, fill(here[k], State(rect: space(gaps[k].0), keepWidth: gaps[k].2, label: gaps[k].1, others: [])))
    }
  }
  guard let p = place(action, front: ws.first, alongside: work) else { return }
  let others = behind(p.from, p.pid), here = others.filter { $0.here }
  // ⌘ opens the picker only when there's a choice to make: with one window on this display, it fills straight away.
  if choose && here.count != 1 {
    // The picker fills one gap: on a middle layout, the right (or bottom) side.
    guard p.rect.width >= 60, p.rect.height >= 60, !others.isEmpty else { return }
    let state = State(rect: space(p.rect), keepWidth: p.keepWidth, label: p.side, others: others, frontPid: p.pid, front: space(p.frame), plan: space(p.plan))
    if let data = try? JSONEncoder().encode(state) { writeCache(data, statePath) }
    trigger("fill")
    return
  }
  // The window directly behind fills the gap; on a middle layout, the next one back fills the other side. Every
  // other window stays put.
  var front = p.frame
  let gaps: [(CGRect, String, Bool)] = [(p.rect, p.side, p.keepWidth)] + (p.rect2.map { [($0, p.side2, false)] } ?? [])
  var filled = Set<Int>()
  for (k, g) in gaps.enumerated() where k < here.count {
    let roomy = g.0.width >= 60 && g.0.height >= 60
    var win = here[k], result: (CGRect, CGRect)? = nil
    if let e = early[k], near(e.gap, g.0) {
      result = e.result // it has already filled this gap
    } else {
      if let at = early[k]?.result?.1 { // the front window took another size, so the gap is not the one it filled
        if !roomy, let w = findAX(win.pid, at) { // no room after all: back where it was
          setFrame(w, pid: win.pid, win.rect, from: at, keepIn: p.area, record: false)
          moves.removeAll { $0.pid == win.pid && near($0.after.rect, at) }
        }
        win.X = at.minX; win.Y = at.minY; win.W = at.width; win.H = at.height // fill again from where it is now
      }
      if roomy { result = fill(win, State(rect: space(g.0), keepWidth: g.2, label: g.1, others: others)) }
    }
    if let (t, got) = result, let fw = p.window {
      front = makeRoom(fw, pid: p.pid, front, plan: p.plan, filler: got, gap: t, side: g.1, v: p.area)
      filled.insert(k)
      if g.1 == "bottom", liftedY(got, top: front.maxY + gap) != nil, let ww = findAX(win.pid, got) { lift(ww, pid: win.pid, got, top: front.maxY + gap) }
      if g.1 == "top" { front = lift(fw, pid: p.pid, front, top: got.maxY + gap) }
    }
  }
  if p.side == "top", !filled.contains(0), let fw = p.window { lift(fw, pid: p.pid, front, top: p.plan.minY) } // nothing above it
  if let fw = p.window { AXUIElementPerformAction(fw, kAXRaiseAction as CFString) } // the placed window stays on top
}

// Open one of the workflow's external triggers. The test setting uses Alfred's URL handler instead of AppleScript.
func trigger(_ id: String) {
  if setting("fast_trigger", false), let url = URL(string: "alfred://runtrigger/\(bundleID)/\(id)/") {
    NSWorkspace.shared.open(url)
    return
  }
  NSAppleScript(source: "tell application id \"com.runningwithcrayons.Alfred\" to run trigger \"\(id)\" in workflow \"\(bundleID)\"")?
    .executeAndReturnError(nil)
}

// Undo: every window the last action moved goes back where it was (minimised ones come back, unminimised ones
// go back to the Dock). The history keeps the last 20 actions, one group of moves each.
func loadHistory() -> [[Move]] {
  guard let d = try? Data(contentsOf: URL(fileURLWithPath: historyPath)) else { return [] }
  return (try? JSONDecoder().decode([[Move]].self, from: d)) ?? []
}
func saveHistory(_ all: [[Move]]) {
  if let d = try? JSONEncoder().encode(Array(all.suffix(20))) { writeCache(d, historyPath) }
}
func undo() {
  var all = loadHistory()
  guard let last = all.popLast() else { nope(); return }
  saveHistory(all)
  // Within 40 px: the app may have nudged the window since (a title bar, a minimum size).
  let close = { (a: CGRect, b: CGRect) in abs(a.minX - b.minX) <= 40 && abs(a.minY - b.minY) <= 40 && abs(a.width - b.width) <= 40 && abs(a.height - b.height) <= 40 }
  for m in last.reversed() {
    let wins = axWindows(m.pid), after = m.after.rect, before = m.before.rect
    let w = wins.first { axFrame($0).map { near($0, after) } ?? false } ?? wins.first { axFrame($0).map { close($0, after) } ?? false }
    switch m.kind {
    case "min": // bring it back from the Dock
      if let w = wins.first(where: { isMinimised($0) && (axFrame($0).map { close($0, before) } ?? false) }) ?? wins.first(where: isMinimised) {
        AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
      }
    case "unmin": // send it back to the Dock
      if let w = w { AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanTrue) }
    default:
      if let w = w, let f = axFrame(w) { setFrame(w, pid: m.pid, before, from: f, keepIn: visible(screenIndex(before)), record: false) }
    }
  }
}

// MARK: move to display, with backfill
// Codes with a second spelling, so halves can all end in h and quarters in q. Every other code is in items.json.
let otherCodes: [String: String] = ["lh": "l", "rh": "r", "tlq": "tl", "trq": "tr", "blq": "bl", "brq": "br"]
// The layouts that can follow md (e.g. `wm md l`, `wm mdr ltt`, `wm md brq`): halves, thirds, quarters, corners and sixths.
func followsMd(_ action: String) -> Bool { spans[action] != nil || corners[action] != nil || sixths[action] != nil }
let mdDirs: [String: String] = ["md": "other", "mdl": "left", "mdr": "right", "mdu": "up", "mdd": "down"]

// arg "display[:dir[:layout]]". dir: other | left | right | up | down.
func displayMove(_ arg: String, backfill: Bool, remote: Bool = false) {
  let c = arg.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
  let dir = c.count > 1 && !c[1].isEmpty ? c[1] : "other"
  let layout = c.count > 2 && !c[2].isEmpty ? c[2] : nil
  let n = screens.count
  guard n >= 2, let f = cgWindows().first else { nope(); return }
  let src = screenIndex(bounds(f)), sf = screenFrames[src]
  var target: Int? = nil
  if dir == "other" {
    if n == 2 {
      target = src == 0 ? 1 : 0
    } else if !remote && setting("three_display_list", true) {
      writeCache(Data("\(backfill ? 1 : 0)|\(layout ?? "")".utf8), displayStatePath)
      trigger("display")
      return
    } else { // next display, left to right
      let order = screens.indices.sorted { screenFrames[$0].minX < screenFrames[$1].minX }
      let k = order.firstIndex(of: src) ?? 0
      target = order[(k + 1) % n]
    }
  } else {
    var best: (Int, CGFloat)? = nil
    for (i, t) in screenFrames.enumerated() where i != src {
      let dx = t.midX - sf.midX, dy = t.midY - sf.midY
      let horizontal = abs(dx) >= abs(dy)
      let ok = (dir == "left" && horizontal && dx < 0) || (dir == "right" && horizontal && dx > 0)
        || (dir == "up" && !horizontal && dy < 0) || (dir == "down" && !horizontal && dy > 0)
      let dist = hypot(dx, dy)
      if ok && (best == nil || dist < best!.1) { best = (i, dist) }
    }
    target = best?.0
  }
  if let t = target { moveTo(t, backfill: backfill, layout: layout) } else { nope() } // no display that way
}

// Move the front window to the target display: maximised, or in a layout whose leftover space
// the top window already there takes (with ⌥ and `wp` too). backfill: the next window on the old
// display fills that display (Return, ⌘ and Remote; not ⌥ or `wp`).
func moveTo(_ target: Int, backfill: Bool, layout: String? = nil) {
  let ws = cgWindows()
  guard target >= 0, target < screens.count, let f = ws.first else { nope(); return }
  guard let (w, fb) = frontTarget(f) else { return }
  let pid = pidOf(f), src = screenIndex(fb)
  let others = ws.dropFirst().filter { !(pidOf($0) == pid && near(bounds($0), fb)) }
  let onTarget = others.filter { screenIndex(bounds($0)) == target }
  let behind = others.first { screenIndex(bounds($0)) == src }
  let vt = visible(target)
  // Speed: the window left behind fills the display the front window is leaving, starting at once on another
  // thread. Not when it belongs to an app that is being moved here (it would only queue up).
  let fillOld = {
    if backfill, src != target, let b = behind, let bw = findAX(pidOf(b), bounds(b)) {
      setFrame(bw, pid: pidOf(b), visible(src).insetBy(dx: gap, dy: gap), from: bounds(b), keepIn: visible(src))
    }
  }
  let other = DispatchGroup()
  let together = behind.map { b in pidOf(b) != pid && !onTarget.prefix(2).contains { pidOf($0) == pidOf(b) } } ?? false
  if together { DispatchQueue.global(qos: .userInteractive).async(group: other, execute: fillOld) }
  var rect = vt.insetBy(dx: gap, dy: gap)
  var leftover: CGRect? = nil, leftover2: CGRect? = nil, sides = ["", ""], placedAt = rect
  if let l = layout, let s = spans[l] {
    let axis = axisFor(l, s.axis, vt)
    rect = spanRect(vt, axis, s.a, s.b)
    if (s.a == 0) != (s.b == 1) {
      let (a, b) = s.a == 0 ? (s.b, 1.0) : (0.0, s.a)
      let side = axis == "x" ? (a == 0 ? "left" : "right") : (a == 0 ? "top" : "bottom")
      var got = setFrame(w, pid: pid, rect, from: fb, keepIn: vt)
      if side == "left" || side == "top" { got = toOuterEdge(w, pid: pid, got, plan: rect, outer: side == "left" ? "right" : "bottom") }
      leftover = trimmed(spanRect(vt, axis, a, b), side: side, planned: rect, actual: got)
      sides[0] = side; placedAt = got
    } else if s.a > 0 && s.b < 1 { // middle layout: top window there takes the right side, the next one the left
      let got = setFrame(w, pid: pid, rect, from: fb, keepIn: vt)
      leftover = trimmed(spanRect(vt, axis, s.b, 1), side: axis == "x" ? "right" : "bottom", planned: rect, actual: got)
      leftover2 = trimmed(spanRect(vt, axis, 0, s.a), side: axis == "x" ? "left" : "top", planned: rect, actual: got)
      sides = [axis == "x" ? "right" : "bottom", axis == "x" ? "left" : "top"]; placedAt = got
    } else {
      setFrame(w, pid: pid, rect, from: fb, keepIn: vt)
    }
  } else if let l = layout, corners[l] != nil || sixths[l] != nil, let r = singleRect(l, fb, vt) { // nothing fills the rest
    setFrame(w, pid: pid, grown(r, in: vt, others: neighbours(target, besides: pid, at: fb), spacing: gap), from: fb, keepIn: vt)
  } else {
    setFrame(w, pid: pid, rect, from: fb, keepIn: vt)
  }
  var filled = Set<Int>()
  for (k, lo) in [leftover, leftover2].enumerated() {
    guard let lo = lo, lo.width >= 60, lo.height >= 60, k < onTarget.count else { continue }
    let t = onTarget[k]
    if let tw = findAX(pidOf(t), bounds(t)) {
      var got = setFrame(tw, pid: pidOf(t), lo, from: bounds(t), keepIn: vt)
      if sides[k] == "right" || sides[k] == "bottom" { got = toOuterEdge(tw, pid: pidOf(t), got, plan: lo, outer: sides[k]) }
      placedAt = makeRoom(w, pid: pid, placedAt, plan: rect, filler: got, gap: lo, side: sides[k], v: vt)
      filled.insert(k)
      if sides[k] == "bottom" { lift(tw, pid: pidOf(t), got, top: placedAt.maxY + gap) }
      if sides[k] == "top" { placedAt = lift(w, pid: pid, placedAt, top: got.maxY + gap) }
    }
  }
  if sides[0] == "top", !filled.contains(0) { lift(w, pid: pid, placedAt, top: rect.minY) } // nothing above it
  if leftover != nil { AXUIElementPerformAction(w, kAXRaiseAction as CFString) }
  if together { other.wait() } else { fillOld() }
}

// MARK: move a group of windows to another display (`mdv`, `mdvs`, `mdvm`, `mda`, `mdas`, `mdam`; in `wm` and `wp`)
// arg "group:<mode>[:<display index>]". mode: visible | visible-swap | visible-min | all | all-swap | all-min.
// visible: the windows you can see on this display (the top layer: each shows at least 2.5% of itself).
// all: every window on this display. Each keeps its place and size relative to the screen, scaled to the new one,
// and they arrive on top in the same order. Windows already on the other display stay underneath (mdv, mda),
// come over here in their own layout (mdvs: the visible ones; mdas: all of them), or go to the Dock (mdvm: the
// visible ones; mdam: all of them).
struct GroupWin { var w: AXUIElement; var pid: pid_t; var rect: CGRect }

// The windows on display si, front to back. Popups, sheets and full-screen windows are left out.
func windowsOn(_ si: Int, _ ws: [[String: Any]]) -> [GroupWin] {
  let here = ws.filter { screenIndex(bounds($0)) == si }
  let known = reported(Array(Set(here.map(pidOf))))
  return here.compactMap { c in
    let b = bounds(c), pid = pidOf(c)
    guard isWindow(b, (known[pid] ?? []).map { $0.0 }), let w = findAX(pid, b), !isFullScreen(w) else { return nil }
    return GroupWin(w: w, pid: pid, rect: b)
  }
}

// How much of r shows past the windows above it, as a fraction of its area (exact: the edges of every window
// above cut r into cells, and each cell is either covered or not).
func uncovered(_ r: CGRect, by above: [CGRect]) -> Double {
  guard r.width > 0, r.height > 0 else { return 0 }
  let cut = above.map { $0.intersection(r) }.filter { !$0.isNull && $0.width > 0 && $0.height > 0 }
  guard !cut.isEmpty else { return 1 }
  let xs = Array(Set([r.minX, r.maxX] + cut.flatMap { [$0.minX, $0.maxX] })).sorted()
  let ys = Array(Set([r.minY, r.maxY] + cut.flatMap { [$0.minY, $0.maxY] })).sorted()
  var free: CGFloat = 0
  for i in 0..<(xs.count - 1) {
    for j in 0..<(ys.count - 1) {
      let mid = CGPoint(x: (xs[i] + xs[i + 1]) / 2, y: (ys[j] + ys[j + 1]) / 2)
      if !cut.contains(where: { $0.contains(mid) }) { free += (xs[i + 1] - xs[i]) * (ys[j + 1] - ys[j]) }
    }
  }
  return Double(free / (r.width * r.height))
}
// The top layer of a front-to-back list: the indices of the windows that show at least 2.5% of themselves.
func topLayer(_ rects: [CGRect]) -> [Int] {
  rects.indices.filter { uncovered(rects[$0], by: Array(rects[..<$0])) >= 0.025 }
}

// r's place on usable area s, scaled to usable area d.
func scaled(_ r: CGRect, from s: CGRect, to d: CGRect) -> CGRect {
  guard s.width > 0, s.height > 0 else { return r }
  let f = { (x: CGFloat) in min(max(x, 0), 1) }
  let x0 = f((r.minX - s.minX) / s.width), x1 = f((r.maxX - s.minX) / s.width)
  let y0 = f((r.minY - s.minY) / s.height), y1 = f((r.maxY - s.minY) / s.height)
  return CGRect(x: d.minX + x0 * d.width, y: d.minY + y0 * d.height, width: (x1 - x0) * d.width, height: (y1 - y0) * d.height)
}

// Pick the display, as `md` does: the other one, or with 3+ displays the display list (or the next one, left to right).
func groupMove(_ arg: String, remote: Bool = false) {
  let c = arg.split(separator: ":").map(String.init)
  let mode = c.count > 1 ? c[1] : "visible"
  let ws = cgWindows(), n = screens.count
  guard n >= 2, let f = ws.first else { nope(); return }
  let src = screenIndex(bounds(f))
  var target = c.count > 2 ? Int(c[2]) : nil
  if target == nil {
    if n == 2 {
      target = src == 0 ? 1 : 0
    } else if !remote && setting("three_display_list", true) {
      writeCache(Data("group|\(mode)".utf8), displayStatePath)
      trigger("display")
      return
    } else {
      let order = screens.indices.sorted { screenFrames[$0].minX < screenFrames[$1].minX }
      target = order[((order.firstIndex(of: src) ?? 0) + 1) % n]
    }
  }
  guard let t = target, t >= 0, t < n, t != src else { nope(); return }
  groupTo(t, from: src, mode: mode, ws)
}

func groupTo(_ t: Int, from src: Int, mode: String, _ ws: [[String: Any]]) {
  let all = mode.hasPrefix("all"), swap = mode.hasSuffix("swap"), mini = mode.hasSuffix("min")
  let here = windowsOn(src, ws), there = windowsOn(t, ws)
  let going = all ? here : topLayer(here.map { $0.rect }).map { here[$0] }
  guard !going.isEmpty else { note("No windows to move on this display"); nope(); return }
  let theirs = !(swap || mini) ? [] : all ? there : topLayer(there.map { $0.rect }).map { there[$0] }
  if mini {
    var stack = loadMinimised()
    for g in theirs {
      AXUIElementSetAttributeValue(g.w, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
      moves.append(Move(pid: g.pid, before: space(g.rect), after: space(g.rect), kind: "min"))
      let app = NSRunningApplication(processIdentifier: g.pid)?.localizedName ?? ""
      stack.append(Win(pid: g.pid, app: app, X: g.rect.minX, Y: g.rect.minY, W: g.rect.width, H: g.rect.height, here: false))
    }
    if let d = try? JSONEncoder().encode(Array(stack.suffix(20))) { writeCache(d, minimisedPath) }
  }
  // Every window moves at once, one thread per app (an app's own windows take turns).
  let sv = visible(src), dv = visible(t)
  let jobs = going.map { ($0, sv, dv) } + (swap ? theirs.map { ($0, dv, sv) } : [])
  let byApp = Array(Dictionary(grouping: jobs, by: { $0.0.pid }).values)
  DispatchQueue.concurrentPerform(iterations: byApp.count) { k in
    for (g, from, to) in byApp[k] { setFrame(g.w, pid: g.pid, scaled(g.rect, from: from, to: to), from: g.rect, keepIn: to) }
  }
  if swap { bringForward(theirs) }
  bringForward(going)
  if let top = going.first { // the window you were in keeps the keyboard
    AXUIElementSetAttributeValue(top.w, kAXMainAttribute as CFString, kCFBooleanTrue)
    AXUIElementSetAttributeValue(top.w, kAXFocusedAttribute as CFString, kCFBooleanTrue)
  }
}

// Put a front-to-back list of windows on top, in the same order: each app is brought forward, the app whose
// window is at the back first, and its windows raised back to front.
func bringForward(_ list: [GroupWin]) {
  var order: [pid_t] = []
  for g in list.reversed() { order.removeAll { $0 == g.pid }; order.append(g.pid) }
  for pid in order {
    NSRunningApplication(processIdentifier: pid)?.activate()
    usleep(40_000)
    for g in list.reversed() where g.pid == pid { AXUIElementPerformAction(g.w, kAXRaiseAction as CFString) }
  }
}

// "center-two-thirds" → "Centre Two Thirds" (British, like the rest of the visible text).
func pretty(_ action: String) -> String {
  british(action).split(separator: "-").map { $0.capitalized }.joined(separator: " ")
}

// US spellings find the British titles: center → centre, maximize → maximise, minimized → minimised.
func british(_ s: String) -> String {
  s.replacingOccurrences(of: "center", with: "centre").replacingOccurrences(of: "imiz", with: "imis")
}

func loadItems() -> [[String: Any]] {
  let data = (try? Data(contentsOf: URL(fileURLWithPath: "items.json"))) ?? Data()
  return ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["items"] as? [[String: Any]] ?? []
}

// A row's title without its code: "Left Half" from "Left Half  (l)".
func name(_ item: [String: Any]) -> String {
  let t = item["title"] as? String ?? ""
  return t.range(of: "  (").map { String(t[..<$0.lowerBound]) } ?? t
}

// The `wm` rows for a query, best first: a typed md combo, then items.json by exact code, code prefix,
// title prefix ("und" → Undo), then words (each typed word starts a word of the row's title or match text).
func rank(_ query: String) -> [[String: Any]] {
  let q = query.trimmingCharacters(in: .whitespaces).lowercased(), text = british(q)
  let all = loadItems()
  if q.isEmpty { return all }
  var out: [[String: Any]] = []
  let code = { (i: [String: Any]) in (i["autocomplete"] as? String ?? "").lowercased() }
  let coded = { (c: String) in all.first { code($0) == otherCodes[c] ?? c }?["arg"] as? String }
  let parts = q.split(separator: " ").map(String.init)
  if parts.count == 2, let dir = mdDirs[parts[0]], case let action = coded(parts[1]) ?? parts[1], followsMd(action) {
    let destination = dir == "other" ? "Other Display" : dir == "up" ? "Display Above" : dir == "down" ? "Display Below" : pretty(dir) + " Display"
    let layout = all.first { $0["arg"] as? String == action }.map(name) ?? pretty(action)
    out.append(["title": "Move to \(destination)  ·  \(layout)  (\(q))",
                "subtitle": (spans[action] != nil ? "The top window there takes the rest; the window" : "The window") + " behind fills this display (⌥: it stays put)",
                "arg": "display:\(dir):\(action)", "autocomplete": q,
                "icon": ["path": dir == "other" ? "icons/md.png" : "icons/md-\(dir).png"]])
  }
  var used = Set<Int>()
  let take = { (test: ([String: Any]) -> Bool) -> [[String: Any]] in
    var r: [[String: Any]] = []
    for (k, i) in all.enumerated() where !used.contains(k) && test(i) { used.insert(k); r.append(i) }
    return r
  }
  let words = text.split(separator: " ").map(String.init)
  out += take { code($0) == otherCodes[q] ?? q }
  out += take { !code($0).isEmpty && code($0).hasPrefix(q) }
  out += take { ($0["title"] as? String ?? "").lowercased().hasPrefix(text) }
  out += take { i in
    let own = ((i["match"] as? String ?? "") + " " + (i["title"] as? String ?? "")).lowercased()
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    return words.allSatisfy { w in own.contains { $0.hasPrefix(w) } }
  }
  return out
}

// The `wm` list (`wm vm` lists minimised windows instead).
// push: the `wp` keyword, where only the front window moves, so the placement rows say so.
func list(_ query: String, push: Bool = false) {
  let q = query.trimmingCharacters(in: .whitespaces).lowercased()
  if q == "vm" || q.hasPrefix("vm ") { minimisedList(String(q.dropFirst(2)).trimmingCharacters(in: .whitespaces)); return }
  var out = rank(q)
  if push {
    let own: Set<String> = multiWindow.union(["undo", "minimize", "help", ""]) // these keep their own subtitle
    out = out.map { i in
      var i = i
      let a = i["arg"] as? String ?? ""
      guard !own.contains(a), !a.hasPrefix("group:") else { return i }
      i["subtitle"] = !a.hasPrefix("display") ? "Moves only this window"
        : spans[a.split(separator: ":").last.map(String.init) ?? ""] != nil ? "The window behind stays put; the top window there still takes the rest"
        : "Moves only this window; the window behind stays put"
      return i
    }
  }
  FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["items": out]))
}

// A typed code (e.g. "l", "md ctt", "mdr", "maximize") to the action it runs: the top row of the `wm` list.
func resolve(_ code: String) -> String {
  guard !code.trimmingCharacters(in: .whitespaces).isEmpty else { return "" }
  return rank(code).first { ($0["valid"] as? Bool) != false }?["arg"] as? String ?? ""
}

// Display picker, named by where each display sits relative to the window's display.
func displayList() {
  let src = cgWindows().first.map { screenIndex(bounds($0)) } ?? 0
  let sf = screenFrames.isEmpty ? .zero : screenFrames[src]
  var used: [String: Int] = [:]
  var items: [[String: Any]] = []
  for (i, s) in screens.enumerated() where i != src {
    let f = screenFrames[i], dx = f.midX - sf.midX, dy = f.midY - sf.midY
    var dir = abs(dx) >= abs(dy) ? (dx < 0 ? "Left" : "Right") : (dy < 0 ? "Top" : "Bottom")
    used[dir, default: 0] += 1
    if used[dir]! > 1 { dir += " \(used[dir]!)" }
    let size = "\(Int(s.frame.width))×\(Int(s.frame.height))"
    items.append(["title": "\(dir) Display", "subtitle": "\(s.localizedName)  ·  \(size)" + (i == 0 ? "  ·  Main display" : ""),
                  "arg": "\(i)", "match": "\(dir) \(s.localizedName)"])
  }
  if items.isEmpty { items = [["title": "Only one display", "valid": false]] }
  FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["items": items]))
}

// MARK: window switcher
func otherWindows() -> [Win] {
  if let p = env["wm_fake_windows"], let d = try? Data(contentsOf: URL(fileURLWithPath: p)) { // tests
    return (try? JSONDecoder().decode([Win].self, from: d)) ?? []
  }
  let ws = cgWindows()
  guard let f = ws.first else { return [] }
  let home = screenIndex(bounds(f))
  return ws.dropFirst().map { winOf($0, home: home) }
}

func switchList() {
  var items = windowItems(otherWindows(), suffix: "")
  if items.isEmpty { items = [["title": "No other windows", "valid": false]] }
  FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["items": items]))
}

// Bring the window to the front AND give it keyboard focus, so the next `wm` or `wp` acts on it.
// The app is activated first; raising the window again afterwards stops the app's previous
// key window from coming back on top once the activation lands. Only this window comes forward:
// the app's other windows keep their place (making the app "frontmost" would bring them all).
func focus(_ win: Win) {
  guard let w = findAX(win.pid, win.rect) else { return }
  let app = AXUIElementCreateApplication(win.pid)
  AXUIElementSetAttributeValue(w, kAXMainAttribute as CFString, kCFBooleanTrue)
  AXUIElementSetAttributeValue(w, kAXFocusedAttribute as CFString, kCFBooleanTrue)
  AXUIElementPerformAction(w, kAXRaiseAction as CFString)
  NSRunningApplication(processIdentifier: win.pid)?.activate()
  usleep(40_000)
  AXUIElementSetAttributeValue(app, kAXFocusedWindowAttribute as CFString, w)
  AXUIElementPerformAction(w, kAXRaiseAction as CFString)
}

// What each app says its windows are (frame and title), asked of all the apps at the same time, so one slow app
// doesn't hold up the rest.
func reported(_ pids: [pid_t]) -> [pid_t: [(CGRect, String)]] {
  var found = [[(CGRect, String)]](repeating: [], count: pids.count)
  found.withUnsafeMutableBufferPointer { buf in
    let out = buf
    DispatchQueue.concurrentPerform(iterations: pids.count) { k in
      out[k] = axWindows(pids[k]).compactMap { w in axFrame(w).map { ($0, axTitle(w)) } }
    }
  }
  var all: [pid_t: [(CGRect, String)]] = [:]
  for (k, pid) in pids.enumerated() { all[pid] = found[k] }
  return all
}
// Is a window the system lists at r a window in its own right? The system also lists popups, bubbles and sheets,
// which belong to a window; the app doesn't report those as windows. frames: the windows its app reports (an app
// that reports none gets the benefit of the doubt).
func isWindow(_ r: CGRect, _ frames: [CGRect]) -> Bool {
  frames.isEmpty || frames.contains { near($0, r) || offBy($0, r) <= 60 }
}

// Alfred rows for a window list: this display first, a divider, then other displays. Popups and the like are left out.
func windowItems(_ all: [Win], suffix: String) -> [[String: Any]] {
  let titles = reported(Array(Set(all.map { $0.pid })))
  let others = all.filter { w in isWindow(w.rect, (titles[w.pid] ?? []).map { $0.0 }) }
  let item = { (w: Win) -> [String: Any] in
    let name = titles[w.pid]?.first(where: { near($0.0, w.rect) })?.1 ?? ""
    let arg = (try? JSONEncoder().encode(w)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    return ["title": w.app + (name.isEmpty ? "" : "  —  " + name),
            "subtitle": (w.here ? "On This Display" : "On Another Display") + "  ·  " + whereOnScreen(w.rect) + suffix,
            "match": w.app + " " + name, "arg": arg,
            "icon": ["type": "fileicon", "path": NSRunningApplication(processIdentifier: w.pid)?.bundleURL?.path ?? ""]]
  }
  let here = others.filter { $0.here }.map(item), away = others.filter { !$0.here }.map(item)
  var items = here
  if !away.isEmpty {
    if !here.isEmpty { items.append(["title": "On Another Display", "subtitle": "", "valid": false, "match": "~divider~"]) }
    items += away
  }
  return items
}

// Where a window sits, so look-alike windows (several Terminals) can be told apart: "left, 960×1055".
func whereOnScreen(_ r: CGRect) -> String {
  let v = visible(screenIndex(r))
  guard v.width > 0 else { return "\(Int(r.width))×\(Int(r.height))" }
  let x = (r.midX - v.minX) / v.width
  let side = r.width > 0.9 * v.width ? "full width" : x < 0.4 ? "left" : x > 0.6 ? "right" : "middle"
  return "\(side), \(Int(r.width))×\(Int(r.height))"
}

// MARK: minimised windows (`wm vm`)
// Every minimised window of every running app, read from each app at the same time. Nothing is
// hard-coded: `wm vm mail` filters this list by app name and window title.
func minimisedWindows() -> [(Win, String)] {
  let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
  var found = [[(Win, String)]](repeating: [], count: apps.count)
  found.withUnsafeMutableBufferPointer { buf in
    let out = buf
    DispatchQueue.concurrentPerform(iterations: apps.count) { k in
      let pid = apps[k].processIdentifier, name = apps[k].localizedName ?? ""
      out[k] = axWindows(pid).compactMap { w in
        guard isMinimised(w), let f = axFrame(w) else { return nil }
        return (Win(pid: pid, app: name, X: f.minX, Y: f.minY, W: f.width, H: f.height, here: false), axTitle(w))
      }
    }
  }
  return found.flatMap { $0 }
}

func minimisedList(_ filter: String) {
  let words = filter.lowercased().split(separator: " ").map(String.init)
  var items: [[String: Any]] = minimisedWindows().compactMap { (w, title) in
    let text = (w.app + " " + title).lowercased()
    guard words.allSatisfy({ text.contains($0) }) else { return nil }
    let arg = (try? JSONEncoder().encode(w)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    return ["title": w.app + (title.isEmpty ? "" : "  —  " + title), "subtitle": "Minimised  ·  Return brings it back",
            "arg": "unminimize:" + arg, "autocomplete": "vm " + filter,
            "icon": ["type": "fileicon", "path": NSRunningApplication(processIdentifier: w.pid)?.bundleURL?.path ?? ""]]
  }
  if items.isEmpty { items = [["title": "No minimised windows", "valid": false]] }
  FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["items": items]))
}

func loadMinimised() -> [Win] {
  guard let d = try? Data(contentsOf: URL(fileURLWithPath: minimisedPath)) else { return [] }
  return (try? JSONDecoder().decode([Win].self, from: d)) ?? []
}

// Remote "Unminimise": the window this tool minimised most recently, else any minimised window.
// Returns false when nothing is minimised.
func unminimizeLast() -> Bool {
  var stack = loadMinimised()
  let all = minimisedWindows()
  while let last = stack.popLast() {
    if let hit = all.first(where: { $0.0.pid == last.pid && near($0.0.rect, last.rect) }) ?? all.first(where: { $0.0.pid == last.pid }) {
      if let d = try? JSONEncoder().encode(stack) { writeCache(d, minimisedPath) }
      if let j = try? JSONEncoder().encode(hit.0), let js = String(data: j, encoding: .utf8) { unminimize(js) }
      return true
    }
  }
  if let d = try? JSONEncoder().encode(stack) { writeCache(d, minimisedPath) }
  guard let any = all.first, let j = try? JSONEncoder().encode(any.0), let js = String(data: j, encoding: .utf8) else { return false }
  unminimize(js)
  return true
}

func unminimize(_ json: String) {
  guard let d = json.data(using: .utf8), let win = try? JSONDecoder().decode(Win.self, from: d) else { return }
  let minimised = axWindows(win.pid).filter(isMinimised)
  guard let w = minimised.first(where: { axFrame($0).map { near($0, win.rect) } ?? false }) ?? minimised.first else { return }
  AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
  guard let f = axFrame(w) else { return }
  moves.append(Move(pid: win.pid, before: space(f), after: space(f), kind: "unmin"))
  focus(Win(pid: win.pid, app: win.app, X: f.minX, Y: f.minY, W: f.width, H: f.height, here: true))
}

func loadState() -> State? {
  guard let d = try? Data(contentsOf: URL(fileURLWithPath: statePath)) else { return nil }
  return try? JSONDecoder().decode(State.self, from: d)
}

// Returns the gap the window was asked to fill and the frame it actually took.
@discardableResult
func fill(_ win: Win, _ state: State) -> (CGRect, CGRect)? {
  guard let w = findAX(win.pid, win.rect), !isFullScreen(w) else { return nil }
  let r = state.rect
  let target = CGRect(x: state.keepWidth ? win.X : r.x, y: r.y, width: state.keepWidth ? win.W : r.w, height: r.h)
  var got = setFrame(w, pid: win.pid, target, from: win.rect, keepIn: visible(screenIndex(r.rect)))
  if state.label == "right" || state.label == "bottom" { got = toOuterEdge(w, pid: win.pid, got, plan: target, outer: state.label) }
  AXUIElementPerformAction(w, kAXRaiseAction as CFString)
  return (target, got)
}

// How far the placed window may end up from the size it was asked for when the window filling the gap can't fit
// (an app's minimum or maximum size): nil, no limit ("Always give way"); 0, none ("Keep my layout"); else a fraction
// ("Give way a little", up to the percentage set, 25 by default).
enum GiveWay {
  static let limit: Double? = {
    switch env["fill_conflict"]?.lowercased() ?? "" {
    case "always": return nil
    case "never": return 0
    default:
      let percent = env["give_way_percent"]?.trimmingCharacters(in: CharacterSet(charactersIn: " %")) ?? ""
      return max(0, Double(percent) ?? 25) / 100
    }
  }()
}

// r, moved only on the edge that meets the filler, kept within the give-way limit of the planned size.
func limited(_ r: CGRect, plan: CGRect, side: String) -> CGRect {
  guard let p = GiveWay.limit else { return r }
  let across = side == "left" || side == "right", planned = across ? plan.width : plan.height
  let size = min(max(across ? r.width : r.height, planned * (1 - p)), planned * (1 + p))
  var out = r
  switch side {
  case "right": out.size.width = size
  case "left": out.origin.x = r.maxX - size; out.size.width = size
  case "bottom": out.size.height = size
  default: out.origin.y = r.maxY - size; out.size.height = size
  }
  return out
}

// The placed window meets the filling window's inner edge. If the filler keeps a larger minimum size, it spills
// into the placed window's space and the placed window gives way; if the filler has a maximum size, it stops short
// and the placed window grows into the slack. How far it may go is the "When it won't fit" setting (GiveWay); past
// that, the filler sits partly underneath the placed window, or a gap is left.
func makeRoom(_ w: AXUIElement, pid: pid_t, _ front: CGRect, plan: CGRect, filler: CGRect, gap g: CGRect, side: String, v: CGRect) -> CGRect {
  guard GiveWay.limit != 0 else { return front }
  var r = front
  switch side {
  case "right": r.size.width = filler.minX - (g.minX - front.maxX) - front.minX
  case "left": let x = filler.maxX + (front.minX - g.maxX); r.size.width = front.maxX - x; r.origin.x = x
  case "bottom": r.size.height = filler.minY - (g.minY - front.maxY) - front.minY
  default: let y = filler.maxY + (front.minY - g.maxY); r.size.height = front.maxY - y; r.origin.y = y
  }
  r = limited(r, plan: plan, side: side)
  guard !near(r, front), r.width >= 100, r.height >= 100 else { return front }
  let got = setFrame(w, pid: pid, r, from: front, keepIn: v, record: false)
  ledger.lock() // `md` may still be filling the display it left, on another thread
  if let k = moves.lastIndex(where: { $0.pid == pid && near($0.after.rect, front) }) { moves[k].after = space(got) } // Undo still finds it
  ledger.unlock()
  return got
}

func pick() {
  var items: [[String: Any]] = []
  if let state = loadState() { items = windowItems(state.others, suffix: "  ·  Fill the \(state.label) side") }
  if items.isEmpty { items = [["title": "Nothing to fill", "valid": false]] }
  FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: ["items": items]))
}

// A short, low "nope" (Basso) when there's nothing to act on: Back 4 with only three windows, Undo with no history,
// Unminimise with nothing minimised.
// Chosen to differ from the usual alert sound and from message sounds.
func nope() {
  guard let sound = NSSound(contentsOfFile: "/System/Library/Sounds/Basso.aiff", byReference: true) else { return }
  sound.play()
  let end = Date().addingTimeInterval(min(sound.duration, 1.5))
  while sound.isPlaying && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
}

// MARK: Alfred Remote
// do:<action>    a layout or display move, filled from the window behind
// unminimize     reopen the most recently minimised window (a "nope" sound if there is none)
// push:<action>  the same, but only the front window moves (like wp); push:group:<mode> moves a group (wp mdv)
// back:<n>       bring the nth most recent other window to the front
func remote(_ cmd: String) {
  let c = cmd.split(separator: ":", maxSplits: 1).map(String.init)
  let kind = c.first ?? "", rest = c.count > 1 ? c[1] : ""
  func run(_ arg: String) {
    arg.hasPrefix("group:") ? groupMove(arg, remote: true) : arg.hasPrefix("display") ? displayMove(arg, backfill: true, remote: true) : arrange(arg)
  }
  switch kind {
  case "back": // counted in windows: a popup or bubble in front is not one
    let ws = cgWindows().map { winOf($0, home: -1) }
    let known = reported(Array(Set(ws.map { $0.pid })))
    let real = ws.filter { w in isWindow(w.rect, (known[w.pid] ?? []).map { $0.0 }) }
    if let n = Int(rest), n > 0, n < real.count { focus(real[n]) } else { nope() }
  case "unminimize":
    if !unminimizeLast() { nope() }
  case "push":
    if rest.hasPrefix("group:") { groupMove(rest, remote: true) } else if rest.hasPrefix("display") { displayMove(rest, backfill: false, remote: true) } else { placeOnly(rest) }
  case "do":
    run(rest)
  default: break
  }
}

// MARK: Adapted from Rectangle
// The calculations below are adapted from Rectangle (https://github.com/rxhanson/Rectangle):
// center, center prominently, almost maximise, maximise, maximise height, corners, sixths,
// make smaller / larger, move left / right / up / down, next / previous display (display transfer
// and display order), tile all and cascade. They use Rectangle's default settings.
//
// MIT License
//
// Copyright (c) 2019-2026 Ryan Hanson
// Based on the Spectacle app, Copyright (c) 2017 Eric Czarny eczarny@gmail.com
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

// Sixths: (column, row) on a landscape screen (3 × 2) and on a portrait screen (2 × 3), rows from the top.
let sixths: [String: (lc: Int, lr: Int, pc: Int, pr: Int)] = [
  "top-left-sixth": (0, 0, 0, 0), "top-center-sixth": (1, 0, 0, 1), "top-right-sixth": (2, 0, 1, 0),
  "bottom-left-sixth": (0, 1, 0, 2), "bottom-center-sixth": (1, 1, 1, 1), "bottom-right-sixth": (2, 1, 1, 2),
]
let corners: [String: (Double, Double)] = ["top-left": (0, 0), "top-right": (0.5, 0), "bottom-left": (0, 0.5), "bottom-right": (0.5, 0.5)]

// Rectangle's CenterCalculation: same size, centred; anything larger than the screen is clipped to it.
func centered(_ w: CGRect, _ v: CGRect) -> CGRect {
  if w.height > v.height && w.width > v.width { return v }
  var r = w
  if w.height > v.height { r.size.height = v.height; r.origin.y = v.minY }
  else { r.origin.y = ((v.height - w.height) / 2).rounded() + v.minY }
  if w.width > v.width { r.size.width = v.width; r.origin.x = v.minX }
  else { r.origin.x = ((v.width - w.width) / 2).rounded() + v.minX }
  return r
}

func singleRect(_ action: String, _ w: CGRect, _ v: CGRect) -> CGRect? {
  if let c = corners[action] { return part(v, x: (c.0, c.0 + 0.5), y: (c.1, c.1 + 0.5)) }
  if let s = sixths[action] {
    let portrait = v.height > v.width
    let cols = portrait ? 2.0 : 3.0, rows = portrait ? 3.0 : 2.0
    let c = Double(portrait ? s.pc : s.lc), r = Double(portrait ? s.pr : s.lr)
    return part(v, x: (c / cols, (c + 1) / cols), y: (r / rows, (r + 1) / rows))
  }
  switch action {
  case "center":
    return centered(w, v)
  case "center-prominently": // centred, then lifted by a quarter of the free height
    var r = centered(w, v)
    r.origin.y -= 0.25 * (v.height - r.height)
    return r
  case "almost-maximize": // 90% of the screen, centred, no gaps
    let s = CGSize(width: (v.width * 0.9).rounded(), height: (v.height * 0.9).rounded())
    return CGRect(x: ((v.width - s.width) / 2).rounded() + v.minX, y: ((v.height - s.height) / 2).rounded() + v.minY,
                  width: s.width, height: s.height)
  case "maximize":
    return v.insetBy(dx: gap, dy: gap)
  case "maximize-height":
    return CGRect(x: w.minX, y: v.minY + gap, width: w.width, height: v.height - 2 * gap)
  case "smaller", "larger":
    return changeSize(w, v, grow: action == "larger")
  case "move-left", "move-right": // to that edge, centred top to bottom
    var r = w
    r.origin.x = action == "move-left" ? v.minX : v.maxX - w.width
    r.origin.y = ((v.height - w.height) / 2).rounded() + v.minY
    if w.height >= v.height { r.size.height = v.height; r.origin.y = v.minY }
    return r
  case "move-up", "move-down": // to that edge, centred left to right
    var r = w
    r.origin.y = action == "move-up" ? v.minY : v.maxY - w.height
    r.origin.x = ((v.width - w.width) / 2).rounded() + v.minX
    if w.width >= v.width { r.size.width = v.width; r.origin.x = v.minX }
    return r
  default:
    return nil
  }
}

// Rectangle's ChangeSizeCalculation: 30 px steps; edges against the screen stay there ("curtain" resizing);
// a window won't shrink below a quarter of the screen.
func changeSize(_ w: CGRect, _ v: CGRect, grow: Bool) -> CGRect {
  let step: CGFloat = grow ? 30 : -30
  let tol: CGFloat = gap <= 0 ? 5 : gap
  let atL = abs(w.minX - v.minX) <= tol, atR = abs(w.maxX - v.maxX) <= tol
  let atT = abs(w.minY - v.minY) <= tol, atB = abs(w.maxY - v.maxY) <= tol
  var r = w
  r.size.width += step
  r.origin.x -= (step / 2).rounded(.down)
  if atR { r.origin.x = v.maxX - r.width - gap; if atL { r.size.width = v.width - 2 * gap } }
  if atL { r.origin.x = v.minX + gap }
  if r.width >= v.width { r.size.width = v.width }
  r.size.height += step
  r.origin.y -= (step / 2).rounded(.down)
  if atT { r.origin.y = v.minY + gap; if atB { r.size.height = v.height - 2 * gap } }
  if atB { r.origin.y = v.maxY - gap - r.height }
  if r.height >= v.height { r.size.height = v.height; r.origin.y = v.minY }
  if atL && atR && atT && atB && step < 0 { // a maximised window shrinks around its centre
    r = CGRect(x: w.minX - (step / 2).rounded(.down), y: w.minY - (step / 2).rounded(.down),
               width: w.width + step, height: w.height + step)
  }
  if !grow && (r.width < max(1, (v.width * 0.25).rounded(.down)) || r.height < max(1, (v.height * 0.25).rounded(.down))) {
    return w
  }
  return r
}

// Rectangle's display order: bands of displays that overlap top to bottom, top band first, each band left to right.
func orderedScreens() -> [Int] {
  let f = screens.map { $0.frame } // Cocoa coordinates (y up), as Rectangle uses here
  let byTop = f.indices.sorted { a, b in
    if f[a].maxY != f[b].maxY { return f[a].maxY > f[b].maxY }
    if f[a].minX != f[b].minX { return f[a].minX < f[b].minX }
    return f[a].minY > f[b].minY
  }
  var bands: [[Int]] = []
  var bandMinY = CGFloat.greatestFiniteMagnitude
  for i in byTop {
    if !bands.isEmpty, f[i].maxY > bandMinY { bands[bands.count - 1].append(i); bandMinY = min(bandMinY, f[i].minY) }
    else { bands.append([i]); bandMinY = f[i].minY }
  }
  return bands.flatMap { $0.sorted { f[$0].minX != f[$1].minX ? f[$0].minX < f[$1].minX : f[$0].minY > f[$1].minY } }
}

// Rectangle's DisplayTransfer: keep edges the window touches, keep its size, keep its centre otherwise.
// Returns the new frame and whether it touched every edge (then it is maximised on the new display).
func transfer(_ w: CGRect, from s: CGRect, to d: CGRect) -> (CGRect, Bool) {
  let tol = 4 + gap
  enum Contact { case neither, start, end, both }
  func one(_ wo: CGFloat, _ wl: CGFloat, _ so: CGFloat, _ sl: CGFloat, _ dO: CGFloat, _ dl: CGFloat) -> (CGFloat, CGFloat, Contact) {
    let startInset = wo - so, endInset = (so + sl) - (wo + wl)
    let atStart = startInset <= tol, atEnd = endInset <= tol
    func clamp(_ x: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(x, lo), hi) }
    if atStart && atEnd {
      let a = clamp(startInset, 0, dl / 2), b = clamp(endInset, 0, dl / 2)
      return (dO + a, dl - a - b, .both)
    }
    let len = min(wl, dl), slack = dl - len
    if atStart { return (dO + clamp(startInset, 0, slack), len, .start) }
    if atEnd { return (dO + dl - len - clamp(endInset, 0, slack), len, .end) }
    let frac = (wo + wl / 2 - so) / sl
    return (clamp(dO + frac * dl - len / 2, dO, dO + slack), len, .neither)
  }
  guard s.width > 0, s.height > 0, d.width > 0, d.height > 0 else { return (w, false) }
  var h = one(w.minX, w.width, s.minX, s.width, d.minX, d.width)
  var v = one(w.minY, w.height, s.minY, s.height, d.minY, d.height)
  let turns = (s.width > s.height && d.height > d.width) || (s.height > s.width && d.width > d.height)
  if turns {
    let oneEdge = { (c: Contact) in c == .start || c == .end }
    if h.2 == .both, oneEdge(v.2), w.width < h.1 { h = (d.minX + (d.width - w.width) / 2, w.width, h.2) }
    else if v.2 == .both, oneEdge(h.2), w.height < v.1 { v = (d.minY + (d.height - w.height) / 2, w.height, v.2) }
  }
  return (CGRect(x: h.0, y: v.0, width: h.1, height: v.1), h.2 == .both && v.2 == .both)
}

func nextPrevDisplay(_ w: AXUIElement, pid: pid_t, _ fb: CGRect, _ si: Int, next: Bool) {
  let order = orderedScreens(), n = order.count
  guard n > 1, let k = order.firstIndex(of: si) else { nope(); return }
  let dest = order[(k + (next ? 1 : n - 1)) % n], dv = visible(dest)
  let (r, all) = transfer(fb, from: visible(si), to: dv)
  setFrame(w, pid: pid, all ? dv.insetBy(dx: gap, dy: gap) : r, from: fb, keepIn: dv)
}

// Tile All (grid), Cascade All and Cascade Active App, for the windows on the front window's display.
func arrangeAll(_ action: String, front: [String: Any], screen si: Int) {
  let v = visible(si), fpid = pidOf(front)
  var ws = cgWindows().filter { screenIndex(bounds($0)) == si }
  if action == "cascade-active-app" { ws = ws.filter { pidOf($0) == fpid } }
  let found: [(AXUIElement, pid_t, CGRect)] = ws.compactMap { c in
    let b = bounds(c), pid = pidOf(c)
    guard let w = findAX(pid, b), !isFullScreen(w) else { return nil }
    return (w, pid, b)
  }
  guard !found.isEmpty else { return }
  let d: CGFloat = 30
  switch action {
  case "tile-all":
    let n = found.count, cols = Int(ceil(sqrt(Double(n)))), rows = Int(ceil(Double(n) / Double(cols)))
    let size = CGSize(width: v.width / CGFloat(cols), height: v.height / CGFloat(rows))
    for (i, x) in found.enumerated() {
      let r = CGRect(x: v.minX + size.width * CGFloat(i % cols), y: v.minY + size.height * CGFloat(i / cols),
                     width: size.width, height: size.height)
      setFrame(x.0, pid: x.1, r, from: x.2, keepIn: v)
    }
  case "cascade-all": // back to front, so the front window ends on top
    for (i, x) in found.reversed().enumerated() {
      setFrame(x.0, pid: x.1, CGRect(origin: CGPoint(x: v.minX + d * CGFloat(i), y: v.minY + d * CGFloat(i)), size: x.2.size),
               from: x.2, keepIn: v)
      AXUIElementPerformAction(x.0, kAXRaiseAction as CFString)
    }
  default: // cascade-active-app: the front window goes last, on top; all take its size
    let list = Array(found.dropFirst()) + [found[0]], n = CGFloat(list.count), fr = found[0].2
    let size = CGSize(width: min(fr.width, v.width - (n - 1) * d), height: min(fr.height, v.height - (n - 1) * d))
    let right = fr.midX > v.midX, bottom = fr.midY > v.midY
    for (i, x) in list.enumerated() {
      let k = CGFloat(i)
      let px = right ? v.maxX - size.width - d * k : v.minX + d * k
      let py = bottom ? v.maxY - size.height - d * (n - 1 - k) : v.minY + d * k
      setFrame(x.0, pid: x.1, CGRect(origin: CGPoint(x: px, y: py), size: size), from: x.2, keepIn: v)
      AXUIElementPerformAction(x.0, kAXRaiseAction as CFString)
    }
  }
}

// MARK: main
// "x y w h" (anything after the four numbers is ignored): used by the test commands.
func rect(_ t: Substring) -> CGRect? {
  let n = t.split(separator: " ").prefix(4).compactMap { Double($0) }
  return n.count == 4 ? CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) : nil
}
let args = CommandLine.arguments
let cmd = args.count > 1 ? args[1] : "", a2 = args.count > 2 ? args[2] : ""
// A frozen app can't hold things up for more than a second (the macOS default is 6).
if cmd != "list" && cmd != "resolve" { AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0) }
switch cmd {
case "move" where a2 == "help", "arrange" where a2 == "help", "choose" where a2 == "help": // `wm ?`, `wm help`
  if let url = URL(string: guideURL) { NSWorkspace.shared.open(url) }
case "move" where a2.hasPrefix("unminimize:"), "arrange" where a2.hasPrefix("unminimize:"), "choose" where a2.hasPrefix("unminimize:"):
  unminimize(String(a2.dropFirst("unminimize:".count)))
case "move" where a2.hasPrefix("group:"), "arrange" where a2.hasPrefix("group:"), "choose" where a2.hasPrefix("group:"): groupMove(a2)
case "move" where a2.hasPrefix("display"): displayMove(a2, backfill: false)
case "arrange" where a2.hasPrefix("display"), "choose" where a2.hasPrefix("display"): displayMove(a2, backfill: true)
case "list": list(a2, push: args.count > 3 && args[3] == "push")
case "move" where !a2.isEmpty: placeOnly(a2)
case "arrange" where !a2.isEmpty: arrange(a2)
case "choose" where !a2.isEmpty: arrange(a2, choose: true)
case "pick": pick()
case "display-list": displayList()
case "display-to" where !a2.isEmpty:
  let st = ((try? String(contentsOfFile: displayStatePath, encoding: .utf8)) ?? "1|").split(separator: "|", omittingEmptySubsequences: false)
  if st.first == "group" { // picked for `wp mdv` and the like
    let ws = cgWindows()
    if let f = ws.first, let t = Int(a2), t >= 0, t < screens.count, t != screenIndex(bounds(f)) {
      groupTo(t, from: screenIndex(bounds(f)), mode: st.count > 1 ? String(st[1]) : "visible", ws)
    } else { nope() }
    break
  }
  moveTo(Int(a2) ?? -1, backfill: st.first != "0", layout: st.count > 1 && !st[1].isEmpty ? String(st[1]) : nil)
case "switch-list": switchList()
case "focus" where !a2.isEmpty:
  if let d = a2.data(using: .utf8), let w = try? JSONDecoder().decode(Win.self, from: d) { focus(w) }
case "fill" where !a2.isEmpty:
  if let s = loadState(), let d = a2.data(using: .utf8), let w = try? JSONDecoder().decode(Win.self, from: d), let (t, got) = fill(w, s),
     let fp = s.frontPid, let fr = s.front?.rect, let fw = findAX(fp, fr) {
    // Picked from the list: the placed window gives way or grows to meet the picked one, then stays on top.
    var now = makeRoom(fw, pid: fp, fr, plan: s.plan?.rect ?? fr, filler: got, gap: t, side: s.label, v: visible(screenIndex(fr)))
    if s.label == "bottom", liftedY(got, top: now.maxY + gap) != nil, let ww = findAX(w.pid, got) { lift(ww, pid: w.pid, got, top: now.maxY + gap) }
    if s.label == "top" { now = lift(fw, pid: fp, now, top: got.maxY + gap) }
    var all = loadHistory()
    if var last = all.popLast() { // this fill belongs to the same Undo step as the move that opened the picker
      if let k = last.lastIndex(where: { $0.pid == fp && near($0.after.rect, fr) }) { last[k].after = space(now) }
      all.append(last + moves); moves = []
      saveHistory(all)
    }
    AXUIElementPerformAction(fw, kAXRaiseAction as CFString)
  }
case "remote" where !a2.isEmpty: remote(a2)
case "resolve": print(resolve(a2))
case "give-way" where args.count == 11: // tests: give-way <side> <plan x y w h> <wanted x y w h>
  let n = args[3...].compactMap { Double($0) }.map { CGFloat($0) }
  if n.count == 8 {
    let r = limited(CGRect(x: n[4], y: n[5], width: n[6], height: n[7]), plan: CGRect(x: n[0], y: n[1], width: n[2], height: n[3]), side: a2)
    print([r.minX, r.minY, r.width, r.height].map { String(Int($0.rounded())) }.joined(separator: " "))
  }
case "target" where args.count == 4: // tests: target "<x y w h>" "<x y w h flags>, …" (s standard, m main, f focused, n minimised)
  let candidates = args[3].split(separator: ",").compactMap { t -> Candidate? in
    let flags = t.split(separator: " ").dropFirst(4).joined()
    return rect(t).map { Candidate(frame: $0, standard: flags.contains("s"), main: flags.contains("m"),
                                   focused: flags.contains("f"), minimised: flags.contains("n")) }
  }
  if let b = rect(a2[...]) { print(chooseTarget(b, candidates).map(String.init) ?? "none") }
case "top-layer" where args.count == 3: // tests: top-layer "<x y w h>, …" (front to back): the indices that show
  print(topLayer(a2.split(separator: ",").compactMap(rect)).map(String.init).joined(separator: " "))
case "scaled" where args.count == 5: // tests: scaled <window> <from area> <to area>
  if let r = rect(a2[...]), let s = rect(args[3][...]), let d = rect(args[4][...]) {
    let o = scaled(r, from: s, to: d)
    print([o.minX, o.minY, o.width, o.height].map { String(Int($0.rounded())) }.joined(separator: " "))
  }
case "grow" where args.count == 5: // tests: grow <layout x y w h> <usable area> "<x y w h>, …" (the other windows)
  if let r = rect(a2[...]), let v = rect(args[3][...]) {
    let o = grown(r, in: v, others: args[4].split(separator: ",").compactMap(rect), spacing: 0)
    print([o.minX, o.minY, o.width, o.height].map { String(Int($0.rounded())) }.joined(separator: " "))
  }
case "spot" where args.count == 4: // tests: spot <corner or sixth> <usable area>: where that layout goes
  if let v = rect(args[3][...]), let o = singleRect(a2, v, v) {
    print([o.minX, o.minY, o.width, o.height].map { String(Int($0.rounded())) }.joined(separator: " "))
  }
case "lift" where args.count == 4: // tests: lift <window x y w h> <highest top>: where its top goes, or "stays"
  if let r = rect(a2[...]), let top = Double(args[3]) { print(liftedY(r, top: CGFloat(top)).map { String(Int($0)) } ?? "stays") }
case "usable" where args.count == 5: // tests: usable <frame> <visible frame> <leave room for the Dock: 1 or 0>
  if let f = rect(a2[...]), let v = rect(args[3][...]) {
    let o = usableArea(f, v, leaveDock: args[4] == "1")
    print([o.minX, o.minY, o.width, o.height].map { String(Int($0.rounded())) }.joined(separator: " "))
  }
case "is-window" where args.count == 4: // tests: is-window "<x y w h>" "<x y w h>, …" (the windows the app reports)
  if let b = rect(a2[...]) { print(isWindow(b, args[3].split(separator: ",").compactMap(rect))) }
default:
  FileHandle.standardError.write("usage: wmtool list|arrange|choose|move|pick|fill|display-list|display-to|switch-list|focus|remote|resolve\n".data(using: .utf8)!)
  exit(1)
}
settle()
if !moves.isEmpty { saveHistory(loadHistory() + [moves]) }

# Grafiti Kolajı Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The user lays out several PNG graffiti pieces on the real shutter and Kepenk draws them as if sprayed on: split per slat, taking relief, shade and glint, and also on the lock screen.

**Architecture:**
- **Core:** pure, tested logic.
  - Collage model and coordinate fitting.
  - Hit testing, resize, rotate and clamping.
  - Slat slices.
  - File storage and undo history.
- **App layer:** works in three steps.
  - It renders the collage once into a "paint sheet" bitmap, with relief, at the size of the shutter face.
  - It shows that sheet on every `SlatLayer` and on the bar through a `paint` sublayer, using that slat's `contentsRect` slice.
  - Edit mode lowers the shutter without locking, only on the screen under the cursor, and adds an edit view on top of it.

**Tech Stack:** Swift 5, AppKit, Core Animation, Core Graphics, ImageIO; swiftc without Xcode; test runner `./test.sh`.

**Spec:** `docs/superpowers/specs/2026-12-03-kepenk-grafiti-design.md`

## Global Constraints

- **macOS 13+**, universal build (`./build.sh --universal` must still build). No new third-party dependencies.
- **Core:** Logic in `Sources/Core` must not import AppKit, and it is tested through `./test.sh`. Every new test group is added to `Tests/main.swift`.
- **Storage:**
  - Folder: `~/Library/Application Support/Kepenk/Graffiti/`.
  - Files: `collage.json` and `<uuid>.png`.
  - Writes are atomic.
  - A corrupt JSON becomes `collage.json.bak` and the collage counts as empty.
- **Import limits:**
  - The long side is reduced to 2048 px or less.
  - A file over 50 MB, or one that cannot be read, is rejected.
  - At most 40 pieces.
  - The minimum piece width is 24 pt.
  - A new piece goes in the middle, at 25% of the face width. Several files are each offset slightly from the previous one.
- **Paint:** coverage 92%. At the slat joint (top 2 pt) the paint becomes 35% transparent. Light metal-grain noise is added.
- **Layer order:** slat texture < paint < glint/shade. The note and the clock stay above the graffiti.
- **Edit mode:**
  - No lock.
  - Idle close, the note flow and the handle are disabled.
  - The shutter comes down only on the screen under the cursor.
  - While a piece is dragged, only that piece shows as a plain layer without relief. When the mouse is released, the sheet is rendered again off the main thread. The main thread must not be held longer than 100 ms.
- **Keys and gestures:**
  - ⌘Z undo, up to 50 steps.
  - Delete/Backspace deletes.
  - Esc means Cancel and asks if there are changes.
  - Return means Done.
  - Trackpad rotation or ⌥ + corner drag rotates. With ⇧ it snaps to 15° steps.
  - Double click and key-to-open are turned off in this mode.
- **Screens:** Coordinates are stored against the face of the screen being edited (`refAspect`). Other screens scale the whole collage uniformly and center it: `min(width ratio, height ratio)`.
- **Strings:** Every new string goes into the `S` table in Turkish and English. Placeholders use `%@` / `%ld`.
- **Commits:** Every commit ends with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01T9C4fWbYK9y8Ent8inJrox
  ```
- **Repo:** No personal paths or hardware details go into the repo. Do not push; integration is the user's decision.

## Review Focus

1. **`contentsRect` direction:** The y origin of `contentsRect` on macOS layers is easy to get wrong. If a slat shows the slice of another slat, or the graffiti comes out upside down, that is a failure. `--render-graffiti` (Task 4) writes the per-slat drawing and the closed image side by side so they can be compared.
2. **Screens with a different shape:**
   - The collage must be fitted and centered on a screen whose shape differs from the edited screen, for example an ultrawide.
   - Pieces must not shift relative to each other.
   - Covered by `fitTests` in Task 1, which uses a 16:10 reference with a 21:9 target and a 16:10 reference with a 4:3 target.
3. **Shutter rises in the middle of editing** (lock screen, screen change, another screen being connected): edit mode must close without saving. Neither the overlay nor the edit view may stay hanging on screen. Covered by the `rebuildOverlays` scenario in Task 5's manual check.
4. **Collage whose PNG was deleted:**
   - Drawing skips the missing piece and no crash happens.
   - The missing piece is not shown in edit mode either.
   - Pressing Done removes it from the record.
   - Covered by `missingFilesTests` in Task 2.
5. **Large / tall images:**
   - A very tall image (aspect 10) or one 1 px wide must not exceed the minimum width or the face boundary.
   - Its center stays on the face.
   - Covered by `clampTests` in Task 1.

---

### Task 1: Core: Collage model and geometry

**Files:**
- Create: `Sources/Core/Graffiti.swift`
- Test: `Tests/GraffitiTests.swift`, `Tests/main.swift` (group `graffiti`)

**Interfaces:**
- Produces:
  ```swift
  struct GraffitiPiece: Codable, Equatable { var id: UUID; var file: String; var cx, cy, width, aspect, rotation: Double }
  struct GraffitiCollage: Codable, Equatable { var pieces: [GraffitiPiece]; var visible: Bool; var refAspect: Double
      static let empty = GraffitiCollage(pieces: [], visible: true, refAspect: 0.625) }
  struct PieceFrame: Equatable { var cx, cy, w, h, rotation: Double }   // points, inside the face, y from the bottom
  struct FaceFit { init(refAspect: Double, faceWidth: Double, faceHeight: Double)
      func frame(of: GraffitiPiece) -> PieceFrame
      func piece(_ base: GraffitiPiece, from: PieceFrame) -> GraffitiPiece }
  func rebased(_ c: GraffitiCollage, faceWidth: Double, faceHeight: Double) -> GraffitiCollage
  func hitPiece(_ c: GraffitiCollage, fit: FaceFit, x: Double, y: Double) -> Int?        // topmost wins
  enum Corner: CaseIterable { case bl, br, tl, tr }
  func hitCorner(_ f: PieceFrame, x: Double, y: Double, radius: Double) -> Corner?
  func corners(_ f: PieceFrame) -> [Corner: (x: Double, y: Double)]
  func resized(_ f: PieceFrame, corner: Corner, toX: Double, toY: Double, minWidth: Double) -> PieceFrame // opposite corner fixed, aspect kept
  func rotated(_ f: PieceFrame, by delta: Double, snap: Bool) -> PieceFrame                                   // snap = 15°
  func clamped(_ f: PieceFrame, faceWidth: Double, faceHeight: Double) -> PieceFrame                          // center inside the face
  func bringToFront(_ c: GraffitiCollage, index: Int) -> GraffitiCollage
  func newPiecePlacement(count: Int, index: Int, aspect: Double, faceWidth: Double, faceHeight: Double) -> PieceFrame
  struct UnitRect: Equatable { var x, y, w, h: Double }   // y origin at the bottom
  func slatSlice(index: Int, faceHeight: Double, geo: SlatGeometry) -> UnitRect   // slat i, closed
  func barSlice(faceHeight: Double, geo: SlatGeometry) -> UnitRect
  ```
- The face is in points: `faceWidth = W - 2*railWidth`, `faceHeight = H - geo.boxHeight`.
  - `y = 0` is the bottom edge of the bar.
  - In the closed state, slat i sits between `geo.barHeight + i*geo.slatHeight` and `+ geo.slatHeight`.

- [ ] **Step 1: Write the failing tests** (`graffitiTests()`), with these assertions:
  - **fitTests:**
    - `FaceFit(refAspect: 0.625, faceWidth: 1600, faceHeight: 1000)`: the piece `cx 0.5, cy 0.5, width 0.25, aspect 2` gives the frame `cx 800, cy 500, w 400, h 800`.
    - Same piece on a 21:9 target `FaceFit(refAspect: 0.625, faceWidth: 2520, faceHeight: 1080)`: `fitW = 1728` (1080/0.625), offset x = 396, so the frame is `cx 1260, cy 540, w 432`.
    - On a 4:3 target `faceWidth 1200, faceHeight 900`: `fitW = 1200`, `fitH = 750`, offset y = 75. For `cy 0.0`, the frame has `cy 75`.
    - The ratio between two pieces' distance and their widths is the same on every target (pieces do not shift relative to each other).
    - Round trip: `fit.piece(p, from: fit.frame(of: p)) == p` (tolerance 1e-9).
  - **rebasedTests:** A collage made on 16:10 and rebased onto a 21:9 face:
    - Gets `refAspect = 1080/2520`.
    - Every piece's point frame on the 21:9 face stays the same before and after.
  - **hitTests:**
    - Two overlapping pieces: the click hits the later one in the array.
    - A piece rotated 45°: a point inside its axis-aligned box but outside the piece itself is `nil`.
    - `hitCorner` with radius 10: a point 8 pt from the `tr` corner returns `.tr`.
  - **resizeTests:**
    - Dragging the `tr` corner keeps `bl` fixed and keeps `h/w == aspect`.
    - Dragging it smaller than the minimum gives `w == 24`.
    - With rotation 90°, the fixed corner still stays fixed (tolerance 1e-6).
  - **rotateTests:**
    - With snap, `rotated(by: 0.2)` from rotation 0 gives `π/12 = 0.2618`.
    - Without snap it gives `0.2`.
  - **clampTests:**
    - A center outside the face is pulled to the face edge.
    - A piece with aspect 10 and a piece 1 px wide clamp to the minimum width of 24 and keep their center on the face.
  - **orderTests:** In `bringToFront(c, index: 0)`, the old first piece moves to the end and the order of the others is kept.
  - **placementTests:**
    - `newPiecePlacement(count: 1, index: 0, aspect: 1, faceWidth: 1600, faceHeight: 1000)` gives `cx 800, cy 500, w 400`.
    - With `count: 3`, the centers are different from each other and all stay on the face.
  - **sliceTests:** With `faceHeight 1000` and the default `SlatGeometry`:
    - `barSlice == UnitRect(x: 0, y: 0, w: 1, h: 0.046)`.
    - `slatSlice(index: 0) == (0, 0.046, 1, 0.030)`.
    - `slatSlice(index: 2).y == 0.106`.
  - **codableTests:** JSON encode/decode gives the same `GraffitiCollage`.

- [ ] **Step 2: Run** `./test.sh`. Expected: compile error (`GraffitiPiece` not defined).
- [ ] **Step 3: Implement** the signatures above in `Sources/Core/Graffiti.swift`.
  - The fit: `fitW = min(faceW, faceH / refAspect)`, `fitH = fitW * refAspect`, with the origin in the middle.
  - Hit and corner calculations are done by rotating the point into the piece's local coordinates.
- [ ] **Step 4: Run** `./test.sh`. Expected: `18 test grubu, 0 hata`.
- [ ] **Step 5: Commit**: `feat(core): grafiti kolaj modeli ve geometrisi`.

### Task 2: Core: Storage and undo

**Files:**
- Create: `Sources/Core/GraffitiStore.swift`
- Test: `Tests/GraffitiStoreTests.swift`, `Tests/main.swift` (group `graffitiStore`)

**Interfaces:**
- Consumes: `GraffitiCollage` (Task 1).
- Produces:
  ```swift
  final class GraffitiStore { init(dir: URL)
      var dir: URL { get }
      func load() -> GraffitiCollage                      // missing file → .empty; corrupt → .bak + .empty
      @discardableResult func save(_ c: GraffitiCollage) -> Bool   // atomic
      func existing(_ c: GraffitiCollage) -> GraffitiCollage       // drops pieces whose file is missing
      func removeOrphans(keeping c: GraffitiCollage)              // deletes PNGs no longer in the collage
      func url(for p: GraffitiPiece) -> URL }
  let graffitiMaxPieces = 40
  let graffitiMaxFileBytes = 50 * 1024 * 1024
  struct GraffitiHistory { init(limit: Int = 50)
      mutating func push(_ c: GraffitiCollage); mutating func undo() -> GraffitiCollage?; var canUndo: Bool { get } }
  ```

- [ ] **Step 1: Write the failing tests** in a temporary folder (`FileManager.default.temporaryDirectory/kepenk-test-<uuid>`). Name the test functions after the scenarios in this list.
  - **Empty folder:** `load() == .empty`.
  - **save → load:** returns the same collage. No `*.tmp` stays in the folder.
  - **Corrupt JSON:** for the content `"{bozuk"`:
    - `load() == .empty`.
    - `collage.json.bak` exists and its content is `"{bozuk"`.
  - **missingFilesTests:** For a collage of 2 pieces where only one PNG exists:
    - `existing(c).pieces.count == 1`.
    - `load()` still returns 2 pieces, so the record is kept.
  - **removeOrphans:** A PNG that is not in the collage is deleted. The others stay.
  - **History:**
    - After 3 pushes, `undo` returns the 3rd, then the 2nd, then the 1st, then `nil`.
    - With `limit: 2` and 3 pushes, it returns 2 items, then `nil`.

- [ ] **Step 2: Run** `./test.sh`. Expected: compile error.
- [ ] **Step 3: Implement.**
  - `save`: write `collage.json.tmp`, then `replaceItemAt` / `moveItem`. Use `JSONEncoder` with `.sortedKeys`.
  - `load` creates the folder.
- [ ] **Step 4: Run** `./test.sh`. Expected: `19 test grubu, 0 hata`.
- [ ] **Step 5: Commit**: `feat(core): grafiti kaydı ve geri alma`.

### Task 3: App: Import and library

**Files:**
- Create: `Sources/App/GraffitiLibrary.swift`

**Interfaces:**
- Consumes: `GraffitiStore`, `GraffitiHistory`, the limits (Task 2), `GraffitiCollage` (Task 1).
- Produces:
  ```swift
  final class GraffitiLibrary {
      static let shared: GraffitiLibrary          // dir: ~/Library/Application Support/Kepenk/Graffiti
      var collage: GraffitiCollage { get }        // missing files dropped (existing)
      var onChange: (() -> Void)?
      func image(for p: GraffitiPiece) -> CGImage? // cached
      enum ImportError: Error { case unreadable(String), tooLarge(String), limit }
      func importImage(at url: URL) throws -> (file: String, aspect: Double)   // PNG copy, ≤2048 px
      func commit(_ c: GraffitiCollage)           // save + removeOrphans + clear cache + onChange
      func setVisible(_ v: Bool)
      func removeAll() }
  ```

- [ ] **Step 1: Implement.**
  - Import: check the file size (`graffitiMaxFileBytes`), load the thumbnail with `CGImageSourceCreateThumbnailAtIndex` (`kCGImageSourceThumbnailMaxPixelSize: 2048`, `CreateThumbnailFromImageAlways`, `CreateThumbnailWithTransform`), write `<uuid>.png` with `CGImageDestination`, and keep alpha.
  - `limit` is checked by the caller. `importImage` throws `.limit` only when `collage.pieces.count >= 40`; the editor also counts the pieces added in its own session.
- [ ] **Step 2: Build** `./build.sh`. Expected: `✓ build/Kepenk.app hazır`.
- [ ] **Step 3: Commit**: `feat(app): grafiti içe alma ve kütüphane`.

### Task 4: App: Paint sheet, per-slat drawing, lock image

**Files:**
- Create: `Sources/App/GraffitiArt.swift`
- Modify: `Sources/App/ShutterView.swift` (`SlatLayer` + `apply` + `setTheme`), `Sources/App/ThemeArt.swift` (`composeClosed`, `closedImage`), `Sources/App/LockManager.swift:145`, `Sources/App/ShutterController.swift` (`applyTheme`), `Sources/App/main.swift`

**Interfaces:**
- Consumes: `FaceFit`, `slatSlice`, `barSlice` (Task 1); `GraffitiLibrary` (Task 3).
- Produces:
  ```swift
  extension ThemeArt {
      static func paintSheet(_ c: GraffitiCollage, lib: GraffitiLibrary, theme: ThemeID,
                             face: CGSize, scale: CGFloat, excluding: UUID? = nil) -> CGImage? }   // nil: empty/hidden
  ShutterView.setPaint(_ sheet: CGImage?)        // paint sublayer on every slat and on the bar
  ThemeArt.closedImage(_:pixelSize:scale:note:graffiti: CGImage?)   // new parameter, default nil
  ```

- [ ] **Step 1: Write `paintSheet`.**
  - Use the face size and `ThemeArt.bitmap`. Each piece is drawn by translate → rotate → `draw` at its `FaceFit` frame, with alpha 0.92.
  - **Relief:** `clip(to:mask:)` with the paint image itself as the mask, then `.multiply`. For each slat band, draw a grey gradient that is 1.0 in the middle and 0.62 toward the joints. Use 0.55 for the bar band.
  - Add a `.multiply` noise pattern with ±6% brightness.
  - On the top 2 pt row of each slat, apply `.destinationOut` with alpha 0.35.
  - The work can run off the main thread, because `bitmap` uses its own context.
- [ ] **Step 2: Add the `paint` sublayer** to `SlatLayer`, between the texture and `glint`, with `contentsGravity = .resize`.
  - Its frame is the slat's bounds. `contentsRect` is `slatSlice(index: i)`.
  - Add a paint layer of the same kind to the bar: `x: rw … W-rw`, `barSlice`.
  - If `setPaint(nil)`, hide them all.
  - If the y direction comes out wrong (Review Focus 1), apply `1 - y - h` only here.
- [ ] **Step 3: Wire it up.**
  - `ShutterController.applyTheme()` renders a sheet for each overlay on a background queue, using the overlay's face size and `backingScaleFactor`, then calls `setPaint` on main.
  - `GraffitiLibrary.shared.onChange` also calls `applyTheme`.
  - `LockManager` passes the sheet for that screen to `closedImage`, or nil when `collage.visible == false`.
  - `composeClosed` draws the sheet at `CGRect(x: rw, y: 0, width: W-2rw, height: H-boxHeight)` after the slats and before the text.
- [ ] **Step 4: Add the `--render-graffiti <out-dir>` debug flag** (`main.swift`).
  - It uses a temporary `GraffitiStore` and does not touch the user's collage.
  - It draws its own sample PNG (transparent background, colored "KEPENK" text) into a temporary folder.
  - It places that PNG in the middle twice, once at 40% width and once rotated 20°.
  - It writes:
    - `graffiti-closed.png`: the `closedImage` drawing.
    - `graffiti-slats.png`: an offscreen render of the per-slat `paint` layers in a closed `ShutterView` layout, via `CALayer.render(in:)`.
- [ ] **Step 5: Verify.**
  - Run `./build.sh && build/Kepenk.app/Contents/MacOS/Kepenk --render-graffiti <scratch>`.
  - Open both images. Expected:
    - In both, the graffiti is in the same place and the same direction.
    - It is split at the joint lines.
    - It is darker toward the joints.
    - It stays below the note and clock text.
- [ ] **Step 6: Measure.** `./build.sh run --debug-frames`, then lower and raise the shutter 3 times with the graffiti and 3 times without it. Expected: the dropped-frame difference is within ±2 frames.
- [ ] **Step 7: Commit**: `feat(app): grafiti dokulu boya tabakası ve kilit resmi`.

### Task 5: App: Edit mode

**Files:**
- Create: `Sources/App/GraffitiEditor.swift` (controller), `Sources/App/GraffitiEditView.swift` (view)
- Modify: `Sources/App/ShutterController.swift`, `Sources/App/ShutterView.swift`, `Sources/App/AppDelegate.swift`

**Interfaces:**
- Consumes: Tasks 1–4.
- Produces:
  ```swift
  ShutterController.closeForGraffiti(on screen: NSScreen)  // trial run on a single screen
  ShutterController.isGraffitiEditing: Bool
  ShutterController.onGraffitiEditEnded: (() -> Void)?     // the shutter has risen
  final class GraffitiEditor { init(controller: ShutterController, library: GraffitiLibrary)
      func begin()           // screen under the cursor; ignored if the shutter is not fully open
      func cancelSilently()  // shutter rose / screen changed: close without saving }
  ```

- [ ] **Step 1: ShutterController.**
  - `closeForGraffiti` sets `isTrialRun = true` and `isGraffitiEditing = true`. Only that screen's overlay is shown in `showOverlays` / `finishClosed`.
  - When the shutter settles it calls `onClosed` as usual. In AppDelegate, `shutterSettled` returns early if `isGraffitiEditing`: no lock and no note.
  - `finishOpened` and `rebuildOverlays`, when they run during editing, call `editor.cancelSilently()`.
  - The handle is hidden during editing. The idle check is skipped if `isGraffitiEditing`.
  - In `ShutterView`, `mouseDown`/`keyDown` go to the edit view when one is present. Double click does not open the shutter.
- [ ] **Step 2: GraffitiEditView** (a subview of `ShutterView`, full-screen and transparent).
  - **Layers:** the selection frame and 4 corner handles, plus a plain `CALayer` for the piece being dragged.
  - **Toolbar:** below the box. It has + Ekle, Sil, Vazgeç and Bitti, as an `NSVisualEffectView` with buttons.
  - **Mouse:** `mouseDown` → hit test, `bringToFront`, start the drag.
    - At the start of a drag, render the sheet asynchronously with `excluding: id` and show the piece as a plain layer.
    - On `mouseUp`, render the full sheet asynchronously. Remove the plain layer when the render finishes.
  - **Rotation:** `rotate(with:)` handles trackpad rotation; ⌥ + corner rotates; ⇧ snaps.
  - **Keys:** `keyDown`: Delete/Backspace, ⌘Z (`GraffitiHistory`), Esc, Return. Every change does `history.push` first.
  - **Drop:** `registerForDraggedTypes([.fileURL])`; dropped pieces are placed at the drop point.
  - **File panel:** + Ekle opens `NSOpenPanel` with `allowedContentTypes: [.image]` and multiple selection. Raise the panel's level to `.screenSaver + 1`; use the same level for `NSAlert`.
  - Import errors are collected and shown in a single `NSAlert` (`graffitiImportFailed` + file names).
  - When the limit is hit, the rest are skipped and `graffitiLimit` is shown.
- [ ] **Step 3: GraffitiEditor.**
  - At start, the collage is converted to points with that screen's `FaceFit`.
  - On Done, `rebased` to that screen's face, `library.commit`, then `controller.open()`.
  - On Cancel, the PNGs imported during the session are deleted (`removeOrphans(keeping: old collage)`), then `open()`.
  - Esc with changes shows an `NSAlert` with Kaydet / Kaydetme / İptal.
- [ ] **Step 4: Build** `./build.sh`. Expected: `✓ build/Kepenk.app hazır`.
- [ ] **Step 5: Commit**: `feat(app): grafiti düzenleme modu`.

### Task 6: Menu, Settings, strings, debug flag, docs

**Files:**
- Modify: `Sources/Core/Strings.swift`, `Sources/App/AppDelegate.swift` (menu), `Sources/App/SettingsWindow.swift`, `Sources/App/main.swift` / `AppDelegate` (`--graffiti-now`), `README.md`, `CHANGELOG.md` (`## Unreleased`)
- Test: `Tests/StringsTests.swift` (the existing all-keys test covers the new keys automatically)

**Interfaces:**
- New `S` keys (tr / en):

  | Key | Turkish | English |
  |---|---|---|
  | `graffitiEdit` | "Grafiti Düzenle…" | "Edit Graffiti…" |
  | `graffitiSection` | "Grafiti" | "Graffiti" |
  | `graffitiShow` | "Grafitileri göster" | "Show graffiti" |
  | `graffitiEditButton` | "Düzenle…" | "Edit…" |
  | `graffitiClearAll` | "Tümünü Sil" | "Remove All" |
  | `graffitiClearConfirm` | "Bütün grafitiler silinsin mi?" | "Remove all graffiti?" |
  | `graffitiAdd` | "+ Ekle" | "+ Add" |
  | `graffitiDelete` | "Sil" | "Delete" |
  | `graffitiCancel` | "Vazgeç" | "Cancel" |
  | `graffitiDone` | "Bitti" | "Done" |
  | `graffitiSaveChanges` | "Değişiklikler kaydedilsin mi?" | "Save your changes?" |
  | `graffitiSave` | "Kaydet" | "Save" |
  | `graffitiDiscard` | "Kaydetme" | "Don't Save" |
  | `graffitiImportFailed` | "Şu dosyalar eklenemedi: %@" | "These files couldn't be added: %@" |
  | `graffitiLimit` | "En fazla %ld grafiti eklenebilir." | "You can add up to %ld pieces." |

- [ ] **Step 1: Write the failing test.** Add `expect(tr(.graffitiLimit, .en).contains("%ld"), "graffitiLimit %ld")` to `stringsTests`. Run `./test.sh`; expected: compile error (`graffitiLimit` not defined).
- [ ] **Step 2:** Add the keys to the `S` table. Run `./test.sh`; expected: `19 test grubu, 0 hata`.
- [ ] **Step 3: Menu, Settings and debug flag.**
  - **Menu:** add "Grafiti Düzenle…" under "Not Bırak ve İndir…".
  - **Settings:** add a "Grafiti" section: Düzenle…, Grafitileri göster, and Tümünü Sil with a confirmation. Increase the window height.
  - **Debug flag:** `--graffiti-now` opens edit mode 0.5 s after launch.
- [ ] **Step 4:** Write the Graffiti section in `README.md`, in Turkish with one English line. Add an `## Unreleased` entry to `CHANGELOG.md`.
- [ ] **Step 5: Build** `./build.sh --universal`. Expected: `✓ build/Kepenk.app hazır`.
- [ ] **Step 6: Commit**: `feat: grafiti menüsü, ayarları ve metinleri`.

### Task 7: Manual end-to-end check

- [ ] Run `./build.sh run --graffiti-now`, then check each step.
  - Add 3 PNGs with + Ekle. Move, resize and rotate them (trackpad and ⌥). Use ⌘Z, delete one, then press Bitti.
  - Lower the shutter. The graffiti must split per slat, and the slats must open up and shake as it comes down.
  - Turn on locking and lower the shutter. The same graffiti must be on the lock screen on both screens, with the correct fit on the second screen.
  - Start editing and press Esc. You must be asked about the changes, and Kaydetme must restore the old collage.
  - Start editing, then lock the Mac with ⌃⌘Q. After unlocking, no editing remnant may remain (Review Focus 3).
  - Delete a PNG from the folder and lower the shutter. There must be no crash and the other pieces must be drawn (Review Focus 4).
  - Turn off "Grafitileri göster". The graffiti must not appear on the shutter or on the lock screen.
- [ ] Run `./test.sh`. Expected: `19 test grubu, 0 hata`.

# DragFight

DragFight is a macOS menu-bar app that turns system-wide drag operations into a tiny SpriteKit overlay game. When you drag files, text, images, or UI elements anywhere on your desktop, a pixel-art character spawns and battles the dragged item near your cursor.

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later
- Apple Silicon or Intel Mac

## Build Instructions

1. Open the project in Xcode:

   ```bash
   open DragFight.xcodeproj
   ```

2. Select the **DragFight** scheme and your Mac as the run destination.

3. Set your **Signing Team** under Target → Signing & Capabilities if needed.

4. Build and run with **⌘R**.

The app runs as a menu-bar agent (`LSUIElement`) with no Dock icon.

## Required Permissions

DragFight detects drags system-wide and needs at least one of the following:

| Permission | Purpose |
|------------|---------|
| **Input Monitoring** (primary) | CGEvent tap for global mouse down/drag/up |
| **Accessibility** (fallback) | NSEvent global monitor if the event tap is unavailable |

On first launch, DragFight prompts for permissions. You can also manage them in **Settings → Permissions** or in **System Settings → Privacy & Security**.

### Grant Input Monitoring manually

1. Open **System Settings → Privacy & Security → Input Monitoring**
2. Enable **DragFight**
3. Quit and relaunch DragFight if detection does not start immediately

### Grant Accessibility manually (fallback)

1. Open **System Settings → Privacy & Security → Accessibility**
2. Enable **DragFight**

## How to Use

1. Launch DragFight from Xcode or the built app bundle.
2. Click the **fencing figure** icon in the menu bar.
3. Ensure DragFight is **Enabled**.
4. Drag anything with the left mouse button:
   - Files in Finder
   - Selected text
   - Images from browsers
   - UI elements in apps like Slack, VS Code, Figma, Notes
5. Watch the character chase your cursor, attack every ~500 ms, and show damage popups.
6. Release the mouse button to end the session:
   - **HP enabled + target defeated:** `VICTORY!` with confetti
   - **Otherwise:** character waves goodbye

## Settings

Open **Settings…** from the menu bar (or **⌘,** when Settings is focused):

- **Character:** Knight, Huntress, Koro
- **Attack Frequency:** Slow (800 ms), Normal (500 ms), Fast (300 ms)
- **HP Mode:** Enabled (100 HP, victory possible) or Disabled (visual-only combat)
- **Visual Effects:** Slash, sparks, screen shake, confetti

## Custom Character Sprites

All three characters ship with real animated sprite-sheet art. The system uses sprite
sheets when present and falls back to the procedural art for anything missing (so **idle +
run alone already look great**).

Each character has a distinct combat style:

- **Knight** — melee. Damage only lands when the knight has actually reached the file.
- **Huntress** — ranged. Draws her bow and fires a fast **arrow** that deals damage on impact.
- **Koro** — melee swordsman (Zoro-inspired). Lands a rapid **3-hit katana combo** up close.

### Bundled art (credits — all CC0 / free for commercial use)

- **Knight** — "Free Knight" by Mattz Art (xzany): <https://xzany.itch.io/free-knight-2d-pixel-art>
- **Huntress** — "Huntress" by LuizMelo (CC0): <https://luizmelo.itch.io/huntress>
- **Koro** — "Martial Hero" samurai by LuizMelo (CC0): <https://luizmelo.itch.io/martial-hero>

### Adding / changing a pack

Each animation is one **horizontal strip PNG** (all frames in a single row). To add art for
a kind, in Xcode open `DragFight/Resources/Assets.xcassets` and add an **Image Set** named
`<kind>_<state>`:

- **kinds:** `knight`, `huntress`, `koro`
- **states:** `idle`, `run`, `ride`, `fight`, `jump`, `attack`, `celebrate`, `goodbye`

For example: `huntress_idle`, `huntress_run`, `koro_attack`, …

Drag the strip PNG into the Image Set's **Universal** slot and set **Scales → Single Scale**
so the pixels stay crisp.

Then open `DragFight/Character/CharacterSpriteSheet.swift` and add/adjust the per-kind
`layout(for:)` entries so `frameCount` / `fps` match your strips. Build and run.

> Missing states fall back to a related state (e.g. `ride → run`, `fight → attack`) and
> ultimately to the procedural art, so you can add animations incrementally. Good CC0 packs:
> LuizMelo (<https://luizmelo.itch.io>) and Mattz Art (<https://xzany.itch.io>).

## Architecture

```
DragFight/
├── App/              App lifecycle, orchestration (MVVM)
├── MenuBar/          MenuBarExtra UI
├── Overlay/          Click-through NSPanel overlay per screen
├── SpriteKit/        GameScene + session coordinator
├── Character/        Character FSM + movement physics
├── Combat/           HP, attacks, damage popups, effects
├── Accessibility/    Drag detection, permissions, cursor tracking
├── Settings/         SwiftUI settings + UserDefaults store
└── Supporting/       Programmatic pixel-art texture generator
```

## Step-by-Step Testing

1. **Build & launch** — Run from Xcode; confirm no Dock icon appears.
2. **Menu bar** — Click the menu-bar icon; verify Enable/Disable/Settings/Quit items.
3. **Permissions** — Grant Accessibility; confirm Settings shows **Granted** (Input Monitoring is optional).
4. **Finder file drag** — Drag a file; knight spawns, target icon appears, attacks fire.
5. **Damage popups** — Confirm `-10` and occasional `CRITICAL -50` float upward and fade.
6. **HP victory** — With HP enabled, hold drag until HP reaches 0; release for `VICTORY!`.
7. **Early release** — Release before HP hits 0; character goodbye animation plays.
8. **Text drag** — Drag selected text in Notes; target shows text icon.
9. **Settings** — Switch to Huntress/Koro, Fast attacks, disable effects, disable HP.
10. **Disable toggle** — Disable DragFight; drags should not spawn overlay.
11. **Full-screen app** — Enter full-screen Safari/Notes; drag should still show overlay.
12. **Multi-monitor** — Drag on external display; character tracks on correct screen.
13. **Performance** — After a drag session ends, confirm overlay hides and CPU stays low in Activity Monitor.

## Known MVP Limitations

- Any left-button drag triggers the game (including window moves/resizes).
- Dragged content is represented by a **floating icon**, not the actual dragged pixels.
- File-type HP rules, sound effects, XP, and achievements are planned for post-MVP.

## Distribution (.dmg)

Build a drag-and-drop disk image with the bundled script:

```bash
./scripts/build_dmg.sh
```

This builds the Release app, signs it, lays it out next to an **Applications** shortcut,
and writes `dist/DragFight-<version>.dmg`. Recipients open the `.dmg` and drag **DragFight**
into **Applications**.

### First launch on another Mac

The app needs **Accessibility** (Privacy & Security → Accessibility) to detect drags. Grant it,
then relaunch.

Because the app is **not notarized**, Gatekeeper blocks the first launch. The user must
**right-click DragFight.app → Open → Open**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/DragFight.app
```

### Signed + notarized release (no Gatekeeper prompt)

If you have an Apple Developer ID, set these before running the script:

```bash
export CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
export NOTARY_PROFILE="dragfight-notary"   # one-time: xcrun notarytool store-credentials …
./scripts/build_dmg.sh
```

The script will sign with the Developer ID, then notarize and staple the `.dmg`.

## License

MIT (add your license here)

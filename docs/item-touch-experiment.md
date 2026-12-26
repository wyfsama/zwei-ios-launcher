# Item bar touch experiment (2026-12-25)

This branch adds a preliminary UIKit interaction over the existing PSP item bar, without bundling game files or altering game code. No permanent HUD buttons are added.

- Tap the bottom-right item strip (or hold and release) to open a temporary panel. The panel's arrows move the **original** cursor one slot; check the highlighted item in the game, then choose Use (triangle) or Move (cross). Close dismisses the panel. Swipe along the item strip also moves the cursor one step. Vertical gestures/cancellations do not trigger commands.
- Move enters the original game's select/move/replace operation; it is not direct drag-and-drop. The original game controls the outcome. The panel does not read the inventory, predict its cursor, or automatically consume an item at a guessed location.
- Discard, absolute slot taps, and double-tap-to-consume are not implemented: the available input API cannot identify the currently selected slot, and the original PSP discard operation has not been independently established. Do not map an unknown input to discard.
- Only enabled for ULJM05392, using the existing PPSSPP game-state guard. The normalized region assumes a centered 480:272 fitted viewport based on the supplied device screenshot; different game display settings, in-game menus, and layouts need device validation. Original PSP menus may use the same buttons for other functions, so confirm the item strip is visible.
- Native callbacks use PPSSPP's controller edge latch; no scheduled repeats or delayed key releases. Background/layout changes cancel the overlay gesture and dismiss the panel.

## Real-device acceptance (not yet verified)

Use a backup save and expendable food, in a quiet village. Verify left/right movement, tap/hold release opening the panel, using the highlighted food once, moving/replacing a disposable item with the game's own cursor, closing/cancelling without consumption, simultaneous joystick or attack, entering/exiting the menu, going to background mid-gesture, correct viewport with both landscape orientations, and no stuck input. If the original cursor doesn't respond reliably to a single press, collect a short recording and adjust input timing before implementing direct slot selection.

Controller mapping references: PPSSPP fixed upstream sceCtrl.h and sceCtrl.cpp; Falcom [PSP item tutorial](https://www.falcom.co.jp/zwei_psp/system/tutorial02.html). A contemporary player walkthrough documents the specific button mapping; it is not a substitute for the device acceptance above.

# Troubleshooting

Open **Session**, then **Connection**. It names the piece that needs attention.

| Connection says | Do this |
|---|---|
| **Helper: Not running** | Open `Glasswright helper.exe`. Look for its icon by the clock, or behind the small arrow there. |
| **Game: Not running**, but it is | Exit the helper from its icon and open it again. If that does not help, report the game's program name from Task Manager. |
| **Game: newer than tested** | The game has been patched since this version. Most pages should still work. Look for an update. |
| **Game: Minimised** | Bring the game back up. The helper reads the screen, so it cannot see a minimised game. |
| **Add-on: Not seen** | See the next section. |
| **Add-on: newer or older than this panel**, or a piece is **older than the rest** | Update all the pieces to the [same version](README.md#update-it). |
| **Update** | A new version is out. *Download page* opens it on your PC. |
| **Touch buttons: On, but the Touch add-on is missing** | Tick **Glasswright: Touch buttons** in the AddOns list. If it is not there, unzip `glasswright-addon` into your AddOns folder and restart the game: the CurseForge and display only versions come without it. |
| **Pictures: Some not downloaded yet** | The game has not fetched them. Visit the area, or let the game finish downloading. |
| **Pictures: Cannot read the game's files** | Use the stained-glass map in the settings, and report the message. |
| **Panel: Not available** | One part has failed and the rest carries on. Please report which. |

## The addon is not seen

1. Type `/glasswright` in game. If nothing answers, the addon is not installed or not ticked in the AddOns list.
2. If it says "off", type `/glasswright on`.
3. Look at the top right corner of the game. If a window, overlay or another addon covers it, type `/glasswright corner tl` to move the strip to the top left.
4. If the game is in exclusive full screen, try windowed full screen.
5. Sharpening, colour filters or picture scaling can blur the strip. Try `/glasswright cell 5`, then `/glasswright dim 60`. To go back: `/glasswright cell 3` and `/glasswright dim 25`.

## Touch buttons

- **The buttons are not there.** Look at Connection. The *Guide me to* buttons also need Polestar. A button whose keys you already use for something else is left out.
- **"Click on the game first".** Windows would not bring the game to the front. Click on the game once. If the game runs as administrator, the buttons cannot reach it.

## Other things

- **The helper will not start, and mentions a port.** Another program is using port 47841. Restart the PC and open the helper first.
- **"Windows protected your PC".** Choose More info, then Run anyway.
- **Buffs, bags or supplies stop during a fight.** The game hides some of these from addons in combat. They catch up when it ends.
- **Crafting is empty.** Open each profession window once.
- **The map is slow the first time.** The helper is finding the pictures in your game folder. It keeps them for next time.
- **Text looks soft on the Edge.** In iCUE, make the widget smaller, then full size again.

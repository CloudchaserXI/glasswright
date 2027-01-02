# Troubleshooting

Open **Session**, then **Connection**. It names the piece that needs attention.

| Connection says | Do this |
|---|---|
| **Helper: Not running** | Open **Cloudchaser Addons** from the Start menu. Look for the plane by the clock, or behind the small arrow there. |
| **Helper: Glasswright is switched off** | Right-click the plane by the clock and tick **Use Glasswright**. |
| **Game: Not found**, but it is open | It has to be open on the same PC as the helper. Close the game and start it again. If that does not help, report the game's program name from Task Manager. |
| **Game: newer than tested** | The game has been patched since this version. Most pages should still work. Look for an update. |
| **Game: Minimised** | Bring the game back up. The helper reads the screen, so it cannot see a minimised game. |
| **Add-on: Not seen**, or **its line can't be read** | See the next section. |
| **Add-on: newer or older than this panel**, or a piece is **older than the rest** | Close the game for a moment: they [update themselves](README.md#update-it). An Edge Panel from before 1.1.0 has to be imported again once. Add-ons you put in yourself are yours to update. |
| **Update** | A new version is ready: close the game and it goes in. If it says *Download page*, the helper could not fetch or run it, and that page has it. |
| **Touch buttons: On, but the Touch add-on is missing** | Tick **Glasswright: Touch buttons** in the AddOns list. If it is not there, turn Touch buttons off and on again from the plane's menu, which adds it, and restart the game. |
| **Pictures: Some not downloaded yet** | The game has not fetched them. Visit the area, or let the game finish downloading. |
| **Pictures: Cannot read the game's files** | Use the stained-glass map in the settings, and report the message. |
| **Panel: Not available** | One part has failed and the rest carries on. Please report which. |

## The chat says the helper is older, or missing

The add-on shows nothing without its helper, the plane by the clock. Close the game for a minute, and a helper that is running updates itself. If the line is there again the next time you log in, run **Set up** from [cloudchaserxi.com/glasswright](https://cloudchaserxi.com/glasswright/). It goes in over the old one and keeps your settings. The line comes once a day at most.

## The addon is not seen

1. Type `/glasswright` in game. If nothing answers, the addon is not installed or not ticked in the AddOns list.
2. If it says "off", type `/glasswright on`.
3. Look at the top right corner of the game. If a window, overlay or another addon covers it, click the Glasswright button by the minimap: each click moves the strip to the next corner. Typing `/glasswright corner tl` does the same, and puts it at the top left.
4. If the game is in exclusive full screen, try windowed full screen.
5. Sharpening, colour filters or picture scaling can blur the strip. Try `/glasswright cell 5`, then `/glasswright dim 60`. To go back: `/glasswright cell 3` and `/glasswright dim 25`.

## Touch buttons

- **The buttons are not there.** Look at Connection. The *Guide me to* buttons also need Polestar. A button whose keys you already use for something else is left out.
- **You use Polestar, and your route is not on the map.** The map follows Polestar's own waypoints, which already use the shortest path. A route set in Shortest Path Forever won't show, so in `/polestar options`, **Integrations**, leave **Hand guiding to Shortest Path Forever** off.
- **"Click on the game first".** Windows would not bring the game to the front. Click on the game once. If the game runs as administrator, the buttons cannot reach it.

## Phone or tablet

- **The page doesn't open.** Check that the device is on the PC's Wi-Fi, not on mobile data or a guest network, and that no VPN is on. Then press **It doesn't open** in the *Phone or tablet* window: it can tell Windows' firewall to let your own network in.
- **It worked before, and now it can't reach the PC.** Is the PC on, and Cloudchaser Addons running? If so, your router may have given the PC a new address: scan the code again. Reserving an address for the PC in the router stops that.
- **The screen goes dark.** The device's own screen timeout does that. Set it longer in its settings.

## The Quill & Compass guide does not follow

Press the button at the top right of the guide. It says what is in the way.

- **"Cloudchaser Addons didn't answer".** Open it from the Start menu.
- **"The browser has been told not to let this page reach the program".** Press the icon at the left of the address and allow it there.
- **It is connected, but nothing arrives.** Close the game and open it again: it only finds new add-ons as it starts. If a window or overlay covers the top right corner of the game, move the strip to another one: with Glasswright, click its button by the minimap. Without it, type `/qclive corner tl`.

## Other things

- **It stops when the game is full screen at a low resolution.** Glasswright reads a thin line in the top right corner of the game. At a lower resolution than your monitor's, that line can end up stretched or covered. Set the game to your monitor's own resolution. If it still stops, click the Glasswright button by the minimap: each click moves the line to the next corner. Typing `/glasswright corner tl` puts it at the top left.
- **The helper will not start, and mentions a port.** Another program is using port 47841. Restart the PC and open the helper first.
- **"Windows protected your PC".** Choose More info, then Run anyway. It asks once: updates do not bring it back.
- **Something is left after the folder was deleted by hand.** Uninstall **Cloudchaser Addons** in Windows' Settings, Apps, Installed apps. It still works, and clears the rest.
- **The set-up window does not find the game.** Press *Choose the game's folder* and pick your World of Warcraft folder.
- **The add-ons could not be put in the game.** Windows would not let the helper write there. Close the game and choose the *Add-ons* line in the plane's menu, or put `glasswright-addon` in by hand.
- **Buffs, bags or supplies stop during a fight.** The game hides some of these from addons in combat. They catch up when it ends.
- **A boss is missing something it drops.** The lists come with Glasswright and are refreshed with each version. Forever is new, so some drops are not known yet. Anything you see drop is added on your PC.
- **A dungeon has no map, or a boss has no number on it.** The game has no maps of the dungeons that are new in Forever. Dungeon Journal does, and with it installed they show here. A boss whose place nobody has written down is only in the names across the top.
- **Something is blank or wrong in a battleground.** That page is a beta and has not been played in a real match yet. What the game won't tell stays blank. After a match, type `/glasswright battle` and [send me](../../issues/new/choose) what it prints, with a picture of the page if you can.
- **A boss is ticked that is back, or not ticked though it is down.** It goes by what you see happen. It starts afresh in a new copy of the dungeon, or after four hours away.
- **The flight countdown is a little out.** The first time you take a flight it is an estimate. It is timed on the way, and right from the next one.
- **"Not saved" on the camera button.** Windows would not let the helper write to your Pictures folder. Controlled folder access, in Windows Security, can do that: allow Cloudchaser Addons there.
- **Crafting is empty.** Open each profession window once.
- **The map is slow the first time.** The helper is finding the pictures in your game folder. It keeps them for next time.
- **Text looks soft on the Edge.** In iCUE, make the widget smaller, then full size again.

# Glasswright

A stained-glass panel for World of Warcraft: Forever, made for the Corsair Xeneon Edge. Every class has its own window, and it lights up with what your character is doing. No Edge? The Companion edition puts the same pages on any second monitor.

![The Character page on a Xeneon Edge](pictures/edge-1-character.jpg)
![The Map page on a Xeneon Edge](pictures/edge-2-map.jpg)

## Set it up

One download: **`glasswright-helper`**. The add-ons, the Companion and the Edge Panel are inside it. It is on [cloudchaserxi.com/glasswright](https://cloudchaserxi.com/glasswright/), with pictures, and on the [latest release](../../releases/latest). Windows only. The Edge Panel needs iCUE 5.47 or newer.

**1. Open it.** Open the zip and double-click `Set up Glasswright`. Windows will probably say **Windows protected your PC**, because it is not signed. Choose **More info**, then **Run anyway**. [Why it is not signed, and how to check it](#is-it-safe).

**2. Say where you will see it, and press Set up.** On a second monitor or on a Xeneon Edge. It finds the game by itself. Was the game open? Close it and open it again.

**3. Log in to the game.** The Glasswright window says when everything is connected.

**4. Put it on your screen.**
- **Second monitor:** drag the Glasswright window across and press the full screen button at its top right. To open it again, double-click the plane by the clock. That is Cloudchaser Addons, the program that runs it all.
- **Xeneon Edge:** choose it in the set-up window, and the panel file is shown to you afterwards. Open iCUE beside it and drag the file into the iCUE window. Then add a page to the Edge and pick Glasswright from the widget list. It fills a whole page. If dragging the file does nothing, press the round **+** at the top of the widget list and pick it there. To see the file again, right-click the plane by the clock and choose **Xeneon Edge: show the panel file**.
- **Phone or tablet:** right-click the plane by the clock, choose **Phone or tablet**, tick the box and scan the code with the phone's camera. Both have to be on the same home network; the PC can be on a cable. If Windows' firewall asks, choose **Allow**. On an iPhone or iPad, press Share, then **Add to Home Screen**, and open it from there for the full screen. On Android, press the four corners at the top for the full screen; for an icon, use **Add to Home screen** in the browser's menu and choose **Create shortcut**.

Open each of your profession windows once in game, so that the Crafting page can learn your recipes.

**Rather do the add-ons yourself?** Untick **Put the add-ons in the game** in the set-up window. `glasswright-addon` holds all three, for `World of Warcraft\_forever_\Interface\AddOns`. `glasswright-addon-display-only` leaves out the [Touch buttons](#touch-buttons), and so does CurseForge.

## The windows

| Class | What lights up |
|---|---|
| Druid | Bear, cat, moon and leaves for their forms. The oak when you are in none |
| Hunter | The wolf while your pet is with you. The arrow fades below 1,000 ammo |
| Mage | Owl for Arcane Intellect, snowflake for Frost or Ice Armor, crystal for Mage Armor, fire while resting or by a campfire |
| Paladin | Hammer for Retribution Aura, dove for Concentration, shield for the others |
| Priest | The eclipse in Shadowform, the sun out of it. The flame is Inner Fire |
| Rogue | The raven in stealth, the lantern out of it. The daggers with a weapon poison on |
| Shaman | Four stones for four totems, the wolf for Ghost Wolf, the lightning for Lightning Shield |
| Warlock | The imp while a demon is out, green fire for Demon Skin or Demon Armor, one shard for each Soul Shard up to three |
| Warrior | Sword for Battle Stance, shield for Defensive, fire for Berserker |

Cracks spread as your gear wears. The quest lantern lights for a hand-in, the chest dims as your bags fill, the forge burns when you can make something, and the sand runs down as you near your next level. All of it is also written as text or a number, so nothing depends on colour.

While you rest at an inn or in a city, or settle by a campfire, each window does something of its own. By a campfire its light plays up the glass, and the panel counts down to your camp buffs, then shows the minutes left on them. The glass brightens and dims with the game's day and night.

## The other pages

- **Map:** where you are, your quests here and the way to anyone you need. On a flight it counts down to the landing. The first time you take a flight that is an estimate, and after that it is timed.
- **In a dungeon:** the map becomes the dungeon's own, with each boss numbered and ticked off as it falls, your quests for it, and what each boss drops, beside the boss's portrait where the game has one. What you have seen drop yourself is marked. The game has no maps of the dungeons that are new in Forever; the Dungeon Journal addon does, and with it installed they show here.
![A dungeon on a Xeneon Edge](pictures/edge-7-dungeon.jpg)
- **In a battleground (beta):** the map becomes the match, with who holds what, the score and how it is likely to end, the flags, your team's places and the next respawn. At the end, both teams' table. The game hides everybody's kills, damage and healing until then, and never shows where the enemy is. This page has not been played in a real match yet, so a part of it may stay blank or be wrong. After a match, `/glasswright battle` prints what it could read: please [send me that](../../issues/new/choose).

- **The camera button** at the top saves a picture of the page you are on in your Pictures folder, under Glasswright.

![Quests](pictures/edge-3-quests.jpg)
![Bags](pictures/edge-4-bags.jpg)
![Crafting](pictures/edge-5-crafting.jpg)
![Session](pictures/edge-6-session.jpg)

**The Companion, on an ordinary monitor**

![The Companion's Character page](pictures/companion-1-character.jpg)

**On a phone**

<img src="pictures/phone-1-dungeon.jpg" alt="A dungeon on a phone" width="360">

## Touch buttons

Optional, and off until you turn them on. If your add-ons came without them, as CurseForge's do, turning them on adds the missing one, and the game needs a restart.

- **Map:** *Guide me to* points Polestar's arrow at the repairs, vendor, auctioneer, innkeeper, class trainer, stable, mailbox or bank its own menu of nearby services would pick, and *Back to the guide* returns it to your step. These need Polestar.
- **Bags:** *Open bags* and *Tidy bags*.

To turn them on, right-click the plane by the clock, choose **Touch buttons**, and read the warning. The same place turns them off.

> **Touch buttons: use at your own risk**
>
> Buttons on the Glasswright panel will press keys in World of Warcraft for you: to open your bags, tidy them, or point Polestar at someone in town.
>
> This is a grey area. Blizzard has not approved it. Its licence does not allow outside programs that make play easier, and it can warn, suspend or close an account.
>
> Do your own research before you turn this on. I use them, and players press keys with a Stream Deck in much the same way, but nobody can promise you that it is safe.
>
> One touch presses one key, once. Nothing is pressed in a fight, and nothing is pressed unless you touch it. Everything else in Glasswright works the same with this off.

One touch presses one key, once: Ctrl and Shift with F1, F2, F3 or F5 to F12. Nothing is pressed in a fight, while you type, or without a touch. A combination you already use is left alone, and its button is not shown. The others are only borrowed for the moment of a touch, so with this off no key is taken from you. Without them, the map works just the same and shows the way to anyone you tap in the *Nearest* list.

## Settings

- **Edge Panel:** the widget's settings in iCUE.
- **Companion:** the gear button at the top right.
- **The strip in game:** Glasswright draws a faint line, two or three pixels high, in the top right corner of the game. If something covers it, move it with `/glasswright corner tl` (or `tr`, `bl`, `br`), or click the Glasswright button by the minimap. `/glasswright minimap` hides or shows that button. `/glasswright off` hides it and stops the addon.
- **For add-on authors:** `Glasswright.GetBlock("Q")` hands another add-on what Glasswright has read, and `Glasswright.OnBlock(fn)` tells it when something changed. The comments in `addon/Glasswright/Data.lua` say what each block holds. `/glasswright strip` hides the strip alone, if you don't use the panel.
- **[Polestar](https://www.curseforge.com/wow/addons/polestar)**, which is optional, adds your next step and the townsfolk to the map. The map follows Polestar's own waypoints, which already use the shortest path. A route set in Shortest Path Forever won't show, so in `/polestar options`, **Integrations**, leave **Hand guiding to Shortest Path Forever** off.

Not working? See [Troubleshooting](TROUBLESHOOTING.md).

## Is it safe?

- **In game** it only shows information, unless you turn on [Touch buttons](#touch-buttons). They are off until you do.
- **The helper**, which runs as **Cloudchaser Addons**, reads that strip off your screen, and map and item pictures out of your game folder. It does not look into the running game. In the game's folder it writes nothing but its own add-on folders, and only if you leave that ticked. The one exception is `Glasswright_Helper`, listed in the game as *Glasswright: helper version*: it is there whenever Glasswright is, holds nothing but the helper's version number, and lets the add-on tell you when the helper is too old for it. The camera button saves its picture in your Pictures folder and sends it nowhere. Only your own PC can open the Companion, unless you turn on **Phone or tablet**.
- **Phone or tablet** is off until you tick it. Then a device you let in by scanning the code can see the pages too, over your own network. It only shows: from there nothing can be pressed, updated or opened. The code works only while its window is open, and **Remove** in the same window puts a device out at once. What it shows travels your home network unencrypted, and never the internet, so leave it off on a network you share with strangers.
- **It can also serve my other project**, the [Quill & Compass](https://cloudchaserxi.com/quill-and-compass/) guide. That stays off unless you tick **Use Quill & Compass** in the menu or set it up yourself. While it is on, that one web page may ask your PC for your class, race, sex, side, level, gold, professions and quest numbers, never your name. No other website gets an answer.
- **Once a day it asks GitHub** whether there is a newer version, and also when the add-on in your game is newer than the helper or when you choose **Check for updates** in the plane's menu. If there is, it downloads it from this page's releases and nowhere else, checks it against the checksum published with it, and swaps it in while the game is closed. It sends nothing about you or your character, though GitHub sees your internet address, as it does when you open this page. To switch it off, right-click the plane and untick **Keep up to date**.
- **It is not signed**, because that needs a paid certificate. Each helper is built by GitHub from the code on this page, not on my PC. The release lists its SHA-256, and `gh attestation verify "Set up Glasswright.exe" --repo CloudchaserXI/glasswright` confirms where it was built.
- If Windows **Smart App Control** is on, it may refuse the helper with no way to allow it. Please do not turn it off for this.

You can also build it yourself: run `helper\build.cmd`, which uses the compiler that comes with Windows.

## Update it

It updates itself, add-ons included, while the game is closed. If a new version arrives while you play, the helper and the panel say so: close the game when it suits you, and a few seconds later you can play on. If a new version will not run on your PC, the old one comes back by itself.

The Edge Panel takes its pages from the helper, so an update rarely needs another import. When one does, the panel says so.

**Coming from 1.0.3 or older?** One last time by hand: download `glasswright-helper`, open it and press **Set up**. The helper is now called Cloudchaser Addons and has a plane for its icon. It replaces the old one and keeps your settings. You can delete the old folder. On an Edge, import the new panel file in iCUE too.

## Remove it

Uninstall **Cloudchaser Addons** in Windows' **Settings, Apps, Installed apps**, like any other program. **Remove Cloudchaser Addons** in the plane's menu does the same.

It takes everything with it: the program and its folder, the **Start with Windows** entry, the Start menu entry, the phones and tablets you let in and their firewall rule, the add-ons in the game and the settings the game saved for them. Only pictures you saved with the camera button stay: they are yours, in Pictures, Glasswright. If you added the panel to an Edge, remove that in iCUE. The zip you downloaded is yours to delete.

Deleted the folder by hand? The same Uninstall in Windows' list clears the rest.

To stop using only Glasswright, untick **Use Glasswright** in the menu instead.

## Bugs and ideas

[Open an issue](../../issues/new/choose). This is a free hobby project: I fix things when I can, with no deadlines and no promised features.

## Licence

Free for noncommercial use under the [PolyForm Noncommercial License 1.0.0](LICENSE). The optional Polestar link is GPL-3.0-only, in its own folder. The fonts, Alegreya Sans, Almendra and Spectral, are under the SIL Open Font License. Where the bosses stand on the maps of the old dungeons comes from [OpenMap](https://www.curseforge.com/wow/addons/openmap), under the MIT Licence, kept in `addon/Glasswright/Maps.lua`. What the bosses drop comes from [LibForeverLoot](https://github.com/Danpiel/LibForeverLoot), also under the MIT Licence, kept in `addon/Glasswright/Drops.lua`; the drops players saw in it are data from [Efficient Games](https://efficient.games), under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

The art was made with Google Gemini and the code with Claude, directed and tested by me.

Made by CloudchaserXI. Not made or endorsed by Blizzard Entertainment or Corsair.

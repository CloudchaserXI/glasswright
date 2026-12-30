# Glasswright

A stained-glass panel for World of Warcraft: Forever, made for the Corsair Xeneon Edge. Every class has its own window, and it lights up with what your character is doing. No Edge? The Companion edition puts the same pages on any second monitor.

![The Character page on a Xeneon Edge](pictures/edge-1-character.jpg)
![The Map page on a Xeneon Edge](pictures/edge-2-map.jpg)

## Which files you need

| | Corsair Xeneon Edge | Any second monitor |
|---|---|---|
| **1. Addon** `glasswright-addon` | Yes | Yes |
| **2. Helper** `glasswright-helper` | Yes | Yes, the Companion is inside |
| **3. Edge Panel** `glasswright-edge-panel` | Yes | No |

The addon download includes [Touch buttons](#touch-buttons), which are off until you turn them on. Would you rather not have them at all? `glasswright-addon-display-only` leaves them out, and so does CurseForge.

They are all on [cloudchaserxi.com/glasswright](https://cloudchaserxi.com/glasswright/), with the steps, and on the [latest release](../../releases/latest). The addon will be on CurseForge too, once it is approved there.

Windows only. The Edge Panel needs iCUE 5.47 or newer.

## Set it up

The same steps, with pictures and download buttons, are at [cloudchaserxi.com/glasswright](https://cloudchaserxi.com/glasswright/).

**1. Addon.** Unzip `glasswright-addon` into `World of Warcraft\_forever_\Interface\AddOns`, so that you have a `Glasswright` folder there. Restart the game if it was open.

**2. Helper.** Right-click `glasswright-helper`, choose **Extract All** and pick a folder of your own, such as `Documents\Glasswright`. Avoid Program Files, because the helper keeps its map pictures beside itself. Open `Glasswright helper.exe`. Its diamond appears by the clock, and the first time a window opens that says what is still missing.

Windows will probably say **Windows protected your PC**, because the helper is not signed. Choose **More info**, then **Run anyway**. [Why it is not signed, and how to check it](#is-it-safe).

**3. Log in to the game.** Type `/glasswright`. It should answer with its version and "on".

**4. Open it.**
- **Xeneon Edge:** in iCUE, add a page to the Edge, open the widget list, press the round **+** and import `glasswright-edge-panel`. It fills a whole page.
- **Second monitor:** double-click the helper's diamond by the clock. Drag the window across and press the full screen button at its top right.

Open each of your profession windows once in game, so that the Crafting page can learn your recipes.

## The windows

| Class | What lights up |
|---|---|
| Druid | Bear, cat, moon and leaves for their forms. The oak when you are in none |
| Hunter | The wolf while your pet is with you. The arrow fades below 1,000 ammo |
| Mage | Owl for Arcane Intellect, snowflake for Frost or Ice Armor, crystal for Mage Armor, fire while resting |
| Paladin | Hammer for Retribution Aura, dove for Concentration, shield for the others |
| Priest | The eclipse in Shadowform, the sun out of it. The flame is Inner Fire |
| Rogue | The raven in stealth, the lantern out of it. The daggers with a weapon poison on |
| Shaman | Four stones for four totems, the wolf for Ghost Wolf, the lightning for Lightning Shield |
| Warlock | The imp while a demon is out, green fire for Demon Skin or Demon Armor, one shard for each Soul Shard up to three |
| Warrior | Sword for Battle Stance, shield for Defensive, fire for Berserker |

Cracks spread as your gear wears. The quest lantern lights for a hand-in, the chest dims as your bags fill, the forge burns when you can make something, and the sand runs down as you near your next level. All of it is also written as text or a number, so nothing depends on colour.

## The other pages

![Quests](pictures/edge-3-quests.jpg)
![Bags](pictures/edge-4-bags.jpg)
![Crafting](pictures/edge-5-crafting.jpg)
![Session](pictures/edge-6-session.jpg)

**The Companion, on an ordinary monitor**

![The Companion's Character page](pictures/companion-1-character.jpg)

## Touch buttons

Optional, and off until you turn them on. They come with `glasswright-addon`. If you have the display only version, unzip `glasswright-addon` over it and restart the game.

- **Map:** *Guide me to* points Polestar's arrow at the repairs, vendor, auctioneer, innkeeper, class trainer, stable, mailbox or bank its own menu of nearby services would pick, and *Back to the guide* returns it to your step. These need Polestar.
- **Bags:** *Open bags* and *Tidy bags*.

To turn them on, right-click the helper's icon by the clock, choose **Touch buttons**, and read the warning. The same place turns them off.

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
- **The strip in game:** Glasswright draws a faint line, one pixel high, in the top right corner of the game. If something covers it, move it with `/glasswright corner tl` (or `tr`, `bl`, `br`). `/glasswright off` hides it and stops the addon.
- **[Polestar](https://www.curseforge.com/wow/addons/polestar)**, if you use it, adds your next step and the townsfolk to the map.

Not working? See [Troubleshooting](TROUBLESHOOTING.md).

## Is it safe?

- **In game** it only shows information, unless you turn on [Touch buttons](#touch-buttons). They are off until you do.
- **The helper** reads that strip off your screen, and map and item pictures out of your game folder. It does not look into the running game or change its files. Only your own PC can open the Companion.
- **Once a day it asks GitHub** whether there is a newer version. It sends nothing about you or your character, though GitHub sees your internet address, as it does when you open this page. It downloads nothing by itself. To switch it off, right-click the helper's icon and untick **Look for new versions**.
- **It is not signed**, because that needs a paid certificate. Each helper is built by GitHub from the code on this page, not on my PC. The release lists its SHA-256, and `gh attestation verify "Glasswright helper.exe" --repo CloudchaserXI/glasswright` confirms where it was built.
- If Windows **Smart App Control** is on, it may refuse the helper with no way to allow it. Please do not turn it off for this.

You can also build it yourself: run `helper\build.cmd`, which uses the compiler that comes with Windows.

## Update it

The helper and the panel say when a new version is out. Automatic updates are coming soon. Until then:

1. **Addon:** update it where you got it, or unpack the new one over the old folders. Then restart the game.
2. **Helper:** unpack the new one and open it. It closes the old one and keeps your settings and **Start with Windows**. Delete the old folder. If you want to unpack over the old folder, choose **Exit** from the icon first.
3. **Edge Panel:** import the new file in iCUE.

## Remove it

Right-click the helper's icon. Untick **Start with Windows** if you had ticked it, then choose **Exit**. Delete the helper's folder, the `Glasswright`, `Glasswright_Polestar` and `Glasswright_Touch` addon folders, and the widget in iCUE. Nothing else is left, apart from a small settings file in the game's `WTF` folder.

## Bugs and ideas

[Open an issue](../../issues/new/choose). This is a free hobby project: I fix things when I can, with no deadlines and no promised features.

## Licence

Free for noncommercial use under the [PolyForm Noncommercial License 1.0.0](LICENSE). The optional Polestar link is GPL-3.0-only, in its own folder. The fonts, Alegreya Sans and Almendra, are under the SIL Open Font License.

The art was made with Google Gemini and the code with Claude, directed and tested by me.

Made by CloudchaserXI. Not made or endorsed by Blizzard Entertainment or Corsair.

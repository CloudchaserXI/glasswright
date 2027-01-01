-- Glasswright: who waits in the old dungeons, by the game's own number for each place, roughly in the order they are met.
-- { number of the creature, name }; a name on its own begins a wing. What they drop, and the places that are new in Forever, are in Drops.lua.
-- A boss missing from here joins the page the first time you beat it.
local ADDON, LL = ...
LL.BOSSES = {
  [389] = { { 11517, "Oggleflint" }, { 11520, "Taragaman the Hungerer" }, { 11518, "Jergosh the Invoker" }, { 11519, "Bazzalan" } },
  [36] = { { 644, "Rhahk'Zor" }, { 3586, "Miner Johnson" }, { 642, "Sneed's Shredder" }, { 643, "Sneed" }, { 1763, "Gilnid" }, { 646, "Mr. Smite" }, { 645, "Cookie" }, { 647, "Captain Greenskin" }, { 639, "Edwin VanCleef" } },
  [43] = { { 3653, "Kresh" }, { 3671, "Lady Anacondra" }, { 3669, "Lord Cobrahn" }, { 3670, "Lord Pythas" }, { 3674, "Skum" }, { 3673, "Lord Serpentis" }, { 5775, "Verdan the Everliving" }, { 3654, "Mutanus the Devourer" } },
  [33] = { { 3914, "Rethilgore" }, { 3886, "Razorclaw the Butcher" }, { 3887, "Baron Silverlaine" }, { 4278, "Commander Springvale" }, { 4279, "Odo the Blindwatcher" }, { 4274, "Fenrus the Devourer" }, { 3927, "Wolf Master Nandos" }, { 4275, "Archmage Arugal" } },
  [48] = { { 4887, "Ghamoo-ra" }, { 4831, "Lady Sarevess" }, { 6243, "Gelihast" }, { 12902, "Lorgus Jett" }, { 12876, "Baron Aquanis" }, { 4832, "Twilight Lord Kelris" }, { 4830, "Old Serra'kis" }, { 4829, "Aku'mai" } },
  [34] = { { 1696, "Targorr the Dread" }, { 1666, "Kam Deepfury" }, { 1717, "Hamhock" }, { 1720, "Bruegal Ironknuckle" }, { 1716, "Bazil Thredd" }, { 1663, "Dextren Ward" } },
  [90] = { { 6231, "Techbot" }, { 7361, "Grubbis" }, { 7079, "Viscous Fallout" }, { 6235, "Electrocutioner 6000" }, { 6229, "Crowd Pummeler 9-60" }, { 7800, "Mekgineer Thermaplugg" } },
  [47] = { { 6168, "Roogug" }, { 4424, "Aggem Thorncurse" }, { 4428, "Death Speaker Jargba" }, { 4420, "Overlord Ramtusk" }, { 4422, "Agathelos the Raging" }, { 4421, "Charlga Razorflank" } },
  [189] = { "Graveyard", { 3983, "Interrogator Vishas" }, { 4543, "Bloodmage Thalnos" }, "Library", { 3974, "Houndmaster Loksey" }, { 6487, "Arcanist Doan" }, "Armory", { 3975, "Herod" },
    "Cathedral", { 4542, "High Inquisitor Fairbanks" }, { 3976, "Scarlet Commander Mograine" }, { 3977, "High Inquisitor Whitemane" } },
  [129] = { { 7355, "Tuten'kash" }, { 7356, "Plaguemaw the Rotting" }, { 7357, "Mordresh Fire Eye" }, { 8567, "Glutton" }, { 7354, "Ragglesnout" }, { 7358, "Amnennar the Coldbringer" } },
  [70] = { { 6910, "Revelosh" }, { 6906, "Baelog" }, { 7228, "Ironaya" }, { 7023, "Obsidian Sentinel" }, { 7206, "Ancient Stone Keeper" }, { 7291, "Galgann Firehammer" }, { 4854, "Grimlok" }, { 2748, "Archaedas" } },
  [209] = { { 8127, "Antu'sul" }, { 7272, "Theka the Martyr" }, { 7271, "Witch Doctor Zum'rah" }, { 7796, "Nekrum Gutchewer" }, { 7275, "Shadowpriest Sezz'ziz" }, { 7604, "Sergeant Bly" }, { 7795, "Hydromancer Velratha" }, { 7273, "Gahz'rilla" }, { 7267, "Chief Ukorz Sandscalp" } },
  [349] = { { 13282, "Noxxion" }, { 12258, "Razorlash" }, { 12236, "Lord Vyletongue" }, { 12225, "Celebras the Cursed" }, { 13601, "Tinkerer Gizlock" }, { 12203, "Landslide" }, { 13596, "Rotgrip" }, { 12201, "Princess Theradras" } },
  [109] = { { 8580, "Atal'alarion" }, { 5721, "Dreamscythe" }, { 5720, "Weaver" }, { 5710, "Jammal'an the Prophet" }, { 5711, "Ogom the Wretched" }, { 5719, "Morphaz" }, { 5722, "Hazzas" }, { 8443, "Avatar of Hakkar" }, { 5709, "Shade of Eranikus" } },
  [230] = { { 9025, "Lord Roccor" }, { 9018, "High Interrogator Gerstahn" }, { 9319, "Houndmaster Grebmar" }, { 9027, "Ring of Law" }, { 9024, "Pyromancer Loregrain" }, { 9017, "Lord Incendius" }, { 9041, "Warder Stilgiss" }, { 9056, "Fineous Darkvire" }, { 9016, "Bael'Gar" },
    { 9033, "General Angerforge" }, { 8983, "Golem Lord Argelmach" }, { 9537, "Hurley Blackbreath" }, { 9499, "Plugger Spazzring" }, { 9502, "Phalanx" }, { 9543, "Ribbly Screwspigot" }, { 9156, "Ambassador Flamelash" }, { 9034, "The Seven" }, { 9938, "Magmus" }, { 8929, "Princess Moira Bronzebeard" }, { 9019, "Emperor Dagran Thaurissan" } },
  [229] = { "Lower spire", { 9196, "Highlord Omokk" }, { 9236, "Shadow Hunter Vosh'gajin" }, { 9237, "War Master Voone" }, { 10596, "Mother Smolderweb" }, { 10584, "Urok Doomhowl" }, { 9736, "Quartermaster Zigris" }, { 10220, "Halycon" }, { 10268, "Gizrul the Slavener" }, { 9568, "Overlord Wyrmthalak" },
    "Upper spire", { 9816, "Pyroguard Emberseer" }, { 10264, "Solakar Flamewreath" }, { 10509, "Jed Runewatcher" }, { 10899, "Goraluk Anvilcrack" }, { 10339, "Gyth" }, { 10429, "Warchief Rend Blackhand" }, { 10430, "The Beast" }, { 10363, "General Drakkisath" } },
  [429] = { "East", { 14354, "Pusillin" }, { 11490, "Zevrim Thornhoof" }, { 13280, "Hydrospawn" }, { 14327, "Lethtendris" }, { 11492, "Alzzin the Wildshaper" },
    "West", { 11489, "Tendris Warpwood" }, { 11488, "Illyanna Ravenoak" }, { 11487, "Magister Kalendris" }, { 11496, "Immol'thar" }, { 11486, "Prince Tortheldrin" },
    "North", { 14326, "Guard Mol'dar" }, { 14322, "Stomper Kreeg" }, { 14321, "Guard Fengus" }, { 14323, "Guard Slip'kik" }, { 14325, "Captain Kromcrush" }, { 14324, "Cho'Rush the Observer" }, { 11501, "King Gordok" } },
  [289] = { { 10506, "Kirtonos the Herald" }, { 10503, "Jandice Barov" }, { 11622, "Rattlegore" }, { 10433, "Marduk Blackpool" }, { 10432, "Vectus" }, { 10508, "Ras Frostwhisper" }, { 10505, "Instructor Malicia" }, { 11261, "Doctor Theolen Krastinov" },
    { 10901, "Lorekeeper Polkelt" }, { 10507, "The Ravenian" }, { 10504, "Lord Alexei Barov" }, { 10502, "Lady Illucia Barov" }, { 1853, "Darkmaster Gandling" } },
  [329] = { "Live side", { 10516, "The Unforgiven" }, { 10558, "Hearthsinger Forresten" }, { 10808, "Timmy the Cruel" }, { 10393, "Skul" }, { 11143, "Postmaster Malown" }, { 11058, "Ezra Grimm" }, { 11032, "Malor the Zealous" }, { 11120, "Crimson Hammersmith" }, { 10997, "Cannon Master Willey" }, { 10811, "Archivist Galford" }, { 10813, "Balnazzar" },
    "Undead side", { 10435, "Magistrate Barthilas" }, { 10809, "Stonespine" }, { 10436, "Baroness Anastari" }, { 11121, "Black Guard Swordsmith" }, { 10437, "Nerub'enkan" }, { 10438, "Maleki the Pallid" }, { 10439, "Ramstein the Gorger" }, { 10440, "Baron Rivendare" } },
}
-- The game's own portrait of a boss goes by the boss's name. These are filed under another spelling.
LL.FACES = { ["Aku'mai"] = "Akumai", ["Antu'sul"] = "Antusul", ["Archivist Galford"] = "Instructor Galford", ["Bael'Gar"] = "BaelGar", ["Cannon Master Willey"] = "Willey Hopebreaker", ["Baron Rivendare"] = "Lord Aurius Rivendare", ["Cho'Rush the Observer"] = "ChoRush the Observer", ["Emperor Dagran Thaurissan"] = "Emperor Thaurissan", ["Gahz'rilla"] = "Gahzrilla", ["Ghamoo-ra"] = "Ghamoo-Ra", ["Guard Mol'dar"] = "Guard Moldar", ["Guard Slip'kik"] = "Guard Slipkik", ["Immol'thar"] = "Immolthar", ["Jammal'an the Prophet"] = "Jammalan the Prophet", ["Malor the Zealous"] = "Commander Malor", ["Nerub'enkan"] = "Nerubenkan", ["Old Serra'kis"] = "Old Serrakis", ["Rhahk'Zor"] = "RhahkZor", ["Shadow Hunter Vosh'gajin"] = "Shadow Hunter Voshgajin", ["Shadowpriest Sezz'ziz"] = "Shadowpriest Sezzizz", ["Tuten'kash"] = "Tutenkash", ["Witch Doctor Zum'rah"] = "Witch Doctor Zumrah" }
-- Which wing of a place you are in: by the group finder's number for it, or by the way in you took. { continent, north, west, how near in yards, wing }, as the
-- game gives a position. The numbers and the ways in are OpenMap's (its licence is in Maps.lua), but for Stratholme's two, which lie far apart.
LL.FINDER = { [31] = "Lower spire", [43] = "Upper spire", [33] = "East", [35] = "West", [37] = "North" }
-- More places, as in Maps.lua: { floor, across, down }, or the floor alone. From Efficient Games (https://efficient.games), CC BY 4.0.
LL.ALSO_AT = {
  [229] = { ["Solakar Flamewreath"] = { 6, 0.3139, 0.4155 }, ["Jed Runewatcher"] = { 6, 0.3191, 0.272 }, ["Goraluk Anvilcrack"] = { 6, 0.2994, 0.2855 }, ["Gyth"] = { 7, 0.4827, 0.1889 }, ["Warchief Rend Blackhand"] = { 7 }, ["The Beast"] = { 7 }, ["General Drakkisath"] = { 7 } },
  [329] = { ["Ezra Grimm"] = { 1, 0.5543, 0.6886 }, ["Crimson Hammersmith"] = { 1, 0.1263, 0.499 }, ["Black Guard Swordsmith"] = { 2, 0.731, 0.5194 } },
  [109] = { ["Ogom the Wretched"] = { 1, 0.767, 0.3608 } },
}
LL.WAYS_IN = {
  [189] = { { 0, 2924.4, -798.4, 10, "Graveyard" }, { 0, 2925.2, -820.5, 10, "Cathedral" }, { 0, 2878, -839.3, 10, "Armory" }, { 0, 2859.7, -824.9, 10, "Library" } },
  [429] = { { 1, -3730.5, 934, 35, "East" }, { 1, -3981.6, 771.2, 35, "East" }, { 1, -4028.2, 124, 35, "East" }, { 1, -3837.8, 1250.2, 35, "West" }, { 1, -3742, 1249.2, 35, "West" }, { 1, -3520.7, 1068.7, 35, "North" } },
  [329] = { { 0, 3392, -3378, 250, "Live side" }, { 0, 3236, -4050, 250, "Undead side" } },
}

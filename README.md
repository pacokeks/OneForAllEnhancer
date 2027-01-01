# OneForAll Enhancer

<img src="Assets/Icon.png" alt="OneForAll Enhancer shield icon" width="80">

OneForAll Enhancer brings a wide range of built-in quality-of-life features to World of Warcraft Forever, from chat history and minimap button management to trainer cost previews and quest item tips.

Choose from **20 optional sub-addons**. Heal your raid with mouse clicks, see who interrupted a cast, find out which enemies took the most damage, or keep a fishing journal. Enable the tools you want and turn off the rest in WoW’s AddOns list.

**OneForAll is optional.** Type `/ofae` to open your settings. With OneForAll installed, you’ll find Enhancer in its **Quality of Life** sidebar. On its own, Enhancer opens a separate settings window. Features that extend OneForAll’s windows require OneForAll.

New here? Start with `/ofae setup` to choose your settings, then use the search box in `/ofae` to fine-tune individual features.

## The 20 optional sub-addons

### Healing, buffs and survival

- **Healer** (`/healer`) lets you bind spells and your own macros to mouse buttons, modifiers and keyboard keys of your choice on party and raid frames. Group players by role or raid group, track buffs and debuffs, and spot players who are out of range. Left-click a dead player out of combat to cast an available resurrection spell.
- **Decurse** shows group members with debuffs you can remove. Click to cleanse them, or place indicators beside HealBot or Blizzard frames. A separate window can show dispellable Magic buffs on your target and enemies with visible nameplates.
- **Buffer** (`/buffer`) casts the next missing buff with a mouse-wheel turn or key press outside combat. Set up party and raid templates by role, choose when to refresh buffs, and assign Paladin blessings by class. Paladins can also coordinate with SmartBuff and PallyPower users.
- **ShieldBoard** displays remaining absorbs, shield duration, Weakened Soul and Inner Fire on customizable arcs near your character.
- **Will to Survive** puts defensives, racial abilities, healthstones and healing potions on one emergency key. Choose the order and optionally reserve Shift for consumables.

### Combat, groups and loot

- **Damage Meter** compares current and overall damage, DPS, healing, HPS, absorbs, overhealing, interrupts, dispels, crowd control, damage taken, healing taken and deaths. Scroll through the raid or snap several windows together to compare different views.
- **KickTracker** (`/kt`) tracks interrupts and dispels by player, including crowd control that actually stops a cast. You can also view the counts in Damage Meter.
- **GearScore** shows item levels, equipment scores and missing enchants. See known scores in Group Finder. **Share GearScore** is on by default. Turn it off to stop exchanging scores and requesting them on hover.
- **Roll Tracker** (`/rt`) sorts rolls, runs countdowns, reminds players who haven’t rolled and announces winners or ties. Run raid rolls and review Need and Greed results in a filterable loot history. Optionally close Blizzard’s roll overview after all rolls finish.
- **PvP Flag Alerts** warns when you become flagged, tracks the time until your flag expires and alerts you to nearby enemies, players targeting you and actions that could flag you.

### Exploring, travelling and fishing

- **RareScanner** tracks rares, treasures and events with map pins, spawn areas, loot previews and last-seen details. Click a rare alert to target it or Ctrl+Alt-click a map pin to hide it.
- **Layer Swap** (`/layer`) shows known layers in your zone. Request a specific layer, ask your guild for help or volunteer to host swaps for other players.
- **Transport** shows boat, zeppelin and skycutter countdowns based on local observations and shared timings, plus timings for the Deeprun Tram and lifts.
- **Fishing** lets you cast with a key or double right-click, swap gear, apply lures and adjust the splash volume. Open your journal with `/ofafishing` to review past sessions or set a goal for a specific fish, total catches, gold or time.

### Bags, vendors and interface

- **Bag Enhancements** supports Blizzard bags, Baganator, Bagnon and EllesmereUI Bags. Show item levels, mark learned recipes, highlight junk and lock slots. Use `/ofae bagsort` or `/ofae banksort` to sort around locked slots. Other sort buttons may ignore Enhancer’s locks.
- **Restocking** buys food, drinks, ammo, bandages, poisons and reagents up to the amounts you set per character. Hold Shift when opening a merchant to skip that visit.
- **Bars** lets you move and snap action bars together, save layouts in profiles and set keybindings. Start with `/ofabars unlock` and finish with `/ofabars lock`.
- **Macros** (`/ofamacros`) offers a searchable collection for all nine classes. Build a burst macro from your cooldowns and trinkets, or transfer character macros between characters.
- **Class Settings** helps Hunters spot the dead zone, check Auto Shot range and identify teachable pet skills. Priests can see when Shadow Word: Death is likely to finish a target.
- **Skins** gives OneForAll windows a Blizzard-style appearance.

## More tools in the core addon

- **Groups and dungeons** — Color player names by class on Blizzard raid-style frames, preselect your Dungeon Finder role, filter solo listings by class or role and compare dungeon times across characters.
- **Questing and maps** — Find Spirit Healers, check flight master status and fishing skill requirements, and highlight quest targets or lootable corpses. With Questie, check whether you still need a quest item before throwing it away.
- **Vendors and gear** — Preview trainer costs by level, use Train All when you can afford every available skill, highlight known recipes at merchants and compare upgrades for up to three equipment sets.
- Search saved chat with context, select mail recipients by full name and record Felwood harvests by layer.
- Mark items to keep or review, preview merchant purchases and protect a gold reserve. Check missing buffs with Buffer and Healer, prioritize debuffs by ID and record loot reservations.
- Compare players spell by spell, see estimated interrupt lockouts and ready check responses, and review inspected group enchants. Preview action bar profiles and character macros before applying them.
- Save group searches, plan fishing zones, compare fishing sessions at common prices, filter rares by wanted loot and set battleground release delays and exclusions. Standalone users can switch to a square minimap.
- With OneForAll, compare boss splits, plan training costs, check recipe sources, set quest exceptions and estimate the cost of missing wishlist items.
- **Combat and interface** — Show channel ticks and the spell queue window, check HealBot bindings for higher spell ranks, collect minimap buttons in one place and keep chat history between sessions. You can also show 24-hour chat timestamps, use classic chat input, reduce death and ghost effects, and mute emotes or ambient sounds separately. Get whisper and name alerts, keep chat lines visible, show a ready check countdown, hide zone banners and limit enemy nameplates to combat.
- **More options** — Style the Loot Feed, sync tradeable wishlist items to Auctionator, see XP and gold per hour on the Info Bar and adjust the background opacity of Enhancer windows.

Available in **English, German, French, Spanish, Brazilian Portuguese and Russian**.

## Standalone transport API

Enhancer publishes `OneForAllEnhancerTransportAPI` and, with **Provide DockWatch-compatible API** enabled, also publishes `DockWatchAPI` v1 when the name is free. Includes route and dock lookup, departure and arrival estimates, the current ride, and callbacks. Flight timing is unsupported. DockWatch takes precedence when loaded.

After reloading on a moving transport, stand still so Enhancer can match the trip to recorded waypoints. **Share timings with DockWatch users** enables guild and group exchange. **Discover transport peers** uses the DockWatchData roster and whispers. Both peer options start off. A countdown becomes available after a usable sighting.

## Installation and updates

1. Install **OneForAll Enhancer** through CurseForge. For a manual install, download `OneForAllEnhancer-<version>.zip` from the [latest release](https://github.com/pacokeks/OneForAllEnhancer/releases/latest) and extract the main `OneForAllEnhancer` folder and all `OneForAllEnhancer_…` folders directly into `_forever_/Interface/AddOns/`.
2. Restart WoW. In the AddOns list, keep **OneForAll Enhancer** enabled and disable any optional packs you don’t use. Disabled packs won’t load their code or show their settings.
3. Type `/ofae setup` to get started or `/ofae` to open all available settings.

**Updating manually from an older version?** Bag Enhancements replaces the old Bagnon module. Hunter and Priest tools now live in Class Settings. Remove the obsolete `OneForAllEnhancer_Bagnon`, `OneForAllEnhancer_Hunter` and `OneForAllEnhancer_Priest` folders if present, then restart WoW.

## Feedback and support

Report bugs on CurseForge or [GitHub Issues](https://github.com/pacokeks/OneForAllEnhancer/issues). Include your WoW client version, Enhancer version, OneForAll version if installed, steps to reproduce the issue and any relevant screenshots or Lua errors.

## License and credits

OneForAll Enhancer is by Merdos and licensed under [GPL-3.0-or-later](LICENSE).

Data sources: transport timings and waypoints from DockWatch and NauticusClassic (MIT), lift timings from Shortest Path Forever (GPL-3.0), rare data from RareScanner, Spirit Healer locations from Leatrix Maps. The license notices are kept in the data files.

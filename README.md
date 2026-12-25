# OneForAll Enhancer

<img src="Assets/Icon.png" alt="OneForAll Enhancer shield icon" width="80">

OneForAll Enhancer is a companion addon for **OneForAll** in **World of Warcraft Forever**. Its options are built into OneForAll's settings. It also runs without OneForAll: then `/ofae` (or **Options → AddOns → OneForAll Enhancer**) opens its own settings window, and the features that extend OneForAll's own windows are left out.

## Features

With OneForAll, options are under **Quality of Life → Enhancer** (`/ofae`). Larger features have their own **(Enh.)** pages in the Quality of Life sidebar. Options that change what loads take effect after `/reload`.

### New in 1.2.0

- **Optional sub-addons**: 20 feature packs ship as separate folders (BagEnhancements, Bars, Buffer, ClassSettings, Decurse, Fishing, GearScore, Healer, KickTracker, LayerSwap, Macros, Meter, PvPFlagAlerts, RareAlerts, Restocking, RollTracker, ShieldBoard, Skins, Transport, WillToSurvive). Disable any of them in the AddOns list to skip its code and hide its settings.
- **Damage Meter** compares current and overall damage, DPS, healing, HPS, absorbs, overheal, interrupts, dispels, crowd control, damage taken and deaths. Windows snap together into groups and can be resized and locked. You choose the fonts, colours and background opacity, and resets can run automatically.
- **Layer Swap** (`/layer`) shows the layers in your zone and swaps you to another one with the help of other LayerSwap users, even in combat and without hourly limits. You can target a layer, ask your guild or host for others (opt-in).
- **Roll Tracker** (`/rt`) lists group rolls sorted, with class colours and guild ranks. It can announce rounds, run countdowns, remind missing players and announce winners or ties, and it can also do raid rolls. **Loot Rolls** shows Need/Greed winners with an optional, filterable loot history.

### Group Finder and dungeons

- **Group Finder filters** hide solo listings by role and class. Existing groups stay visible.
- **Default Dungeon Finder role** preselects Tank, Healer or DPS the first time you open Dungeon Finder after login or reload.
- **Dungeon History** includes a **Times archive** with character and account-wide averages. Click quest markers in the dungeon tracker to open the matching quests.

### Combat, buffs and survival

- **Mouse-wheel Buffer** casts the next missing buff outside combat. Use the wheel or bind a key, choose who gets each buff, and set a movable reminder with optional sound. `/buffer` opens the buff list.
- **Buffer templates and timers** configure Tank, Healer and DPS separately for parties and raids, set individual recast times for timed buffs, and limit buffing to your group.
- **Paladin assignments** choose blessings and auras and sync with SmartBuff or PallyPower users.
- **Will to Survive** builds one emergency key or macro from your class defensives, racial, healthstones and healing potions. Steps can be ordered automatically or by hand, and Shift can be reserved for consumables.
- **PvP Flag Alerts** warn when your PvP flag turns on, count down until it expires, and point out nearby enemies, enemies targeting you, actions that may flag you, and flagged group members.
- **ShieldBoard** displays absorb amounts, shield duration, Weakened Soul and Inner Fire on customizable arcs with optional sounds.
- **HealBot rank checks** find higher spell ranks for your click bindings and let you keep intentional downranks.
- **Cast bar tools** show channel ticks and the spell queue zone. An optional prompt places newly learned abilities in a free action bar slot.
- **Class Settings** puts your class first and groups Hunter tools and Priest Shadow Word: Death estimates on one page. For manual upgrades, remove the old OneForAllEnhancer_Hunter and OneForAllEnhancer_Priest folders before restarting WoW.
- **Hunter tools** show melee range, the dead zone and Auto Shot range with Hawk Eye adjustment. Beast tooltips show teachable pet skills and the ranks you've learned.

### Maps, travel and alerts

- **Rare, treasure and event alerts** include sounds, click-to-target for rares, map pins, spawn areas, loot previews and last-seen details. Ctrl+Alt-click a map icon to hide it.
- **Transport timers** show observed and shared countdowns for boats, zeppelins and skycutters, plus Deeprun Tram and lift timings. Optional DockWatch integration can supply estimates.
- **Map tools** add Spirit Healer pins, color-coded flight master status, minimum fishing skill per zone, copyable Wowhead quest links, quest icons in front, and automatic minimap tracking. World-map fading uses OneForAll's adjustable setting when available.
- **Sparkles** adds the golden glow to lootable corpses, skinnable corpses (optionally only when you know Skinning), living enemies (optionally quest targets only) and nearby quest objects, independently of herb tracking.
- **Library book alerts** offer a button to turn off future book popups.

### Bags, vendors and gear

- **Automatic restocking** tops up food, drinks, ammo, bandages, poisons and spell reagents to your per-character targets. Hold **Shift** when opening a merchant to skip that visit.
- **Restocking priorities** skip purchases you cannot afford in full and avoid buying lower-tier food or drinks when you already carry a better tier.
- **Merchant recipes** you already know can be highlighted in green.
- **Class trainer costs** show spell prices and level subtotals before your first trainer visit, including higher ranks of learned talents. **Train All** learns available skills at class and profession trainers when you can afford the full cost.
- **Bag Enhancements** groups item levels, bag capacity, binding labels, quality colors, junk effects, the Hearthstone timer, loot containers, item destruction and recipe markers. Blizzard bags, Baganator, EllesmereUI Bags and Bagnon have separate item display settings. Enable **Alt-click to lock slots** and Alt-left-click a physical slot to toggle its lock. Use `/ofae bagsort` for inventory or `/ofae banksort` at your personal bank. Both commands skip locked slots and specialty bags. Native cleanup buttons ignore these locks. Baganator and Ellesmere may display items in a different order from their physical slots. Baganator support covers the current character’s live single-bag and category views and personal bank. Baganator’s own item locks are separate. Use Enhancer slot locks for these commands.
- **Bagnon sorting** reorders item groups and free slots. Lock slots to keep items in place and see their stack counts from the first opening. An optional Alt-left-click shortcut toggles the lock.
- **Easy item destruction** skips the typing step while keeping the confirmation click.
- **Wishlist tools** group items by source, offer a movable pop-out and sync tradeable wishlist items to Auctionator.
- **Equipment set arrows** show upgrades for up to three saved gear sets, each with its own stat weights and color.
- **Loot Feed** offers three text styles.

### Tooltips, chat and interface

- **Tooltips** show player talents, gathering and skinning requirements, quest reward vendor prices, and for quest items which quests need them and whether you can toss them (with Questie). You can keep unit-frame tooltips in their usual positions.
- **Chat tools** keep chat history, share your client language with your party or raid, customize buff thank-you messages and optionally hide the docked Combat Log tab.
- **Minimap collector** groups addon buttons behind a movable toggle, with drag-to-reorder icons, exclusions and a resizable popup.
- **Info Bar** shows XP per hour, estimated time to level and net gold per hour. Use the timer controls to pause, resume or reset the session.
- **Commands and macros**: `/ofae` reaches every Enhancer command (`/ofae rt`, `/ofae willtosurvive`, …). **Copy Macro** puts a ready-made macro for `/ofae`, `/layer`, `/rt` or `/buffer` on your cursor.
- **Window opacity** adjusts the background of Roll Tracker, Layer Swap, the buff list and blessing assignments without fading text or buttons.
- **Settings search and Native UI** help you find Enhancer options and optionally give OneForAll windows a Blizzard-style appearance.
- **Languages** include English, German, French, Spanish, Brazilian Portuguese and Russian. On a Russian client, supported game content can also use localized names.

When OneForAll adds a feature, I retire the overlapping Enhancer feature where possible.

## Standalone transport API

Enhancer publishes `OneForAllEnhancerTransportAPI` and, with **Provide DockWatch-compatible API** enabled, also publishes `DockWatchAPI` v1 when the name is free. Includes route and dock lookup, departure and arrival estimates, the current ride, and callbacks. Flight timing is unsupported. DockWatch takes precedence when loaded.

After reloading on a moving transport, stand still so Enhancer can match the trip to recorded waypoints. **Share timings with DockWatch users** enables guild and group exchange. **Discover transport peers** uses the DockWatchData roster and whispers. Both peer options start off. A countdown becomes available after a usable sighting.

## Install

1. Install and enable **OneForAll**.
2. Download the `OneForAllEnhancer-<version>.zip` addon package. [Latest release](https://github.com/pacokeks/OneForAllEnhancer/releases/latest)
3. Extract **all** folders (`OneForAllEnhancer` and every `OneForAllEnhancer_…` folder) into `_forever_/Interface/AddOns/`. The manifest should be at `_forever_/Interface/AddOns/OneForAllEnhancer/OneForAllEnhancer.toc`.
4. Enable **OneForAll Enhancer** in the game's AddOns list and turn off any sub-addon you don't need. Type `/ofae` to open **Quality of Life → Enhancer**.

## Feedback and support

Report issues on CurseForge or GitHub. Include your game client and addon versions, steps to reproduce the issue, and any relevant screenshots or the full Lua error. [GitHub Issues](https://github.com/pacokeks/OneForAllEnhancer/issues)

## License and credits

OneForAll Enhancer is by Merdos and licensed under [GPL-3.0-or-later](LICENSE).

Data sources: transport timings and waypoints from DockWatch and NauticusClassic (MIT), lift timings from Shortest Path Forever (GPL-3.0), rare data from RareScanner, Spirit Healer locations from Leatrix Maps. The license notices are kept in the data files.

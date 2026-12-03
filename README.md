# OneForAll Enhancer

<img src="Assets/Icon.png" alt="OneForAll Enhancer shield icon" width="80">

OneForAll Enhancer is a companion addon for **OneForAll** in **World of Warcraft Forever**. Its options are built into OneForAll's settings.

## Features

Use **Quality of Life → Enhancer** to choose which features to use. Options that change what loads take effect after `/reload`. **Wishlist overview** is under **Wishlist**, with its grouping and window options below it. The original interface-language dropdown controls the UI language.

- **Merchant restocking** tops up food, drinks, ammo, bandages, poisons, and spell reagents to your per-character targets. Hold **Shift** when opening a merchant to skip that visit.
- **ShieldBoard** displays absorb amounts, shield duration, Weakened Soul, and Inner Fire on customizable arcs with optional sound alerts.
- **Class trainer costs** shows base spell prices and level subtotals before your first trainer visit. Prices seen at a trainer take priority, and higher ranks of learned talents are included.
- **Dungeons and travel** adds clickable boss quest markers, color-coded flight-point status, destination map links, and optional world-map fading while you move.
- **Transport timers** show countdowns near boat, zeppelin, skycutter, and Deeprun Tram stops, beside OneForAll Map Landmarks pins, and while riding. Board while docked and stand still as the transport pulls away. An ambiguous route may need a loading transition or the next stop to identify it. Supported dockmaster calls can also start a timer. A `~` marks an estimate. Both displays and sharing are on by default under **Quality of Life → Enhancer → Map & Travel**. Sharing exchanges sightings with other Enhancer users in your guild, party, or raid. Enable **Lift timers** to learn local lift schedules by riding. Enable **Use live DockWatch timings** to use estimates when DockWatch is installed and ready. Route measurements are credited to [DockWatch 1.8.6](https://www.curseforge.com/wow/addons/dockwatch/files/9953735) and lift animation data to [Shortest Path Forever](https://github.com/cjber/shortest-path-forever/blob/c7a1e42db753db84758ac6df96cfd6ae036e9259/Data/Transports.lua).
- **Info Bar** adds XP per hour, estimated time to level, and net gold per hour. Right-click the bar to add them. Left-click any of the new values to pause, resume, or reset the shared session. `/reload` preserves the session.
- **HealBot spell ranks** offers higher ranks for HealBot click bindings and lets you keep intentional downranks. Turn on **Check HealBot spell ranks** under **Quality of Life → Enhancer → Combat & Healing**. **Check now** also scans HealBot while the option is enabled.
- **Hunter range indicator** shows whether your target is in melee, the dead zone, Auto Shot range, or too far, with the yard bracket. Turn it on under **Quality of Life → Enhancer → Combat & Healing**. Hold Shift and drag to move the bar.
- **Bagnon sorting** adds optional Blizzard-style sorting and a separate **Alt-click to lock Bagnon slots** toggle under **Quality of Life → Enhancer → Bags & Loot**. Enable the toggle to lock or unlock slots with Alt-left-click outside combat. If OneForAll uses that shortcut to mark junk, use **Lock Item Slots** in Bagnon's sort menu instead. A small padlock marks locked slots, which the local sorter skips.
- **Wishlist and Loot Feed** adds a source-grouped wishlist with a movable pop-out and three Loot Feed text styles.
- **Auctionator wishlist sync** maintains a separate shopping list of tradeable wishlist items. Enable **Sync wishlist with Auctionator** under **Quality of Life → Enhancer → Wishlist**.
- **Minimap collector** groups addon buttons behind a movable toggle, with per-button exclusions, saved drag order, and separate controls for the toggle and popup sizes.
- **Tooltips and chat** adds player talent summaries, quest reward vendor prices, mouse-tooltip controls, persistent chat history, and an option to hide the docked Combat Log tab.
- **Gathering skill requirements** shows required and current profession skill when you hover over supported herbs and ore veins in the world. Enable it under **Quality of Life → Enhancer → Tooltips**.
- **Skinning skill requirements** shows required and current Skinning skill on beasts, dragonkin and skinnable corpses (1 up to level 10, 10 per level up to 20, then five times the level). Enable it under **Quality of Life → Enhancer → Tooltips**.
- **Group game language** shows the shared WoW client language in group members' tooltips. Sharing with your current party or raid and displaying the tooltip line are enabled by default and can be turned off separately under **Quality of Life → Enhancer → Group & Chat**.
- **Alerts and buff thanks** adds RareScanner-style alerts for nearby rares, treasure chests and events, with a click-to-target button and world map icons, a quick way to turn off library book alerts, and custom buff thank-you messages.
- **Translations** cover every Enhancer option and message in all of OneForAll's languages (English, German, French, Spanish, Portuguese (Brazil)) and in Russian. Enhancer adds Russian to OneForAll's language dropdown, with localized names for supported game content.

**Many more to come.** I’ll remove individual Enhancer features once OneForAll adds them.

## Standalone transport API

Enhancer publishes `OneForAllEnhancerTransportAPI` and, with **Provide DockWatch-compatible API** enabled, also publishes `DockWatchAPI` v1 when the name is free. Includes route and dock lookup, departure and arrival estimates, the current ride, and callbacks. Flight timing is unsupported. DockWatch takes precedence when loaded.

After reloading on a moving transport, stand still so Enhancer can match the trip to recorded waypoints. **Share timings with DockWatch users** enables guild and group exchange. **Discover transport peers** uses the DockWatchData roster and whispers. Both peer options start off. A countdown becomes available after a usable sighting.

## Install

1. Install and enable **OneForAll**.
2. Download the `OneForAllEnhancer-<version>.zip` addon package. [Latest release](https://github.com/pacokeks/OneForAllEnhancer/releases/latest)
3. Extract the `OneForAllEnhancer` folder into `_forever_/Interface/AddOns/`. The manifest should be at `_forever_/Interface/AddOns/OneForAllEnhancer/OneForAllEnhancer.toc`.
4. Enable **OneForAll Enhancer** in the game's AddOns list. Type `/ofaenhancer` to open **Quality of Life → Enhancer**. Merchant restocking has its own **Restock (Enhancer)** entry directly below it.

## Feedback and support

Report issues on CurseForge or GitHub. Include your game client and addon versions, steps to reproduce the issue, and any relevant screenshots or the full Lua error. [GitHub Issues](https://github.com/pacokeks/OneForAllEnhancer/issues)

## License and credits

OneForAll Enhancer is by Merdos and licensed under [GPL-3.0-or-later](LICENSE). ShieldBoard draws inspiration from Billie Jeanne's ShieldBoard and nanShield.

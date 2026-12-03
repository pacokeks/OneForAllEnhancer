# OneForAll Enhancer – working rules

These rules keep the addon maintainable, scalable and extendable. They apply to every change, by humans and agents alike.

## Hard boundaries

- Make changes only in OneForAll Enhancer. Never modify the original OneForAll addon. Extend it at runtime through its public tables (`FLT.QoL`, `FLT.UI`, …), the way existing modules do.
- Never use Computer Use or any other UI automation with World of Warcraft. In-game verification is manual and done by the user. After a change, tell the user exactly what to check in game.
- Bump the version only when the user explicitly asks.
- Every user-facing change gets a clear, user-facing entry under the latest version in `Dev/CHANGELOG.md`. Internal refactors and test changes do not.

## Tests are mandatory

Run everything from the addon root:

```
lua Dev/run_tests.lua
```

(On this machine: `"C:\Program Files (x86)\Lua\5.1\lua.exe" Dev/run_tests.lua`.) It runs every `Dev/tests/*.lua`, checks that every TOC entry exists and compiles, and compares a golden trace of the whole addon (`Dev/Golden.lua`) with `Dev/golden_baseline.txt`.

1. **Before** touching code, run the suite and note the result. Don't start on a red suite without telling the user what is already failing.
2. **After** every step, run it again. A task is not finished until it prints `All checks passed`.
3. New feature or changed behaviour: add or extend `Dev/tests/<ModuleName>.lua`, named after the module file. Bug fix: first write a test that fails because of the bug, then fix it.
4. Never delete or weaken an assertion to make a test pass. If a test is outdated, update only its stubs or expectations, and tell the user which behaviour changed and why.
5. The golden baseline is the proof that the behaviour stayed the same. When the trace differs, read every differing line. Re-record (`lua Dev/Golden.lua > Dev/golden_baseline.txt`) only for intended changes, and name each changed line in your report. Never re-record to make a failure go away.
6. If a module uses a OneForAll or WoW API that `Dev/Golden.lua` does not fake yet, add the fake there. Otherwise the module returns early in the harness and is silently not covered. Check that new code actually appears in the trace.
7. Tests are plain Lua 5.1 with stubbed globals and `assert`. Don't add dependencies or a test framework.

## Code layout

| Folder | Contents |
|---|---|
| `Core/` | Startup: dependency check, `defaults` merged into `Q.DEFAULTS`, the `/ofaenhancer` slash command, global event glue |
| `Locales/` | One file per language with Enhancer's texts (`deDE.lua`, `frFR.lua`, `esES.lua`, `ptBR.lua`, `ruRU.lua`), the loader `Locales.lua`, and Russian for OneForAll itself (`OneForAll_ruRU.lua`, `Names_ruRU.lua`, `Russian.lua`) |
| `Data/` | Static and generated tables. Don't hand-edit generated files; regenerate them (e.g. `Dev/generate_trainer_costs.lua > Data/TrainerCosts.lua`) |
| `Modules/<Area>/` | One feature per file. Areas match the settings sections: `Bags`, `Merchant`, `Tooltips`, `Social`, `NPCs`, `Map`, `Interface`, `Combat` |
| `Settings/` | `Builder.lua` (row helpers), one file per page, `Panel.lua` (attaches the pages to OneForAll's QoL panel) |
| `Assets/` | Textures. Reference them as `Interface\\AddOns\\OneForAllEnhancer\\Assets\\<Name>` |
| `Dev/` | Tests, golden harness, generators, changelog, docs. Not shipped and gitignored |

Don't put files back in the root, and don't create catch-all files (`Utils.lua`, `Misc.lua`). A new feature goes into the matching `Modules/<Area>/`. Create a new area folder only together with a matching settings section.

## Module rules

- Start every file with the shared header and a guard on everything it needs:
  ```lua
  local _, enhancer = ...
  local FLT = enhancer.OneForAll
  if not (FLT and <required APIs>) then return end
  ```
- Modules talk only through the `enhancer` table (e.g. `enhancer.ShieldBoard`). Don't create new globals. The only exceptions are things WoW requires to be global, such as `StaticPopupDialogs` entries, `SLASH_*` and named frames.
- Settings live in OneForAll's QoL store: add the default to `defaults` in `Core/Core.lua`, read with `Q.Get(key)`, write with `Q.Set(key, value)`, and react with `Q.On(key, fn)`. Keep keys stable, because renaming one resets the user's saved value.
- Every user-facing feature has an on/off toggle in the settings. Options that need `/reload` say so in their description.
- All user-visible text goes through `FLT.L[...]`. Add its translation to every language file: `Locales/deDE.lua`, `frFR.lua`, `esES.lua`, `ptBR.lua` and `ruRU.lua` (OneForAll's languages plus Russian). `Dev/tests/Locales.lua` fails when a text is missing, unused or has different placeholders. When a text sits in a table and is translated later (`L[entry.label]`), mark it with `N"…"` (`local function N(s) return s end`) so the test sees it.
- Keep a file focused. When a module grows past about 300 lines or mixes logic and drawing, split it the way `ShieldBoard.lua` (logic) and `ShieldBoardView.lua` (frames) are split.

## Taint and WoW safety

- Never replace Blizzard globals, Blizzard functions or scripts on Blizzard frames (`SendChatMessage = …`, `frame:SetScript` on Blizzard frames, overwriting click handlers). That taints Blizzard's code paths and causes `ADDON_ACTION_FORBIDDEN`. BuffThanks and the Bagnon integration both caused this before.
- Use `hooksecurefunc`, `frame:HookScript`, or OneForAll's own extension points instead. If a OneForAll function has to see different behaviour, change only that function's environment or field (see `Modules/Social/BuffThanks.lua`), not `_G`.
- Don't call protected functions in combat. Defer them with `InCombatLockdown()` checks or `C_Timer`.
- Chat to SAY or YELL needs a hardware event (a click). Queue it behind a confirmation instead of sending it from a timer.

## TOC and load order

- Load order matters, because modules read values that earlier files put into `enhancer`. Add a new file after everything it depends on, before anything that uses it. `Settings/*` always loads last.
- TOC paths use backslashes (`Modules\Map\Flights.lua`). Comment a line out only with a short reason (`# path disabled while …`).

## Settings pages

- Build rows only with the `Settings.Builder` methods: `page:heading`, `page:option`, `page:checkbox`, `page:row`, `page:addRefresher`, `page:resize`. That keeps the UI consistent with OneForAll. Reuse its widgets and alignment, and give on/off options the same toggle and placement as their neighbours.
- New option: add a row in the page file of its section (`Settings/EnhancerPage.lua` in the matching heading).
- New page: create `Settings/<Name>Page.lua`, which defines `Settings.pages.<key>(page)`, and add it to the TOC before `Settings\Panel.lua`. Then add one entry `{ key, label, icon, description }` to the `pages` list in `Settings/Panel.lua`.
- Settings files only build UI and call `Q.Get`/`Q.Set` or module APIs. Feature logic belongs in `Modules/`.

## Refactoring

- Keep each refactor behaviour-preserving, and never mix it with a behaviour change in the same step. The golden trace must stay identical, apart from changes you can explain line by line.
- Move files with `git mv` so their history survives, and update the TOC, test `loadfile` paths and asset paths in the same step.
- Don't rewrite feature logic that cannot be tested here without telling the user, and list what they need to check in game.

## Tooling notes

- Git needs `git -c safe.directory=* …` in this folder.
- `Dev/` is gitignored, so tests and the golden baseline are local only. Don't delete them.

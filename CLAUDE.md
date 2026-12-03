@AGENTS.md

## Claude Code specifics

- Lua is not on PATH: `"C:\Program Files (x86)\Lua\5.1\lua.exe" Dev/run_tests.lua`. Run it before the first edit and before reporting a task as done. Quote the final line (`All checks passed` or the failures) in your report.
- Plan multi-file changes first, then work in small steps that each end on a green suite.
- Never use the Computer Use skill on World of Warcraft. End each task with a short list of what the user has to check in game.
- Write reports to the user in German. Code, comments, test names and `Dev/CHANGELOG.md` stay in English.

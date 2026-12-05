-- Native UI skin (by ScaryLarryGames, GPL-3.0-or-later; merged from the OneForAll Native UI Skin addon).
-- Draws OneForAll's windows with Blizzard's default frames, tabs, buttons, checkboxes and scroll bars. The files in
-- this folder wrap OneForAll's builders before its first window is made (OneForAll builds its windows on first
-- open); nothing in OneForAll's files is changed. They run only with the "Native UI" skin (Modules/Skins/Skins.lua).
-- This file holds what several of them share, on enhancer.NativeSkin.
local _, enhancer = ...
local S = enhancer.NativeSkin
local OFA = enhancer.OneForAll
if not (S and OFA and type(OFA.UI) == "table" and type(OFA.SetTex) == "function") then
  enhancer.NativeSkin = nil -- the other skin files then do nothing either
  return
end

S.OFA, S.UI = OFA, OFA.UI
S.L = OFA.L or setmetatable({}, { __index = function(_, k) return k end })
S.noop = function() end
S.unpack = unpack or table.unpack

S.TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
S.BUTTON_UP = "Interface\\Buttons\\UI-Panel-Button-Up"
S.BUTTON_DOWN = "Interface\\Buttons\\UI-Panel-Button-Down"
S.BUTTON_HIGHLIGHT = "Interface\\Buttons\\UI-Panel-Button-Highlight"
-- the red panel button: 80 x 22 px of art in a 128 x 32 file
-- (UIPanelButtonNoTooltipTemplate: texcoords 0 - 0.625 across, 0 - 0.6875 down)
S.PW, S.PH = 80, 22

-- returned where OneForAll expects the pieces of a frame it no longer draws
S.STUB = { pieces = {}, SetColor = S.noop, SetShown = S.noop }
S.PART = { pieces = {}, SetColor = S.noop, SetShown = S.noop }

-- The Gear Planner's head grows from one line (30 px) to a 64 px strip holding the level line and the spec dropdown
-- (5 px down, so it ends 69 px down). Under it the sheet is laid out as Blizzard's character window is under its
-- strip (Camelot/PaperDollFrame.xml): the model control row 4 px below the strip, the first side slots 24 px below
-- it, slots 6 px apart. OneForAll starts its side slots 40 px down and steps 46 (UI/GearPlanner.lua:1040-1041);
-- here they start 93 px down and step 44 (38 px buttons + 6).
S.HEAD_BOTTOM = 69
S.OVER_MODEL = 10 -- frame levels above the panel's common level, for what the full-size model lies behind
S.SHEET_DROP = S.HEAD_BOTTOM + 24 - 40
S.SLOT_STEP = 44
-- nothing dims the dressing-room picture behind the character; false brings OneForAll's shade and fades back
S.BACKDROP_FULL = true
-- Talent Trees: each tree's box reaches 26 px higher, into the room of the text strip that is taken off
-- (TalentPlanner.lua: strip at -74, trees at -100), and the trees come down 46 px for the top bar.
S.TREE_TOP_EXTRA = 26
S.TREE_DOWN = 46

-- the buttons in the main window's top right corner, found again when the window is restyled
S.iconOwner = setmetatable({}, { __mode = "k" })

-- the widget's own method, also after a skin file replaced it on one texture
local RAW = {}
function S.raw(tex, name)
  local f = RAW[name]
  if not f then
    local mt = getmetatable(tex)
    local idx = mt and mt.__index
    f = (type(idx) == "table" and idx[name]) or tex[name]
    RAW[name] = f
  end
  return f
end

-- hidden for good: OneForAll shows its own art again on every state change
function S.sticky(region)
  region.Show, region.SetShown = S.noop, S.noop
  region:Hide()
end

-- A failure in an optional part must not break the page, and must not vanish either: it goes to the game's error
-- handler, where an error addon records it.
function S.try(fn, ...)
  return xpcall(fn, geterrorhandler and geterrorhandler() or print, ...)
end

function S.atlasInfo(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

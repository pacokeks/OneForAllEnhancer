local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local L = FLT.L

-- Each Locales/<language>.lua puts a function into enhancer.LOCALES; only the chosen language's table is built.
-- Russian.lua loads first, so "ruRU" is already one of OneForAll's languages here.
local make = enhancer.LOCALES and enhancer.LOCALES[FLT.Language()]
enhancer.LOCALES = nil
if make then
  for key, value in pairs(make()) do L[key] = value end
end

-- Buff thanks: Enhancer replaces OneForAll's short hint and explains its chat messages in the tooltip.
local thankShort = "Empty = /thank. Or another emote (/hello) or your own text (/emote says thank you, %n!)."
local thankTip = "An emote command like /hello, /bow or /cheer is done at the player. /emote, /e, /me or text without a slash becomes an emote line in the chat; %n is the player's name."
L[thankShort] = L["Empty = /thank. Emote, custom text, or /say, /yell, /whisper."]
L[thankTip] = L[thankTip] .. " " .. L["For chat, enter /say, /yell or /whisper followed by your message. %n is the player's name. A confirmation window pops up for /say and /yell. Whispers and emotes do not need confirmation."]

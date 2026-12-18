local _, enhancer = ...
local ns = {}
enhancer.TransportData = ns

-- Source: SimpleDocks (CurseForge file 9926638).
-- WoW Forever's boats, zeppelins and skycutters.
--
-- Timings in seconds, measured on Forever by Wyveryx.
-- Updated from DockWatch 1.8.6 (MIT, CurseForge file 9953735).
--
-- A route is one vehicle going round a loop. Its clock starts (0 seconds) as
-- it leaves stops[1]. legs[i] is the trip from stops[i] to the next stop (the
-- last leg goes back to stops[1]) and wait is how long it stays at a stop.
-- stops[1] gets whatever is left of the loop.
--
-- pier = { instance, y, x } as UnitPosition returns them: where a rider
-- stands on deck at that stop.

ns.PLACES = {
    orgrimmar = { name = "Orgrimmar", zone = "Durotar" },
    undercity = { name = "Undercity", zone = "Tirisfal Glades" },
    gromgol = { name = "Grom'gol", zone = "Stranglethorn Vale" },
    bootybay = { name = "Booty Bay", zone = "Stranglethorn Vale" },
    ratchet = { name = "Ratchet", zone = "The Barrens" },
    ironforge = { name = "Ironforge", zone = "Ironforge" },
    stormwind = { name = "Stormwind", zone = "Stormwind Harbor" },
    auberdine = { name = "Auberdine", zone = "Darkshore" },
    ruttheran = { name = "Rut'theran Village", zone = "Teldrassil" },
    menethil = { name = "Menethil Harbor", zone = "Wetlands" },
    southshore = { name = "Southshore", zone = "Hillsbrad Foothills" },
    theramore = { name = "Theramore", zone = "Dustwallow Marsh" },
    dalaran = { name = "Dalaran", zone = "Alterac Mountains" },
    valanaar = { name = "Valanaar", zone = "Zephras Isle" },
    skywatcher = { name = "Skywatcher Plateau", zone = "Mulgore" },
    powderfuse = { name = "Powderfuse Port", zone = "Riverglades" },
    steamwheedle = { name = "Steamwheedle Port", zone = "Tanaris" },
    forgottencoast = { name = "The Forgotten Coast", zone = "Feralas" },
    feathermoon = { name = "Feathermoon", zone = "Feralas" },
}

ns.ROUTES = {
    {
        id = "tirisfal-durotar", vehicle = "zeppelin", faction = "Horde", loop = 356.29,
        stops = {
            { place = "undercity", pier = { 0, 2063.3, 296.6 } },
            { place = "orgrimmar", pier = { 1, 1314.4, -4659.6 }, wait = 61.1 },
        },
        legs = { 104.2, 129.8 },
    },
    {
        id = "gromgol-durotar", vehicle = "zeppelin", faction = "Horde", loop = 303.35,
        stops = {
            { place = "gromgol", pier = { 0, -12451.3, 221.5 } },
            { place = "orgrimmar", pier = { 1, 1362.0, -4637.0 }, wait = 61.0 },
        },
        legs = { 104.3, 77.2 },
    },
    {
        id = "gromgol-tirisfal", vehicle = "zeppelin", faction = "Horde", loop = 335.3,
        stops = {
            { place = "gromgol", pier = { 0, -12402.5, 206.0 } },
            { place = "undercity", pier = { 0, 2046.1, 237.8 }, wait = 60.9 },
        },
        legs = { 118.3, 94.9 },
    },
    {
        id = "bootybay-ratchet", vehicle = "ship", faction = "both", loop = 350.82,
        stops = {
            { place = "bootybay", pier = { 0, -14277.4, 570.9 } },
            { place = "ratchet", pier = { 1, -998.1, -3836.0 }, wait = 61.2 },
        },
        legs = { 122.8, 106.0 },
    },
    {
        id = "stormwind-auberdine", vehicle = "ship", faction = "Alliance", loop = 246.63,
        stops = {
            { place = "stormwind", pier = { 0, -8645.5, 1333.2 } },
            { place = "auberdine", pier = { 1, 6547.4, 949.1 }, wait = 61.2, pierName = "Mist's Edge" },
        },
        legs = { 57.8, 66.4 },
    },
    {
        id = "auberdine-ruttheran", vehicle = "ship", faction = "Alliance", loop = 316.18,
        stops = {
            { place = "auberdine", pier = { 1, 6590.0, 765.8 }, pierName = "Mist's Edge" },
            { place = "ruttheran", pier = { 1, 8547.3, 1019.6 }, wait = 61.0 },
        },
        legs = { 90.5, 103.2 },
    },
    {
        -- one boat on a three-stop circuit: Auberdine, Menethil, Southshore, Auberdine
        id = "auberdine-menethil-southshore", vehicle = "ship", faction = "Alliance", loop = 486.21,
        stops = {
            { place = "auberdine", pier = { 1, 6411.4, 824.7 }, pierName = "The Long Wash" },
            { place = "menethil", pier = { 0, -3708.0, -571.2 }, wait = 60.61, pierName = "Baradin Bay" },
            { place = "southshore", pier = { 0, -1094.8, -551.3 }, wait = 61.1, pierName = "Western Strand" },
        },
        legs = { 79.0, 140.8, 83.7 },
    },
    {
        id = "menethil-theramore", vehicle = "ship", faction = "Alliance", loop = 329.32,
        stops = {
            { place = "menethil", pier = { 0, -3904.3, -591.8 }, pierName = "Baradin Bay" },
            { place = "theramore", pier = { 1, -4017.4, -4746.8 }, wait = 60.5 },
        },
        legs = { 102.9, 104.2 },
    },
    {
        id = "dalaran-valanaar", vehicle = "skycutter", faction = "both", loop = 358.75,
        stops = {
            { place = "dalaran", pier = { 0, 543.5, 429.5 } },
            { place = "valanaar", pier = { 2991, 1851.8, 570.6 }, wait = 60.9 },
        },
        legs = { 106.6, 130.0 },
    },
    {
        id = "valanaar-skywatcher", vehicle = "skycutter", faction = "Horde", loop = 347.0,
        stops = {
            { place = "valanaar", pier = { 2991, 1941.5, 1001.7 } },
            { place = "skywatcher", pier = { 1, -793.8, 347.3 }, wait = 61.2 },
        },
        legs = { 152.1, 102.9 },
    },
    {
        id = "powderfuse-steamwheedle", vehicle = "ship", faction = "both", loop = 270.99,
        stops = {
            { place = "powderfuse", pier = { 0, -8190.7, -5720.7 } },
            { place = "steamwheedle", pier = { 1, -6936.0, -4943.3 }, wait = 61.1 },
        },
        legs = { 73.6, 75.7 },
    },
    {
        id = "feralas-feathermoon", vehicle = "ship", faction = "Alliance", loop = 317.04,
        stops = {
            { place = "forgottencoast", pier = { 1, -4353.6, 2446.1 } },
            { place = "feathermoon", pier = { 1, -4199.3, 3281.1 }, wait = 61.03 },
        },
        legs = { 136.01, 58.95 },
    },
    {
        id = "deeprun-portal", vehicle = "tram", faction = "both", loop = 143.34, track = 1,
        stops = {
            { place = "ironforge", pier = { 369, 5.1, 8 } },
            { place = "stormwind", pier = { 369, 5.1, 2490.3 }, wait = 12.07 },
        },
        legs = { 59.2, 58.6 },
    },
    {
        id = "deeprun-far", vehicle = "tram", faction = "both", loop = 143.34, track = 2,
        stops = {
            { place = "ironforge", pier = { 369, -46.4, 11.5 } },
            { place = "stormwind", pier = { 369, -46.4, 2494.5 }, wait = 12.07 },
        },
        legs = { 59.2, 59.1 },
    },
}

-- Previous offsets, in wire event order, for records that predate the event field.
ns.PREVIOUS_OFFSETS = {
    ["tirisfal-durotar"] = { 0, 295.3, 165.3, 104.2 },
    ["gromgol-durotar"] = { 0, 243.4, 165.6, 104.6 },
    ["gromgol-tirisfal"] = { 0, 274.1, 179.3, 118.4 },
    ["stormwind-auberdine"] = { 0, 185.9, 119.5, 58.3 },
    ["auberdine-ruttheran"] = { 0, 255, 151.8, 90.8 },
    ["auberdine-menethil-southshore"] = { 0, 425.35, 140, 79, 341.95, 281 },
    ["menethil-theramore"] = { 0, 268.3, 163.4, 102.9 },
    ["dalaran-valanaar"] = { 0, 292.8, 167.4, 106.3 },
    ["powderfuse-steamwheedle"] = { 0, 210.3, 134.4, 73.3 },
    ["feralas-feathermoon"] = { 0, 256, 158.5, 97.5 },
}

-- OneForAll 6.18.0 Map Landmarks coordinates, in route stop order (Zephras Isle moved from map 2665 to 2521).
ns.PINS = {
  ["tirisfal-durotar"] = {{1420, 61.8, 59.2}, {1411, 50.8, 13.5}},
  ["gromgol-durotar"] = {{1434, 31.4, 29.9}, {1411, 50.8, 13.5}},
  ["gromgol-tirisfal"] = {{1434, 31.4, 29.9}, {1420, 61.8, 59.2}},
  ["bootybay-ratchet"] = {{1434, 25.9, 73.1}, {1413, 63.7, 38.6}},
  ["stormwind-auberdine"] = {{1453, 21.8, 56.8}, {1439, 30.5, 40.9}},
  ["auberdine-ruttheran"] = {{1439, 33.2, 40.1}, {1438, 54.9, 96.8}},
  ["auberdine-menethil-southshore"] = {{1439, 32.3, 44.1}, {1437, 4.5, 56.6}, {1424, 50.7, 70.5}},
  ["menethil-theramore"] = {{1437, 5.0, 63.4}, {1445, 71.6, 56.4}},
  ["dalaran-valanaar"] = {{1416, 12.8, 51.2}, {2521, 65.8, 83.8}},
  ["valanaar-skywatcher"] = {{2521, 57.7, 81.0}, {1412, 34.3, 26.1}},
  ["powderfuse-steamwheedle"] = {{2548, 80.6, 54.6}, {1446, 68.6, 23.0}},
  ["feralas-feathermoon"] = {{1444, 43.1, 42.8}, {1444, 31.0, 39.5}},
  ["deeprun-portal"] = {{1455, 84.1, 50.1}, {1453, 66.7, 33.2}},
  ["deeprun-far"] = {{1455, 84.1, 50.1}, {1453, 66.7, 33.2}},
}

--[=[
MIT License

Copyright (c) 2026 SimpleDocks Authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

---------------------------------------------------------------------------
Route timings
---------------------------------------------------------------------------

The loop, trip and dock-wait times and pier positions in Data.lua come from
DockWatch 1.8.0 (DockWatchPaths.lua and DockWatch.lua), and the Feathermoon
ferry's loop time from NauticusClassic (data.lua). No code from either addon
is used. Both are released under the MIT License:

DockWatch: Copyright (c) 2026 Wyveryx
NauticusClassic: Copyright (c) 2020 psynct

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]=]

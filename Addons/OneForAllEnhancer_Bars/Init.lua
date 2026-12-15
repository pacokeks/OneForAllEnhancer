local _, enhancer = ...
-- Sub-addon of OneForAll Enhancer: reads and writes go to the core's private table, so every file here keeps the
-- usual header (local _, enhancer = ...). Without the core the table stays empty and the modules' guards return.
local core = OneForAll and OneForAll.Enhancer
if core then setmetatable(enhancer, { __index = core, __newindex = core }) end

local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and H) then return end

-- Where each bar goes inside the frame, and how big the frame gets. Pure: no frames are touched here.
H.OPTIONS_HEIGHT = 30    -- room under the bars for the options button

-- The column an entry belongs to, its place from left to right and the kind of its heading (raids only). In a raid the
-- tanks and the healers stand right of the raid groups, my own group comes first. Pets are last (the target/focus
-- bars: H.FollowerCells). "spread" entries share the set number of columns.
local function columnOf(entry, o)
  if o.inRaid and entry.section == "healerTanks" then return "tanks", 100, "tanks" end
  if o.inRaid and entry.section == "healerHealers" then return "healers", 101, "healers" end
  if not o.groupColumns then return "spread", 0 end
  if entry.section == "healerPets" then return "pets", 102, o.inRaid and "pets" or nil end
  if not o.inRaid then return "players", 0 end
  return "group" .. tostring(entry.group), entry.section == "healerRaid" and entry.group or 0, "groups"
end

-- Splits n bars over `columns` columns: the first (n % columns) columns get one bar more.
function H.ColumnSizes(n, columns)
  columns = math.max(1, math.min(columns, n))
  local rows, extra, sizes = math.floor(n / columns), n % columns, {}
  for c = 1, columns do sizes[c] = rows + (c <= extra and 1 or 0) end
  return sizes
end

function H.ColumnGap(gap)
  local D, get = enhancer.Decurse, FLT.QoL.Get
  if not (D and D.actions and #D.actions > 0 and get("decurseHealBot")) then return gap end
  -- Decurse starts two pixels past the bar. Leave another two before the next bar.
  return math.max(gap, 4 + (get("decurseHealBotX") or 0) + (get("decurseHealBotSize") or 24))
end

-- o: width, height, colGap, rowGap, padding, columns, groupColumns, inRaid, options (bool), titles (which headings
-- show: tanks, healers, groups), titleHeight, stackHealers (raids: the healers below the tanks, in one column)
-- Returns a list of { column, row, x, y } (x, y: offset of the bar's TOPLEFT from the frame's TOPLEFT), the frame's
-- width and height, and the headings as { kind, group, x, y }. Sets o.top, the room the headings take above the bars.
function H.Layout(entries, o)
  -- Pets follow the players in the roster. Only pair them with visible owners.
  local main, pets, owners = {}, {}, {}
  for i, entry in ipairs(entries) do
    if o.beside and entry.owner and owners[entry.owner] then
      pets[entry.owner] = i
    else
      main[#main + 1] = i
      if entry.unit then owners[entry.unit] = true end
    end
  end
  local cells, columns, byKey = {}, {}, {}
  for _, i in ipairs(main) do
    local key, rank, kind = columnOf(entries[i], o)
    local list = byKey[key]
    if not list then
      list = { rank = rank, kind = kind, group = kind == "groups" and entries[i].group or nil }
      byKey[key], columns[#columns + 1] = list, list
    end
    list[#list + 1] = i
  end
  table.sort(columns, function(a, b) return a.rank < b.rank end)
  if byKey.spread then -- always the first one
    local all, index = table.remove(columns, 1), 0
    for c, size in ipairs(H.ColumnSizes(#all, o.columns or 1)) do
      local list = {}
      for r = 1, size do index = index + 1; list[r] = all[index] end
      table.insert(columns, c, list)
    end
  end
  local shown, titles = o.titles or {}, {}
  if o.stackHealers and byKey.tanks and byKey.healers then
    for c, list in ipairs(columns) do if list == byKey.healers then table.remove(columns, c) break end end
    byKey.tanks.below = byKey.healers
  end
  local function titled(list) return list.kind and shown[list.kind == "pets" and "groups" or list.kind] end
  o.top = 0
  for _, list in ipairs(columns) do if titled(list) then o.top = o.titleHeight end end
  local edge = o.padding
  local bottom, count = edge + o.top, 0
  local lastMain = 1
  for _, list in ipairs(columns) do
    local c = count + 1
    count, lastMain = c, c
    local x, y, row = edge + (c - 1) * (o.width + o.colGap), edge + o.top, 0
    local part = list
    while part do
      if titled(part) then
        if part ~= list then y = y + o.titleHeight end
        titles[#titles + 1] = { kind = part.kind, group = part.group, x = x, y = o.titleHeight - y }
      end
      for _, i in ipairs(part) do
        row = row + 1
        cells[i] = { column = c, row = row, x = x, y = -y }
        bottom, y = math.max(bottom, y + o.height), y + o.height + o.rowGap
        local pet = pets[entries[i].unit]
        if pet then
          count = c + 1
          cells[pet] = { column = count, row = row, owner = i, x = x + o.width + o.colGap, y = cells[i].y }
        end
      end
      part = part.below
    end
  end
  -- The last owner’s pet window sits outside the main backdrop.
  local width = 2 * edge + o.width * lastMain + o.colGap * (lastMain - 1)
  local height = bottom + edge + (o.options and H.OPTIONS_HEIGHT or 0)
  return cells, width, height, titles
end

-- Where the target and focus bars (group 0) go: one column right of the others. They stay out of the frame's size,
-- which grows only while one of them shows (H.FitArt). `cells` and `o` as in H.Layout, which runs first.
function H.FollowerCells(cells, count, o)
  local edge, column = o.padding, 1
  for _, cell in ipairs(cells) do column = math.max(column, cell.column + 1) end
  local list = {}
  for row = 1, count do
    list[row] = { column = column, row = row, x = edge + (column - 1) * (o.width + o.colGap),
      y = -(edge + (o.top or 0) + (row - 1) * (o.height + o.rowGap)) }
  end
  return list
end

-- Where the reserve buttons (H.Reserves) wait: in a party under the first column, in a raid in new columns of five
-- right of the others. `cells` and `o` as in H.Layout.
function H.ReserveCells(cells, count, o)
  local edge = o.padding
  local rows, columns = 0, 0
  for _, cell in ipairs(cells) do
    if cell.column == 1 then rows = math.max(rows, cell.row) end
    columns = math.max(columns, cell.column)
  end
  local list = {}
  for i = 1, count do
    local column, row = 1, rows + i
    if o.inRaid then column, row = columns + math.floor((i - 1) / 5) + 1, (i - 1) % 5 + 1 end
    list[i] = { column = column, row = row, x = edge + (column - 1) * (o.width + o.colGap),
      y = -(edge + (o.top or 0) + (row - 1) * (o.height + o.rowGap)) }
  end
  return list
end

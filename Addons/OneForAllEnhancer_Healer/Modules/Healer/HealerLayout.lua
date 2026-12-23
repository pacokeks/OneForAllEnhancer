local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and H) then return end

-- Where each bar goes inside the frame, and how big the frame gets. Pure: no frames are touched here.
H.OPTIONS_HEIGHT = 30    -- room under the bars for the options button

-- The column an entry belongs to when "one column per raid group" is on: the raid section splits by group, the other
-- player sections share one column, pets get their own (the target/focus bars: H.FollowerCells).
local function columnKey(entry, byGroup)
  if entry.section == "healerPets" then return "pets" end
  if byGroup and entry.section == "healerRaid" then return "group" .. tostring(entry.group) end
  return "players"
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

-- o: width, height, colGap, rowGap, padding, columns, groupColumns, inRaid, options (bool)
-- Returns a list of { column, row, x, y } (x, y: offset of the bar's TOPLEFT from the frame's TOPLEFT), and the
-- frame's width and height.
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
  local cells, columns = {}, {}
  if o.groupColumns then
    local last
    for _, i in ipairs(main) do
      local entry = entries[i]
      local key = columnKey(entry, o.inRaid)
      if key ~= last then columns[#columns + 1] = 0; last = key end
      columns[#columns] = columns[#columns] + 1
    end
  elseif #main > 0 then
    columns = H.ColumnSizes(#main, o.columns or 1)
  end
  local edge = o.padding
  local index, rows, count = 0, 0, 0
  local lastMain = 1
  for _, size in ipairs(columns) do
    local c = count + 1
    count, lastMain = c, c
    rows = math.max(rows, size)
    for r = 1, size do
      index = index + 1
      local i = main[index]
      cells[i] = { column = c, row = r,
        x = edge + (c - 1) * (o.width + o.colGap), y = -(edge + (r - 1) * (o.height + o.rowGap)) }
      local pet = pets[entries[i].unit]
      if pet then
        count = c + 1
        cells[pet] = { column = count, row = r, owner = i, x = cells[i].x + o.width + o.colGap, y = cells[i].y }
      end
    end
  end
  -- The last owner’s pet window sits outside the main backdrop.
  local width = 2 * edge + o.width * lastMain + o.colGap * (lastMain - 1)
  local height = 2 * edge + o.height * rows + o.rowGap * math.max(rows - 1, 0) + (o.options and H.OPTIONS_HEIGHT or 0)
  return cells, width, height
end

-- Where the target and focus bars (group 0) go: one column right of the others. They stay out of the frame's size,
-- which grows only while one of them shows (H.FitArt). `cells` and `o` as in H.Layout.
function H.FollowerCells(cells, count, o)
  local edge, column = o.padding, 1
  for _, cell in ipairs(cells) do column = math.max(column, cell.column + 1) end
  local list = {}
  for row = 1, count do
    list[row] = { column = column, row = row, x = edge + (column - 1) * (o.width + o.colGap),
      y = -(edge + (row - 1) * (o.height + o.rowGap)) }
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
      y = -(edge + (row - 1) * (o.height + o.rowGap)) }
  end
  return list
end

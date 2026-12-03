local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL.Get("dungeonQuestLinks")) then return end
local function N(s) return s end -- marks a text that is translated where it is shown
local UI, L, RT = FLT.UI, FLT.L, FLT.RunTracker

local function findInView(frame, match)
  if not frame:IsShown() then return end
  if match(frame) then return frame end
  for _, child in ipairs({frame:GetChildren()}) do
    local result = findInView(child, match)
    if result then return result end
  end
end

for _, spec in ipairs(UI.panels) do
  if spec.key == "dungeons" then
    local create = spec.create
    spec.create = function(parent)
      local panel = create(parent)
      local open = UI.OpenDungeon
      function UI.OpenDungeon(dungeon, boss, mode, questID)
        local target
        if mode == "quests" and questID then
          for _, quest in ipairs(dungeon and dungeon.quests or {}) do
            if quest.id == questID then target = quest; break end
          end
        end
        if not target then return open(dungeon, boss, mode, questID) end

        local db = OneForAllCharDB
        local previous = db and db.dqShowAll
        local reveal = db and not previous and target.class and target.class ~= select(2, UnitClass("player"))
        if reveal then db.dqShowAll = true end
        local ok, err = pcall(function()
          open(dungeon, boss, mode, questID)
          local faction = target.side
          if (faction == "Horde" or faction == "Alliance") and faction ~= UnitFactionGroup("player") then
            local button = findInView(panel, function(widget)
              return widget._label and widget._label:GetText() == L[faction] and widget:GetScript("OnClick")
            end)
            if button then button:GetScript("OnClick")(button) end
          end
          local title = FLT.Name and FLT.Name(target.name) or target.name
          local row = findInView(panel, function(widget)
            local owner = widget:GetParent()
            local scroll = owner and owner:GetParent()
            if not (scroll and scroll.GetScrollChild and scroll:GetScrollChild() == owner
                and widget.GetScript and widget:GetScript("OnClick")) then return end
            for _, region in ipairs({widget:GetRegions()}) do
              if region.GetText and region:GetText() == title then return true end
            end
          end)
          if row then
            row:GetScript("OnClick")(row)
            local scroll = row:GetParent():GetParent()
            local _, _, _, _, y = row:GetPoint()
            if y then scroll:SetVerticalScroll(math.min(-y, scroll:GetVerticalScrollRange() or 0)) end
          end
        end)
        if reveal then db.dqShowAll = previous end
        if not ok then error(err, 0) end
      end
      return panel
    end
    break
  end
end

if not RT then return end
local function lower(value) return type(value) == "string" and value:lower() or "" end

local function bossQuest(dungeon, boss)
  local status = UI.DungeonHelpers and UI.DungeonHelpers.getDungeonQuestStatus
  if not status then return end
  local drops = FLT.QUEST_DROPS and FLT.QUEST_DROPS[boss.npcID]
  local db = LibQuestieDB and LibQuestieDB.Quest
  local name = lower(boss.name)
  local missing
  for _, quest in ipairs(dungeon.quests or {}) do
    if quest.id then
      local matches = (drops and ("," .. drops):find("," .. quest.id .. ":", 1, true))
        or (name ~= "" and lower(quest.objective):find(name, 1, true))
      if not matches and boss.npcID and db and db.objectives then
        local objectives = db.objectives(quest.id)
        for _, npc in ipairs(objectives and objectives[1] or {}) do
          if npc[1] == boss.npcID then matches = true; break end
        end
      end
      if matches then
        local state = status(dungeon, quest)
        if state == "inlog" then return quest, true end
        if state == "available" or state == "chain" then missing = missing or quest end
      end
    end
  end
  return missing, false
end

local function trackerSettings()
  return OneForAllDB and OneForAllDB.runTracker
end

local marked = setmetatable({}, {__mode = "k"})
local bossMarks = RT.BossMarks
function RT.BossMarks(dungeon, boss, ...)
  local result = bossMarks(dungeon, boss, ...)
  local quest, active = bossQuest(dungeon, boss)
  marked[boss] = quest and {quest = quest, active = active} or nil
  local settings = trackerSettings()
  result.quest = quest and active and not (settings and settings.hideBossQuests) and quest.name or nil
  return result
end

hooksecurefunc(RT, "Paint", function()
  local frame = OneForAllRunTracker
  local settings = trackerSettings()
  if not (frame and frame.bosses and settings) then return end
  for _, row in ipairs(frame.bosses) do
    local mark = marked[row.boss]
    local visible = RT.active and row:IsShown() and mark and not settings.hideBossQuests
    local button = row.enhancerQuest
    row.quest:Hide()
    if visible then
      if not button then
        button = CreateFrame("Button", nil, row)
        button:SetSize(17, 22)
        button:SetFrameLevel(frame:GetFrameLevel() + 21)
        button:SetPoint("CENTER", row.quest)
        button.text = FLT.NewFS(button, nil, "OVERLAY", "GameFontNormalLarge")
        button.text:SetPoint("CENTER")
        button.text:SetText("?")
        button:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:AddLine(self.mark.quest.name)
          GameTooltip:AddLine(L[self.mark.active and N"In log" or N"Missing"], self.text:GetTextColor())
          GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        button:SetScript("OnClick", function(self)
          GameTooltip:Hide()
          FLT:OpenPanel("dungeons")
          if UI.OpenDungeon and RT.active then UI.OpenDungeon(RT.active, nil, "quests", self.mark.quest.id) end
        end)
        row.enhancerQuest = button
      end
      button.mark = mark
      local shade = mark.active and 0.82 or 0.65
      button.text:SetTextColor(FLT.TextC(mark.active and 1 or shade, shade, mark.active and 0.2 or shade))
      local _, _, _, x = row.quest:GetPoint()
      if x then
        if row.time:IsShown() then x = -14 - (row.time:GetStringWidth() or 30) end
        button:ClearAllPoints()
        button:SetPoint("RIGHT", row, "RIGHT", x + 2, 0)
        row.name:SetPoint("RIGHT", x - 18, 0)
      end
    end
    if button then button:SetShown(visible and true or false) end
  end
end)

local function addTrackerSetting()
  local pop = OneForAllTrackerSettings
  local settings = trackerSettings()
  if not (pop and settings) then return end
  if not pop.enhancerQuest then
    local check = CreateFrame("CheckButton", nil, pop, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("BOTTOMLEFT", 14, 4)
    local label = FLT.NewFS(check, nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", check, "RIGHT", 3, 0)
    label:SetText(L["Hide boss quest markers"])
    check:SetScript("OnClick", function(self)
      trackerSettings().hideBossQuests = self:GetChecked()
      RT.Paint(true)
    end)
    pop:SetHeight(pop:GetHeight() + 28)
    pop.enhancerQuest = check
  end
  pop.enhancerQuest:SetChecked(settings.hideBossQuests)
end

local settingsHooked
hooksecurefunc(RT, "Show", function()
  if RT._openSettings and not settingsHooked then
    settingsHooked = true
    hooksecurefunc(RT, "_openSettings", addTrackerSetting)
  end
end)

local level = CreateFrame("Frame")
level:RegisterEvent("PLAYER_LEVEL_UP")
level:SetScript("OnEvent", function()
  if OneForAllRunTracker and OneForAllRunTracker:IsShown() then
    C_Timer.After(1, function() RT.Paint(true) end)
  end
end)

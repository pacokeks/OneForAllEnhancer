local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, noop, iconOwner = S.OFA, S.UI, S.noop, S.iconOwner

-- Native UI skin: the buttons in the main window's top right corner (bug report, Discord, Settings).
function S.windowButtons(f)
  local bug, settingsTab, ownClose, settingsGear
  for _, c in ipairs({ f:GetChildren() }) do
    local icon = iconOwner[c]
    if icon == "icon_close" then
      ownClose = c
      c.Show, c.SetShown = noop, noop; c:Hide() -- Blizzard's red X closes the window
    elseif icon == "icon_bug" then
      bug = c
    elseif type(c.ContentWidth) == "function" and type(c.SetActive) == "function" then
      -- OneForAll pins its Settings tab to the bar's right end (TOPRIGHT); every other tab hangs from TOPLEFT
      if c:GetPoint(1) == "TOPRIGHT" then
        settingsTab = c
      else
        c._isTab = true
        S.nativeTab(c)
      end
    end
  end
  -- Bug report and Discord (anchored to the bug button's left) sit in the window, on the right of the band between
  -- the title bar (24 px) and the tabs (84 px), centred in its height: 36 x 30 with an 18 px glyph. In the title
  -- bar at 24 x 18 they were too small to see and use (Larry 2026-12-01).
  if bug then
    local function big(b)
      b:SetSize(36, 30)
      if b.icon then b.icon:SetSize(18, 18) end
    end
    bug:ClearAllPoints(); bug:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(UI.PANEL_INSET or 18), -39); big(bug)
    -- 1 px between the buttons (Larry 2026-12-02; OneForAll sets Discord 6 px left of the bug button)
    for _, c in ipairs({ f:GetChildren() }) do
      if iconOwner[c] == "icon_chat" then
        big(c); c:ClearAllPoints(); c:SetPoint("RIGHT", bug, "LEFT", -1, 0)
      end
    end
    -- Settings is no tab any more but a third button of the same kind, right of these two (Larry 2026-12-02), with
    -- Blizzard's gold gear (atlas questlog-icon-setting, the quest log's settings button). It runs the tab's own
    -- click, so OneForAll opens its Settings page as before, and shows pressed while that page is open. The tab
    -- itself stays hidden: OneForAll shows it again on every tab layout.
    if settingsTab and UI.GoldButton then
      local gear = UI.GoldButton(f, "", 36, 30, (UI.ASSET_ROOT or "") .. "icon_chat", 11)
      settingsGear = gear
      gear:SetFrameLevel(bug:GetFrameLevel())
      gear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(UI.PANEL_INSET or 18) - 5, -39) -- 5 px further left (Larry 2026-12-02)
      bug:ClearAllPoints(); bug:SetPoint("RIGHT", gear, "LEFT", -1, 0)
      if gear.icon then
        -- OneForAll's own gear (the Settings tab's glyph, cell 7 of Assets/tab_icons), tinted the yellow of the bug
        -- and Discord icons (1, 0.80, 0.30; UI/MainFrame.lua), at their size and centred like them. Blizzard's gear
        -- (atlas questlog-icon-setting, tried first) is a heavier, grey drawing: brightened it still did not match
        -- the other two, and it sat off centre in its box (Larry 2026-12-02: "match the bug icon style").
        gear.icon:SetTexture((UI.ASSET_ROOT or "") .. "tab_icons"); gear.icon:SetTexCoord(0.75, 1, 0.5, 1)
        gear.icon:ClearAllPoints(); gear.icon:SetSize(18, 18); gear.icon:SetPoint("CENTER")
        gear.icon:SetVertexColor(1, 0.80, 0.30)
      end
    end
    if settingsGear then
      local gear = settingsGear
      gear:SetScript("OnMouseDown", nil); gear:SetScript("OnMouseUp", nil)
      -- A second click closes Settings again: back to the tab the user came from (Larry 2026-12-02). That tab is
      -- noted when the gear opens Settings; when Settings was opened another way, OneForAll's own record of the
      -- last tab (OneForAllCharDB.lastTab, never "settings") is used.
      local cameFrom
      gear:SetScript("OnClick", function()
        local active = UI.ActiveTab and UI.ActiveTab()
        if active == "settings" then
          local back = cameFrom or (type(OneForAllCharDB) == "table" and OneForAllCharDB.lastTab)
          if back and back ~= "settings" and OFA.OpenPanel then OFA:OpenPanel(back) end
          return
        end
        cameFrom = active
        local click = settingsTab:GetScript("OnClick")
        if click then click(settingsTab) end
      end)
      gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText((OFA.L and OFA.L["Settings"]) or SETTINGS or "Settings")
        GameTooltip:Show()
      end)
      gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
      local setActive = settingsTab.SetActive
      function settingsTab:SetActive(on)
        setActive(self, on)
        gear:SetActive(on and true or false)
      end
      settingsTab.Show, settingsTab.SetShown = noop, noop
      settingsTab:Hide()
      f._tabsFill = true
      S.fillTabs(f)
    end
  end
end

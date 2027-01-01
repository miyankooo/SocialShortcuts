local _, ns = ...

local categoryID

-- Whisper in New Tab is the game's own New Whispers option (Blizzard_SettingsDefinitions_Frame/Social.lua):
-- set to New Tab, Blizzard opens a tab for a player at the first whisper to or from them, in its own code
-- (FloatingChatFrameManager_OnEvent), so the tab carries no taint. The row reads and writes that option, and
-- Both, which opens the tab too, reads as on. The write is a plain C_CVar call, as ns.FreeCommandKey's is.
local WHISPER_MODE_CVAR = "whisperMode"

-- Each option changes one action, so its row sits under that action's key. Without a default, the Defaults
-- button leaves the game's own option as it is.
local options = {
  whisper = {
    variable = "SocialShortcuts_whisperInNewTab",
    label = "Whisper in New Tab",
    help = "Each new conversation opens in its own chat tab. This is the game's " .. WHISPER_MODE .. " option in "
      .. SOCIAL_LABEL .. " set to " .. CONVERSATION_MODE_POPOUT .. ", so it applies to every whisper.",
    get = function()
      local mode = C_CVar.GetCVar(WHISPER_MODE_CVAR)
      return mode == "popout" or mode == "popout_and_inline"
    end,
    set = function(checked) C_CVar.SetCVar(WHISPER_MODE_CVAR, checked and "popout" or "inline") end,
  },
  invite = {
    variable = "SocialShortcuts_askToJoin",
    label = "Invite Asks to Join",
    help = "While you're not in a group, inviting a player who is already in one asks to join their group instead.",
    default = ns.defaults.askToJoin,
    get = function() return ns.db.askToJoin end,
    set = function(checked) ns.db.askToJoin = checked end,
  },
}

local function KeyOptions()
  local container = Settings.CreateControlTextContainer()
  for _, token in ipairs(ns.modifierOrder) do
    local option = container:Add(token, ns.modifierLabel[token])
    -- The tooltip prints this in red. The choice stays open, since picking Command frees it.
    if token == "META" and not ns.IsCommandFree() then option.disabled = ns.CommandBlockedLine() end
  end
  return container:GetData()
end

local keySettings = {}

-- Taking another action's key swaps the two, so the other dropdowns read their value again.
local function SetKey(actionKey, token)
  ns.AssignModifier(actionKey, token)
  if token == "META" then
    local note = ns.FreeCommandKey()
    if note then ns.Print(note) end
  end
  for key, setting in pairs(keySettings) do
    if key ~= actionKey then setting:NotifyUpdate() end
  end
end

local function AddKeyRow(category, action)
  local setting = Settings.RegisterProxySetting(category, "SocialShortcuts_" .. action.key, Settings.VarType.String,
    action.label, ns.defaults[action.key], function() return ns.db[action.key] end,
    function(token) SetKey(action.key, token) end)
  keySettings[action.key] = setting

  local row = Settings.CreateDropdownInitializer(setting, KeyOptions, action.help)
  Settings.RegisterInitializer(category, row)
  return row
end

local function AddOptionRow(category, option, keyRow)
  local setting = Settings.RegisterProxySetting(category, option.variable, Settings.VarType.Boolean, option.label,
    option.default, option.get, option.set)
  local row = Settings.CreateCheckboxInitializer(setting, nil, option.help)
  row:SetParentInitializer(keyRow)
  Settings.RegisterInitializer(category, row)
end

-- Rows go in through RegisterInitializer, since Settings.CreateCheckbox and CreateDropdown insert them from addon
-- code, which taints the game's settings search.
EventUtil.ContinueOnPlayerLogin(function()
  local category = Settings.RegisterVerticalLayoutCategory(ns.title)
  for _, action in ipairs(ns.actions) do
    local keyRow = AddKeyRow(category, action)
    local option = options[action.key]
    if option then AddOptionRow(category, option, keyRow) end
  end
  Settings.RegisterAddOnCategory(category)
  categoryID = category:GetID()
end)

-- Opening in combat waits for combat to end, since the settings panel's open path has restrictions.
local waitingForCombat = false
function ns.OpenSettings()
  if not categoryID then return end
  if InCombatLockdown() then
    ns.Print("Opens after combat.")
    if not waitingForCombat then
      waitingForCombat = true
      EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_REGEN_ENABLED", function()
        waitingForCombat = false
        ns.OpenSettings()
      end)
    end
    return
  end
  Settings.OpenToCategory(categoryID)
end

-- One long command and one short alias. The bare command opens the main surface; help, intro and minimap
-- (where there is a minimap button) are the shared words, and any other word prints the hint.
SLASH_SOCIALSHORTCUTS1, SLASH_SOCIALSHORTCUTS2 = "/socialshortcuts", "/ssc"
SlashCmdList.SOCIALSHORTCUTS = function(message)
  local command = strtrim(message or ""):lower()
  if command == "" then
    ns.OpenSettings()
  elseif command == "help" then
    ns.Print("Type /ssc for the settings, /ssc intro to see the welcome line again, or /ssc help for this list.")
  elseif command == "intro" then
    ns.ReplayIntro()
  else
    ns.Print("Unknown command. Type /ssc help for the list.")
  end
end

-- Addon Compartment entry points named in the toc.
SocialShortcuts_CompartmentClick = ns.OpenSettings

function SocialShortcuts_CompartmentEnter(_, menuButton)
  GameTooltip:SetOwner(menuButton, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, ns.title)
  for _, action in ipairs(ns.actions) do
    GameTooltip_AddColoredDoubleLine(GameTooltip, action.label, ns.modifierLabel[ns.db[action.key]],
      HIGHLIGHT_FONT_COLOR, HIGHLIGHT_FONT_COLOR)
  end
  GameTooltip_AddInstructionLine(GameTooltip, "Click to open the settings.")
  GameTooltip:Show()
end

SocialShortcuts_CompartmentLeave = GameTooltip_Hide

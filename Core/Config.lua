local addonName, ns = ...

ns.title = C_AddOns.GetAddOnMetadata(addonName, "Title")

-- The client offers exactly four modifier predicates, so a binding stores the physical modifier and the
-- platform only decides what it is called: META is Command on macOS, ALT is Option. Detecting the platform
-- here keeps every other file free of Mac branches. Shift is never offered, because a Shift-click on a name
-- in chat is the game's own insert-name or /who. Shift, and the Windows key on Windows, stay tested, so a
-- click with one of them held never counts as a plain Ctrl or Alt click.
local modifierTests = {
  SHIFT = IsShiftKeyDown,
  CTRL = IsControlKeyDown,
  ALT = IsAltKeyDown,
  META = IsMetaKeyDown,
}

local isMac = IsMacClient()

local macLabels = { NONE = NONE, CTRL = "Control", ALT = "Option", META = "Command" }
local pcLabels = { NONE = NONE, CTRL = "Ctrl", ALT = "Alt" }

-- Fixed order so the dropdowns read the same every session, with the opt-out first. Windows leaves out its
-- third key, because the Windows key opens the Start menu over the game and no game option blocks it.
ns.modifierOrder = { "NONE", "CTRL", "ALT" }
if isMac then table.insert(ns.modifierOrder, "META") end
ns.modifierLabel = isMac and macLabels or pcLabels

local knownTokens = tInvert(ns.modifierOrder)

-- Labels are the strings Blizzard's own unit menu shows for the same actions (UnitPopupSharedButtonMixins.lua).
-- The verb completes the welcome line. Invite comes last, so its Invite Asks to Join option sits right
-- below it in the settings.
ns.actions = {
  {
    key = "whisper", label = WHISPER, verb = "whisper",
    help = "Hold this key and left-click a player's name or frame to whisper them.",
  },
  {
    key = "friend", label = ADD_WOW_FRIEND, verb = "add as a WoW Friend",
    help = "Hold this key and left-click your target's frame to send a WoW Friend request. The game asks you to confirm it.",
  },
  {
    key = "invite", label = PARTY_INVITE, verb = "invite",
    help = "Hold this key and left-click a player's name or frame to invite them. In a group you don't lead, it suggests them to your leader instead.",
  },
}

-- Defaults follow reach from a hand on WASD: Invite, used most, gets the key next to the space bar, Whisper
-- the next easiest and Add WoW Friend, used least, the farthest. Windows has two keys, so Add WoW Friend
-- starts unbound there. The options panel reads these too, so its Defaults button restores the same values.
ns.defaults = {
  whisper = isMac and "ALT" or "CTRL",
  invite = isMac and "META" or "ALT",
  friend = isMac and "CTRL" or "NONE",
  askToJoin = true,
}

-- The Mac client can turn Command-left-click into a right click
-- (Blizzard_SettingsDefinitions_Shared/Mac.lua). A right click never reaches the shortcuts, so Command works
-- as a key only while that option is off.
local COMMAND_RIGHT_CLICK = "MacUseCommandLeftClickAsRightClick"

function ns.IsCommandFree()
  return not isMac or not C_CVar.GetCVarBool(COMMAND_RIGHT_CLICK)
end

-- What to do while the option blocks Command: the settings show this line in the key's tooltip, and the
-- replayed welcome line ends with it while Command is bound.
function ns.CommandBlockedLine()
  return "Turn off " .. MAC_USE_COMMAND_LEFT_CLICK_AS_RIGHT_CLICK .. " in " .. MAC_SETTINGS_LABEL .. " to use Command."
end

-- The Mac defaults bind Command, so the first load and every pick of Command turn the option off. After that
-- the game's own checkbox decides. Returns the note for the chat line when it had to change the option, so the
-- user learns why Command-click stopped right-clicking. The write is a plain C_CVar call: Blizzard's settings panel picks up script CVar changes
-- through securecallfunction (Blizzard_SettingsPanel.lua), so its own state never runs under addon taint.
function ns.FreeCommandKey()
  if ns.IsCommandFree() then return nil end

  C_CVar.SetCVar(COMMAND_RIGHT_CLICK, "0")
  return "Turned off " .. MAC_USE_COMMAND_LEFT_CLICK_AS_RIGHT_CLICK .. ", so Command works as a key."
end

-- A few secrets outlive the chat lockdown: chat lines kept from restricted content, and unit names under
-- identity restrictions. canaccessvalue is declared SecretArguments = "AllowedWhenUntainted", so addon code
-- can raise on it, and pcall reads a raise as not accessible. Its argument is not nilable, and == on a
-- secret raises too, so type() answers nil first.
function ns.CanAccess(value)
  if type(value) == "nil" then return true end

  local ok, accessible = pcall(canaccessvalue, value)
  return ok and accessible == true
end

-- Modules read this lazily, so it is safe that it stays empty until ADDON_LOADED.
ns.db = {}

-- The chat prefix every addon of this set shares: the bracketed title in the gold of Blizzard's own chat links
-- (ItemRef.lua), the colon and the message in the chat frame's own colour.
function ns.Print(message)
  print(NORMAL_FONT_COLOR:WrapTextInColorCode("[" .. ns.title .. "]") .. ": " .. message)
end

-- Exactly one modifier has to be held. Requiring the rest to be up stops one chord from matching two
-- bindings, and makes an assignment mean the same thing no matter which modifier it is.
local function HeldModifier()
  local held
  for token, IsDown in pairs(modifierTests) do
    if IsDown() then
      if held then return nil end
      held = token
    end
  end
  return held
end

-- Taking a modifier another action already uses swaps the two, because quietly unbinding the other action
-- would take away a shortcut the user never asked to give up.
function ns.AssignModifier(actionKey, token)
  local previous = ns.db[actionKey]
  if previous == token then return end

  if token ~= "NONE" then
    for _, action in ipairs(ns.actions) do
      if action.key ~= actionKey and ns.db[action.key] == token then ns.db[action.key] = previous end
    end
  end
  ns.db[actionKey] = token
end

-- The action bound to the modifier held right now, before any restriction is asked. Command is skipped while
-- macOS still turns Command-left-click into a right click, so the whisper cover never steals a right click.
function ns.HeldAction()
  local held = HeldModifier()
  if not held or (held == "META" and not ns.IsCommandFree()) then return nil end

  for _, action in ipairs(ns.actions) do
    if ns.db[action.key] == held then return action.key end
  end
end

-- Inside restricted content the client hands player names, chat links and listing leaders out as secret
-- values. Addon code can neither inspect a secret name nor pass one on: InviteUnit and RequestInviteFromUnit
-- are declared SecretArguments = "AllowedWhenUntainted", so a tainted caller handing them a secret raises.
-- Every click surface asks this first, and the lockdown question takes no argument, so it answers before any
-- surface reads a name. A bound click there says so in Blizzard's red error text, because the default click
-- that runs instead would look like the shortcut misfired.
function ns.PickAction()
  local action = ns.HeldAction()
  if action and C_ChatInfo.InChatMessagingLockdown() then
    UIErrorsFrame:AddExternalErrorMessage(ns.title .. " are off here.")
    return nil
  end
  return action
end

-- An action the saved settings have no key for gets its starting key, or else the first key no other action
-- holds, so one key never runs two actions.
local function FreeKey(db, actionKey)
  local held = {}
  for _, action in ipairs(ns.actions) do
    if action.key ~= actionKey and db[action.key] then held[db[action.key]] = true end
  end

  local preferred = ns.defaults[actionKey]
  if preferred == "NONE" or not held[preferred] then return preferred end
  for _, token in ipairs(ns.modifierOrder) do
    if token ~= "NONE" and not held[token] then return token end
  end
  return "NONE"
end

-- Earlier versions offered keys this one does not (Shift, the Windows key), so a saved key that is no longer
-- offered is unbound instead of staying bound with a blank dropdown. A setting this version no longer keeps,
-- such as 2.2.0's own Whisper in New Tab, is dropped, and an option the saved settings predate gets its
-- default. Clearing a field during pairs is allowed.
local function LoadSettings()
  local firstRun = type(SocialShortcutsDB) ~= "table"
  if firstRun then SocialShortcutsDB = CopyTable(ns.defaults) end
  local db = SocialShortcutsDB

  for key in pairs(db) do
    if ns.defaults[key] == nil then db[key] = nil end
  end
  for _, action in ipairs(ns.actions) do
    local token = db[action.key]
    if token ~= nil and not knownTokens[token] then db[action.key] = "NONE" end
  end
  for _, action in ipairs(ns.actions) do
    if db[action.key] == nil then db[action.key] = FreeKey(db, action.key) end
  end
  for key, value in pairs(ns.defaults) do
    if db[key] == nil then db[key] = value end
  end
  ns.db = db

  -- The first load on an account frees the Command key. UI/Welcome.lua greets at login and passes on the note.
  if firstRun then ns.firstRun = { note = ns.FreeCommandKey() } end
end

EventUtil.ContinueOnAddOnLoaded(addonName, LoadSettings)

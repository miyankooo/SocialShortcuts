local _, ns = ...

-- The client refuses friend requests by name from addon code: SendTitleFriendInviteByName,
-- C_Club.SendTitleFriendRequest and C_FriendList.AddFriend are tagged HasRestrictions, and on 1.60.1 a /run of
-- C_FriendList.AddFriend raised ADDON_ACTION_BLOCKED. Add WoW Friend therefore makes the call Blizzard's own unit
-- menu makes (UnitPopupAddTitleFriendButtonMixin), which takes a unit and carries no restriction. The game then
-- asks to confirm in its own window, whose Send button sends the request (AddFriendTemplates.lua).
function ns.AddFriend(unit)
  if C_BattleNet.AreTitleFriendsEnabled() then
    C_BattleNet.BNCheckTitleFriendInviteToUnit(unit)
  else
    UIErrorsFrame:AddExternalErrorMessage(ERR_SYSTEM_DISABLED)
  end
end

-- Invite asks to join instead, like Blizzard's own menu entry turns into Request to Join Group while you
-- are alone and the player is in a group (UnitPopupButtons.lua). Where the caller knows the player's group,
-- as a unit frame or a Group Finder listing does, the request goes out inside the click. A name in chat or a
-- list carries no group, so the invite goes out, and when the client answers that the player is already in
-- a group, the join request follows for the same name. The request may go to any member: the server passes
-- it on to their leader and names the member (C_PartyInfo.GetInviteReferralInfo, LFGUtil.lua).
local JOIN_WINDOW = 3
local pendingName, pendingTime
local resultFrame = CreateFrame("Frame")

function ns.AsksToJoin()
  return ns.db.askToJoin and not IsInGroup()
end

local escaped = ERR_ALREADY_IN_GROUP_S:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
local alreadyInGroup = "^" .. escaped:gsub("%%s", "(.+)") .. "$"

-- The answer names the player as the server knows them, with or without realm or surname, so only the first
-- part is compared. Another player's answer, such as one to an invite from Blizzard's menu, asks nothing.
local function FirstName(name)
  return name:match("^[^%s%-]*"):lower()
end

-- The answer comes as a system chat line or an error message. Both events are registered only while an invite
-- waits for its answer, since error messages are frequent in combat. A nil name ends the wait.
local function WaitForAnswer(name)
  pendingName, pendingTime = name, GetTime()
  if name then
    resultFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    resultFrame:RegisterEvent("UI_ERROR_MESSAGE")
  else
    resultFrame:UnregisterAllEvents()
  end
end

-- The first event after the window ends the wait. A line kept from restricted content can be secret, so it
-- is checked before the match.
local function OnPartyResult(_, event, ...)
  if GetTime() - pendingTime > JOIN_WINDOW then
    WaitForAnswer(nil)
    return
  end

  local message = event == "UI_ERROR_MESSAGE" and select(2, ...) or ...
  local answered = ns.CanAccess(message) and type(message) == "string" and message:match(alreadyInGroup)
  if answered and FirstName(answered) == FirstName(pendingName) then
    local name = pendingName
    WaitForAnswer(nil)
    C_PartyInfo.RequestInviteFromUnit(name)
  end
end

resultFrame:SetScript("OnEvent", OnPartyResult)

-- In a group without lead or assist, Blizzard's menu shows Suggest Invite (LFGUtil.lua) and still calls
-- InviteUnit, which the server turns into a suggestion to the leader. It only stops first when the party is
-- full (UnitPopupUtils.lua, TryInvite), and so does the shortcut.
local function CanOnlySuggest()
  return IsInGroup() and not UnitIsGroupLeader("player") and not UnitIsGroupAssistant("player")
end

-- grouped is true or false where the caller knows the player's group, nil where it does not.
local function Invite(name, grouped)
  if CanOnlySuggest() and C_PartyInfo.IsPartyFull() then
    UIErrorsFrame:AddExternalErrorMessage(ERR_GROUP_FULL)
    return
  end

  local asksToJoin = ns.AsksToJoin()
  if asksToJoin and grouped then
    C_PartyInfo.RequestInviteFromUnit(name)
    return
  end

  -- The wait starts before the call, because the client can answer at once, inside InviteUnit, when it already
  -- knows the player is grouped.
  WaitForAnswer(asksToJoin and grouped == nil and name or nil)
  C_PartyInfo.InviteUnit(name)
end

-- Each action makes the call Blizzard's own buttons make, and none runs Blizzard's chat functions, so the addon
-- never writes chat state. Whisper never runs here: the cover hands its click to Blizzard's own player link
-- (Core/Whisper.lua), so a Whisper click that reaches a frame found no player to whisper. Invite is Blizzard's
-- one menu entry that reads Invite, Suggest Invite or Request to Join Group by situation (UnitPopupUtils.lua,
-- TryInvite). Invites also offer to convert a full party to a raid. A name alone cannot be befriended, so Add
-- WoW Friend says where it works.
function ns.RunAction(action, name, grouped)
  if not name then return end

  if action == "invite" then
    Invite(name, grouped)
  elseif action == "friend" then
    UIErrorsFrame:AddExternalErrorMessage(ADD_WOW_FRIEND .. " works on the target frame.")
  end
end

-- A Battle.net friend may have several game accounts active (such as the desktop app and a WoW client, or two
-- WoW clients), so pick an online WoW account in this game project, preferring the player's own faction.
local function FindBNetGameAccount(accountIndex)
  if not accountIndex then return nil end
  local num = C_BattleNet.GetFriendNumGameAccounts(accountIndex)
  if num > 1 then
    local playerFaction = UnitFactionGroup("player")
    local fallback
    for i = 1, num do
      local game = C_BattleNet.GetFriendGameAccountInfo(accountIndex, i)
      if game and game.playerGuid and game.gameAccountID and game.wowProjectID == WOW_PROJECT_ID then
        if game.factionName == playerFaction then return game end
        fallback = fallback or game
      end
    end
    if fallback then return fallback end
  end

  local info = C_BattleNet.GetFriendAccountInfo(accountIndex)
  local game = info and info.gameAccountInfo
  if game and game.playerGuid and game.gameAccountID then return game end
end

-- Calls C_BattleNet.InviteFriend and BNRequestInviteFriend directly rather than FriendsFrame_InviteOrRequestToJoin,
-- so a full party reports through UIErrorsFrame without touching chat or HelpTip, and Invite Asks to Join applies
-- to Battle.net friends too.
local function InviteBNetGame(game)
  if not game or not game.playerGuid or not game.gameAccountID then return end

  if CanOnlySuggest() and C_PartyInfo.IsPartyFull() then
    UIErrorsFrame:AddExternalErrorMessage(ERR_GROUP_FULL)
    return
  end

  if ns.AsksToJoin() and GetDisplayedInviteType(game.playerGuid) == "REQUEST_INVITE" then
    BNRequestInviteFriend(game.gameAccountID)
  else
    C_BattleNet.InviteFriend(game.gameAccountID)
  end
end

-- Battle.net friends need the account APIs, because a name-based action cannot reach an account that is
-- not on a character of this realm right now. Whisper goes through the cover's Battle.net link, and Add WoW
-- Friend does nothing here: they are already a friend.
function ns.RunBNetAction(action, accountIndex)
  if action ~= "invite" then return end

  InviteBNetGame(FindBNetGameAccount(accountIndex))
end

-- Battle.net links in chat and Battle.net community rows identify a player by account ID rather than a friends
-- list index. Resolve through the friends list first so multi-account friends pick their active WoW character.
function ns.RunBNetAccountAction(action, bnetAccountID)
  if not bnetAccountID then return end

  if action == "invite" then
    local friendIndex = BNGetFriendIndex(bnetAccountID)
    if friendIndex then
      InviteBNetGame(FindBNetGameAccount(friendIndex))
      return
    end
    local info = C_BattleNet.GetAccountInfoByID(bnetAccountID)
    InviteBNetGame(info and info.gameAccountInfo)
  elseif action == "friend" and not BNIsFriend(bnetAccountID) then
    UIErrorsFrame:AddExternalErrorMessage(ADD_WOW_FRIEND .. " works on the target frame.")
  end
end

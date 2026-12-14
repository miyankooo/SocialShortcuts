local _, ns = ...

-- List rows are pooled and handed out again, so each is wrapped once and never fires the action twice.
local hookedFrames = {}

local function HookScriptOnce(frame, script, handler)
  if hookedFrames[frame] then return end

  hookedFrames[frame] = true
  frame:HookScript(script, handler)
end

local function AccessibleName(value)
  if ns.CanAccess(value) and type(value) == "string" and value ~= "" then return value end
end

-- Battle.net friends and WoW Friends (Title friends) share the Battle.net account structure. When a WoW Friend
-- has a character whisper target (ChatFrameUtil.GetCharacterWhisperTargetIfTitleFriend), whisper their character
-- directly; otherwise use their Battle.net account link.
local function BNetWhisperTarget(info)
  if not info or not ns.CanAccess(info.bnetAccountID) or not info.bnetAccountID then return nil end

  if info.friendLevel == Enum.BattleNetFriendLevel.Title then
    local target = AccessibleName(C_BattleNet.GetDefaultTitleWhisperTarget(info.bnetAccountID))
    if target then return target end
  end
  local name = AccessibleName(BNet_GetBNetAccountName(info))
  if name then return name, info.bnetAccountID end
end

-- Chat name links --------------------------------------------------------------------------------

-- Every text that shows a player link calls SetItemRef with the click (ChatFrame.lua,
-- CommunitiesChatFrame.xml), and Blizzard's handler runs first and cannot be cancelled: CHATLINK (Shift)
-- inserts the name or runs a /who, any other left click opens a whisper box (ItemRefHandlers.lua,
-- ItemRefHandlersShared.lua). That box is the Whisper shortcut, there and on the cover's link
-- (Core/Whisper.lua). The post-hook runs Invite or Add WoW Friend after it and leaves the box open: closing
-- it from addon code would taint it.
local function PlayerNameFromLink(link)
  local name = link:match("^player:([^:]+)") or link:match("^playerCommunity:([^:]+)")
  if name and name ~= "" then return name end
end

local function BNetAccountFromLink(link)
  local id = link:match("^BNplayer:[^:]+:(%d+)") or link:match("^BNplayerCommunity:[^:]+:(%d+)")
  return id and tonumber(id)
end

local function OnItemRef(link, _, button)
  if button ~= "LeftButton" or ns.HeldAction() == "whisper" then return end

  -- The action is picked before the link is read, because inside restricted content the link is a secret
  -- that cannot be pattern matched, and PickAction refuses there.
  local action = ns.PickAction()
  if not action then return end

  -- A line kept from restricted content stays secret after the lockdown ends, so its link is checked too.
  if not ns.CanAccess(link) or type(link) ~= "string" then return end

  local name = PlayerNameFromLink(link)
  if name then
    ns.RunAction(action, name)
    return
  end

  local bnetAccountID = BNetAccountFromLink(link)
  if bnetAccountID and not BNIsSelf(bnetAccountID) then
    ns.RunBNetAccountAction(action, bnetAccountID)
  end
end

-- Target frame -----------------------------------------------------------------------------------

-- Unit comparison has restrictions of its own, apart from the chat lockdown: the client refuses a
-- comparison it does not permit and returns a secret for a restricted one, so both are asked before
-- UnitIsUnit.
local function IsOtherPlayer(unit)
  if not UnitIsPlayer(unit) then return false end
  if not C_Secrets.CanCompareUnitTokens(unit, "player") then return false end
  if C_Secrets.ShouldUnitComparisonBeSecret(unit, "player") then return false end
  return not UnitIsUnit(unit, "player")
end

-- The name the cover links while the Whisper key is held over the frame.
local function UnitFrameWhisperName(frame)
  local unit = frame.unit
  if unit and IsOtherPlayer(unit) then return ns.UnitFullName(unit) end
end

local function OnUnitFrameClick(frame, button)
  if button ~= "LeftButton" then return end

  local action = ns.PickAction()
  if not action then return end

  local unit = frame.unit
  if not unit or not IsOtherPlayer(unit) then return end

  if action == "friend" then
    ns.AddFriend(unit)
    return
  end

  -- The name Blizzard's own unit menu would pass for this unit (Core/Names.lua), so Invite gets "First
  -- Surname". The group check is the one Blizzard's menu makes before it offers Request to Join.
  ns.RunAction(action, ns.UnitFullName(unit), UnitInAnyGroup(unit, LE_PARTY_CATEGORY_HOME))
end

-- Focus, target of target, party and raid frames are left out. TargetFrame.totFrame is a child of TargetFrame
-- that overlaps its bottom corner, so it is excluded from TargetFrame's whisper surface.
local function HookTargetFrame()
  if not TargetFrame then return end

  TargetFrame:HookScript("OnClick", OnUnitFrameClick)
  ns.AddWhisperSurface(TargetFrame, UnitFrameWhisperName)
  if TargetFrame.totFrame then ns.ExcludeWhisperRegion(TargetFrame.totFrame) end
end

-- Scrolling lists --------------------------------------------------------------------------------

-- Rows are pooled and re-initialised as the list scrolls, so the wrapper goes on the rows the scroll box
-- already holds and then on each row as it is handed out, and each row becomes a whisper surface clipped to
-- the scroll box. Lists also hand out plain Frame rows (dividers, spacers and headers), which may have no
-- OnClick to hook and whose resolver returns nil. A list whose clicks arrive another way passes no script.
local function AttachList(scrollBox, whisperName, script, handler)
  if not scrollBox then return end

  local function PrepareRow(frame)
    if script and frame:HasScript(script) then HookScriptOnce(frame, script, handler) end
    ns.AddWhisperSurface(frame, whisperName, scrollBox)
  end

  if scrollBox:HasView() then scrollBox:ForEachFrame(PrepareRow) end
  ScrollUtil.AddInitializedFrameCallback(scrollBox, function(_, frame) PrepareRow(frame) end, ns)
end

-- Modern Social UI friends list (SocialUIFrame.FriendsList.ScrollBox). InitializeCardButton replaces OnClick on
-- every refresh (FriendsListTemplates.lua), so OnMouseUp with upInside survives recycling.
local function SocialFriendWhisperName(frame)
  local data = frame.elementData
  local info = data and data.accountInfo
  if not info or not info.bnetAccountID then return nil end

  return BNetWhisperTarget(C_BattleNet.GetAccountInfoByID(info.bnetAccountID) or info)
end

local function OnSocialFriendMouseUp(frame, button, upInside)
  if button ~= "LeftButton" or not upInside then return end

  local data = frame.elementData
  local info = data and data.accountInfo
  if not info or not info.bnetAccountID then return end

  local action = ns.PickAction()
  if not action then return end

  ns.RunBNetAccountAction(action, info.bnetAccountID)
end

-- Legacy friends list (FriendsListFrame.ScrollBox).
local function FriendWhisperName(frame)
  if frame.buttonType == FRIENDS_BUTTON_TYPE_WOW then
    local info = C_FriendList.GetFriendInfoByIndex(frame.id)
    return info and AccessibleName(info.name)
  elseif frame.buttonType == FRIENDS_BUTTON_TYPE_BNET then
    return BNetWhisperTarget(C_BattleNet.GetFriendAccountInfo(frame.id))
  end
end

local function OnFriendsListClick(frame, button)
  if button ~= "LeftButton" then return end
  if frame.buttonType ~= FRIENDS_BUTTON_TYPE_WOW and frame.buttonType ~= FRIENDS_BUTTON_TYPE_BNET then return end

  local action = ns.PickAction()
  if not action then return end

  if frame.buttonType == FRIENDS_BUTTON_TYPE_WOW then
    if action ~= "invite" then return end
    local info = C_FriendList.GetFriendInfoByIndex(frame.id)
    local name = info and AccessibleName(info.name)
    if name then ns.RunAction(action, name) end
  elseif frame.buttonType == FRIENDS_BUTTON_TYPE_BNET then
    ns.RunBNetAction(action, frame.id)
  end
end

-- Recent Allies (both SocialUIFrame.RecentAlliesList and legacy RecentAlliesFrame.List). Both views replace
-- OnClick in their row initializer (Blizzard_RecentAlliesTemplates.lua), so OnMouseUp with upInside survives.
local function RecentAllyWhisperName(frame)
  local data = frame.elementData
  return data and data.characterData and AccessibleName(data.characterData.fullName)
end

local function OnRecentAllyMouseUp(frame, button, upInside)
  if button ~= "LeftButton" or not upInside then return end

  local data = frame.elementData
  if not data or not data.characterData then return end

  local action = ns.PickAction()
  if not action then return end

  local name = AccessibleName(data.characterData.fullName)
  if name then ns.RunAction(action, name) end
end

local function IsSelfName(name)
  local myName = ns.UnitFullName("player")
  return name == myName or name == GetUnitName("player")
end

local function WhoWhisperName(frame)
  local info = frame.index and C_FriendList.GetWhoInfo(frame.index)
  local name = info and AccessibleName(info.fullName)
  if name and not IsSelfName(name) then return name end
end

-- Who rows register RightButtonUp only (WhoList.xml) and overwrite OnClick on every pass (WhoList.lua), so
-- OnMouseUp with upInside catches left clicks and survives recycling.
local function OnWhoListMouseUp(frame, button, upInside)
  if button ~= "LeftButton" or not upInside or not frame.index then return end

  local action = ns.PickAction()
  if not action then return end

  local info = C_FriendList.GetWhoInfo(frame.index)
  local name = info and AccessibleName(info.fullName)
  if name and not IsSelfName(name) then ns.RunAction(action, name) end
end

-- Query fresh listing info with access checks because GetSearchResultInfo leaves secret booleans on Browse rows during lockdown.
local function BrowseResultInfo(frame)
  if not ns.CanAccess(frame.resultID) or not frame.resultID then return nil end

  local info = C_LFGList.GetSearchResultInfo(frame.resultID)
  if not info then return nil end
  if not ns.CanAccess(info.isDelisted) or info.isDelisted then return nil end
  if not ns.CanAccess(info.hasSelf) or info.hasSelf then return nil end
  return info
end

local function BrowseWhisperName(frame)
  local info = BrowseResultInfo(frame)
  return info and AccessibleName(info.leaderName)
end

local function OnBrowseEntryClick(frame, button)
  if button ~= "LeftButton" then return end

  local action = ns.PickAction()
  if not action then return end

  local info = BrowseResultInfo(frame)
  local leader = info and AccessibleName(info.leaderName)
  if not leader then return end
  if action ~= "invite" then
    ns.RunAction(action, leader)
    return
  end
  if not ns.CanAccess(info.numMembers) or type(info.numMembers) ~= "number" then return end

  -- Blizzard's own entry menu offers Invite only on a one-member listing while the player may invite
  -- (Blizzard_LFGVanilla_Browse.lua), and the shortcut runs that same function. Past it, a one-member
  -- listing can only mean a group without lead, so Invite suggests, and a group listing gets a join request
  -- while Invite asks to join. Anything else says so where the menu greys the button out.
  local _, invite = LFGBrowseUtil_GetInviteActionForResult(frame.resultID)
  local grouped = info.numMembers > 1
  if invite then
    invite()
  elseif not grouped or ns.AsksToJoin() then
    ns.RunAction("invite", leader, grouped)
  else
    UIErrorsFrame:AddExternalErrorMessage("Invite isn't available for this listing.")
  end
end

-- A Battle.net community lists accounts rather than characters, so whispers use a Battle.net link and invites
-- resolve through their Battle.net account ID. Guilds and character communities use the character name.
local function IsBattleNetClub(memberList)
  local clubInfo = memberList and memberList:GetSelectedClubInfo()
  return clubInfo ~= nil and clubInfo.clubType == Enum.ClubType.BattleNet
end

local function GuildWhisperName(entry)
  if entry.isInvitation or not entry.GetMemberInfo then return nil end

  local info = entry:GetMemberInfo()
  if not info or info.isSelf then return nil end

  local name = AccessibleName(info.name)
  if not name then return nil end
  if IsBattleNetClub(entry:GetMemberList()) then
    if ns.CanAccess(info.bnetAccountId) and info.bnetAccountId then
      return name, info.bnetAccountId
    end
    return nil
  end
  return name
end

local function OnGuildMemberClick(memberList, entry, button)
  if button ~= "LeftButton" or not entry or entry.isInvitation then return end

  local info = entry:GetMemberInfo()
  if not info or info.isSelf then return end

  local action = ns.PickAction()
  if not action then return end

  if IsBattleNetClub(memberList) then
    if ns.CanAccess(info.bnetAccountId) and info.bnetAccountId then
      ns.RunBNetAccountAction(action, info.bnetAccountId)
    end
    return
  end

  local name = AccessibleName(info.name)
  if name then ns.RunAction(action, name) end
end

local function ApplicantWhisperName(entry)
  return entry.Info and AccessibleName(entry.Info.name)
end

local function OnApplicantMouseUp(entry, button, upInside)
  if button ~= "LeftButton" or not upInside or not entry.Info then return end

  local action = ns.PickAction()
  if not action then return end

  local name = AccessibleName(entry.Info.name)
  if name then ns.RunAction(action, name) end
end

-- Install ----------------------------------------------------------------------------------------

-- Hooks go in at file load rather than login, so no frame the client sets up in between is missed.
hooksecurefunc("SetItemRef", OnItemRef)

HookTargetFrame()

-- Modern Social UI (Friends and Recent Allies tabs).
EventUtil.ContinueOnAddOnLoaded("Blizzard_SocialUI", function()
  if not SocialUIFrame then return end
  if SocialUIFrame.FriendsList then
    AttachList(SocialUIFrame.FriendsList.ScrollBox, SocialFriendWhisperName, "OnMouseUp", OnSocialFriendMouseUp)
  end
  if SocialUIFrame.RecentAlliesList then
    AttachList(SocialUIFrame.RecentAlliesList.ScrollBox, RecentAllyWhisperName, "OnMouseUp", OnRecentAllyMouseUp)
  end
end)

-- Legacy FriendsFrame (Friends and Recent Allies tabs).
EventUtil.ContinueOnAddOnLoaded("Blizzard_FriendsFrame", function()
  if FriendsListFrame then
    AttachList(FriendsListFrame.ScrollBox, FriendWhisperName, "OnClick", OnFriendsListClick)
  end
  if RecentAlliesFrame and RecentAlliesFrame.List then
    AttachList(RecentAlliesFrame.List.ScrollBox, RecentAllyWhisperName, "OnMouseUp", OnRecentAllyMouseUp)
  end
end)

-- Group Finder (Browse and Who tabs). Browse rows bind their click through a global entry point.
EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", function()
  if LFGWhoListFrame then
    AttachList(LFGWhoListFrame.ScrollBox, WhoWhisperName, "OnMouseUp", OnWhoListMouseUp)
  end
  if LFGBrowseFrame then
    AttachList(LFGBrowseFrame.ScrollBox, BrowseWhisperName)
    hooksecurefunc("LFGBrowseSearchEntry_OnClick", OnBrowseEntryClick)
  end
end)

-- Guild and Community rosters share CommunitiesFrame.MemberList, and every row click funnels through one call.
EventUtil.ContinueOnAddOnLoaded("Blizzard_Communities", function()
  if not CommunitiesFrame then return end
  if CommunitiesFrame.MemberList then
    AttachList(CommunitiesFrame.MemberList.ScrollBox, GuildWhisperName)
    hooksecurefunc(CommunitiesFrame.MemberList, "OnClubMemberButtonClicked", OnGuildMemberClick)
  end
  if CommunitiesFrame.ApplicantList then
    AttachList(CommunitiesFrame.ApplicantList.ScrollBox, ApplicantWhisperName, "OnMouseUp", OnApplicantMouseUp)
  end
end)

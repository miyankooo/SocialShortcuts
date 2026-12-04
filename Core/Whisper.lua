local _, ns = ...

-- Whisper opens Blizzard's own chat box, and only Blizzard's own code may open it. Opened from addon code, by
-- ChatFrameUtil.SendTell or FCF_OpenTemporaryWindow, the box, its window and the tab carry the addon's taint
-- until /reload: they write ACTIVE_CHAT_EDIT_BOX, the box's chat type and the window's private message lists
-- (ChatFrameUtil.lua, FloatingChatFrame.lua). Chat then fails on every secret line inside restricted content,
-- as 2.2.0's whisper tab did 45 times in one battleground (2026-12-03, "string conversion on a secret string
-- value").
--
-- A click on a player link stays in Blizzard's code all the way: the OnHyperlinkClick that Blizzard's XML sets
-- on InlineHyperlinkFrameTemplate runs InlineHyperlinkFrame_OnClick, SetItemRef and HandlePlayerLink
-- (UIPanelTemplatesShared.lua, ItemRefHandlers.lua), which open the box as a name clicked in chat does, with no
-- modifier check before it. So while the Whisper key alone is held over a player's frame or list row, a cover
-- lies on it whose whole face is that player's link, and the click lands on the link. SuperSocial's Whisper
-- button runs the same pattern untainted, confirmed with taintLog 1 on 1.60.1. A Battle.net friend or community
-- member gets Blizzard's Battle.net link, whose handler opens a Battle.net whisper (ItemRefHandlersShared.lua)
-- or routes a WoW Friend to a character whisper (ChatFrameUtil.lua). A name in chat needs no cover: a
-- left-click there is already Blizzard's whisper.

local surfaces = {}
local excluded = {}

-- resolve(frame) returns the player's name, or a Battle.net account name and its account ID, or nil while the
-- frame shows no one to whisper. clip is an optional container (such as a ScrollBox) whose visible bounds clamp
-- partially scrolled rows so the cover never extends onto headers or adjacent controls.
function ns.AddWhisperSurface(frame, resolve, clip)
  if not frame or surfaces[frame] then return end

  surfaces[frame] = { resolve = resolve, clip = clip }
end

-- Excludes a child frame (such as TargetFrame.totFrame) so hovering it neither walks up into its parent surface
-- nor keeps the parent's cover active over the overlapping corner.
function ns.ExcludeWhisperRegion(frame)
  if frame then excluded[frame] = true end
end

-- The cover sits one strata above its surface, a few levels up: in its own strata it drew behind the target
-- frame's parts and lost the mouse to them, ten levels above the frame (seen on 1.60.1, 2026-12-04). Parents
-- walked from the region under the cursor stop at a surface, an excluded frame or after a few steps.
local COVER_LEVELS = 10
local STRATA_ABOVE = {
  BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
  FULLSCREEN = "FULLSCREEN_DIALOG", FULLSCREEN_DIALOG = "TOOLTIP",
}
local MAX_FRAME_LEVEL = 10000
local SEARCH_DEPTH = 8

local cover = CreateFrame("Frame", nil, UIParent, "InlineHyperlinkFrameTemplate")
cover:Hide()
cover:EnableMouse(true)
cover:SetClipsChildren(true)
-- The template's hover handlers show a tooltip for the link, which no one can see.
cover:SetScript("OnHyperlinkEnter", nil)
cover:SetScript("OnHyperlinkLeave", nil)

-- A link catches clicks on its own text only, so the cover is filled with clear copies of it in Game15Font
-- (GameFonts.xml, 15 px tall, shorter than every list row including 20 px guild roster rows). Wide letters plus
-- narrow letters fill within a few pixels of the right edge without overflowing onto neighbouring rows or scroll
-- bars, and the final line anchors to the bottom edge so glyphs never hang past the row below.
local WIDE_LETTER = "M"
local THIN_LETTER = "i"
local lines = {}
local wideWidth, thinWidth, lineHeight

local function Measure()
  if lineHeight then return end

  local probe = cover:CreateFontString(nil, "OVERLAY", "Game15Font")
  probe:SetText(WIDE_LETTER)
  wideWidth = math.max(1, probe:GetStringWidth())
  lineHeight = math.max(1, probe:GetStringHeight())
  probe:SetText(THIN_LETTER)
  thinWidth = math.max(1, probe:GetStringWidth())
  probe:Hide()
end

local function Line(index)
  local line = lines[index]
  if not line then
    line = cover:CreateFontString(nil, "OVERLAY", "Game15Font")
    line:SetAlpha(0)
    lines[index] = line
  end
  return line
end

local function Fill(width, height, name, accountID)
  Measure()
  local textScale = height < lineHeight and math.max(0.25, height / lineHeight) or 1
  local scaledWide = math.max(1, wideWidth * textScale)
  local scaledThin = math.max(1, thinWidth * textScale)
  local wideCount = math.floor(width / scaledWide)
  local thinCount = math.floor((width - wideCount * scaledWide) / scaledThin)
  local letters = WIDE_LETTER:rep(wideCount) .. THIN_LETTER:rep(thinCount)
  if letters == "" then letters = THIN_LETTER end

  local link = accountID and GetBNPlayerLink(name, letters, accountID) or GetPlayerLink(name, letters)
  local count = textScale < 1 and 1 or math.max(1, math.ceil(height / lineHeight))
  for index = 1, count do
    local line = Line(index)
    line:SetTextScale(textScale)
    line:ClearAllPoints()
    if index == count and count > 1 then
      line:SetPoint("BOTTOMLEFT", 0, 0)
    else
      line:SetPoint("TOPLEFT", 0, -(index - 1) * lineHeight)
    end
    line:SetText(link)
    line:Show()
  end
  for index = count + 1, #lines do lines[index]:Hide() end
end

local current, coverStrata, coverLevel, coverName, coverAccount, coverWidth, coverHeight

local function HideCover()
  cover:Hide()
  current, coverName, coverAccount = nil, nil, nil
end

local function ScreenRect(frame, coverScale)
  local left, bottom, width, height = frame:GetRect()
  if not left or not ns.CanAccess(left) then return nil end

  local scale = frame:GetEffectiveScale() / coverScale
  local scaledLeft, scaledBottom = left * scale, bottom * scale
  return scaledLeft, scaledBottom, scaledLeft + width * scale, scaledBottom + height * scale
end

-- The cover takes the surface's place on screen without being anchored to it: the target frame is protected, and
-- a frame anchored to one joins its restricted anchor family. It is placed again on every update, so it follows a
-- frame that moves or a row that scrolls, and updates its strata or level if a top-level window raises itself.
local function ShowCover(surface, name, accountID)
  local coverScale = cover:GetEffectiveScale()
  local left, bottom, right, top = ScreenRect(surface, coverScale)
  if not left then return false end

  local clip = surfaces[surface].clip
  if clip then
    local clipLeft, clipBottom, clipRight, clipTop = ScreenRect(clip, coverScale)
    if not clipLeft then return false end
    left = math.max(left, clipLeft)
    bottom = math.max(bottom, clipBottom)
    right = math.min(right, clipRight)
    top = math.min(top, clipTop)
  end

  local width, height = right - left, top - bottom
  if width < 1 or height < 1 then return false end

  local rawStrata = surface:GetFrameStrata()
  local strata = STRATA_ABOVE[rawStrata] or rawStrata
  local level = math.min(surface:GetFrameLevel() + COVER_LEVELS, MAX_FRAME_LEVEL)
  if strata ~= coverStrata then
    cover:SetFrameStrata(strata)
    coverStrata = strata
  end
  if level ~= coverLevel then
    cover:SetFrameLevel(level)
    coverLevel = level
  end
  current = surface

  cover:ClearAllPoints()
  cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
  cover:SetSize(width, height)

  -- A scrolled list hands its row to another player and a window can be resized, so the link is rebuilt
  -- whenever the name or the rounded size changes.
  local roundedWidth = math.floor(width + 0.5)
  local roundedHeight = math.floor(height + 0.5)
  if name ~= coverName or accountID ~= coverAccount
    or roundedWidth ~= coverWidth or roundedHeight ~= coverHeight then
    Fill(width, height, name, accountID)
    coverName, coverAccount = name, accountID
    coverWidth, coverHeight = roundedWidth, roundedHeight
  end
  cover:Show()
  return true
end

local function SurfaceAt(region)
  for _ = 1, SEARCH_DEPTH do
    if not region or region:IsForbidden() or excluded[region] then return nil end
    if surfaces[region] then return region end
    region = region:GetParent()
  end
end

-- The client names the line under the cursor as the focus once the mouse is on a link, rather than the cover
-- (seen on 1.60.1, 2026-12-04), so a line counts as the cover.
local function OnCover(region)
  return region == cover or (not region:IsForbidden() and region:GetParent() == cover)
end

local function IsExcludedUnderCursor()
  for frame in pairs(excluded) do
    if frame:IsVisible() and frame:IsMouseOver() then return true end
  end
  return false
end

-- While the cover lies on a surface the cursor rests on the cover, which the client can also report as no
-- focus at all, so the surface stays while the cursor is inside it (and inside its scroll viewport, and off any
-- excluded region). Any other focus is a frame of its own and is looked up.
local function SurfaceUnderCursor()
  local focus = GetMouseFoci()[1]
  if focus and not OnCover(focus) then return SurfaceAt(focus) end
  if not current or not current:IsVisible() or not current:IsMouseOver() then return nil end

  local clip = surfaces[current].clip
  if clip and (not clip:IsVisible() or not clip:IsMouseOver()) then return nil end
  if IsExcludedUnderCursor() then return nil end
  return current
end

-- The cover follows the cursor only while the Whisper key alone is held, and never inside restricted content,
-- where names are secret and the shortcuts are off (Core/Config.lua, ns.PickAction).
local tracker = CreateFrame("Frame")

local function Track()
  if ns.HeldAction() ~= "whisper" or C_ChatInfo.InChatMessagingLockdown() then
    tracker:SetScript("OnUpdate", nil)
    HideCover()
    return
  end

  local surface = SurfaceUnderCursor()
  local name, accountID
  if surface and surface:IsVisible() then name, accountID = surfaces[surface].resolve(surface) end
  if not ns.CanAccess(name) or type(name) ~= "string" or name == "" then name = nil end
  if accountID ~= nil and not ns.CanAccess(accountID) then name = nil end
  if not (name and ShowCover(surface, name, accountID)) then HideCover() end
end

-- The key press shows the cover at once, so a click right after it already lands on the link.
tracker:RegisterEvent("MODIFIER_STATE_CHANGED")
tracker:SetScript("OnEvent", function()
  if ns.HeldAction() == "whisper" then tracker:SetScript("OnUpdate", Track) end
  Track()
end)

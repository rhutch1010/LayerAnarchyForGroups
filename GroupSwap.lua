-- LayerAnarchyGroups: Group roster snapshot, hardware-safe disband engine, and raid-aware post-swap re-invite
local _, LA = ...
local L = LA.L

local GroupSwap = {}
LA.GroupSwap = GroupSwap

local SAVED_TTL = 15 * 60
local INVITE_STAGGER = 0.35
local SAFETY_CONFIRM_FOR = 6

-- phases: nil | "disbanding" | "swapping" | "settling" | "bounced" | "reinviting"
local phase = nil
local notLeader = false
local kickBlocked = false
local pendingTarget = nil
local disbandTriggeredSwap = false
local preWhoPending = false
local preWhoTimer = nil
local settleUntil = 0
local settleTimer = nil
local reinviteStartedAt = 0
local inviteTimers = {}
local safetyUntil = 0
local safetyTarget = nil
local safetySummary = nil

local NOTICE = { text = "", tone = "swap", buttons = {} }

local function isSafetyConfirming()
    return safetyUntil > GetTime()
end

local function clearSafetyConfirm()
    safetyUntil = 0
    safetyTarget = nil
    safetySummary = nil
end

local function cancelPreWhoTimer()
    if preWhoTimer and preWhoTimer.Cancel then
        preWhoTimer:Cancel()
    end
    preWhoTimer = nil
    preWhoPending = false
end

local function cancelSettleTimer()
    if settleTimer and settleTimer.Cancel then
        settleTimer:Cancel()
    end
    settleTimer = nil
    settleUntil = 0
end

local function cancelInviteTimers()
    cancelSettleTimer()
    for i = #inviteTimers, 1, -1 do
        local t = inviteTimers[i]
        if t and t.Cancel then
            t:Cancel()
        end
        inviteTimers[i] = nil
    end
end

local function safeUnitFullName(unit)
    if not UnitExists(unit) then
        return nil
    end
    if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
        local ok, isSecret = pcall(C_Secrets.ShouldUnitIdentityBeSecret, unit)
        if ok and isSecret then
            return nil
        end
    end
    -- Blizzard's UnitPopup uses GetUnitName(unit, true): "Name" on same realm, "Name-Realm" cross-realm
    local kickName = LA.Safe(GetUnitName(unit, true))
    local shortName = LA.Safe(UnitName(unit))
    local name, realm = UnitFullName(unit)
    name = LA.Safe(name) or shortName
    realm = LA.Safe(realm)
    if not name or name == "" then
        return nil
    end
    local inviteName = kickName
    if not inviteName or inviteName == "" then
        if realm and realm ~= "" then
            inviteName = name .. "-" .. realm:gsub("%s+", "")
        else
            inviteName = name
        end
    end
    return inviteName, shortName or LA.Bare(inviteName)
end

local function getOtherMembers()
    local list, seen = {}, {}
    local me = LA.MyKey()

    if IsInRaid() then
        local n = GetNumGroupMembers()
        for i = 1, n do
            local unit = "raid" .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                local full, short = safeUnitFullName(unit)
                local key = LA.NameKey(full)
                if full and key and key ~= me and not seen[key] then
                    seen[key] = true
                    list[#list + 1] = { name = full, short = short or LA.Bare(full), key = key, status = "pending" }
                end
            end
        end
    elseif IsInGroup() then
        local n = math.max(GetNumSubgroupMembers and GetNumSubgroupMembers() or 4, 4)
        for i = 1, n do
            local unit = "party" .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                local full, short = safeUnitFullName(unit)
                local key = LA.NameKey(full)
                if full and key and key ~= me and not seen[key] then
                    seen[key] = true
                    list[#list + 1] = { name = full, short = short or LA.Bare(full), key = key, status = "pending" }
                end
            end
        end
    end
    return list
end

local function unitHazard(unit, myZone)
    if UnitIsConnected and LA.Safe(UnitIsConnected(unit)) == false then
        return L.GROUP_WARN_OFFLINE
    end
    if UnitAffectingCombat and LA.Safe(UnitAffectingCombat(unit)) == true then
        return L.GROUP_WARN_COMBAT
    end
    if UnitIsDeadOrGhost and LA.Safe(UnitIsDeadOrGhost(unit)) == true then
        if not (UnitIsFeignDeath and LA.Safe(UnitIsFeignDeath(unit)) == true) then
            return L.GROUP_WARN_DEAD
        end
    end
    if UnitOnTaxi and LA.Safe(UnitOnTaxi(unit)) == true then
        return L.GROUP_WARN_FLYING
    end
    if myZone and C_Map and C_Map.GetBestMapForUnit then
        local raw = LA.Safe(C_Map.GetBestMapForUnit(unit))
        local uZone = raw and LA.ZoneOf and LA.ZoneOf(raw)
        if uZone and uZone ~= myZone then
            return L.GROUP_WARN_ZONE
        end
    end
    return nil
end

local function scanGroupHazards()
    local hazards, seen = {}, {}
    local me = LA.MyKey()
    local myZone = LA.ZoneMapID and LA.ZoneMapID() or nil

    if UnitAffectingCombat and LA.Safe(UnitAffectingCombat("player")) == true then
        hazards[#hazards + 1] = { short = L.GROUP_WARN_YOU, reason = L.GROUP_WARN_COMBAT }
    end

    local inRaid = IsInRaid()
    local prefix = inRaid and "raid" or "party"
    local count = inRaid and GetNumGroupMembers() or math.max(GetNumSubgroupMembers and GetNumSubgroupMembers() or 4, 4)

    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local full, short = safeUnitFullName(unit)
            local key = LA.NameKey(full)
            if full and key and key ~= me and not seen[key] then
                seen[key] = true
                local reason = unitHazard(unit, myZone)
                if reason then
                    hazards[#hazards + 1] = { short = short or LA.Bare(full), reason = reason }
                end
            end
        end
    end
    return hazards
end

local function formatHazardSummary(hazards)
    if #hazards == 0 then
        return ""
    end
    if #hazards == 1 then
        return string.format(L.GROUP_WARN_ONE, hazards[1].short, hazards[1].reason)
    end
    local reasons, seenReason = {}, {}
    for i = 1, #hazards do
        local r = hazards[i].reason
        if not seenReason[r] then
            seenReason[r] = true
            reasons[#reasons + 1] = r
        end
    end
    local reasonText
    if #reasons <= 2 then
        reasonText = table.concat(reasons, ", ")
    else
        reasonText = reasons[1] .. ", " .. reasons[2] .. "..."
    end
    return string.format(L.GROUP_WARN_MANY, #hazards, reasonText)
end

local function formatHazardDetails(hazards)
    local parts = {}
    local limit = math.min(#hazards, 6)
    for i = 1, limit do
        parts[i] = hazards[i].short .. " (" .. hazards[i].reason .. ")"
    end
    local text = table.concat(parts, ", ")
    if #hazards > limit then
        text = text .. " +" .. (#hazards - limit)
    end
    return text
end

local function getSaved()
    if not LA.char or type(LA.char.savedGroup) ~= "table" then
        return nil
    end
    local sg = LA.char.savedGroup
    if type(sg.members) ~= "table" or #sg.members == 0 then
        LA.char.savedGroup = nil
        return nil
    end
    if type(sg.savedAt) == "number" and (time() - sg.savedAt) > SAVED_TTL then
        LA.char.savedGroup = nil
        return nil
    end
    return sg
end

local function counts(sg)
    if not sg then
        return 0, 0, 0
    end
    local total, joined = #sg.members, 0
    for i = 1, total do
        if sg.members[i].status == "joined" then
            joined = joined + 1
        end
    end
    return total, joined, total - joined
end

local function remainingNamesText(sg, maxNames)
    if not sg then
        return ""
    end
    local names = {}
    local limit = maxNames or 3
    for i = 1, #sg.members do
        local m = sg.members[i]
        if m.status ~= "joined" then
            local suffix = ""
            if m.status == "in_group" then
                suffix = " (grouped)"
            elseif m.status == "offline" then
                suffix = " (offline)"
            end
            names[#names + 1] = (m.short or m.name) .. suffix
        end
    end
    if #names <= limit then
        return table.concat(names, ", ")
    end
    local shown = {}
    for i = 1, limit do
        shown[i] = names[i]
    end
    return table.concat(shown, ", ") .. " +" .. (#names - limit)
end

local function syncJoined()
    local sg = getSaved()
    if not sg then
        return 0, 0, 0
    end
    local present = {}
    local others = getOtherMembers()
    for i = 1, #others do
        present[others[i].key] = true
    end
    for i = 1, #sg.members do
        local m = sg.members[i]
        if present[m.key] then
            m.status = "joined"
        elseif m.status == "joined" then
            m.status = "pending"
        end
    end
    return counts(sg)
end

local function needsRaidConversion(sg)
    if not sg then
        return false
    end
    local wantRaid = sg.wasRaid or (#sg.members > 4)
    if not wantRaid or IsInRaid() then
        return false
    end
    return IsInGroup() and GetNumGroupMembers() >= 2
end

local function inviteOne(m)
    if not m or m.status == "joined" then
        return false
    end
    if C_PartyInfo and C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then
        return false
    end
    local ok = false
    if C_PartyInfo and C_PartyInfo.InviteUnit then
        ok = pcall(C_PartyInfo.InviteUnit, m.name)
    elseif InviteUnit then
        ok = pcall(InviteUnit, m.name)
    end
    if ok then
        m.status = "invited"
        return true
    end
    m.status = "failed"
    return false
end

local function convertToRaid()
    if IsInRaid() then
        return true
    end
    if not IsInGroup() or GetNumGroupMembers() < 2 then
        return false
    end
    if C_PartyInfo and C_PartyInfo.ConvertToRaid then
        return pcall(C_PartyInfo.ConvertToRaid)
    elseif ConvertToRaid then
        return pcall(ConvertToRaid)
    end
    return false
end

local function announceDisband()
    if not LA.Setting("groupAnnounce") or not IsInGroup() then
        return
    end
    local chatType = IsInRaid() and "RAID" or "PARTY"
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        pcall(C_ChatInfo.SendChatMessage, L.GROUP_ANNOUNCE, chatType)
    elseif SendChatMessage then
        pcall(SendChatMessage, L.GROUP_ANNOUNCE, chatType)
    end
end

local function stepDisband(forceLeave)
    if not IsInGroup() then
        return "solo", 0
    end
    local n = GetNumGroupMembers()
    if n <= 2 and not IsInRaid() then
        if C_PartyInfo and C_PartyInfo.LeaveParty then
            pcall(C_PartyInfo.LeaveParty)
        elseif LeaveParty then
            pcall(LeaveParty)
        end
        return "leaving", 0
    end

    if not UnitIsGroupLeader("player") or kickBlocked then
        if forceLeave then
            if C_PartyInfo and C_PartyInfo.LeaveParty then
                pcall(C_PartyInfo.LeaveParty)
            elseif LeaveParty then
                pcall(LeaveParty)
            end
            return "leaving", n - 1
        end
        return kickBlocked and "blocked" or "not_leader", n - 1
    end

    local others = getOtherMembers()
    if #others == 0 then
        if C_PartyInfo and C_PartyInfo.LeaveParty then
            pcall(C_PartyInfo.LeaveParty)
        elseif LeaveParty then
            pcall(LeaveParty)
        end
        return "leaving", 0
    end

    -- Attempt to uninvite all remaining members in one click using GetUnitName(unit, true).
    -- If Forever only processes one per hardware event, remaining members stay in the group
    -- and subsequent clicks on Kick (N) remove the rest.
    LA.Print(string.format(L.GROUP_PRINT_KICKING, #others))
    local uninviteFn = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
    for i = #others, 1, -1 do
        local target = others[i]
        LA.Log("groupswap", "uninvite", target.name)
        if uninviteFn then
            local ok, err = pcall(uninviteFn, target.name)
            if not ok then
                LA.Log("error", "uninvite", target.name, err)
                LA.Print(string.format(L.GROUP_PRINT_KICK_ERR, target.short, tostring(err)))
            end
        end
    end

    return "kicked_batch", #others
end

local function beginRealSwap()
    if disbandTriggeredSwap then
        return
    end
    cancelPreWhoTimer()
    disbandTriggeredSwap = true
    phase = "swapping"
    notLeader = false
    local rec = pendingTarget
    pendingTarget = nil
    LA.Log("groupswap", "disbanded -> starting swap")
    if rec and LA.Swap.StartTargeted then
        LA.Swap.StartTargeted(rec)
    else
        LA.Swap.Start()
    end
    LA.Refresh()
end

-- Pre-warm LayerSwap's /who query inside the user's hardware click (C_FriendList.SendWho
-- cannot run later from an async GROUP_LEFT timer; Net_LayerSwap caches who.last for 10s).
local function preWarmWho()
    if not LA.Who then
        return
    end
    local zone = LA.ZoneMapID and LA.ZoneMapID()
    if not zone then
        return
    end
    cancelPreWhoTimer()
    preWhoPending = true
    LA.Who(zone, function()
        preWhoPending = false
        if preWhoTimer and preWhoTimer.Cancel then
            preWhoTimer:Cancel()
        end
        preWhoTimer = nil
        if phase == "disbanding" and not IsInGroup() then
            beginRealSwap()
        end
    end)
    -- Safety cap so we never stall waiting on /who if it is on cooldown or slow
    preWhoTimer = C_Timer.NewTimer(1.5, function()
        preWhoTimer = nil
        preWhoPending = false
        if phase == "disbanding" and not IsInGroup() then
            beginRealSwap()
        end
    end)
end

local function scheduleSwapAfterDisband()
    if phase ~= "disbanding" or IsInGroup() or disbandTriggeredSwap then
        return
    end
    if preWhoPending then
        -- Wait briefly for pre-warmed /who results to populate who.last (capped by preWhoTimer)
        return
    end
    C_Timer.After(0.35, function()
        if phase == "disbanding" and not IsInGroup() then
            beginRealSwap()
        end
    end)
end

function GroupSwap.IsInstanceGroup()
    local cat = _G.LE_PARTY_CATEGORY_INSTANCE
    return cat ~= nil and IsInGroup(cat)
end

function GroupSwap.IsBusy()
    return phase ~= nil
end

function GroupSwap.HasSaved()
    local sg = getSaved()
    if not sg then
        return false
    end
    local _, _, rem = counts(sg)
    return rem > 0
end

function GroupSwap.Clear(silent)
    cancelPreWhoTimer()
    cancelInviteTimers()
    clearSafetyConfirm()
    phase = nil
    notLeader = false
    kickBlocked = false
    pendingTarget = nil
    disbandTriggeredSwap = false
    if LA.char then
        LA.char.savedGroup = nil
    end
    if not silent then
        LA.Flash(L.GROUP_FLASH_CLEARED, nil, 4, "idle")
    else
        LA.Refresh()
    end
end

function GroupSwap.Cancel()
    cancelPreWhoTimer()
    cancelInviteTimers()
    clearSafetyConfirm()
    phase = nil
    notLeader = false
    kickBlocked = false
    pendingTarget = nil
    disbandTriggeredSwap = false
    LA.Refresh()
end

function GroupSwap.Reinvite(fromClick)
    local sg = getSaved()
    if not sg then
        if fromClick then
            LA.Flash(L.GROUP_FLASH_NONE, nil, 4, "fail")
        end
        return
    end

    cancelInviteTimers()
    local total, _, rem = syncJoined()
    if rem == 0 then
        LA.Print(string.format(L.GROUP_PRINT_RESTORED, total))
        GroupSwap.Clear(true)
        LA.Flash(string.format(L.GROUP_FLASH_RESTORED, total), nil, 6, "swap")
        return
    end

    phase = "reinviting"
    reinviteStartedAt = GetTime()
    if fromClick and needsRaidConversion(sg) then
        if convertToRaid() then
            LA.Print(L.GROUP_PRINT_CONVERT_RAID)
        end
    end

    local pending = {}
    for i = 1, #sg.members do
        if sg.members[i].status ~= "joined" then
            pending[#pending + 1] = sg.members[i]
        end
    end

    local wantRaid = (sg.wasRaid or (#sg.members > 4)) and not IsInRaid()
    local maxBatch = #pending
    if wantRaid then
        local curSize = IsInGroup() and GetNumGroupMembers() or 1
        local freeSlots = math.max(0, 5 - curSize)
        if maxBatch > freeSlots then
            maxBatch = freeSlots
        end
    end

    for i = 1, maxBatch do
        local m = pending[i]
        if i == 1 or fromClick then
            inviteOne(m)
        else
            local delay = (i - 1) * INVITE_STAGGER
            local t = C_Timer.NewTimer(delay, function()
                if getSaved() and phase == "reinviting" then
                    inviteOne(m)
                    LA.Refresh()
                end
            end)
            inviteTimers[#inviteTimers + 1] = t
        end
    end

    LA.Refresh()
end

function GroupSwap.Start(targetRec)
    if GroupSwap.IsInstanceGroup() then
        clearSafetyConfirm()
        LA.Flash(L.GROUP_ERR_INSTANCE_GROUP, nil, 4, "fail")
        return true
    end

    if not UnitIsGroupLeader("player") then
        clearSafetyConfirm()
        LA.Flash(L.GROUP_ERR_NOT_LEADER, nil, 4, "fail")
        return true
    end

    local others = getOtherMembers()
    if #others == 0 then
        clearSafetyConfirm()
        return false
    end

    local targetKey = targetRec or false
    local alreadyConfirmed = isSafetyConfirming() and (safetyTarget == targetKey)
    clearSafetyConfirm()

    if LA.Setting("groupSafetyCheck") and not alreadyConfirmed then
        local hazards = scanGroupHazards()
        if #hazards > 0 then
            safetyUntil = GetTime() + SAFETY_CONFIRM_FOR
            safetyTarget = targetKey
            safetySummary = formatHazardSummary(hazards)
            LA.ClearFlash()
            LA.Print(string.format(L.GROUP_PRINT_SAFETY_WARN, formatHazardDetails(hazards), SAFETY_CONFIRM_FOR))
            LA.Log("groupswap", "safety-warn", safetySummary)
            LA.WakeIn(SAFETY_CONFIRM_FOR)
            LA.Refresh()
            return true
        end
    end

    cancelInviteTimers()
    LA.char.savedGroup = {
        savedAt = time(),
        wasRaid = IsInRaid() and true or false,
        members = others,
    }
    phase = "disbanding"
    notLeader = false
    kickBlocked = false
    pendingTarget = targetRec
    disbandTriggeredSwap = false

    LA.Print(string.format(L.GROUP_PRINT_SAVED, #others))
    -- Trigger /who FIRST inside this hardware click before disbanding so LayerSwap has live zone players cached
    preWarmWho()
    announceDisband()

    local outcome = stepDisband(false)
    if outcome == "not_leader" then
        notLeader = true
        LA.Print(L.GROUP_PRINT_NOT_LEADER)
    elseif outcome == "solo" then
        scheduleSwapAfterDisband()
        return true
    end

    LA.Refresh()
    return true
end

-- Returns true if GroupSwap consumed the primary Swap click
function GroupSwap.HandleClick()
    if phase == "disbanding" then
        preWarmWho()
        local outcome = stepDisband(notLeader or kickBlocked)
        if outcome == "solo" then
            scheduleSwapAfterDisband()
        elseif outcome == "not_leader" then
            notLeader = true
            LA.Print(L.GROUP_PRINT_NOT_LEADER)
        end
        LA.Refresh()
        return true
    elseif phase == "settling" or phase == "reinviting" then
        -- Clicking during settle countdown overrides the wait and invites immediately
        GroupSwap.Reinvite(true)
        return true
    elseif phase == "bounced" then
        -- Server bounced us back to old layer; start a fresh swap while keeping saved group
        phase = "swapping"
        LA.Swap.Start()
        LA.Refresh()
        return true
    elseif phase == nil and isSafetyConfirming() then
        local rec = (safetyTarget ~= false) and safetyTarget or nil
        return GroupSwap.Start(rec)
    end
    return false
end

local function beginSettleCountdown()
    local sg = getSaved()
    if not sg then
        phase = nil
        return
    end
    local _, _, rem = syncJoined()
    if rem == 0 then
        GroupSwap.Clear(true)
        return
    end

    cancelSettleTimer()
    local waitSec = math.max(1, tonumber(LA.Setting("groupSettleSeconds")) or 7)
    phase = "settling"
    settleUntil = GetTime() + waitSec
    LA.Print(string.format(L.GROUP_PRINT_SETTLING, waitSec, rem))

    if LA.Setting("groupAutoReinvite") then
        settleTimer = C_Timer.NewTimer(waitSec, function()
            settleTimer = nil
            if phase == "settling" and not IsInGroup() then
                local _, _, left = syncJoined()
                if left > 0 then
                    LA.Print(string.format(L.GROUP_PRINT_REINVITING, left))
                    GroupSwap.Reinvite(false)
                else
                    GroupSwap.Clear(true)
                end
            end
        end)
    end
    LA.Refresh()
end

function GroupSwap.OnSwapFinished(result)
    local sg = getSaved()
    if not sg then
        if phase == "swapping" then
            phase = nil
        end
        return
    end

    if result == "moved" then
        if not IsInGroup() then
            beginSettleCountdown()
        else
            -- Still leaving host group; wait for GROUP_LEFT to start settle countdown
            phase = "settling"
            settleUntil = 0
            LA.Refresh()
        end
    else
        -- Swap cancelled/timed out/refused: drop out of active swapping phase, keep saved roster intact for one-click Re-invite!
        if phase == "swapping" then
            phase = nil
        end
        LA.Refresh()
    end
end

function GroupSwap.OnMovedBack()
    if not getSaved() then
        return
    end
    if phase == "settling" or phase == "reinviting" then
        cancelInviteTimers()
        phase = "bounced"
        LA.Print(L.GROUP_PRINT_BOUNCED)
        LA.Refresh()
    end
end

local CANCEL_BTN = { text = L.GROUP_BTN_CANCEL, onClick = function() GroupSwap.Cancel() end }
local CLEAR_BTN = { text = L.GROUP_BTN_CLEAR, onClick = function() GroupSwap.Clear(false) end }
local REINVITE_BTN = { text = L.GROUP_BTN_REINVITE, onClick = function() GroupSwap.Reinvite(true) end }

-- Called by LA.View() when active swap is not owning the view
function GroupSwap.View(v)
    if phase == "disbanding" then
        local others = getOtherMembers()
        v.tone, v.border = "warn", "fail"
        if kickBlocked then
            v.status = L.GROUP_STATUS_KICK_BLOCKED
            v.swapText = L.GROUP_BTN_LEAVE
        elseif notLeader then
            v.status = L.GROUP_STATUS_NOT_LEADER
            v.swapText = L.GROUP_BTN_LEAVE
        elseif #others > 0 and UnitIsGroupLeader("player") then
            v.status = string.format(L.GROUP_STATUS_DISBANDING, #others)
            v.swapText = string.format(L.GROUP_BTN_KICK, #others)
        else
            v.status = L.GROUP_STATUS_LEAVING
            v.swapText = L.GROUP_BTN_LEAVE
        end
        NOTICE.text = ""
        NOTICE.tone = "warn"
        wipe(NOTICE.buttons)
        NOTICE.buttons[1] = CANCEL_BTN
        v.notice = NOTICE
        return true
    end

    if phase == "settling" then
        local sg = getSaved()
        if not sg then
            phase = nil
            return false
        end
        local _, _, rem = counts(sg)
        local left = math.max(0, math.ceil(settleUntil - GetTime()))
        v.tone, v.border = "swap", "swap"
        v.status = string.format(L.GROUP_STATUS_SETTLING, left)
        v.swapText = string.format(L.GROUP_BTN_REINVITE_NOW, rem)
        if left > 0 then
            LA.WakeIn(math.max(0.2, (settleUntil - GetTime()) - (left - 1)))
        end
        NOTICE.text = string.format(L.GROUP_STATUS_SAVED_NOTICE, rem, remainingNamesText(sg, 3))
        NOTICE.tone = "swap"
        wipe(NOTICE.buttons)
        NOTICE.buttons[1] = CLEAR_BTN
        v.notice = NOTICE
        return true
    end

    if phase == "bounced" then
        local sg = getSaved()
        if not sg then
            phase = nil
            return false
        end
        local _, _, rem = counts(sg)
        v.tone, v.border = "warn", "fail"
        v.status = L.GROUP_STATUS_BOUNCED
        v.swapText = L.GROUP_BTN_SWAP_AGAIN
        NOTICE.text = string.format(L.GROUP_STATUS_SAVED_NOTICE, rem, remainingNamesText(sg, 3))
        NOTICE.tone = "warn"
        wipe(NOTICE.buttons)
        REINVITE_BTN.text = string.format(L.GROUP_BTN_REINVITE, rem)
        NOTICE.buttons[1] = REINVITE_BTN
        NOTICE.buttons[2] = CLEAR_BTN
        v.notice = NOTICE
        return true
    end

    if phase == "reinviting" then
        local sg = getSaved()
        if not sg then
            phase = nil
            return false
        end
        local total, joined, rem = counts(sg)
        v.tone, v.border = "swap", "swap"
        if needsRaidConversion(sg) then
            v.status = L.GROUP_STATUS_WAITING_RAID
            v.swapText = string.format(L.GROUP_BTN_TO_RAID, rem)
        else
            v.status = string.format(L.GROUP_STATUS_REINVITING, joined, total)
            v.swapText = string.format(L.GROUP_BTN_REINVITE, rem)
        end
        NOTICE.text = string.format(L.GROUP_STATUS_WAITING_NOTICE, remainingNamesText(sg, 3))
        NOTICE.tone = "swap"
        wipe(NOTICE.buttons)
        NOTICE.buttons[1] = CLEAR_BTN
        v.notice = NOTICE
        return true
    end

    if isSafetyConfirming() then
        if not IsInGroup() then
            clearSafetyConfirm()
            return false
        end
        local left = math.max(0, safetyUntil - GetTime())
        v.tone, v.border = "warn", "fail"
        v.status = safetySummary or L.GROUP_WARN_FALLBACK
        v.swapText = L.GROUP_BTN_SWAP_ANYWAY
        v.swapWarn = true
        NOTICE.text = L.GROUP_WARN_CONFIRM_NOTICE
        NOTICE.tone = "warn"
        wipe(NOTICE.buttons)
        NOTICE.buttons[1] = CANCEL_BTN
        v.notice = NOTICE
        LA.WakeIn(left)
        return true
    end

    return false
end

-- Idle overlay: if we have a saved group (e.g. after reload or cancelled swap), show a non-intrusive Re-invite / Clear notice
function GroupSwap.IdleNotice(v)
    if phase ~= nil then
        return
    end
    local sg = getSaved()
    if not sg then
        return
    end
    local _, _, rem = counts(sg)
    if rem <= 0 then
        return
    end
    if not v.notice then
        NOTICE.text = string.format(L.GROUP_STATUS_SAVED_NOTICE, rem, remainingNamesText(sg, 3))
        NOTICE.tone = "swap"
        wipe(NOTICE.buttons)
        REINVITE_BTN.text = string.format(L.GROUP_BTN_REINVITE, rem)
        NOTICE.buttons[1] = REINVITE_BTN
        NOTICE.buttons[2] = CLEAR_BTN
        v.notice = NOTICE
    end
end

local function matchSystemName(msg, fmt)
    if type(fmt) ~= "string" then
        return nil
    end
    local pat = "^" .. fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    return msg:match(pat)
end

local function onGroupLeft()
    if isSafetyConfirming() and not IsInGroup() then
        clearSafetyConfirm()
        LA.Refresh()
    end
    if phase == "disbanding" and not IsInGroup() then
        scheduleSwapAfterDisband()
    elseif phase == "settling" and not IsInGroup() and settleUntil == 0 then
        -- Left host group right after finish("moved"); start settle countdown now
        beginSettleCountdown()
    end
end

local function onRoster()
    if phase == "disbanding" then
        if not IsInGroup() then
            scheduleSwapAfterDisband()
        else
            LA.Refresh()
        end
    elseif phase == "reinviting" then
        local sg = getSaved()
        if not sg then
            phase = nil
            LA.Refresh()
            return
        end
        local total, _, rem = syncJoined()
        if rem == 0 then
            LA.Print(string.format(L.GROUP_PRINT_RESTORED, total))
            GroupSwap.Clear(true)
            LA.Flash(string.format(L.GROUP_FLASH_RESTORED, total), nil, 6, "swap")
        else
            LA.Refresh()
        end
    elseif getSaved() then
        local _, _, rem = syncJoined()
        if rem == 0 then
            GroupSwap.Clear(true)
        else
            LA.Refresh()
        end
    end
end

local function onSystem(_, text)
    text = LA.Safe(text)
    if not text then
        return
    end
    local sg = getSaved()
    if not sg then
        return
    end
    local inGrp = matchSystemName(text, _G.ERR_ALREADY_IN_GROUP_S)
    local offline = matchSystemName(text, _G.ERR_CHAT_PLAYER_NOT_FOUND_S)
    local declined = matchSystemName(text, _G.ERR_DECLINE_GROUP_S)
    local target = inGrp or offline or declined
    if not target then
        return
    end
    local key = LA.NameKey(target)
    if not key then
        return
    end
    for i = 1, #sg.members do
        local m = sg.members[i]
        if m.key == key then
            if inGrp then
                m.status = "in_group"
            elseif offline then
                m.status = "offline"
            else
                m.status = "failed"
            end
            LA.Refresh()
            return
        end
    end
end

local function onActionBlocked(_, addonName, funcName)
    if phase ~= "disbanding" then
        return
    end
    funcName = LA.Safe(funcName) or ""
    if funcName:find("Uninvite") then
        kickBlocked = true
        LA.Log("error", "blocked", tostring(LA.Safe(addonName)), funcName)
        LA.Print(string.format(L.GROUP_PRINT_KICK_BLOCKED, funcName))
        LA.Refresh()
    end
end

local function onShardTransfer()
    -- If YOU get transferred right after re-inviting a teammate into your group,
    -- WoW Forever refused to move them and pulled YOU onto their layer instead.
    if phase == "reinviting" and IsInGroup() and (GetTime() - reinviteStartedAt) <= 30 then
        LA.Log("groupswap", "pulled back by teammate during reinvite")
        LA.Print(L.GROUP_PRINT_PULLED_BACK)
    end
end

function GroupSwap.Init()
    LA.On("GROUP_LEFT", onGroupLeft)
    LA.On("GROUP_ROSTER_UPDATE", onRoster)
    LA.On("CHAT_MSG_SYSTEM", onSystem)
    LA.On("ADDON_ACTION_BLOCKED", onActionBlocked)
    LA.On("SHARD_TRANSFER", onShardTransfer)
    if getSaved() then
        local _, _, rem = syncJoined()
        if rem == 0 then
            GroupSwap.Clear(true)
        end
    end
end

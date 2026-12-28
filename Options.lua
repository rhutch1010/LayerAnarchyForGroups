-- LayerAnarchyGroups: Native Blizzard Settings menu integration (Settings API)
local addonName, LA = ...
local L = LA.L

local Options = {}
LA.Options = Options

local category = nil
local registered = false

local function RegisterSettings()
    if registered then
        return
    end
    if not (Settings and Settings.RegisterVerticalLayoutCategory
        and Settings.RegisterProxySetting and Settings.CreateCheckbox
        and Settings.RegisterAddOnCategory and Settings.VarType) then
        return
    end

    category = Settings.RegisterVerticalLayoutCategory(L.OPT_CATEGORY)

    local function AddBoolProxy(varSuffix, settingKey, label, tooltip, defaultVal)
        local setting = Settings.RegisterProxySetting(
            category,
            addonName .. "_" .. varSuffix,
            Settings.VarType.Boolean,
            label,
            defaultVal,
            function()
                return LA.Setting(settingKey) and true or false
            end,
            function(value)
                LA.SetSetting(settingKey, value and true or false)
            end
        )
        Settings.CreateCheckbox(category, setting, tooltip)
        return setting
    end

    AddBoolProxy("GROUP_SWAP", "groupSwap", L.OPT_GROUP_SWAP, L.OPT_GROUP_SWAP_TIP, true)
    AddBoolProxy("GROUP_ANNOUNCE", "groupAnnounce", L.OPT_GROUP_ANNOUNCE, L.OPT_GROUP_ANNOUNCE_TIP, true)
    AddBoolProxy("GROUP_AUTO_REINVITE", "groupAutoReinvite", L.OPT_GROUP_AUTO_REINVITE, L.OPT_GROUP_AUTO_REINVITE_TIP, true)
    AddBoolProxy("GROUP_SAFETY", "groupSafetyCheck", L.OPT_GROUP_SAFETY, L.OPT_GROUP_SAFETY_TIP, true)
    if Settings.CreateSlider and Settings.CreateSliderOptions then
        local settleSetting = Settings.RegisterProxySetting(
            category,
            addonName .. "_GROUP_SETTLE",
            Settings.VarType.Number,
            L.OPT_GROUP_SETTLE,
            7,
            function()
                return tonumber(LA.Setting("groupSettleSeconds")) or 7
            end,
            function(value)
                LA.SetSetting("groupSettleSeconds", math.floor((tonumber(value) or 7) + 0.5))
            end
        )
        local opts = Settings.CreateSliderOptions(1, 15, 1)
        if opts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        end
        Settings.CreateSlider(category, settleSetting, opts, L.OPT_GROUP_SETTLE_TIP)
    end
    AddBoolProxy("HELP", "help", L.OPT_HOST, L.OPT_HOST_TIP, true)
    AddBoolProxy("AUTO", "auto", L.OPT_AUTO_ACCEPT, L.OPT_AUTO_ACCEPT_TIP, true)
    AddBoolProxy("AUTO_LEAVE", "autoLeave", L.OPT_AUTO_LEAVE, L.OPT_AUTO_LEAVE_TIP, true)
    AddBoolProxy("SAFE_MODE", "safeMode", L.OPT_SAFE_MODE, L.OPT_SAFE_MODE_TIP, true)
    AddBoolProxy("MINIMAP", "minimap", L.OPT_MINIMAP, L.OPT_MINIMAP_TIP, false)

    Settings.RegisterAddOnCategory(category)
    registered = true
end

function Options.Open()
    if InCombatLockdown() then
        LA.Print(L.OPT_COMBAT_ERR)
        return
    end
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        LA.Print(L.OPT_UNAVAILABLE)
    end
end

LA.On("PLAYER_LOGIN", RegisterSettings)

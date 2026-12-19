-- J4F Blox Fruits Hub (Fluent Edition - Clean & Modular)
-- Architecture Table of Contents:
--   [01] Startup Cleanup & Services
--   [02] Lifecycle & Loop Manager
--   [03] Character & Movement Helpers
--   [04] Configuration & Runtime State
--   [05] Config Manager (Auto Save / Auto Load / Reset)
--   [06] Fluent UI Bootstrap & Tab/Section Adapter
--   [07] Combat, Aura, Gun & Smart Mastery Engine
--   [08] Hitbox Expander
--   [09] Islands, ESP (Player / Island / Fruit / Berry)
--   [10] Server Hopper Pro
--   [11] Boat & Fruit Helpers
--   [12] Bring Mob, Skill Cast, Observation & Race V4
--   [13] Elite Hunter & Character Events
--   [14] PvP Engine (Silent Aim / Camera Lock / Sky-Evade / FOV)
--   [15] Fluent UI Tabs & Sections
--   [16] Main Loops (Heartbeat, Scanners, RenderStepped) & Cleanup

--============================================================
-- [01] STARTUP CLEANUP & SERVICES
--============================================================

if _G.J4F_BF_CLEANUP then
    pcall(_G.J4F_BF_CLEANUP)
    _G.J4F_BF_CLEANUP = nil
end
if _G.J4F_BF_CLEANUP_V2 then
    pcall(_G.J4F_BF_CLEANUP_V2)
    _G.J4F_BF_CLEANUP_V2 = nil
end
if _G.J4F_WINDOW then
    pcall(function() _G.J4F_WINDOW:Destroy() end)
    _G.J4F_WINDOW = nil
end
pcall(function()
    local g1 = (type(gethui) == "function" and pcall(gethui) and gethui()) or nil
    for _, root in ipairs({ g1, game:GetService("CoreGui") }) do
        local oldFov = root and root:FindFirstChild("J4F_FovOverlay")
        if oldFov then oldFov:Destroy() end
    end
    local boatsFolder = workspace:FindFirstChild("Boats")
    if boatsFolder then
        for _, b in ipairs(boatsFolder:GetChildren()) do
            local tag = b:FindFirstChild("OpeBusy")
            if tag and tag:GetAttribute("J4F_FlyBoat") then
                tag:Destroy()
            end
        end
    end
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local player = Players.LocalPlayer
while not player do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    player = Players.LocalPlayer
end
local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

--============================================================
-- [02] LIFECYCLE / CLEANUP MANAGER
--============================================================
local state = {
    alive = true,
    connections = {},
    charConnections = {},
    billboards = {},
    espBillboards = {},
    islandEspBillboards = {},
    fruitEspBillboards = {},
    berryEspBillboards = {},
    flowerEspBillboards = {},
    gearEspBillboards = {},
    originalHitbox = setmetatable({}, { __mode = "k" }),
    tweenVelocity = nil,
    tweenAttachment = nil,
    tweenCurVel = Vector3.zero,
    tweenLastPos = nil,
    tweenRbCooldownUntil = 0,
    gliding = false,
    noclipActive = false,
    noclipSteppedConn = nil,
    noclipPreSimConn = nil,
    noclipTouched = setmetatable({}, { __mode = "k" }),
    lastFoamState = nil,
    dashModified = false,
    fpsBoost = {
        active = false,
        origGlobalShadows = nil,
        origWater = nil,
        origEffects = setmetatable({}, { __mode = "k" }),
        descConn = nil,
    },
}

local cleanupSelf

local function trackConn(conn)
    if conn then table.insert(state.connections, conn) end
    return conn
end

local function trackCharConn(conn)
    if conn then table.insert(state.charConnections, conn) end
    return conn
end

local function clearCharConns()
    for _, conn in ipairs(state.charConnections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(state.charConnections)
end

local function spawnLoop(interval, fn)
    task.spawn(function()
        while state.alive do
            local ok, err = pcall(fn)
            if not ok and _G.J4F_DEBUG then
                warn("[J4F Loop]", err)
            end
            task.wait(interval)
        end
    end)
end

--============================================================
-- [03] CHARACTER, MOVEMENT & ANTI-RUBBERBAND HELPERS
--============================================================
local charParts = {}
local function refreshCharParts(c)
    table.clear(charParts)
    state.charPartsOwner = c
    if not c then return end
    for _, v in ipairs(c:GetDescendants()) do
        if v:IsA("BasePart") then
            table.insert(charParts, v)
        end
    end
end

local function getChar()
    return player.Character
end

local function getHRP(c)
    c = c or player.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum(c)
    c = c or player.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function getRemotes()
    return ReplicatedStorage:FindFirstChild("Remotes")
end

local function getCommF()
    local rem = getRemotes()
    return rem and rem:FindFirstChild("CommF_")
end

local function getCommE()
    local rem = getRemotes()
    return rem and rem:FindFirstChild("CommE")
end

local function resolvePart(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        return obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart", true)
    end
    return obj:FindFirstChildWhichIsA("BasePart", true)
end

--============================================================
-- ANTI-RUBBERBAND TWEEN / NOCLIP / FLY HELPERS
--============================================================
local function applyNoClipFrame()
    if not state.alive or not state.noclipActive then return end
    local c = getChar()
    if not c then return end
    if state.charPartsOwner ~= c or #charParts == 0 then
        refreshCharParts(c)
    end
    -- Luon quet truc tiep c:GetChildren() (~18 part than chinh: HRP, UpperTorso, LowerTorso, Head...) de KHONG BAO GIO sot khi spawn/transform
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") and p.CanCollide then
            if state.noclipTouched[p] == nil then
                state.noclipTouched[p] = true
            end
            p.CanCollide = false
        end
    end
    for _, p in ipairs(charParts) do
        if p and p.Parent and p.CanCollide then
            if state.noclipTouched[p] == nil then
                state.noclipTouched[p] = true
            end
            p.CanCollide = false
        end
    end
    local hum = getHum(c)
    if hum and not hum.SeatPart and not hum.Sit and hum.Health > 0 then
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
        end)
    end
end

local function syncNoClipConns(active)
    if active then
        if not state.noclipSteppedConn then
            state.noclipSteppedConn = RunService.Stepped:Connect(applyNoClipFrame)
        end
        if not state.noclipPreSimConn then
            local okPre, preSim = pcall(function() return RunService.PreSimulation end)
            if okPre and preSim then
                state.noclipPreSimConn = preSim:Connect(applyNoClipFrame)
            end
        end
    else
        if state.noclipSteppedConn then
            pcall(function() state.noclipSteppedConn:Disconnect() end)
            state.noclipSteppedConn = nil
        end
        if state.noclipPreSimConn then
            pcall(function() state.noclipPreSimConn:Disconnect() end)
            state.noclipPreSimConn = nil
        end
    end
end

local function setNoClip(enabled)
    local nextActive = (enabled == true)
    if not nextActive and not state.noclipActive and not state.noclipSteppedConn and not state.noclipPreSimConn and next(state.noclipTouched) == nil then
        return
    end
    state.noclipActive = nextActive
    syncNoClipConns(nextActive)
    local c = getChar()
    if not c then return end
    if state.charPartsOwner ~= c or #charParts == 0 then refreshCharParts(c) end
    if nextActive then
        applyNoClipFrame()
    else
        for p, orig in pairs(state.noclipTouched) do
            if p and p.Parent then
                p.CanCollide = orig
            end
            state.noclipTouched[p] = nil
        end
        local hum = getHum(c)
        if hum then
            pcall(function()
                hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
            end)
        end
    end
end

local function ensureAntiGravity(hrp, enabled)
    if enabled then
        if not hrp or not hrp.Parent then return end
        if not state.tweenAttachment or state.tweenAttachment.Parent ~= hrp then
            if state.tweenAttachment then pcall(function() state.tweenAttachment:Destroy() end) end
            state.tweenAttachment = Instance.new("Attachment")
            state.tweenAttachment.Name = "J4F_TweenAtt"
            state.tweenAttachment.Parent = hrp
        end
        if not state.tweenVelocity or state.tweenVelocity.Parent ~= hrp then
            if state.tweenVelocity then pcall(function() state.tweenVelocity:Destroy() end) end
            local lv = Instance.new("LinearVelocity")
            lv.Name = "J4F_AntiGrav"
            lv.Attachment0 = state.tweenAttachment
            lv.MaxForce = math.huge
            lv.VectorVelocity = Vector3.zero
            lv.RelativeTo = Enum.ActuatorRelativeTo.World
            lv.Parent = hrp
            state.tweenVelocity = lv
        end
    else
        local hadAntiGrav = (state.tweenVelocity ~= nil) or (state.tweenAttachment ~= nil)
        if not hadAntiGrav and state.tweenLastPos == nil and state.tweenCurVel == Vector3.zero then
            return
        end
        state.tweenCurVel = Vector3.zero
        state.tweenLastPos = nil
        if state.tweenVelocity then
            pcall(function() state.tweenVelocity:Destroy() end)
            state.tweenVelocity = nil
        end
        if state.tweenAttachment then
            pcall(function() state.tweenAttachment:Destroy() end)
            state.tweenAttachment = nil
        end
        if hadAntiGrav and hrp and hrp.Parent then
            pcall(function()
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end)
        end
    end
end

local function getInstancePos(obj)
    if not obj or not obj.Parent then return nil end
    if obj:IsA("BasePart") then return obj.Position end
    if obj:IsA("Model") then
        local ok, cf = pcall(function() return obj:GetPivot() end)
        if ok and cf then return cf.Position end
        local p = resolvePart(obj)
        return p and p.Position or nil
    end
    local p = resolvePart(obj)
    return p and p.Position or nil
end

local function stepMoveTowards(hrp, targetPos, speed, dt, allowCloseBurst)
    local hum = getHum(hrp and hrp.Parent)
    if hum and hum.Sit then
        hum.Sit = false
    end
    setNoClip(true)
    ensureAntiGravity(hrp, true)

    local curPos = hrp.Position
    local stepDt = math.clamp(dt or 0.016, 0.004, 0.035)

    -- Phat hien server keo nguoc (rubberband): giam nhip 0.45s cho dong bo lai thay vi giat lien tuc
    if state.tweenLastPos and state.tweenCurVel.Magnitude > 80 then
        local moved = curPos - state.tweenLastPos
        if moved.Magnitude > 40 and moved:Dot(state.tweenCurVel) < 0 then
            state.tweenRbCooldownUntil = os.clock() + 0.45
            state.tweenCurVel = Vector3.zero
        end
    end

    local diff = targetPos - curPos
    local dist = diff.Magnitude
    local isFarmHover = (allowCloseBurst ~= false)

    -- Da nam gon tren dau quai (<= 2 studs khi farm) hoac toi dich (<= 0.6) -> dung im tuyet doi
    if dist <= 0.6 or (isFarmHover and dist <= 2.0) then
        state.tweenCurVel = Vector3.zero
        state.tweenLastPos = curPos
        if state.tweenVelocity then state.tweenVelocity.VectorVelocity = Vector3.zero end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        return dist <= 0.6
    end

    local direction = diff.Unit
    if direction.X ~= direction.X then return false end

    local baseSpeed = math.clamp(speed or 325, 80, 600)
    local _, yaw = hrp.CFrame:ToEulerAnglesYXZ()
    local uprightRot = CFrame.Angles(0, yaw, 0)

    -- Dap dich chinh xac cho bay dao / glide / trial khi con <= 1.5 studs
    if not isFarmHover and dist <= 1.5 then
        state.tweenCurVel = Vector3.zero
        state.tweenLastPos = targetPos
        if state.tweenVelocity then state.tweenVelocity.VectorVelocity = Vector3.zero end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = CFrame.new(targetPos) * uprightRot
        return true
    end

    -- 1. Bam muot tren dau quai (2..12 studs khi farm)
    if isFarmHover and dist <= 12 then
        if state.tweenVelocity then state.tweenVelocity.VectorVelocity = Vector3.zero end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        local step = math.min(math.clamp(dist * 16, 24, baseSpeed) * stepDt, dist)
        local nextPos = curPos + (direction * step)
        state.tweenCurVel = direction * (step / stepDt)
        state.tweenLastPos = nextPos
        hrp.CFrame = CFrame.new(nextPos) * uprightRot
        return false
    end

    -- 2. Tang toc tam gan (12..150 studs KHI FARM QUAI): khoi phuc CFrame burst 1500 studs/s
    if isFarmHover and dist < 150 and os.clock() >= (state.tweenRbCooldownUntil or 0) then
        if state.tweenVelocity then state.tweenVelocity.VectorVelocity = Vector3.zero end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        local moveDist = math.min(math.max(baseSpeed, 1500) * stepDt, dist)
        local nextPos = curPos + (direction * moveDist)
        state.tweenCurVel = direction * baseSpeed
        state.tweenLastPos = nextPos
        hrp.CFrame = CFrame.new(nextPos) * uprightRot
        return false
    end

    -- 3. Bay dang thuong / duong dai (>= 150 studs hoac glide/dao/chest):
    -- Dung Deterministic CFrame Step + LinearVelocity=0 (khong de physics LinearVelocity day vuot nguong khi va cham/lag -> bay 300-330 cuc muot khong giat!)
    if os.clock() < (state.tweenRbCooldownUntil or 0) then
        baseSpeed = math.min(baseSpeed * 0.80, 250)
    end
    local targetSpeed = (not isFarmHover and dist <= 24) and math.clamp(dist * 12, 24, baseSpeed) or baseSpeed
    local curSpeed = state.tweenCurVel.Magnitude
    local nextSpeed = curSpeed + (targetSpeed - curSpeed) * math.clamp(stepDt * 12, 0.15, 1)
    local moveDist = math.min(nextSpeed * stepDt, dist)
    local nextPos = curPos + (direction * moveDist)

    if state.tweenVelocity then state.tweenVelocity.VectorVelocity = Vector3.zero end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    state.tweenCurVel = direction * nextSpeed
    state.tweenLastPos = nextPos
    hrp.CFrame = CFrame.new(nextPos) * uprightRot
    return false
end

local cfg

local function glideToPosition(targetPos, speedOverride, stopCheck)
    local hrp = getHRP()
    local hum = getHum()
    if not hrp or not hum or hum.Health <= 0 then return false end
    state.gliding = true
    while state.alive and hrp and hrp.Parent do
        if stopCheck and stopCheck() then break end
        local dt = RunService.Heartbeat:Wait()
        hrp = getHRP()
        hum = getHum()
        if not hrp or not hum or hum.Health <= 0 then break end
        local liveSpeed = speedOverride or (cfg and cfg.tweenSpeed) or 325
        if stepMoveTowards(hrp, targetPos, liveSpeed, dt, false) then
            state.gliding = false
            ensureAntiGravity(hrp, false)
            setNoClip(false)
            return true
        end
    end
    state.gliding = false
    ensureAntiGravity(getHRP(), false)
    setNoClip(false)
    return false
end

--============================================================
-- [04] CONFIGURATION & RUNTIME STATE
--============================================================
cfg = {
    -- Combat / Aura Melee
    autoEquipEnabled = false,
    autoEquipType = "Melee",
    auraEnabled = false,
    auraTargetMobs = true,
    auraTargetPlayers = false,
    auraRadius = 1000,
    auraDelay = 0.01,
    auraSpeedStyle = "Super Fast (3-Phase)",
    auraMode = "Unencode",

    -- Aura Fruit (Upgraded)
    auraFruitEnabled = false,
    autoEquipFruit = false,
    auraFruitRadius = 500,
    auraFruitDelay = 0.04,
    fruitAimMode = "Auto (Ngang + 3D)",
    fruitSelectedSkill = 1,
    fruitSweep360 = true,

    -- Auto Shoot Gun (Legit CombatController + Isolated Mob Silent Aim)
    autoShootGunEnabled = false,
    autoEquipGun = false,
    autoShootGunRange = 300,

    -- Fast M1 & Skills & Buffs
    fastM1Enabled = false,
    fastMeleeMultiplier = 1,
    fastFruitMultiplier = 3,
    autoSkillEnabled = false,
    autoSkillKeys = { Z = true, X = true, C = false, V = false, F = false },
    autoSkillDelay = 0.4,
    smartMasteryEnabled = false,
    masteryDrainWeapon = "Melee",
    masteryFinishWeapon = "Blox Fruit",
    masteryHpThreshold = 25,
    masteryUseM1 = true,
    masterySkillKeys = { Z = true, X = true, C = true, V = false, F = false },
    autoBusoEnabled = true,
    autoObservationEnabled = false,
    autoRaceV3Enabled = false,
    autoActiveV4Enabled = false,

    -- Farm & Bring Mob & Global Tween
    farmHeight = 15,
    tweenSpeed = 325,
    bringMobEnabled = false,
    bringMobRadius = 400,
    autoKatakuriEnabled = false,
    autoSpawnKatakuri = false,
    autoFarmBonesEnabled = false,
    autoTradeBonesEnabled = false,
    autoEctoplasmEnabled = false,
    autoBossEnabled = false,
    autoBossHopEnabled = false,
    customBossEnabled = false,
    selectedBosses = {},
    autoQuestEliteEnabled = false,
    autoEliteBossEnabled = false,
    autoEliteHopEnabled = false,
    -- Group A (Materials & All-Map Chest)
    autoMaterialEnabled = false,
    selectedMaterial = "Dragon Scale",
    autoChestAllMap = false,
    autoChestAllStyle = "Tween",
    autoChestStopSpecial = true,
    -- Group B (Kitsune & Prehistoric Volcano)
    autoKitsuneEmberEnabled = false,
    autoKitsuneTradeEnabled = false,
    kitsuneTradeMin = 15,
    autoPrehistoricEnabled = false,
    autoCollectDragonEgg = true,
    -- Group C (Indra/Soul Reaper, Tyrant, Dragon Hunter [No Belt], CDK/Yama/Tushita/SG, Race V2/V3/Gear)
    autoIndraEnabled = false,
    autoSoulReaperEnabled = false,
    autoTyrantEnabled = false,
    autoDragonHunterEnabled = false,
    autoYamaPullEnabled = false,
    autoTushitaEnabled = false,
    autoCdkHelperEnabled = false,
    autoSoulGuitarEnabled = false,
    autoRaceV2Enabled = false,
    flowerEspEnabled = false,
    autoRaceV3QuestEnabled = false,
    autoMirageGearEnabled = false,
    mirageGearEspEnabled = false,
    autoRaidEnabled = false,
    autoDungeonEnabled = false,

    -- Secret Islands / Mirage / Trial
    islandTweenEnabled = { ["Mirage Island"] = false, ["Kitsune Island"] = false, ["Prehistoric Island"] = false },
    islandEspList = { ["Mirage Island"] = false, ["Kitsune Island"] = false, ["Prehistoric Island"] = false },
    autoChestMirage = false,
    autoChestStyle = "Tween",
    autoChestType = "All",
    autoUpgradeRaceEnabled = false,

    -- Fruit & Sea Event
    autoStoreFruitEnabled = false,
    autoRandomFruitEnabled = false,
    fruitEspEnabled = false,
    berryEspEnabled = false,
    boatSpeed = 200,
    flyBoatEnabled = false,
    flyBoatSpeed = 250,
    flyBoatHeight = 135,
    flyBoatStyle = "Smooth Level",
    flyBoatOffSeatMode = "Lo Lung Tai Cho (Server)",
    selectedBoatName = "Guardian",

    -- Hitbox
    currentHBT = "self",
    hitboxEnabled = { self = false, others = false, mob = false },
    hitboxSize = { self = 10, others = 10, mob = 15 },
    showHitbox = { self = false, others = false, mob = false },
    selectedBodyParts = { self = {}, others = {}, mob = {} },
    mobPath = "workspace.Enemies",

    -- PvP (Silent Aim / Camera Lock / Sky-Evade / Spectate)
    pvpAimEnabled = false,
    pvpAimMode = "Silent Aim",
    pvpTargetPriority = "Gan Chuot (FOV)",
    pvpTargetName = "Auto (Gan Chuot)",
    pvpFovRadius = 220,
    pvpShowFov = false,
    pvpFovCenter = isMobile,
    pvpPrediction = 0.12,
    pvpCamSmooth = 0.35,
    pvpIgnoreTeamAllies = true,
    pvpIgnoreSafeZone = true,
    pvpTargetMobs = false,
    pvpUseFilterList = true,
    pvpWhitelist = { ["Mahiru2k10"] = true },
    pvpBlacklist = {},
    pvpSkyEvadeEnabled = false,
    pvpEvadeHpPct = 30,
    pvpReturnHpPct = 65,
    pvpSpectateEnabled = false,
    pvpAutoEnablePvp = false,

    -- Player & Utils & ESP
    tpEnabled = false,
    tpSpeed = 2,
    waterWalkEnabled = true,
    antiWaterEnabled = true,
    antiWaterThreshold = -0.807,
    infinityJumpEnabled = false,
    jumpHeightEnabled = false,
    jumpHeightValue = 7.2,
    dashLengthValue = 0,
    antiAfkEnabled = true,
    espEnabled = false,
    espShowText = true,
    espShowBar = true,
    espShowIntel = true,
    hopRegion = "All Regions",
    hopSortMode = "Lowest Player (It Nguoi Nhat)",
    hopAutoReexec = true,

    -- UI & Config & Visual Performance
    uiTheme = "Dark",
    uiTransparency = true,
    uiAcrylic = false,
    uiMinimizeKey = "RightControl",
    autoSaveConfig = true,
    autoLoadConfig = true,
    autoLoadFarmToggles = false,
    fpsBoostEnabled = false,

    -- [S1/S3] Sea Event & Shark Anchor (Granular)
    autoSeaEventEnabled = false,
    autoSharkAnchorEnabled = false,
    seaEventTargets = {
        ["Anchored Terror Shark"] = true,
        ["Terror Shark"] = true,
        ["Piranha"] = true,
        ["Sea Beast"] = true,
        ["Shark"] = true,
        ["Ghost Ship / Shipwreck"] = true,
    },
    seaEventZone = "Zone 6",
    seaEventAutoSail = false,
    seaEventAutoReturnSeat = true,
    seaEventSafeHeight = 72,

    -- [F2/F3] Berry Collector & Server Events (Pirate Raid / Factory)
    autoBerryEnabled = false,
    berryCollectFilter = { ["Tat Ca (All)"] = true },
    berryCollectStyle = "Tween",
    autoBerryHop = false,
    autoPirateRaidEnabled = false,
    autoFactoryEnabled = false,

    -- [R1/R3] Trial V4, Standalone Blaze Ember, Dragon Dojo & Draco
    autoTrialV4Enabled = false,
    trialV4RaceMode = "Auto Theo Toc Hien Tai",
    autoBlazeEmberEnabled = false,
    blazeEmberStyle = "Tween",
    autoDojoTrainerEnabled = false,
    autoDragonTalonV2Enabled = false,
    autoDracoUpgradeEnabled = false,
    dracoGearBranch = "Alpha",

    -- [W2/W3/W4/W5/W6] Dropped Fruit, Remote Craft, Upgrade/Enchant, Fighting Styles, Legendary Swords
    autoGrabFruitEnabled = false,
    autoStoreGrabbedFruit = true,
    autoHopFindFruit = false,
    selectedCraftRecipe = "Mythical Scroll",
    craftQuantity = 1,
    autoCraftEnabled = false,
    selectedEnchantWeapon = "",
    selectedEnchantScroll = "Legendary Scroll",
    selectedFightingStyle = "Godhuman",
    autoChainGodhumanEnabled = false,
    autoBuyLegendSwordEnabled = false,
    autoAssembleTTK = true,
    selectedBossSword = "Hallow Scythe",
    autoBossSwordEnabled = false,

    -- [U1/U3/U4] Smart Teleport, Haki Colors, Auto Fishing & Discord Webhook
    selectedTpIsland = "Castle on the Sea",
    selectedTpNpc = "Blox Fruit Dealer",
    smartTpUsePortals = true,
    autoBuyHakiColorEnabled = false,
    autoFishingEnabled = false,
    autoFishMode = "Remote (Nhanh + Tu Nhat Ruong)",
    autoFishGrabTreasure = true,
    autoFishGotoSpot = false,
    webhookEnabled = false,
    webhookUrl = "",
    webhookEvents = {
        ["God's Chalice / Fist of Darkness"] = true,
        ["Trai Roi / Nhat Trai"] = true,
        ["Mirage / Kitsune / Prehistoric"] = true,
        ["Blue Gear / Dragon Egg"] = true,
    },
}

local runtime = {
    lastHitTime = 0,
    lastFruitAttack = 0,
    masteryFinishActive = false,
    masteryConnection = nil,
    lastMasterySkillCast = 0,
    lastSkillCast = 0,
    proxyRemote = nil,
    seedVal = nil,
    attackRemoteDirect = nil,
    hitRemoteDirect = nil,
    auraConnection = nil,
    auraRenderConnection = nil,
    auraSteppedConnection = nil,
    auraComboIndex = 0,
    auraTargetCache = nil,
    auraTargetCacheAt = 0,
    auraTargetCacheKey = "",
    fruitConnection = nil,
    gunShootConnection = nil,
    lastGunShootAttempt = 0,
    gunGatlingStop = nil,
    cachedCombatUtil = nil,
    cachedCombatController = nil,
    currentBoat = nil,
    boatSeat = nil,
    boatTarget = nil,
    boatHoverCFrame = nil,
    boatHoverAtt = nil,
    boatHoverVel = nil,
    boatOrigMovers = setmetatable({}, { __mode = "k" }),
    boatTargetY = nil,
    boatHoldYaw = nil,
    boatFlyActive = false,
    boatFirstSeen = setmetatable({}, { __mode = "k" }),
    boatParts = {},
    boatOrigCollide = setmetatable({}, { __mode = "k" }),
    boatReturnActive = false,
    mirage = nil,
    kitsune = nil,
    prehistoric = nil,
    chestTarget = nil,
    touchedChests = setmetatable({}, { __mode = "k" }),
    chestTargetSince = 0,
    lastLootTime = 0,
    clearedRaidIslands = {},
    raidIslandEmptySince = 0,
    raidFoughtOnIsland = false,
    lastRaidSeconds = 0,
    raidLaneX = nil,
    autoEliteTarget = nil,
    liveEliteName = nil,
    eliteProgress = nil,
    lastEliteQuestTry = 0,
    lastEliteProgressPoll = 0,
    lastEliteMissingTime = 0,
    eliteQuestBusy = false,
    lastEliteStatusText = "",
    -- Extended Farm & Event targets (A3/A4/B5/B6/C1/C2/C3/C4/C6)
    extMovePos = nil,
    extMoveModel = nil,
    extStatusLabel = nil,
    allChestTarget = nil,
    allChestTargetSince = 0,
    allTouchedChests = setmetatable({}, { __mode = "k" }),
    lastAllChestLoot = 0,
    lastDragonHunterTry = 0,
    lastKitsunePrayTry = 0,
    lastRaceQuestTry = 0,
    lastCdkTry = 0,
    lastMoonResonateTry = 0,
    lastSpecialStopItem = nil,
    lastMoonStatusText = "",
    autoBossTarget = nil,
    autoBoneTarget = nil,
    autoKatakuriTarget = nil,
    autoRaidTarget = nil,
    autoDungeonTarget = nil,
    masterBossList = {},
    lastBossDeadTime = 0,
    hoppedServers = {},
    lastHopTime = 0,
    hopInProgress = false,
    hopQueue = {},
    hopQueueIndex = 0,
    hopReexecQueued = false,
    hopScannedServers = {},
    hopLastScanTime = 0,
    hopScanning = false,
    manualTrialGlide = false,
    trialGlideToken = 0,
    safeHeight = 15,
    mobHitboxCache = { list = {}, lastScan = 0 },
    lastDeath = 0,
    lastV4Attempt = 0,
    lastKenAttempt = 0,
    kenLockUntil = 0,
    bringAnchorPos = nil,
    broughtMobs = setmetatable({}, { __mode = "k" }),
    lastSimRadiusSet = 0,
    pvpLockedPlayer = nil,
    pvpLastTargetScan = 0,
    pvpCachedTarget = nil,
    pvpCachedHRP = nil,
    pvpCachedHum = nil,
    pvpFovCircle = nil,
    pvpEvading = false,
    pvpEvadeReturnPos = nil,
    pvpLastEnableTry = 0,
    pvpStatusText = "",
    pvpIdleCleaned = false,
    pvpDropdownDirty = false,
    lastBoatStatusDesc = "",
    fruitStoreFailAt = {},
    lastServerStatusText = "",
    lastFarmStatusText = "",
    configSaveToken = 0,
    configSavePending = false,
    lastConfigSaveTime = nil,
    lastConfigStatusText = "",
    -- New modular feature runtime state
    blazeEmberConn = nil,
    blazeEmberQueue = {},
    lastEmberTp = 0,
    fishingConn = nil,
    fishingRemoteConn = nil,
    lastFishActionAt = 0,
    cachedFishComp = nil,
    cachedFishWaterFn = nil,
    cachedFishPosMod = nil,
    fishRemoteEvent = nil,
    fishRemoteFunc = nil,
    fishLastRod = nil,
    fishWaitingBite = false,
    fishCatchBusy = false,
    fishCastBusy = false,
    fishCastAt = 0,
    fishCaughtCount = 0,
    fishChestCount = 0,
    fishNoBaitNotified = false,
    fishStatusText = "Dang nghi (Chua bat)",
    lastFishStatusText = "",
    lastBerryClaim = 0,
    berryEmptySince = 0,
    pirateRaidLastSeen = 0,
    fruitMissingSince = 0,
    seaEventBoatDriving = false,
    seaEventTargetActive = false,
    lastSharkAnchorCraftTry = 0,
    lastSeaSkillCast = 0,
    lastDojoTry = 0,
    lastDracoTry = 0,
    lastCraftAutoTry = 0,
    lastStyleChainTry = 0,
    lastSwordDealerTry = 0,
    lastHakiDealerTry = 0,
    smartTpActive = false,
    smartTpToken = 0,
    webhookSentCache = {},
    lastCraftStatusText = "",
    lastEnchantStatusText = "",
    lastStyleStatusText = "",
    autoEctoplasmTarget = nil,
    farmPatrolPos = nil,
    farmPatrolLabel = nil,
    patrolState = {},
    cachedSpawnEntries = {},
    lastSpawnCacheAt = 0,
    seenBossSpawnNames = {},
    lastBringScanAt = 0,
    bringReleaseScratch = {},
    berrySeenScratch = {},
    berryActiveScratch = {},
    berryCountsScratch = {},
    berryPartsScratch = {},
    cachedBlueGearPart = nil,
    cachedBlueGearIsland = nil,
    lastBlueGearScanAt = 0,
    cachedMirageHighPart = nil,
    cachedKitsuneIsland = nil,
    cachedKitsuneEmbers = {},
    cachedKitsuneShrine = nil,
    lastKitsuneScanAt = 0,
    cachedPrehistoricIsland = nil,
    cachedPrehistoricEggs = {},
    cachedPrehistoricPrompts = {},
    lastPrehistoricScanAt = 0,
    cachedTrialGoalPos = nil,
    cachedTrialGoalRace = nil,
    lastTrialGoalScanAt = 0,
    lastHauntedShipPortalTry = 0,
    factoryLastSeen = 0,
    lastStatusPirateText = "",
    lastStatusFactoryText = "",
    lastStatusMoonText = "",
    lastStatusIslandsText = "",
    lastStatusBossesText = "",
    lastStatusOverviewText = "",
}

local boneMobs = { "Reborn Skeleton", "Demonic Soul", "Posessed Mummy", "Living Zombie" }
local cakeMobs = { "Cake Prince", "Dough King", "Baking Staff", "Cake Guard", "Cookie Crafter", "Head Baker" }
local bodyPartNames = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart" }
for _, k in ipairs({ "self", "others", "mob" }) do
    for _, p in ipairs(bodyPartNames) do
        cfg.selectedBodyParts[k][p] = false
    end
end

--============================================================
-- [05] CONFIG MANAGER (AUTO SAVE / AUTO LOAD: j4f_bf_config.json)
--============================================================
local cfgMgr = {}
cfgMgr.FILE = "j4f_bf_config.json"

function cfgMgr.deepCopy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, val in pairs(v) do
        out[k] = cfgMgr.deepCopy(val)
    end
    return out
end

function cfgMgr.resolveKeyCode(name, fallback)
    if type(name) == "string" and name ~= "" then
        local ok, kc = pcall(function() return Enum.KeyCode[name] end)
        if ok and kc then return kc end
    end
    return fallback or Enum.KeyCode.RightControl
end

function cfgMgr.boolMapToArray(map, orderedKeys)
    local out = {}
    if type(map) ~= "table" then return out end
    if orderedKeys then
        for _, k in ipairs(orderedKeys) do
            if map[k] == true then table.insert(out, k) end
        end
    else
        for k, v in pairs(map) do
            if v == true then table.insert(out, tostring(k)) end
        end
        table.sort(out)
    end
    return out
end

function cfgMgr.boolMapActiveCopy(map)
    local out = {}
    if type(map) ~= "table" then return out end
    for k, v in pairs(map) do
        if v == true then out[k] = true end
    end
    return out
end

cfgMgr.defaults = cfgMgr.deepCopy(cfg)

cfgMgr.PREF_KEYS = {
    -- Meta & UI
    "autoSaveConfig", "autoLoadConfig", "autoLoadFarmToggles",
    "uiTheme", "uiTransparency", "uiAcrylic", "uiMinimizeKey", "fpsBoostEnabled",
    -- Combat prefs
    "autoEquipEnabled", "autoEquipType",
    "auraTargetMobs", "auraTargetPlayers", "auraRadius", "auraDelay", "auraSpeedStyle", "auraMode",
    "autoEquipFruit", "auraFruitRadius", "auraFruitDelay", "fruitAimMode", "fruitSelectedSkill", "fruitSweep360",
    "autoEquipGun", "autoShootGunRange",
    "fastMeleeMultiplier", "fastFruitMultiplier",
    "autoSkillKeys", "autoSkillDelay",
    "masteryDrainWeapon", "masteryFinishWeapon", "masteryHpThreshold", "masteryUseM1", "masterySkillKeys",
    "autoBusoEnabled", "autoObservationEnabled", "autoRaceV3Enabled", "autoActiveV4Enabled",
    -- Farm, Elite, Events & Island prefs
    "farmHeight", "tweenSpeed", "bringMobEnabled", "bringMobRadius",
    "autoSpawnKatakuri", "autoTradeBonesEnabled", "autoBossHopEnabled", "customBossEnabled", "selectedBosses",
    "autoQuestEliteEnabled", "autoEliteHopEnabled",
    "selectedMaterial", "autoChestAllStyle", "autoChestStopSpecial",
    "autoKitsuneTradeEnabled", "kitsuneTradeMin", "autoCollectDragonEgg",
    "flowerEspEnabled", "mirageGearEspEnabled",
    "islandEspList", "autoChestStyle", "autoChestType", "autoUpgradeRaceEnabled",
    -- Fruit & Sea prefs
    "autoStoreFruitEnabled", "autoRandomFruitEnabled", "fruitEspEnabled", "berryEspEnabled",
    "boatSpeed", "flyBoatSpeed", "flyBoatHeight", "flyBoatStyle", "flyBoatOffSeatMode", "selectedBoatName",
    -- Hitbox prefs
    "hitboxSize", "showHitbox", "selectedBodyParts", "mobPath",
    -- PvP prefs (pvpShowFov khong luu de luon tat khi chay script)
    "pvpAimMode", "pvpTargetPriority", "pvpFovRadius", "pvpFovCenter", "pvpPrediction", "pvpCamSmooth",
    "pvpIgnoreTeamAllies", "pvpIgnoreSafeZone", "pvpTargetMobs",
    "pvpUseFilterList", "pvpWhitelist", "pvpBlacklist",
    "pvpEvadeHpPct", "pvpReturnHpPct", "pvpAutoEnablePvp",
    -- Player, Utils & Hopper prefs
    "tpSpeed", "waterWalkEnabled", "antiWaterEnabled", "antiWaterThreshold",
    "jumpHeightValue", "dashLengthValue", "antiAfkEnabled",
    "espEnabled", "espShowText", "espShowBar", "espShowIntel",
    "hopRegion", "hopSortMode", "hopAutoReexec",
    -- New modular prefs (S1/S3, F2, R1/R3, W2-W6, U1/U3/U4)
    "seaEventTargets", "seaEventZone", "seaEventAutoSail", "seaEventAutoReturnSeat", "seaEventSafeHeight",
    "berryCollectFilter", "berryCollectStyle", "autoBerryHop",
    "trialV4RaceMode", "blazeEmberStyle", "dracoGearBranch",
    "autoStoreGrabbedFruit", "autoHopFindFruit",
    "selectedCraftRecipe", "craftQuantity", "autoCraftEnabled",
    "selectedEnchantWeapon", "selectedEnchantScroll",
    "selectedFightingStyle", "autoChainGodhumanEnabled",
    "autoBuyLegendSwordEnabled", "autoAssembleTTK", "selectedBossSword",
    "selectedTpIsland", "selectedTpNpc", "smartTpUsePortals",
    "autoBuyHakiColorEnabled", "autoFishMode", "autoFishGrabTreasure", "autoFishGotoSpot",
    "webhookEnabled", "webhookUrl", "webhookEvents",
}

cfgMgr.FARM_TOGGLE_KEYS = {
    "auraEnabled", "auraFruitEnabled", "autoShootGunEnabled", "fastM1Enabled", "autoSkillEnabled", "smartMasteryEnabled",
    "autoEliteBossEnabled", "autoKatakuriEnabled", "autoFarmBonesEnabled", "autoEctoplasmEnabled", "autoBossEnabled", "autoRaidEnabled", "autoDungeonEnabled",
    "autoMaterialEnabled", "autoChestAllMap", "autoKitsuneEmberEnabled", "autoPrehistoricEnabled",
    "autoIndraEnabled", "autoSoulReaperEnabled", "autoTyrantEnabled", "autoDragonHunterEnabled",
    "autoYamaPullEnabled", "autoTushitaEnabled", "autoCdkHelperEnabled", "autoSoulGuitarEnabled",
    "autoRaceV2Enabled", "autoRaceV3QuestEnabled", "autoMirageGearEnabled",
    "autoSeaEventEnabled", "autoSharkAnchorEnabled", "autoBerryEnabled",
    "autoPirateRaidEnabled", "autoFactoryEnabled", "autoTrialV4Enabled",
    "autoBlazeEmberEnabled", "autoDojoTrainerEnabled", "autoDragonTalonV2Enabled", "autoDracoUpgradeEnabled",
    "autoGrabFruitEnabled", "autoBossSwordEnabled", "autoFishingEnabled",
    "islandTweenEnabled", "autoChestMirage",
    "flyBoatEnabled", "hitboxEnabled", "pvpAimEnabled", "pvpSkyEvadeEnabled", "pvpSpectateEnabled",
    "tpEnabled", "infinityJumpEnabled", "jumpHeightEnabled",
}

local function applyConfigKey(key, rawVal)
    local defVal = cfgMgr.defaults[key]
    if defVal == nil or rawVal == nil then return end
    if key == "selectedBosses" or key == "pvpWhitelist" or key == "pvpBlacklist"
        or key == "seaEventTargets" or key == "berryCollectFilter" or key == "webhookEvents" then
        if type(rawVal) == "table" and type(cfg[key]) == "table" then
            table.clear(cfg[key])
            for k, v in pairs(rawVal) do
                if type(k) == "string" and k ~= "" and v == true then
                    cfg[key][k] = true
                end
            end
        end
    elseif key == "selectedBodyParts" then
        if type(rawVal) == "table" then
            for grp, grpDef in pairs(defVal) do
                if type(rawVal[grp]) == "table" and type(cfg.selectedBodyParts[grp]) == "table" then
                    for partName in pairs(grpDef) do
                        if type(rawVal[grp][partName]) == "boolean" then
                            cfg.selectedBodyParts[grp][partName] = rawVal[grp][partName]
                        end
                    end
                end
            end
        end
    elseif type(defVal) == "table" then
        if type(rawVal) == "table" and type(cfg[key]) == "table" then
            for subKey, subDef in pairs(defVal) do
                if type(rawVal[subKey]) == type(subDef) then
                    cfg[key][subKey] = rawVal[subKey]
                end
            end
        end
    elseif type(rawVal) == type(defVal) then
        cfg[key] = rawVal
    end
end

local uiRefs

local function formatClockStamp()
    local ok, s = pcall(os.date, "%H:%M:%S")
    if ok and type(s) == "string" and s ~= "" then
        return s
    end
    return tostring(math.floor(os.clock())) .. "s"
end

function cfgMgr.save()
    runtime.configSaveToken = (runtime.configSaveToken or 0) + 1
    runtime.configSavePending = false
    if type(writefile) ~= "function" then return false, "Executor khong ho tro writefile" end
    local payload = {}
    for _, key in ipairs(cfgMgr.PREF_KEYS) do
        payload[key] = cfgMgr.deepCopy(cfg[key])
    end
    for _, key in ipairs(cfgMgr.FARM_TOGGLE_KEYS) do
        payload[key] = cfgMgr.deepCopy(cfg[key])
    end
    local okE, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if not okE or type(encoded) ~= "string" then
        return false, "Loi encode JSON"
    end
    local okW, errW = pcall(writefile, cfgMgr.FILE, encoded)
    if not okW then
        return false, tostring(errW)
    end
    runtime.lastConfigSaveTime = formatClockStamp()
    if uiRefs and uiRefs.updateConfigStatus then
        uiRefs.updateConfigStatus()
    end
    return true
end

function cfgMgr.scheduleSave(delaySec)
    if not cfg.autoSaveConfig or not state.alive then return end
    runtime.configSaveToken = (runtime.configSaveToken or 0) + 1
    runtime.configSavePending = true
    local myTok = runtime.configSaveToken
    task.delay(delaySec or 0.6, function()
        if state.alive and cfg.autoSaveConfig and runtime.configSaveToken == myTok then
            cfgMgr.save()
        end
    end)
end

function cfgMgr.flushSave()
    if cfg.autoSaveConfig and runtime.configSavePending then
        cfgMgr.save()
    end
end

function cfgMgr.load(forceLoad)
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false, "Executor khong ho tro doc file"
    end
    local okEx, exists = pcall(isfile, cfgMgr.FILE)
    if not okEx or not exists then
        return false, "Chua co file config"
    end
    local okR, raw = pcall(readfile, cfgMgr.FILE)
    if not okR or type(raw) ~= "string" or raw == "" then
        return false, "File config rong"
    end
    local okJ, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okJ or type(data) ~= "table" then
        return false, "File config khong hop le"
    end

    if type(data.autoSaveConfig) == "boolean" then
        cfg.autoSaveConfig = data.autoSaveConfig
    end
    if type(data.autoLoadConfig) == "boolean" then
        cfg.autoLoadConfig = data.autoLoadConfig
    end
    if type(data.autoLoadFarmToggles) == "boolean" then
        cfg.autoLoadFarmToggles = data.autoLoadFarmToggles
    end
    if not forceLoad and not cfg.autoLoadConfig then
        return false, "Auto-load dang tat"
    end

    -- Backward-compat fallback if hopMode key exists
    if data.hopSortMode == nil and type(data.hopMode) == "string" then
        data.hopSortMode = data.hopMode
    end

    for _, key in ipairs(cfgMgr.PREF_KEYS) do
        applyConfigKey(key, data[key])
    end

    if cfg.autoLoadFarmToggles then
        for _, key in ipairs(cfgMgr.FARM_TOGGLE_KEYS) do
            applyConfigKey(key, data[key])
        end
    end
    cfg.pvpShowFov = false
    return true
end

function cfgMgr.reset()
    for key, defVal in pairs(cfgMgr.defaults) do
        if type(defVal) == "table" and type(cfg[key]) == "table" then
            table.clear(cfg[key])
            for sk, sv in pairs(defVal) do
                cfg[key][sk] = cfgMgr.deepCopy(sv)
            end
        else
            cfg[key] = cfgMgr.deepCopy(defVal)
        end
    end
end

-- Auto-load config truoc khi tao Window & UI controls
cfgMgr.load(false)
cfg.pvpShowFov = false

--============================================================
-- [06] FLUENT UI BOOTSTRAP & TAB/SECTION ADAPTER
--============================================================
local Fluent
do
    local ok, lib = pcall(function()
        return loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
    end)
    if not ok or not lib then
        local ok2, lib2 = pcall(function()
            return loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/main.lua"))()
        end)
        lib = ok2 and lib2 or nil
    end
    Fluent = lib
end

if not Fluent then
    warn("[J4F] Khong the tai Fluent UI! Kiem tra ket noi mang hoac executor HttpGet.")
    return
end

local Window = Fluent:CreateWindow({
    Title = "J4F Blox Fruits",
    SubTitle = "Fluent Edition",
    TabWidth = isMobile and 130 or 155,
    Size = isMobile and UDim2.fromOffset(480, 340) or UDim2.fromOffset(580, 440),
    Acrylic = cfg.uiAcrylic == true,
    Theme = cfg.uiTheme or "Dark",
    MinimizeKey = cfgMgr.resolveKeyCode(cfg.uiMinimizeKey, Enum.KeyCode.RightControl),
})
_G.J4F_WINDOW = Window
if cfg.uiTransparency == false then
    pcall(function() Fluent:ToggleTransparency(false) end)
end

-- Nut mo/an nhanh nhe (ho tro ca Mobile & PC)
local toggleBtnGui
local toggleBtnRef
pcall(function()
    local parentGui = (gethui and gethui()) or game:GetService("CoreGui") or player:FindFirstChildOfClass("PlayerGui")
    if parentGui then
        local old = parentGui:FindFirstChild("J4F_TogglePill")
        if old then old:Destroy() end
        local sg = Instance.new("ScreenGui")
        sg.Name = "J4F_TogglePill"
        sg.ResetOnSpawn = false
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg.Parent = parentGui

        local btn = Instance.new("TextButton")
        btn.Name = "ToggleBtn"
        btn.Size = UDim2.fromOffset(74, 30)
        btn.Position = UDim2.new(0, 14, 0.5, -15)
        btn.BackgroundColor3 = Color3.fromRGB(24, 24, 32)
        btn.TextColor3 = Color3.fromRGB(235, 240, 255)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.Text = "Load 0/10"
        btn.AutoButtonColor = true
        btn.Active = true
        btn.Draggable = true
        btn.Parent = sg

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = btn

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(96, 165, 250)
        stroke.Thickness = 1.5
        stroke.Parent = btn

        btn.MouseButton1Click:Connect(function()
            pcall(function() Window:Minimize() end)
            if not (Window and Window.Minimized) then
                if runtime.pvpDropdownDirty and uiRefs and uiRefs.refreshPvpDropdowns then
                    runtime.pvpDropdownDirty = false
                    task.defer(uiRefs.refreshPvpDropdowns)
                end
                if uiRefs and uiRefs.updateStatusTab then
                    task.defer(uiRefs.updateStatusTab, false)
                end
            end
        end)
        toggleBtnRef = btn
        toggleBtnGui = sg
    end
end)

-- Dang ky cleanup som de neu reload giua luc dang load dan 4-5s van huy sach khong de UI ma
cleanupSelf = function()
    if not state.alive then return end
    state.alive = false
    if uiRefs then uiRefs.activeSliderApply = nil end
    if runtime.blazeEmberConn then pcall(function() runtime.blazeEmberConn:Disconnect() end); runtime.blazeEmberConn = nil end
    if runtime.fishingConn then pcall(function() runtime.fishingConn:Disconnect() end); runtime.fishingConn = nil end
    if runtime.fishingRemoteConn then pcall(function() runtime.fishingRemoteConn:Disconnect() end); runtime.fishingRemoteConn = nil end
    syncNoClipConns(false)
    for _, conn in ipairs(state.connections) do pcall(function() conn:Disconnect() end) end
    table.clear(state.connections)
    if toggleBtnGui then pcall(function() toggleBtnGui:Destroy() end); toggleBtnGui = nil end
    if Fluent and not Fluent.Unloaded then pcall(function() Fluent:Destroy() end) end
    if _G.J4F_WINDOW == Window then _G.J4F_WINDOW = nil end
    if _G.J4F_BF_CLEANUP_V2 == cleanupSelf then _G.J4F_BF_CLEANUP_V2 = nil end
end
_G.J4F_BF_CLEANUP_V2 = cleanupSelf
if STATE and STATE.onCleanup then
    STATE.onCleanup(function()
        if cleanupSelf then pcall(cleanupSelf) end
    end)
end

local function notify(title, content, _icon, duration)
    pcall(function()
        Fluent:Notify({
            Title = tostring(title or "J4F"),
            Content = tostring(content or ""),
            Duration = duration or 3,
        })
    end)
end

-- Adapter nhe cho Fluent + Section + Debounced Auto Save + tu yield moi 12 control
uiRefs = {
    syncFns = {},
    syncing = false,
    islandTweenToggles = {},
    activeSliderApply = nil,
}
-- Gom 52 listener chuot cua 26 slider ve duy nhat 2 listener dung chung (0 overhead khi PvP/di chuyen)
trackConn(UserInputService.InputChanged:Connect(function(input)
    local applyFn = uiRefs.activeSliderApply
    if applyFn and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        applyFn(input.Position.X)
    end
end))
trackConn(UserInputService.InputEnded:Connect(function(input)
    if uiRefs.activeSliderApply and (
        input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        uiRefs.activeSliderApply = nil
    end
end))
function uiRefs.regSync(fn)
    table.insert(uiRefs.syncFns, fn)
end
function uiRefs.syncAll()
    uiRefs.syncing = true
    for _, fn in ipairs(uiRefs.syncFns) do
        pcall(fn)
    end
    uiRefs.syncing = false
end

local uiElemCounter = 0
local function nextUiId(prefix)
    uiElemCounter += 1
    if uiElemCounter % 12 == 0 then
        task.wait()
    end
    return prefix .. "_" .. tostring(uiElemCounter)
end

local function wrapFluentTab(ftab)
    local api = {}
    function api:Section(title)
        if type(ftab.AddSection) == "function" then
            local ok, sec = pcall(function() return ftab:AddSection(tostring(title or "")) end)
            if ok and sec then
                return wrapFluentTab(sec)
            end
        end
        return api
    end
    function api:Paragraph(opts)
        local p = ftab:AddParagraph({
            Title = opts.Title or "",
            Content = opts.Desc or opts.Content or "",
        })
        return {
            SetDesc = function(_, text)
                pcall(function()
                    if p.SetDesc then p:SetDesc(tostring(text))
                    elseif p.SetContent then p:SetContent(tostring(text)) end
                end)
            end,
            Raw = p,
        }
    end
    function api:Button(opts)
        return ftab:AddButton({
            Title = opts.Title or "Button",
            Description = opts.Desc or "",
            Callback = opts.Callback or function() end,
        })
    end
    function api:Toggle(opts)
        local elem = ftab:AddToggle(nextUiId("tog"), {
            Title = opts.Title or "Toggle",
            Description = opts.Desc or "",
            Default = opts.Value == true,
        })
        local ready = false
        if opts.Callback then
            elem:OnChanged(function()
                if ready and not uiRefs.syncing then
                    opts.Callback(elem.Value)
                    if not opts.NoAutoSave then cfgMgr.scheduleSave() end
                end
            end)
        end
        ready = true
        return {
            Set = function(_, v) pcall(function() elem:SetValue(v == true) end) end,
            Raw = elem,
        }
    end
    function api:Slider(opts)
        local vtbl = opts.Value or {}
        local minV = vtbl.Min or 0
        local maxV = vtbl.Max or 100
        local step = opts.Step or 1
        local rounding = (step < 1) and math.clamp(math.ceil(-math.log10(step)), 1, 3) or 0
        local elem = ftab:AddSlider(nextUiId("sld"), {
            Title = opts.Title or "Slider",
            Description = opts.Desc or "",
            Default = vtbl.Default or minV,
            Min = minV,
            Max = maxV,
            Rounding = rounding,
        })
        -- Nang cap vung keo full-rail (Fluent goc chi bat dot 14x14 Active=false & dung math.floor lam kho keo Min=1..Max=5)
        pcall(function()
            local container = ftab.Container
            local children = container and container:GetChildren()
            local row = children and children[#children]
            if row then
                local sliderInner = nil
                for _, ch in ipairs(row:GetChildren()) do
                    if ch:IsA("Frame") and ch:FindFirstChildOfClass("UISizeConstraint") then
                        sliderInner = ch
                        break
                    end
                end
                if sliderInner then
                    local hitBtn = Instance.new("TextButton")
                    hitBtn.Name = "J4F_SliderHit"
                    hitBtn.Text = ""
                    hitBtn.AutoButtonColor = false
                    hitBtn.BackgroundTransparency = 1
                    hitBtn.BorderSizePixel = 0
                    hitBtn.Size = UDim2.new(1, 18, 0, 28)
                    hitBtn.Position = UDim2.fromOffset(-9, -12)
                    hitBtn.ZIndex = 12
                    hitBtn.Active = true
                    hitBtn.Parent = sliderInner

                    local function applyAtX(posX)
                        local absW = sliderInner.AbsoluteSize.X
                        if absW <= 1 then return end
                        local scale = math.clamp((posX - sliderInner.AbsolutePosition.X) / absW, 0, 1)
                        local raw = minV + ((maxV - minV) * scale)
                        local snapped = minV + math.floor(((raw - minV) / step) + 0.5) * step
                        snapped = math.clamp(snapped, minV, maxV)
                        if rounding == 0 then
                            snapped = math.floor(snapped + 0.5)
                        else
                            local mult = 10 ^ rounding
                            snapped = math.floor(snapped * mult + 0.5) / mult
                        end
                        if elem.Value ~= snapped then
                            elem:SetValue(snapped)
                        end
                    end

                    hitBtn.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1
                            or input.UserInputType == Enum.UserInputType.Touch then
                            uiRefs.activeSliderApply = applyAtX
                            applyAtX(input.Position.X)
                        end
                    end)
                end
            end
        end)
        local ready = false
        if opts.Callback then
            elem:OnChanged(function(val)
                if ready and not uiRefs.syncing then
                    opts.Callback(val)
                    if not opts.NoAutoSave then cfgMgr.scheduleSave() end
                end
            end)
        end
        ready = true
        return {
            Set = function(_, v) pcall(function() elem:SetValue(v) end) end,
            Raw = elem,
        }
    end
    function api:Dropdown(opts)
        local vals = opts.Values or {}
        local isMulti = opts.Multi == true
        local function toMultiMap(src)
            local out = {}
            if type(src) ~= "table" then return out end
            for k, v in pairs(src) do
                if type(k) == "number" then
                    if type(v) == "string" and v ~= "" then
                        out[v] = true
                    end
                elseif type(k) == "string" and v == true then
                    out[k] = true
                end
            end
            return out
        end

        local defVal
        if isMulti then
            -- Truyen {} de tranh bug Fluent: Fluent giu nguyen key so [1]="Z",[2]="X" trong elem.Value vinh vien
            defVal = {}
        else
            defVal = 1
            for i, v in ipairs(vals) do
                if v == opts.Value then defVal = i break end
            end
        end
        local elem = ftab:AddDropdown(nextUiId("dd"), {
            Title = opts.Title or "Dropdown",
            Description = opts.Desc or "",
            Values = vals,
            Multi = isMulti,
            AllowNull = (opts.AllowNone ~= false),
            Default = defVal,
        })
        if isMulti and type(opts.Value) == "table" then
            local initMap = toMultiMap(opts.Value)
            if next(initMap) ~= nil then
                pcall(function() elem:SetValue(initMap) end)
            end
        end
        local ready = false
        if opts.Callback then
            elem:OnChanged(function(val)
                if ready and not uiRefs.syncing then
                    opts.Callback(val)
                    if not opts.NoAutoSave then cfgMgr.scheduleSave() end
                end
            end)
        end
        ready = true
        return {
            Set = function(_, v)
                pcall(function()
                    if isMulti then
                        elem:SetValue(toMultiMap(v))
                    else
                        elem:SetValue(v)
                    end
                end)
            end,
            Refresh = function(_, newVals) pcall(function() elem:SetValues(newVals) end) end,
            SetValues = function(_, newVals) pcall(function() elem:SetValues(newVals) end) end,
            Raw = elem,
        }
    end
    function api:Input(opts)
        local elem = ftab:AddInput(nextUiId("inp"), {
            Title = opts.Title or "Input",
            Description = opts.Desc or "",
            Default = tostring(opts.Value or ""),
            Placeholder = tostring(opts.Placeholder or ""),
            Numeric = false,
            Finished = false,
        })
        local ready = false
        if opts.Callback then
            elem:OnChanged(function()
                if ready and not uiRefs.syncing then
                    opts.Callback(elem.Value)
                    if not opts.NoAutoSave then cfgMgr.scheduleSave() end
                end
            end)
        end
        ready = true
        return {
            Set = function(_, v) pcall(function() elem:SetValue(tostring(v or "")) end) end,
            Raw = elem,
        }
    end
    function api:Keybind(opts)
        local elem = ftab:AddKeybind(nextUiId("key"), {
            Title = opts.Title or "Keybind",
            Description = opts.Desc or "",
            Mode = "Toggle",
            Default = tostring(opts.Value or "RightControl"),
            ChangedCallback = function(newKey)
                if opts.Callback and not uiRefs.syncing then
                    local keyName = (typeof(newKey) == "EnumItem") and newKey.Name or tostring(newKey)
                    opts.Callback(keyName)
                    if not opts.NoAutoSave then cfgMgr.scheduleSave() end
                end
            end,
        })
        return {
            Set = function(_, v) pcall(function() elem:SetValue(tostring(v), "Toggle") end) end,
            Raw = elem,
        }
    end
    return api
end

local function extractDropdownSingle(v)
    if type(v) == "table" then return v.Title and tostring(v.Title) or nil end
    if type(v) == "string" and v ~= "" then return v end
    return nil
end

local function extractDropdownItems(selected)
    local items = {}
    if type(selected) == "string" then
        if selected ~= "" then table.insert(items, selected) end
    elseif type(selected) == "table" then
        if selected.Title then
            table.insert(items, tostring(selected.Title))
        else
            local hasStringKey = false
            for k in pairs(selected) do
                if type(k) == "string" then
                    hasStringKey = true
                    break
                end
            end
            for k, v in pairs(selected) do
                if type(k) == "string" then
                    if v == true then table.insert(items, k) end
                elseif not hasStringKey and type(k) == "number" then
                    local label = (type(v) == "table" and v.Title) or tostring(v)
                    if label ~= "" then table.insert(items, label) end
                end
            end
        end
    end
    return items
end

local function bindSync(ctrl, getter)
    if ctrl and ctrl.Set then
        uiRefs.regSync(function() ctrl:Set(getter()) end)
    end
    return ctrl
end

--============================================================
-- [07] COMBAT, AURA, GUN & SMART MASTERY ENGINE
--============================================================
local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function generateHitId()
    local chars = "0123456789abcdef"
    local prefix = tostring(player.UserId):sub(2, 4)
    local out = {}
    for i = 1, 5 do
        local idx = math.random(1, 16)
        out[i] = chars:sub(idx, idx)
    end
    return prefix .. table.concat(out)
end

local function encodeNetName(remoteName)
    local serverTime = workspace:GetServerTimeNow()
    local key = math.floor(serverTime / 10 % 10) + 1
    local out = table.create(#remoteName)
    for i = 1, #remoteName do
        out[i] = string.char(bit32.bxor(string.byte(remoteName, i), key))
    end
    return table.concat(out)
end

local function refreshSimRadius()
    if not sethiddenproperty then return end
    local now = os.clock()
    if now - runtime.lastSimRadiusSet < 0.3 then return end
    runtime.lastSimRadiusSet = now
    pcall(function()
        sethiddenproperty(player, "SimulationRadius", math.huge)
        sethiddenproperty(player, "MaxSimulationRadius", math.huge)
    end)
end

local function refreshCombatRemotes(force)
    if not force and not (cfg.auraEnabled or cfg.auraFruitEnabled or cfg.autoShootGunEnabled or cfg.smartMasteryEnabled) then
        return
    end
    local needDirect = not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent)
    local needEncode = (cfg.auraMode == "Encode") and (not (runtime.proxyRemote and runtime.proxyRemote.Parent) or not runtime.seedVal)
    if not needDirect and not needEncode then return end

    if needEncode and not (runtime.proxyRemote and runtime.proxyRemote.Parent) then
        local folders = { "Util", "Remotes", "Assets", "Common", "FX" }
        for _, fName in ipairs(folders) do
            local f = ReplicatedStorage:FindFirstChild(fName)
            if f then
                for _, obj in ipairs(f:GetChildren()) do
                    if obj:IsA("RemoteEvent") and tonumber(obj.Name) and obj:GetAttribute("Id") then
                        runtime.proxyRemote = obj
                        break
                    end
                end
            end
            if runtime.proxyRemote and runtime.proxyRemote.Parent then break end
        end
    end

    local netMod = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
    if netMod then
        if needDirect then
            runtime.attackRemoteDirect = netMod:FindFirstChild("RE/RegisterAttack")
            runtime.hitRemoteDirect = netMod:FindFirstChild("RE/RegisterHit")
        end
        if needEncode and not runtime.seedVal then
            local sRem = netMod:FindFirstChild("seed")
            if sRem and sRem:IsA("RemoteFunction") then
                local okS, s = pcall(function() return sRem:InvokeServer() end)
                if okS and s then runtime.seedVal = tonumber(s) end
            end
        end
    end
end

spawnLoop(5, refreshCombatRemotes)

local function equipToolByType(toolTipName)
    local c = getChar()
    local hum = getHum(c)
    if not c or not hum or hum.Health <= 0 then return nil end

    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and (t.ToolTip == toolTipName or (toolTipName == "Blox Fruit" and t:GetAttribute("WeaponType") == "Demon Fruit")) then
            return t
        end
    end

    local bp = player:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and (t.ToolTip == toolTipName or (toolTipName == "Blox Fruit" and t:GetAttribute("WeaponType") == "Demon Fruit")) then
                hum:EquipTool(t)
                local ev = t:FindFirstChild("EquipEvent")
                if ev and ev:IsA("RemoteEvent") then
                    pcall(function() ev:FireServer(true) end)
                end
                return t
            end
        end
    end
    return nil
end

local function findFruitTool(equipIfNeeded)
    local c = getChar()
    if not c then return nil, nil end

    local function isFruitTool(t)
        if not t:IsA("Tool") or t:FindFirstChild("EatRemote") then return false end
        if t.ToolTip == "Blox Fruit" or t:GetAttribute("WeaponType") == "Demon Fruit" then
            return true
        end
        return t:FindFirstChild("LeftClickRemote", true) ~= nil
    end

    for _, t in ipairs(c:GetChildren()) do
        if isFruitTool(t) then
            return t, t:FindFirstChild("LeftClickRemote", true)
        end
    end

    local bp = player:FindFirstChild("Backpack")
    if bp then
        local hum = getHum(c)
        for _, t in ipairs(bp:GetChildren()) do
            if isFruitTool(t) then
                if equipIfNeeded and hum and hum.Health > 0 then
                    hum:EquipTool(t)
                    local ev = t:FindFirstChild("EquipEvent")
                    if ev and ev:IsA("RemoteEvent") then
                        pcall(function() ev:FireServer(true) end)
                    end
                end
                return t, t:FindFirstChild("LeftClickRemote", true)
            end
        end
    end
    return nil, nil
end

local BODY_PARTS = { "Head", "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LowerTorso", "ModelHitbox", "RightFoot", "HumanoidRootPart", "Torso" }

local function getBodyPart(model)
    for _, name in ipairs(BODY_PARTS) do
        local p = model:FindFirstChild(name)
        if p and p:IsA("BasePart") then return p end
    end
    return model:FindFirstChildWhichIsA("BasePart")
end

local function getAuraTargets(maxRange, includeMobs, includePlayers)
    local targets = {}
    local hrp = getHRP()
    if not hrp then return targets end
    local myPos = hrp.Position

    if includeMobs then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, e in ipairs(enemies:GetChildren()) do
                if e:IsA("Model") then
                    local lower = e.Name:lower()
                    if not (lower:find("shadow") or lower:find("blank")) then
                        local eHRP = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                        local eHum = e:FindFirstChildOfClass("Humanoid")
                        if eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
                            local d = (myPos - eHRP.Position).Magnitude
                            if d <= maxRange then
                                local owned = false
                                if isnetworkowner then
                                    local okOwn, resOwn = pcall(isnetworkowner, eHRP)
                                    owned = okOwn and resOwn == true
                                end
                                table.insert(targets, { model = e, part = eHRP, dist = d, owned = owned })
                            end
                        end
                    end
                end
            end
        end
    end

    if includePlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Character then
                local pChar = p.Character
                local pHRP = pChar:FindFirstChild("HumanoidRootPart")
                local pHum = pChar:FindFirstChildOfClass("Humanoid")
                if pHRP and pHum and pHum.Health > 0 then
                    local d = (myPos - pHRP.Position).Magnitude
                    if d <= maxRange then
                        table.insert(targets, { model = pChar, part = pHRP, dist = d, owned = true })
                    end
                end
            end
        end
    end

    -- Sap xep dung theo khoang cach gan nhat
    table.sort(targets, function(a, b)
        return a.dist < b.dist
    end)
    return targets
end

local cachedSendHitsFn = nil
local function getSendHitsToServer()
    if cachedSendHitsFn ~= nil then return cachedSendHitsFn or nil end
    local ok, fn = pcall(function()
        local gMod = ReplicatedStorage:FindFirstChild("Global")
        local g = gMod and require(gMod)
        return g and type(g.SendHitsToServer) == "function" and g.SendHitsToServer or false
    end)
    cachedSendHitsFn = (ok and fn) or false
    return cachedSendHitsFn or nil
end

local function getAuraTargetsCached(maxRange, includeMobs, includePlayers)
    local now = os.clock()
    local key = tostring(maxRange) .. ":" .. tostring(includeMobs) .. ":" .. tostring(includePlayers)
    if runtime.auraTargetCache and runtime.auraTargetCacheKey == key and (now - runtime.auraTargetCacheAt) < 0.035 then
        local valid = {}
        for _, t in ipairs(runtime.auraTargetCache) do
            if t.model and t.model.Parent and t.part and t.part.Parent then
                local eHum = t.model:FindFirstChildOfClass("Humanoid")
                if eHum and eHum.Health > 0 then
                    table.insert(valid, t)
                end
            end
        end
        return valid
    end
    local fresh = getAuraTargets(maxRange, includeMobs, includePlayers)
    runtime.auraTargetCache = fresh
    runtime.auraTargetCacheKey = key
    runtime.auraTargetCacheAt = now
    return fresh
end

local function fireCombatControllerHit(targets, weaponTool)
    if #targets == 0 then return false end
    local count = math.min(#targets, 16)
    local hrp = getHRP()
    local nearCap = (hrp and hrp:FindFirstChild("Buddha")) and 125 or 75

    -- Chi uu tien owned trong tam melee that (<= nearCap) de tranh quai o xa 400-800 studs cuop firstPart lam server huy goi hit
    local primaryIdx = 1
    for i = 1, count do
        if targets[i].dist <= nearCap and targets[i].owned then
            primaryIdx = i
            break
        end
    end

    local otherTargets, firstPart = {}, nil
    local primaryTarget = targets[primaryIdx]
    firstPart = primaryTarget and (getBodyPart(primaryTarget.model) or primaryTarget.part) or nil

    for i = 1, count do
        local t = targets[i]
        local part = getBodyPart(t.model) or t.part
        if part then
            if not firstPart then
                firstPart = part
            elseif i ~= primaryIdx then
                table.insert(otherTargets, { t.model, part })
            end
        end
    end
    if not firstPart then return false end

    local attackDur = (weaponTool and 0.45) or 0
    local sendHits = getSendHitsToServer()
    local useEncodeAtk = (cfg.auraMode == "Encode" and runtime.proxyRemote and runtime.seedVal)
    local atkN, arg2 = nil, nil
    if useEncodeAtk then
        local rId = tonumber(runtime.proxyRemote:GetAttribute("Id"))
        if rId then
            atkN = encodeNetName("RE/RegisterAttack")
            arg2 = bit32.bxor(rId + 909090, runtime.seedVal * 2)
        else
            useEncodeAtk = false
        end
    end

    runtime.auraComboIndex = (runtime.auraComboIndex % 4) + 1
    if useEncodeAtk then
        pcall(function()
            runtime.proxyRemote:FireServer(atkN, arg2, attackDur, runtime.auraComboIndex)
        end)
    elseif runtime.attackRemoteDirect then
        pcall(function()
            runtime.attackRemoteDirect:FireServer(attackDur, runtime.auraComboIndex)
        end)
    end

    -- Global.SendHitsToServer da tu di qua Net virtual proxy + dung token v3 dang ky voi server
    if sendHits then
        pcall(sendHits, firstPart, otherTargets)
    elseif runtime.hitRemoteDirect then
        local hitToken = generateHitId()
        pcall(function()
            runtime.hitRemoteDirect:FireServer(firstPart, otherTargets, nil, hitToken)
        end)
    end
    return true
end

local function performMeleeAura(forceRun)
    if not forceRun then
        if not cfg.auraEnabled then return end
        if cfg.smartMasteryEnabled and runtime.masteryFinishActive
            and (cfg.masteryFinishWeapon == "Gun" or cfg.masteryFinishWeapon == "Blox Fruit") then
            return
        end
    end
    local now = os.clock()
    local delaySec = math.max(tonumber(cfg.auraDelay) or 0, 0)
    if delaySec > 0 and (now - runtime.lastHitTime) < delaySec then return end
    runtime.lastHitTime = now

    local targets = getAuraTargetsCached(cfg.auraRadius, cfg.auraTargetMobs, cfg.auraTargetPlayers)
    if #targets == 0 then return end
    fireCombatControllerHit(targets, nil)
end

local function computeFruitAimDir(hrp, targetPos)
    local offset = targetPos - hrp.Position
    local mode = tostring(cfg.fruitAimMode or "Auto")
    local use3D = mode:find("3D Aim") or (mode:find("Auto") and math.abs(offset.Y) > 6)
    local aimVec = use3D and offset or (offset * Vector3.new(1, 0, 1))
    if aimVec.Magnitude > 0.01 then
        return aimVec.Unit
    end
    return hrp.CFrame.LookVector
end

local function performFruitAura(forceRun)
    if not forceRun then
        if not cfg.auraFruitEnabled then return end
        if cfg.smartMasteryEnabled and runtime.masteryFinishActive and cfg.masteryFinishWeapon ~= "Blox Fruit" then
            return
        end
    end
    local now = os.clock()
    if now - runtime.lastFruitAttack < math.max(cfg.auraFruitDelay, 0.035) then return end

    local ok, err = pcall(function()
        local c = getChar()
        local hrp = getHRP(c)
        local hum = getHum(c)
        if not c or not hrp or not hum or hum.Health <= 0 then
            runtime.lastFruitDebug = "no_char"
            return
        end

        local targets = getAuraTargets(cfg.auraFruitRadius, cfg.auraTargetMobs, cfg.auraTargetPlayers)
        if #targets == 0 then
            runtime.lastFruitDebug = "no_target"
            return
        end

        local tool, leftClickRemote = findFruitTool(forceRun or cfg.autoEquipFruit)
        if not tool then
            runtime.lastFruitDebug = "no_fruit_tool"
            return
        end

        runtime.lastFruitAttack = now
        local skillIdx = math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)

        if leftClickRemote and leftClickRemote:IsA("RemoteEvent") then
            groundRayParams.FilterDescendantsInstances = { c }
            local rayDist = hum.HipHeight + hrp.Size.Y * 0.5 + 4
            local onGround = workspace:Raycast(hrp.Position, Vector3.new(0, -rayDist, 0), groundRayParams) ~= nil

            -- Prefer targets within actual fruit M1 reach (<= 75 studs) if any are nearby
            local pool = {}
            for _, t in ipairs(targets) do
                if t.dist <= 75 then table.insert(pool, t) end
            end
            if #pool == 0 then pool = targets end

            local pickedTarget = pool[1]
            if cfg.fruitSweep360 and #pool > 1 then
                local distinct = {}
                for _, t in ipairs(pool) do
                    if t.part and t.part.Parent then
                        local dir = computeFruitAimDir(hrp, t.part.Position)
                        local dup = false
                        for _, prev in ipairs(distinct) do
                            if dir:Dot(prev.dir) > 0.85 then dup = true break end
                        end
                        if not dup then
                            table.insert(distinct, { target = t, dir = dir })
                            if #distinct >= 8 then break end
                        end
                    end
                end
                if #distinct > 0 then
                    runtime.fruitSweepCursor = ((runtime.fruitSweepCursor or 0) % #distinct) + 1
                    local entry = distinct[runtime.fruitSweepCursor]
                    pickedTarget = entry.target
                    leftClickRemote:FireServer(entry.dir, skillIdx, onGround)
                end
            elseif pickedTarget and pickedTarget.part and pickedTarget.part.Parent then
                local dir = computeFruitAimDir(hrp, pickedTarget.part.Position)
                leftClickRemote:FireServer(dir, skillIdx, onGround)
            end

            runtime.fruitFires = (runtime.fruitFires or 0) + 1
            runtime.lastFruitDebug = string.format("fired_lcr(s%d):%s->%s", skillIdx, tostring(tool.Name), tostring(pickedTarget and pickedTarget.model.Name or "?"))
        else
            -- Newer MovesetV2 Demon Fruits route M1s through CombatController (RegisterAttack + RegisterHit)
            fireCombatControllerHit(targets, tool)
            runtime.fruitFires = (runtime.fruitFires or 0) + 1
            runtime.lastFruitDebug = "fired_cc:" .. tostring(tool.Name) .. "->" .. tostring(targets[1].model.Name)
        end
    end)
    if not ok then
        runtime.lastFruitDebug = "err:" .. tostring(err)
    end
end

-- Silent rieng biet cho Tu Dong Ban Sung (tach hoan toan khoi Silent PvP)
_G.J4F_GUN_FARM_SILENT = { active = false, pos = nil }

local function ensureGunTargetHook()
    if state.gunTargetHooked then return end
    local okCU, cu = pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("CombatUtil")
        return mod and require(mod) or nil
    end)
    if okCU and type(cu) == "table" and type(cu.GetTargetPosition) == "function" then
        if not _G.J4F_ORIG_GET_TARGET_POS then
            _G.J4F_ORIG_GET_TARGET_POS = cu.GetTargetPosition
        end
        local origGetTargetPos = _G.J4F_ORIG_GET_TARGET_POS
        cu.GetTargetPosition = function(self, originPos, aimPos, range, ...)
            local gunFarm = _G.J4F_GUN_FARM_SILENT
            if gunFarm and gunFarm.active and gunFarm.pos then
                aimPos = gunFarm.pos
            else
                local st = _G.J4F_SILENT_STATE
                if st and st.active and st.pos then
                    aimPos = st.pos
                end
            end
            return origGetTargetPos(self, originPos, aimPos, range, ...)
        end
        _G.J4F_GUN_SILENT_HOOKED = true
        state.gunTargetHooked = true
    end
end

local function findNearestGunMob(myPos, maxRange)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil, nil end
    local bestMob, bestHRP, bestDist = nil, nil, maxRange
    for _, e in ipairs(enemies:GetChildren()) do
        if e:IsA("Model") then
            local lower = e.Name:lower()
            if not (lower:find("shadow") or lower:find("blank")) then
                local eHRP = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                local eHum = e:FindFirstChildOfClass("Humanoid")
                if eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
                    local d = (myPos - eHRP.Position).Magnitude
                    if d <= bestDist then
                        bestDist = d
                        bestMob = e
                        bestHRP = eHRP
                    end
                end
            end
        end
    end
    return bestMob, bestHRP
end

local function getEquippedGun(c)
    if not c then return nil end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and (t.ToolTip == "Gun" or t:GetAttribute("WeaponType") == "Gun") then
            return t
        end
    end
    return nil
end

local function performAutoShootGun(forceRun)
    if not forceRun then
        if not cfg.autoShootGunEnabled then return end
        if cfg.smartMasteryEnabled and runtime.masteryFinishActive and cfg.masteryFinishWeapon ~= "Gun" then
            if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
            _G.J4F_GUN_FARM_SILENT.active = false
            _G.J4F_GUN_FARM_SILENT.pos = nil
            return
        end
    end
    local now = os.clock()
    if now - runtime.lastGunShootAttempt < 0.12 then return end
    runtime.lastGunShootAttempt = now

    local c = getChar()
    local hrp = getHRP(c)
    local hum = getHum(c)
    if not c or not hrp or not hum or hum.Health <= 0 then
        if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
        _G.J4F_GUN_FARM_SILENT.active = false
        _G.J4F_GUN_FARM_SILENT.pos = nil
        return
    end

    local gunTool = getEquippedGun(c)
    if not gunTool then
        if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
        _G.J4F_GUN_FARM_SILENT.active = false
        _G.J4F_GUN_FARM_SILENT.pos = nil
        if forceRun or cfg.autoEquipGun then
            equipToolByType("Gun")
        end
        return
    end

    local mob, mobHRP = findNearestGunMob(hrp.Position, cfg.autoShootGunRange or 300)
    if not mob or not mobHRP then
        if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
        _G.J4F_GUN_FARM_SILENT.active = false
        _G.J4F_GUN_FARM_SILENT.pos = nil
        return
    end

    local mobVel = mobHRP.AssemblyLinearVelocity
    local aimPos = mobHRP.Position + Vector3.new(mobVel.X, math.clamp(mobVel.Y, -40, 40), mobVel.Z) * 0.08

    -- Neu sung Gatling (vd Dragonstorm) dang giu ban -> chi cap nhat muc tieu Silent Quai rieng
    if gunTool:GetAttribute("IsAutoShooting") then
        _G.J4F_GUN_FARM_SILENT.active = true
        _G.J4F_GUN_FARM_SILENT.pos = aimPos
        return
    end

    local ptr = gunTool:FindFirstChild("LocalEquippedWeaponPointer")
    if not ptr or not ptr.Value then return end
    if not gunTool.Enabled or gunTool:GetAttribute("IsReloading_Client") then return end
    local shotsLeft = gunTool:GetAttribute("LocalShotsLeft")
    if shotsLeft ~= nil and shotsLeft < 1 then return end

    if not runtime.cachedCombatUtil then
        local ok, m = pcall(function() return require(ReplicatedStorage.Modules.CombatUtil) end)
        if ok then runtime.cachedCombatUtil = m end
    end
    if not runtime.cachedCombatController then
        local ok, m = pcall(function() return require(ReplicatedStorage.Controllers.CombatController) end)
        if ok then runtime.cachedCombatController = m end
    end
    local cu, cc = runtime.cachedCombatUtil, runtime.cachedCombatController
    if not cu or not cc or type(cc.Attack) ~= "function" then return end

    local okCan, canAtk = pcall(function()
        return cu:CanAttack(c, "Gun") and not cu:IsGunReloading(gunTool)
    end)
    if not okCan or not canAtk then return end

    ensureGunTargetHook()

    -- Fake input an toan (khong gui click chuot hay phim, khong gian doan luc dang chat)
    local stateCallbacks = {}
    local fakeInput = {
        UserInputType = Enum.UserInputType.MouseButton1,
        UserInputState = Enum.UserInputState.Begin,
        GetPropertyChangedSignal = function(_, prop)
            return {
                Connect = function(_, cb)
                    if prop == "UserInputState" then table.insert(stateCallbacks, cb) end
                    return { Disconnect = function() end }
                end,
            }
        end,
    }
    runtime.gunGatlingStop = function()
        fakeInput.UserInputState = Enum.UserInputState.End
        for _, cb in ipairs(stateCallbacks) do pcall(cb) end
        table.clear(stateCallbacks)
        runtime.gunGatlingStop = nil
    end

    _G.J4F_GUN_FARM_SILENT.active = true
    _G.J4F_GUN_FARM_SILENT.pos = aimPos
    pcall(function()
        cc:Attack(gunTool, fakeInput)
    end)
    if not gunTool:GetAttribute("IsAutoShooting") then
        _G.J4F_GUN_FARM_SILENT.active = false
        _G.J4F_GUN_FARM_SILENT.pos = nil
        runtime.gunGatlingStop = nil
    end
end

local function applyFastM1()
    local c = getChar()
    if not c then return end
    local atkVal, fruitCdVal
    if cfg.fastM1Enabled then
        -- Verified in ReplicatedStorage.Modules.FruitM1Speed:
        -- math.clamp(1 - (FruitTAPCooldown or 0), 0.05, 1)
        local fruitCdAttr = math.clamp(1 - (1 / math.max(cfg.fastFruitMultiplier, 1)), 0, 0.95)
        if cfg.fastFruitMultiplier >= 5 then fruitCdAttr = 0.95 end
        atkVal = cfg.fastMeleeMultiplier
        fruitCdVal = fruitCdAttr
    elseif cfg.auraFruitEnabled then
        atkVal = 1
        fruitCdVal = 0.95
    else
        atkVal = 1
        fruitCdVal = 0
    end
    if c:GetAttribute("AttackSpeedMultiplier") ~= atkVal then
        c:SetAttribute("AttackSpeedMultiplier", atkVal)
    end
    if c:GetAttribute("FruitTAPCooldown") ~= fruitCdVal then
        c:SetAttribute("FruitTAPCooldown", fruitCdVal)
    end
end

local function performSmartMasteryAttack()
    if not cfg.smartMasteryEnabled or not runtime.masteryFinishActive or not cfg.masteryUseM1 then
        return
    end
    local finishType = cfg.masteryFinishWeapon
    if finishType == "Gun" then
        performAutoShootGun(true)
    elseif finishType == "Blox Fruit" then
        performFruitAura(true)
    else
        performMeleeAura(true)
    end
end

local function syncCombatConnections()
    if runtime.auraConnection then
        pcall(function() runtime.auraConnection:Disconnect() end)
        runtime.auraConnection = nil
    end
    if runtime.auraRenderConnection then
        pcall(function() runtime.auraRenderConnection:Disconnect() end)
        runtime.auraRenderConnection = nil
    end
    if runtime.auraSteppedConnection then
        pcall(function() runtime.auraSteppedConnection:Disconnect() end)
        runtime.auraSteppedConnection = nil
    end
    if cfg.auraEnabled then
        local style = tostring(cfg.auraSpeedStyle or "Thuong (Heartbeat)")
        runtime.auraConnection = RunService.Heartbeat:Connect(function() performMeleeAura(false) end)
        if style:find("Nhanh") or style:find("Super") then
            runtime.auraRenderConnection = RunService.RenderStepped:Connect(function() performMeleeAura(false) end)
        end
        if style:find("Super") then
            runtime.auraSteppedConnection = RunService.Stepped:Connect(function() performMeleeAura(false) end)
        end
    end

    if cfg.auraFruitEnabled and not runtime.fruitConnection then
        runtime.fruitConnection = RunService.Heartbeat:Connect(function() performFruitAura(false) end)
        applyFastM1()
    elseif not cfg.auraFruitEnabled and runtime.fruitConnection then
        pcall(function() runtime.fruitConnection:Disconnect() end)
        runtime.fruitConnection = nil
        applyFastM1()
    end

    if cfg.autoShootGunEnabled and not runtime.gunShootConnection then
        runtime.gunShootConnection = RunService.Heartbeat:Connect(function() performAutoShootGun(false) end)
    elseif not cfg.autoShootGunEnabled and runtime.gunShootConnection then
        pcall(function() runtime.gunShootConnection:Disconnect() end)
        runtime.gunShootConnection = nil
        if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
        if _G.J4F_GUN_FARM_SILENT then
            _G.J4F_GUN_FARM_SILENT.active = false
            _G.J4F_GUN_FARM_SILENT.pos = nil
        end
    end

    if cfg.smartMasteryEnabled and not runtime.masteryConnection then
        runtime.masteryConnection = RunService.Heartbeat:Connect(performSmartMasteryAttack)
    elseif not cfg.smartMasteryEnabled and runtime.masteryConnection then
        pcall(function() runtime.masteryConnection:Disconnect() end)
        runtime.masteryConnection = nil
        runtime.masteryFinishActive = false
        if not cfg.autoShootGunEnabled then
            if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
            if _G.J4F_GUN_FARM_SILENT then
                _G.J4F_GUN_FARM_SILENT.active = false
                _G.J4F_GUN_FARM_SILENT.pos = nil
            end
        end
    end

    if cfg.auraEnabled or cfg.auraFruitEnabled or cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
        local missingDirect = not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent)
        local missingEncode = (cfg.auraMode == "Encode") and (not (runtime.proxyRemote and runtime.proxyRemote.Parent) or not runtime.seedVal)
        if missingDirect or missingEncode then
            task.spawn(refreshCombatRemotes, true)
        end
    end
end

--============================================================
-- [08] HITBOX EXPANDER
--============================================================
local function saveOrigPart(p)
    if not state.originalHitbox[p] then
        state.originalHitbox[p] = {
            Size = p.Size,
            Transparency = p.Transparency,
            CanCollide = p.CanCollide,
            Color = p.Color,
            Material = p.Material,
        }
    end
end

local function applyHitboxPart(p, size, show, color)
    local targetSize = Vector3.new(size, size, size)
    if p.Size ~= targetSize then p.Size = targetSize end
    p.Transparency = show and 0.55 or 1
    p.CanCollide = false
    if show then
        p.Color = color
        p.Material = Enum.Material.ForceField
    end
end

local function restoreHitboxPart(p)
    local o = state.originalHitbox[p]
    if o and p and p.Parent then
        p.Size = o.Size
        p.Transparency = o.Transparency
        p.CanCollide = o.CanCollide
        p.Color = o.Color
        p.Material = o.Material
        state.originalHitbox[p] = nil
    end
end

local function disableHitbox(tt)
    local c = getChar()
    if tt == "self" and c then
        for n, _ in pairs(cfg.selectedBodyParts.self) do
            local p = c:FindFirstChild(n)
            if p then restoreHitboxPart(p) end
        end
    elseif tt == "others" then
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character then
                for n, _ in pairs(cfg.selectedBodyParts.others) do
                    local pt = p.Character:FindFirstChild(n)
                    if pt then restoreHitboxPart(pt) end
                end
            end
        end
    elseif tt == "mob" then
        local playerChars = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                playerChars[plr.Character] = true
            end
        end
        local toRestore = {}
        for p in pairs(state.originalHitbox) do
            if p and p.Parent then
                local isPlayerPart = false
                for ch in pairs(playerChars) do
                    if p:IsDescendantOf(ch) then
                        isPlayerPart = true
                        break
                    end
                end
                if not isPlayerPart then
                    table.insert(toRestore, p)
                end
            else
                state.originalHitbox[p] = nil
            end
        end
        for _, p in ipairs(toRestore) do
            restoreHitboxPart(p)
        end
    end
end

local function expandHitbox(tt)
    local c = getChar()
    if tt == "self" and c then
        for n, e in pairs(cfg.selectedBodyParts.self) do
            if e then
                local p = c:FindFirstChild(n)
                if p and p:IsA("BasePart") then
                    saveOrigPart(p)
                    applyHitboxPart(p, cfg.hitboxSize.self, cfg.showHitbox.self, Color3.fromRGB(0, 255, 100))
                end
            end
        end
    elseif tt == "others" then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= player and p.Character then
                for n, e in pairs(cfg.selectedBodyParts.others) do
                    if e then
                        local pt = p.Character:FindFirstChild(n)
                        if pt and pt:IsA("BasePart") then
                            saveOrigPart(pt)
                            applyHitboxPart(pt, cfg.hitboxSize.others, cfg.showHitbox.others, Color3.fromRGB(255, 60, 60))
                        end
                    end
                end
            end
        end
    elseif tt == "mob" then
        local now = os.clock()
        if now - runtime.mobHitboxCache.lastScan > (isMobile and 2 or 1.2) then
            runtime.mobHitboxCache.lastScan = now
            table.clear(runtime.mobHitboxCache.list)
            pcall(function()
                local folder = nil
                local pathStr = tostring(cfg.mobPath or "")
                if pathStr ~= "" then
                    local cur = workspace
                    local segs = pathStr:split(".")
                    local startIdx = (segs[1] and segs[1]:lower() == "workspace") and 2 or 1
                    for i = startIdx, #segs do
                        local seg = segs[i]:match("^%s*(.-)%s*$")
                        if seg and seg ~= "" then
                            cur = cur and cur:FindFirstChild(seg)
                        end
                    end
                    folder = cur
                end
                folder = folder or workspace:FindFirstChild("Enemies") or workspace
                for _, d in ipairs(folder:GetChildren()) do
                    if d:IsA("Model") and d:FindFirstChildOfClass("Humanoid") then
                        table.insert(runtime.mobHitboxCache.list, d)
                    end
                end
            end)
        end
        for _, m in ipairs(runtime.mobHitboxCache.list) do
            local hum = m.Parent and m:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                for n, e in pairs(cfg.selectedBodyParts.mob) do
                    if e then
                        local pt = m:FindFirstChild(n)
                        if pt and pt:IsA("BasePart") then
                            saveOrigPart(pt)
                            applyHitboxPart(pt, cfg.hitboxSize.mob, cfg.showHitbox.mob, Color3.fromRGB(255, 165, 0))
                        end
                    end
                end
            end
        end
    end
end

--============================================================
-- [09] ISLANDS & ESP (PLAYER / ISLAND / FRUIT / BERRY)
--============================================================
local islandPatterns = {
    ["Mirage Island"] = { "MysticIsland", "Mirage Island", "MirageIsland" },
    ["Kitsune Island"] = { "KitsuneIsland", "Kitsune Island" },
    ["Prehistoric Island"] = { "PrehistoricIsland", "Prehistoric Island" },
}

local function findIsland(islandName)
    local pats = islandPatterns[islandName]
    if not pats then return nil end
    local locs = {
        workspace:FindFirstChild("Map"),
        workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations"),
    }
    for _, folder in ipairs(locs) do
        if folder then
            for _, v in ipairs(folder:GetChildren()) do
                local lower = v.Name:lower()
                for _, p in ipairs(pats) do
                    if lower:find(p:lower(), 1, true) then
                        return v
                    end
                end
            end
        end
    end
    return nil
end

local function clearBillboardMap(tbl)
    if next(tbl) == nil then return end
    for k, bb in pairs(tbl) do
        if bb and bb.Parent then pcall(function() bb:Destroy() end) end
        tbl[k] = nil
    end
end

local espMetaByBB = setmetatable({}, { __mode = "k" })

local function createLabelBillboard(name, adornee, textColor)
    local bb = Instance.new("BillboardGui")
    bb.Name = name
    bb.Adornee = adornee
    bb.Size = UDim2.new(0, 170, 0, 44)
    bb.StudsOffset = Vector3.new(0, 3.5, 0)
    bb.AlwaysOnTop = true

    local lbl = Instance.new("TextLabel")
    lbl.Name = "InfoLabel"
    lbl.Size = UDim2.new(1, 0, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 13
    lbl.TextColor3 = textColor
    lbl.TextStrokeTransparency = 0.25
    lbl.Parent = bb

    espMetaByBB[bb] = { lbl = lbl, lastText = nil }
    return bb, lbl
end

local function formatShortNum(n)
    n = tonumber(n) or 0
    if n >= 1e6 then
        return string.format("%.1fM", n / 1e6)
    elseif n >= 1e3 then
        return string.format("%.0fK", n / 1e3)
    end
    return tostring(math.floor(n))
end

local function refreshAllyCache()
    local now = os.clock()
    if now - (runtime.allyCacheAt or 0) < 0.5 then return end
    runtime.allyCacheAt = now
    local cache = runtime.allyCacheSet
    if not cache then
        cache = {}
        runtime.allyCacheSet = cache
    else
        table.clear(cache)
    end
    local pg = player:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local alliesFrame = main and main:FindFirstChild("Allies")
    local container = alliesFrame and alliesFrame:FindFirstChild("Container")
    local alliesTab = container and container:FindFirstChild("Allies")
    if not alliesTab then return end
    local scroll = alliesTab:FindFirstChild("ScrollingFrame")
    local listRoot = (scroll and scroll:FindFirstChild("Frame")) or scroll or alliesTab
    for _, child in ipairs(listRoot:GetChildren()) do
        if child.Name ~= "Template" and child:IsA("GuiObject") then
            cache[child.Name:lower()] = true
            local nameLbl = child:FindFirstChild("TextLabel")
            if nameLbl and nameLbl:IsA("TextLabel") and nameLbl.Text ~= "" then
                cache[nameLbl.Text:lower()] = true
            end
        end
    end
end

local function isPlayerAlly(other)
    if not other or other == player then return true end
    if player.Team and other.Team and player.Team == other.Team and player.Team.Name == "Marines" then
        return true
    end
    refreshAllyCache()
    return runtime.allyCacheSet ~= nil and runtime.allyCacheSet[other.Name:lower()] == true
end

local ESP_COLORS = {
    white = Color3.fromRGB(255, 255, 255),
    safe = Color3.fromRGB(96, 200, 255),
    pvpOff = Color3.fromRGB(165, 175, 190),
    combat = Color3.fromRGB(255, 105, 115),
    ally = Color3.fromRGB(90, 230, 145),
    pvpOn = Color3.fromRGB(255, 220, 110),
    fovLocked = Color3.fromRGB(248, 113, 113),
    fovIdle = Color3.fromRGB(96, 165, 250),
}
local espIntelScratch = {}

local function getPlayerPvpIntel(p, c)
    local isSafe = (c:FindFirstChildOfClass("ForceField") ~= nil) or (c:GetAttribute("InSafeZone") == true)
    local inCombat = (c:GetAttribute("InCombat") == true)
    local pvpDisabled = (p:GetAttribute("PvpDisabled") == true)
        or (c:GetAttribute("PvpDisabled") == true)
        or (c:FindFirstChild("PvpDisabled") ~= nil)
    local isAlly = isPlayerAlly(p)

    local statusTag, statusColor
    if isSafe then
        statusTag, statusColor = "[SAFE]", ESP_COLORS.safe
    elseif pvpDisabled then
        statusTag, statusColor = "[PvP OFF]", ESP_COLORS.pvpOff
    elseif inCombat then
        statusTag, statusColor = "[COMBAT]", ESP_COLORS.combat
    elseif isAlly then
        statusTag, statusColor = "[ALLY]", ESP_COLORS.ally
    else
        statusTag, statusColor = "[PvP ON]", ESP_COLORS.pvpOn
    end

    table.clear(espIntelScratch)
    local ls = p:FindFirstChild("leaderstats")
    local bountyVal = ls and (ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty"))
    if bountyVal and bountyVal:IsA("ValueBase") then
        local num = tonumber(bountyVal.Value) or 0
        if num > 0 then
            table.insert(espIntelScratch, "B:" .. formatShortNum(num))
        end
    end

    if c:FindFirstChild("KenDisabled") then
        table.insert(espIntelScratch, "Ken:VO")
    elseif c:HasTag("Ken") or c:GetAttribute("KenActive") == true or c:FindFirstChild("ObservationActive") then
        table.insert(espIntelScratch, "Ken:ON")
    end

    local v4Trans = c:FindFirstChild("RaceTransformed")
    local v4Energy = c:FindFirstChild("RaceEnergy")
    if v4Trans and v4Trans:IsA("BoolValue") and v4Trans.Value then
        table.insert(espIntelScratch, "V4:AWAKE!")
    elseif v4Energy and v4Energy:IsA("NumberValue") and v4Energy.Value > 0.01 then
        table.insert(espIntelScratch, string.format("V4:%d%%", math.clamp(math.floor(v4Energy.Value * 100 + 0.5), 0, 100)))
    end

    local stun = c:FindFirstChild("Stun")
    if stun and stun:IsA("ValueBase") and (tonumber(stun.Value) or 0) > 0 then
        table.insert(espIntelScratch, "STUN")
    end

    local tool = c:FindFirstChildOfClass("Tool")
    if tool and tool.Name ~= "" then
        local tName = tool.Name
        if #tName > 18 then tName = tName:sub(1, 16) .. ".." end
        table.insert(espIntelScratch, tName)
    end

    return statusTag, statusColor, (#espIntelScratch > 0 and table.concat(espIntelScratch, " | ") or "")
end

local function updatePlayerESP()
    if not cfg.espEnabled then
        clearBillboardMap(state.espBillboards)
        return
    end
    local hrp = getHRP()
    local myPos = hrp and hrp.Position or nil
    local wantText = cfg.espShowText == true
    local wantBar = cfg.espShowBar == true
    local wantIntel = cfg.espShowIntel == true
    local anyVisual = wantText or wantBar or wantIntel

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            local pChar = p.Character
            local pHRP = pChar and pChar:FindFirstChild("HumanoidRootPart")
            local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
            if pChar and pHRP and pHum and pHum.Health > 0 then
                local bb = state.espBillboards[p]
                local meta = bb and espMetaByBB[bb] or nil
                -- Tu tao lai neu nguoi choi vua hoi sinh (bb cu khac character)
                if not bb or not bb.Parent or bb.Parent ~= pChar or not meta then
                    if bb and bb.Parent then pcall(function() bb:Destroy() end) end
                    local newBB, lbl = createLabelBillboard("J4F_PlayerESP", pHRP, ESP_COLORS.white)
                    newBB.Size = UDim2.new(0, 270, 0, 50)
                    newBB.StudsOffset = Vector3.new(0, 3.8, 0)
                    if lbl then
                        lbl.Size = UDim2.new(1, 0, 0, 18)
                    end

                    local barBg = Instance.new("Frame")
                    barBg.Name = "BarBg"
                    barBg.Size = UDim2.new(0.7, 0, 0, 5)
                    barBg.Position = UDim2.new(0.15, 0, 0, 20)
                    barBg.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
                    barBg.BorderSizePixel = 0
                    barBg.Parent = newBB

                    local barFill = Instance.new("Frame")
                    barFill.Name = "BarFill"
                    barFill.Size = UDim2.new(1, 0, 1, 0)
                    barFill.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
                    barFill.BorderSizePixel = 0
                    barFill.Parent = barBg

                    local intelLbl = Instance.new("TextLabel")
                    intelLbl.Name = "IntelLabel"
                    intelLbl.Size = UDim2.new(1, 0, 0, 18)
                    intelLbl.Position = UDim2.new(0, 0, 0, 27)
                    intelLbl.BackgroundTransparency = 1
                    intelLbl.Font = Enum.Font.GothamMedium
                    intelLbl.TextSize = 11
                    intelLbl.TextColor3 = Color3.fromRGB(215, 230, 255)
                    intelLbl.TextStrokeTransparency = 0.25
                    intelLbl.Text = ""
                    intelLbl.Parent = newBB

                    newBB.Adornee = pChar:FindFirstChild("Head") or pHRP
                    newBB.Parent = pChar
                    state.espBillboards[p] = newBB
                    bb = newBB
                    meta = {
                        lbl = lbl,
                        barBg = barBg,
                        barFill = barFill,
                        intelLbl = intelLbl,
                        lastEnabled = true,
                        lastShowText = nil,
                        lastShowBar = nil,
                        lastShowIntel = nil,
                        lastText = nil,
                        lastColor = nil,
                        lastPctInt = -1,
                        lastIntel = nil,
                    }
                    espMetaByBB[bb] = meta
                end

                if meta.lastEnabled ~= anyVisual then
                    meta.lastEnabled = anyVisual
                    bb.Enabled = anyVisual
                end
                if anyVisual then
                    local pct = math.clamp(pHum.Health / math.max(pHum.MaxHealth, 1), 0, 1)
                    local pctInt = math.floor(pct * 100 + 0.5)
                    local statusTag, statusColor, intelText = nil, ESP_COLORS.white, ""
                    if wantIntel then
                        statusTag, statusColor, intelText = getPlayerPvpIntel(p, pChar)
                    end

                    local lbl = meta.lbl
                    if lbl then
                        if meta.lastShowText ~= wantText then
                            meta.lastShowText = wantText
                            lbl.Visible = wantText
                        end
                        if wantText then
                            local dist = myPos and math.floor((myPos - pHRP.Position).Magnitude) or 0
                            local nextText = wantIntel
                                and string.format("%s [%dm] • %d%% %s", p.DisplayName, dist, pctInt, statusTag)
                                or string.format("%s [%dm] • %d%%", p.DisplayName, dist, pctInt)
                            if meta.lastText ~= nextText then
                                meta.lastText = nextText
                                lbl.Text = nextText
                            end
                            local nextColor = wantIntel and statusColor or ESP_COLORS.white
                            if meta.lastColor ~= nextColor then
                                meta.lastColor = nextColor
                                lbl.TextColor3 = nextColor
                            end
                        end
                    end

                    local barBg = meta.barBg
                    if barBg then
                        if meta.lastShowBar ~= wantBar then
                            meta.lastShowBar = wantBar
                            barBg.Visible = wantBar
                        end
                        if wantBar and meta.lastPctInt ~= pctInt then
                            meta.lastPctInt = pctInt
                            local fill = meta.barFill
                            if fill then
                                fill.Size = UDim2.new(pct, 0, 1, 0)
                                fill.BackgroundColor3 = Color3.fromHSV(pct * 0.33, 0.85, 0.95)
                            end
                        end
                    end

                    local intelLbl = meta.intelLbl
                    if intelLbl then
                        local showIntel = wantIntel and intelText ~= ""
                        if meta.lastShowIntel ~= showIntel then
                            meta.lastShowIntel = showIntel
                            intelLbl.Visible = showIntel
                        end
                        if showIntel and meta.lastIntel ~= intelText then
                            meta.lastIntel = intelText
                            intelLbl.Text = intelText
                        end
                    end
                end
            elseif state.espBillboards[p] then
                pcall(function() state.espBillboards[p]:Destroy() end)
                state.espBillboards[p] = nil
            end
        end
    end
    for p, bb in pairs(state.espBillboards) do
        if not p.Parent or not p.Character then
            if bb and bb.Parent then pcall(function() bb:Destroy() end) end
            state.espBillboards[p] = nil
        end
    end
end

local function updateIslandESP()
    local any = false
    for _, v in pairs(cfg.islandEspList) do
        if v then any = true break end
    end
    if not any then
        clearBillboardMap(state.islandEspBillboards)
        return
    end

    local hrp = getHRP()
    local active = {}
    local colors = {
        ["Mirage Island"] = Color3.fromRGB(80, 220, 255),
        ["Kitsune Island"] = Color3.fromRGB(165, 130, 255),
        ["Prehistoric Island"] = Color3.fromRGB(255, 160, 75),
    }
    for name, en in pairs(cfg.islandEspList) do
        if en then
            local obj = (name == "Mirage Island" and runtime.mirage) or (name == "Kitsune Island" and runtime.kitsune) or (name == "Prehistoric Island" and runtime.prehistoric)
            if obj then
                local part = resolvePart(obj)
                if part then
                    active[obj] = true
                    local bb = state.islandEspBillboards[obj]
                    if not bb or not bb.Parent then
                        local newBB = createLabelBillboard("J4F_IslandESP", part, colors[name] or Color3.new(1, 1, 1))
                        newBB.Parent = obj
                        state.islandEspBillboards[obj] = newBB
                        bb = newBB
                    end
                    local meta = espMetaByBB[bb]
                    local lbl = (meta and meta.lbl) or bb:FindFirstChild("InfoLabel")
                    if lbl and hrp then
                        local nextText = string.format("%s [%dm]", name, math.floor((hrp.Position - part.Position).Magnitude))
                        if not meta or meta.lastText ~= nextText then
                            if meta then meta.lastText = nextText end
                            lbl.Text = nextText
                        end
                    end
                end
            end
        end
    end
    for obj, bb in pairs(state.islandEspBillboards) do
        if not active[obj] then
            if bb then bb:Destroy() end
            state.islandEspBillboards[obj] = nil
        end
    end
end

local function updateFruitESP()
    if not cfg.fruitEspEnabled then
        clearBillboardMap(state.fruitEspBillboards)
        return
    end
    local hrp = getHRP()
    local active = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if (obj:IsA("Tool") or obj:IsA("Model")) and (obj.Name:find("Fruit") or obj:GetAttribute("OriginalName")) then
            local part = resolvePart(obj)
            if part then
                active[obj] = true
                local bb = state.fruitEspBillboards[obj]
                if not bb or not bb.Parent then
                    local newBB = createLabelBillboard("J4F_FruitESP", part, Color3.fromRGB(255, 220, 90))
                    newBB.Parent = obj
                    state.fruitEspBillboards[obj] = newBB
                    bb = newBB
                end
                local meta = espMetaByBB[bb]
                local lbl = (meta and meta.lbl) or bb:FindFirstChild("InfoLabel")
                if lbl and hrp then
                    local fname = obj:GetAttribute("OriginalName") or obj.Name
                    local nextText = string.format("Fruit: %s [%dm]", tostring(fname), math.floor((hrp.Position - part.Position).Magnitude))
                    if not meta or meta.lastText ~= nextText then
                        if meta then meta.lastText = nextText end
                        lbl.Text = nextText
                    end
                end
            end
        end
    end
    for obj, bb in pairs(state.fruitEspBillboards) do
        if not active[obj] then
            if bb then bb:Destroy() end
            state.fruitEspBillboards[obj] = nil
        end
    end
end

local BERRY_COLORS = {
    ["White Cloud Berry"] = Color3.fromRGB(245, 250, 255),
    ["Pink Pig Berry"] = Color3.fromRGB(255, 130, 210),
    ["Blue Icicle Berry"] = Color3.fromRGB(95, 205, 255),
    ["Purple Jelly Berry"] = Color3.fromRGB(190, 120, 255),
    ["Red Cherry Berry"] = Color3.fromRGB(255, 85, 95),
    ["Green Toad Berry"] = Color3.fromRGB(80, 235, 125),
    ["Yellow Star Berry"] = Color3.fromRGB(255, 230, 80),
    ["Orange Berry"] = Color3.fromRGB(255, 155, 65),
}

local function clearBerryESP()
    if next(state.berryEspBillboards) == nil then return end
    for k, entry in pairs(state.berryEspBillboards) do
        if type(entry) == "table" then
            if entry.bb and entry.bb.Parent then pcall(function() entry.bb:Destroy() end) end
            if entry.att and entry.att.Parent then pcall(function() entry.att:Destroy() end) end
        elseif entry and entry.Parent then
            pcall(function() entry:Destroy() end)
        end
        state.berryEspBillboards[k] = nil
    end
end

local function updateBerryESP()
    if not cfg.berryEspEnabled then
        clearBerryESP()
        return
    end
    local hrp = getHRP()
    local terrain = workspace.Terrain
    if not terrain then return end
    local uiParent = (type(gethui) == "function" and pcall(gethui) and gethui())
        or game:GetService("CoreGui")
        or player:FindFirstChildOfClass("PlayerGui")
        or terrain

    local seenBushes = runtime.berrySeenScratch
    local active = runtime.berryActiveScratch
    local counts = runtime.berryCountsScratch
    local parts = runtime.berryPartsScratch
    table.clear(seenBushes)
    table.clear(active)

    local function processBush(bush)
        if not bush or not bush.Parent or seenBushes[bush] then return end
        seenBushes[bush] = true

        table.clear(counts)
        local hasAny = false
        local primaryName = nil
        local primaryAttrKey = nil
        for attrName, attrVal in pairs(bush:GetAttributes()) do
            if type(attrName) == "string" and attrName:sub(1, 12) == "_BerryCFrame" and type(attrVal) == "string" and attrVal:find("Berry", 1, true) then
                hasAny = true
                counts[attrVal] = (counts[attrVal] or 0) + 1
                if not primaryName then
                    primaryName = attrVal
                    primaryAttrKey = attrName
                end
            end
        end
        if not hasAny then return end

        local parentModel = bush.Parent
        local pos = nil
        local bushCF = parentModel:GetAttribute("CFrame")
        if typeof(bushCF) == "CFrame" then
            local localOffset = primaryAttrKey and parentModel:GetAttribute(primaryAttrKey)
            if typeof(localOffset) == "CFrame" then
                pos = bushCF:ToWorldSpace(localOffset).Position
            else
                pos = bushCF.Position
            end
        end
        if not pos then
            pos = getInstancePos(parentModel)
        end
        if not pos then return end

        active[bush] = true
        table.clear(parts)
        for bName, cnt in pairs(counts) do
            table.insert(parts, cnt > 1 and (bName .. " x" .. tostring(cnt)) or bName)
        end
        table.sort(parts)
        local displayName = table.concat(parts, " + ")
        local berryColor = BERRY_COLORS[primaryName] or Color3.fromRGB(255, 190, 240)
        local targetWorldPos = pos + Vector3.new(0, 2.5, 0)

        local entry = state.berryEspBillboards[bush]
        if not entry or not entry.att or not entry.att.Parent or not entry.bb or not entry.bb.Parent then
            if entry then
                if entry.bb and entry.bb.Parent then pcall(function() entry.bb:Destroy() end) end
                if entry.att and entry.att.Parent then pcall(function() entry.att:Destroy() end) end
            end
            local att = Instance.new("Attachment")
            att.Name = "J4F_BerryAnchor"
            att.WorldPosition = targetWorldPos
            att.Parent = terrain

            local newBB, lbl = createLabelBillboard("J4F_BerryESP", att, berryColor)
            newBB.Size = UDim2.new(0, 240, 0, 32)
            newBB.StudsOffset = Vector3.new(0, 1.5, 0)
            newBB.MaxDistance = math.huge
            newBB.Parent = uiParent
            if lbl then
                lbl.Size = UDim2.new(1, 0, 1, 0)
            end
            entry = { att = att, bb = newBB, lbl = lbl, lastPos = targetWorldPos, lastColor = berryColor, lastText = nil }
            state.berryEspBillboards[bush] = entry
        elseif not entry.lastPos or (entry.lastPos - targetWorldPos).Magnitude > 0.1 then
            entry.lastPos = targetWorldPos
            entry.att.WorldPosition = targetWorldPos
        end

        local lbl = entry.lbl
        if lbl then
            if entry.lastColor ~= berryColor then
                entry.lastColor = berryColor
                lbl.TextColor3 = berryColor
            end
            local dist = hrp and math.floor((hrp.Position - pos).Magnitude) or 0
            local text = string.format("%s [%dm]", displayName, dist)
            if entry.lastText ~= text then
                entry.lastText = text
                lbl.Text = text
            end
        end
    end

    for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
        processBush(bush)
    end
    for _, bush in ipairs(CollectionService:GetTagged("BerryBushStreamed")) do
        processBush(bush)
    end

    for bush, entry in pairs(state.berryEspBillboards) do
        if not active[bush] then
            if entry.bb and entry.bb.Parent then pcall(function() entry.bb:Destroy() end) end
            if entry.att and entry.att.Parent then pcall(function() entry.att:Destroy() end) end
            state.berryEspBillboards[bush] = nil
        end
    end
    table.clear(seenBushes)
    table.clear(active)
    table.clear(counts)
    table.clear(parts)
end

--============================================================
-- [10] SERVER HOPPER PRO (__ServerBrowser: REGION + LOWEST PLAYER / HIGH BOUNTY)
--============================================================
local HOP_HISTORY_FILE = "j4f_bf_hop_history.json"
local HOP_HISTORY_TTL = 1200 -- 20 phut
local HUB_LOADSTRING_URL = "https://raw.githubusercontent.com/Mobimi/hhhh/main/blox.luau"

local hopStatusPara
local hopRegionDropdown
local function setHopStatus(msg)
    if hopStatusPara then
        pcall(function() hopStatusPara:SetDesc(msg) end)
    end
end

local function formatBountyShort(b)
    b = tonumber(b) or 0
    if b >= 1e6 then
        return string.format("%.1fM", b / 1e6)
    elseif b >= 1e3 then
        return string.format("%.0fK", b / 1e3)
    end
    return tostring(math.floor(b))
end

local function extractRegionCountry(regionStr)
    local s = tostring(regionStr or "Unknown")
    local country = s:match("^([^,]+)") or s
    return country:match("^%s*(.-)%s*$") or "Unknown"
end

local function pruneHopHistory()
    local nowSec = os.time()
    for id, ts in pairs(runtime.hoppedServers) do
        if type(ts) ~= "number" or (nowSec - ts) > HOP_HISTORY_TTL then
            runtime.hoppedServers[id] = nil
        end
    end
end

local function loadHopHistory()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local ok, exists = pcall(isfile, HOP_HISTORY_FILE)
    if not ok or not exists then return end
    local okR, raw = pcall(readfile, HOP_HISTORY_FILE)
    if not okR or type(raw) ~= "string" or raw == "" then return end
    local okJ, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if okJ and type(data) == "table" then
        local nowSec = os.time()
        for id, ts in pairs(data) do
            if type(id) == "string" and type(ts) == "number" and (nowSec - ts) <= HOP_HISTORY_TTL then
                runtime.hoppedServers[id] = ts
            end
        end
    end
end

local function saveHopHistory()
    pruneHopHistory()
    if type(writefile) ~= "function" then return end
    local okE, encoded = pcall(function() return HttpService:JSONEncode(runtime.hoppedServers) end)
    if okE and encoded then
        pcall(writefile, HOP_HISTORY_FILE, encoded)
    end
end

loadHopHistory()

local function queueHubOnTeleport()
    if not cfg.hopAutoReexec or runtime.hopReexecQueued then return end
    local qFn = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if type(qFn) ~= "function" then return end
    runtime.hopReexecQueued = true
    local loader = string.format(
        'if not game:IsLoaded() then game.Loaded:Wait() end; task.wait(1.5); loadstring(game:HttpGet("%s"))()',
        HUB_LOADSTRING_URL
    )
    pcall(qFn, loader)
end

local asiaRegionPriority = {
    ["Singapore"] = 1,
    ["Vietnam"] = 2,
    ["Hong Kong"] = 3,
    ["Malaysia"] = 4,
    ["Indonesia"] = 5,
    ["Japan"] = 6,
    ["Taiwan"] = 7,
    ["South Korea"] = 8,
    ["Thailand"] = 9,
    ["India"] = 10,
}

local function scanServerBrowser(bucketsToScan)
    if runtime.hopScanning then
        while runtime.hopScanning and state.alive do task.wait(0.05) end
        return runtime.hopScannedServers, runtime.hopLastRegionCount or 0
    end
    runtime.hopScanning = true
    local sb = ReplicatedStorage:FindFirstChild("__ServerBrowser")
    local maxP = Players.MaxPlayers or 12
    local merged = {}
    local list = {}
    local regionCounts = {}

    local function ingestBucket(bucketIdx, res)
        if type(res) ~= "table" then return 0 end
        local added = 0
        for jobId, info in pairs(res) do
            if type(jobId) == "string" and type(info) == "table" and not merged[jobId] then
                merged[jobId] = true
                added += 1
                local cnt = tonumber(info.Count) or 0
                local bounty = tonumber(info.Bounty) or 0
                local reg = tostring(info.Region or "Unknown")
                local country = extractRegionCountry(reg)
                local lastUpd = tonumber(info.__LastUpdate) or 0
                table.insert(list, {
                    id = jobId,
                    playing = cnt,
                    maxPlayers = maxP,
                    bounty = bounty,
                    region = reg,
                    country = country,
                    lastUpdate = lastUpd,
                })
                if cnt >= 1 and cnt < maxP and country ~= "???" then
                    regionCounts[country] = (regionCounts[country] or 0) + 1
                end
            end
        end
        if added > 0 then
            runtime.hopLastGoodBucket = bucketIdx
        end
        return added
    end

    if sb and sb:IsA("RemoteFunction") then
        -- Fast path: thu lai bucket da tim thay truoc do trong cung server (~0.1s)
        local fastHit = false
        if runtime.hopLastGoodBucket then
            local okFast, resFast = pcall(function() return sb:InvokeServer(runtime.hopLastGoodBucket) end)
            if okFast and ingestBucket(runtime.hopLastGoodBucket, resFast) >= 50 then
                fastHit = true
            end
        end

        if not fastHit then
            -- Quet du 1..100 bucket giong ServerBrowser goc cua Blox Fruits (server nam ngau nhien o 1 bucket trong 1..100)
            local countBuckets = bucketsToScan or 100
            local done = 0
            for i = 1, countBuckets do
                task.delay((i - 1) * 0.015, function()
                    if not state.alive then
                        done += 1
                        return
                    end
                    local ok, res = pcall(function() return sb:InvokeServer(i) end)
                    if not ok then
                        task.wait(0.25)
                        ok, res = pcall(function() return sb:InvokeServer(i) end)
                    end
                    if ok then
                        ingestBucket(i, res)
                    end
                    done += 1
                end)
            end
            local t0 = os.clock()
            while state.alive and done < countBuckets and os.clock() - t0 < 12 do
                task.wait(0.05)
            end
        end
    end

    runtime.hopScannedServers = list
    runtime.hopLastScanTime = os.clock()
    runtime.hopScanning = false

    -- Cap nhat Dropdown Region (uu tien khu vuc gan VN len dau)
    local regionNames = {}
    for cName in pairs(regionCounts) do
        table.insert(regionNames, cName)
    end
    runtime.hopLastRegionCount = #regionNames
    table.sort(regionNames, function(a, b)
        local pa = asiaRegionPriority[a] or 99
        local pb = asiaRegionPriority[b] or 99
        if pa ~= pb then return pa < pb end
        return (regionCounts[a] or 0) > (regionCounts[b] or 0)
    end)

    local dropdownValues = { "All Regions" }
    local matchedLabel = (cfg.hopRegion == "All Regions") and "All Regions" or nil
    for _, cName in ipairs(regionNames) do
        local label = string.format("%s (%d)", cName, regionCounts[cName])
        table.insert(dropdownValues, label)
        if not matchedLabel and cfg.hopRegion and cName:lower() == tostring(cfg.hopRegion):lower() then
            matchedLabel = label
        end
    end
    if not matchedLabel and type(cfg.hopRegion) == "string" and cfg.hopRegion ~= "" and cfg.hopRegion ~= "All Regions" then
        table.insert(dropdownValues, cfg.hopRegion)
        matchedLabel = cfg.hopRegion
    end
    if hopRegionDropdown then
        local prevSync = uiRefs.syncing
        uiRefs.syncing = true
        pcall(function() hopRegionDropdown:Refresh(dropdownValues) end)
        if matchedLabel then
            pcall(function() hopRegionDropdown:Set(matchedLabel) end)
        end
        uiRefs.syncing = prevSync
    end

    return list, #regionNames
end

local function filterAndSortServers(sortModeOverride)
    pruneHopHistory()
    local sortMode = sortModeOverride or cfg.hopSortMode or "Lowest Player (It Nguoi Nhat)"
    local wantRegion = cfg.hopRegion or "All Regions"
    local maxP = Players.MaxPlayers or 12
    local candidates = {}

    for _, s in ipairs(runtime.hopScannedServers) do
        if s.id ~= game.JobId and not runtime.hoppedServers[s.id]
            and s.playing >= 1 and s.playing < (s.maxPlayers or maxP) then
            local regionOk = (wantRegion == "All Regions")
                or (s.country:lower() == wantRegion:lower())
                or (s.region:lower():find(wantRegion:lower(), 1, true) ~= nil)
            if regionOk then
                table.insert(candidates, s)
            end
        end
    end

    if sortMode:find("Bounty") then
        table.sort(candidates, function(a, b)
            if a.bounty ~= b.bounty then return a.bounty > b.bounty end
            return a.playing < b.playing
        end)
    else
        table.sort(candidates, function(a, b)
            if a.playing ~= b.playing then return a.playing < b.playing end
            return a.lastUpdate > b.lastUpdate
        end)
    end

    local out = {}
    for i = 1, math.min(#candidates, 12) do
        out[i] = candidates[i]
    end
    return out
end

local function invokeServerTeleport(jobId)
    local sb = ReplicatedStorage:FindFirstChild("__ServerBrowser")
    if sb and sb:IsA("RemoteFunction") then
        local ok, res = pcall(function()
            return sb:InvokeServer("teleport", jobId)
        end)
        return ok, res, "ServerBrowser"
    end
    local ok, err = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, player)
    end)
    return ok, err, "TeleportService"
end

local function tryNextHopCandidate()
    if not runtime.hopInProgress then return end
    local c = getChar()
    if c and c:GetAttribute("InCombat") then
        runtime.hopInProgress = false
        runtime.hopReexecQueued = false
        setHopStatus("Dang bi InCombat — het combat roi bam Hop lai nha!")
        return
    end

    runtime.hopQueueIndex += 1
    local target = runtime.hopQueue[runtime.hopQueueIndex]
    if not target or runtime.hopQueueIndex > 8 then
        runtime.hopInProgress = false
        runtime.hopReexecQueued = false
        setHopStatus("Da thu het cac server kha dung trong khu vuc nay. Hay Scan lai roi thu!")
        return
    end

    runtime.hopAttemptToken = (runtime.hopAttemptToken or 0) + 1
    local myAttempt = runtime.hopAttemptToken

    runtime.hoppedServers[target.id] = os.time()
    saveHopHistory()
    setHopStatus(string.format(
        "Dang vao #%d/%d: %s | %d/%d nguoi | Bounty %s...",
        runtime.hopQueueIndex,
        math.min(#runtime.hopQueue, 8),
        target.country,
        target.playing,
        target.maxPlayers,
        formatBountyShort(target.bounty)
    ))
    queueHubOnTeleport()

    task.spawn(function()
        local ok = invokeServerTeleport(target.id)
        if not ok and runtime.hopInProgress and runtime.hopAttemptToken == myAttempt then
            setHopStatus("Loi goi teleport #" .. runtime.hopQueueIndex .. ", chuyen server ke...")
            task.delay(0.7, tryNextHopCandidate)
        end
    end)

    task.delay(7, function()
        if state.alive and runtime.hopInProgress and runtime.hopAttemptToken == myAttempt then
            setHopStatus("Server #" .. runtime.hopQueueIndex .. " khong phan hoi -> thu server ke...")
            tryNextHopCandidate()
        end
    end)
end

trackConn(TeleportService.TeleportInitFailed:Connect(function(failedPlayer, teleportResult)
    if not state.alive or failedPlayer ~= player or not runtime.hopInProgress then return end
    runtime.hopAttemptToken = (runtime.hopAttemptToken or 0) + 1
    setHopStatus(string.format(
        "Server #%d that bai (%s) -> dang thu server ke...",
        runtime.hopQueueIndex,
        tostring(teleportResult and teleportResult.Name or "Fail")
    ))
    task.delay(0.7, tryNextHopCandidate)
end))

local function triggerScanRegions()
    setHopStatus("Dang quet danh sach server & Region (1..100) tu __ServerBrowser...")
    task.spawn(function()
        local list, regionCount = scanServerBrowser(100)
        if not state.alive then return end
        if #list == 0 then
            setHopStatus("Khong lay duoc danh sach server tu __ServerBrowser (thu lai sau vai giay).")
        else
            setHopStatus(string.format(
                "Da quet %d server (%d khu vuc)! Chon Region + Kieu Hop roi bam Hop Server.",
                #list,
                regionCount or 0
            ))
        end
    end)
end

local function startServerHop(sortModeOverride)
    if runtime.hopInProgress then
        runtime.hopInProgress = false
        runtime.hopReexecQueued = false
        setHopStatus("Da huy tien trinh Hop Server.")
        return
    end
    local now = os.clock()
    if runtime.lastHopTime > 0 and now - runtime.lastHopTime < 3 then
        setHopStatus("Cho " .. math.ceil(3 - (now - runtime.lastHopTime)) .. "s truoc khi hop tiep...")
        return
    end
    runtime.lastHopTime = now
    runtime.hopInProgress = true
    runtime.hopReexecQueued = false
    runtime.hopQueue = {}
    runtime.hopQueueIndex = 0
    if cfg.autoSaveConfig or cfg.autoLoadConfig then
        cfgMgr.flushSave()
        cfgMgr.save()
    end
    if game.JobId and game.JobId ~= "" then
        runtime.hoppedServers[game.JobId] = os.time()
        saveHopHistory()
    end

    task.spawn(function()
        -- Tu dong scan neu chua scan hoac danh sach da cu > 45s
        if #runtime.hopScannedServers == 0 or (os.clock() - runtime.hopLastScanTime > 45) then
            setHopStatus("Dang quet server (" .. tostring(cfg.hopRegion) .. ")...")
            scanServerBrowser(100)
            if not state.alive or not runtime.hopInProgress then return end
        end

        local list = filterAndSortServers(sortModeOverride)
        if #list == 0 then
            runtime.hopInProgress = false
            setHopStatus("Khong tim thay server phu hop o " .. tostring(cfg.hopRegion) .. " (bam Scan lai hoac doi Region).")
            return
        end
        runtime.hopQueue = list
        runtime.hopQueueIndex = 0
        tryNextHopCandidate()
    end)
end

local function executeHop()
    startServerHop("Lowest Player (It Nguoi Nhat)")
end

local function rejoinCurrentServer()
    runtime.hopInProgress = false
    runtime.hopReexecQueued = false
    local c = getChar()
    if c and c:GetAttribute("InCombat") then
        setHopStatus("Dang bi InCombat — het combat roi bam Rejoin nha!")
        return
    end
    setHopStatus("Dang Rejoin lai server hien tai...")
    cfgMgr.flushSave()
    queueHubOnTeleport()
    task.spawn(function()
        local ok = invokeServerTeleport(game.JobId)
        if not ok then
            setHopStatus("Rejoin that bai, vui long thu lai.")
        end
    end)
end

--============================================================
-- [11] BOAT & FRUIT HELPERS
--============================================================
local boatStatusPara

local function getBoatSeaY(seat, bp)
    local yOff = bp and bp:GetAttribute("YOffset")
    if typeof(yOff) == "Vector3" and yOff.Y >= 1 and yOff.Y <= 80 then
        return yOff.Y
    end
    if bp and bp.Position.Y >= 1 and bp.Position.Y <= 80 then
        return bp.Position.Y
    end
    return 19
end

local function setBoatShipControllerPaused(boat, paused)
    if not boat or not boat.Parent then return end
    local existing = boat:FindFirstChild("OpeBusy")
    if paused then
        if not existing then
            local tag = Instance.new("Folder")
            tag.Name = "OpeBusy"
            tag:SetAttribute("J4F_FlyBoat", true)
            tag.Parent = boat
        end
    else
        if existing and existing:GetAttribute("J4F_FlyBoat") then
            pcall(function() existing:Destroy() end)
        end
    end
end

local function setBoatNoClip(parts, enabled, seat)
    if type(parts) ~= "table" then return end
    if enabled then
        -- Cho ShipService stamp __CanCollide (3s sau khi spawn thuyen) de khong lam hong fakeBoat floor
        if seat and seat.Parent and seat:GetAttribute("__CanCollide") == nil then
            local boatModel = seat:FindFirstAncestorOfClass("Model")
            if boatModel then
                local seen = runtime.boatFirstSeen[boatModel]
                if not seen then
                    runtime.boatFirstSeen[boatModel] = os.clock()
                    return
                elseif (os.clock() - seen) < 3.5 then
                    return
                end
            end
        end
        for _, v in ipairs(parts) do
            if v and v.Parent and v:IsA("BasePart") then
                if runtime.boatOrigCollide[v] == nil then
                    local attrCC = v:GetAttribute("__CanCollide")
                    runtime.boatOrigCollide[v] = (attrCC ~= nil) and attrCC or v.CanCollide
                end
                v.Anchored = false
                if v.CanCollide then
                    v.CanCollide = false
                end
            end
        end
    else
        for _, v in ipairs(parts) do
            if v and v.Parent and v:IsA("BasePart") then
                v.Anchored = false
                local orig = runtime.boatOrigCollide[v]
                if orig ~= nil then
                    v.CanCollide = orig
                    runtime.boatOrigCollide[v] = nil
                else
                    local attrCC = v:GetAttribute("__CanCollide")
                    if attrCC ~= nil then
                        v.CanCollide = attrCC
                    end
                end
            end
        end
    end
end

local function getBoatMovers(seat)
    if not seat or not seat.Parent then return nil, nil, nil end
    local bp = seat:FindFirstChildOfClass("BodyPosition")
    local bv = seat:FindFirstChildOfClass("BodyVelocity")
    local bg = seat:FindFirstChildOfClass("BodyGyro")
    return bp, bv, bg
end

local function ensureBoatPhysics(seat, enabled, settleToWater)
    if not seat or not seat.Parent then
        if not enabled then
            if runtime.boatHoverVel then pcall(function() runtime.boatHoverVel:Destroy() end); runtime.boatHoverVel = nil end
            if runtime.boatHoverAtt then pcall(function() runtime.boatHoverAtt:Destroy() end); runtime.boatHoverAtt = nil end
        end
        return
    end

    local bp, bv, bg = getBoatMovers(seat)
    local boatModel = runtime.currentBoat or seat:FindFirstAncestorOfClass("Model")
    if enabled then
        -- Tam dung Blox Fruits ShipController (RenderStep priority 0) bang client-only OpeBusy de khong bi ghi de BodyPosition/BodyVelocity/BodyGyro moi frame
        setBoatShipControllerPaused(boatModel, true)

        local saved = runtime.boatOrigMovers[seat]
        if not saved then
            local seaY = getBoatSeaY(seat, bp)
            saved = {
                seaY = seaY,
                bpMaxForce = bp and bp.MaxForce or nil,
                bpP = bp and bp.P or nil,
                bpD = bp and bp.D or nil,
                bpPos = bp and bp.Position or nil,
                bvMaxForce = bv and bv.MaxForce or nil,
                bvP = bv and bv.P or nil,
                bgMaxTorque = bg and bg.MaxTorque or nil,
                bgP = bg and bg.P or nil,
                bgD = bg and bg.D or nil,
            }
            runtime.boatOrigMovers[seat] = saved
        end

        -- Giu nguyen P/D goc cua Blox Fruits (10000 / 300 da critical-damped theo moi khoi luong thuyen), chi dam bao du luc nang
        if bp then
            local maxY = math.max((saved.bpMaxForce and saved.bpMaxForce.Y) or 0, 1e9)
            bp.MaxForce = Vector3.new(0, maxY, 0)
            bp.P = saved.bpP or 10000
            bp.D = saved.bpD or 300
        end
        if bv then
            local maxXZ = math.max((saved.bvMaxForce and saved.bvMaxForce.X) or 0, 1e9)
            bv.MaxForce = Vector3.new(maxXZ, 0, maxXZ)
            bv.P = saved.bvP or 10000
        end
        if bg then
            local maxT = math.max((saved.bgMaxTorque and saved.bgMaxTorque.Y) or 0, 1e9)
            bg.MaxTorque = Vector3.new(maxT, maxT, maxT)
            bg.P = saved.bgP or 10000
            bg.D = saved.bgD or 300
        end

        -- Fallback LinearVelocity CHI khi thuyen khong co BodyPosition/BodyVelocity goc
        if not bp or not bv then
            if not runtime.boatHoverAtt or runtime.boatHoverAtt.Parent ~= seat then
                if runtime.boatHoverAtt then pcall(function() runtime.boatHoverAtt:Destroy() end) end
                local att = Instance.new("Attachment")
                att.Name = "J4F_BoatAtt"
                att.Parent = seat
                runtime.boatHoverAtt = att
            end
            if not runtime.boatHoverVel or runtime.boatHoverVel.Parent ~= seat then
                if runtime.boatHoverVel then pcall(function() runtime.boatHoverVel:Destroy() end) end
                local lv = Instance.new("LinearVelocity")
                lv.Name = "J4F_BoatHover"
                lv.Attachment0 = runtime.boatHoverAtt
                lv.MaxForce = math.huge
                lv.VectorVelocity = Vector3.zero
                lv.RelativeTo = Enum.ActuatorRelativeTo.World
                lv.Parent = seat
                runtime.boatHoverVel = lv
            end
        end
    else
        if runtime.boatHoverVel then
            pcall(function() runtime.boatHoverVel:Destroy() end)
            runtime.boatHoverVel = nil
        end
        if runtime.boatHoverAtt then
            pcall(function() runtime.boatHoverAtt:Destroy() end)
            runtime.boatHoverAtt = nil
        end

        local saved = runtime.boatOrigMovers[seat]
        local seaY = (saved and saved.seaY) or getBoatSeaY(seat, bp)
        local _, yaw = seat.CFrame:ToEulerAnglesYXZ()
        local uprightCF = CFrame.Angles(0, yaw, 0)

        pcall(function()
            seat.AssemblyLinearVelocity = Vector3.zero
            seat.AssemblyAngularVelocity = Vector3.zero
        end)

        -- Ha thuyen an toan xuong mat bien voi van toc 0 truoc khi tra lai ShipController de KHONG bao gio roi void
        if settleToWater ~= false and seat.Position.Y > seaY + 6 then
            pcall(function()
                if boatModel and boatModel:IsA("Model") then
                    local curPivot = boatModel:GetPivot()
                    local _, pYaw = curPivot:ToEulerAnglesYXZ()
                    local dy = (seaY + 1) - seat.Position.Y
                    local flatPos = Vector3.new(curPivot.Position.X, curPivot.Position.Y + dy, curPivot.Position.Z)
                    boatModel:PivotTo(CFrame.new(flatPos) * CFrame.Angles(0, pYaw, 0))
                else
                    seat.CFrame = CFrame.new(seat.Position.X, seaY + 1, seat.Position.Z) * uprightCF
                end
            end)
        end

        pcall(function()
            seat.AssemblyLinearVelocity = Vector3.zero
            seat.AssemblyAngularVelocity = Vector3.zero
        end)

        if bp then
            pcall(function()
                bp.MaxForce = (saved and saved.bpMaxForce) or Vector3.new(0, 6e8, 0)
                bp.P = (saved and saved.bpP) or 10000
                bp.D = (saved and saved.bpD) or 300
                bp.Position = Vector3.new(0, seaY, 0)
            end)
        end
        if bv then
            pcall(function()
                bv.Velocity = Vector3.zero
                if saved and saved.bvMaxForce then bv.MaxForce = saved.bvMaxForce end
                bv.P = (saved and saved.bvP) or 10000
            end)
        end
        if bg then
            pcall(function()
                bg.CFrame = uprightCF
                if saved and saved.bgMaxTorque then bg.MaxTorque = saved.bgMaxTorque end
                bg.P = (saved and saved.bgP) or 10000
                bg.D = (saved and saved.bgD) or 300
            end)
        end
        runtime.boatOrigMovers[seat] = nil
        setBoatShipControllerPaused(boatModel, false)
    end
end

local function driveBoatPhysics(seat, moveVelXZ, targetY, lookCF)
    if not seat or not seat.Parent then return end
    local bp, bv, bg = getBoatMovers(seat)
    -- Chi dung nhip giu thuc cuc nho khi dung yen tren khong de tranh rung camera/deck nhung van replicate len Server
    local moving = (moveVelXZ.X * moveVelXZ.X + moveVelXZ.Z * moveVelXZ.Z) > 1
    local antiSleepY = moving and 0 or (math.sin(os.clock() * 2.0) * 0.06)
    if bp and bv then
        bp.Position = Vector3.new(seat.Position.X, targetY + antiSleepY, seat.Position.Z)
        bv.Velocity = Vector3.new(moveVelXZ.X, 0, moveVelXZ.Z)
        if bg and lookCF then
            bg.CFrame = lookCF
        end
    elseif runtime.boatHoverVel then
        local dy = (targetY + antiSleepY) - seat.Position.Y
        local vy = math.clamp(dy * 6, -260, 260)
        runtime.boatHoverVel.VectorVelocity = Vector3.new(moveVelXZ.X, vy, moveVelXZ.Z)
        if bg and lookCF then
            bg.CFrame = lookCF
        end
    end
end

local function releaseBoat()
    local boat = runtime.currentBoat
    local seat = runtime.boatSeat
    local parts = runtime.boatParts
    runtime.boatFlyActive = false
    runtime.boatHoldYaw = nil
    for _, v in ipairs(parts) do
        if v and v.Parent and v:IsA("BasePart") then
            pcall(function()
                v.AssemblyLinearVelocity = Vector3.zero
                v.AssemblyAngularVelocity = Vector3.zero
            end)
        end
    end
    ensureBoatPhysics(seat, false, true)
    setBoatShipControllerPaused(boat, false)
    setBoatNoClip(parts, false)
    for _, v in ipairs(parts) do
        if v and v.Parent and v:IsA("BasePart") then
            pcall(function()
                v.AssemblyLinearVelocity = Vector3.zero
                v.AssemblyAngularVelocity = Vector3.zero
            end)
        end
    end
    runtime.currentBoat = nil
    runtime.boatSeat = nil
    runtime.boatTarget = nil
    runtime.boatTargetY = nil
    runtime.boatHoverCFrame = nil
    table.clear(runtime.boatParts)
end

local function findOwnedBoat()
    local boats = workspace:FindFirstChild("Boats")
    if not boats then return nil, nil end
    for _, boat in ipairs(boats:GetChildren()) do
        if boat:IsA("Model") then
            local owner = boat:FindFirstChild("Owner")
            if owner and tostring(owner.Value) == player.Name then
                local seat = boat:FindFirstChildOfClass("VehicleSeat") or boat:FindFirstChild("VehicleSeat", true)
                return boat, seat
            end
        end
    end
    return nil, nil
end

local function findActiveBoat(hum, hrp)
    local boats = workspace:FindFirstChild("Boats")
    -- 1. Chi nhan khi ngoi dung VehicleSeat (ghe lai), KHONG nhan ghe hanh khach Seat
    if hum and hum.SeatPart and hum.SeatPart:IsA("VehicleSeat") then
        local sp = hum.SeatPart
        if boats and sp:IsDescendantOf(boats) then
            local model = sp:FindFirstAncestorOfClass("Model")
            while model and model.Parent ~= boats do
                model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
            end
            if model then return model, sp end
        end
    end
    -- 2. Giu thuyen minh da lai truoc do neu van ton tai
    if runtime.currentBoat and runtime.currentBoat.Parent == boats then
        local seat = runtime.boatSeat
        if not seat or seat.Parent ~= runtime.currentBoat then
            seat = runtime.currentBoat:FindFirstChildOfClass("VehicleSeat") or runtime.currentBoat:FindFirstChild("VehicleSeat", true)
        end
        return runtime.currentBoat, seat
    end
    -- 3. Fallback: CHI tim thuyen cua CHINH MINH (Owner == player.Name) trong 200 studs, KHONG bao gio cuop thuyen nguoi khac
    if boats and hrp then
        local myBoat, mySeat = findOwnedBoat()
        if myBoat and mySeat then
            local d = (mySeat.Position - hrp.Position).Magnitude
            if d <= 200 then
                return myBoat, mySeat
            end
        end
    end
    return nil, nil
end

local function resummonBoatAndReturn(flyBoatToggleRef)
    if runtime.boatReturnActive then
        runtime.boatReturnActive = false
        notify("Boat Return", "Da huy quay ve mua thuyen.", "x-circle")
        return
    end
    local hrp = getHRP()
    if not hrp then return end

    local savedPos = hrp.Position
    local tikiDealerPos = Vector3.new(-16930, 9, 439)
    runtime.boatReturnActive = true
    releaseBoat()
    notify("Boat Return", "Da luu vi tri! Dang reset ve Tiki mua " .. tostring(cfg.selectedBoatName) .. "...", "navigation")

    task.spawn(function()
        local function abort(msg)
            runtime.boatReturnActive = false
            ensureAntiGravity(getHRP(), false)
            setNoClip(false)
            if msg then notify("Boat Return", msg, "alert-circle") end
        end

        -- 1. Reset nhan vat ve spawn (neu dang o xa ben Tiki > 600 studs)
        local curHRP = getHRP()
        if curHRP and (curHRP.Position - tikiDealerPos).Magnitude > 600 then
            local hum = getHum()
            if hum and hum.Health > 0 then
                hum.Health = 0
            end
            local newChar = player.CharacterAdded:Wait()
            if not state.alive or not runtime.boatReturnActive then return abort() end
            newChar:WaitForChild("HumanoidRootPart", 10)
            newChar:WaitForChild("Humanoid", 10)
            task.wait(0.8)
        end

        if not state.alive or not runtime.boatReturnActive then return abort() end

        -- 2. Bay toi sat NPC ban thuyen o Tiki Outpost (-16930, 9, 439)
        curHRP = getHRP()
        if not curHRP then return abort("Khong tim thay nhan vat sau khi hoi sinh!") end
        if (curHRP.Position - tikiDealerPos).Magnitude > 12 then
            local arrived = glideToPosition(tikiDealerPos, nil, function()
                return not runtime.boatReturnActive
            end)
            if not arrived or not runtime.boatReturnActive then return abort() end
            task.wait(0.2)
        end

        -- 3. Goi mua thuyen
        local commF = getCommF()
        if not commF then return abort("Khong tim thay CommF_!") end
        pcall(function()
            commF:InvokeServer("BuyBoat", cfg.selectedBoatName)
        end)

        -- Cho thuyen cua minh spawn (toi da 5s)
        local myBoat, seat = nil, nil
        local waitStart = os.clock()
        while state.alive and runtime.boatReturnActive and os.clock() - waitStart < 5 do
            myBoat, seat = findOwnedBoat()
            if myBoat and seat then break end
            task.wait(0.2)
        end
        if not myBoat or not seat then
            return abort("Khong mua duoc thuyen '" .. tostring(cfg.selectedBoatName) .. "' (kiem tra tien/gamepass hoac ben Tiki)!")
        end

        -- 4. Ngoi len ghe lai
        local hum = getHum()
        curHRP = getHRP()
        if not hum or not curHRP then return abort() end
        local sitStart = os.clock()
        while state.alive and runtime.boatReturnActive and seat.Parent and seat.Occupant ~= hum and os.clock() - sitStart < 4 do
            curHRP.CFrame = seat.CFrame + Vector3.new(0, 2.5, 0)
            pcall(function() seat:Sit(hum) end)
            task.wait(0.15)
        end
        if seat.Occupant ~= hum then
            return abort("Khong ngoi duoc len ghe lai thuyen!")
        end

        -- 5. Bay thuyen ve dung vi tri savedPos bang physics that + pause ShipController (OpeBusy)
        local boatParts = {}
        for _, v in ipairs(myBoat:GetDescendants()) do
            if v:IsA("BasePart") then table.insert(boatParts, v) end
        end
        setBoatShipControllerPaused(myBoat, true)
        ensureBoatPhysics(seat, true)
        setBoatNoClip(boatParts, true, seat)
        local curY = seat.Position.Y
        notify("Boat Return", string.format("Dang bay ve vi tri cu (Speed %d, Cao %d)...", cfg.flyBoatSpeed, cfg.flyBoatHeight), "compass")

        while state.alive and runtime.boatReturnActive and myBoat.Parent and seat.Parent and seat.Occupant == hum do
            local dt = math.min(RunService.Heartbeat:Wait(), 0.05)
            refreshSimRadius()
            setBoatShipControllerPaused(myBoat, true)
            setBoatNoClip(boatParts, true, seat)
            setNoClip(true)

            local speed = cfg.flyBoatSpeed or 250
            local wantY = cfg.flyBoatHeight or 135
            local dy = wantY - curY
            local maxVert = math.max(speed * 0.85, 160) * dt
            curY = math.clamp(curY + math.clamp(dy, -maxVert, maxVert), seat.Position.Y - 60, seat.Position.Y + 60)

            local horizDiff = Vector3.new(savedPos.X - seat.Position.X, 0, savedPos.Z - seat.Position.Z)
            local horizDist = horizDiff.Magnitude
            local moveVel = Vector3.zero
            local flatLook = Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
            if horizDist > 24 then
                local dir = horizDiff.Unit
                local effSpd = (horizDist < 120) and math.clamp(horizDist * 3, 45, speed) or speed
                moveVel = dir * effSpd
                flatLook = dir
            end
            local yaw = (flatLook.Magnitude > 0.01) and math.atan2(-flatLook.X, -flatLook.Z) or 0
            driveBoatPhysics(seat, moveVel, curY, CFrame.Angles(0, yaw, 0))

            if horizDist <= 24 and math.abs(wantY - seat.Position.Y) <= 12 then
                break
            end
        end

        if runtime.boatReturnActive and myBoat.Parent and seat.Parent then
            runtime.currentBoat = myBoat
            runtime.boatSeat = seat
            runtime.boatTarget = seat.Position
            runtime.boatTargetY = curY
            local _, curYaw = seat.CFrame:ToEulerAnglesYXZ()
            runtime.boatHoldYaw = curYaw
            runtime.boatFlyActive = true
            runtime.boatHoverCFrame = CFrame.Angles(0, curYaw, 0)
            table.clear(runtime.boatParts)
            for _, v in ipairs(boatParts) do table.insert(runtime.boatParts, v) end
            cfg.flyBoatEnabled = true
            if flyBoatToggleRef then pcall(function() flyBoatToggleRef:Set(true) end) end
            notify("Boat Return", "Da bay thuyen ve dung cho cu!", "check-circle")
        else
            setBoatNoClip(boatParts, false)
            ensureBoatPhysics(seat, false, true)
            setBoatShipControllerPaused(myBoat, false)
        end
        runtime.boatReturnActive = false
    end)
end

local function updateBoatSpeeds(forceScan)
    if not forceScan then
        local hum = getHum()
        local seat = hum and hum.SeatPart
        if seat and seat:IsA("VehicleSeat") then
            if seat.MaxSpeed ~= cfg.boatSpeed then
                seat.MaxSpeed = cfg.boatSpeed
            end
            if boatStatusPara and not (Window and Window.Minimized) then
                local desc = "Dang lai thuyen (MaxSpeed: " .. tostring(cfg.boatSpeed) .. ")"
                if desc ~= runtime.lastBoatStatusDesc then
                    runtime.lastBoatStatusDesc = desc
                    pcall(function() boatStatusPara:SetDesc(desc) end)
                end
            end
            return
        end
        if Window and Window.Minimized then return end
        local boats = workspace:FindFirstChild("Boats")
        local count = boats and #boats:GetChildren() or 0
        local desc = count > 0
            and ("San sang tang toc " .. count .. " thuyen (" .. cfg.boatSpeed .. ") khi ngoi lai")
            or "Chua co thuyen nao trong map"
        if boatStatusPara and desc ~= runtime.lastBoatStatusDesc then
            runtime.lastBoatStatusDesc = desc
            pcall(function() boatStatusPara:SetDesc(desc) end)
        end
        return
    end

    local boats = workspace:FindFirstChild("Boats")
    if not boats then
        if boatStatusPara and not (Window and Window.Minimized) then
            local desc = "Khong thay folder Boats"
            if desc ~= runtime.lastBoatStatusDesc then
                runtime.lastBoatStatusDesc = desc
                pcall(function() boatStatusPara:SetDesc(desc) end)
            end
        end
        return
    end
    local count = 0
    for _, b in ipairs(boats:GetChildren()) do
        local vs = b:FindFirstChildOfClass("VehicleSeat") or b:FindFirstChild("VehicleSeat", true)
        if vs and vs:IsA("VehicleSeat") then
            if vs.MaxSpeed ~= cfg.boatSpeed then
                vs.MaxSpeed = cfg.boatSpeed
            end
            count += 1
        end
    end
    if boatStatusPara and not (Window and Window.Minimized) then
        local desc = count > 0 and ("Dang tang toc " .. count .. " thuyen (" .. cfg.boatSpeed .. ")") or "Chua co thuyen nao trong map"
        if desc ~= runtime.lastBoatStatusDesc then
            runtime.lastBoatStatusDesc = desc
            pcall(function() boatStatusPara:SetDesc(desc) end)
        end
    end
end

local function storeAllFruits(ignoreCooldown)
    local commF = getCommF()
    local c = getChar()
    if not commF or not c then return 0 end
    local now = os.clock()
    local items, stored = {}, 0
    local bp = player:FindFirstChild("Backpack")
    if bp then for _, v in ipairs(bp:GetChildren()) do table.insert(items, v) end end
    for _, v in ipairs(c:GetChildren()) do table.insert(items, v) end
    for _, v in ipairs(items) do
        if v:IsA("Tool") and (v.Name:find("Fruit") or v:GetAttribute("OriginalName")) then
            local orig = tostring(v:GetAttribute("OriginalName") or v.Name)
            local lastFail = runtime.fruitStoreFailAt[orig]
            if ignoreCooldown or not lastFail or (now - lastFail) >= 15 then
                local ok, res = pcall(function()
                    return commF:InvokeServer("StoreFruit", orig, v)
                end)
                if ok and res then
                    runtime.fruitStoreFailAt[orig] = nil
                    stored += 1
                else
                    runtime.fruitStoreFailAt[orig] = now
                end
            end
        end
    end
    return stored
end

--============================================================
-- [12] BRING MOB, SKILL CAST, OBSERVATION & RACE V4
--============================================================
local function releaseMob(model)
    local saved = runtime.broughtMobs[model]
    if not saved then return end
    runtime.broughtMobs[model] = nil
    if model and model.Parent then
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            pcall(function()
                hum.WalkSpeed = saved.walkSpeed
                hum.JumpPower = saved.jumpPower
            end)
        end
    end
end

local function releaseAllBroughtMobs()
    runtime.bringAnchorPos = nil
    runtime.lastBringScanAt = 0
    local list = runtime.bringReleaseScratch
    table.clear(list)
    for model in pairs(runtime.broughtMobs) do
        table.insert(list, model)
    end
    for _, model in ipairs(list) do
        releaseMob(model)
    end
    table.clear(list)
end

local function bringNearbyMobs(targetPos)
    if not cfg.bringMobEnabled or not targetPos then
        if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
            releaseAllBroughtMobs()
        end
        return
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end

    if not runtime.bringAnchorPos or (targetPos - runtime.bringAnchorPos).Magnitude > 40 then
        runtime.bringAnchorPos = targetPos
        runtime.lastBringScanAt = 0
    end
    local anchorPos = runtime.bringAnchorPos
    local radius = cfg.bringMobRadius or 400

    refreshSimRadius()

    -- Quet tim quai moi moi 0.15s (hoac tuc thi khi doi bai), cache san hum & hrp
    local now = os.clock()
    if now - (runtime.lastBringScanAt or 0) >= 0.15 then
        runtime.lastBringScanAt = now
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and not e.Name:find("%[Boss%]") and e.Name ~= "PropHitboxPlaceholder" then
                local existing = runtime.broughtMobs[e]
                local eHRP = (existing and existing.hrp and existing.hrp.Parent == e) and existing.hrp or e:FindFirstChild("HumanoidRootPart")
                local eHum = (existing and existing.hum and existing.hum.Parent == e) and existing.hum or e:FindFirstChildOfClass("Humanoid")
                if eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
                    if (eHRP.Position - anchorPos).Magnitude <= radius then
                        if not existing then
                            runtime.broughtMobs[e] = {
                                walkSpeed = eHum.WalkSpeed,
                                jumpPower = eHum.JumpPower,
                                hum = eHum,
                                hrp = eHRP,
                            }
                        else
                            existing.hum = eHum
                            existing.hrp = eHRP
                        end
                    end
                end
            end
        end
    end

    -- Giu khoa cung CFrame/Velocity o du 60fps & nha tuc thi trong cung frame neu quai chet/ra xa (0 cap phat bang)
    local toRelease = runtime.bringReleaseScratch
    table.clear(toRelease)
    local holdCF = CFrame.new(anchorPos)
    local maxHoldDist = radius + 35
    for model, saved in pairs(runtime.broughtMobs) do
        local eHRP = saved.hrp
        local eHum = saved.hum
        if model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent
            and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead
            and (eHRP.Position - anchorPos).Magnitude <= maxHoldDist then
            if eHum.WalkSpeed ~= 0 then eHum.WalkSpeed = 0 end
            if eHum.JumpPower ~= 0 then eHum.JumpPower = 0 end
            if eHRP.CanCollide then eHRP.CanCollide = false end
            eHRP.AssemblyLinearVelocity = Vector3.zero
            eHRP.AssemblyAngularVelocity = Vector3.zero
            eHRP.CFrame = holdCF
        else
            table.insert(toRelease, model)
        end
    end
    for _, model in ipairs(toRelease) do
        releaseMob(model)
    end
    table.clear(toRelease)
end

local function pressKeyHold(keyEnum, holdSec)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, keyEnum, false, game)
        task.delay(holdSec or 0.06, function()
            pcall(function() VirtualInputManager:SendKeyEvent(false, keyEnum, false, game) end)
        end)
    end)
end

local function castSkillNative(keyEnum, holdSec)
    local okG, g = pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("Global")
        return mod and require(mod) or nil
    end)
    if okG and g and type(g.casFunc) == "function" then
        local changedCbs = {}
        local fakeInput = {
            KeyCode = keyEnum,
            UserInputType = Enum.UserInputType.Keyboard,
            UserInputState = Enum.UserInputState.Begin,
            Changed = {
                Connect = function(_, cb)
                    local entry = { fn = cb, active = true }
                    table.insert(changedCbs, entry)
                    return {
                        Disconnect = function() entry.active = false end,
                    }
                end,
            },
        }
        task.spawn(function()
            pcall(g.casFunc, "DevilFruit", Enum.UserInputState.Begin, fakeInput, keyEnum)
        end)
        task.delay(holdSec or 0.06, function()
            fakeInput.UserInputState = Enum.UserInputState.End
            for _, entry in ipairs(changedCbs) do
                if entry.active then
                    pcall(entry.fn, "UserInputState")
                end
            end
            table.clear(changedCbs)
        end)
        return true
    end
    if UserInputService:GetFocusedTextBox() == nil then
        pressKeyHold(keyEnum, holdSec)
    end
    return false
end

--============================================================
-- OBSERVATION (KEN) & EVENT-DRIVEN RACE V4
--============================================================
local function tryActivateObservation(c)
    if not cfg.autoObservationEnabled then return end
    c = c or getChar()
    if not c or not c:IsDescendantOf(workspace) then return end
    local hum = getHum(c)
    if not hum or hum.Health <= 0 then return end
    if not c:HasTag("Ken") or c:FindFirstChild("KenDisabled") then return end
    local now = os.clock()
    if now < runtime.kenLockUntil or now - runtime.lastKenAttempt < 1.2 then return end
    local dodgesLeft = player:GetAttribute("KenDodgesLeft")
    if dodgesLeft ~= nil and dodgesLeft <= 0 then return end

    local okActive, isActive = pcall(function()
        local ev = ReplicatedStorage:FindFirstChild("Events")
        local fn = ev and ev:FindFirstChild("IsObservationActive")
        return fn and fn:Invoke() or false
    end)
    if okActive and isActive then return end

    runtime.lastKenAttempt = now
    pcall(function()
        local globalMod = ReplicatedStorage:FindFirstChild("Global")
        local g = globalMod and require(globalMod)
        if g and g.OM then
            g.OM.radius = 0
            g.OM:setActive(true)
        end
    end)
    local commE = getCommE()
    if commE then
        pcall(function() commE:FireServer("Ken", true) end)
    end
    pcall(function()
        local hud = player.PlayerGui:FindFirstChild("Main")
        local btn = hud and hud:FindFirstChild("BoundActionKen", true)
        if btn then btn:SetAttribute("Selected", true) end
    end)
end

local function tryActivateRaceV4(c)
    if not cfg.autoActiveV4Enabled then return end
    c = c or getChar()
    if not c or not c:IsDescendantOf(workspace) then return end
    local hum = getHum(c)
    if not hum or hum.Health <= 0 then return end
    local now = os.clock()
    if (runtime.lastDeath > 0 and now - runtime.lastDeath < 2.5) or now - runtime.lastV4Attempt < 1.5 then return end

    local energy = c:FindFirstChild("RaceEnergy")
    local transformed = c:FindFirstChild("RaceTransformed")
    if not energy or energy.Value < 1 then return end
    if not transformed or transformed.Value then return end

    local stun = c:FindFirstChild("Stun")
    if stun and stun.Value > 0 then return end
    local busy = c:FindFirstChild("Busy")
    if busy and busy.Value then return end

    runtime.lastV4Attempt = now
    task.spawn(function()
        local ev = ReplicatedStorage:FindFirstChild("Events")
        local actV4 = ev and ev:FindFirstChild("ActivateRaceV4")
        if actV4 and actV4:IsA("BindableEvent") then
            pcall(function() actV4:Fire() end)
        else
            pressKeyHold(Enum.KeyCode.Y, 0.06)
        end
    end)
end

pcall(function()
    local rem = getRemotes()
    local disableKen = rem and rem:FindFirstChild("DisableKen")
    if disableKen and disableKen:IsA("RemoteEvent") then
        trackConn(disableKen.OnClientEvent:Connect(function()
            runtime.kenLockUntil = os.clock() + 5.2
        end))
    end
end)

--============================================================
-- [13] ELITE HUNTER ENGINE & CHARACTER EVENTS
--============================================================
local ELITE_BOSS_NAMES = { "Diablo", "Deandre", "Urban" }

local function isEliteBossName(name)
    if type(name) ~= "string" or name == "" then return false end
    for _, ename in ipairs(ELITE_BOSS_NAMES) do
        if name:find(ename, 1, true) then return true end
    end
    return false
end

local function findLiveEliteBoss()
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and isEliteBossName(e.Name) then
                local hum = e:FindFirstChildOfClass("Humanoid")
                local eHRP = e:FindFirstChild("HumanoidRootPart")
                if hum and hum.Health > 0 and eHRP then
                    return e, true
                end
            end
        end
    end
    for _, e in ipairs(ReplicatedStorage:GetChildren()) do
        if e:IsA("Model") and isEliteBossName(e.Name) then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local eHRP = e:FindFirstChild("HumanoidRootPart")
            if eHRP and (not hum or hum.Health > 0) then
                return e, false
            end
        end
    end
    return nil, false
end

local function getActiveQuestText()
    local ok, vis, txt = pcall(function()
        local pg = player:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local quest = main and main:FindFirstChild("Quest")
        if not quest or not quest.Visible then return false, "" end
        local cont = quest:FindFirstChild("Container")
        local qTitle = cont and cont:FindFirstChild("QuestTitle")
        local titleLbl = qTitle and qTitle:FindFirstChild("Title")
        if titleLbl and titleLbl:IsA("TextLabel") then
            return true, tostring(titleLbl.Text or "")
        end
        if qTitle and qTitle:IsA("TextLabel") then
            return true, tostring(qTitle.Text or "")
        end
        return true, ""
    end)
    if ok then return vis == true, txt or "" end
    return false, ""
end

local function hasEliteQuest()
    local vis, txt = getActiveQuestText()
    return vis and isEliteBossName(txt), txt
end

local function updateEliteStatus()
    if not uiRefs or not uiRefs.eliteStatusPara then return end
    local hasQ, qText = hasEliteQuest()
    local progStr = (runtime.eliteProgress ~= nil) and (tostring(runtime.eliteProgress) .. "/30") or "..."
    local bossStr = runtime.liveEliteName or "Chua spawn"
    local questStr = hasQ and (qText ~= "" and qText or "Dang co Quest Elite") or "Chua nhan"
    local desc = string.format("Tien do: %s | Boss: %s | Quest: %s", progStr, bossStr, questStr)
    if desc ~= runtime.lastEliteStatusText then
        runtime.lastEliteStatusText = desc
        pcall(function() uiRefs.eliteStatusPara:SetDesc(desc) end)
    end
end

local function refreshEliteProgress(force)
    local now = os.clock()
    if not force and now - (runtime.lastEliteProgressPoll or 0) < 12 then return end
    runtime.lastEliteProgressPoll = now
    local commF = getCommF()
    if not commF then return end
    local ok, prog = pcall(function() return commF:InvokeServer("EliteHunter", "Progress") end)
    if ok and tonumber(prog) then
        runtime.eliteProgress = tonumber(prog)
    end
    updateEliteStatus()
end

local function tryAcceptEliteQuest(hasLiveElite)
    if runtime.eliteQuestBusy then return end
    local now = os.clock()
    if now - (runtime.lastEliteQuestTry or 0) < 4 then return end
    if hasEliteQuest() then return end

    local commF = getCommF()
    if not commF then return end
    runtime.eliteQuestBusy = true
    runtime.lastEliteQuestTry = now

    task.spawn(function()
        pcall(function()
            local qVis, qTxt = getActiveQuestText()
            if qVis and not isEliteBossName(qTxt) then
                if cfg.autoEliteBossEnabled and hasLiveElite then
                    commF:InvokeServer("AbandonQuest")
                    task.wait(0.15)
                else
                    return
                end
            end
            commF:InvokeServer("EliteHunter")
        end)
        runtime.eliteQuestBusy = false
        updateEliteStatus()
    end)
end

local function attachCharacter(c)
    clearCharConns()
    -- Gan DescendantAdded/Removing TRUOC WaitForChild de khong bao gio bo sot HRP/UpperTorso/LowerTorso luc character dang spawn
    trackCharConn(c.DescendantAdded:Connect(function(inst)
        if inst:IsA("BasePart") and not table.find(charParts, inst) then
            table.insert(charParts, inst)
        end
    end))
    trackCharConn(c.DescendantRemoving:Connect(function(inst)
        if inst:IsA("BasePart") then
            local idx = table.find(charParts, inst)
            if idx then table.remove(charParts, idx) end
        end
    end))
    refreshCharParts(c)
    local hum = c:WaitForChild("Humanoid", 10)
    if not state.alive or player.Character ~= c then return end
    c:WaitForChild("HumanoidRootPart", 5)
    if not state.alive or player.Character ~= c then return end
    refreshCharParts(c)
    if hum then
        trackCharConn(hum.Died:Connect(function()
            runtime.lastDeath = os.clock()
            ensureAntiGravity(nil, false)
            setNoClip(false)
        end))
    end
    task.spawn(function()
        local energy = c:WaitForChild("RaceEnergy", 10)
        if not state.alive or player.Character ~= c then return end
        if energy and energy:IsA("NumberValue") then
            trackCharConn(energy.Changed:Connect(function(val)
                if val >= 1 and cfg.autoActiveV4Enabled then
                    tryActivateRaceV4(c)
                end
            end))
        end
        local busy = c:FindFirstChild("Busy")
        if busy and busy:IsA("BoolValue") then
            trackCharConn(busy.Changed:Connect(function(val)
                if not val and cfg.autoActiveV4Enabled then
                    tryActivateRaceV4(c)
                end
            end))
        end
        local stun = c:FindFirstChild("Stun")
        if stun and stun:IsA("NumberValue") then
            trackCharConn(stun.Changed:Connect(function(val)
                if val <= 0 and cfg.autoActiveV4Enabled then
                    tryActivateRaceV4(c)
                end
            end))
        end
    end)
    if cfg.fastM1Enabled or cfg.auraFruitEnabled then
        task.defer(applyFastM1)
    end
    if cfg.autoObservationEnabled then
        task.delay(1.2, function()
            if state.alive then tryActivateObservation(c) end
        end)
    end
end

trackConn(player.CharacterAdded:Connect(attachCharacter))
if player.Character then
    attachCharacter(player.Character)
end

--============================================================
-- [13B] EXTENDED FARM & EVENT ENGINE (GROUPS A / B / C)
--============================================================
local features = {}

features.MATERIAL_LIST = {
    "Ectoplasm (Haunted Ship)",
    "Dragon Scale",
    "Conjured Cocoa",
    "Scrap Metal",
    "Mini Tusk",
    "Fish Tail",
    "Gunpowder",
    "Demonic Wisp",
    "Leather",
    "Blaze Ember (Hydra)",
    "Magma Ore",
    "Mystic Droplet",
    "Vampire Fang",
    "Radioactive Material",
    "Angel Wings",
}

features.MATERIAL_MOBS = {
    ["Dragon Scale"]         = { "Dragon Crew Warrior", "Dragon Crew Archer" },
    ["Conjured Cocoa"]       = { "Cocoa Warrior", "Chocolate Bar Battler" },
    ["Scrap Metal"]          = { "Pirate Millionaire", "Pistol Billionaire", "Mercenary", "Swan Pirate", "Brute", "Pirate" },
    ["Mini Tusk"]            = { "Mythological Pirate" },
    ["Fish Tail"]            = { "Fishman Raider", "Fishman Captain", "Fishman Warrior", "Fishman Commando" },
    ["Gunpowder"]            = { "Pistol Billionaire" },
    ["Demonic Wisp"]         = { "Demonic Soul", "Living Zombie", "Reborn Skeleton", "Posessed Mummy" },
    ["Leather"]              = { "Forest Pirate", "Jungle Pirate", "Marine Captain", "Pirate", "Brute" },
    ["Blaze Ember (Hydra)"]  = { "Dragon Crew Warrior", "Dragon Crew Archer", "Hydra Enforcer", "Venomous Assailant" },
    ["Magma Ore"]            = { "Lava Pirate", "Military Soldier", "Military Spy" },
    ["Mystic Droplet"]       = { "Water Fighter", "Sea Soldier" },
    ["Vampire Fang"]         = { "Vampire" },
    ["Radioactive Material"] = { "Factory Staff" },
    ["Angel Wings"]          = { "God's Guard", "Shanda", "Royal Squad", "Royal Soldier" },
}

features.TIKI_TYRANT_MOBS = {
    "Isle Outlaw", "Island Boy", "Sun-kissed Warrior", "Isle Champion", "Serpent Hunter", "Skull Slayer",
}

features.HYDRA_HUNTER_MOBS = {
    "Dragon Crew Warrior", "Dragon Crew Archer", "Hydra Enforcer", "Venomous Assailant",
}

features.TUSHITA_TORCHES = {
    Vector3.new(-10752, 417, -9366),
    Vector3.new(-11672, 334, -9474),
    Vector3.new(-12132, 521, -10655),
    Vector3.new(-13336, 486, -6985),
    Vector3.new(-13489, 332, -7925),
}

function features.getNetRemote(name)
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    return net and net:FindFirstChild(name) or nil
end

function features.hasInventoryItem(itemName)
    local low = tostring(itemName or ""):lower()
    if low == "" then return false, nil end
    local c = getChar()
    if c then
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and t.Name:lower():find(low, 1, true) then
                return true, t
            end
        end
    end
    local bp = player:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") and t.Name:lower():find(low, 1, true) then
                return true, t
            end
        end
    end
    return false, nil
end

-- Unified Spawn Cache (EnemySpawns + FortBuilderReplicatedSpawnPositionsFolder, TTL 3s) & Cluster Patrol
function features.refreshSpawnCache(force)
    local now = os.clock()
    if not force and (now - (runtime.lastSpawnCacheAt or 0)) < 3.0 and #runtime.cachedSpawnEntries > 0 then
        return runtime.cachedSpawnEntries
    end
    runtime.lastSpawnCacheAt = now
    local entries = runtime.cachedSpawnEntries
    table.clear(entries)

    local function ingestFolder(folder)
        if not folder then return end
        for _, s in ipairs(folder:GetChildren()) do
            if s:IsA("BasePart") then
                local n = s.Name
                if n ~= "Part" and n ~= "HumanoidRootPart" then
                    if n:find("%[Boss%]") and not runtime.seenBossSpawnNames[n] then
                        runtime.seenBossSpawnNames[n] = true
                        local clean = n:gsub("%[.-%]", ""):match("^%s*(.-)%s*$")
                        if clean and clean ~= "" then
                            runtime.masterBossList[clean] = n
                        end
                    end
                    local pos = s.Position
                    local dup = false
                    for i = 1, #entries do
                        local ex = entries[i]
                        if (ex.pos - pos).Magnitude < 8 then
                            dup = true
                            break
                        end
                    end
                    if not dup then
                        table.insert(entries, { name = n, pos = pos, part = s })
                    end
                end
            end
        end
    end

    local wo = workspace:FindFirstChild("_WorldOrigin")
    ingestFolder(wo and wo:FindFirstChild("EnemySpawns"))
    ingestFolder(ReplicatedStorage:FindFirstChild("FortBuilderReplicatedSpawnPositionsFolder"))
    return entries
end

function features.resetPatrol(patrolKey)
    local st = runtime.patrolState[patrolKey]
    if st then
        st.arrivedAt = 0
        st.locked = false
    end
end

function features.pickPatrolSpawnPos(myHRP, nameList, patrolKey, fallbackPoints)
    local entries = features.refreshSpawnCache(false)
    local clusters = {}
    for i = 1, #entries do
        local entry = entries[i]
        local matched = false
        for _, pat in ipairs(nameList) do
            if entry.name:find(pat, 1, true) then
                matched = true
                break
            end
        end
        if matched then
            local grouped = false
            for j = 1, #clusters do
                if (clusters[j] - entry.pos).Magnitude < 95 then
                    grouped = true
                    break
                end
            end
            if not grouped then
                table.insert(clusters, entry.pos)
            end
        end
    end

    if #clusters == 0 and type(fallbackPoints) == "table" then
        for _, pt in ipairs(fallbackPoints) do
            table.insert(clusters, pt)
        end
    end
    if #clusters == 0 then return nil, 0, 0 end

    local st = runtime.patrolState[patrolKey]
    if not st then
        st = { idx = 1, arrivedAt = 0, locked = false }
        runtime.patrolState[patrolKey] = st
    end
    if st.idx < 1 or st.idx > #clusters then
        st.idx = 1
        st.arrivedAt = 0
    end

    -- Khi bay tu xa toi lan dau -> chon cum gan nhat truoc roi khoa vong tuan tra de quet sach cac phong/bai
    if not st.locked then
        local bestIdx, bestDist = 1, math.huge
        for j = 1, #clusters do
            local d = (myHRP.Position - clusters[j]).Magnitude
            if d < bestDist then
                bestDist = d
                bestIdx = j
            end
        end
        st.idx = bestIdx
        st.arrivedAt = 0
        st.locked = true
    end

    local targetBase = clusters[st.idx]
    local hoverPos = targetBase + Vector3.new(0, 18, 0)
    local dist = (myHRP.Position - hoverPos).Magnitude
    local now = os.clock()
    if dist <= 26 then
        if st.arrivedAt == 0 then
            st.arrivedAt = now
        elseif #clusters > 1 and (now - st.arrivedAt) >= 1.8 then
            st.idx = (st.idx % #clusters) + 1
            st.arrivedAt = 0
            targetBase = clusters[st.idx]
            hoverPos = targetBase + Vector3.new(0, 18, 0)
        end
    elseif dist > 90 then
        st.arrivedAt = 0
    end
    return hoverPos, st.idx, #clusters
end

function features.findMobFromList(myHRP, nameList, allowSpawns)
    local enemies = workspace:FindFirstChild("Enemies")
    local bestMob, minDist = nil, math.huge
    local function matches(n)
        for _, pat in ipairs(nameList) do
            if n:find(pat, 1, true) then return true end
        end
        return false
    end
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and matches(e.Name) then
                local hum = e:FindFirstChildOfClass("Humanoid")
                local eHRP = e:FindFirstChild("HumanoidRootPart")
                if hum and hum.Health > 0 and eHRP then
                    local d = (myHRP.Position - eHRP.Position).Magnitude
                    if d < minDist then minDist = d; bestMob = e end
                end
            end
        end
    end
    local patrolKey = "list:" .. tostring(nameList[1] or "mob")
    if bestMob then
        features.resetPatrol(patrolKey)
        return bestMob, nil
    end
    if allowSpawns ~= false then
        local pPos = features.pickPatrolSpawnPos(myHRP, nameList, patrolKey)
        if pPos then
            return nil, pPos
        end
    end
    return nil, nil
end

function features.findNamedBoss(patternLower)
    for _, container in ipairs({ workspace:FindFirstChild("Enemies"), ReplicatedStorage }) do
        if container then
            for _, e in ipairs(container:GetChildren()) do
                if e:IsA("Model") and e.Name:lower():find(patternLower, 1, true) then
                    local hum = e:FindFirstChildOfClass("Humanoid")
                    local eHRP = e:FindFirstChild("HumanoidRootPart")
                    if eHRP and (not hum or hum.Health > 0) then
                        return e
                    end
                end
            end
        end
    end
    return nil
end

function features.triggerPromptOn(inst)
    if not inst then return end
    local pp = inst:IsA("ProximityPrompt") and inst or inst:FindFirstChildOfClass("ProximityPrompt") or inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    if pp and type(fireproximityprompt) == "function" then
        pcall(fireproximityprompt, pp)
    end
    local cd = inst:IsA("ClickDetector") and inst or inst:FindFirstChildOfClass("ClickDetector") or inst:FindFirstChildWhichIsA("ClickDetector", true)
    if cd and type(fireclickdetector) == "function" then
        pcall(fireclickdetector, cd)
    end
end

-- [ECTOPLASM] Auto Farm Ectoplasm (Haunted Ship - Sea 2: quet diet toan bo quai tren thuyen ma)
features.ECTOPLASM_MOBS = { "Cursed Captain", "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" }
features.HAUNTED_SHIP_PORTAL = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125)
features.HAUNTED_SHIP_ROOMS = {
    Vector3.new(923, 126, 32853),
    Vector3.new(1195, 126, 32980),
    Vector3.new(915, 45, 32950),
    Vector3.new(720, 126, 33080),
}

function features.scanEctoplasm(myHRP)
    local map = workspace:FindFirstChild("Map")
    local shipInt = map and map:FindFirstChild("GhostShipInterior")
    local shipExt = map and map:FindFirstChild("GhostShip")

    local hasShipData = (shipInt ~= nil) or (shipExt ~= nil) or (game.PlaceId == 4442272183)
    if not hasShipData then
        local entries = features.refreshSpawnCache(false)
        for i = 1, #entries do
            local n = entries[i].name
            if n:find("Ship Deckhand", 1, true) or n:find("Ship Steward", 1, true) or n:find("Ship Engineer", 1, true) then
                hasShipData = true
                break
            end
        end
    end
    if not hasShipData then
        return nil, nil, "Auto Ectoplasm | Hay qua Sea 2 (Haunted Ship)!"
    end

    local tpInt = shipInt and shipInt:FindFirstChild("TeleportSpawn")
    local portalPos = (tpInt and getInstancePos(tpInt)) or features.HAUNTED_SHIP_PORTAL

    -- Neu dang o ngoai Haunted Ship -> dich chuyen nhanh vao ben trong qua requestEntrance (khop TeleportQuests)
    if (myHRP.Position - portalPos).Magnitude > 2500 then
        local now = os.clock()
        if now - (runtime.lastHauntedShipPortalTry or 0) >= 1.5 then
            runtime.lastHauntedShipPortalTry = now
            local dest = portalPos
            task.spawn(function()
                local commF = getCommF()
                if commF then
                    pcall(function() commF:InvokeServer("requestEntrance", dest) end)
                end
            end)
        end
        local tpExt = shipExt and shipExt:FindFirstChild("TeleportSpawn")
        local extPos = tpExt and getInstancePos(tpExt)
        if extPos then
            return nil, extPos + Vector3.new(0, 3, 0), "Auto Ectoplasm | Dang vao cong Haunted Ship..."
        end
        return nil, nil, "Auto Ectoplasm | Dang dich chuyen vao Haunted Ship..."
    end

    -- Ben trong Haunted Ship: uu tien Cursed Captain, sau do diet toan bo quai gan nhat tren thuyen ma
    local bestMob, bestPrio, minDist = nil, 99, math.huge
    local function considerShipMob(e)
        if not e:IsA("Model") then return end
        local matched, prio = false, 2
        if e.Name:find("Cursed Captain", 1, true) then
            matched, prio = true, 1
        else
            for _, pat in ipairs(features.ECTOPLASM_MOBS) do
                if e.Name:find(pat, 1, true) then
                    matched = true
                    break
                end
            end
        end
        if not matched then return end
        local eHRP = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        local eHum = e:FindFirstChildOfClass("Humanoid")
        if not eHRP or (eHum and (eHum.Health <= 0 or eHum:GetState() == Enum.HumanoidStateType.Dead)) then return end
        if (eHRP.Position - portalPos).Magnitude > 2500 then return end
        local d = (myHRP.Position - eHRP.Position).Magnitude
        if prio < bestPrio or (prio == bestPrio and d < minDist) then
            bestPrio = prio
            minDist = d
            bestMob = e
        end
    end

    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            considerShipMob(e)
        end
    end
    if not bestMob then
        for _, e in ipairs(ReplicatedStorage:GetChildren()) do
            if e:IsA("Model") and e.Name:find("Cursed Captain", 1, true) then
                considerShipMob(e)
            end
        end
    end

    if bestMob then
        features.resetPatrol("ectoplasm")
        return bestMob, nil, "Auto Ectoplasm | Diet " .. bestMob.Name
    end

    local pPos, idx, tot = features.pickPatrolSpawnPos(myHRP, features.ECTOPLASM_MOBS, "ectoplasm", features.HAUNTED_SHIP_ROOMS)
    if pPos then
        return nil, pPos, string.format("Auto Ectoplasm | Quet phong Haunted Ship (%d/%d)...", idx, tot)
    end
    return nil, portalPos + Vector3.new(0, 18, 0), "Auto Ectoplasm | Cho quai Haunted Ship spawn..."
end

-- [A3] Auto Farm Materials
function features.scanMaterial(myHRP)
    local mat = cfg.selectedMaterial or "Dragon Scale"
    if mat == "Ectoplasm (Haunted Ship)" then
        return features.scanEctoplasm(myHRP)
    end
    local mobList = features.MATERIAL_MOBS[mat]
    if not mobList then return nil, nil, nil end
    local mob, spawnPos = features.findMobFromList(myHRP, mobList, true)
    if mob then
        return mob, nil, "Material (" .. mat .. "): " .. mob.Name
    elseif spawnPos then
        return nil, spawnPos, "Material (" .. mat .. "): Dang bay toi bai..."
    end
    return nil, nil, "Material (" .. mat .. "): Dang cho quai..."
end

-- [A4] Auto Farm Chest All Map (Stop on God's Chalice / Fist of Darkness)
function features.scanAllMapChest(myHRP)
    if cfg.autoChestStopSpecial then
        local hasChalice = features.hasInventoryItem("God's Chalice")
        local hasFist = features.hasInventoryItem("Fist of Darkness")
        if hasChalice or hasFist then
            local foundItem = hasChalice and "God's Chalice" or "Fist of Darkness"
            cfg.autoChestAllMap = false
            runtime.allChestTarget = nil
            runtime.allChestTargetSince = 0
            if uiRefs.autoChestAllToggle then
                local prev = uiRefs.syncing
                uiRefs.syncing = true
                uiRefs.autoChestAllToggle:Set(false)
                uiRefs.syncing = prev
            end
            if runtime.lastSpecialStopItem ~= foundItem then
                runtime.lastSpecialStopItem = foundItem
                notify("Auto Chest STOP!", "Da nhat duoc " .. foundItem .. "! Tu dong dung farm ruong de giu do!", nil, 6)
            end
            return nil, nil, nil
        else
            runtime.lastSpecialStopItem = nil
        end
    end

    local now = os.clock()
    if runtime.allChestTarget and runtime.allChestTargetSince > 0 and (now - runtime.allChestTargetSince > 6) then
        runtime.allTouchedChests[runtime.allChestTarget] = now
        runtime.allChestTarget = nil
        runtime.allChestTargetSince = 0
    end

    local bestObj, bestPos, bestDist = nil, nil, math.huge
    local function considerChest(obj)
        if not obj or not obj.Parent then return end
        local touchedAt = runtime.allTouchedChests[obj]
        if touchedAt and (now - touchedAt < 180) then return end
        if obj:GetAttribute("IsDisabled") == true then return end
        local pos = getInstancePos(obj)
        if not pos then return end
        local d = (myHRP.Position - pos).Magnitude
        if d < bestDist then
            bestDist = d
            bestObj = obj
            bestPos = pos
        end
    end

    local cm = workspace:FindFirstChild("ChestModels")
    if cm then
        for _, ch in ipairs(cm:GetChildren()) do
            considerChest(ch)
        end
    end
    if not bestObj then
        for _, ch in ipairs(CollectionService:GetTagged("_ChestTagged")) do
            considerChest(ch)
        end
    end

    if bestObj and bestPos then
        if bestObj ~= runtime.allChestTarget then
            runtime.allChestTarget = bestObj
            runtime.allChestTargetSince = now
        end
        if bestDist <= 10 then
            runtime.allTouchedChests[bestObj] = now
            runtime.allChestTarget = nil
            runtime.allChestTargetSince = 0
        elseif cfg.autoChestAllStyle == "TP" and (now - runtime.lastAllChestLoot >= 1.15) then
            myHRP.CFrame = CFrame.new(bestPos + Vector3.new(0, 2.5, 0))
            runtime.allTouchedChests[bestObj] = now
            runtime.allChestTarget = nil
            runtime.allChestTargetSince = 0
            runtime.lastAllChestLoot = now
        end
        return nil, bestPos + Vector3.new(0, 2, 0), string.format("Auto Chest All | %s (%dm)", bestObj.Name, math.floor(bestDist))
    end
    return nil, nil, "Auto Chest All | Dang quet ruong..."
end

-- [B5] Auto Kitsune Shrine & Azure Ember (cache kit:GetDescendants 2.0s)
function features.scanKitsuneShrine(myHRP)
    local kit = runtime.kitsune or findIsland("Kitsune Island")
    if not kit then
        runtime.cachedKitsuneIsland = nil
        runtime.cachedKitsuneShrine = nil
        table.clear(runtime.cachedKitsuneEmbers)
        return nil, nil, "Kitsune Shrine | Dang cho Kitsune Island..."
    end

    local now = os.clock()
    if runtime.cachedKitsuneIsland ~= kit or (now - (runtime.lastKitsuneScanAt or 0)) >= 2.0 then
        runtime.cachedKitsuneIsland = kit
        runtime.lastKitsuneScanAt = now
        table.clear(runtime.cachedKitsuneEmbers)
        runtime.cachedKitsuneShrine = nil
        for _, ch in ipairs(kit:GetDescendants()) do
            if ch:IsA("BasePart") or ch:IsA("Model") then
                local n = ch.Name:lower()
                if n:find("azureember") or n:find("embertemplate") or n:find("blueember") then
                    table.insert(runtime.cachedKitsuneEmbers, ch)
                elseif not runtime.cachedKitsuneShrine and (ch.Name == "ShrineActive" or ch.Name == "KitsuneStatue") then
                    runtime.cachedKitsuneShrine = ch
                end
            end
        end
    end

    -- 1. Thu gom Azure Ember dang roi (workspace:GetChildren moi 0.4s + cache kit)
    local bestEmber, bestPos, bestDist = nil, nil, math.huge
    local function checkEmber(obj)
        if not obj or not obj.Parent then return end
        local n = obj.Name:lower()
        if n:find("azureember") or n:find("embertemplate") or n:find("blueember") then
            local pos = getInstancePos(obj)
            if pos then
                local d = (myHRP.Position - pos).Magnitude
                if d < bestDist then bestDist = d; bestEmber = obj; bestPos = pos end
            end
        end
    end
    for _, ch in ipairs(workspace:GetChildren()) do checkEmber(ch) end
    for i = #runtime.cachedKitsuneEmbers, 1, -1 do
        local ch = runtime.cachedKitsuneEmbers[i]
        if ch and ch.Parent then
            checkEmber(ch)
        else
            table.remove(runtime.cachedKitsuneEmbers, i)
        end
    end

    if bestEmber and bestPos then
        if bestDist <= 14 then
            local collectRem = features.getNetRemote("RE/CollectBlueEmber")
            if collectRem and collectRem:IsA("RemoteEvent") then
                pcall(function() collectRem:FireServer() end)
            end
            features.triggerPromptOn(bestEmber)
        end
        return nil, bestPos + Vector3.new(0, 2, 0), string.format("Kitsune | Nhat Azure Ember (%dm)", math.floor(bestDist))
    end

    -- 2. Auto Trade tai Kitsune Shrine khi du Ember
    if cfg.autoKitsuneTradeEnabled then
        local emberCount = tonumber(player:GetAttribute("AzureEmber") or player:GetAttribute("EmberCount") or 0) or 0
        if emberCount == 0 then
            local _, tool = features.hasInventoryItem("Azure Ember")
            if tool then emberCount = cfg.kitsuneTradeMin end
        end
        if emberCount >= (cfg.kitsuneTradeMin or 15) then
            local shrine = (runtime.cachedKitsuneShrine and runtime.cachedKitsuneShrine.Parent and runtime.cachedKitsuneShrine) or kit
            local sPos = getInstancePos(shrine)
            if sPos then
                if (myHRP.Position - sPos).Magnitude <= 25 and os.clock() - (runtime.lastKitsunePrayTry or 0) >= 3 then
                    runtime.lastKitsunePrayTry = os.clock()
                    local touchRem = features.getNetRemote("RE/TouchKitsuneStatue")
                    if touchRem and touchRem:IsA("RemoteEvent") then pcall(function() touchRem:FireServer() end) end
                    local prayRem = features.getNetRemote("RF/KitsuneStatuePray")
                    if prayRem and prayRem:IsA("RemoteFunction") then pcall(function() prayRem:InvokeServer() end) end
                    local commF = getCommF()
                    if commF then pcall(function() commF:InvokeServer("KitsuneIsland", "Trade") end) end
                end
                return nil, sPos + Vector3.new(0, 6, 0), "Kitsune | Doi Azure Ember tai Shrine"
            end
        end
    end

    local kPos = getInstancePos(kit)
    if kPos and (myHRP.Position - kPos).Magnitude > 250 then
        return nil, kPos + Vector3.new(0, 120, 0), "Kitsune | Bay den Kitsune Island"
    end
    return nil, nil, "Kitsune | Cho Azure Ember spawn..."
end

-- [B6] Auto Prehistoric Island & Volcano Event (gom 2 vong GetDescendants thanh 1 lan quet moi 1.5s)
function features.scanPrehistoric(myHRP)
    local pre = runtime.prehistoric or findIsland("Prehistoric Island")
    if not pre then
        runtime.cachedPrehistoricIsland = nil
        table.clear(runtime.cachedPrehistoricEggs)
        table.clear(runtime.cachedPrehistoricPrompts)
        return nil, nil, "Prehistoric | Dang cho Prehistoric Island..."
    end

    local now = os.clock()
    if runtime.cachedPrehistoricIsland ~= pre or (now - (runtime.lastPrehistoricScanAt or 0)) >= 1.5 then
        runtime.cachedPrehistoricIsland = pre
        runtime.lastPrehistoricScanAt = now
        table.clear(runtime.cachedPrehistoricEggs)
        table.clear(runtime.cachedPrehistoricPrompts)
        for _, d in ipairs(pre:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                local p = d.Parent
                local pn = p and p.Name:lower() or ""
                if pn:find("lava") or pn:find("crack") or pn:find("hole") or pn:find("volcano") or pn:find("pressure") or pn:find("skull") or pn:find("relic") then
                    table.insert(runtime.cachedPrehistoricPrompts, d)
                end
            elseif d:IsA("Model") or d:IsA("BasePart") then
                local n = d.Name:lower()
                if n:find("dragonegg") or n:find("dinosaurbone") then
                    table.insert(runtime.cachedPrehistoricEggs, d)
                end
            end
        end
    end

    -- 1. Nhat Dragon Egg / Dinosaur Bones (O(1) tren danh sach da cache)
    if cfg.autoCollectDragonEgg then
        for i = #runtime.cachedPrehistoricEggs, 1, -1 do
            local d = runtime.cachedPrehistoricEggs[i]
            if d and d.Parent then
                local pos = getInstancePos(d)
                if pos then
                    if (myHRP.Position - pos).Magnitude <= 18 then
                        features.triggerPromptOn(d)
                        local eggRem = features.getNetRemote("RE/CollectedDragonEgg")
                        if eggRem and eggRem:IsA("RemoteEvent") then pcall(function() eggRem:FireServer() end) end
                    end
                    return nil, pos + Vector3.new(0, 4, 0), "Prehistoric | Nhat " .. d.Name
                end
            else
                table.remove(runtime.cachedPrehistoricEggs, i)
            end
        end
    end

    -- 2. Va vet nut nui lua (Volcano Pressure / Lava Cracks - O(1) kiem tra Enabled)
    local bestCrack, crackPos, crackDist = nil, nil, math.huge
    for i = #runtime.cachedPrehistoricPrompts, 1, -1 do
        local d = runtime.cachedPrehistoricPrompts[i]
        if d and d.Parent then
            if d.Enabled then
                local pos = getInstancePos(d.Parent)
                if pos then
                    local dist = (myHRP.Position - pos).Magnitude
                    if dist < crackDist then crackDist = dist; bestCrack = d; crackPos = pos end
                end
            end
        else
            table.remove(runtime.cachedPrehistoricPrompts, i)
        end
    end
    if bestCrack and crackPos then
        if crackDist <= 22 then
            features.triggerPromptOn(bestCrack)
        end
        return nil, crackPos + Vector3.new(0, 5, 0), string.format("Prehistoric | Xu ly Volcano (%dm)", math.floor(crackDist))
    end

    -- 3. Danh Lava Golem bao ve Relic
    local golem = features.findMobFromList(myHRP, { "Lava Golem" }, false)
    if golem then
        return golem, nil, "Prehistoric | Danh " .. golem.Name
    end

    local pPos = getInstancePos(pre)
    if pPos and (myHRP.Position - pPos).Magnitude > 220 then
        return nil, pPos + Vector3.new(0, 120, 0), "Prehistoric | Bay toi Prehistoric Island"
    end
    return nil, nil, "Prehistoric | Cho su kien Volcano..."
end

-- [C1] Auto Rip_Indra & Soul Reaper (auto trieu hoi neu dang cam Chalice / Hallow Essence)
function features.scanIndra(myHRP)
    local boss = features.findNamedBoss("rip_indra")
    if boss then
        return boss, nil, "Rip_Indra | Dang danh " .. boss.Name
    end
    if features.hasInventoryItem("God's Chalice") then
        local pedPos = Vector3.new(-5561, 314, -2663)
        if (myHRP.Position - pedPos).Magnitude <= 14 then
            local _, tool = features.hasInventoryItem("God's Chalice")
            local hum = getHum()
            if tool and hum then pcall(function() hum:EquipTool(tool) end) end
        end
        return nil, pedPos + Vector3.new(0, 4, 0), "Rip_Indra | Mang God's Chalice len be Castle"
    end
    return nil, nil, "Rip_Indra | Cho rip_indra spawn..."
end

function features.scanSoulReaper(myHRP)
    local boss = features.findNamedBoss("soul reaper")
    if boss then
        return boss, nil, "Soul Reaper | Dang danh " .. boss.Name
    end
    if features.hasInventoryItem("Hallow Essence") then
        local pedPos = Vector3.new(-8932, 142, 6063)
        if (myHRP.Position - pedPos).Magnitude <= 14 then
            local _, tool = features.hasInventoryItem("Hallow Essence")
            local hum = getHum()
            if tool and hum then pcall(function() hum:EquipTool(tool) end) end
        end
        return nil, pedPos + Vector3.new(0, 4, 0), "Soul Reaper | Dat Hallow Essence trieu hoi"
    end
    return nil, nil, "Soul Reaper | Cho Soul Reaper spawn..."
end

-- [C2] Auto Tyrant of the Skies (Tiki Outpost: nap 4 Eyes + danh Boss)
function features.scanTyrant(myHRP)
    local boss = features.findNamedBoss("tyrant of the skies")
    if boss then
        return boss, nil, "Tyrant of the Skies | Dang danh Boss!"
    end
    local mob, spawnPos = features.findMobFromList(myHRP, features.TIKI_TYRANT_MOBS, true)
    if mob then
        return mob, nil, "Tyrant (Nap Eyes) | Danh " .. mob.Name
    elseif spawnPos then
        return nil, spawnPos, "Tyrant (Nap Eyes) | Bay toi Tiki Outpost"
    end
    local tikiPos = Vector3.new(-16642, 213, 435)
    if (myHRP.Position - tikiPos).Magnitude > 350 then
        return nil, tikiPos, "Tyrant | Bay toi Tiki Outpost"
    end
    return nil, nil, "Tyrant | Cho quai Tiki hoi sinh..."
end

-- [C3] Auto Dragon Hunter Quest (Hydra - BO Dojo Belt theo yeu cau)
function features.scanDragonHunter(myHRP)
    -- 1. Thu gom Blaze Ember neu roi o Hydra
    for _, ch in ipairs(workspace:GetChildren()) do
        if (ch:IsA("BasePart") or ch:IsA("Model")) and ch.Name:lower():find("ember") then
            local pos = getInstancePos(ch)
            if pos and (myHRP.Position - pos).Magnitude <= 800 then
                if (myHRP.Position - pos).Magnitude <= 14 then
                    local rem = features.getNetRemote("RE/DragonDojoEmber")
                    if rem and rem:IsA("RemoteEvent") then pcall(function() rem:FireServer() end) end
                end
                return nil, pos + Vector3.new(0, 2, 0), "Dragon Hunter | Nhat Blaze Ember"
            end
        end
    end

    -- 2. Nhan quest Dragon Hunter qua RF/DragonHunter
    local qVis, qTxt = getActiveQuestText()
    local hasHydraQuest = qVis and (
        qTxt:find("Dragon Crew") or qTxt:find("Hydra") or qTxt:find("Venomous") or qTxt:find("Ember") or qTxt:find("Blaze")
    )
    if not hasHydraQuest and os.clock() - (runtime.lastDragonHunterTry or 0) >= 5 then
        runtime.lastDragonHunterTry = os.clock()
        task.spawn(function()
            local dhRem = features.getNetRemote("RF/DragonHunter")
            if dhRem and dhRem:IsA("RemoteFunction") then
                pcall(function() dhRem:InvokeServer({ Context = "Check" }) end)
                pcall(function() dhRem:InvokeServer({ Context = "Craft" }) end)
                pcall(function() dhRem:InvokeServer("Check") end)
                pcall(function() dhRem:InvokeServer("Accept") end)
            end
        end)
    end

    -- 3. Chon dung loai quai Hydra theo noi dung quest (hoac toan bo quai Hydra)
    local wantedMobs = features.HYDRA_HUNTER_MOBS
    if hasHydraQuest then
        for _, mName in ipairs(features.HYDRA_HUNTER_MOBS) do
            if qTxt:find(mName, 1, true) then
                wantedMobs = { mName }
                break
            end
        end
    end
    local mob, spawnPos = features.findMobFromList(myHRP, wantedMobs, true)
    if mob then
        return mob, nil, "Dragon Hunter | " .. mob.Name
    elseif spawnPos then
        return nil, spawnPos, "Dragon Hunter | Bay toi Hydra Island"
    end
    local hydraPos = Vector3.new(5862, 1208, 807)
    if (myHRP.Position - hydraPos).Magnitude > 450 then
        return nil, hydraPos + Vector3.new(0, 25, 0), "Dragon Hunter | Bay toi Dragon Hunter NPC"
    end
    return nil, nil, "Dragon Hunter | Cho quai Hydra..."
end

-- [C4] Auto Yama, Tushita, CDK, Soul Guitar & Live Server Status (Moon / Factory / Pirate Raid)
function features.formatDurationHMS(sec)
    sec = math.max(math.floor((tonumber(sec) or 0) + 0.5), 0)
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then
        return string.format("%dh %02dp %02ds", h, m, s)
    elseif m > 0 then
        return string.format("%dp %02ds", m, s)
    end
    return string.format("%ds", s)
end

function features.getCurrentSeaName()
    local mapAttr = tostring(workspace:GetAttribute("MAP") or Lighting:GetAttribute("MAP") or "")
    if mapAttr == "Sea1" then return "Sea 1"
    elseif mapAttr == "Sea2" then return "Sea 2"
    elseif mapAttr == "Sea3" then return "Sea 3"
    end
    local pid = game.PlaceId
    if pid == 2753915549 then return "Sea 1"
    elseif pid == 4442272183 then return "Sea 2"
    elseif pid == 7449423635 or pid == 100117331123089 then return "Sea 3"
    end
    local map = workspace:FindFirstChild("Map")
    if map and (map:FindFirstChild("GhostShipInterior") or map:FindFirstChild("GhostShip")) then
        return "Sea 2"
    end
    return "Sea ?"
end

function features.getMoonInfo()
    local phaseAttr = tonumber(Lighting:GetAttribute("MoonPhase"))
    local sky = Lighting:FindFirstChildOfClass("Sky")
    local id = sky and tostring(sky.MoonTextureId or "") or ""
    local isBlueMoon = (Lighting:GetAttribute("IsBlueMoon") == true)

    local isFull, label, pct, nightsUntilFull = false, "Chua ro pha trang", 0, nil
    if phaseAttr ~= nil then
        local p = math.floor(phaseAttr) % 8
        if p == 5 then
            isFull, label, pct, nightsUntilFull = true, "FULL MOON (100% - Pha 5/5)", 100, 0
        elseif p == 4 then
            label, pct, nightsUntilFull = "Sap Full Moon (75% - Con 1 dem)", 75, 1
        elseif p == 3 then
            label, pct, nightsUntilFull = "Ban Nguyet Tang (50% - Con 2 dem)", 50, 2
        elseif p == 2 then
            label, pct, nightsUntilFull = "Trang Khuyet Tang (25% - Con 3 dem)", 25, 3
        elseif p == 1 then
            label, pct, nightsUntilFull = "Trang Non (0-10% - Con 4 dem)", 10, 4
        elseif p == 0 then
            label, pct, nightsUntilFull = "Trang Khuyet Giam (25% - Con 5 dem)", 25, 5
        elseif p == 7 then
            label, pct, nightsUntilFull = "Ban Nguyet Giam (50% - Con 6 dem)", 50, 6
        elseif p == 6 then
            label, pct, nightsUntilFull = "Vua Qua Full Moon (75% - Con 7 dem)", 75, 7
        end
    else
        if id:find("9709149431") then isFull, label, pct, nightsUntilFull = true, "FULL MOON (100%)", 100, 0
        elseif id:find("9709149052") then label, pct, nightsUntilFull = "Gan Full Moon (75%)", 75, 1
        elseif id:find("9709143733") then label, pct, nightsUntilFull = "Ban Nguyet (50%)", 50, 2
        elseif id:find("9709150401") then label, pct, nightsUntilFull = "Trang Khuyet (25%)", 25, 3
        elseif id:find("9709149680") then label, pct, nightsUntilFull = "Trang Non (10%)", 10, 4
        end
    end

    -- 1 gio game Blox Fruits = ~60 giay thuc (1 ngay 24h = 1440s; Dem tu 18:00 den 05:00)
    local ct = tonumber(Lighting.ClockTime) or 0
    local clockH = math.floor(ct) % 24
    local clockM = math.floor((ct - math.floor(ct)) * 60)
    local clockStr = string.format("%02d:%02d", clockH, clockM)
    local isNight = (ct >= 18 or ct < 5)
    local secsToNight = isNight and 0 or math.max(math.floor((18 - ct) * 60), 0)
    local secsToDay = isNight and math.max(math.floor((((ct < 5) and (5 - ct) or (29 - ct))) * 60), 0) or 0

    local etaText
    if isFull then
        if isNight then
            etaText = "DANG FULL MOON! (Con ~" .. features.formatDurationHMS(secsToDay) .. " het dem)"
        else
            etaText = "FULL MOON DEM NAY! (Con ~" .. features.formatDurationHMS(secsToNight) .. " toi 18:00)"
        end
    elseif nightsUntilFull ~= nil then
        local secsToNextNight = isNight and (secsToDay + 13 * 60) or secsToNight
        local secsToFM = secsToNextNight + math.max(nightsUntilFull - 1, 0) * 1440
        etaText = string.format("Con %d dem (~%s toi Full Moon)", nightsUntilFull, features.formatDurationHMS(secsToFM))
    else
        etaText = isNight and ("Ban Dem (Con ~" .. features.formatDurationHMS(secsToDay) .. " sang)")
            or ("Ban Ngay (Con ~" .. features.formatDurationHMS(secsToNight) .. " toi dem)")
    end

    local blueTag = isBlueMoon and " | BLUE MOON DANG MO!" or ""
    local fullDesc = string.format(
        "%s%s\nGio game: %s (%s) | %s",
        label,
        blueTag,
        clockStr,
        isNight and "Ban Dem" or "Ban Ngay",
        etaText
    )
    return isFull, label, pct, {
        phase = phaseAttr,
        clockTime = ct,
        clockStr = clockStr,
        isNight = isNight,
        isBlueMoon = isBlueMoon,
        nightsUntilFull = nightsUntilFull,
        secsToNight = secsToNight,
        secsToDay = secsToDay,
        etaText = etaText,
        fullDesc = fullDesc,
    }
end

function features.getPirateRaidStatus()
    local castlePos = Vector3.new(-5543, 314, -2964)
    local enemies = workspace:FindFirstChild("Enemies")
    local count, hasTank = 0, false
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and not e.Name:find("%[Boss%]") then
                local eHRP = e:FindFirstChild("HumanoidRootPart")
                local eHum = e:FindFirstChildOfClass("Humanoid")
                if eHRP and eHum and eHum.Health > 0 and (eHRP.Position - castlePos).Magnitude <= 850 then
                    count += 1
                    if eHum.MaxHealth >= 60000 then hasTank = true end
                end
            end
        end
    end
    local now = os.clock()
    if count > 0 then
        runtime.pirateRaidLastSeen = now
        return true, string.format("DANG DIEN RA! Con %d quai tai Castle%s", count, hasTank and " (CO BOSS GIU TRAI!)" or "")
    end
    if runtime.pirateRaidLastSeen > 0 and (now - runtime.pirateRaidLastSeen) <= 15 then
        return true, "DANG DIEN RA! Dang cho wave tiep theo tai Castle..."
    end

    local sea = features.getCurrentSeaName()
    if sea ~= "Sea 3" then
        return false, "Chi dien ra o Sea 3 (Chu ky 1h 15p | Hien tai: " .. sea .. ")"
    end

    local cycle = 4500 -- 1 gio 15 phut
    local rem, sourceTag
    if runtime.pirateRaidLastSeen > 0 and (now - runtime.pirateRaidLastSeen) < cycle then
        rem = cycle - (now - runtime.pirateRaidLastSeen)
        sourceTag = "chinh xac theo dot vua roi"
    else
        local dgt = math.floor(workspace.DistributedGameTime or 0)
        rem = cycle - (dgt % cycle)
        sourceTag = "uoc tinh theo uptime server"
    end
    return false, string.format("Con ~%s (%s | Chu ky 1h15p)", features.formatDurationHMS(rem), sourceTag)
end

function features.getFactoryStatus()
    local enemies = workspace:FindFirstChild("Enemies")
    local core = enemies and enemies:FindFirstChild("Core")
    local now = os.clock()
    if core and core:IsA("Model") then
        local cHum = core:FindFirstChildOfClass("Humanoid")
        if not cHum or cHum.Health > 0 then
            runtime.factoryLastSeen = now
            local hpStr = (cHum and cHum.MaxHealth > 0)
                and string.format("Core con %d%% mau", math.floor((cHum.Health / cHum.MaxHealth) * 100 + 0.5))
                or "Core dang mo"
            return true, "DANG DIEN RA! " .. hpStr .. " - Pha ngay!"
        end
    end

    local sea = features.getCurrentSeaName()
    if sea ~= "Sea 2" then
        return false, "Chi dien ra o Sea 2 (Chu ky 1h 30p | Hien tai: " .. sea .. ")"
    end

    local cycle = 5400 -- 1 gio 30 phut
    local rem, sourceTag
    if runtime.factoryLastSeen > 0 and (now - runtime.factoryLastSeen) < cycle then
        rem = cycle - (now - runtime.factoryLastSeen)
        sourceTag = "chinh xac theo dot vua roi"
    else
        local dgt = math.floor(workspace.DistributedGameTime or 0)
        rem = cycle - (dgt % cycle)
        sourceTag = "uoc tinh theo uptime server"
    end
    return false, string.format("Con ~%s (%s | Chu ky 1h30p)", features.formatDurationHMS(rem), sourceTag)
end

function features.getServerEventsSnapshot()
    local hrp = getHRP()
    local myPos = hrp and hrp.Position or nil

    -- 1. Dao hiem & Trai roi (O(k), KHONG GetDescendants)
    local islParts = {}
    local function checkIsl(label, obj)
        if obj and obj.Parent then
            local pos = getInstancePos(obj)
            local distStr = (myPos and pos) and string.format(" (%dm)", math.floor((myPos - pos).Magnitude)) or ""
            table.insert(islParts, label .. distStr)
        end
    end
    local mir = (runtime.mirage and runtime.mirage.Parent and runtime.mirage) or findIsland("Mirage Island")
    local kit = (runtime.kitsune and runtime.kitsune.Parent and runtime.kitsune) or findIsland("Kitsune Island")
    local pre = (runtime.prehistoric and runtime.prehistoric.Parent and runtime.prehistoric) or findIsland("Prehistoric Island")
    checkIsl("Mirage", mir)
    checkIsl("Kitsune", kit)
    checkIsl("Prehistoric", pre)
    local map = workspace:FindFirstChild("Map")
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local locs = wo and wo:FindFirstChild("Locations")
    local frozen = (map and map:FindFirstChild("FrozenDimension")) or (locs and locs:FindFirstChild("Frozen Dimension"))
    checkIsl("Frozen Dimension", frozen)
    if mir and runtime.cachedBlueGearPart and runtime.cachedBlueGearPart.Parent and runtime.cachedBlueGearPart.Transparency < 0.99 then
        table.insert(islParts, "BLUE GEAR!")
    end

    local fruitNames = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if (obj:IsA("Tool") or obj:IsA("Model")) and (obj.Name:find("Fruit") or obj:GetAttribute("OriginalName")) then
            table.insert(fruitNames, tostring(obj:GetAttribute("OriginalName") or obj.Name))
        end
    end
    local islLine = (#islParts > 0) and ("Dao: " .. table.concat(islParts, ", ")) or "Dao hiem: Khong co"
    local fruitLine = (#fruitNames > 0) and ("Trai roi: " .. table.concat(fruitNames, ", ")) or "Trai roi: Khong co"
    local islandsDesc = islLine .. "\n" .. fruitLine

    -- 2. Boss hiem & Elite trong server (O(k) trong Enemies & ReplicatedStorage)
    local rareBossKeys = {
        { pat = "rip_indra", label = "rip_indra" },
        { pat = "dough king", label = "Dough King" },
        { pat = "cake prince", label = "Cake Prince" },
        { pat = "soul reaper", label = "Soul Reaper" },
        { pat = "tyrant of the skies", label = "Tyrant of the Skies" },
        { pat = "cursed captain", label = "Cursed Captain" },
        { pat = "darkbeard", label = "Darkbeard" },
        { pat = "leviathan", label = "Leviathan" },
    }
    local foundRare, seenRare = {}, {}
    local eliteFound = nil
    local totalBosses, seenBoss = 0, {}
    for _, cont in ipairs({ workspace:FindFirstChild("Enemies"), ReplicatedStorage }) do
        if cont then
            for _, e in ipairs(cont:GetChildren()) do
                if e:IsA("Model") and not seenBoss[e.Name] then
                    local hum = e:FindFirstChildOfClass("Humanoid")
                    local eHRP = e:FindFirstChild("HumanoidRootPart")
                    if eHRP and (not hum or hum.Health > 0) then
                        local low = e.Name:lower()
                        if isEliteBossName(e.Name) then
                            eliteFound = e.Name
                        end
                        if e.Name:find("%[Boss%]") or e.Name:find("Raid Boss") then
                            seenBoss[e.Name] = true
                            totalBosses += 1
                        end
                        for _, rb in ipairs(rareBossKeys) do
                            if not seenRare[rb.label] and low:find(rb.pat, 1, true) then
                                seenRare[rb.label] = true
                                table.insert(foundRare, rb.label)
                            end
                        end
                    end
                end
            end
        end
    end
    local eliteStr = eliteFound or "Chua spawn"
    if runtime.eliteProgress ~= nil then
        eliteStr = eliteStr .. string.format(" (Tien do: %d/30)", runtime.eliteProgress)
    end
    local rareStr = (#foundRare > 0) and table.concat(foundRare, ", ") or "Khong co"
    local bossesDesc = string.format("Elite: %s\nBoss hiem: %s | Tong Boss: %d", eliteStr, rareStr, totalBosses)

    return islandsDesc, bossesDesc
end

function features.scanYamaPull(myHRP)
    if features.hasInventoryItem("Yama") then
        cfg.autoYamaPullEnabled = false
        notify("Yama", "Da co kiem Yama trong kho! Tu dong tat Auto Pull Yama.", nil, 4)
        return nil, nil, nil
    end
    if runtime.eliteProgress == nil then
        refreshEliteProgress(false)
    end
    if runtime.eliteProgress and runtime.eliteProgress < 30 then
        return nil, nil, string.format("Auto Yama | Can du 30 Elite (hien tai: %d/30)", runtime.eliteProgress)
    end
    local templePos = Vector3.new(5226, 63, 858)
    local d = (myHRP.Position - templePos).Magnitude
    if d <= 20 then
        local map = workspace:FindFirstChild("Map")
        local waterfall = map and map:FindFirstChild("Waterfall")
        local sealed = waterfall and (waterfall:FindFirstChild("SealedKatana", true) or waterfall:FindFirstChild("Yama", true))
        if sealed then
            features.triggerPromptOn(sealed)
        end
    end
    return nil, templePos + Vector3.new(0, 3, 0), string.format("Auto Yama | Bay toi phong bi mat Hydra (%dm)", math.floor(d))
end

function features.scanTushita(myHRP)
    local hasTorch, torchTool = features.hasInventoryItem("Holy Torch")
    if hasTorch then
        local hum = getHum()
        if torchTool and hum and torchTool.Parent ~= getChar() then
            pcall(function() hum:EquipTool(torchTool) end)
        end
        runtime.tushitaTorchIdx = runtime.tushitaTorchIdx or 1
        local idx = math.clamp(runtime.tushitaTorchIdx, 1, #features.TUSHITA_TORCHES)
        local tPos = features.TUSHITA_TORCHES[idx]
        if (myHRP.Position - tPos).Magnitude <= 10 then
            if idx < #features.TUSHITA_TORCHES then
                runtime.tushitaTorchIdx = idx + 1
            else
                runtime.tushitaTorchIdx = 1
            end
        end
        return nil, tPos + Vector3.new(0, 2, 0), string.format("Auto Tushita | Dot duoc %d/5", idx)
    end
    local longma = features.findNamedBoss("longma")
    if longma then
        return longma, nil, "Auto Tushita | Danh Longma Boss"
    end
    return nil, nil, "Auto Tushita | Cho Holy Torch hoac Longma..."
end

function features.scanCdkHelper(myHRP)
    -- Uu tien danh Cursed Skeleton Boss hoac quai trong Heavenly / Hell Dimension
    local skelBoss = features.findNamedBoss("cursed skeleton")
    if skelBoss then
        return skelBoss, nil, "Auto CDK | Danh Cursed Skeleton Boss!"
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and (e.Name:find("Hell") or e.Name:find("Heaven") or e.Name:find("Cursed")) then
                local h = e:FindFirstChildOfClass("Humanoid")
                local p = e:FindFirstChild("HumanoidRootPart")
                if h and h.Health > 0 and p and (myHRP.Position - p.Position).Magnitude <= 1200 then
                    return e, nil, "Auto CDK | Trial: " .. e.Name
                end
            end
        end
    end
    -- Tu kiem tra tien do CDK moi 6s
    if os.clock() - (runtime.lastCdkTry or 0) >= 6 then
        runtime.lastCdkTry = os.clock()
        task.spawn(function()
            local commF = getCommF()
            if commF then
                pcall(function() commF:InvokeServer("CDKQuest", "Progress", "Good") end)
                pcall(function() commF:InvokeServer("CDKQuest", "Progress", "Evil") end)
            end
        end)
    end
    return nil, nil, "Auto CDK | Dang theo doi Trial / Cursed Skeleton..."
end

function features.scanSoulGuitar(myHRP)
    local isFullMoon, moonStr = features.getMoonInfo()
    local gravePos = Vector3.new(-8654, 140, 6170)
    -- Neu dang Full Moon va o gan bia mo -> goi cau nguyen
    if isFullMoon and (myHRP.Position - gravePos).Magnitude <= 35 and os.clock() - (runtime.lastCdkTry or 0) >= 4 then
        runtime.lastCdkTry = os.clock()
        local commF = getCommF()
        if commF then
            pcall(function() commF:InvokeServer("gravestoneEvent", 2) end)
            pcall(function() commF:InvokeServer("gravestoneEvent", 2, true) end)
        end
    end
    -- Neu co Living Zombie gan Haunted Castle -> gom danh 6 con cung luc
    local zombie = features.findMobFromList(myHRP, { "Living Zombie" }, false)
    if zombie and (myHRP.Position - gravePos).Magnitude < 1200 then
        return zombie, nil, "Soul Guitar | Gom & diet Living Zombie"
    end
    if isFullMoon then
        return nil, gravePos + Vector3.new(0, 6, 0), "Soul Guitar | FULL MOON -> Cau nguyen tai Gravestone"
    end
    return nil, nil, "Soul Guitar | Cho Full Moon (" .. moonStr .. ")"
end

-- [C6] Flower ESP, Mirage Gear ESP, Auto Race V2 / V3 & Auto Mirage Blue Gear
features.FLOWER_COLORS = {
    Flower1 = { label = "Blue Flower (V2)", color = Color3.fromRGB(90, 185, 255) },
    Flower2 = { label = "Red Flower (V2)", color = Color3.fromRGB(255, 85, 95) },
    Flower3 = { label = "Yellow Flower (V2)", color = Color3.fromRGB(255, 225, 85) },
}

function features.updateFlowerESP()
    if not cfg.flowerEspEnabled then
        clearBillboardMap(state.flowerEspBillboards)
        return
    end
    local hrp = getHRP()
    local active = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        local meta = features.FLOWER_COLORS[obj.Name]
        if meta then
            local part = resolvePart(obj)
            if part and part.Transparency < 1 then
                active[obj] = true
                local bb = state.flowerEspBillboards[obj]
                if not bb or not bb.Parent then
                    local newBB = createLabelBillboard("J4F_FlowerESP", part, meta.color)
                    newBB.Parent = obj
                    state.flowerEspBillboards[obj] = newBB
                    bb = newBB
                end
                local bbMeta = espMetaByBB[bb]
                local lbl = (bbMeta and bbMeta.lbl) or bb:FindFirstChild("InfoLabel")
                if lbl and hrp then
                    local nextText = string.format("%s [%dm]", meta.label, math.floor((hrp.Position - part.Position).Magnitude))
                    if not bbMeta or bbMeta.lastText ~= nextText then
                        if bbMeta then bbMeta.lastText = nextText end
                        lbl.Text = nextText
                    end
                end
            end
        end
    end
    for obj, bb in pairs(state.flowerEspBillboards) do
        if not active[obj] then
            if bb then pcall(function() bb:Destroy() end) end
            state.flowerEspBillboards[obj] = nil
        end
    end
end

function features.findMirageBlueGear()
    local mir = runtime.mirage or findIsland("Mirage Island")
    if not mir then
        runtime.cachedBlueGearIsland = nil
        runtime.cachedBlueGearPart = nil
        runtime.cachedMirageHighPart = nil
        return nil
    end
    if runtime.cachedBlueGearIsland ~= mir then
        runtime.cachedBlueGearIsland = mir
        runtime.cachedBlueGearPart = nil
        runtime.cachedMirageHighPart = nil
        runtime.lastBlueGearScanAt = 0
    end
    local cached = runtime.cachedBlueGearPart
    if cached and cached.Parent and cached:IsDescendantOf(mir) and cached.Transparency < 0.99 then
        return cached
    end
    local now = os.clock()
    if (now - (runtime.lastBlueGearScanAt or 0)) < 2.5 then
        return nil
    end
    runtime.lastBlueGearScanAt = now
    local foundGear = nil
    for _, d in ipairs(mir:GetDescendants()) do
        if d:IsA("BasePart") then
            if not foundGear and (d.Name == "Gear" or d.Name:lower():find("bluegear")) and d.Transparency < 0.99 then
                foundGear = d
            elseif not runtime.cachedMirageHighPart and d.Name == "HighestPoint" then
                runtime.cachedMirageHighPart = d
            end
        elseif not runtime.cachedMirageHighPart and d.Name == "HighestPoint" then
            runtime.cachedMirageHighPart = d
        end
    end
    runtime.cachedBlueGearPart = foundGear
    return foundGear
end

function features.updateMirageGearESP()
    if not cfg.mirageGearEspEnabled then
        clearBillboardMap(state.gearEspBillboards)
        return
    end
    local gear = features.findMirageBlueGear()
    local hrp = getHRP()
    if gear then
        local bb = state.gearEspBillboards[gear]
        if not bb or not bb.Parent then
            clearBillboardMap(state.gearEspBillboards)
            local newBB = createLabelBillboard("J4F_BlueGearESP", gear, Color3.fromRGB(56, 232, 255))
            newBB.MaxDistance = math.huge
            newBB.Parent = gear
            state.gearEspBillboards[gear] = newBB
            bb = newBB
        end
        local meta = espMetaByBB[bb]
        local lbl = (meta and meta.lbl) or bb:FindFirstChild("InfoLabel")
        if lbl and hrp then
            local nextText = string.format("BLUE GEAR [%dm]", math.floor((hrp.Position - gear.Position).Magnitude))
            if not meta or meta.lastText ~= nextText then
                if meta then meta.lastText = nextText end
                lbl.Text = nextText
            end
        end
    else
        clearBillboardMap(state.gearEspBillboards)
    end
end

function features.scanRaceV2(myHRP)
    local now = os.clock()
    if now - (runtime.lastRaceQuestTry or 0) >= 6 then
        runtime.lastRaceQuestTry = now
        task.spawn(function()
            local commF = getCommF()
            if commF then
                pcall(function() commF:InvokeServer("Alchemist", "1") end)
                pcall(function() commF:InvokeServer("Alchemist", "2") end)
                if features.hasInventoryItem("Flower 1") and features.hasInventoryItem("Flower 2") and features.hasInventoryItem("Flower 3") then
                    pcall(function() commF:InvokeServer("Alchemist", "3") end)
                end
            end
        end)
    end
    -- Uu tien nhat Hoa Xanh (Flower1) va Hoa Do (Flower2) tren map
    for _, fName in ipairs({ "Flower1", "Flower2" }) do
        local invName = (fName == "Flower1") and "Flower 1" or "Flower 2"
        if not features.hasInventoryItem(invName) then
            local obj = workspace:FindFirstChild(fName)
            local part = obj and resolvePart(obj)
            if part and part.Transparency < 1 then
                return nil, part.Position + Vector3.new(0, 2, 0), "Race V2 | Nhat " .. fName
            end
        end
    end
    -- Neu thieu Hoa Vang (Flower 3) -> farm Swan Pirate (Sea 2)
    if not features.hasInventoryItem("Flower 3") then
        local mob, sp = features.findMobFromList(myHRP, { "Swan Pirate" }, true)
        if mob then return mob, nil, "Race V2 | Farm Swan Pirate (Hoa Vang)" end
        if sp then return nil, sp, "Race V2 | Bay toi bai Swan Pirate" end
    end
    return nil, nil, "Race V2 | Da du hoa hoac cho hoa spawn..."
end

function features.scanRaceV3(myHRP)
    local now = os.clock()
    if now - (runtime.lastRaceQuestTry or 0) >= 8 then
        runtime.lastRaceQuestTry = now
        task.spawn(function()
            local commF = getCommF()
            if commF then
                pcall(function() commF:InvokeServer("Wenlocktoad", "1") end)
                pcall(function() commF:InvokeServer("Wenlocktoad", "2") end)
                pcall(function() commF:InvokeServer("Wenlocktoad", "3") end)
            end
        end)
    end
    -- Ho tro Human V3 (Diamond/Jeremy/Fajita) neu dang o Sea 2
    for _, bName in ipairs({ "diamond", "jeremy", "fajita" }) do
        local boss = features.findNamedBoss(bName)
        if boss then return boss, nil, "Race V3 | Danh " .. boss.Name end
    end
    return nil, nil, "Race V3 | Da nhan/kiem tra quest Arowe"
end

function features.scanMirageGear(myHRP)
    local mir = runtime.mirage or findIsland("Mirage Island")
    if not mir then
        return nil, nil, "Mirage Gear | Dang cho Mirage Island..."
    end
    local gear = features.findMirageBlueGear()
    if gear then
        return nil, gear.Position + Vector3.new(0, 2.5, 0), "Mirage Gear | Dang bay nhat BLUE GEAR!"
    end
    local highPart = (runtime.cachedMirageHighPart and runtime.cachedMirageHighPart.Parent and runtime.cachedMirageHighPart) or mir:FindFirstChild("HighestPoint", true)
    if highPart then runtime.cachedMirageHighPart = highPart end
    local destPos = highPart and getInstancePos(highPart) or (getInstancePos(mir) and (getInstancePos(mir) + Vector3.new(0, 145, 0)))
    if destPos then
        if (myHRP.Position - destPos).Magnitude <= 25 then
            -- Nhin thang len Mat Trang + bat Race V3 de kich hoat Blue Gear
            local cam = workspace.CurrentCamera
            if cam then
                local moonDir = Lighting:GetMoonDirection()
                if moonDir and moonDir.Magnitude > 0.01 then
                    pcall(function()
                        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + moonDir * 100)
                    end)
                end
            end
            if os.clock() - (runtime.lastMoonResonateTry or 0) >= 2.5 then
                runtime.lastMoonResonateTry = os.clock()
                local commE = getCommE()
                if commE then pcall(function() commE:FireServer("ActivateAbility") end) end
            end
            local _, moonStr = features.getMoonInfo()
            return nil, destPos + Vector3.new(0, 4, 0), "Mirage Gear | Nhin trang + bat V3 (" .. moonStr .. ")"
        end
        return nil, destPos + Vector3.new(0, 4, 0), "Mirage Gear | Bay len dinh Mirage Island"
    end
    return nil, nil, "Mirage Gear | Dang quet Mirage..."
end

--============================================================
-- [13C] MODULAR FEATURE ENGINES (S1/S3, F2/F3, R1/R3, W2-W6, U1/U3/U4)
--============================================================

-- Helper: dung Net:RemoteFunction / RemoteEvent truc tiep cua Blox Fruits (ho tro ca Virtual Remote)
function features.getNetWrapper(kind, name)
    local ok, rem = pcall(function()
        local netMod = require(ReplicatedStorage.Modules.Net)
        if kind == "RF" then
            return netMod:RemoteFunction(name)
        else
            return netMod:RemoteEvent(name, true)
        end
    end)
    if ok and rem then return rem end
    return features.getNetRemote((kind == "RF" and "RF/" or "RE/") .. name)
end

-- Helper: cast skill + silent aim khi danh Sea Beast / Ghost Ship / Trial Shark
function features.castRangedSkillsOn(tPart)
    if not tPart or not tPart.Parent then return end
    local now = os.clock()
    if now - (runtime.lastSeaSkillCast or 0) < math.max(cfg.autoSkillDelay or 0.4, 0.25) then return end
    runtime.lastSeaSkillCast = now
    if uiRefs and uiRefs.ensureSilentAimHook then
        uiRefs.ensureSilentAimHook()
    end
    local vel = tPart.AssemblyLinearVelocity
    _G.J4F_SKILL_FARM_SILENT.active = true
    _G.J4F_SKILL_FARM_SILENT.pos = tPart.Position + Vector3.new(vel.X, math.clamp(vel.Y, -40, 40), vel.Z) * 0.08
    _G.J4F_SKILL_FARM_SILENT.part = tPart
    runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
    local myTok = runtime.skillSilentToken
    task.delay(0.3, function()
        if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
            _G.J4F_SKILL_FARM_SILENT.active = false
            _G.J4F_SKILL_FARM_SILENT.pos = nil
            _G.J4F_SKILL_FARM_SILENT.part = nil
        end
    end)
    local keyMap = {
        Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F,
    }
    local anyKey = false
    for kName, kEnum in pairs(keyMap) do
        if cfg.autoSkillKeys[kName] then
            anyKey = true
            castSkillNative(kEnum, 0.06)
        end
    end
    if not anyKey then
        castSkillNative(Enum.KeyCode.Z, 0.06)
        castSkillNative(Enum.KeyCode.X, 0.06)
        castSkillNative(Enum.KeyCode.C, 0.06)
    end
end

-- [U4] Discord Webhook Notifier (async, non-blocking, dedup TTL)
function features.sendWebhook(title, desc, colorDec, dedupKey, ttlSec)
    if not cfg.webhookEnabled and dedupKey ~= "test" then return false, "Webhook dang tat" end
    local url = tostring(cfg.webhookUrl or ""):match("^%s*(.-)%s*$")
    if url == "" or not url:find("^https?://") then
        return false, "URL Webhook khong hop le"
    end
    local now = os.clock()
    if dedupKey and dedupKey ~= "test" then
        local lastAt = runtime.webhookSentCache[dedupKey]
        if lastAt and (now - lastAt) < (ttlSec or 180) then
            return false, "Cooldown"
        end
        runtime.webhookSentCache[dedupKey] = now
    end
    local reqFn = request or http_request or (syn and syn.request) or (http and http.request)
    if type(reqFn) ~= "function" then
        return false, "Executor khong ho tro request HTTP"
    end
    local payload = {
        username = "J4F Blox Fruits Notifier",
        embeds = {
            {
                title = tostring(title or "J4F Alert"),
                description = tostring(desc or ""),
                color = tonumber(colorDec) or 3447003,
                fields = {
                    { name = "Player", value = player.Name, inline = true },
                    { name = "PlaceId", value = tostring(game.PlaceId), inline = true },
                    { name = "JobId", value = "```" .. tostring(game.JobId or "N/A") .. "```", inline = false },
                },
                footer = { text = "J4F Hub • " .. formatClockStamp() },
            },
        },
    }
    task.spawn(function()
        pcall(function()
            reqFn({
                Url = url,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode(payload),
            })
        end)
    end)
    return true, "Da gui"
end

function features.pollWebhookEvents()
    if not cfg.webhookEnabled or tostring(cfg.webhookUrl or "") == "" then return end
    local evs = cfg.webhookEvents
    if type(evs) ~= "table" then return end

    if evs["God's Chalice / Fist of Darkness"] then
        if features.hasInventoryItem("God's Chalice") then
            features.sendWebhook("Vat Pham Hiem: God's Chalice!", "Da phat hien **God's Chalice** trong balo!", 16766720, "item_chalice", 300)
        end
        if features.hasInventoryItem("Fist of Darkness") then
            features.sendWebhook("Vat Pham Hiem: Fist of Darkness!", "Da phat hien **Fist of Darkness** trong balo!", 9109759, "item_fist", 300)
        end
    end

    if evs["Trai Roi / Nhat Trai"] then
        for _, obj in ipairs(workspace:GetChildren()) do
            if (obj:IsA("Tool") or obj:IsA("Model")) and (obj.Name:find("Fruit") or obj:GetAttribute("OriginalName")) then
                local fname = tostring(obj:GetAttribute("OriginalName") or obj.Name)
                features.sendWebhook("Trai Ac Quy Roi Tren Map!", "Phat hien trai: **" .. fname .. "**", 16753920, "fruit_" .. fname, 180)
                break
            end
        end
    end

    if evs["Mirage / Kitsune / Prehistoric"] then
        local m = runtime.mirage or findIsland("Mirage Island")
        if m then features.sendWebhook("Secret Island: Mirage Island!", "Mirage Island da xuat hien trong server!", 5299455, "isl_mirage", 600) end
        local k = runtime.kitsune or findIsland("Kitsune Island")
        if k then features.sendWebhook("Secret Island: Kitsune Island!", "Kitsune Island da xuat hien trong server!", 10846975, "isl_kitsune", 600) end
        local p = runtime.prehistoric or findIsland("Prehistoric Island")
        if p then features.sendWebhook("Secret Island: Prehistoric Island!", "Prehistoric Island da xuat hien trong server!", 16752715, "isl_prehistoric", 600) end
    end

    if evs["Blue Gear / Dragon Egg"] then
        local gear = features.findMirageBlueGear()
        if gear then
            features.sendWebhook("Mirage Blue Gear!", "Blue Gear da spawn tren Mirage Island!", 3729663, "blue_gear", 600)
        end
        if features.hasInventoryItem("Dragon Egg") then
            features.sendWebhook("Dragon Egg!", "Da nhat duoc **Dragon Egg**!", 16734208, "dragon_egg", 300)
        end
    end

    if evs["Full Moon"] then
        local isFull = features.getMoonInfo()
        if isFull then
            features.sendWebhook("FULL MOON (100%)!", "Server hien tai dang **Full Moon**!", 16772736, "full_moon", 900)
        end
    end
end

-- [STANDALONE] Auto Lum Cuc Lua (Blaze Ember) - Event-driven RE/DragonDojoEmber + Workspace scan
function features.syncBlazeEmberConn()
    local want = (cfg.autoBlazeEmberEnabled == true) or (cfg.autoDragonHunterEnabled == true)
    if want and not runtime.blazeEmberConn then
        local rem = features.getNetRemote("RE/DragonDojoEmber")
        if rem and rem:IsA("RemoteEvent") then
            runtime.blazeEmberConn = rem.OnClientEvent:Connect(function(payload)
                if not state.alive then return end
                if type(payload) == "table" and payload.Context == "SpawnEmber" and type(payload.Embers) == "table" then
                    local exp = os.clock() + 35
                    for _, cf in ipairs(payload.Embers) do
                        if typeof(cf) == "CFrame" then
                            table.insert(runtime.blazeEmberQueue, { pos = cf.Position, expires = exp })
                        elseif typeof(cf) == "Vector3" then
                            table.insert(runtime.blazeEmberQueue, { pos = cf, expires = exp })
                        end
                    end
                end
            end)
        end
    elseif not want and runtime.blazeEmberConn then
        pcall(function() runtime.blazeEmberConn:Disconnect() end)
        runtime.blazeEmberConn = nil
        table.clear(runtime.blazeEmberQueue)
    end
end

function features.scanBlazeEmber(myHRP)
    features.syncBlazeEmberConn()
    local now = os.clock()
    local bestPos, bestDist, bestQIdx, bestObj = nil, math.huge, nil, nil

    -- 1. Quet danh sach Blaze Ember nhan tu su kien RE/DragonDojoEmber.OnClientEvent
    for i = #runtime.blazeEmberQueue, 1, -1 do
        local entry = runtime.blazeEmberQueue[i]
        if not entry or now > (entry.expires or 0) then
            table.remove(runtime.blazeEmberQueue, i)
        else
            local d = (myHRP.Position - entry.pos).Magnitude
            if d < bestDist then
                bestDist = d
                bestPos = entry.pos
                bestQIdx = i
                bestObj = nil
            end
        end
    end

    -- 2. Quet truc tiep children cua workspace & _WorldOrigin cho Ember da spawn san
    for _, root in ipairs({ workspace, workspace:FindFirstChild("_WorldOrigin") }) do
        if root then
            for _, ch in ipairs(root:GetChildren()) do
                if (ch:IsA("BasePart") or ch:IsA("Model")) then
                    local low = ch.Name:lower()
                    if low:find("ember", 1, true) and not low:find("azure", 1, true) and not low:find("blue", 1, true) then
                        local pos = getInstancePos(ch)
                        if pos then
                            local d = (myHRP.Position - pos).Magnitude
                            if d <= 2200 and d < bestDist then
                                bestDist = d
                                bestPos = pos
                                bestQIdx = nil
                                bestObj = ch
                            end
                        end
                    end
                end
            end
        end
    end

    if bestPos then
        if cfg.blazeEmberStyle == "TP" and (now - (runtime.lastEmberTp or 0) >= 0.45) then
            runtime.lastEmberTp = now
            myHRP.CFrame = CFrame.new(bestPos + Vector3.new(0, 2, 0))
            bestDist = 0
        end
        if bestDist <= 16 then
            local rem = features.getNetWrapper("RE", "DragonDojoEmber")
            if rem then pcall(function() rem:FireServer() end) end
            if bestObj and type(firetouchinterest) == "function" then
                local bp = resolvePart(bestObj)
                if bp then
                    pcall(function()
                        firetouchinterest(myHRP, bp, 0)
                        firetouchinterest(myHRP, bp, 1)
                    end)
                end
            end
            if bestQIdx then
                table.remove(runtime.blazeEmberQueue, bestQIdx)
            end
        end
        return nil, bestPos + Vector3.new(0, 2, 0), string.format("Blaze Ember | Lum cuc lua (%dm)", math.floor(bestDist))
    end
    return nil, nil, nil
end

-- [F3] Auto Pirate Raid (Castle Sea 3) & Auto Factory (Core Sea 2) - 2 chuc nang tach biet
function features.scanPirateRaid(myHRP)
    local castlePos = Vector3.new(-5543, 314, -2964)
    local enemies = workspace:FindFirstChild("Enemies")
    local bestMob, bestScore = nil, -1
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") and not e.Name:find("%[Boss%]") then
                local eHRP = e:FindFirstChild("HumanoidRootPart")
                local eHum = e:FindFirstChildOfClass("Humanoid")
                if eHRP and eHum and eHum.Health > 0 and (eHRP.Position - castlePos).Magnitude <= 850 then
                    -- Uu tien con Tanky mau trau giu trai cuoi, sau do con gan nhat
                    local dist = (myHRP.Position - eHRP.Position).Magnitude
                    local score = (eHum.MaxHealth >= 60000 and 1e6 or 0) - dist
                    if score > bestScore then
                        bestScore = score
                        bestMob = e
                    end
                end
            end
        end
    end
    local now = os.clock()
    if bestMob then
        runtime.pirateRaidLastSeen = now
        return bestMob, nil, "Pirate Raid | Diet " .. bestMob.Name
    end
    if runtime.pirateRaidLastSeen > 0 and (now - runtime.pirateRaidLastSeen) <= 15 then
        return nil, castlePos + Vector3.new(0, 35, 0), "Pirate Raid | Cho wave tiep theo tai Castle..."
    end
    return nil, nil, nil
end

function features.scanFactory(myHRP)
    local enemies = workspace:FindFirstChild("Enemies")
    local core = enemies and enemies:FindFirstChild("Core")
    if core and core:IsA("Model") then
        local cHum = core:FindFirstChildOfClass("Humanoid")
        local cPart = resolvePart(core)
        if cPart and (not cHum or cHum.Health > 0) then
            return core, nil, "Auto Factory | Dang pha Core!"
        end
    end
    return nil, nil, nil
end

-- [W2] Auto Grab Dropped Fruit
function features.scanDroppedFruit(myHRP)
    local bestObj, bestPart, bestDist = nil, nil, math.huge
    for _, obj in ipairs(workspace:GetChildren()) do
        if (obj:IsA("Tool") or obj:IsA("Model")) and (obj.Name:find("Fruit") or obj:GetAttribute("OriginalName")) then
            local part = resolvePart(obj)
            if part then
                local d = (myHRP.Position - part.Position).Magnitude
                if d < bestDist then
                    bestDist = d
                    bestObj = obj
                    bestPart = part
                end
            end
        end
    end
    if bestObj and bestPart then
        runtime.fruitMissingSince = 0
        local fname = tostring(bestObj:GetAttribute("OriginalName") or bestObj.Name)
        if bestDist <= 18 then
            local hum = getHum()
            if bestObj:IsA("Tool") and hum then
                pcall(function() hum:EquipTool(bestObj) end)
            end
            if type(firetouchinterest) == "function" then
                pcall(function()
                    firetouchinterest(myHRP, bestPart, 0)
                    firetouchinterest(myHRP, bestPart, 1)
                end)
            end
            if cfg.autoStoreGrabbedFruit then
                task.delay(0.35, function()
                    if state.alive then storeAllFruits(true) end
                end)
            end
        end
        return nil, bestPart.Position + Vector3.new(0, 2, 0), string.format("Auto Fruit | Nhat %s (%dm)", fname, math.floor(bestDist))
    end
    if cfg.autoHopFindFruit then
        local now = os.clock()
        if runtime.fruitMissingSince == 0 then
            runtime.fruitMissingSince = now
        elseif (now - runtime.fruitMissingSince) >= 8 then
            runtime.fruitMissingSince = 0
            executeHop()
        end
    else
        runtime.fruitMissingSince = 0
    end
    return nil, nil, nil
end

-- [F2] Auto Collect Berry (RF/ClaimBerry + BerryBush tag - 100% khop BerryBushClient)
features.BERRY_FILTER_VALUES = {
    "Tat Ca (All)",
    "White Cloud Berry",
    "Pink Pig Berry",
    "Blue Icicle Berry",
    "Purple Jelly Berry",
    "Red Cherry Berry",
    "Green Toad Berry",
    "Yellow Star Berry",
    "Orange Berry",
}

function features.scanBerry(myHRP)
    local filter = cfg.berryCollectFilter or {}
    local acceptAll = (filter["Tat Ca (All)"] == true) or (next(filter) == nil)
    local bestBush, bestParentName, bestAttrKey, bestBerryName, bestPos, bestDist = nil, nil, nil, nil, nil, math.huge

    for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
        if bush and bush.Parent then
            local parentModel = bush.Parent
            local bushCF = parentModel:GetAttribute("CFrame")
            for attrKey, attrVal in pairs(bush:GetAttributes()) do
                if type(attrKey) == "string" and attrKey:sub(1, 12) == "_BerryCFrame"
                    and type(attrVal) == "string" and attrVal:find("Berry", 1, true)
                    and (acceptAll or filter[attrVal] == true) then
                    local pos = nil
                    if typeof(bushCF) == "CFrame" then
                        local localOff = parentModel:GetAttribute(attrKey)
                        if typeof(localOff) == "CFrame" then
                            pos = bushCF:ToWorldSpace(localOff).Position
                        else
                            pos = bushCF.Position
                        end
                    end
                    if not pos then pos = getInstancePos(parentModel) end
                    if pos then
                        local d = (myHRP.Position - pos).Magnitude
                        if d < bestDist then
                            bestDist = d
                            bestBush = bush
                            bestParentName = parentModel.Name
                            bestAttrKey = attrKey
                            bestBerryName = attrVal
                            bestPos = pos
                        end
                    end
                end
            end
        end
    end

    local now = os.clock()
    if bestBush and bestPos then
        runtime.berryEmptySince = 0
        if cfg.berryCollectStyle == "TP" and bestDist <= 380 and (now - (runtime.lastBerryClaim or 0) >= 0.85) then
            myHRP.CFrame = CFrame.new(bestPos + Vector3.new(0, 2.5, 0))
            bestDist = 0
        end
        if bestDist <= 14 and (now - (runtime.lastBerryClaim or 0) >= 0.38) then
            runtime.lastBerryClaim = now
            local pName, aKey, bInst = bestParentName, bestAttrKey, bestBush
            task.spawn(function()
                local claimRF = features.getNetWrapper("RF", "ClaimBerry")
                if claimRF then
                    pcall(function() claimRF:InvokeServer(pName, aKey) end)
                end
                features.triggerPromptOn(bInst)
            end)
        end
        return nil, bestPos + Vector3.new(0, 2.5, 0), string.format("Auto Berry | %s (%dm)", tostring(bestBerryName), math.floor(bestDist))
    end

    if cfg.autoBerryHop then
        if runtime.berryEmptySince == 0 then
            runtime.berryEmptySince = now
        elseif (now - runtime.berryEmptySince) >= 7 then
            runtime.berryEmptySince = 0
            executeHop()
        end
        return nil, nil, "Auto Berry | Het Berry -> Chuan bi Hop..."
    end
    runtime.berryEmptySince = 0
    return nil, nil, "Auto Berry | Khong con Berry nao trong server"
end

-- [W3] Remote Craft Menu (RF/Craft + GetCraftPlayerData + CraftUtil:Check - 100% live verified)
features.RECIPE_LIST = {
    "Mythical Scroll",
    "Legendary Scroll",
    "Rare Scroll",
    "Common Scroll",
    "Monster Magnet (Shark Anchor)",
    "Volcanic Magnet",
    "Dragonheart",
    "Dragonstorm",
    "Leviathan Shield",
    "Leviathan Crown",
    "BeastHunter Boat",
    "Dino Hood",
    "Terror Jaw",
    "Shark Tooth Necklace",
    "T-Rex Skull",
    "Loot Seeker",
    "Fortune Elixir",
    "Berserkers Elixir",
    "Aggro Elixir",
    "Lava Potion",
    "Fish Kebab",
}

features.RECIPE_KEY_BY_LABEL = {
    ["Mythical Scroll"] = "MythicalScroll",
    ["Legendary Scroll"] = "LegendaryScroll",
    ["Rare Scroll"] = "RareScroll",
    ["Common Scroll"] = "CommonScroll",
    ["Monster Magnet (Shark Anchor)"] = "SharkAnchor",
    ["Volcanic Magnet"] = "Volcanic Magnet",
    ["Dragonheart"] = "Dragonheart",
    ["Dragonstorm"] = "Dragonstorm",
    ["Leviathan Shield"] = "LeviathanShield",
    ["Leviathan Crown"] = "LeviathanCrown",
    ["BeastHunter Boat"] = "LeviathanBoat",
    ["Dino Hood"] = "DinoHood",
    ["Terror Jaw"] = "TerrorJaw",
    ["Shark Tooth Necklace"] = "ToothNecklace",
    ["T-Rex Skull"] = "TRexSkull",
    ["Loot Seeker"] = "Loot Seeker",
    ["Fortune Elixir"] = "Fortune Elixir",
    ["Berserkers Elixir"] = "Berserkers Elixir",
    ["Aggro Elixir"] = "Aggro Elixir",
    ["Lava Potion"] = "Lava Potion",
    ["Fish Kebab"] = "Fish Kebab",
}

function features.resolveRecipeKey(labelOrKey)
    return features.RECIPE_KEY_BY_LABEL[labelOrKey] or tostring(labelOrKey or "MythicalScroll")
end

function features.checkCraftRecipe(labelOrKey)
    local key = features.resolveRecipeKey(labelOrKey or cfg.selectedCraftRecipe)
    local ok, could, summary = pcall(function()
        local recipes = require(ReplicatedStorage.Modules.Data.CraftingRecipes)
        local rec = recipes and recipes[key]
        if not rec then return false, "Khong tim thay recipe: " .. tostring(key) end
        local getDataRF = features.getNetWrapper("RF", "GetCraftPlayerData")
        local pData = getDataRF and getDataRF:InvokeServer() or nil
        local craftUtil = ReplicatedStorage.Modules:FindFirstChild("CraftUtil") and require(ReplicatedStorage.Modules.CraftUtil)
        if pData and craftUtil and type(craftUtil.Check) == "function" then
            local chk = craftUtil:Check(player, key, pData)
            if type(chk) == "table" and type(chk.Required) == "table" then
                local parts = {}
                local qty = math.max(tonumber(cfg.craftQuantity) or 1, 1)
                local allOk = (chk.Result and chk.Result.Could == true)
                for _, req in ipairs(chk.Required) do
                    local need = (req.Required or 1) * qty
                    local have = req.Count or 0
                    if have < need then allOk = false end
                    table.insert(parts, string.format("%s: %d/%d", tostring(req.Name), have, need))
                end
                local tail = allOk and " -> SAN SANG CRAFT!" or (" -> " .. tostring((chk.Result and chk.Result.ErrorMessage) or "Thieu nguyen lieu"))
                return allOk, table.concat(parts, " | ") .. tail
            end
        end
        local parts = {}
        if type(rec.Ingredients) == "table" then
            for mat, amt in pairs(rec.Ingredients) do
                table.insert(parts, tostring(mat) .. " x" .. tostring(amt))
            end
        end
        return false, "Can: " .. table.concat(parts, ", ")
    end)
    if not ok then
        return false, "Loi kiem tra recipe"
    end
    if uiRefs and uiRefs.craftStatusPara and not (Window and Window.Minimized) then
        if summary ~= runtime.lastCraftStatusText then
            runtime.lastCraftStatusText = summary
            pcall(function() uiRefs.craftStatusPara:SetDesc(summary) end)
        end
    end
    return could == true, summary
end

function features.craftRecipeKey(labelOrKey, qty, silent)
    local key = features.resolveRecipeKey(labelOrKey or cfg.selectedCraftRecipe)
    local amount = math.clamp(math.floor(tonumber(qty) or tonumber(cfg.craftQuantity) or 1), 1, 10)
    local craftRF = features.getNetWrapper("RF", "Craft")
    if not craftRF then
        if not silent then notify("Remote Craft", "Khong tim thay RF/Craft!", nil, 3) end
        return false
    end
    local ok, res = pcall(function()
        return craftRF:InvokeServer("Craft", key, amount, {})
    end)
    if ok and res then
        if not silent then
            notify("Remote Craft", "Da craft thanh cong: " .. tostring(labelOrKey or key) .. " x" .. tostring(amount), nil, 3.5)
        end
        task.defer(features.checkCraftRecipe, labelOrKey or key)
        return true
    end
    if not silent then
        notify("Remote Craft", "Chua craft duoc " .. tostring(labelOrKey or key) .. " (thieu nguyen lieu hoac chua mo dieu kien).", nil, 3.5)
    end
    return false
end

-- [S1/S3] Granular Auto Sea Event & Auto Shark Anchor
features.SEA_EVENT_TARGET_LIST = {
    "Anchored Terror Shark",
    "Terror Shark",
    "Piranha",
    "Sea Beast",
    "Shark",
    "Ghost Ship / Shipwreck",
}

features.SEA_ZONE_POS = {
    ["Zone 2"] = Vector3.new(-21500, 25, 1800),
    ["Zone 3"] = Vector3.new(-25500, 25, 2800),
    ["Zone 4"] = Vector3.new(-29500, 25, 3800),
    ["Zone 5"] = Vector3.new(-34000, 25, 4800),
    ["Zone 6"] = Vector3.new(-39500, 25, 6000),
}

function features.scanSeaEvent(myHRP)
    local now = os.clock()
    local targetsCfg = cfg.seaEventTargets or {}
    local wantAnchor = cfg.autoSharkAnchorEnabled == true
    local wantAnchoredTS = wantAnchor or (targetsCfg["Anchored Terror Shark"] == true)
    local wantPiranha = wantAnchor or (targetsCfg["Piranha"] == true)
    local wantTerror = wantAnchor or (targetsCfg["Terror Shark"] == true)
    local wantShark = (targetsCfg["Shark"] == true)
    local wantShip = (targetsCfg["Ghost Ship / Shipwreck"] == true)
    local wantSeaBeast = (targetsCfg["Sea Beast"] == true)

    -- [S3] Auto craft Monster Magnet (recipe key: "SharkAnchor") khi chua co Shark Anchor
    if wantAnchor and (now - (runtime.lastSharkAnchorCraftTry or 0) >= 12) then
        runtime.lastSharkAnchorCraftTry = now
        if not features.hasInventoryItem("Shark Anchor") and not features.hasInventoryItem("Monster Magnet") then
            task.spawn(function()
                local canCraft = features.checkCraftRecipe("SharkAnchor")
                if canCraft then
                    features.craftRecipeKey("SharkAnchor", 1, false)
                end
            end)
        end
    end

    local bestTarget, bestPart, bestKind, bestPrio, bestDist = nil, nil, nil, 99, math.huge
    local function consider(model, part, kind, prio)
        if not model or not part then return end
        local d = (myHRP.Position - part.Position).Magnitude
        if d > 2200 then return end
        if prio < bestPrio or (prio == bestPrio and d < bestDist) then
            bestTarget, bestPart, bestKind, bestPrio, bestDist = model, part, kind, prio, d
        end
    end

    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            if e:IsA("Model") then
                local eHum = e:FindFirstChildOfClass("Humanoid")
                local ePart = e:FindFirstChild("HumanoidRootPart") or resolvePart(e)
                if ePart and eHum and eHum.Health > 0 then
                    local n = e.Name
                    if n:find("Terror Shark", 1, true) then
                        local isAnchored = (e:GetAttribute("Anchored") == true) or n:lower():find("anchor", 1, true) or (eHum.MaxHealth >= 195000)
                        if isAnchored and wantAnchoredTS then
                            consider(e, ePart, "Anchored Terror Shark", 1)
                        elseif wantTerror then
                            consider(e, ePart, "Terror Shark", 3)
                        end
                    elseif wantPiranha and n:find("Piranha", 1, true) then
                        consider(e, ePart, "Piranha", 2)
                    elseif wantShark and n:find("Shark", 1, true) and not n:find("Terror", 1, true) then
                        consider(e, ePart, "Shark", 4)
                    elseif wantShip and (n:find("Ghost Ship", 1, true) or n:find("Ship", 1, true) or n:find("PirateBrigade", 1, true) or n:find("PirateGrandBrigade", 1, true)) then
                        consider(e, ePart, "Ghost Ship", 5)
                    end
                end
            end
        end
    end

    if wantShip then
        local seFolder = workspace:FindFirstChild("SeaEvents")
        if seFolder then
            for _, se in ipairs(seFolder:GetChildren()) do
                if se:IsA("Model") then
                    local low = se.Name:lower()
                    if low:find("ship", 1, true) or low:find("brigade", 1, true) then
                        local hp = se:FindFirstChild("Health")
                        local hum = se:FindFirstChildOfClass("Humanoid")
                        local alive = (hp and hp:IsA("ValueBase") and (tonumber(hp.Value) or 0) > 0)
                            or (hum and hum.Health > 0)
                        if alive then
                            consider(se, resolvePart(se), "Ghost Ship", 5)
                        end
                    end
                end
            end
        end
    end

    if wantSeaBeast then
        local sbFolder = workspace:FindFirstChild("SeaBeasts")
        if sbFolder then
            for _, sb in ipairs(sbFolder:GetChildren()) do
                if sb:IsA("Model") then
                    local hp = sb:FindFirstChild("Health")
                    local hum = sb:FindFirstChildOfClass("Humanoid")
                    local alive = (hp and hp:IsA("ValueBase") and (tonumber(hp.Value) or 0) > 0)
                        or (hum and hum.Health > 0)
                    if alive then
                        consider(sb, sb:FindFirstChild("HumanoidRootPart") or sb:FindFirstChild("RootPart") or resolvePart(sb), "Sea Beast", 6)
                    end
                end
            end
        end
    end

    local hum = getHum()
    if bestTarget and bestPart then
        runtime.seaEventTargetActive = true
        if runtime.seaEventBoatDriving then
            releaseBoat()
            runtime.seaEventBoatDriving = false
        end
        if hum and hum.Sit then
            pcall(function() hum.Sit = false end)
        end
        local safeY = math.clamp(tonumber(cfg.seaEventSafeHeight) or 72, 40, 150)
        if bestKind == "Sea Beast" or bestKind == "Ghost Ship" then
            if bestDist <= 220 then
                features.castRangedSkillsOn(bestPart)
            end
            return nil, bestPart.Position + Vector3.new(0, safeY, 0), string.format("Sea Event | %s (%dm)", bestKind, math.floor(bestDist))
        end
        return bestTarget, nil, string.format("Sea Event | %s (%dm)", bestKind, math.floor(bestDist))
    end

    runtime.seaEventTargetActive = false

    -- Khong co quai Sea Event -> quay ve thuyen va/hoac lai ra Danger Zone
    local boat, seat = findOwnedBoat()
    if boat and seat and hum then
        if hum.SeatPart ~= seat then
            if runtime.seaEventBoatDriving then
                releaseBoat()
                runtime.seaEventBoatDriving = false
            end
            if cfg.seaEventAutoReturnSeat then
                local dSeat = (myHRP.Position - seat.Position).Magnitude
                if dSeat <= 10 then
                    pcall(function() seat:Sit(hum) end)
                end
                return nil, seat.Position + Vector3.new(0, 2.5, 0), string.format("Sea Event | Quay ve ghe thuyen (%dm)", math.floor(dSeat))
            end
        elseif cfg.seaEventAutoSail then
            local zoneDest = features.SEA_ZONE_POS[cfg.seaEventZone] or features.SEA_ZONE_POS["Zone 6"]
            local diffXZ = Vector3.new(zoneDest.X - seat.Position.X, 0, zoneDest.Z - seat.Position.Z)
            local distXZ = diffXZ.Magnitude
            if distXZ > 180 then
                if runtime.currentBoat ~= boat then
                    releaseBoat()
                    runtime.currentBoat = boat
                    runtime.boatSeat = seat
                    for _, v in ipairs(boat:GetDescendants()) do
                        if v:IsA("BasePart") then table.insert(runtime.boatParts, v) end
                    end
                end
                runtime.seaEventBoatDriving = true
                setBoatShipControllerPaused(boat, true)
                ensureBoatPhysics(seat, true)
                setBoatNoClip(runtime.boatParts, true, seat)
                local savedM = runtime.boatOrigMovers[seat]
                local seaY = (savedM and savedM.seaY) or getBoatSeaY(seat, seat:FindFirstChildOfClass("BodyPosition"))
                local dir = diffXZ.Unit
                local yaw = math.atan2(-dir.X, -dir.Z)
                driveBoatPhysics(seat, dir * math.clamp(cfg.flyBoatSpeed or 250, 120, 400), seaY + 18, CFrame.Angles(0, yaw, 0))
                return nil, nil, string.format("Sea Event | Dang lai ra %s (%dm)", tostring(cfg.seaEventZone), math.floor(distXZ))
            elseif runtime.seaEventBoatDriving then
                driveBoatPhysics(seat, Vector3.zero, seat.Position.Y, CFrame.Angles(0, runtime.boatHoldYaw or 0, 0))
            end
        end
    end

    return nil, nil, wantAnchor and "Shark Anchor | Cho Anchored Terror Shark..." or "Sea Event | Cho quai bien spawn..."
end

-- [R1] Auto Complete Trial Race V4 (7 Toc - Dung toa do phong Trial tu Workspace._WorldOrigin.Locations)
features.TRIAL_ROOMS = {
    Human  = Vector3.new(10052, 10098, 41),    -- Trial of Strength
    Mink   = Vector3.new(3333, 11000, 16000),  -- Trial of Speed
    Shark  = Vector3.new(24984, 180, 12502),   -- Trial of Water
    Angel  = Vector3.new(12000, 17000, 5555),  -- Trial of the King
    Ghoul  = Vector3.new(-12000, 10098, 0),    -- Trial of Carnage
    Cyborg = Vector3.new(-20011, 10009, -26),  -- Trial of the Machine
    Draco  = Vector3.new(-40053, 10098, 23341),-- Trial of Flames
}

function features.resolveCurrentRace()
    local mode = tostring(cfg.trialV4RaceMode or "Auto Theo Toc Hien Tai")
    if mode ~= "Auto Theo Toc Hien Tai" and features.TRIAL_ROOMS[mode] then
        return mode
    end
    local data = player:FindFirstChild("Data")
    local raceVal = data and data:FindFirstChild("Race")
    local r = raceVal and tostring(raceVal.Value or "") or ""
    if r == "Fishman" then return "Shark" end
    if r == "Skypiea" then return "Angel" end
    if features.TRIAL_ROOMS[r] then return r end
    return "Human"
end

function features.scanTrialV4(myHRP)
    local activeRace, activeCenter = nil, nil
    local preferred = features.resolveCurrentRace()
    if features.TRIAL_ROOMS[preferred] and (myHRP.Position - features.TRIAL_ROOMS[preferred]).Magnitude <= 2800 then
        activeRace, activeCenter = preferred, features.TRIAL_ROOMS[preferred]
    else
        for rName, rPos in pairs(features.TRIAL_ROOMS) do
            if (myHRP.Position - rPos).Magnitude <= 2800 then
                activeRace, activeCenter = rName, rPos
                break
            end
        end
    end
    if not activeRace then return nil, nil, nil end

    -- Human & Ghoul: diet toan bo quai trong phong Trial
    if activeRace == "Human" or activeRace == "Ghoul" then
        local enemies = workspace:FindFirstChild("Enemies")
        local bestMob, bestDist = nil, math.huge
        if enemies then
            for _, e in ipairs(enemies:GetChildren()) do
                if e:IsA("Model") then
                    local eHum = e:FindFirstChildOfClass("Humanoid")
                    local eHRP = e:FindFirstChild("HumanoidRootPart")
                    if eHum and eHum.Health > 0 and eHRP then
                        local d = (myHRP.Position - eHRP.Position).Magnitude
                        if d <= 2000 and d < bestDist then bestDist = d; bestMob = e end
                    end
                end
            end
        end
        if bestMob then return bestMob, nil, "Trial V4 (" .. activeRace .. ") | Diet " .. bestMob.Name end
        return nil, activeCenter + Vector3.new(0, 25, 0), "Trial V4 (" .. activeRace .. ") | Cho quai spawn..."
    end

    -- Shark: danh Sea Beast trong Trial of Water
    if activeRace == "Shark" then
        local sbFolder = workspace:FindFirstChild("SeaBeasts")
        if sbFolder then
            for _, sb in ipairs(sbFolder:GetChildren()) do
                local p = sb:FindFirstChild("HumanoidRootPart") or sb:FindFirstChild("RootPart") or resolvePart(sb)
                if p and (p.Position - activeCenter).Magnitude <= 2600 then
                    features.castRangedSkillsOn(p)
                    return nil, p.Position + Vector3.new(0, 68, 0), "Trial V4 (Shark) | Danh Sea Beast"
                end
            end
        end
        return nil, activeCenter + Vector3.new(0, 55, 0), "Trial V4 (Shark) | Cho Sea Beast..."
    end

    -- Cyborg: bay cao an toan ne toan bo bom
    if activeRace == "Cyborg" then
        return nil, activeCenter + Vector3.new(0, 130, 0), "Trial V4 (Cyborg) | Bay cao ne bom an toan"
    end

    -- Mink / Angel / Draco: tim FinishPoint / Goal / Lantern / Cloud dich (cache 3.0s khi dang bay toi dich)
    local now = os.clock()
    if runtime.cachedTrialGoalRace == activeRace and runtime.cachedTrialGoalPos
        and (now - (runtime.lastTrialGoalScanAt or 0)) < 3.0
        and (myHRP.Position - runtime.cachedTrialGoalPos).Magnitude > 12 then
        return nil, runtime.cachedTrialGoalPos + Vector3.new(0, 3, 0), "Trial V4 (" .. activeRace .. ") | Bay ve dich!"
    end
    local bestGoalPos = nil
    local bestGoalY = -math.huge
    local map = workspace:FindFirstChild("Map")
    if map then
        for _, ch in ipairs(map:GetChildren()) do
            local p = resolvePart(ch)
            if p and (p.Position - activeCenter).Magnitude <= 2800 then
                for _, d in ipairs(ch:GetDescendants()) do
                    if d:IsA("BasePart") then
                        local low = d.Name:lower()
                        if low == "finishpoint" or low:find("finish", 1, true) or low:find("goal", 1, true) or low:find("king", 1, true) or low:find("lantern", 1, true) then
                            if d.Position.Y > bestGoalY then
                                bestGoalY = d.Position.Y
                                bestGoalPos = d.Position
                            end
                        end
                    end
                end
            end
        end
    end
    runtime.cachedTrialGoalRace = activeRace
    runtime.cachedTrialGoalPos = bestGoalPos
    runtime.lastTrialGoalScanAt = now
    if bestGoalPos then
        return nil, bestGoalPos + Vector3.new(0, 3, 0), "Trial V4 (" .. activeRace .. ") | Bay ve dich!"
    end
    return nil, activeCenter + Vector3.new(0, 35, 0), "Trial V4 (" .. activeRace .. ") | Dang trong phong Trial"
end

-- [R3] Dragon Dojo, Dragon Talon V2 & Draco Upgrade
function features.scanDracoDojo(myHRP)
    local now = os.clock()
    if (cfg.autoDojoTrainerEnabled or cfg.autoDragonTalonV2Enabled) and (now - (runtime.lastDojoTry or 0) >= 6) then
        local dojoPos = Vector3.new(5704, 1205, 937)
        if (myHRP.Position - dojoPos).Magnitude > 35 then
            return nil, dojoPos, "Dragon Dojo | Bay toi Dojo Trainer (Hydra)"
        end
        runtime.lastDojoTry = now
        task.spawn(function()
            local dqRF = features.getNetWrapper("RF", "InteractDragonQuest")
            if dqRF then
                pcall(function() dqRF:InvokeServer({ NPC = "Dojo Trainer", Command = "RequestQuest" }) end)
                pcall(function() dqRF:InvokeServer({ NPC = "Dojo Trainer", Command = "ClaimQuest" }) end)
                if cfg.autoDragonTalonV2Enabled then
                    pcall(function() dqRF:InvokeServer({ NPC = "Dragon Talon Sage", Command = "Upgrade" }) end)
                end
            end
        end)
        return nil, dojoPos, "Dragon Dojo | Da kiem tra / tra Quest Dojo"
    end

    if cfg.autoDracoUpgradeEnabled and (now - (runtime.lastDracoTry or 0) >= 6) then
        runtime.lastDracoTry = now
        task.spawn(function()
            local commF = getCommF()
            if commF then
                local branch = tostring(cfg.dracoGearBranch or "Alpha")
                pcall(function() commF:InvokeServer("TempleClock", "SpendPoint") end)
                for _, gSlot in ipairs({ "Gear2", "Gear3", "Gear4" }) do
                    pcall(function() commF:InvokeServer("TempleClock", "SpendPoint", gSlot, branch) end)
                end
            end
        end)
        return nil, nil, "Draco Race | Dang kiem tra nang Gear (" .. tostring(cfg.dracoGearBranch) .. ")"
    end
    return nil, nil, nil
end

-- [W4] Remote Weapon Star Upgrade & Remote Scroll Enchant (RF/EnchantInvoke tren Tool instance)
features.ENCHANT_SCROLL_LIST = {
    "Common Scroll",
    "Rare Scroll",
    "Legendary Scroll",
    "Mythical Scroll",
    "Curse of the Reaper",
}

function features.getUpgradeableWeapons()
    local seen = {}
    local list = {}
    local function pushTool(t)
        if t and t:IsA("Tool") and (t.ToolTip == "Sword" or t.ToolTip == "Gun") and not seen[t.Name] then
            seen[t.Name] = true
            table.insert(list, t.Name)
        end
    end
    local c = getChar()
    if c then for _, t in ipairs(c:GetChildren()) do pushTool(t) end end
    local bp = player:FindFirstChild("Backpack")
    if bp then for _, t in ipairs(bp:GetChildren()) do pushTool(t) end end
    table.sort(list)
    if #list == 0 then table.insert(list, "(Chua co Sword/Gun trong Balo)") end
    return list
end

function features.findWeaponTool(weaponName)
    if type(weaponName) ~= "string" or weaponName == "" or weaponName:sub(1, 1) == "(" then return nil end
    local function scan()
        local c = getChar()
        if c then
            local t = c:FindFirstChild(weaponName)
            if t and t:IsA("Tool") then return t end
        end
        local bp = player:FindFirstChild("Backpack")
        if bp then
            local t = bp:FindFirstChild(weaponName)
            if t and t:IsA("Tool") then return t end
        end
        return nil
    end
    local found = scan()
    if found then return found end
    local commF = getCommF()
    if commF then
        pcall(function() commF:InvokeServer("LoadItem", weaponName) end)
        task.wait(0.25)
    end
    return scan()
end

function features.upgradeSelectedWeapon()
    local wName = tostring(cfg.selectedEnchantWeapon or "")
    local tool = features.findWeaponTool(wName)
    if not tool then
        notify("Dap Sao Vu Khi", "Hay chon 1 Sword/Gun dang co trong Balo!", nil, 3)
        return false
    end
    local useNew = true
    pcall(function()
        local flags = require(ReplicatedStorage.Modules.Flags)
        useNew = (flags and flags.ENCHANT_USES_NEW_SERVICE == true)
    end)
    local ok, res = pcall(function()
        if useNew then
            local rf = features.getNetWrapper("RF", "EnchantInvoke")
            return rf and rf:InvokeServer("Upgrade", tool)
        else
            local commF = getCommF()
            return commF and commF:InvokeServer("UpgradeItem", "Upgrade", tool)
        end
    end)
    if ok and res then
        notify("Dap Sao Vu Khi", "Da nang cap sao cho: " .. tool.Name .. "!", nil, 3.5)
        return true
    end
    notify("Dap Sao Vu Khi", "Khong nang duoc " .. tool.Name .. " (thieu nguyen lieu hoac da Max sao).", nil, 3.5)
    return false
end

function features.enchantSelectedWeapon()
    local wName = tostring(cfg.selectedEnchantWeapon or "")
    local scrollName = tostring(cfg.selectedEnchantScroll or "Legendary Scroll")
    local tool = features.findWeaponTool(wName)
    if not tool then
        notify("Phu Phep Scroll", "Hay chon 1 Sword/Gun dang co trong Balo!", nil, 3)
        return false
    end
    local useNew = true
    pcall(function()
        local flags = require(ReplicatedStorage.Modules.Flags)
        useNew = (flags and flags.ENCHANT_USES_NEW_SERVICE == true)
    end)
    local rf = useNew and features.getNetWrapper("RF", "EnchantInvoke") or nil
    local commF = getCommF()
    local okChk, chk = pcall(function()
        if useNew and rf then return rf:InvokeServer("Check", tool, nil) end
        return commF and commF:InvokeServer("EnchantItem", "Check", tool, nil)
    end)
    if not okChk or not chk then
        notify("Phu Phep Scroll", "Khong kiem tra duoc vu khi (can dap it nhat 1 sao truoc khi ep Scroll).", nil, 3.5)
        return false
    end
    local ok, res = pcall(function()
        if useNew and rf then return rf:InvokeServer("Enchant", tool, scrollName) end
        return commF and commF:InvokeServer("EnchantItem", "Enchant", tool, scrollName)
    end)
    if ok and type(res) == "table" then
        local mods = {}
        if type(res.Modifiers) == "table" then
            for _, m in pairs(res.Modifiers) do
                if type(m) == "table" and m.Name then
                    local tag = m.Blessing and " [BLESSING]" or (m.Curse and " [CURSE]" or (m.Unique and " [UNIQUE]" or ""))
                    table.insert(mods, tostring(m.Name) .. tag)
                end
            end
        end
        local msg = (#mods > 0) and table.concat(mods, ", ") or "Da ep xong!"
        notify("Phu Phep Thanh Cong!", tool.Name .. " (" .. scrollName .. "): " .. msg, nil, 5)
        if uiRefs and uiRefs.enchantStatusPara and not (Window and Window.Minimized) then
            pcall(function() uiRefs.enchantStatusPara:SetDesc(tool.Name .. ": " .. msg) end)
        end
        return true
    end
    notify("Phu Phep Scroll", "Khong ep duoc " .. scrollName .. " (het scroll hoac chua du sao).", nil, 3.5)
    return false
end

-- [W5] Fighting Styles & Auto Chain -> Godhuman
features.FIGHTING_STYLE_LIST = {
    "Dark Step",
    "Electro",
    "Water Kung Fu",
    "Dragon Breath",
    "Superhuman",
    "Death Step",
    "Sharkman Karate",
    "Electric Claw",
    "Dragon Talon",
    "Godhuman",
    "Sanguine Art",
}

features.GODHUMAN_CHAIN = {
    "Dark Step",
    "Electro",
    "Water Kung Fu",
    "Dragon Breath",
    "Superhuman",
    "Death Step",
    "Sharkman Karate",
    "Electric Claw",
    "Dragon Talon",
    "Godhuman",
}

features.FIGHTING_STYLE_REMOTES = {
    ["Dark Step"]       = { "BuyBlackLeg" },
    ["Electro"]         = { "BuyElectro" },
    ["Water Kung Fu"]   = { "BuyFishmanKarate" },
    ["Dragon Breath"]   = { "BlackbeardReward", "DragonClaw", "2" },
    ["Superhuman"]      = { "BuySuperhuman" },
    ["Death Step"]      = { "BuyDeathStep" },
    ["Sharkman Karate"] = { "BuySharkmanKarate" },
    ["Electric Claw"]   = { "BuyElectricClaw" },
    ["Dragon Talon"]    = { "BuyDragonTalon" },
    ["Godhuman"]        = { "BuyGodhuman" },
    ["Sanguine Art"]    = { "BuySanguineArt" },
}

function features.buyFightingStyle(styleName, silent)
    local args = features.FIGHTING_STYLE_REMOTES[styleName]
    local commF = getCommF()
    if not args or not commF then return false end
    local ok, res = pcall(function()
        return commF:InvokeServer(table.unpack(args))
    end)
    if not silent then
        notify("Vo Thuat", "Da gui lenh mua/doi: " .. tostring(styleName) .. (res ~= nil and (" [" .. tostring(res) .. "]") or ""), nil, 3)
    end
    return ok and res ~= nil
end

function features.stepFightingStyleChain()
    if not cfg.autoChainGodhumanEnabled then return end
    local now = os.clock()
    if now - (runtime.lastStyleChainTry or 0) < 5 then return end
    runtime.lastStyleChainTry = now

    local curMelee = nil
    for _, root in ipairs({ getChar(), player:FindFirstChild("Backpack") }) do
        if root then
            for _, t in ipairs(root:GetChildren()) do
                if t:IsA("Tool") and t.ToolTip == "Melee" then
                    curMelee = t
                    break
                end
            end
        end
        if curMelee then break end
    end
    if not curMelee then return end
    local lvl = curMelee:FindFirstChild("Level")
    local mas = (lvl and lvl:IsA("ValueBase")) and (tonumber(lvl.Value) or 0) or 0
    if mas < 400 then return end

    local curIdx = table.find(features.GODHUMAN_CHAIN, curMelee.Name)
    if curIdx and curIdx < #features.GODHUMAN_CHAIN then
        local nextStyle = features.GODHUMAN_CHAIN[curIdx + 1]
        task.spawn(function()
            features.buyFightingStyle(nextStyle, false)
        end)
    end
end

-- [W6] Legendary Swords (TTK Dealer + Boss Swords) & [U3] Haki Colors
features.BOSS_SWORD_LIST = {
    "Hallow Scythe",
    "Spikey Trident",
    "Rengoku",
    "Buddy Sword",
    "Cavender",
    "Twin Hooks",
    "Dark Dagger",
}

features.BOSS_SWORD_MAP = {
    ["Hallow Scythe"]  = { boss = "soul reaper", special = "SoulReaper" },
    ["Spikey Trident"] = { boss = "cake prince", altBoss = "dough king" },
    ["Rengoku"]        = { boss = "awakened ice admiral" },
    ["Buddy Sword"]    = { boss = "cake queen" },
    ["Cavender"]       = { boss = "beautiful pirate" },
    ["Twin Hooks"]     = { boss = "captain elephant" },
    ["Dark Dagger"]    = { boss = "rip_indra", special = "Indra" },
}

function features.checkLegendarySwordDealer(silent)
    local commF = getCommF()
    if not commF then return end
    task.spawn(function()
        local boughtAny = false
        for _, slot in ipairs({ "1", "2", "3" }) do
            local ok, res = pcall(function() return commF:InvokeServer("LegendarySwordDealer", slot) end)
            if ok and type(res) == "string" and (res:lower():find("bought") or res:lower():find("shisui") or res:lower():find("wando") or res:lower():find("saddi")) then
                boughtAny = true
                notify("Legendary Sword Dealer", "Phan hoi: " .. res, nil, 5)
                if cfg.webhookEnabled and cfg.webhookEvents["Legendary Sword / Haki Dealer"] then
                    features.sendWebhook("Legendary Sword Dealer!", res, 15105570, "lsd_" .. res, 300)
                end
            end
        end
        if cfg.autoAssembleTTK then
            pcall(function() commF:InvokeServer("MysteriousMan", "1") end)
            pcall(function() commF:InvokeServer("MysteriousMan", "2") end)
        end
        if not silent and not boughtAny then
            notify("Legendary Sword Dealer", "Da kiem tra Dealer (chua spawn hoac da mua kiem nay).", nil, 3)
        end
    end)
end

function features.scanBossSword(myHRP)
    local sword = tostring(cfg.selectedBossSword or "Hallow Scythe")
    if features.hasInventoryItem(sword) then
        cfg.autoBossSwordEnabled = false
        if uiRefs.autoBossSwordToggle then
            local prev = uiRefs.syncing
            uiRefs.syncing = true
            uiRefs.autoBossSwordToggle:Set(false)
            uiRefs.syncing = prev
        end
        notify("San Kiem Boss", "Ban da co " .. sword .. "! Tu dong dung san.", nil, 5)
        return nil, nil, nil
    end
    local info = features.BOSS_SWORD_MAP[sword]
    if not info then return nil, nil, nil end
    if info.special == "SoulReaper" then
        return features.scanSoulReaper(myHRP)
    elseif info.special == "Indra" then
        return features.scanIndra(myHRP)
    end
    local boss = features.findNamedBoss(info.boss) or (info.altBoss and features.findNamedBoss(info.altBoss))
    if boss then
        return boss, nil, "San " .. sword .. " | Danh " .. boss.Name
    end
    return nil, nil, "San " .. sword .. " | Dang cho Boss spawn..."
end

function features.checkHakiColorDealer(silent)
    local commF = getCommF()
    if not commF then return end
    task.spawn(function()
        local ok1, r1 = pcall(function() return commF:InvokeServer("ColorsDealer", "1") end)
        local ok2, r2 = pcall(function() return commF:InvokeServer("ColorsDealer", "2") end)
        local msg = tostring(r2 or r1 or "")
        if ok2 and type(r2) == "string" and (r2:lower():find("bought") or r2:lower():find("winter") or r2:lower():find("pure red") or r2:lower():find("snow white")) then
            notify("Haki Color Dealer", "Da mua mau Haki: " .. r2, nil, 5)
            if cfg.webhookEnabled and cfg.webhookEvents["Legendary Sword / Haki Dealer"] then
                features.sendWebhook("Legendary Haki Color!", r2, 10181046, "haki_" .. r2, 300)
            end
        elseif not silent then
            notify("Haki Color Dealer", msg ~= "" and ("Barista: " .. msg) or "Da kiem tra Barista Cousin.", nil, 3)
        end
    end)
end

-- [U3] Auto Fishing (Remote 100% khop FishingClient/CatchingMinigame + Fallback Minigame + Luon lay Ruong)
function features.getFishingRemotes()
    local fr = ReplicatedStorage:FindFirstChild("FishReplicated")
    if not (runtime.fishRemoteFunc and runtime.fishRemoteFunc.Parent) then
        runtime.fishRemoteFunc = fr and fr:FindFirstChild("FishingRequest") or nil
    end
    if not (runtime.fishRemoteEvent and runtime.fishRemoteEvent.Parent) then
        local rawNet = features.getNetRemote("RE/FishingRemote")
        local rawFr = fr and fr:FindFirstChild("FishingRemote")
        if rawNet and rawNet:IsA("RemoteEvent") then
            runtime.fishRemoteEvent = rawNet
        elseif rawFr and rawFr:IsA("RemoteEvent") then
            runtime.fishRemoteEvent = rawFr
        else
            runtime.fishRemoteEvent = nil
        end
    end
    return runtime.fishRemoteFunc, runtime.fishRemoteEvent
end

function features.updateFishStatus(text)
    if text then
        runtime.fishStatusText = text
    end
    if not uiRefs or not uiRefs.fishStatusPara or (Window and Window.Minimized) then return end
    local full = string.format("%s | Da cau: %d | Ruong: %d", tostring(runtime.fishStatusText or "Dang nghi"), runtime.fishCaughtCount or 0, runtime.fishChestCount or 0)
    if full ~= runtime.lastFishStatusText then
        runtime.lastFishStatusText = full
        pcall(function() uiRefs.fishStatusPara:SetDesc(full) end)
    end
end

function features.findFishWaterPos(c, hrp, rod)
    if runtime.cachedFishWaterFn == nil then
        local ok, fn = pcall(function()
            return require(ReplicatedStorage.Util.GetWaterHeightAtLocation)
        end)
        runtime.cachedFishWaterFn = (ok and type(fn) == "function") and fn or false
    end
    if runtime.cachedFishPosMod == nil then
        local ok, mod = pcall(function()
            return require(ReplicatedStorage.FishReplicated.FishingPosition)
        end)
        runtime.cachedFishPosMod = (ok and type(mod) == "table") and mod or false
    end
    local waterY = runtime.cachedFishWaterFn and runtime.cachedFishWaterFn(hrp.Position) or -4
    local maxLaunch = math.min(tonumber(rod and rod:GetAttribute("MaxLaunchDistance")) or 32.5, 32.5)
    local head = c:FindFirstChild("Head") or hrp
    local ignoreList = { c, workspace:FindFirstChild("Characters"), workspace:FindFirstChild("Enemies") }

    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local cleaned = {}
    for _, inst in ipairs(ignoreList) do
        if inst then table.insert(cleaned, inst) end
    end
    rp.FilterDescendantsInstances = cleaned

    local baseLook = hrp.CFrame.LookVector
    local flatBase = Vector3.new(baseLook.X, 0, baseLook.Z)
    if flatBase.Magnitude < 0.01 then flatBase = Vector3.new(0, 0, -1) end
    flatBase = flatBase.Unit

    local angles = { 0, 35, -35, 70, -70, 120, -120, 180 }
    local scales = { 0.78, 0.55, 0.92 }
    local foundPos = nil

    for _, deg in ipairs(angles) do
        local dir = (CFrame.Angles(0, math.rad(deg), 0) * flatBase)
        for _, sc in ipairs(scales) do
            local launchVec = dir * (maxLaunch * sc)
            local fwdHit = workspace:Raycast(head.Position, launchVec, rp)
            local endPt = fwdHit and fwdHit.Position or (head.Position + launchVec)
            local downHit = workspace:Raycast(endPt + Vector3.new(0, 4, 0), Vector3.new(0, -500, 0), rp)
            local hitPart = downHit and downHit.Instance or nil
            local hitY = downHit and downHit.Position.Y or (waterY - 10)
            local isWater = (hitPart ~= nil and CollectionService:HasTag(hitPart, "WaterBody")) or (hitY <= waterY)
            if isWater and (downHit or hitY < waterY) then
                foundPos = Vector3.new(endPt.X, math.max(hitY, waterY), endPt.Z)
                break
            end
        end
        if foundPos then break end
    end

    if not foundPos then return nil, nil, nil end

    -- Ho tro cau tren thuyen (dung FishingPosition giong FishingClient goc)
    local boatModel, boatLocalPos = nil, nil
    local fp = runtime.cachedFishPosMod
    if fp then
        local hum = getHum(c)
        local seatPart = hum and hum.SeatPart or nil
        if not seatPart and type(fp.getBoatFloor) == "function" then
            local okF, bf = pcall(fp.getBoatFloor, hrp.CFrame)
            if okF then seatPart = bf end
        end
        if seatPart and type(fp.getBoatFromDescendant) == "function" then
            local okB, bm = pcall(fp.getBoatFromDescendant, seatPart)
            if okB and bm then
                boatModel = bm
                pcall(function()
                    boatLocalPos = bm:GetPivot():PointToObjectSpace(foundPos)
                end)
            end
        end
    end
    return foundPos, boatModel, boatLocalPos
end

function features.getFishingState()
    if runtime.cachedFishComp == false then return nil, nil end
    if not runtime.cachedFishComp then
        local ok, comp = pcall(function()
            local fr = ReplicatedStorage:FindFirstChild("FishReplicated")
            local fc = fr and fr:FindFirstChild("FishingClient")
            local cMod = fc and fc:FindFirstChild("Components")
            return cMod and require(cMod) or nil
        end)
        runtime.cachedFishComp = (ok and comp) or false
    end
    local comp = runtime.cachedFishComp
    if not comp then return nil, nil end
    local fState = comp.state or (getmetatable(comp) and getmetatable(comp).__index and getmetatable(comp).__index.state)
    local fCtrl = fState and fState.Controller
    return fState, fCtrl
end

function features.handleRemoteFishBite(fishData)
    if not cfg.autoFishingEnabled or runtime.fishCatchBusy then return end
    local mode = tostring(cfg.autoFishMode or "Remote (Nhanh + Tu Nhat Ruong)")
    if not mode:find("Remote", 1, true) then return end

    local rf = features.getFishingRemotes()
    if not rf then return end

    runtime.fishCatchBusy = true
    runtime.fishWaitingBite = false
    local hasTreasure = (type(fishData) == "table") and (fishData.TreasureData ~= nil)
    local isBoss = (type(fishData) == "table") and (fishData.BossBattle == true)
    local fishName = (type(fishData) == "table" and fishData.Name) and tostring(fishData.Name) or "Ca"

    features.updateFishStatus(hasTreasure and ("Can cau CO RUONG! (" .. fishName .. ")") or ("Dang keo: " .. fishName))

    task.spawn(function()
        -- 1. Phan hoi giat can ngay trong Fast Bite window
        pcall(function() rf:InvokeServer("Catching", true, { fastBite = true }) end)

        -- 2. Xu ly BossBattle (neu cau trung ca boss / su kien)
        if isBoss then
            task.wait(0.25)
            pcall(function() rf:InvokeServer("ProceedBossBattle") end)
            task.wait(0.2)
            pcall(function() rf:InvokeServer("ProceedBossBattle") end)
        end

        -- 3. Gui ket qua bat ca = 100%, neu co Ruong & bat Uu tien Ruong thi gui treasureProgress = 1 (khong bao gio bo sot!)
        local treasureProg = (cfg.autoFishGrabTreasure and hasTreasure) and 1 or 0
        task.wait(hasTreasure and 0.4 or 0.18)

        local okCatch, catchRes = pcall(function()
            return rf:InvokeServer("Catch", 1, treasureProg, 1)
        end)

        -- 4. Don dep phao/ca de quang lai ngay
        pcall(function() rf:InvokeServer("RemoveBobberFish") end)
        pcall(function() rf:InvokeServer("ReeledIn") end)

        if okCatch and catchRes then
            runtime.fishCaughtCount = (runtime.fishCaughtCount or 0) + 1
            if treasureProg == 1 then
                runtime.fishChestCount = (runtime.fishChestCount or 0) + 1
            end
            features.updateFishStatus(treasureProg == 1 and ("Da cau: " .. fishName .. " + RUONG!") or ("Da cau: " .. fishName))
        else
            features.updateFishStatus("Bi hut / Server tu choi (" .. tostring(fishName) .. "), thu lai...")
        end

        runtime.fishCatchBusy = false
        runtime.lastFishActionAt = os.clock()
    end)
end

function features.syncFishingConn()
    local isRemoteMode = tostring(cfg.autoFishMode or "Remote (Nhanh + Tu Nhat Ruong)"):find("Remote", 1, true) ~= nil

    -- 1. Remote mode listener (dung Instance RE/FishingRemote that de OnClientEvent luon chay va Disconnect sach)
    if cfg.autoFishingEnabled and isRemoteMode then
        if not runtime.fishingRemoteConn then
            local _, re = features.getFishingRemotes()
            if re and typeof(re) == "Instance" and re:IsA("RemoteEvent") then
                runtime.fishingRemoteConn = re.OnClientEvent:Connect(function(targetPlr, eventName, payload)
                    if not state.alive or not cfg.autoFishingEnabled then return end
                    if targetPlr ~= player then return end
                    if eventName == "SpawnFishOnBob" then
                        features.handleRemoteFishBite(payload)
                    elseif eventName == "ResetBiting" then
                        runtime.fishWaitingBite = false
                    elseif eventName == "ReeledIn" then
                        runtime.fishWaitingBite = false
                    end
                end)
            end
        end
        if runtime.fishingConn then
            pcall(function() runtime.fishingConn:Disconnect() end)
            runtime.fishingConn = nil
        end
        features.updateFishStatus("Dang cho quang can (Remote)...")
    -- 2. Minigame fallback listener (chi connect khi bat Auto Fishing + chon Minigame)
    elseif cfg.autoFishingEnabled and not isRemoteMode then
        if runtime.fishingRemoteConn then
            pcall(function() runtime.fishingRemoteConn:Disconnect() end)
            runtime.fishingRemoteConn = nil
        end
        if not runtime.fishingConn then
            runtime.fishingConn = RunService.Heartbeat:Connect(function()
                if not state.alive or not cfg.autoFishingEnabled then return end
                local fState = features.getFishingState()
                if fState and fState.playing then
                    local goal = fState.fishPos or 0.5
                    if cfg.autoFishGrabTreasure and fState.treasurePos and (fState.treasureProgress or 0) < 1 then
                        goal = math.clamp(fState.treasurePos + 0.02, 0.05, 0.95)
                        fState.treasureProgress = math.max(fState.treasureProgress or 0, 0.98)
                    end
                    fState.playerPos = goal
                    fState.velocity = 0
                end
            end)
        end
        features.updateFishStatus("Dang chay che do Minigame...")
    -- 3. Tat sach 100% khi Auto Fishing OFF (0 connection, 0 CPU)
    else
        if runtime.fishingConn then
            pcall(function() runtime.fishingConn:Disconnect() end)
            runtime.fishingConn = nil
        end
        if runtime.fishingRemoteConn then
            pcall(function() runtime.fishingRemoteConn:Disconnect() end)
            runtime.fishingRemoteConn = nil
        end
        runtime.fishWaitingBite = false
        runtime.fishCatchBusy = false
        runtime.fishCastBusy = false
        runtime.fishNoBaitNotified = false
        features.updateFishStatus("Dang nghi (Chua bat)")
    end
end

function features.stepFishingPoll()
    if not cfg.autoFishingEnabled then return end
    features.syncFishingConn()
    local c = getChar()
    local hum = getHum(c)
    local hrp = getHRP(c)
    if not c or not hum or not hrp or hum.Health <= 0 then return end

    -- 1. Tu cam can cau neu dang trong balo
    local rodTool = nil
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and t:FindFirstChild("FishingRodData") then
            rodTool = t
            break
        end
    end
    if not rodTool then
        local bp = player:FindFirstChild("Backpack")
        if bp then
            for _, t in ipairs(bp:GetChildren()) do
                if t:IsA("Tool") and t:FindFirstChild("FishingRodData") then
                    pcall(function() hum:EquipTool(t) end)
                    rodTool = t
                    break
                end
            end
        end
    end

    -- 2. Kiem tra moi cau (bait)
    local fData = player:FindFirstChild("Data") and player.Data:FindFirstChild("FishingData")
    local bait = fData and fData:GetAttribute("SelectedBait")
    if bait == nil or bait == "None" then
        features.updateFishStatus("Het moi cau (Bait)! Hay chon lai moi cau.")
        if not runtime.fishNoBaitNotified then
            runtime.fishNoBaitNotified = true
            notify("Auto Fishing", "Ban chua chon hoac da het moi cau (SelectedBait = None)!", nil, 4)
        end
        return
    else
        runtime.fishNoBaitNotified = false
    end

    local isRemoteMode = tostring(cfg.autoFishMode or "Remote (Nhanh + Tu Nhat Ruong)"):find("Remote", 1, true) ~= nil
    local fState, fCtrl = features.getFishingState()

    -- 3. Neu bat Tu Bay Toi Diem Cau Ca (ActiveFishingSpots)
    if cfg.autoFishGotoSpot and (not runtime.fishWaitingBite and not runtime.fishCatchBusy) and (not fState or not fState.playing) then
        local spots = workspace:FindFirstChild("ActiveFishingSpots")
        if spots then
            local bestPos, bestDist = nil, math.huge
            for _, sp in ipairs(spots:GetChildren()) do
                local p = getInstancePos(sp)
                if p then
                    local d = (hrp.Position - p).Magnitude
                    if d < bestDist then bestDist = d; bestPos = p end
                end
            end
            if bestPos and bestDist > 40 then
                runtime.extMovePos = bestPos + Vector3.new(0, 12, 0)
                runtime.extStatusLabel = string.format("Auto Fishing | Bay toi diem cau (%dm)", math.floor(bestDist))
                features.updateFishStatus(string.format("Bay toi diem cau (%dm)...", math.floor(bestDist)))
                return
            end
        end
    end

    local now = os.clock()

    -- 4A. Che do Remote (100% khong freeze camera, bat ruong 100%)
    if isRemoteMode then
        if not rodTool then
            features.updateFishStatus("Khong tim thay Can Cau (Fishing Rod)!")
            return
        end
        local rf = features.getFishingRemotes()
        if not rf then
            features.updateFishStatus("Khong tim thay FishingRequest remote!")
            return
        end
        if runtime.fishCatchBusy or runtime.fishCastBusy then return end

        -- Backup: neu fState da bao ca can ma event bi truot thi xu ly ngay
        if fState and fState.isBiting and fState.currentFish then
            features.handleRemoteFishBite(fState.currentFish)
            return
        end

        -- Neu dang cho ca can nhung qua 18s chua thay -> reset va quang lai
        if runtime.fishWaitingBite then
            if (now - (runtime.fishCastAt or 0)) < 18 then
                return
            end
            runtime.fishWaitingBite = false
            task.spawn(function()
                pcall(function() rf:InvokeServer("ReeledIn") end)
            end)
        end

        if (now - (runtime.lastFishActionAt or 0)) < 0.75 then return end

        local waterPos, boatModel, boatLocalPos = features.findFishWaterPos(c, hrp, rodTool)
        if not waterPos then
            features.updateFishStatus("Khong thay mat nuoc quanh day! Hay dung gan nuoc.")
            return
        end

        runtime.fishCastBusy = true
        runtime.lastFishActionAt = now
        task.spawn(function()
            local okRod = true
            if runtime.fishLastRod ~= rodTool then
                okRod = pcall(function() rf:InvokeServer("RodEquipped") end)
                if okRod then runtime.fishLastRod = rodTool end
            end
            pcall(function() rf:InvokeServer("StartCasting") end)
            task.wait(0.24)
            if not state.alive or not cfg.autoFishingEnabled then
                runtime.fishCastBusy = false
                return
            end
            local okCast, bobberId, rejected = pcall(function()
                return rf:InvokeServer("CastLineAtLocation", waterPos, 100, true, boatModel, boatLocalPos)
            end)
            if okCast and bobberId and not rejected then
                runtime.fishWaitingBite = true
                runtime.fishCastAt = os.clock()
                features.updateFishStatus("Da quang can (Remote) | Dang cho ca can...")
            else
                features.updateFishStatus("Quang can bi tu choi, thu lai sau 1s...")
                pcall(function() rf:InvokeServer("ReeledIn") end)
            end
            runtime.fishCastBusy = false
        end)
        return
    end

    -- 4B. Che do Minigame goc (fallback)
    if not fState or not fCtrl or fState.playing then return end
    if fState.isBiting and (now - (runtime.lastFishActionAt or 0) >= 0.35) then
        runtime.lastFishActionAt = now
        task.spawn(function()
            if fState.RemoteFunction then
                pcall(function() fState.RemoteFunction:InvokeServer("Catching", true, { fastBite = true }) end)
            end
            pcall(function()
                fCtrl:Activated()
                task.wait(0.05)
                fCtrl:Deactivated()
            end)
        end)
    elseif rodTool and fCtrl:IsIdle() and not fState.bobber and not fCtrl:IsInCombatOrBusy() and (now - (runtime.lastFishActionAt or 0) >= 1.5) then
        runtime.lastFishActionAt = now
        task.spawn(function()
            pcall(function()
                fCtrl:Activated()
                task.wait(0.45)
                fCtrl:Deactivated()
            end)
        end)
    end
end

-- [U1] Smart Island & NPC Teleport (Tu di tat qua cong Portal Sea 3 requestEntrance)
features.SEA3_PORTALS = {
    Vector3.new(-5085, 315, -3155),  -- Castle on the Sea
    Vector3.new(-12465, 375, -7552), -- Mansion (Floating Turtle)
    Vector3.new(5748, 610, -282),    -- Hydra Island
}

features.CURATED_NPCS = {
    ["Castle on the Sea (Center)"]    = Vector3.new(-5085, 315, -3155),
    ["Mansion (Floating Turtle)"]     = Vector3.new(-12548, 338, -7488),
    ["Dragon Dojo / Dragon Hunter"]   = Vector3.new(5862, 1208, 807),
    ["Tiki Outpost (Boat / Shark)"]   = Vector3.new(-16642, 213, 435),
    ["Boat Dealer Tiki (-16930)"]     = Vector3.new(-16930, 12, 439),
    ["Haunted Castle (Death King)"]   = Vector3.new(-9515, 165, 5785),
    ["Great Tree (V4 Top)"]           = Vector3.new(28286, 14896, 105),
    ["Hydra Secret Temple (Yama)"]    = Vector3.new(5226, 65, 858),
    ["Port Town"]                     = Vector3.new(-290, 44, 5368),
    ["Cafe (Sea 2)"]                  = Vector3.new(-380, 77, 298),
    ["Hot & Cold Raid Lab (Sea 2)"]   = Vector3.new(-6438, 250, -4501),
    ["Middle Town (Sea 1)"]           = Vector3.new(-690, 15, 1582),
}

function features.getIslandTpMap()
    local map = {}
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local locFolder = wo and wo:FindFirstChild("Locations")
    if locFolder then
        for _, ch in ipairs(locFolder:GetChildren()) do
            if ch:IsA("BasePart") then
                local n = ch.Name
                if n ~= "Sea" and not n:find("Trial of", 1, true) and not n:find("Dimension", 1, true) and not map[n] then
                    map[n] = ch.Position + Vector3.new(0, 25, 0)
                end
            end
        end
    end
    if next(map) == nil then
        for k, v in pairs(features.CURATED_NPCS) do map[k] = v end
    end
    return map
end

function features.getIslandTpList()
    local map = features.getIslandTpMap()
    local list = {}
    for k in pairs(map) do table.insert(list, k) end
    table.sort(list)
    return list
end

function features.getNpcTpList()
    local list = {}
    for k in pairs(features.CURATED_NPCS) do table.insert(list, k) end
    table.sort(list)
    return list
end

function features.stopSmartTeleport()
    runtime.smartTpToken = (runtime.smartTpToken or 0) + 1
    runtime.smartTpActive = false
    runtime.manualTrialGlide = false
    ensureAntiGravity(getHRP(), false)
    setNoClip(false)
end

function features.smartTeleportTo(targetPos, label)
    if typeof(targetPos) ~= "Vector3" then return end
    runtime.smartTpToken = (runtime.smartTpToken or 0) + 1
    local myTok = runtime.smartTpToken
    runtime.smartTpActive = true
    runtime.manualTrialGlide = true
    notify("Smart Teleport", "Dang di chuyen toi: " .. tostring(label or "Dich"), nil, 2.5)
    task.spawn(function()
        local hrp = getHRP()
        if hrp and cfg.smartTpUsePortals then
            local directDist = (hrp.Position - targetPos).Magnitude
            local bestPortal, bestPortalDist = nil, directDist
            for _, pPos in ipairs(features.SEA3_PORTALS) do
                local dFromPortal = (pPos - targetPos).Magnitude
                if dFromPortal + 2500 < bestPortalDist then
                    bestPortalDist = dFromPortal
                    bestPortal = pPos
                end
            end
            if bestPortal then
                local commF = getCommF()
                if commF then
                    pcall(function() commF:InvokeServer("requestEntrance", bestPortal) end)
                    task.wait(0.35)
                end
            end
        end
        if not state.alive or not runtime.smartTpActive or runtime.smartTpToken ~= myTok then return end
        glideToPosition(targetPos, cfg.tweenSpeed, function()
            return not runtime.smartTpActive or runtime.smartTpToken ~= myTok
        end)
        if runtime.smartTpToken == myTok then
            runtime.smartTpActive = false
            runtime.manualTrialGlide = false
            ensureAntiGravity(getHRP(), false)
            setNoClip(false)
        end
    end)
end

-- Unified Extended Farm Dispatcher (uu tien su kien hiem/interrupt -> Sea Event/Berry/Dojo/Boss -> Materials/Chest)
function features.scanExtended(myHRP)
    local m, p, lbl = nil, nil, nil
    -- 1. High-priority interrupts (Trai roi, Blaze Ember, Pirate Raid, Factory, Trial V4)
    if cfg.autoGrabFruitEnabled then
        m, p, lbl = features.scanDroppedFruit(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoBlazeEmberEnabled then
        m, p, lbl = features.scanBlazeEmber(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoPirateRaidEnabled then
        m, p, lbl = features.scanPirateRaid(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoFactoryEnabled then
        m, p, lbl = features.scanFactory(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoTrialV4Enabled then
        m, p, lbl = features.scanTrialV4(myHRP)
        if m or p then return m, p, lbl end
    end
    -- 2. Sea Events & Shark Anchor, Berry Collector, Dojo/Draco, Boss Swords
    if cfg.autoSeaEventEnabled or cfg.autoSharkAnchorEnabled then
        m, p, lbl = features.scanSeaEvent(myHRP)
        if m or p then return m, p, lbl end
    else
        runtime.seaEventTargetActive = false
    end
    if cfg.autoBerryEnabled then
        m, p, lbl = features.scanBerry(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoDojoTrainerEnabled or cfg.autoDragonTalonV2Enabled or cfg.autoDracoUpgradeEnabled then
        m, p, lbl = features.scanDracoDojo(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoBossSwordEnabled then
        m, p, lbl = features.scanBossSword(myHRP)
        if m or p then return m, p, lbl end
    end
    -- 3. Existing Extended Events, Rare Weapons & Materials/Chest
    if cfg.autoIndraEnabled then
        m, p, lbl = features.scanIndra(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoSoulReaperEnabled then
        m, p, lbl = features.scanSoulReaper(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoMirageGearEnabled then
        m, p, lbl = features.scanMirageGear(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoPrehistoricEnabled then
        m, p, lbl = features.scanPrehistoric(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoKitsuneEmberEnabled then
        m, p, lbl = features.scanKitsuneShrine(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoYamaPullEnabled then
        m, p, lbl = features.scanYamaPull(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoTushitaEnabled then
        m, p, lbl = features.scanTushita(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoCdkHelperEnabled then
        m, p, lbl = features.scanCdkHelper(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoSoulGuitarEnabled then
        m, p, lbl = features.scanSoulGuitar(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoTyrantEnabled then
        m, p, lbl = features.scanTyrant(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoDragonHunterEnabled then
        m, p, lbl = features.scanDragonHunter(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoRaceV2Enabled then
        m, p, lbl = features.scanRaceV2(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoRaceV3QuestEnabled then
        m, p, lbl = features.scanRaceV3(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoMaterialEnabled then
        m, p, lbl = features.scanMaterial(myHRP)
        if m or p then return m, p, lbl end
    end
    if cfg.autoChestAllMap then
        m, p, lbl = features.scanAllMapChest(myHRP)
        if m or p then return m, p, lbl end
    end
    return nil, nil, lbl
end

--============================================================
-- [14] PVP ENGINE (SILENT AIM / CAMERA LOCK / SKY-EVADE / FOV)
--============================================================
local silentState = _G.J4F_SILENT_STATE or {}
silentState.active = false
silentState.pos = nil
silentState.part = nil
silentState.player = player
_G.J4F_SILENT_STATE = silentState

local function isNameInSet(setTbl, name)
    if type(setTbl) ~= "table" or type(name) ~= "string" or name == "" then return false end
    if setTbl[name] == true then return true end
    local lower = name:lower()
    for k, v in pairs(setTbl) do
        if v == true and type(k) == "string" and k:lower() == lower then
            return true
        end
    end
    return false
end

local function removeNameFromSet(setTbl, name)
    if type(setTbl) ~= "table" or type(name) ~= "string" then return false end
    local lower = name:lower()
    local removed = false
    for k in pairs(setTbl) do
        if type(k) == "string" and k:lower() == lower then
            setTbl[k] = nil
            removed = true
        end
    end
    return removed
end

local function isTargetInSafeZone(otherChar)
    if not otherChar then return false end
    if otherChar:FindFirstChildOfClass("ForceField") then return true end
    if otherChar:GetAttribute("InSafeZone") == true then return true end
    return false
end

local function getPredictedAimPos(part)
    local vel = part.AssemblyLinearVelocity
    if vel.Magnitude > 300 then
        vel = vel.Unit * 300
    end
    return part.Position + (vel * (cfg.pvpPrediction or 0))
end

local function getPvpPlayerNames()
    local list = { "Auto (Gan Chuot)" }
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then
            table.insert(list, p.Name)
        end
    end
    return list
end

local function isValidPvpPlayer(p)
    if not p or p == player or not p.Character then return false, nil, nil end
    local isBlacklisted = false
    if cfg.pvpUseFilterList then
        if isNameInSet(cfg.pvpWhitelist, p.Name) then return false, nil, nil end
        isBlacklisted = isNameInSet(cfg.pvpBlacklist, p.Name)
    end
    if cfg.pvpIgnoreTeamAllies and not isBlacklisted and isPlayerAlly(p) then return false, nil, nil end
    local c = p.Character
    if cfg.pvpIgnoreSafeZone and isTargetInSafeZone(c) then return false, nil, nil end
    local pHRP = c:FindFirstChild("HumanoidRootPart")
    local pHum = c:FindFirstChildOfClass("Humanoid")
    if not pHRP or not pHum or pHum.Health <= 0 or pHum:GetState() == Enum.HumanoidStateType.Dead then
        return false, nil, nil
    end
    return true, pHRP, pHum, isBlacklisted
end

local function findPvpTarget()
    local cam = workspace.CurrentCamera
    local myHRP = getHRP()
    if not cam or not myHRP then return nil, nil, nil end

    if cfg.pvpTargetName and cfg.pvpTargetName ~= "Auto (Gan Chuot)" then
        local chosen = Players:FindFirstChild(cfg.pvpTargetName)
        local ok, pHRP, pHum = isValidPvpPlayer(chosen)
        if ok then return chosen, pHRP, pHum end
        return nil, nil, nil
    end

    local refPoint
    if cfg.pvpFovCenter then
        refPoint = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
    else
        refPoint = UserInputService:GetMouseLocation()
    end

    local fovLimit = cfg.pvpFovRadius or 220
    local prioMode = tostring(cfg.pvpTargetPriority or "Gan Chuot (FOV)")
    local useNearest = prioMode:find("Nearest") ~= nil
    local useLowestHp = prioMode:find("Lowest") ~= nil

    local bestP, bestHRP, bestHum = nil, nil, nil
    local bestScore = math.huge
    local bestBlackP, bestBlackHRP, bestBlackHum = nil, nil, nil
    local bestBlackScore = math.huge

    for _, p in ipairs(Players:GetPlayers()) do
        local ok, pHRP, pHum, isBlacklisted = isValidPvpPlayer(p)
        if ok then
            local worldDist = (myHRP.Position - pHRP.Position).Magnitude
            if worldDist <= 1200 then
                local screenPos, onScreen = cam:WorldToViewportPoint(pHRP.Position)
                if onScreen and screenPos.Z > 0 then
                    local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - refPoint).Magnitude
                    if screenDist <= fovLimit then
                        local score = useLowestHp and pHum.Health or (useNearest and worldDist or screenDist)
                        if isBlacklisted then
                            if score < bestBlackScore then
                                bestBlackScore = score
                                bestBlackP, bestBlackHRP, bestBlackHum = p, pHRP, pHum
                            end
                        elseif score < bestScore then
                            bestScore = score
                            bestP, bestHRP, bestHum = p, pHRP, pHum
                        end
                    end
                end
            end
        end
    end

    if bestBlackHRP then
        return bestBlackP, bestBlackHRP, bestBlackHum
    end

    -- Tuy chon Aim ca Quai (de test Silent Aim hoac farm bang skill tay)
    if not bestHRP and cfg.pvpTargetMobs then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, e in ipairs(enemies:GetChildren()) do
                if e:IsA("Model") then
                    local lower = e.Name:lower()
                    if not (lower:find("shadow") or lower:find("blank")) then
                        local eHRP = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                        local eHum = e:FindFirstChildOfClass("Humanoid")
                        if eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
                            local worldDist = (myHRP.Position - eHRP.Position).Magnitude
                            if worldDist <= 1200 then
                                local screenPos, onScreen = cam:WorldToViewportPoint(eHRP.Position)
                                if onScreen and screenPos.Z > 0 then
                                    local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - refPoint).Magnitude
                                    if screenDist <= fovLimit then
                                        local score = useLowestHp and eHum.Health or (useNearest and worldDist or screenDist)
                                        if score < bestScore then
                                            bestScore = score
                                            bestP, bestHRP, bestHum = e, eHRP, eHum
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return bestP, bestHRP, bestHum
end

-- Silent rieng biet cho Auto Skill (tach hoan toan khoi Silent PvP va Silent Gun)
_G.J4F_SKILL_FARM_SILENT = { active = false, pos = nil, part = nil }

-- Hook truc tiep ReplicatedStorage.Mouse (skill Z/X/C/V/F) + CombatUtil.GetTargetPosition (Gun M1 click ban thuong PC & Mobile)
local function ensureSilentAimHook()
    if state.silentAimHooked then return end
    ensureGunTargetHook()

    local ok, rsMouse = pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("Mouse")
        return mod and require(mod) or nil
    end)
    if not ok or type(rsMouse) ~= "table" then return end
    local mt = getmetatable(rsMouse)
    if type(mt) ~= "table" then return end

    if not _G.J4F_RS_MOUSE_REAL then
        _G.J4F_RS_MOUSE_ORIG_INDEX = mt.__index
        _G.J4F_RS_MOUSE_ORIG_NEWINDEX = mt.__newindex
        _G.J4F_RS_MOUSE_REAL = {
            hit = rawget(rsMouse, "Hit") or CFrame.new(),
            target = rawget(rsMouse, "Target"),
        }
        rawset(rsMouse, "Hit", nil)
        rawset(rsMouse, "Target", nil)
    end

    local origIndex = _G.J4F_RS_MOUSE_ORIG_INDEX
    local origNewIndex = _G.J4F_RS_MOUSE_ORIG_NEWINDEX
    local realState = _G.J4F_RS_MOUSE_REAL
    local flip180 = CFrame.Angles(0, math.pi, 0)

    mt.__index = function(self, key)
        if key == "Hit" then
            local sk = _G.J4F_SKILL_FARM_SILENT
            local st = (sk and sk.active and sk.pos) and sk or _G.J4F_SILENT_STATE
            if st and st.active and st.pos then
                local cam = workspace.CurrentCamera
                local camPos = cam and cam.CFrame.Position or (st.pos + Vector3.new(0, 5, 10))
                return CFrame.new(st.pos, camPos) * flip180
            end
            return realState.hit
        elseif key == "Target" then
            local sk = _G.J4F_SKILL_FARM_SILENT
            local st = (sk and sk.active and sk.part and sk.part.Parent) and sk or _G.J4F_SILENT_STATE
            if st and st.active and st.part and st.part.Parent then
                return st.part
            end
            return realState.target
        end
        if type(origIndex) == "function" then
            return origIndex(self, key)
        elseif type(origIndex) == "table" then
            return origIndex[key]
        end
        return nil
    end

    mt.__newindex = function(self, key, val)
        if key == "Hit" then
            realState.hit = val
            return
        elseif key == "Target" then
            realState.target = val
            return
        end
        if type(origNewIndex) == "function" then
            origNewIndex(self, key, val)
        else
            rawset(self, key, val)
        end
    end

    _G.J4F_RS_MOUSE_HOOKED = true
    state.silentAimHooked = true
end
uiRefs.ensureSilentAimHook = ensureSilentAimHook

local function restoreSpectateCamera()
    local cam = workspace.CurrentCamera
    local hum = getHum()
    if cam and hum and cam.CameraSubject ~= hum then
        pcall(function() cam.CameraSubject = hum end)
    end
end

local function ensureFovCircle()
    local cur = runtime.pvpFovCircle
    if cur and cur.gui and cur.gui.Parent then
        return cur
    end
    if cur and cur.Remove then
        pcall(cur.Remove)
    end
    runtime.pvpFovCircle = nil

    local ok, obj = pcall(function()
        local parentGui = (type(gethui) == "function" and pcall(gethui) and gethui())
            or game:GetService("CoreGui")
            or player:FindFirstChildOfClass("PlayerGui")
        if not parentGui then return nil end

        local old = parentGui:FindFirstChild("J4F_FovOverlay")
        if old then pcall(function() old:Destroy() end) end

        local sg = Instance.new("ScreenGui")
        sg.Name = "J4F_FovOverlay"
        sg.IgnoreGuiInset = true
        sg.ResetOnSpawn = false
        sg.DisplayOrder = 999999
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg.Parent = parentGui

        local ring = Instance.new("Frame")
        ring.Name = "FovRing"
        ring.BackgroundTransparency = 1
        ring.BorderSizePixel = 0
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.Size = UDim2.fromOffset(440, 440)
        ring.Visible = false
        ring.Active = false
        ring.Selectable = false
        ring.Parent = sg

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = ring

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = 2
        stroke.Transparency = 0.15
        stroke.Color = Color3.fromRGB(96, 165, 250)
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = ring

        local lastRadius = 220
        local lastColor = stroke.Color
        local lastVisible = false
        local lastX, lastY = -1, -1

        return {
            gui = sg,
            ring = ring,
            stroke = stroke,
            SetVisible = function(_, vis)
                vis = (vis == true)
                if lastVisible ~= vis then
                    lastVisible = vis
                    ring.Visible = vis
                end
            end,
            Update = function(_, center, radius, color, visible)
                visible = (visible == true)
                if lastVisible ~= visible then
                    lastVisible = visible
                    ring.Visible = visible
                end
                if not visible then return end
                if center then
                    local cx = math.floor(center.X + 0.5)
                    local cy = math.floor(center.Y + 0.5)
                    if cx ~= lastX or cy ~= lastY then
                        lastX, lastY = cx, cy
                        ring.Position = UDim2.fromOffset(cx, cy)
                    end
                end
                if radius and radius ~= lastRadius then
                    lastRadius = radius
                    local d = math.floor(radius * 2 + 0.5)
                    ring.Size = UDim2.fromOffset(d, d)
                end
                if color and color ~= lastColor then
                    lastColor = color
                    stroke.Color = color
                end
            end,
            Remove = function()
                pcall(function() sg:Destroy() end)
            end,
        }
    end)
    if ok and obj then
        runtime.pvpFovCircle = obj
    end
    return runtime.pvpFovCircle
end

--============================================================
-- [15] BUILD FLUENT TABS & SECTIONS (STAGED LOAD 4-5 GIAY)
--============================================================
local loadStartedAt = os.clock()
local function waitLoadStage(stepIdx, totalSteps, waitSec)
    if not state.alive or (Fluent and Fluent.Unloaded) then return false end
    if toggleBtnRef and toggleBtnRef.Parent then
        pcall(function() toggleBtnRef.Text = string.format("Load %d/%d", stepIdx, totalSteps) end)
    end
    if waitSec and waitSec > 0 then
        task.wait(waitSec)
    end
    return state.alive and not (Fluent and Fluent.Unloaded)
end

notify("J4F Blox Fruits", "Dang tai menu dan dan (4-5 giay) de giam giat khung hinh...", nil, 4)

-- ---------------- TAB 1/10: STATUS (SERVER / FACTORY / PIRATE RAID / MOON) ----------------
if not waitLoadStage(1, 10, 0.36) then return end
do
local TabStatus = wrapFluentTab(Window:AddTab({ Title = "Status", Icon = "activity" }))

local SecStatEvents = TabStatus:Section("Thoi Gian Su Kien (Pirate Raid & Factory)")
uiRefs.statusPirateRaidPara = SecStatEvents:Paragraph({
    Title = "Pirate Raid (Castle - Sea 3)",
    Desc = "Dang kiem tra...",
})
uiRefs.statusFactoryPara = SecStatEvents:Paragraph({
    Title = "Factory Raid / Core (Sea 2)",
    Desc = "Dang kiem tra...",
})
SecStatEvents:Button({
    Title = "Check Thoi Gian Factory & Pirate Raid Ngay",
    Desc = "Hien thong bao nhanh thoi gian con lai cua Pirate Raid (Sea 3) & Factory (Sea 2)",
    Callback = function()
        local _, pDesc = features.getPirateRaidStatus()
        local _, fDesc = features.getFactoryStatus()
        if uiRefs.updateStatusTab then uiRefs.updateStatusTab(true) end
        notify("Factory & Pirate Raid", "Pirate Raid: " .. pDesc .. "\nFactory: " .. fDesc, nil, 6)
    end,
})

local SecStatMoon = TabStatus:Section("Check Mat Trang (Moon Status)")
uiRefs.statusMoonPara = SecStatMoon:Paragraph({
    Title = "Mat Trang & Gio Game",
    Desc = "Dang doc pha mat trang...",
})
SecStatMoon:Button({
    Title = "Check Moon Ngay",
    Desc = "Bao ngay pha trang, gio game va uoc tinh con bao lau den Full Moon",
    Callback = function()
        local _, _, _, info = features.getMoonInfo()
        if uiRefs.updateStatusTab then uiRefs.updateStatusTab(true) end
        notify("Check Moon", info and info.fullDesc or "Chua ro pha trang", nil, 6)
    end,
})

local SecStatWorld = TabStatus:Section("Dao Hiem, Trai Roi & Boss Server")
uiRefs.statusIslandsPara = SecStatWorld:Paragraph({
    Title = "Dao Hiem & Trai Ac Quy",
    Desc = "Dang quet...",
})
uiRefs.statusBossesPara = SecStatWorld:Paragraph({
    Title = "Boss & Elite Trong Server",
    Desc = "Dang quet...",
})
SecStatWorld:Button({
    Title = "Lam Moi & Check Status Ngay",
    Desc = "Cap nhat lai toan bo thong so trong tab Status va hien thong bao",
    Callback = function()
        if uiRefs.updateStatusTab then uiRefs.updateStatusTab(true) end
        local islDesc, bossDesc = features.getServerEventsSnapshot()
        notify("Server Status", islDesc .. "\n" .. bossDesc, nil, 6)
    end,
})
SecStatWorld:Button({
    Title = "Check Legendary Sword Dealer (Tu Xa)",
    Desc = "Kiem tra xem Dealer kiem TTK co dang ban trong server khong",
    Callback = function()
        features.checkLegendarySwordDealer(false)
    end,
})
SecStatWorld:Button({
    Title = "Check Barista Haki Color (Tu Xa)",
    Desc = "Kiem tra xem NPC ban mau Haki hiem co dang co trong server khong",
    Callback = function()
        features.checkHakiColorDealer(false)
    end,
})

local SecStatServer = TabStatus:Section("Thong Tin Server")
uiRefs.statusOverviewPara = SecStatServer:Paragraph({
    Title = "Tong Quan Server",
    Desc = "Dang tai thong tin server...",
})
SecStatServer:Button({
    Title = "Copy JobId Server",
    Desc = "Sao chep JobId server hien tai de gui ban be / rejoin",
    Callback = function()
        local jobId = tostring(game.JobId or "")
        if jobId == "" then
            notify("Server Status", "Khong lay duoc JobId server hien tai.", nil, 2.5)
            return
        end
        local clipFn = setclipboard or toclipboard
        if type(clipFn) == "function" then
            local ok = pcall(clipFn, jobId)
            notify("Server Status", ok and ("Da copy JobId: " .. jobId:sub(1, 14) .. "...") or "Khong the copy JobId.", nil, 2.5)
        else
            notify("Server Status", "JobId: " .. jobId, nil, 5)
        end
    end,
})

function uiRefs.updateStatusTab(force)
    if not force and (Window and Window.Minimized) then return end

    if uiRefs.statusPirateRaidPara then
        local _, pDesc = features.getPirateRaidStatus()
        if pDesc ~= runtime.lastStatusPirateText then
            runtime.lastStatusPirateText = pDesc
            pcall(function() uiRefs.statusPirateRaidPara:SetDesc(pDesc) end)
        end
    end

    if uiRefs.statusFactoryPara then
        local _, fDesc = features.getFactoryStatus()
        if fDesc ~= runtime.lastStatusFactoryText then
            runtime.lastStatusFactoryText = fDesc
            pcall(function() uiRefs.statusFactoryPara:SetDesc(fDesc) end)
        end
    end

    if uiRefs.statusMoonPara then
        local _, _, _, mInfo = features.getMoonInfo()
        local mDesc = (mInfo and mInfo.fullDesc) or "Chua ro pha trang"
        if mDesc ~= runtime.lastStatusMoonText then
            runtime.lastStatusMoonText = mDesc
            pcall(function() uiRefs.statusMoonPara:SetDesc(mDesc) end)
        end
    end

    if uiRefs.statusIslandsPara or uiRefs.statusBossesPara then
        local islDesc, bossDesc = features.getServerEventsSnapshot()
        if uiRefs.statusIslandsPara and islDesc ~= runtime.lastStatusIslandsText then
            runtime.lastStatusIslandsText = islDesc
            pcall(function() uiRefs.statusIslandsPara:SetDesc(islDesc) end)
        end
        if uiRefs.statusBossesPara and bossDesc ~= runtime.lastStatusBossesText then
            runtime.lastStatusBossesText = bossDesc
            pcall(function() uiRefs.statusBossesPara:SetDesc(bossDesc) end)
        end
    end

    if uiRefs.statusOverviewPara then
        local sea = features.getCurrentSeaName()
        local plrCount = #Players:GetPlayers()
        local maxPlr = Players.MaxPlayers or 12
        local uptimeStr = features.formatDurationHMS(workspace.DistributedGameTime or 0)
        local pingMs = nil
        pcall(function()
            local net = Stats and Stats:FindFirstChild("Network")
            local item = net and net:FindFirstChild("ServerStatsItem")
            local dataPing = item and item:FindFirstChild("Data Ping")
            if dataPing then pingMs = math.floor(dataPing:GetValue() + 0.5) end
        end)
        local jobId = tostring(game.JobId or "")
        local shortJob = (jobId ~= "") and jobId:sub(1, 12) or "N/A"
        local oDesc = string.format(
            "%s | Nguoi choi: %d/%d | Ping: %s\nServer Uptime: %s | JobId: %s",
            sea,
            plrCount,
            maxPlr,
            pingMs and (tostring(pingMs) .. "ms") or "N/A",
            uptimeStr,
            shortJob
        )
        if oDesc ~= runtime.lastStatusOverviewText then
            runtime.lastStatusOverviewText = oDesc
            pcall(function() uiRefs.statusOverviewPara:SetDesc(oDesc) end)
        end
    end
end
end

-- ---------------- TAB 2/10: COMBAT & AURA ----------------
if not waitLoadStage(2, 10, 0.36) then return end
do
local TabCombat = wrapFluentTab(Window:AddTab({ Title = "Combat & Aura", Icon = "swords" }))
local SecCombatMelee = TabCombat:Section("Aura Melee / Sword")
bindSync(SecCombatMelee:Dropdown({
    Title = "Auto Equip Khi Farm",
    Values = { "Melee", "Sword", "Blox Fruit", "Gun" },
    Value = cfg.autoEquipType,
    Callback = function(v) local s = extractDropdownSingle(v) if s then cfg.autoEquipType = s end end,
}), function() return cfg.autoEquipType end)
bindSync(SecCombatMelee:Toggle({
    Title = "Auto Equip Khi Khong Dung Farm",
    Desc = "Tu cam vu khi da chon khi Aura bat gap quai",
    Value = cfg.autoEquipEnabled,
    Callback = function(v) cfg.autoEquipEnabled = v end,
}), function() return cfg.autoEquipEnabled end)
bindSync(SecCombatMelee:Toggle({
    Title = "Aura Melee / Sword (Fast Attack)",
    Value = cfg.auraEnabled,
    Callback = function(v) cfg.auraEnabled = v syncCombatConnections() end,
}), function() return cfg.auraEnabled end)
bindSync(SecCombatMelee:Toggle({
    Title = "Danh Quai (Mobs)",
    Value = cfg.auraTargetMobs,
    Callback = function(v) cfg.auraTargetMobs = v end,
}), function() return cfg.auraTargetMobs end)
bindSync(SecCombatMelee:Toggle({
    Title = "Danh Nguoi Choi (PvP)",
    Value = cfg.auraTargetPlayers,
    Callback = function(v) cfg.auraTargetPlayers = v end,
}), function() return cfg.auraTargetPlayers end)
bindSync(SecCombatMelee:Slider({
    Title = "Aura Melee Range",
    Value = { Min = 15, Max = 1000, Default = cfg.auraRadius },
    Step = 5,
    Callback = function(v) cfg.auraRadius = v end,
}), function() return cfg.auraRadius end)
bindSync(SecCombatMelee:Slider({
    Title = "Aura Melee Delay (giay)",
    Value = { Min = 0, Max = 1.0, Default = cfg.auraDelay },
    Step = 0.01,
    Callback = function(v) cfg.auraDelay = v end,
}), function() return cfg.auraDelay end)
bindSync(SecCombatMelee:Dropdown({
    Title = "Kieu Toc Do Aura (Style)",
    Desc = "Super Fast chay 3 pha (RenderStepped + Stepped + Heartbeat), tach khoi gioi han FPS",
    Values = { "Super Fast (3-Phase)", "Nhanh (Render + Heartbeat)", "Thuong (Heartbeat)" },
    Value = cfg.auraSpeedStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.auraSpeedStyle = s
            syncCombatConnections()
        end
    end,
}), function() return cfg.auraSpeedStyle end)
bindSync(SecCombatMelee:Dropdown({
    Title = "Melee Attack Mode",
    Values = { "Unencode (CombatUtil)", "Encode (Net Proxy XOR)" },
    Value = (cfg.auraMode == "Encode") and "Encode (Net Proxy XOR)" or "Unencode (CombatUtil)",
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.auraMode = s:find("Encode") and "Encode" or "Unencode"
            if cfg.auraMode == "Encode" and cfg.auraEnabled then task.spawn(refreshCombatRemotes, true) end
        end
    end,
}), function() return (cfg.auraMode == "Encode") and "Encode (Net Proxy XOR)" or "Unencode (CombatUtil)" end)

local SecCombatFruit = TabCombat:Section("Aura Fruit (M1 Trai)")
bindSync(SecCombatFruit:Toggle({
    Title = "Aura Fruit (M1 Trai Ac Quy)",
    Desc = "Ho tro ca LeftClickRemote lan CombatController, map dung FruitTAPCooldown = 0.95",
    Value = cfg.auraFruitEnabled,
    Callback = function(v) cfg.auraFruitEnabled = v syncCombatConnections() end,
}), function() return cfg.auraFruitEnabled end)
bindSync(SecCombatFruit:Toggle({
    Title = "Tu Cam Trai Truoc Khi Danh",
    Value = cfg.autoEquipFruit,
    Callback = function(v) cfg.autoEquipFruit = v end,
}), function() return cfg.autoEquipFruit end)
bindSync(SecCombatFruit:Slider({
    Title = "Aura Fruit Range",
    Value = { Min = 20, Max = 600, Default = cfg.auraFruitRadius },
    Step = 10,
    Callback = function(v) cfg.auraFruitRadius = v end,
}), function() return cfg.auraFruitRadius end)
bindSync(SecCombatFruit:Slider({
    Title = "Aura Fruit Delay (giay)",
    Desc = "Toi thieu 0.035s (thap hon server se drop don)",
    Value = { Min = 0.035, Max = 2.0, Default = cfg.auraFruitDelay },
    Step = 0.005,
    Callback = function(v) cfg.auraFruitDelay = math.max(v, 0.035) end,
}), function() return cfg.auraFruitDelay end)
bindSync(SecCombatFruit:Dropdown({
    Title = "Huong Ban M1 Trai",
    Values = { "Auto (Ngang + 3D)", "Horizontal (Ngang)", "3D Aim (Tren Cao)" },
    Value = cfg.fruitAimMode,
    Callback = function(v) local s = extractDropdownSingle(v) if s then cfg.fruitAimMode = s end end,
}), function() return cfg.fruitAimMode end)
bindSync(SecCombatFruit:Toggle({
    Title = "Danh Xung Quanh 360° (Truoc/Sau/2 Ben)",
    Desc = "Xoay vong tung nhip qua moi quai quanh nhan vat de khong bi server chan cooldown",
    Value = cfg.fruitSweep360,
    Callback = function(v) cfg.fruitSweep360 = v end,
}), function() return cfg.fruitSweep360 end)
bindSync(SecCombatFruit:Dropdown({
    Title = "Chon Đon Danh M1",
    Values = { "Đòn 1", "Đòn 2", "Đòn 3", "Đòn 4", "Đòn 5" },
    Value = "Đòn " .. tostring(math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)),
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if not s then return end
        local n = tonumber(s:match("%d+"))
        if n then cfg.fruitSelectedSkill = math.clamp(n, 1, 5) end
    end,
}), function() return "Đòn " .. tostring(math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)) end)

local SecCombatGun = TabCombat:Section("Auto Shoot Gun")
bindSync(SecCombatGun:Toggle({
    Title = "Tu Dong Ban Sung (Farm Gun + Silent Quai)",
    Desc = "Goi CombatController:Attack theo dung reload/cooldown sung, tich hop Silent Quai rieng",
    Value = cfg.autoShootGunEnabled,
    Callback = function(v)
        cfg.autoShootGunEnabled = v
        if v then ensureGunTargetHook() end
        syncCombatConnections()
    end,
}), function() return cfg.autoShootGunEnabled end)
bindSync(SecCombatGun:Toggle({
    Title = "Tu Cam Sung Truoc Khi Ban",
    Value = cfg.autoEquipGun,
    Callback = function(v) cfg.autoEquipGun = v end,
}), function() return cfg.autoEquipGun end)
bindSync(SecCombatGun:Slider({
    Title = "Tam Tu Dong Ban Sung",
    Value = { Min = 50, Max = 600, Default = cfg.autoShootGunRange },
    Step = 10,
    Callback = function(v) cfg.autoShootGunRange = v end,
}), function() return cfg.autoShootGunRange end)

local SecCombatSkill = TabCombat:Section("Fast M1 & Auto Skill")
bindSync(SecCombatSkill:Toggle({
    Title = "Fast M1 (Tang Toc M1)",
    Value = cfg.fastM1Enabled,
    Callback = function(v) cfg.fastM1Enabled = v applyFastM1() end,
}), function() return cfg.fastM1Enabled end)
bindSync(SecCombatSkill:Slider({
    Title = "Melee / Sword Speed Multi",
    Value = { Min = 1, Max = 5, Default = cfg.fastMeleeMultiplier },
    Step = 1,
    Callback = function(v) cfg.fastMeleeMultiplier = math.floor(v + 0.5) applyFastM1() end,
}), function() return cfg.fastMeleeMultiplier end)
bindSync(SecCombatSkill:Slider({
    Title = "Fruit M1 Speed Multi",
    Desc = "Tang toc danh thuong Trai Ac Quy (FruitTAPCooldown)",
    Value = { Min = 1, Max = 5, Default = cfg.fastFruitMultiplier },
    Step = 1,
    Callback = function(v) cfg.fastFruitMultiplier = math.floor(v + 0.5) applyFastM1() end,
}), function() return cfg.fastFruitMultiplier end)
bindSync(SecCombatSkill:Toggle({
    Title = "Auto Skill Khi Co Quai Gan",
    Desc = "Goi truc tiep Global.casFunc (vua chat vua tung chieu) + Silent Quai rieng",
    Value = cfg.autoSkillEnabled,
    Callback = function(v)
        cfg.autoSkillEnabled = v
        if v then
            ensureSilentAimHook()
        elseif _G.J4F_SKILL_FARM_SILENT then
            _G.J4F_SKILL_FARM_SILENT.active = false
            _G.J4F_SKILL_FARM_SILENT.pos = nil
            _G.J4F_SKILL_FARM_SILENT.part = nil
        end
    end,
}), function() return cfg.autoSkillEnabled end)
bindSync(SecCombatSkill:Dropdown({
    Title = "Chon Phim Skill",
    Values = { "Z", "X", "C", "V", "F" },
    Value = cfgMgr.boolMapToArray(cfg.autoSkillKeys, { "Z", "X", "C", "V", "F" }),
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        if selected == nil then return end
        for k in pairs(cfg.autoSkillKeys) do cfg.autoSkillKeys[k] = false end
        for _, k in ipairs(extractDropdownItems(selected)) do
            cfg.autoSkillKeys[k] = true
        end
    end,
}), function() return cfgMgr.boolMapActiveCopy(cfg.autoSkillKeys) end)
bindSync(SecCombatSkill:Slider({
    Title = "Auto Skill Delay (giay)",
    Value = { Min = 0.15, Max = 2.0, Default = cfg.autoSkillDelay },
    Step = 0.05,
    Callback = function(v) cfg.autoSkillDelay = v end,
}), function() return cfg.autoSkillDelay end)

local SecCombatMastery = TabCombat:Section("Smart Mastery Switch")
bindSync(SecCombatMastery:Toggle({
    Title = "Bat Smart Mastery Switch",
    Desc = "Rut mau bang vu khi chinh -> duoi % HP tu doi sang vu khi ket lieu & tam dung Aura cu",
    Value = cfg.smartMasteryEnabled,
    Callback = function(v)
        cfg.smartMasteryEnabled = v
        if v then
            ensureSilentAimHook()
            ensureGunTargetHook()
        else
            runtime.masteryFinishActive = false
        end
        syncCombatConnections()
    end,
}), function() return cfg.smartMasteryEnabled end)
bindSync(SecCombatMastery:Dropdown({
    Title = "Mastery: Vu Khi Rut Mau (Chinh)",
    Values = { "Melee", "Sword", "Blox Fruit", "Gun" },
    Value = cfg.masteryDrainWeapon,
    Callback = function(v) local s = extractDropdownSingle(v) if s then cfg.masteryDrainWeapon = s end end,
}), function() return cfg.masteryDrainWeapon end)
bindSync(SecCombatMastery:Dropdown({
    Title = "Mastery: Vu Khi Ket Lieu (Cay Mastery)",
    Values = { "Blox Fruit", "Gun", "Sword", "Melee" },
    Value = cfg.masteryFinishWeapon,
    Callback = function(v) local s = extractDropdownSingle(v) if s then cfg.masteryFinishWeapon = s end end,
}), function() return cfg.masteryFinishWeapon end)
bindSync(SecCombatMastery:Slider({
    Title = "Mastery: Chuyen Khi Quai Con <= % HP",
    Value = { Min = 5, Max = 85, Default = cfg.masteryHpThreshold },
    Step = 5,
    Callback = function(v) cfg.masteryHpThreshold = math.floor(v + 0.5) end,
}), function() return cfg.masteryHpThreshold end)
bindSync(SecCombatMastery:Toggle({
    Title = "Mastery: Tu Danh M1 / Ban Sung Khi Chuyen",
    Desc = "Tu dong ban Sung / M1 Fruit / Aura Melee-Sword bang dung mon ket lieu da chon",
    Value = cfg.masteryUseM1,
    Callback = function(v) cfg.masteryUseM1 = v end,
}), function() return cfg.masteryUseM1 end)
bindSync(SecCombatMastery:Dropdown({
    Title = "Mastery: Phim Skill Ket Lieu",
    Values = { "Z", "X", "C", "V", "F" },
    Value = cfgMgr.boolMapToArray(cfg.masterySkillKeys, { "Z", "X", "C", "V", "F" }),
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        if selected == nil then return end
        for k in pairs(cfg.masterySkillKeys) do cfg.masterySkillKeys[k] = false end
        for _, k in ipairs(extractDropdownItems(selected)) do
            cfg.masterySkillKeys[k] = true
        end
    end,
}), function() return cfgMgr.boolMapActiveCopy(cfg.masterySkillKeys) end)

local SecCombatBuffs = TabCombat:Section("Haki & Race Buffs")
bindSync(SecCombatBuffs:Toggle({
    Title = "Auto Buso Haki",
    Value = cfg.autoBusoEnabled,
    Callback = function(v) cfg.autoBusoEnabled = v end,
}), function() return cfg.autoBusoEnabled end)
bindSync(SecCombatBuffs:Toggle({
    Title = "Auto Observation (Haki Quan Sat)",
    Desc = "Tu bat Ken khi con song, khong bi break va chua bat",
    Value = cfg.autoObservationEnabled,
    Callback = function(v) cfg.autoObservationEnabled = v if v then tryActivateObservation(getChar()) end end,
}), function() return cfg.autoObservationEnabled end)
bindSync(SecCombatBuffs:Toggle({
    Title = "Auto Race V3",
    Value = cfg.autoRaceV3Enabled,
    Callback = function(v) cfg.autoRaceV3Enabled = v end,
}), function() return cfg.autoRaceV3Enabled end)
bindSync(SecCombatBuffs:Toggle({
    Title = "Auto Active Race V4",
    Desc = "Bat theo su kien day thanh RaceEnergy (tranh loi khi chet)",
    Value = cfg.autoActiveV4Enabled,
    Callback = function(v) cfg.autoActiveV4Enabled = v if v then tryActivateRaceV4(getChar()) end end,
}), function() return cfg.autoActiveV4Enabled end)
pcall(function() Window:SelectTab(1) end)
end

-- ---------------- TAB 3/10: PVP ----------------
if not waitLoadStage(3, 10, 0.36) then return end
do
local TabPvP = wrapFluentTab(Window:AddTab({ Title = "PvP", Icon = "crosshair" }))
local SecPvpAim = TabPvP:Section("Aimbot & Target Lock")
uiRefs.pvpStatusPara = SecPvpAim:Paragraph({
    Title = "Trang Thai Muc Tieu PvP",
    Desc = "Chua khoa muc tieu nao.",
})
bindSync(SecPvpAim:Toggle({
    Title = "Bat Aimbot / Target Lock",
    Desc = "Ho tro ca Silent Aim (khong xoay cam) lan Camera Lock (xoay cam muot)",
    Value = cfg.pvpAimEnabled,
    Callback = function(v)
        cfg.pvpAimEnabled = v
        if v and cfg.pvpAimMode == "Silent Aim" then
            ensureSilentAimHook()
        elseif not v then
            _G.J4F_SILENT_STATE.active = false
            _G.J4F_SILENT_STATE.pos = nil
        end
    end,
}), function() return cfg.pvpAimEnabled end)
bindSync(SecPvpAim:Dropdown({
    Title = "Che Do Aim",
    Values = { "Silent Aim", "Camera Lock" },
    Value = cfg.pvpAimMode,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.pvpAimMode = s
            if cfg.pvpAimEnabled and s == "Silent Aim" then
                ensureSilentAimHook()
            else
                _G.J4F_SILENT_STATE.active = false
                _G.J4F_SILENT_STATE.pos = nil
            end
        end
    end,
}), function() return cfg.pvpAimMode end)
bindSync(SecPvpAim:Dropdown({
    Title = "Uu Tien Khoa Muc Tieu (Trong FOV)",
    Desc = "Gan Chuot (mac dinh) | Nearest (gan nhan vat nhat) | Lowest Health (mau thap nhat)",
    Values = { "Gan Chuot (FOV)", "Nearest (Gan Nhat)", "Lowest Health (Mau Thap Nhat)" },
    Value = cfg.pvpTargetPriority,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.pvpTargetPriority = s
            runtime.pvpLastTargetScan = 0
        end
    end,
}), function() return cfg.pvpTargetPriority end)
local pvpTargetDropdown = SecPvpAim:Dropdown({
    Title = "Chon Muc Tieu",
    Values = getPvpPlayerNames(),
    Value = cfg.pvpTargetName,
    NoAutoSave = true,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.pvpTargetName = s
            runtime.pvpLastTargetScan = 0
        end
    end,
})

local function getPvpFilterValues(selectedSet, alwaysInclude)
    local seen = {}
    local list = {}
    local function push(name)
        if type(name) == "string" and name ~= "" and not seen[name:lower()] then
            seen[name:lower()] = true
            table.insert(list, name)
        end
    end
    if type(alwaysInclude) == "string" then push(alwaysInclude) end
    if type(selectedSet) == "table" then
        for k, v in pairs(selectedSet) do
            if v == true then push(k) end
        end
    end
    local serverNames = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then table.insert(serverNames, p.Name) end
    end
    table.sort(serverNames, function(a, b) return a:lower() < b:lower() end)
    for _, n in ipairs(serverNames) do push(n) end
    return list
end

local pvpWhitelistDropdown, pvpBlacklistDropdown
local function refreshPvpPlayerDropdowns()
    runtime.pvpDropdownDirty = false
    local fresh = getPvpPlayerNames()
    if pvpTargetDropdown then pvpTargetDropdown:Refresh(fresh) end
    local prevSync = uiRefs.syncing
    uiRefs.syncing = true
    if pvpWhitelistDropdown then
        pvpWhitelistDropdown:Refresh(getPvpFilterValues(cfg.pvpWhitelist, "Mahiru2k10"))
        pvpWhitelistDropdown:Set(cfg.pvpWhitelist)
    end
    if pvpBlacklistDropdown then
        pvpBlacklistDropdown:Refresh(getPvpFilterValues(cfg.pvpBlacklist))
        pvpBlacklistDropdown:Set(cfg.pvpBlacklist)
    end
    uiRefs.syncing = prevSync
    return fresh
end
uiRefs.refreshPvpDropdowns = refreshPvpPlayerDropdowns
uiRefs.regSync(refreshPvpPlayerDropdowns)

SecPvpAim:Button({
    Title = "Lam Moi Danh Sach Nguoi Choi",
    Callback = function()
        local fresh = refreshPvpPlayerDropdowns()
        notify("PvP", "Da cap nhat " .. math.max(#fresh - 1, 0) .. " nguoi choi.", nil, 2)
    end,
})
bindSync(SecPvpAim:Slider({
    Title = "Ban Kinh Vong FOV",
    Value = { Min = 60, Max = 800, Default = cfg.pvpFovRadius },
    Step = 10,
    Callback = function(v) cfg.pvpFovRadius = v end,
}), function() return cfg.pvpFovRadius end)
bindSync(SecPvpAim:Toggle({
    Title = "Hien Vong FOV",
    Desc = "Luon tat khi moi chay script, chi hien khi bat tay",
    Value = cfg.pvpShowFov,
    NoAutoSave = true,
    Callback = function(v) cfg.pvpShowFov = v end,
}), function() return cfg.pvpShowFov end)
bindSync(SecPvpAim:Toggle({
    Title = "Tam FOV Giua Man Hinh (Mobile)",
    Desc = "Giu vong FOV o chinh giua man hinh thay vi theo con tro chuot",
    Value = cfg.pvpFovCenter,
    Callback = function(v) cfg.pvpFovCenter = v end,
}), function() return cfg.pvpFovCenter end)
bindSync(SecPvpAim:Slider({
    Title = "Du Doan Van Toc (Prediction)",
    Desc = "Don dau huong chay doi thu (giay)",
    Value = { Min = 0.00, Max = 0.30, Default = cfg.pvpPrediction },
    Step = 0.01,
    Callback = function(v) cfg.pvpPrediction = v end,
}), function() return cfg.pvpPrediction end)
bindSync(SecPvpAim:Slider({
    Title = "Do Muot Camera Lock",
    Desc = "0.1 = sieu muot, 1.0 = khoa cung tuc thi",
    Value = { Min = 0.10, Max = 1.00, Default = cfg.pvpCamSmooth },
    Step = 0.05,
    Callback = function(v) cfg.pvpCamSmooth = v end,
}), function() return cfg.pvpCamSmooth end)

local SecPvpFilter = TabPvP:Section("Whitelist / Blacklist & Bo Loc")
bindSync(SecPvpFilter:Toggle({
    Title = "Bat Loc Whitelist / Blacklist",
    Desc = "Bat: khong aim Whitelist, uu tien aim Blacklist. Tat: bo qua ca 2 danh sach",
    Value = cfg.pvpUseFilterList,
    Callback = function(v)
        cfg.pvpUseFilterList = v
        runtime.pvpLastTargetScan = 0
    end,
}), function() return cfg.pvpUseFilterList end)
pvpWhitelistDropdown = SecPvpFilter:Dropdown({
    Title = "Whitelist (Khong Bi Aim)",
    Desc = "Chon nguoi khong bi aim (mac dinh: Mahiru2k10)",
    Values = getPvpFilterValues(cfg.pvpWhitelist, "Mahiru2k10"),
    Value = cfg.pvpWhitelist,
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        local newSet = {}
        local changedBlack = false
        for _, name in ipairs(extractDropdownItems(selected)) do
            newSet[name] = true
            if removeNameFromSet(cfg.pvpBlacklist, name) then
                changedBlack = true
            end
        end
        table.clear(cfg.pvpWhitelist)
        for k in pairs(newSet) do cfg.pvpWhitelist[k] = true end
        if changedBlack and pvpBlacklistDropdown then
            local prevSync = uiRefs.syncing
            uiRefs.syncing = true
            pvpBlacklistDropdown:Set(cfg.pvpBlacklist)
            uiRefs.syncing = prevSync
        end
        runtime.pvpLastTargetScan = 0
    end,
})
pvpBlacklistDropdown = SecPvpFilter:Dropdown({
    Title = "Blacklist (Bi Aim)",
    Desc = "Chon nguoi uu tien bi aim (bo qua Ally)",
    Values = getPvpFilterValues(cfg.pvpBlacklist),
    Value = cfg.pvpBlacklist,
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        local newSet = {}
        local changedWhite = false
        for _, name in ipairs(extractDropdownItems(selected)) do
            newSet[name] = true
            if removeNameFromSet(cfg.pvpWhitelist, name) then
                changedWhite = true
            end
        end
        table.clear(cfg.pvpBlacklist)
        for k in pairs(newSet) do cfg.pvpBlacklist[k] = true end
        if changedWhite and pvpWhitelistDropdown then
            local prevSync = uiRefs.syncing
            uiRefs.syncing = true
            pvpWhitelistDropdown:Set(cfg.pvpWhitelist)
            uiRefs.syncing = prevSync
        end
        runtime.pvpLastTargetScan = 0
    end,
})
trackConn(Players.PlayerAdded:Connect(function()
    if not state.alive then return end
    if Window and Window.Minimized then
        runtime.pvpDropdownDirty = true
    else
        task.defer(refreshPvpPlayerDropdowns)
    end
end))
trackConn(Players.PlayerRemoving:Connect(function()
    if not state.alive then return end
    if Window and Window.Minimized then
        runtime.pvpDropdownDirty = true
    else
        task.defer(refreshPvpPlayerDropdowns)
    end
end))
bindSync(SecPvpFilter:Toggle({
    Title = "Bo Qua Dong Minh / Team",
    Value = cfg.pvpIgnoreTeamAllies,
    Callback = function(v) cfg.pvpIgnoreTeamAllies = v end,
}), function() return cfg.pvpIgnoreTeamAllies end)
bindSync(SecPvpFilter:Toggle({
    Title = "Bo Qua SafeZone / Bat Tu",
    Value = cfg.pvpIgnoreSafeZone,
    Callback = function(v) cfg.pvpIgnoreSafeZone = v end,
}), function() return cfg.pvpIgnoreSafeZone end)
bindSync(SecPvpFilter:Toggle({
    Title = "Aim Ca Quai (Test Silent / Farm Skill)",
    Desc = "Bat len de khoa ca quai trong vong FOV neu khong co nguoi choi",
    Value = cfg.pvpTargetMobs,
    Callback = function(v) cfg.pvpTargetMobs = v end,
}), function() return cfg.pvpTargetMobs end)

local SecPvpSurvive = TabPvP:Section("Sinh Ton & Ho Tro PvP")
bindSync(SecPvpSurvive:Toggle({
    Title = "Sky-Evade (Tu Bay Ne Khi Mau Thap)",
    Desc = "Tu bay vot len troi khi mau tut duoi nguong, cho hoi mau roi ha xuong",
    Value = cfg.pvpSkyEvadeEnabled,
    Callback = function(v)
        cfg.pvpSkyEvadeEnabled = v
        if not v then
            runtime.pvpEvading = false
            runtime.pvpEvadeReturnPos = nil
        end
    end,
}), function() return cfg.pvpSkyEvadeEnabled end)
bindSync(SecPvpSurvive:Slider({
    Title = "% HP Kich Hoat Sky-Evade",
    Value = { Min = 10, Max = 60, Default = cfg.pvpEvadeHpPct },
    Step = 5,
    Callback = function(v) cfg.pvpEvadeHpPct = v end,
}), function() return cfg.pvpEvadeHpPct end)
bindSync(SecPvpSurvive:Slider({
    Title = "% HP Quay Lai Danh Tiep",
    Value = { Min = 40, Max = 95, Default = cfg.pvpReturnHpPct },
    Step = 5,
    Callback = function(v) cfg.pvpReturnHpPct = v end,
}), function() return cfg.pvpReturnHpPct end)
bindSync(SecPvpSurvive:Toggle({
    Title = "Spectate Muc Tieu",
    Desc = "Xem goc nhin nguoi dang khoa trong PvP",
    Value = cfg.pvpSpectateEnabled,
    Callback = function(v)
        cfg.pvpSpectateEnabled = v
        if not v then restoreSpectateCamera() end
    end,
}), function() return cfg.pvpSpectateEnabled end)
bindSync(SecPvpSurvive:Toggle({
    Title = "Auto Enable PvP",
    Desc = "Tu dong bat lai PvP neu dang bi tat",
    Value = cfg.pvpAutoEnablePvp,
    Callback = function(v) cfg.pvpAutoEnablePvp = v end,
}), function() return cfg.pvpAutoEnablePvp end)
end

-- ---------------- TAB 4/10: FARM & BOSS ----------------
if not waitLoadStage(4, 10, 0.36) then return end
do
local TabFarm = wrapFluentTab(Window:AddTab({ Title = "Farm & Boss", Icon = "skull" }))
local SecFarmCore = TabFarm:Section("Dieu Khien & Thong So Farm")
uiRefs.farmStatusPara = SecFarmCore:Paragraph({
    Title = "Trang Thai Farm",
    Desc = "Dang nghi (Idle)",
})

function uiRefs.updateFarmStatus()
    if not uiRefs.farmStatusPara then return end
    if Window and Window.Minimized then return end
    local text = "Dang nghi (Idle)"
    local activeIsland = (cfg.islandTweenEnabled["Mirage Island"] and "Mirage Island")
        or (cfg.islandTweenEnabled["Kitsune Island"] and "Kitsune Island")
        or (cfg.islandTweenEnabled["Prehistoric Island"] and "Prehistoric Island")
        or nil
    if activeIsland then
        local obj = (activeIsland == "Mirage Island" and runtime.mirage)
            or (activeIsland == "Kitsune Island" and runtime.kitsune)
            or (activeIsland == "Prehistoric Island" and runtime.prehistoric)
        text = string.format("Tween %s | Muc tieu: %s", activeIsland, (obj and obj.Parent and obj.Name) or "Dang tim dao...")
    elseif cfg.autoChestMirage then
        local targetName = (runtime.chestTarget and runtime.chestTarget.Parent and runtime.chestTarget.Parent.Name)
            or (runtime.mirage and "Dang tim ruong..." or "Dang cho Mirage...")
        text = "Auto Chest Mirage | Muc tieu: " .. targetName
    elseif cfg.autoEliteBossEnabled and runtime.autoEliteTarget and runtime.autoEliteTarget.Parent then
        text = "Auto Elite Boss | Muc tieu: " .. runtime.autoEliteTarget.Name
    elseif runtime.extStatusLabel then
        text = runtime.extStatusLabel
    elseif cfg.autoBossEnabled then
        local targetName = (runtime.autoBossTarget and runtime.autoBossTarget.Parent and runtime.autoBossTarget.Name) or "Dang cho Boss..."
        text = "Auto Boss | Muc tieu: " .. targetName
    elseif cfg.autoFarmBonesEnabled then
        local targetName = (runtime.autoBoneTarget and runtime.autoBoneTarget.Parent and runtime.autoBoneTarget.Name) or runtime.farmPatrolLabel or "Dang tim quai..."
        text = runtime.autoBoneTarget and ("Auto Farm Bones | Muc tieu: " .. targetName) or targetName
    elseif cfg.autoEctoplasmEnabled then
        local targetName = (runtime.autoEctoplasmTarget and runtime.autoEctoplasmTarget.Parent and runtime.autoEctoplasmTarget.Name) or runtime.farmPatrolLabel or "Dang tim quai Haunted Ship..."
        text = runtime.autoEctoplasmTarget and ("Auto Ectoplasm | Muc tieu: " .. targetName) or targetName
    elseif cfg.autoKatakuriEnabled then
        local targetName = (runtime.autoKatakuriTarget and runtime.autoKatakuriTarget.Parent and runtime.autoKatakuriTarget.Name) or runtime.farmPatrolLabel or "Dang tim quai..."
        text = runtime.autoKatakuriTarget and ("Auto Katakuri | Muc tieu: " .. targetName) or targetName
    elseif cfg.autoRaidEnabled then
        local targetName = (runtime.autoRaidTarget and runtime.autoRaidTarget.Parent and runtime.autoRaidTarget.Name) or "Dang cho tran Raid..."
        text = "Auto Raid | Muc tieu: " .. targetName
    elseif cfg.autoDungeonEnabled then
        local targetName = (runtime.autoDungeonTarget and runtime.autoDungeonTarget.Parent and runtime.autoDungeonTarget.Name) or "Dang tim quai/portal..."
        text = "Auto Dungeon | Muc tieu: " .. targetName
    elseif cfg.autoEliteBossEnabled then
        text = "Auto Elite Boss | Dang cho Diablo / Deandre / Urban..."
    end

    if text ~= runtime.lastFarmStatusText then
        runtime.lastFarmStatusText = text
        pcall(function() uiRefs.farmStatusPara:SetDesc(text) end)
    end
end

function uiRefs.stopAllFarm()
    cfg.autoEliteBossEnabled = false
    cfg.autoQuestEliteEnabled = false
    cfg.autoBossEnabled = false
    cfg.autoFarmBonesEnabled = false
    cfg.autoEctoplasmEnabled = false
    cfg.autoKatakuriEnabled = false
    cfg.autoRaidEnabled = false
    cfg.autoDungeonEnabled = false
    cfg.autoChestMirage = false
    cfg.autoMaterialEnabled = false
    cfg.autoChestAllMap = false
    cfg.autoKitsuneEmberEnabled = false
    cfg.autoPrehistoricEnabled = false
    cfg.autoIndraEnabled = false
    cfg.autoSoulReaperEnabled = false
    cfg.autoTyrantEnabled = false
    cfg.autoDragonHunterEnabled = false
    cfg.autoYamaPullEnabled = false
    cfg.autoTushitaEnabled = false
    cfg.autoCdkHelperEnabled = false
    cfg.autoSoulGuitarEnabled = false
    cfg.autoRaceV2Enabled = false
    cfg.autoRaceV3QuestEnabled = false
    cfg.autoMirageGearEnabled = false
    cfg.autoSeaEventEnabled = false
    cfg.autoSharkAnchorEnabled = false
    cfg.autoBerryEnabled = false
    cfg.autoPirateRaidEnabled = false
    cfg.autoFactoryEnabled = false
    cfg.autoTrialV4Enabled = false
    cfg.autoBlazeEmberEnabled = false
    cfg.autoDojoTrainerEnabled = false
    cfg.autoDragonTalonV2Enabled = false
    cfg.autoDracoUpgradeEnabled = false
    cfg.autoGrabFruitEnabled = false
    cfg.autoBossSwordEnabled = false
    cfg.autoFishingEnabled = false
    for k in pairs(cfg.islandTweenEnabled) do
        cfg.islandTweenEnabled[k] = false
    end

    runtime.autoEliteTarget = nil
    runtime.lastEliteMissingTime = 0
    runtime.extMoveModel = nil
    runtime.extMovePos = nil
    runtime.extStatusLabel = nil
    runtime.seaEventTargetActive = false
    if runtime.seaEventBoatDriving then
        releaseBoat()
        runtime.seaEventBoatDriving = false
    end
    features.syncBlazeEmberConn()
    features.syncFishingConn()
    features.stopSmartTeleport()
    runtime.allChestTarget = nil
    runtime.allChestTargetSince = 0
    runtime.autoBossTarget = nil
    runtime.autoBoneTarget = nil
    runtime.autoEctoplasmTarget = nil
    runtime.autoKatakuriTarget = nil
    runtime.farmPatrolPos = nil
    runtime.farmPatrolLabel = nil
    runtime.autoRaidTarget = nil
    runtime.autoDungeonTarget = nil
    runtime.chestTarget = nil
    runtime.chestTargetSince = 0
    runtime.lastBossDeadTime = 0
    runtime.raidIslandEmptySince = 0
    runtime.raidLaneX = nil
    table.clear(runtime.clearedRaidIslands)
    releaseAllBroughtMobs()

    local prevSync = uiRefs.syncing
    uiRefs.syncing = true
    local stopToggleKeys = {
        "autoEliteBossToggle", "autoQuestEliteToggle", "autoBossToggle", "autoFarmBonesToggle", "autoEctoplasmToggle",
        "autoKatakuriToggle", "autoRaidToggle", "autoDungeonToggle", "autoChestMirageToggle",
        "autoMaterialToggle", "autoChestAllToggle", "autoKitsuneToggle", "autoPrehistoricToggle",
        "autoIndraToggle", "autoSoulReaperToggle", "autoTyrantToggle", "autoDragonHunterToggle",
        "autoYamaToggle", "autoTushitaToggle", "autoCdkToggle", "autoSoulGuitarToggle",
        "autoRaceV2Toggle", "autoRaceV3Toggle", "autoMirageGearToggle",
        "autoSeaEventToggle", "autoSharkAnchorToggle", "autoBerryToggle",
        "autoPirateRaidToggle", "autoFactoryToggle", "autoTrialV4Toggle",
        "autoBlazeEmberToggle", "autoDojoTrainerToggle", "autoDragonTalonV2Toggle", "autoDracoUpgradeToggle",
        "autoGrabFruitToggle", "autoBossSwordToggle", "autoFishingToggle",
    }
    for _, key in ipairs(stopToggleKeys) do
        local tog = uiRefs[key]
        if tog and tog.Set then tog:Set(false) end
    end
    for _, tog in pairs(uiRefs.islandTweenToggles) do
        if tog and tog.Set then tog:Set(false) end
    end
    uiRefs.syncing = prevSync

    cfgMgr.scheduleSave()
    uiRefs.updateFarmStatus()
    updateEliteStatus()
    notify("Auto Farm", "Da dung toan bo Auto Farm (giu nguyen PvP/ESP/Settings).", nil, 2.5)
end

SecFarmCore:Button({
    Title = "Dung Moi Auto Farm",
    Desc = "Tat nhanh Elite, Boss, Bones, Katakuri, Raid, Dungeon, Chest Mirage va Tween Dao",
    Callback = uiRefs.stopAllFarm,
})
bindSync(SecFarmCore:Slider({
    Title = "Do Cao Bay Tren Dau Quai",
    Value = { Min = 5, Max = 60, Default = cfg.farmHeight },
    Step = 1,
    Callback = function(v) cfg.farmHeight = v end,
}), function() return cfg.farmHeight end)
local syncingTweenSlider = false
function uiRefs.setUnifiedTweenSpeed(v, sourceSlider)
    if syncingTweenSlider then return end
    local n = tonumber(v)
    if not n then return end
    cfg.tweenSpeed = n
    syncingTweenSlider = true
    if uiRefs.farmTweenSlider and uiRefs.farmTweenSlider ~= sourceSlider and uiRefs.farmTweenSlider.Set then
        pcall(function() uiRefs.farmTweenSlider:Set(n) end)
    end
    if uiRefs.islandTweenSlider and uiRefs.islandTweenSlider ~= sourceSlider and uiRefs.islandTweenSlider.Set then
        pcall(function() uiRefs.islandTweenSlider:Set(n) end)
    end
    syncingTweenSlider = false
end
uiRefs.farmTweenSlider = bindSync(SecFarmCore:Slider({
    Title = "Toc Do Tween (Dung Chung Toan Hub)",
    Value = { Min = 100, Max = 600, Default = cfg.tweenSpeed },
    Step = 10,
    Callback = function(v) uiRefs.setUnifiedTweenSpeed(v, uiRefs.farmTweenSlider) end,
}), function() return cfg.tweenSpeed end)
bindSync(SecFarmCore:Toggle({
    Title = "Bring Mob (Gom Quai Khi Farm)",
    Desc = "Giu quai mem (khong Anchor) chi khi client giu Network Ownership, tu nha khi ra xa",
    Value = cfg.bringMobEnabled,
    Callback = function(v)
        cfg.bringMobEnabled = v
        if not v then releaseAllBroughtMobs() end
    end,
}), function() return cfg.bringMobEnabled end)
bindSync(SecFarmCore:Slider({
    Title = "Pham Vi Gom Quai",
    Value = { Min = 80, Max = 600, Default = cfg.bringMobRadius },
    Step = 10,
    Callback = function(v) cfg.bringMobRadius = v end,
}), function() return cfg.bringMobRadius end)

local SecFarmElite = TabFarm:Section("Elite Hunter (Diablo / Deandre / Urban)")
uiRefs.eliteStatusPara = SecFarmElite:Paragraph({
    Title = "Trang Thai Elite Hunter",
    Desc = "Tien do: ... | Boss: Chua quet | Quest: Chua nhan",
})
uiRefs.autoQuestEliteToggle = bindSync(SecFarmElite:Toggle({
    Title = "Auto Quest Elite Boss",
    Desc = "Tu dong nhan nhiem vu Elite Hunter (Sea 3) tu xa khi co Elite Boss spawn",
    Value = cfg.autoQuestEliteEnabled,
    Callback = function(v)
        cfg.autoQuestEliteEnabled = v
        if v then
            task.spawn(function()
                refreshEliteProgress(true)
                local elite = findLiveEliteBoss()
                tryAcceptEliteQuest(elite ~= nil)
            end)
        end
        updateEliteStatus()
    end,
}), function() return cfg.autoQuestEliteEnabled end)
uiRefs.autoEliteBossToggle = bindSync(SecFarmElite:Toggle({
    Title = "Auto Elite Boss",
    Desc = "Tu tim (ca Enemies & ReplicatedStorage) va bay den danh Diablo / Deandre / Urban (uu tien cao hon Farm thuong)",
    Value = cfg.autoEliteBossEnabled,
    Callback = function(v)
        cfg.autoEliteBossEnabled = v
        if v then
            task.spawn(function() refreshEliteProgress(true) end)
        else
            runtime.autoEliteTarget = nil
            runtime.lastEliteMissingTime = 0
        end
        uiRefs.updateFarmStatus()
        updateEliteStatus()
    end,
}), function() return cfg.autoEliteBossEnabled end)
bindSync(SecFarmElite:Toggle({
    Title = "Auto Hop Neu Khong Co Elite Boss",
    Desc = "Tu hop server sau 6s neu server hien tai khong co Diablo / Deandre / Urban",
    Value = cfg.autoEliteHopEnabled,
    Callback = function(v)
        cfg.autoEliteHopEnabled = v
        if not v then runtime.lastEliteMissingTime = 0 end
    end,
}), function() return cfg.autoEliteHopEnabled end)
SecFarmElite:Button({
    Title = "Kiem Tra Tien Do Elite (Yama 30/30)",
    Callback = function()
        task.spawn(function()
            refreshEliteProgress(true)
            local elite = findLiveEliteBoss()
            runtime.liveEliteName = elite and elite.Name or nil
            updateEliteStatus()
            notify(
                "Elite Hunter",
                string.format("Tien do: %s/30 | Boss hien tai: %s", tostring(runtime.eliteProgress or "?"), runtime.liveEliteName or "Khong co"),
                nil,
                3
            )
        end)
    end,
})

local SecFarmBoss = TabFarm:Section("Auto Farm Boss")
local function collectBossNames()
    local list, seen = {}, {}
    local spawns = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("EnemySpawns")
    if spawns then
        for _, v in ipairs(spawns:GetChildren()) do
            if v.Name:find("%[Boss%]") and not seen[v.Name] then
                seen[v.Name] = true
                table.insert(list, v.Name)
            end
        end
    end
    table.sort(list)
    if #list == 0 then table.insert(list, "(Chua thay Boss spawn trong Sea nay)") end
    return list
end
uiRefs.autoBossToggle = bindSync(SecFarmBoss:Toggle({
    Title = "Auto Farm Boss",
    Value = cfg.autoBossEnabled,
    Callback = function(v) cfg.autoBossEnabled = v if not v then runtime.autoBossTarget = nil end uiRefs.updateFarmStatus() end,
}), function() return cfg.autoBossEnabled end)
bindSync(SecFarmBoss:Toggle({
    Title = "Auto Hop Neu Het Boss",
    Value = cfg.autoBossHopEnabled,
    Callback = function(v) cfg.autoBossHopEnabled = v end,
}), function() return cfg.autoBossHopEnabled end)
bindSync(SecFarmBoss:Toggle({
    Title = "Chi Farm Boss Da Chon",
    Value = cfg.customBossEnabled,
    Callback = function(v) cfg.customBossEnabled = v end,
}), function() return cfg.customBossEnabled end)
local bossDropdown = bindSync(SecFarmBoss:Dropdown({
    Title = "Chon Danh Sach Boss",
    Values = collectBossNames(),
    Value = cfgMgr.boolMapToArray(cfg.selectedBosses),
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        if selected == nil then return end
        table.clear(cfg.selectedBosses)
        for _, name in ipairs(extractDropdownItems(selected)) do
            cfg.selectedBosses[name] = true
        end
    end,
}), function() return cfgMgr.boolMapActiveCopy(cfg.selectedBosses) end)
SecFarmBoss:Button({
    Title = "Lam Moi Danh Sach Boss",
    Desc = "Quet lai Boss tu EnemySpawns va giu nguyen cac Boss da tick",
    Callback = function()
        local fresh = collectBossNames()
        if bossDropdown then
            local prevSync = uiRefs.syncing
            uiRefs.syncing = true
            if bossDropdown.Refresh then
                pcall(function() bossDropdown:Refresh(fresh) end)
            elseif bossDropdown.SetValues then
                pcall(function() bossDropdown:SetValues(fresh) end)
            end
            pcall(function() bossDropdown:Set(cfgMgr.boolMapActiveCopy(cfg.selectedBosses)) end)
            uiRefs.syncing = prevSync
        end
        notify("Boss Scanner", "Da quet thay " .. #fresh .. " Boss.", "refresh-cw")
    end,
})

local SecFarmEventBoss = TabFarm:Section("Boss Su Kien & Dragon Hunter (C1 / C2 / C3)")
uiRefs.autoIndraToggle = bindSync(SecFarmEventBoss:Toggle({
    Title = "Auto Rip_Indra (Tu Dat God's Chalice & Danh)",
    Desc = "Co Chalice tu bay dat len be Castle; khi rip_indra spawn tu bay den danh",
    Value = cfg.autoIndraEnabled,
    Callback = function(v) cfg.autoIndraEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoIndraEnabled end)
uiRefs.autoSoulReaperToggle = bindSync(SecFarmEventBoss:Toggle({
    Title = "Auto Soul Reaper (Tu Dat Hallow Essence & Danh)",
    Desc = "Co Hallow Essence tu dat tai Haunted Castle; khi Soul Reaper spawn tu bay den danh",
    Value = cfg.autoSoulReaperEnabled,
    Callback = function(v) cfg.autoSoulReaperEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoSoulReaperEnabled end)
uiRefs.autoTyrantToggle = bindSync(SecFarmEventBoss:Toggle({
    Title = "Auto Tyrant of the Skies (Tiki Outpost)",
    Desc = "Tu farm quai Tiki nap 4 Eyes va bay danh Tyrant of the Skies khi spawn",
    Value = cfg.autoTyrantEnabled,
    Callback = function(v) cfg.autoTyrantEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoTyrantEnabled end)
uiRefs.autoDragonHunterToggle = bindSync(SecFarmEventBoss:Toggle({
    Title = "Auto Dragon Hunter Quest (Hydra - Bo Belt)",
    Desc = "Tu nhan quest Dragon Hunter (RF/DragonHunter), danh quai Hydra & nhat Blaze Ember (khong lam Dojo Belt)",
    Value = cfg.autoDragonHunterEnabled,
    Callback = function(v) cfg.autoDragonHunterEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoDragonHunterEnabled end)

local SecFarmMatChest = TabFarm:Section("Materials & Farm Ruong Toan Map (A3 / A4)")
bindSync(SecFarmMatChest:Dropdown({
    Title = "Chon Nguyen Lieu (Materials)",
    Values = features.MATERIAL_LIST,
    Value = cfg.selectedMaterial,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedMaterial = s end
    end,
}), function() return cfg.selectedMaterial end)
uiRefs.autoMaterialToggle = bindSync(SecFarmMatChest:Toggle({
    Title = "Auto Farm Materials Da Chon",
    Desc = "Tu bay den dung bai quai cua nguyen lieu da chon (ho tro ca Sea 1 / 2 / 3)",
    Value = cfg.autoMaterialEnabled,
    Callback = function(v) cfg.autoMaterialEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoMaterialEnabled end)
uiRefs.autoChestAllToggle = bindSync(SecFarmMatChest:Toggle({
    Title = "Auto Farm Chest Toan Map (Beli / Chalice / Fist)",
    Desc = "Quet ca ChestModels lan _ChestTagged toan map",
    Value = cfg.autoChestAllMap,
    Callback = function(v)
        cfg.autoChestAllMap = v
        if not v then
            runtime.allChestTarget = nil
            runtime.allChestTargetSince = 0
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoChestAllMap end)
bindSync(SecFarmMatChest:Dropdown({
    Title = "Kieu Nhat Ruong Toan Map",
    Values = { "Tween", "TP" },
    Value = cfg.autoChestAllStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.autoChestAllStyle = s end
    end,
}), function() return cfg.autoChestAllStyle end)
bindSync(SecFarmMatChest:Toggle({
    Title = "Tu Dung Khi Nhat God's Chalice / Fist of Darkness",
    Desc = "Tu dong tat Auto Chest ngay lap tuc va bao thong bao de khong mat do hiem",
    Value = cfg.autoChestStopSpecial,
    Callback = function(v) cfg.autoChestStopSpecial = v end,
}), function() return cfg.autoChestStopSpecial end)

local SecFarmKata = TabFarm:Section("Katakuri / Bones / Ectoplasm (Haunted Ship)")
uiRefs.autoKatakuriToggle = bindSync(SecFarmKata:Toggle({
    Title = "Auto Farm Katakuri / Dough King",
    Value = cfg.autoKatakuriEnabled,
    Callback = function(v)
        cfg.autoKatakuriEnabled = v
        if not v then
            runtime.autoKatakuriTarget = nil
            features.resetPatrol("katakuri")
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoKatakuriEnabled end)
bindSync(SecFarmKata:Toggle({
    Title = "Auto Spawn Katakuri V1",
    Value = cfg.autoSpawnKatakuri,
    Callback = function(v) cfg.autoSpawnKatakuri = v end,
}), function() return cfg.autoSpawnKatakuri end)
uiRefs.autoFarmBonesToggle = bindSync(SecFarmKata:Toggle({
    Title = "Auto Farm Bones (Xuong)",
    Value = cfg.autoFarmBonesEnabled,
    Callback = function(v)
        cfg.autoFarmBonesEnabled = v
        if not v then
            runtime.autoBoneTarget = nil
            features.resetPatrol("bones")
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoFarmBonesEnabled end)
bindSync(SecFarmKata:Toggle({
    Title = "Auto Doi Bones (Random Surprise)",
    Value = cfg.autoTradeBonesEnabled,
    Callback = function(v) cfg.autoTradeBonesEnabled = v end,
}), function() return cfg.autoTradeBonesEnabled end)
uiRefs.autoEctoplasmToggle = bindSync(SecFarmKata:Toggle({
    Title = "Auto Farm Ectoplasm (Haunted Ship - Sea 2)",
    Desc = "Tu vao Haunted Ship & diet sach toan bo quai tren thuyen ma (Deckhand / Engineer / Steward / Officer / Cursed Captain)",
    Value = cfg.autoEctoplasmEnabled,
    Callback = function(v)
        cfg.autoEctoplasmEnabled = v
        if not v then
            runtime.autoEctoplasmTarget = nil
            features.resetPatrol("ectoplasm")
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoEctoplasmEnabled end)

local SecFarmServerEv = TabFarm:Section("Su Kien Server: Pirate Raid & Factory (F3)")
uiRefs.autoPirateRaidToggle = bindSync(SecFarmServerEv:Toggle({
    Title = "Auto Pirate Raid (Castle on the Sea - Sea 3)",
    Desc = "Co hai tac cong Castle tu uu tien bay ve don sach lay Trai Ac Quy free roi farm tiep",
    Value = cfg.autoPirateRaidEnabled,
    Callback = function(v)
        cfg.autoPirateRaidEnabled = v
        if not v then runtime.pirateRaidLastSeen = 0 end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoPirateRaidEnabled end)
uiRefs.autoFactoryToggle = bindSync(SecFarmServerEv:Toggle({
    Title = "Auto Factory / Core (Sea 2)",
    Desc = "Nha May mo cua tu uu tien bay ve pha Core lay Trai Ac Quy free",
    Value = cfg.autoFactoryEnabled,
    Callback = function(v) cfg.autoFactoryEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoFactoryEnabled end)

local SecFarmRaid = TabFarm:Section("Raid & Dungeon")
uiRefs.autoRaidToggle = bindSync(SecFarmRaid:Toggle({
    Title = "Auto Raid",
    Desc = "Chi danh dao gan nhat, xong 5 dao bi da ve spawn tu ngung bay va tu danh lai khi vao tran moi",
    Value = cfg.autoRaidEnabled,
    Callback = function(v)
        cfg.autoRaidEnabled = v
        runtime.raidIslandEmptySince = 0
        runtime.raidLaneX = nil
        table.clear(runtime.clearedRaidIslands)
        if not v then runtime.autoRaidTarget = nil end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoRaidEnabled end)
uiRefs.autoDungeonToggle = bindSync(SecFarmRaid:Toggle({
    Title = "Auto Dungeon",
    Value = cfg.autoDungeonEnabled,
    Callback = function(v)
        cfg.autoDungeonEnabled = v
        if not v then runtime.autoDungeonTarget = nil end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoDungeonEnabled end)
end

-- ---------------- TAB 5/10: ISLANDS & TRIAL ----------------
if not waitLoadStage(5, 10, 0.36) then return end
do
local TabIslands = wrapFluentTab(Window:AddTab({ Title = "Islands & Trial", Icon = "compass" }))
local SecIslSecret = TabIslands:Section("Secret Islands (ESP & Tween)")
uiRefs.islandTweenSlider = bindSync(SecIslSecret:Slider({
    Title = "Toc Do Tween (Dung Chung Toan Hub)",
    Value = { Min = 100, Max = 600, Default = cfg.tweenSpeed },
    Step = 10,
    Callback = function(v) uiRefs.setUnifiedTweenSpeed(v, uiRefs.islandTweenSlider) end,
}), function() return cfg.tweenSpeed end)
bindSync(SecIslSecret:Toggle({
    Title = "Mirage Island ESP",
    Value = cfg.islandEspList["Mirage Island"],
    Callback = function(v) cfg.islandEspList["Mirage Island"] = v end,
}), function() return cfg.islandEspList["Mirage Island"] end)
bindSync(SecIslSecret:Toggle({
    Title = "Kitsune Island ESP",
    Value = cfg.islandEspList["Kitsune Island"],
    Callback = function(v) cfg.islandEspList["Kitsune Island"] = v end,
}), function() return cfg.islandEspList["Kitsune Island"] end)
bindSync(SecIslSecret:Toggle({
    Title = "Prehistoric Island ESP",
    Value = cfg.islandEspList["Prehistoric Island"],
    Callback = function(v) cfg.islandEspList["Prehistoric Island"] = v end,
}), function() return cfg.islandEspList["Prehistoric Island"] end)
uiRefs.islandTweenToggles["Mirage Island"] = bindSync(SecIslSecret:Toggle({
    Title = "Tween Mirage Island",
    Value = cfg.islandTweenEnabled["Mirage Island"],
    Callback = function(v) cfg.islandTweenEnabled["Mirage Island"] = v uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Mirage Island"] end)
uiRefs.islandTweenToggles["Kitsune Island"] = bindSync(SecIslSecret:Toggle({
    Title = "Tween Kitsune Island",
    Value = cfg.islandTweenEnabled["Kitsune Island"],
    Callback = function(v) cfg.islandTweenEnabled["Kitsune Island"] = v uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Kitsune Island"] end)
uiRefs.islandTweenToggles["Prehistoric Island"] = bindSync(SecIslSecret:Toggle({
    Title = "Tween Prehistoric Island",
    Value = cfg.islandTweenEnabled["Prehistoric Island"],
    Callback = function(v) cfg.islandTweenEnabled["Prehistoric Island"] = v uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Prehistoric Island"] end)

local SecIslEvents = TabIslands:Section("Kitsune Shrine & Prehistoric Volcano (B5 / B6)")
uiRefs.autoKitsuneToggle = bindSync(SecIslEvents:Toggle({
    Title = "Auto Kitsune Azure Ember",
    Desc = "Tu bay nhat Azure Ember khi Kitsune Island spawn",
    Value = cfg.autoKitsuneEmberEnabled,
    Callback = function(v) cfg.autoKitsuneEmberEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoKitsuneEmberEnabled end)
bindSync(SecIslEvents:Toggle({
    Title = "Auto Trade Tai Kitsune Shrine",
    Desc = "Du so Ember toi thieu se tu bay ve Shrine doi qua",
    Value = cfg.autoKitsuneTradeEnabled,
    Callback = function(v) cfg.autoKitsuneTradeEnabled = v end,
}), function() return cfg.autoKitsuneTradeEnabled end)
bindSync(SecIslEvents:Slider({
    Title = "So Azure Ember Toi Thieu De Trade",
    Value = { Min = 10, Max = 25, Default = cfg.kitsuneTradeMin },
    Step = 1,
    Callback = function(v) cfg.kitsuneTradeMin = math.floor(v + 0.5) end,
}), function() return cfg.kitsuneTradeMin end)
uiRefs.autoPrehistoricToggle = bindSync(SecIslEvents:Toggle({
    Title = "Auto Prehistoric Volcano (Va Nut + Lava Golem)",
    Desc = "Tu va vet nut nui lua (Volcano Pressure), danh Lava Golem bao ve di tich",
    Value = cfg.autoPrehistoricEnabled,
    Callback = function(v) cfg.autoPrehistoricEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoPrehistoricEnabled end)
bindSync(SecIslEvents:Toggle({
    Title = "Tu Nhat Dragon Egg & Dinosaur Bones",
    Value = cfg.autoCollectDragonEgg,
    Callback = function(v) cfg.autoCollectDragonEgg = v end,
}), function() return cfg.autoCollectDragonEgg end)

local SecIslChest = TabIslands:Section("Mirage Chest")
uiRefs.autoChestMirageToggle = bindSync(SecIslChest:Toggle({
    Title = "Auto Chest Mirage (Fix do cao)",
    Value = cfg.autoChestMirage,
    Callback = function(v)
        cfg.autoChestMirage = v
        if not v then
            runtime.chestTarget = nil
            runtime.chestTargetSince = 0
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoChestMirage end)
bindSync(SecIslChest:Dropdown({
    Title = "Chest Style",
    Values = { "Tween", "TP" },
    Value = cfg.autoChestStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.autoChestStyle = s end
    end,
}), function() return cfg.autoChestStyle end)
bindSync(SecIslChest:Dropdown({
    Title = "Loai Ruong Mirage",
    Values = { "All", "Fragment", "Mirage" },
    Value = cfg.autoChestType,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.autoChestType = s end
    end,
}), function() return cfg.autoChestType end)

local SecIslRace = TabIslands:Section("Race V2 / V3 & Mirage Blue Gear (C6)")
uiRefs.moonStatusPara = SecIslRace:Paragraph({
    Title = "Trang Thai Mat Trang (Full Moon)",
    Desc = "Dang kiem tra pha mat trang...",
})
bindSync(SecIslRace:Toggle({
    Title = "Mirage Blue Gear ESP",
    Desc = "Hien vi tri Blue Gear tren dao Mirage",
    Value = cfg.mirageGearEspEnabled,
    Callback = function(v)
        cfg.mirageGearEspEnabled = v
        features.updateMirageGearESP()
    end,
}), function() return cfg.mirageGearEspEnabled end)
uiRefs.autoMirageGearToggle = bindSync(SecIslRace:Toggle({
    Title = "Auto Mirage Blue Gear (Nhin Trang + V3 + Nhat)",
    Desc = "Bay len dinh Mirage, quay camera nhin len trang, bat V3 va bay nhat Blue Gear",
    Value = cfg.autoMirageGearEnabled,
    Callback = function(v) cfg.autoMirageGearEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoMirageGearEnabled end)
bindSync(SecIslRace:Toggle({
    Title = "Flower ESP (Hoa Do / Xanh / Vang V2)",
    Value = cfg.flowerEspEnabled,
    Callback = function(v)
        cfg.flowerEspEnabled = v
        features.updateFlowerESP()
    end,
}), function() return cfg.flowerEspEnabled end)
uiRefs.autoRaceV2Toggle = bindSync(SecIslRace:Toggle({
    Title = "Auto Race V2 (Alchemist + Nhat Hoa)",
    Desc = "Tu nhan quest Alchemist, nhat Hoa Xanh/Do va farm Swan Pirate lay Hoa Vang",
    Value = cfg.autoRaceV2Enabled,
    Callback = function(v) cfg.autoRaceV2Enabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoRaceV2Enabled end)
uiRefs.autoRaceV3Toggle = bindSync(SecIslRace:Toggle({
    Title = "Auto Race V3 Quest (Arowe)",
    Desc = "Tu nhan & hoan thanh quest Arowe (ho tro san Diamond/Jeremy/Fajita cho Human V3)",
    Value = cfg.autoRaceV3QuestEnabled,
    Callback = function(v) cfg.autoRaceV3QuestEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoRaceV3QuestEnabled end)

local SecIslTrial = TabIslands:Section("Race V4 & Trial (R1)")
bindSync(SecIslTrial:Dropdown({
    Title = "Chon Toc Cho Auto Trial V4",
    Desc = "Mac dinh tu nhan dien toc hien tai cua ban, hoac chon tay trong 7 toc",
    Values = { "Auto Theo Toc Hien Tai", "Human", "Mink", "Shark", "Angel", "Ghoul", "Cyborg", "Draco" },
    Value = cfg.trialV4RaceMode,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.trialV4RaceMode = s end
    end,
}), function() return cfg.trialV4RaceMode end)
uiRefs.autoTrialV4Toggle = bindSync(SecIslTrial:Toggle({
    Title = "Auto Hoan Thanh Ai Trial V4 (7 Toc)",
    Desc = "Chi kich hoat khi ban da vao ben trong phong Trial (Human/Mink/Shark/Angel/Ghoul/Cyborg/Draco)",
    Value = cfg.autoTrialV4Enabled,
    Callback = function(v) cfg.autoTrialV4Enabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoTrialV4Enabled end)
bindSync(SecIslTrial:Toggle({
    Title = "Auto Upgrade Race (V4 Gear)",
    Value = cfg.autoUpgradeRaceEnabled,
    Callback = function(v) cfg.autoUpgradeRaceEnabled = v end,
}), function() return cfg.autoUpgradeRaceEnabled end)

local function startTrialGlide(targetPos, portalPos)
    runtime.trialGlideToken = (runtime.trialGlideToken or 0) + 1
    local myToken = runtime.trialGlideToken
    runtime.manualTrialGlide = true
    task.spawn(function()
        if portalPos then
            local hrp = getHRP()
            local commF = getCommF()
            if hrp and commF then
                local curDist = (hrp.Position - targetPos).Magnitude
                local portalDist = (portalPos - targetPos).Magnitude
                if curDist > portalDist + 1500 then
                    pcall(function() commF:InvokeServer("requestEntrance", portalPos) end)
                    task.wait(0.8)
                end
            end
        end
        if not state.alive or runtime.trialGlideToken ~= myToken then return end
        glideToPosition(targetPos, nil, function()
            return not runtime.manualTrialGlide or runtime.trialGlideToken ~= myToken
        end)
        if runtime.trialGlideToken == myToken then
            runtime.manualTrialGlide = false
        end
    end)
end

SecIslTrial:Button({
    Title = "Bay Len Dinh Great Tree",
    Callback = function()
        startTrialGlide(Vector3.new(3035, 2281, -7328), Vector3.new(-5075.5, 314.5, -3150.0))
    end,
})
SecIslTrial:Button({
    Title = "Bay Toi Ancient One",
    Callback = function()
        startTrialGlide(Vector3.new(28974.22, 14878.98, -119.07))
    end,
})
SecIslTrial:Button({
    Title = "Bay Toi Clocks",
    Callback = function()
        startTrialGlide(Vector3.new(29560.44, 15090.96, -86.41))
    end,
})
SecIslTrial:Button({
    Title = "Dung Bay Thu Cong (Stop Glide)",
    Callback = function()
        runtime.trialGlideToken = (runtime.trialGlideToken or 0) + 1
        runtime.manualTrialGlide = false
        ensureAntiGravity(getHRP(), false)
        setNoClip(false)
    end,
})

local SecIslDojo = TabIslands:Section("Blaze Ember, Dragon Dojo & Toc Draco (R3)")
uiRefs.autoBlazeEmberToggle = bindSync(SecIslDojo:Toggle({
    Title = "Auto Lum Cuc Lua (Blaze Ember - Doc Lap)",
    Desc = "Bat su kien DragonDojoEmber + quet cuc lua roi o Hydra va tu lum ngay lap tuc",
    Value = cfg.autoBlazeEmberEnabled,
    Callback = function(v)
        cfg.autoBlazeEmberEnabled = v
        features.syncBlazeEmberConn()
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoBlazeEmberEnabled end)
bindSync(SecIslDojo:Dropdown({
    Title = "Kieu Lum Blaze Ember",
    Values = { "Tween", "TP" },
    Value = cfg.blazeEmberStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.blazeEmberStyle = s end
    end,
}), function() return cfg.blazeEmberStyle end)
uiRefs.autoDojoTrainerToggle = bindSync(SecIslDojo:Toggle({
    Title = "Auto Nhan & Tra Quest Dojo Trainer",
    Desc = "Tu bay toi Dojo Trainer (Hydra) nhan va tra nhiem vu Belt/Dojo",
    Value = cfg.autoDojoTrainerEnabled,
    Callback = function(v) cfg.autoDojoTrainerEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoDojoTrainerEnabled end)
uiRefs.autoDragonTalonV2Toggle = bindSync(SecIslDojo:Toggle({
    Title = "Auto Nang Cap Dragon Talon V2",
    Desc = "Tu giao tiep voi Dragon Talon Sage (Uzoth) khi du dieu kien",
    Value = cfg.autoDragonTalonV2Enabled,
    Callback = function(v) cfg.autoDragonTalonV2Enabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoDragonTalonV2Enabled end)
bindSync(SecIslDojo:Dropdown({
    Title = "Nhanh Gear Toc Draco",
    Values = { "Alpha", "Omega" },
    Value = cfg.dracoGearBranch,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.dracoGearBranch = s end
    end,
}), function() return cfg.dracoGearBranch end)
uiRefs.autoDracoUpgradeToggle = bindSync(SecIslDojo:Toggle({
    Title = "Auto Nang Gear Toc Draco (TempleClock)",
    Desc = "Tu gan diem Gear (Alpha Thorn Mail / Omega Cometic Field) cho toc Draco",
    Value = cfg.autoDracoUpgradeEnabled,
    Callback = function(v) cfg.autoDracoUpgradeEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoDracoUpgradeEnabled end)

local SecIslWeapons = TabIslands:Section("Vu Khi Hiem: CDK / Yama / Tushita / Soul Guitar (C4)")
uiRefs.autoYamaToggle = bindSync(SecIslWeapons:Toggle({
    Title = "Auto Pull Yama (Du 30 Elite)",
    Desc = "Kiem tra du 30 Elite roi tu bay xuong phong bi mat Hydra rut Yama",
    Value = cfg.autoYamaPullEnabled,
    Callback = function(v) cfg.autoYamaPullEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoYamaPullEnabled end)
uiRefs.autoTushitaToggle = bindSync(SecIslWeapons:Toggle({
    Title = "Auto Tushita (5 Duoc + Longma Boss)",
    Desc = "Dang cam Holy Torch se tu bay dot 5 duoc Floating Turtle; co Longma tu bay danh",
    Value = cfg.autoTushitaEnabled,
    Callback = function(v) cfg.autoTushitaEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoTushitaEnabled end)
uiRefs.autoCdkToggle = bindSync(SecIslWeapons:Toggle({
    Title = "Auto CDK Helper (Trial & Cursed Skeleton)",
    Desc = "Theo doi tien do Yama/Tushita CDK, tu danh quai Trial & Cursed Skeleton Boss",
    Value = cfg.autoCdkHelperEnabled,
    Callback = function(v) cfg.autoCdkHelperEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoCdkHelperEnabled end)
uiRefs.autoSoulGuitarToggle = bindSync(SecIslWeapons:Toggle({
    Title = "Auto Soul Guitar (Full Moon Gravestone + Zombies)",
    Desc = "Full Moon tu bay ra Gravestone cau nguyen va gom danh 6 Living Zombie",
    Value = cfg.autoSoulGuitarEnabled,
    Callback = function(v) cfg.autoSoulGuitarEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoSoulGuitarEnabled end)
end

-- ---------------- TAB 6/10: FRUIT & SEA ----------------
if not waitLoadStage(6, 10, 0.36) then return end
do
local TabFruit = wrapFluentTab(Window:AddTab({ Title = "Fruit & Sea", Icon = "anchor" }))
local SecFruitMain = TabFruit:Section("Trai Ac Quy & Berry")
bindSync(SecFruitMain:Toggle({
    Title = "Fruit ESP (Trai Roi Tren Map)",
    Value = cfg.fruitEspEnabled,
    Callback = function(v) cfg.fruitEspEnabled = v end,
}), function() return cfg.fruitEspEnabled end)
bindSync(SecFruitMain:Toggle({
    Title = "Berry ESP (White Cloud, Pink Pig...)",
    Desc = "Quet toan map qua BerryBush (hien ten + mau rieng tung loai Berry)",
    Value = cfg.berryEspEnabled,
    Callback = function(v)
        cfg.berryEspEnabled = v
        updateBerryESP()
    end,
}), function() return cfg.berryEspEnabled end)
bindSync(SecFruitMain:Toggle({
    Title = "Auto Cat Trai Vao Kho (Store)",
    Value = cfg.autoStoreFruitEnabled,
    Callback = function(v) cfg.autoStoreFruitEnabled = v end,
}), function() return cfg.autoStoreFruitEnabled end)
bindSync(SecFruitMain:Toggle({
    Title = "Auto Random Fruit (Zioles/Cousin)",
    Value = cfg.autoRandomFruitEnabled,
    Callback = function(v) cfg.autoRandomFruitEnabled = v end,
}), function() return cfg.autoRandomFruitEnabled end)
SecFruitMain:Button({
    Title = "Cat Tat Ca Trai Ngay (1 Click)",
    Callback = function()
        local count = storeAllFruits(true)
        notify("Fruit Store", count > 0 and ("Da cat " .. count .. " trai!") or "Khong co trai nao de cat.", "package")
    end,
})
SecFruitMain:Button({
    Title = "Random Fruit Ngay (1 Click)",
    Callback = function()
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("Cousin", "Buy", "DLCBoxData") end) end
    end,
})
SecFruitMain:Button({
    Title = "Reset Stat (Mua Bang F)",
    Callback = function()
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("BlackbeardReward", "Refund", "2") end) end
    end,
})

local SecFruitGrabBerry = TabFruit:Section("Auto Nhat Trai Roi & Hai Berry (W2 / F2)")
uiRefs.autoGrabFruitToggle = bindSync(SecFruitGrabBerry:Toggle({
    Title = "Auto Nhat Trai Ac Quy Roi Tren Map (W2)",
    Desc = "Phat hien trai roi tren map se tu bay toi nhat ngay lap tuc",
    Value = cfg.autoGrabFruitEnabled,
    Callback = function(v)
        cfg.autoGrabFruitEnabled = v
        if not v then runtime.fruitMissingSince = 0 end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoGrabFruitEnabled end)
bindSync(SecFruitGrabBerry:Toggle({
    Title = "Tu Cat Kho Ngay Khi Nhat Trai Roi",
    Value = cfg.autoStoreGrabbedFruit,
    Callback = function(v) cfg.autoStoreGrabbedFruit = v end,
}), function() return cfg.autoStoreGrabbedFruit end)
bindSync(SecFruitGrabBerry:Toggle({
    Title = "Auto Hop Server San Trai Roi",
    Desc = "Khong thay trai roi sau 8 giay se tu doi server",
    Value = cfg.autoHopFindFruit,
    Callback = function(v) cfg.autoHopFindFruit = v end,
}), function() return cfg.autoHopFindFruit end)
bindSync(SecFruitGrabBerry:Dropdown({
    Title = "Loc Loai Berry Can Hai (F2)",
    Desc = "Chon Tat Ca hoac tich rieng mau Berry muon hai",
    Values = features.BERRY_FILTER_VALUES,
    Value = cfg.berryCollectFilter,
    Multi = true,
    AllowNone = false,
    Callback = function(selected)
        table.clear(cfg.berryCollectFilter)
        for _, name in ipairs(extractDropdownItems(selected)) do
            cfg.berryCollectFilter[name] = true
        end
        if next(cfg.berryCollectFilter) == nil then
            cfg.berryCollectFilter["Tat Ca (All)"] = true
        end
    end,
}), function() return cfg.berryCollectFilter end)
bindSync(SecFruitGrabBerry:Dropdown({
    Title = "Kieu Hai Berry",
    Values = { "Tween", "TP" },
    Value = cfg.berryCollectStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.berryCollectStyle = s end
    end,
}), function() return cfg.berryCollectStyle end)
uiRefs.autoBerryToggle = bindSync(SecFruitGrabBerry:Toggle({
    Title = "Auto Hai Berry Toan Map (RF/ClaimBerry)",
    Desc = "Quet sach bui BerryBush tren map va hai tu dong",
    Value = cfg.autoBerryEnabled,
    Callback = function(v)
        cfg.autoBerryEnabled = v
        if not v then runtime.berryEmptySince = 0 end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoBerryEnabled end)
bindSync(SecFruitGrabBerry:Toggle({
    Title = "Auto Hop Khi Hai Sach Berry",
    Value = cfg.autoBerryHop,
    Callback = function(v) cfg.autoBerryHop = v end,
}), function() return cfg.autoBerryHop end)

local SecSeaEvents = TabFruit:Section("Auto Sea Events & Shark Anchor (S1 / S3)")
bindSync(SecSeaEvents:Dropdown({
    Title = "Chon Muc Tieu Sea Event Can Danh",
    Desc = "Tich chon rieng tung loai quai bien muon tu dong tieu diet",
    Values = features.SEA_EVENT_TARGET_LIST,
    Value = cfg.seaEventTargets,
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        table.clear(cfg.seaEventTargets)
        for _, name in ipairs(extractDropdownItems(selected)) do
            cfg.seaEventTargets[name] = true
        end
    end,
}), function() return cfg.seaEventTargets end)
uiRefs.autoSeaEventToggle = bindSync(SecSeaEvents:Toggle({
    Title = "Bat Auto Danh Sea Event Da Chon (S1)",
    Desc = "Tu bay do cao an toan ne chieu va danh cac muc tieu bien da tich chon",
    Value = cfg.autoSeaEventEnabled,
    Callback = function(v)
        cfg.autoSeaEventEnabled = v
        if not v and not cfg.autoSharkAnchorEnabled then
            runtime.seaEventTargetActive = false
            if runtime.seaEventBoatDriving then
                releaseBoat()
                runtime.seaEventBoatDriving = false
            end
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoSeaEventEnabled end)
bindSync(SecSeaEvents:Slider({
    Title = "Do Cao Ne Chieu Sea Event",
    Value = { Min = 45, Max = 140, Default = cfg.seaEventSafeHeight },
    Step = 2,
    Callback = function(v) cfg.seaEventSafeHeight = v end,
}), function() return cfg.seaEventSafeHeight end)
bindSync(SecSeaEvents:Toggle({
    Title = "Danh Xong Tu Quay Ve Ghe Thuyen",
    Value = cfg.seaEventAutoReturnSeat,
    Callback = function(v) cfg.seaEventAutoReturnSeat = v end,
}), function() return cfg.seaEventAutoReturnSeat end)
bindSync(SecSeaEvents:Dropdown({
    Title = "Vung Bien Danger Zone Muon Lai Ra",
    Values = { "Zone 2", "Zone 3", "Zone 4", "Zone 5", "Zone 6" },
    Value = cfg.seaEventZone,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.seaEventZone = s end
    end,
}), function() return cfg.seaEventZone end)
bindSync(SecSeaEvents:Toggle({
    Title = "Tu Lai Thuyen Ra Danger Zone Da Chon",
    Desc = "Ngoi tren thuyen cua ban se tu lai ra vung bien da chon khi chua co quai",
    Value = cfg.seaEventAutoSail,
    Callback = function(v)
        cfg.seaEventAutoSail = v
        if not v and runtime.seaEventBoatDriving then
            releaseBoat()
            runtime.seaEventBoatDriving = false
        end
    end,
}), function() return cfg.seaEventAutoSail end)
uiRefs.autoSharkAnchorToggle = bindSync(SecSeaEvents:Toggle({
    Title = "Auto San Shark Anchor (S3 - Magnet + Anchored TS)",
    Desc = "Tu kiem tra/craft Monster Magnet va uu tien san Anchored Terror Shark",
    Value = cfg.autoSharkAnchorEnabled,
    Callback = function(v)
        cfg.autoSharkAnchorEnabled = v
        if not v and not cfg.autoSeaEventEnabled then
            runtime.seaEventTargetActive = false
            if runtime.seaEventBoatDriving then
                releaseBoat()
                runtime.seaEventBoatDriving = false
            end
        end
        uiRefs.updateFarmStatus()
    end,
}), function() return cfg.autoSharkAnchorEnabled end)
SecSeaEvents:Button({
    Title = "Craft Monster Magnet Ngay (1 Click)",
    Callback = function()
        task.spawn(features.craftRecipeKey, "SharkAnchor", 1, false)
    end,
})

local SecFishing = TabFruit:Section("Auto Cau Ca - Fishing Remote (U3)")
uiRefs.fishStatusPara = SecFishing:Paragraph({
    Title = "Trang Thai Cau Ca",
    Desc = "Dang nghi (Chua bat) | Da cau: 0 | Ruong: 0",
})
bindSync(SecFishing:Dropdown({
    Title = "Che Do Cau Ca",
    Desc = "Remote cau truc tiep qua FishingRequest (nhanh, khong khoa camera, tu lay ruong)",
    Values = { "Remote (Nhanh + Tu Nhat Ruong)", "Minigame (Giu Thanh)" },
    Value = cfg.autoFishMode,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.autoFishMode = s
            features.syncFishingConn()
        end
    end,
}), function() return cfg.autoFishMode end)
uiRefs.autoFishingToggle = bindSync(SecFishing:Toggle({
    Title = "Auto Cau Ca (Remote + Fast Bite + Bat Ca & Ruong)",
    Desc = "Tu cam can, tu tim mat nuoc quanh day, quang max luc 100%, can la bat ngay + lay luon ruong",
    Value = cfg.autoFishingEnabled,
    Callback = function(v)
        cfg.autoFishingEnabled = v
        features.syncFishingConn()
    end,
}), function() return cfg.autoFishingEnabled end)
bindSync(SecFishing:Toggle({
    Title = "Luon Lay Ruong Kho Bau Khi Co (Treasure Chest)",
    Desc = "Khi ca co TreasureData se tu dong gui tien do ruong 100% de nhat luon",
    Value = cfg.autoFishGrabTreasure,
    Callback = function(v) cfg.autoFishGrabTreasure = v end,
}), function() return cfg.autoFishGrabTreasure end)
bindSync(SecFishing:Toggle({
    Title = "Tu Bay Toi Diem Cau Ca Gan Nhat (ActiveFishingSpots)",
    Value = cfg.autoFishGotoSpot,
    Callback = function(v) cfg.autoFishGotoSpot = v end,
}), function() return cfg.autoFishGotoSpot end)

local SecBoatFly = TabFruit:Section("Thuyen & Fly Boat Pro")
boatStatusPara = SecBoatFly:Paragraph({
    Title = "Trang Thai Thuyen",
    Desc = "Dang quet thuyen...",
})
bindSync(SecBoatFly:Slider({
    Title = "Toc Do Thuyen (Boat MaxSpeed)",
    Value = { Min = 150, Max = 700, Default = cfg.boatSpeed },
    Step = 10,
    Callback = function(v) cfg.boatSpeed = v updateBoatSpeeds(true) end,
}), function() return cfg.boatSpeed end)
local flyBoatToggle
flyBoatToggle = bindSync(SecBoatFly:Toggle({
    Title = "Fly Boat (Bay Thuyen Pro)",
    Desc = "Tu nhan thuyen khi ngoi lai, WASD theo camera, xuyen dao & tu neo khi dung day",
    Value = cfg.flyBoatEnabled,
    Callback = function(v)
        cfg.flyBoatEnabled = v
        if not v then
            releaseBoat()
        end
    end,
}), function() return cfg.flyBoatEnabled end)
bindSync(SecBoatFly:Slider({
    Title = "Toc Do Fly Boat",
    Value = { Min = 100, Max = 1000, Default = cfg.flyBoatSpeed },
    Step = 10,
    Callback = function(v) cfg.flyBoatSpeed = v end,
}), function() return cfg.flyBoatSpeed end)
bindSync(SecBoatFly:Slider({
    Title = "Do Cao Fly Boat",
    Value = { Min = 20, Max = 600, Default = cfg.flyBoatHeight },
    Step = 5,
    Callback = function(v) cfg.flyBoatHeight = v end,
}), function() return cfg.flyBoatHeight end)
bindSync(SecBoatFly:Dropdown({
    Title = "Kieu Bay Thuyen",
    Values = { "Smooth Level", "Follow Camera Look" },
    Value = cfg.flyBoatStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.flyBoatStyle = s end
    end,
}), function() return cfg.flyBoatStyle end)
bindSync(SecBoatFly:Dropdown({
    Title = "Khi Roi Ghe Thuyen",
    Desc = "Giu Anchored=false + LinearVelocity de ben Server & nguoi khac thay thuyen van bay",
    Values = { "Lo Lung Tai Cho (Server)", "Bay Theo Minh", "Ha Xuong Bien" },
    Value = cfg.flyBoatOffSeatMode,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.flyBoatOffSeatMode = s end
    end,
}), function() return cfg.flyBoatOffSeatMode end)
SecBoatFly:Button({
    Title = "Xoa Sach Da Tren Bien (1 Click)",
    Desc = "Xoa toan bo da trong Workspace.Rocks / SeaEvents va chan RockGenerator sinh da moi",
    Callback = function()
        local removed = 0
        local function wipeRock(inst)
            if not inst or not inst.Parent then return end
            pcall(function()
                if inst:IsA("BasePart") then
                    inst.CanCollide = false
                    inst.CanTouch = false
                    inst.CanQuery = false
                    inst.Transparency = 1
                else
                    for _, p in ipairs(inst:GetDescendants()) do
                        if p:IsA("BasePart") then
                            p.CanCollide = false
                            p.CanTouch = false
                            p.CanQuery = false
                            p.Transparency = 1
                        end
                    end
                end
                inst:Destroy()
            end)
        end

        -- 1. Chan Blox Fruits RockGenerator tao da moi tren toan bo bien
        if not runtime.seaRockExcludeZone then
            pcall(function()
                local rgMod = ReplicatedStorage:FindFirstChild("RockGenerator")
                local rg = rgMod and require(rgMod)
                if type(rg) == "table" and type(rg.ExcludeSphere) == "function" then
                    runtime.seaRockExcludeZone = rg.ExcludeSphere(Vector3.zero, 1e9)
                end
            end)
        end

        -- 2. Xoa sach da hien co trong Workspace.Rocks + chan ChildAdded
        local rocksFolder = workspace:FindFirstChild("Rocks")
        if rocksFolder then
            for _, ch in ipairs(rocksFolder:GetChildren()) do
                wipeRock(ch)
                removed += 1
            end
            if not runtime.seaRockConn then
                runtime.seaRockConn = rocksFolder.ChildAdded:Connect(function(ch)
                    if state.alive then
                        task.defer(wipeRock, ch)
                    end
                end)
            end
        end

        -- 3. Xoa them da trong Workspace.SeaEvents (neu dang co Rough Sea / Sea Event)
        local seaEvents = workspace:FindFirstChild("SeaEvents")
        if seaEvents then
            for _, ch in ipairs(seaEvents:GetChildren()) do
                local low = ch.Name:lower()
                if low:find("rock") or low:find("boulder") or low:find("spike") then
                    wipeRock(ch)
                    removed += 1
                end
            end
        end

        notify("Xoa Da Bien", "Da xoa sach " .. tostring(removed) .. " tang da tren bien & chan sinh da moi!", "trash-2", 3)
    end,
})

local SecBoatBuy = TabFruit:Section("Mua & Trieu Hoi Thuyen")
bindSync(SecBoatBuy:Dropdown({
    Title = "Chon Thuyen De Mua Lai",
    Values = { "Guardian", "MarineGrandBrigade", "GrandBrigade", "Miracle", "The Sentinel", "Lantern", "Beast Hunter", "Sleigh" },
    Value = cfg.selectedBoatName,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedBoatName = s end
    end,
}), function() return cfg.selectedBoatName end)
SecBoatBuy:Button({
    Title = "Reset -> Mua Thuyen (Tiki) -> Bay Ve Cho Cu",
    Desc = "Luu toa do hien tai, reset ve Tiki mua thuyen va bay nguoc ra dung Speed & Do Cao Fly Boat",
    Callback = function()
        resummonBoatAndReturn(flyBoatToggle)
    end,
})
SecBoatBuy:Button({
    Title = "TP Mua Thuyen Da Chon (Tiki)",
    Desc = "TP giu cung tai Boat Dealer Tiki (-16930, 9, 439) va goi mua ngay lap tuc",
    Callback = function()
        task.spawn(function()
            local hrp = getHRP()
            local hum = getHum()
            local commF = getCommF()
            if not hrp or not commF then
                notify("Mua Thuyen", "Khong tim thay nhan vat hoac CommF_!", "alert-circle")
                return
            end
            local boatName = tostring(cfg.selectedBoatName or "Guardian")
            local dealerCF = CFrame.new(-16930, 9, 439)

            if hum and hum.Sit then
                pcall(function() hum.Sit = false end)
            end

            local pinning = true
            local pinConn = RunService.Heartbeat:Connect(function()
                if not pinning or not state.alive then return end
                local curHrp = getHRP()
                if curHrp then
                    curHrp.CFrame = dealerCF
                    curHrp.AssemblyLinearVelocity = Vector3.zero
                    curHrp.AssemblyAngularVelocity = Vector3.zero
                end
            end)

            local bought = false
            local lastRes = nil
            pcall(function()
                for attempt = 1, 3 do
                    if not state.alive then break end
                    local curHrp = getHRP()
                    if curHrp then
                        curHrp.CFrame = dealerCF
                        curHrp.AssemblyLinearVelocity = Vector3.zero
                        curHrp.AssemblyAngularVelocity = Vector3.zero
                    end
                    local okBuy, res = pcall(function()
                        return commF:InvokeServer("BuyBoat", boatName)
                    end)
                    lastRes = res
                    if okBuy and (res == 1 or res == true or typeof(res) == "Instance") then
                        bought = true
                        break
                    end
                    if attempt < 3 then
                        RunService.Heartbeat:Wait()
                    end
                end
            end)

            pinning = false
            if pinConn then pcall(function() pinConn:Disconnect() end) end

            if bought then
                notify("Mua Thuyen", "Da mua thuyen: " .. boatName, "check-circle")
            else
                local detail = (lastRes ~= nil) and (" [" .. tostring(lastRes) .. "]") or ""
                notify("Mua Thuyen", "Khong mua duoc " .. boatName .. detail .. " (neu qua xa Tiki hay dung nut Reset -> Mua Thuyen).", "alert-circle")
            end
        end)
    end,
})
SecBoatBuy:Button({
    Title = "Keo Thuyen Cua Minh Ve Day",
    Callback = function()
        local hrp = getHRP()
        local boats = workspace:FindFirstChild("Boats")
        if not boats or not hrp then return end
        for _, boat in ipairs(boats:GetChildren()) do
            local owner = boat:FindFirstChild("Owner")
            if owner and tostring(owner.Value) == player.Name then
                local seat = boat:FindFirstChildOfClass("VehicleSeat") or boat:FindFirstChild("VehicleSeat", true)
                local targetCFrame = hrp.CFrame * CFrame.new(0, 6, -12)
                if boat.PrimaryPart then
                    boat:PivotTo(targetCFrame)
                elseif seat then
                    seat.CFrame = targetCFrame
                end
                if cfg.flyBoatEnabled then runtime.boatTarget = targetCFrame.Position end
                break
            end
        end
    end,
})
end

-- ---------------- TAB 7/10: CRAFT, REN & VO ----------------
if not waitLoadStage(7, 10, 0.36) then return end
do
local TabWorkshop = wrapFluentTab(Window:AddTab({ Title = "Craft, Ren & Vo", Icon = "hammer" }))

local SecCraftRemote = TabWorkshop:Section("Che Tao Tu Xa - Remote Craft (W3)")
uiRefs.craftStatusPara = SecCraftRemote:Paragraph({
    Title = "Nguyen Lieu & Trang Thai Recipe",
    Desc = "Chon vat pham va bam Kiem Tra Nguyen Lieu de xem so luong thieu/du.",
})
bindSync(SecCraftRemote:Dropdown({
    Title = "Chon Vat Pham Che Tao",
    Values = features.RECIPE_LIST,
    Value = cfg.selectedCraftRecipe,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.selectedCraftRecipe = s
            task.spawn(features.checkCraftRecipe, s)
        end
    end,
}), function() return cfg.selectedCraftRecipe end)
bindSync(SecCraftRemote:Slider({
    Title = "So Luong Craft (cho Scroll / Potion)",
    Value = { Min = 1, Max = 10, Default = cfg.craftQuantity },
    Step = 1,
    Callback = function(v) cfg.craftQuantity = math.floor(v + 0.5) end,
}), function() return cfg.craftQuantity end)
SecCraftRemote:Button({
    Title = "Kiem Tra Nguyen Lieu Recipe Da Chon",
    Callback = function()
        task.spawn(function()
            local ok, desc = features.checkCraftRecipe(cfg.selectedCraftRecipe)
            notify("Remote Craft", desc, nil, 4)
        end)
    end,
})
SecCraftRemote:Button({
    Title = "Craft Ngay Vat Pham Da Chon (Tu Xa)",
    Callback = function()
        task.spawn(features.craftRecipeKey, cfg.selectedCraftRecipe, cfg.craftQuantity, false)
    end,
})
bindSync(SecCraftRemote:Toggle({
    Title = "Auto Craft Khi Du Nguyen Lieu",
    Desc = "Kiem tra moi 8 giay va tu dong che tao ngay khi gom du nguyen lieu",
    Value = cfg.autoCraftEnabled,
    Callback = function(v) cfg.autoCraftEnabled = v end,
}), function() return cfg.autoCraftEnabled end)

local SecUpgradeEnchant = TabWorkshop:Section("Dap Sao & Phu Phep Scroll Tu Xa (W4)")
uiRefs.enchantStatusPara = SecUpgradeEnchant:Paragraph({
    Title = "Ket Qua Phu Phep Gan Nhat",
    Desc = "Chon Sword/Gun dang co trong Balo de dap sao hoac ep Scroll tu xa.",
})
local initWeaponList = features.getUpgradeableWeapons()
if cfg.selectedEnchantWeapon == "" and initWeaponList[1] and initWeaponList[1]:sub(1, 1) ~= "(" then
    cfg.selectedEnchantWeapon = initWeaponList[1]
end
local enchantWeaponDd = bindSync(SecUpgradeEnchant:Dropdown({
    Title = "Chon Vu Khi (Sword / Gun Trong Balo)",
    Values = initWeaponList,
    Value = (cfg.selectedEnchantWeapon ~= "" and cfg.selectedEnchantWeapon) or initWeaponList[1],
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s and s:sub(1, 1) ~= "(" then cfg.selectedEnchantWeapon = s end
    end,
}), function() return cfg.selectedEnchantWeapon end)
SecUpgradeEnchant:Button({
    Title = "Lam Moi Danh Sach Vu Khi",
    Callback = function()
        local fresh = features.getUpgradeableWeapons()
        enchantWeaponDd:Refresh(fresh)
        notify("Vu Khi", "Da quet " .. tostring(#fresh) .. " Sword/Gun trong Balo.", nil, 2)
    end,
})
SecUpgradeEnchant:Button({
    Title = "Dap Sao Vu Khi Da Chon (Upgrade Grade)",
    Desc = "Nang sao truc tiep tu xa (khong can chay toi Blacksmith)",
    Callback = function()
        task.spawn(features.upgradeSelectedWeapon)
    end,
})
bindSync(SecUpgradeEnchant:Dropdown({
    Title = "Chon Loai Scroll Phu Phep",
    Values = features.ENCHANT_SCROLL_LIST,
    Value = cfg.selectedEnchantScroll,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedEnchantScroll = s end
    end,
}), function() return cfg.selectedEnchantScroll end)
SecUpgradeEnchant:Button({
    Title = "Ep Phu Phep Scroll Len Vu Khi Da Chon",
    Desc = "Luu y: Se thay the dong phu phep hien tai cua vu khi!",
    Callback = function()
        task.spawn(features.enchantSelectedWeapon)
    end,
})

local SecFightingStyles = TabWorkshop:Section("Vo Thuat - Fighting Styles (W5)")
bindSync(SecFightingStyles:Dropdown({
    Title = "Chon Vo Muon Mua / Doi",
    Values = features.FIGHTING_STYLE_LIST,
    Value = cfg.selectedFightingStyle,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedFightingStyle = s end
    end,
}), function() return cfg.selectedFightingStyle end)
SecFightingStyles:Button({
    Title = "Mua / Doi Ngay Vo Da Chon (1 Click Tu Xa)",
    Callback = function()
        task.spawn(features.buyFightingStyle, cfg.selectedFightingStyle, false)
    end,
})
bindSync(SecFightingStyles:Toggle({
    Title = "Auto Cay Chuoi Vo -> Godhuman (Du 400 Mas Tu Doi)",
    Desc = "Khi vo Melee dang cam dat 400 Mastery tu dong doi sang vo tiep theo trong chuoi Godhuman",
    Value = cfg.autoChainGodhumanEnabled,
    Callback = function(v) cfg.autoChainGodhumanEnabled = v end,
}), function() return cfg.autoChainGodhumanEnabled end)

local SecLegendSwordHaki = TabWorkshop:Section("Kiem Hiem (TTK / Boss) & Mau Haki Hiem (W6 / U3)")
bindSync(SecLegendSwordHaki:Toggle({
    Title = "Auto Mua Kiem Legendary Sword Dealer (Shisui/Wando/Saddi)",
    Desc = "Kiem tra Dealer moi 8 giay va tu mua kiem chua co",
    Value = cfg.autoBuyLegendSwordEnabled,
    Callback = function(v) cfg.autoBuyLegendSwordEnabled = v end,
}), function() return cfg.autoBuyLegendSwordEnabled end)
bindSync(SecLegendSwordHaki:Toggle({
    Title = "Tu Ghep True Triple Katana (TTK) Khi Du 3 Kiem",
    Value = cfg.autoAssembleTTK,
    Callback = function(v) cfg.autoAssembleTTK = v end,
}), function() return cfg.autoAssembleTTK end)
SecLegendSwordHaki:Button({
    Title = "Check & Mua Kiem Legendary Dealer Ngay",
    Callback = function()
        features.checkLegendarySwordDealer(false)
    end,
})
bindSync(SecLegendSwordHaki:Dropdown({
    Title = "Chon Kiem Boss Muon San",
    Values = features.BOSS_SWORD_LIST,
    Value = cfg.selectedBossSword,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedBossSword = s end
    end,
}), function() return cfg.selectedBossSword end)
uiRefs.autoBossSwordToggle = bindSync(SecLegendSwordHaki:Toggle({
    Title = "Auto San Kiem Boss Da Chon (W6)",
    Desc = "Tu bay danh Boss roi kiem da chon va tu dung ngay khi co kiem",
    Value = cfg.autoBossSwordEnabled,
    Callback = function(v) cfg.autoBossSwordEnabled = v uiRefs.updateFarmStatus() end,
}), function() return cfg.autoBossSwordEnabled end)
bindSync(SecLegendSwordHaki:Toggle({
    Title = "Auto Mua Mau Haki Hiem (Barista Cousin - U3)",
    Desc = "Tu mua Winter Sky / Pure Red / Snow White khi Barista ban trong server",
    Value = cfg.autoBuyHakiColorEnabled,
    Callback = function(v) cfg.autoBuyHakiColorEnabled = v end,
}), function() return cfg.autoBuyHakiColorEnabled end)
SecLegendSwordHaki:Button({
    Title = "Check & Mua Mau Haki Ngay (1 Click)",
    Callback = function()
        features.checkHakiColorDealer(false)
    end,
})
end

-- ---------------- TAB 8/10: HITBOX ----------------
if not waitLoadStage(8, 10, 0.36) then return end
do
local TabHitbox = wrapFluentTab(Window:AddTab({ Title = "Hitbox", Icon = "box" }))
local SecHitboxCfg = TabHitbox:Section("Cau Hinh Hitbox")
local hbToggleUi, hbSizeUi, hbShowUi, hbMobInput
local partToggleUis = {}

bindSync(SecHitboxCfg:Dropdown({
    Title = "Doi Tuong Hitbox",
    Values = { "Self", "Players", "Mobs" },
    Value = "Self",
    NoAutoSave = true,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if not s then return end
        local map = { Self = "self", Players = "others", Mobs = "mob" }
        cfg.currentHBT = map[s] or "self"
        local prevSync = uiRefs.syncing
        uiRefs.syncing = true
        if hbToggleUi then pcall(function() hbToggleUi:Set(cfg.hitboxEnabled[cfg.currentHBT]) end) end
        if hbSizeUi then pcall(function() hbSizeUi:Set(cfg.hitboxSize[cfg.currentHBT]) end) end
        if hbShowUi then pcall(function() hbShowUi:Set(cfg.showHitbox[cfg.currentHBT]) end) end
        for p, tog in pairs(partToggleUis) do
            pcall(function() tog:Set(cfg.selectedBodyParts[cfg.currentHBT][p] == true) end)
        end
        uiRefs.syncing = prevSync
    end,
}), function()
    local rev = { self = "Self", others = "Players", mob = "Mobs" }
    return rev[cfg.currentHBT] or "Self"
end)
hbToggleUi = bindSync(SecHitboxCfg:Toggle({
    Title = "Bat Hitbox",
    Value = cfg.hitboxEnabled[cfg.currentHBT],
    Callback = function(v)
        cfg.hitboxEnabled[cfg.currentHBT] = v
        if not v then disableHitbox(cfg.currentHBT) end
    end,
}), function() return cfg.hitboxEnabled[cfg.currentHBT] end)
hbSizeUi = bindSync(SecHitboxCfg:Slider({
    Title = "Hitbox Size",
    Value = { Min = 5, Max = 500, Default = cfg.hitboxSize[cfg.currentHBT] },
    Step = 1,
    Callback = function(v) cfg.hitboxSize[cfg.currentHBT] = v end,
}), function() return cfg.hitboxSize[cfg.currentHBT] end)
hbShowUi = bindSync(SecHitboxCfg:Toggle({
    Title = "Hien Khung Hitbox (ForceField)",
    Value = cfg.showHitbox[cfg.currentHBT],
    Callback = function(v) cfg.showHitbox[cfg.currentHBT] = v end,
}), function() return cfg.showHitbox[cfg.currentHBT] end)
hbMobInput = bindSync(SecHitboxCfg:Input({
    Title = "Mob Folder Path (cho che do Mobs)",
    Value = cfg.mobPath,
    Placeholder = "workspace.Enemies",
    Callback = function(v)
        if v ~= "" then
            cfg.mobPath = v
            runtime.mobHitboxCache.lastScan = 0
        end
    end,
}), function() return cfg.mobPath end)
SecHitboxCfg:Button({
    Title = "Reset Cau Hinh Hitbox Hien Tai",
    Callback = function()
        local cur = cfg.currentHBT
        cfg.hitboxEnabled[cur] = false
        cfg.hitboxSize[cur] = 10
        cfg.showHitbox[cur] = false
        for _, pName in ipairs(bodyPartNames) do
            cfg.selectedBodyParts[cur][pName] = false
            if partToggleUis[pName] then pcall(function() partToggleUis[pName]:Set(false) end) end
        end
        disableHitbox(cur)
        if hbToggleUi then pcall(function() hbToggleUi:Set(false) end) end
        if hbSizeUi then pcall(function() hbSizeUi:Set(10) end) end
        if hbShowUi then pcall(function() hbShowUi:Set(false) end) end
        cfgMgr.scheduleSave()
    end,
})

local SecHitboxParts = TabHitbox:Section("Chon Bo Phan (Body Parts)")
for _, pName in ipairs(bodyPartNames) do
    partToggleUis[pName] = bindSync(SecHitboxParts:Toggle({
        Title = "Bo Phan: " .. pName,
        Value = cfg.selectedBodyParts[cfg.currentHBT][pName] == true,
        Callback = function(v) cfg.selectedBodyParts[cfg.currentHBT][pName] = v end,
    }), function() return cfg.selectedBodyParts[cfg.currentHBT][pName] == true end)
end
end

-- ---------------- TAB 9/10: PLAYER & UTILS ----------------
if not waitLoadStage(9, 10, 0.36) then return end
do
local TabUtils = wrapFluentTab(Window:AddTab({ Title = "Player & Utils", Icon = "user" }))
local SecUtilTp = TabUtils:Section("Teleport Dao & NPC Thong Minh (U1)")
local islandTpNames = features.getIslandTpList()
if not table.find(islandTpNames, cfg.selectedTpIsland) and islandTpNames[1] then
    cfg.selectedTpIsland = islandTpNames[1]
end
local npcTpNames = features.getNpcTpList()
if not table.find(npcTpNames, cfg.selectedTpNpc) and npcTpNames[1] then
    cfg.selectedTpNpc = npcTpNames[1]
end
bindSync(SecUtilTp:Dropdown({
    Title = "Chon Dao / Khu Vuc Teleport",
    Values = islandTpNames,
    Value = cfg.selectedTpIsland,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedTpIsland = s end
    end,
}), function() return cfg.selectedTpIsland end)
SecUtilTp:Button({
    Title = "Bay / Teleport Toi Dao Da Chon",
    Callback = function()
        local map = features.getIslandTpMap()
        local pos = map[cfg.selectedTpIsland]
        if pos then
            features.smartTeleportTo(pos, cfg.selectedTpIsland)
        else
            notify("Smart Teleport", "Khong tim thay toa do dao nay o Sea hien tai.", nil, 2.5)
        end
    end,
})
bindSync(SecUtilTp:Dropdown({
    Title = "Chon NPC / Diem Quan Trong",
    Values = npcTpNames,
    Value = cfg.selectedTpNpc,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.selectedTpNpc = s end
    end,
}), function() return cfg.selectedTpNpc end)
SecUtilTp:Button({
    Title = "Bay / Teleport Toi NPC Da Chon",
    Callback = function()
        local pos = features.CURATED_NPCS[cfg.selectedTpNpc]
        if pos then
            features.smartTeleportTo(pos, cfg.selectedTpNpc)
        end
    end,
})
bindSync(SecUtilTp:Toggle({
    Title = "Tu Di Tat Qua Cong Portal Sea 3 (Instant Shortcut)",
    Desc = "Tu nhay cong Castle / Mansion / Hydra truoc roi moi bay doan ngan con lai",
    Value = cfg.smartTpUsePortals,
    Callback = function(v) cfg.smartTpUsePortals = v end,
}), function() return cfg.smartTpUsePortals end)
SecUtilTp:Button({
    Title = "Dung Bay Teleport Ngay",
    Callback = function()
        features.stopSmartTeleport()
        notify("Smart Teleport", "Da dung bay teleport.", nil, 2)
    end,
})

local SecUtilMove = TabUtils:Section("Di Chuyen & Nhan Vat")
bindSync(SecUtilMove:Toggle({
    Title = "TP Walk Speed",
    Value = cfg.tpEnabled,
    Callback = function(v) cfg.tpEnabled = v end,
}), function() return cfg.tpEnabled end)
bindSync(SecUtilMove:Slider({
    Title = "He So Toc Do Di Bo",
    Value = { Min = 1, Max = 12, Default = cfg.tpSpeed },
    Step = 0.5,
    Callback = function(v) cfg.tpSpeed = v end,
}), function() return cfg.tpSpeed end)
bindSync(SecUtilMove:Toggle({
    Title = "Infinity Sky Jump",
    Value = cfg.infinityJumpEnabled,
    Callback = function(v)
        cfg.infinityJumpEnabled = v
        local c = getChar()
        if not v and c then c:SetAttribute("SkyjumpBoost", nil) end
    end,
}), function() return cfg.infinityJumpEnabled end)
bindSync(SecUtilMove:Toggle({
    Title = "Custom Jump Height",
    Value = cfg.jumpHeightEnabled,
    Callback = function(v) cfg.jumpHeightEnabled = v end,
}), function() return cfg.jumpHeightEnabled end)
bindSync(SecUtilMove:Slider({
    Title = "Jump Height",
    Value = { Min = 7.2, Max = 400, Default = cfg.jumpHeightValue },
    Step = 1,
    Callback = function(v) cfg.jumpHeightValue = v end,
}), function() return cfg.jumpHeightValue end)
bindSync(SecUtilMove:Slider({
    Title = "Dash Length",
    Value = { Min = 0, Max = 300, Default = cfg.dashLengthValue },
    Step = 5,
    Callback = function(v) cfg.dashLengthValue = v end,
}), function() return cfg.dashLengthValue end)
bindSync(SecUtilMove:Toggle({
    Title = "Water Walk (Di Tren Nuoc)",
    Value = cfg.waterWalkEnabled,
    Callback = function(v) cfg.waterWalkEnabled = v end,
}), function() return cfg.waterWalkEnabled end)
bindSync(SecUtilMove:Toggle({
    Title = "Anti Water (Chong Chim)",
    Value = cfg.antiWaterEnabled,
    Callback = function(v) cfg.antiWaterEnabled = v end,
}), function() return cfg.antiWaterEnabled end)
bindSync(SecUtilMove:Toggle({
    Title = "Anti AFK",
    Value = cfg.antiAfkEnabled,
    Callback = function(v) cfg.antiAfkEnabled = v end,
}), function() return cfg.antiAfkEnabled end)

local SecUtilEsp = TabUtils:Section("Player ESP & PvP Intel")
bindSync(SecUtilEsp:Toggle({
    Title = "Player ESP",
    Value = cfg.espEnabled,
    Callback = function(v)
        cfg.espEnabled = v
        if not v then clearBillboardMap(state.espBillboards) end
    end,
}), function() return cfg.espEnabled end)
bindSync(SecUtilEsp:Toggle({
    Title = "ESP: Hien Ten & Khoang Cach",
    Value = cfg.espShowText,
    Callback = function(v) cfg.espShowText = v end,
}), function() return cfg.espShowText end)
bindSync(SecUtilEsp:Toggle({
    Title = "ESP: Hien Thanh Mau",
    Value = cfg.espShowBar,
    Callback = function(v) cfg.espShowBar = v end,
}), function() return cfg.espShowBar end)
bindSync(SecUtilEsp:Toggle({
    Title = "ESP: Hien PvP Intel (PvP/Ken/V4/Vu Khi)",
    Desc = "Hien trang thai PvP ON/OFF/SAFE/COMBAT/ALLY, Bounty, Ken, Race V4 %, Stun va vu khi",
    Value = cfg.espShowIntel,
    Callback = function(v) cfg.espShowIntel = v end,
}), function() return cfg.espShowIntel end)

local SecUtilHop = TabUtils:Section("Server Info & Hopper Pro")
uiRefs.serverStatusPara = SecUtilHop:Paragraph({
    Title = "Trang Thai Server Hien Tai",
    Desc = "Dang do ping & thong tin server...",
})

function uiRefs.updateServerStatus()
    if not uiRefs.serverStatusPara then return end
    if Window and Window.Minimized then return end
    local pingMs = nil
    pcall(function()
        local net = Stats and Stats:FindFirstChild("Network")
        local item = net and net:FindFirstChild("ServerStatsItem")
        local dataPing = item and item:FindFirstChild("Data Ping")
        if dataPing then
            pingMs = math.floor(dataPing:GetValue() + 0.5)
        end
    end)
    local plrCount = #Players:GetPlayers()
    local maxPlr = Players.MaxPlayers or 12
    local jobId = tostring(game.JobId or "")
    local shortJob = (jobId ~= "") and jobId:sub(1, 8) or "N/A"
    local text = string.format(
        "Ping: %s | Nguoi choi: %d/%d | JobId: %s",
        pingMs and (tostring(pingMs) .. "ms") or "N/A",
        plrCount,
        maxPlr,
        shortJob
    )
    if text ~= runtime.lastServerStatusText then
        runtime.lastServerStatusText = text
        pcall(function() uiRefs.serverStatusPara:SetDesc(text) end)
    end
end

SecUtilHop:Button({
    Title = "Copy JobId",
    Desc = "Sao chep JobId server hien tai vao clipboard",
    Callback = function()
        local jobId = tostring(game.JobId or "")
        if jobId == "" then
            notify("Server Info", "Khong lay duoc JobId server hien tai.", nil, 2.5)
            return
        end
        local clipFn = setclipboard or toclipboard
        if type(clipFn) == "function" then
            local ok = pcall(clipFn, jobId)
            if ok then
                notify("Server Info", "Da copy JobId: " .. jobId:sub(1, 12) .. "...", nil, 2.5)
            else
                notify("Server Info", "Khong the copy JobId vao clipboard.", nil, 2.5)
            end
        else
            notify("Server Info", "Executor khong ho tro clipboard. JobId: " .. jobId:sub(1, 12) .. "...", nil, 3)
        end
    end,
})

hopStatusPara = SecUtilHop:Paragraph({
    Title = "Server Hopper Pro (Region)",
    Desc = "Bam Scan Server de lay danh sach Region that, chon Kieu Hop roi bam Hop.",
})
SecUtilHop:Button({
    Title = "1. Scan Server & Cap Nhat Region",
    Desc = "Quet truc tiep tu __ServerBrowser (co Region, so nguoi & Bounty that)",
    Callback = triggerScanRegions,
})
do
    local initRegions = { "All Regions", "Singapore", "Hong Kong", "Malaysia", "Indonesia", "Japan", "United States", "Germany" }
    local hasSavedRegion = false
    for _, r in ipairs(initRegions) do
        if r == cfg.hopRegion then hasSavedRegion = true break end
    end
    if not hasSavedRegion and type(cfg.hopRegion) == "string" and cfg.hopRegion ~= "" then
        table.insert(initRegions, cfg.hopRegion)
    end
    hopRegionDropdown = bindSync(SecUtilHop:Dropdown({
        Title = "2. Chon Region Server",
        Values = initRegions,
        Value = cfg.hopRegion,
        Callback = function(v)
            local s = extractDropdownSingle(v)
            if s then
                cfg.hopRegion = (s:gsub("%s*%(%d+%)$", ""))
            end
        end,
    }), function()
        local rawVals = hopRegionDropdown and hopRegionDropdown.Raw and hopRegionDropdown.Raw.Values
        if type(rawVals) == "table" then
            local target = tostring(cfg.hopRegion or "All Regions"):lower()
            for _, opt in ipairs(rawVals) do
                if type(opt) == "string" and (opt:gsub("%s*%(%d+%)$", "")):lower() == target then
                    return opt
                end
            end
        end
        return cfg.hopRegion
    end)
end
bindSync(SecUtilHop:Dropdown({
    Title = "3. Kieu Hop",
    Values = { "Lowest Player (It Nguoi Nhat)", "High Bounty (Bounty Cao Nhat)" },
    Value = cfg.hopSortMode,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then cfg.hopSortMode = s end
    end,
}), function() return cfg.hopSortMode end)
SecUtilHop:Button({
    Title = "4. Hop Server Ngay",
    Desc = "Hop dung Region & Kieu Hop da chon, tu thu server ke neu day/loi (bam lai de huy)",
    Callback = function() startServerHop() end,
})
bindSync(SecUtilHop:Toggle({
    Title = "Tu Chay Lai Hub Sau Khi Hop",
    Desc = "Dung queue_on_teleport tu nap lai script tu GitHub khi qua server moi",
    Value = cfg.hopAutoReexec,
    Callback = function(v) cfg.hopAutoReexec = v end,
}), function() return cfg.hopAutoReexec end)
SecUtilHop:Button({
    Title = "Rejoin Server Hien Tai",
    Callback = rejoinCurrentServer,
})

local SecUtilMisc = TabUtils:Section("Tien Ich Khac")
SecUtilMisc:Button({
    Title = "Remove Fog & Tang FPS",
    Callback = function()
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("Atmosphere") or v.Name:find("Fog") then
                pcall(function() v:Destroy() end)
            end
        end
        Lighting.FogEnd = 9e9
        Lighting.FogStart = 0
        Lighting.GlobalShadows = false
        Lighting.ExposureCompensation = 0.5
        notify("Visuals", "Da xoa suong mu & giam do bong.", "sun")
    end,
})
SecUtilMisc:Button({
    Title = "Load Infinite Yield",
    Callback = function()
        pcall(function()
            loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
        end)
    end,
})
end

-- ---------------- TAB 10/10: SETTINGS ----------------
if not waitLoadStage(10, 10, 0.36) then return end
do
local TabSettings = wrapFluentTab(Window:AddTab({ Title = "Settings", Icon = "settings" }))
local FPS_BOOST_CLASSES = {
    ParticleEmitter = true,
    Trail = true,
    Beam = true,
    Smoke = true,
    Fire = true,
    Sparkles = true,
}
local FPS_BOOST_POST_CLASSES = {
    BloomEffect = true,
    BlurEffect = true,
    SunRaysEffect = true,
    DepthOfFieldEffect = true,
}

function uiRefs.setFpsBoost(enabled)
    local fb = state.fpsBoost
    fb.token = (fb.token or 0) + 1
    local myToken = fb.token

    if enabled then
        if fb.active then return end
        fb.active = true
        if fb.origGlobalShadows == nil then
            fb.origGlobalShadows = Lighting.GlobalShadows
        end
        Lighting.GlobalShadows = false

        -- Tat Bloom/Blur/SunRays/DoF (giu nguyen ColorCorrection de nhin ro Full Moon / Mirage)
        for _, ch in ipairs(Lighting:GetChildren()) do
            if FPS_BOOST_POST_CLASSES[ch.ClassName] then
                if fb.origEffects[ch] == nil then
                    fb.origEffects[ch] = ch.Enabled
                end
                if ch.Enabled then ch.Enabled = false end
            end
        end

        -- Giam shader song nuoc tren bien Sea 3 (luu gia tri goc de khoi phuc khi tat)
        local terrain = workspace.Terrain
        if terrain and not fb.origWater then
            fb.origWater = {
                waveSize = terrain.WaterWaveSize,
                waveSpeed = terrain.WaterWaveSpeed,
                refl = terrain.WaterReflectance,
            }
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
        end

        -- Zero-allocation fast path: khong tao closure pcall moi frame khi game spawn hang tram hieu ung
        local function disableEffect(inst)
            if not inst or not FPS_BOOST_CLASSES[inst.ClassName] then return end
            if fb.origEffects[inst] == nil then
                fb.origEffects[inst] = inst.Enabled
            end
            if inst.Enabled then
                inst.Enabled = false
            end
        end

        if not fb.descConn then
            fb.descConn = workspace.DescendantAdded:Connect(function(inst)
                if not fb.active or not state.alive then return end
                if not FPS_BOOST_CLASSES[inst.ClassName] then return end
                if fb.origEffects[inst] == nil then
                    fb.origEffects[inst] = inst.Enabled
                end
                if inst.Enabled then
                    inst.Enabled = false
                end
            end)
        end

        task.spawn(function()
            local list = workspace:GetDescendants()
            for i = 1, #list do
                if not fb.active or not state.alive or fb.token ~= myToken then return end
                disableEffect(list[i])
                if i % 1000 == 0 then
                    task.wait()
                end
            end
            list = nil
        end)
    else
        if fb.descConn then
            pcall(function() fb.descConn:Disconnect() end)
            fb.descConn = nil
        end
        if not fb.active and fb.origGlobalShadows == nil and not fb.origWater and next(fb.origEffects) == nil then
            return
        end
        fb.active = false
        if fb.origGlobalShadows ~= nil then
            pcall(function() Lighting.GlobalShadows = fb.origGlobalShadows end)
            fb.origGlobalShadows = nil
        end
        if fb.origWater then
            local terrain = workspace.Terrain
            if terrain then
                pcall(function()
                    terrain.WaterWaveSize = fb.origWater.waveSize
                    terrain.WaterWaveSpeed = fb.origWater.waveSpeed
                    terrain.WaterReflectance = fb.origWater.refl
                end)
            end
            fb.origWater = nil
        end
        for inst, origEnabled in pairs(fb.origEffects) do
            if inst and inst.Parent then
                pcall(function() inst.Enabled = origEnabled end)
            end
            fb.origEffects[inst] = nil
        end
    end
end

function uiRefs.applyLoadedConfigEffects()
    pcall(function() Fluent:SetTheme(cfg.uiTheme or "Dark") end)
    pcall(function() Fluent:ToggleTransparency(cfg.uiTransparency ~= false) end)
    pcall(function() Fluent:ToggleAcrylic(cfg.uiAcrylic == true) end)
    local kc = cfgMgr.resolveKeyCode(cfg.uiMinimizeKey, Enum.KeyCode.RightControl)
    pcall(function()
        Fluent.MinimizeKey = kc
        Window.MinimizeKey = kc
    end)
    uiRefs.setFpsBoost(cfg.fpsBoostEnabled == true)
    if (cfg.pvpAimEnabled and cfg.pvpAimMode == "Silent Aim") or cfg.autoSkillEnabled or cfg.smartMasteryEnabled then
        ensureSilentAimHook()
    end
    if cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
        ensureGunTargetHook()
    end
    syncCombatConnections()
    applyFastM1()
    updateBoatSpeeds(true)
    if not cfg.bringMobEnabled then releaseAllBroughtMobs() end
    if not cfg.flyBoatEnabled then releaseBoat() end
    if not cfg.pvpSpectateEnabled then restoreSpectateCamera() end
    if not cfg.espEnabled then clearBillboardMap(state.espBillboards) end
    if not cfg.fruitEspEnabled then clearBillboardMap(state.fruitEspBillboards) end
    if not cfg.berryEspEnabled then clearBerryESP() else updateBerryESP() end
    features.updateFlowerESP()
    features.updateMirageGearESP()
    features.syncBlazeEmberConn()
    features.syncFishingConn()
    updateIslandESP()
    for _, tt in ipairs({ "self", "others", "mob" }) do
        if not cfg.hitboxEnabled[tt] then disableHitbox(tt) end
    end
    uiRefs.updateFarmStatus()
    updateEliteStatus()
    if uiRefs.updateConfigStatus then uiRefs.updateConfigStatus() end
end

local themeList = { "Dark", "Darker", "Light", "Aqua", "Amethyst", "Rose" }
pcall(function()
    if type(Fluent.Themes) == "table" and #Fluent.Themes > 0 then
        themeList = Fluent.Themes
    end
end)

local SecSetUi = TabSettings:Section("Giao Dien & Hieu Nang")
bindSync(SecSetUi:Dropdown({
    Title = "Chon Giao Dien (Theme)",
    Values = themeList,
    Value = cfg.uiTheme,
    Callback = function(v)
        local s = extractDropdownSingle(v)
        if s then
            cfg.uiTheme = s
            pcall(function() Fluent:SetTheme(s) end)
        end
    end,
}), function() return cfg.uiTheme end)
bindSync(SecSetUi:Toggle({
    Title = "Hieu Ung Trong Suot (Transparency)",
    Value = cfg.uiTransparency,
    Callback = function(v)
        cfg.uiTransparency = v
        pcall(function() Fluent:ToggleTransparency(v) end)
    end,
}), function() return cfg.uiTransparency end)
bindSync(SecSetUi:Toggle({
    Title = "Hieu Ung Acrylic Blur",
    Desc = "Mac dinh tat de mo hub sieu nhe",
    Value = cfg.uiAcrylic,
    Callback = function(v)
        cfg.uiAcrylic = v
        pcall(function() Fluent:ToggleAcrylic(v) end)
    end,
}), function() return cfg.uiAcrylic end)
bindSync(SecSetUi:Keybind({
    Title = "Phim Tat An/Hien Hub",
    Value = cfg.uiMinimizeKey,
    Callback = function(v)
        local kc = cfgMgr.resolveKeyCode(v, nil)
        if kc then
            cfg.uiMinimizeKey = kc.Name
            pcall(function()
                Fluent.MinimizeKey = kc
                Window.MinimizeKey = kc
            end)
        end
    end,
}), function() return cfg.uiMinimizeKey end)
bindSync(SecSetUi:Toggle({
    Title = "FPS Boost (Giam Hieu Ung Nhe)",
    Desc = "Tat bong & Particle/Trail/Smoke/Fire/Sparkles trong workspace (co the bat lai binh thuong)",
    Value = cfg.fpsBoostEnabled,
    Callback = function(v)
        cfg.fpsBoostEnabled = v
        uiRefs.setFpsBoost(v)
    end,
}), function() return cfg.fpsBoostEnabled end)

local SecSetCfg = TabSettings:Section("Config & Auto Save")
uiRefs.configStatusPara = SecSetCfg:Paragraph({
    Title = "Trang Thai Config",
    Desc = "Tu dong luu: BAT | File: j4f_bf_config.json",
})
function uiRefs.updateConfigStatus()
    if not uiRefs.configStatusPara then return end
    local autoStr = cfg.autoSaveConfig and "BAT (tu luu sau 0.6s)" or "TAT"
    local timeStr = runtime.lastConfigSaveTime or "Chua luu phien nay"
    local desc = string.format("Tu dong luu: %s | Lan luu cuoi: %s", autoStr, timeStr)
    if desc ~= runtime.lastConfigStatusText then
        runtime.lastConfigStatusText = desc
        pcall(function() uiRefs.configStatusPara:SetDesc(desc) end)
    end
end
bindSync(SecSetCfg:Toggle({
    Title = "Tu Dong Luu Config (Auto Save)",
    Desc = "Moi khi chinh bat ky nut / thanh truot / danh sach nao se tu luu vao j4f_bf_config.json",
    Value = cfg.autoSaveConfig,
    NoAutoSave = true,
    Callback = function(v)
        cfg.autoSaveConfig = v
        cfgMgr.save()
        uiRefs.updateConfigStatus()
    end,
}), function() return cfg.autoSaveConfig end)
bindSync(SecSetCfg:Toggle({
    Title = "Tu Load Config Khi Vao Game",
    Desc = "Tu dong nap j4f_bf_config.json (Region Hop, Tween, PvP, Whitelist, Theme...) khi mo hub",
    Value = cfg.autoLoadConfig,
    NoAutoSave = true,
    Callback = function(v)
        cfg.autoLoadConfig = v
        cfgMgr.save()
    end,
}), function() return cfg.autoLoadConfig end)
bindSync(SecSetCfg:Toggle({
    Title = "Load Ca Trang Thai Bat Farm",
    Desc = "Mac dinh tat de an toan — bat neu muon tu chay lai cac nut Farm/Aura da luu",
    Value = cfg.autoLoadFarmToggles,
    NoAutoSave = true,
    Callback = function(v)
        cfg.autoLoadFarmToggles = v
        cfgMgr.save()
    end,
}), function() return cfg.autoLoadFarmToggles end)
SecSetCfg:Button({
    Title = "Luu Config Ngay",
    Desc = "Luu cau hinh hien tai vao j4f_bf_config.json",
    Callback = function()
        local ok, err = cfgMgr.save()
        if ok then
            notify("Config", "Da luu cau hinh vao " .. cfgMgr.FILE, nil, 2.5)
        else
            notify("Config", "Loi luu config: " .. tostring(err), nil, 3)
        end
    end,
})
SecSetCfg:Button({
    Title = "Tai Lai Config",
    Desc = "Doc lai j4f_bf_config.json va dong bo giao dien",
    Callback = function()
        local ok, err = cfgMgr.load(true)
        if ok then
            uiRefs.syncAll()
            uiRefs.applyLoadedConfigEffects()
            notify("Config", "Da tai lai cau hinh tu " .. cfgMgr.FILE, nil, 2.5)
        else
            notify("Config", "Khong tai duoc config: " .. tostring(err), nil, 3)
        end
    end,
})
SecSetCfg:Button({
    Title = "Reset Mac Dinh",
    Desc = "Dua toan bo cau hinh ve mac dinh an toan (giu Mahiru2k10 trong Whitelist)",
    Callback = function()
        cfgMgr.reset()
        uiRefs.syncAll()
        uiRefs.applyLoadedConfigEffects()
        if cfg.autoSaveConfig then cfgMgr.save() end
        notify("Config", "Da dat lai cau hinh mac dinh.", nil, 2.5)
    end,
})

local SecSetWebhook = TabSettings:Section("Discord Webhook Bao Do Hiem (U4)")
bindSync(SecSetWebhook:Input({
    Title = "Discord Webhook URL",
    Value = cfg.webhookUrl,
    Placeholder = "Dan link Discord Webhook vao day...",
    Callback = function(v)
        cfg.webhookUrl = tostring(v or "")
    end,
}), function() return cfg.webhookUrl end)
bindSync(SecSetWebhook:Dropdown({
    Title = "Chon Su Kien Bao Discord",
    Values = {
        "God's Chalice / Fist of Darkness",
        "Trai Roi / Nhat Trai",
        "Mirage / Kitsune / Prehistoric",
        "Blue Gear / Dragon Egg",
        "Full Moon",
        "Legendary Sword / Haki Dealer",
    },
    Value = cfg.webhookEvents,
    Multi = true,
    AllowNone = true,
    Callback = function(selected)
        table.clear(cfg.webhookEvents)
        for _, name in ipairs(extractDropdownItems(selected)) do
            cfg.webhookEvents[name] = true
        end
    end,
}), function() return cfg.webhookEvents end)
bindSync(SecSetWebhook:Toggle({
    Title = "Bat Thong Bao Discord Webhook",
    Value = cfg.webhookEnabled,
    Callback = function(v) cfg.webhookEnabled = v end,
}), function() return cfg.webhookEnabled end)
SecSetWebhook:Button({
    Title = "Gui Tin Nhan Test Webhook",
    Callback = function()
        local ok, msg = features.sendWebhook("Test Webhook J4F Hub", "Ket noi Discord Webhook thanh cong!", 5763719, "test", 0)
        notify("Discord Webhook", ok and "Da gui tin nhan test toi Discord!" or ("Loi: " .. tostring(msg)), nil, 3)
    end,
})

local SecSetSys = TabSettings:Section("He Thong")
SecSetSys:Button({
    Title = "Unload & Don Dep Hub",
    Desc = "Ngat toan bo loop, ket noi va xoa GUI sach se",
    Callback = function()
        if cleanupSelf then cleanupSelf() end
    end,
})
end

if not waitLoadStage(10, 10, 0.32) then return end

--============================================================
-- [16] MAIN LOOPS (HEARTBEAT TWEEN + FARM + BACKGROUND POLLERS)
--============================================================
local keyNameMap = {
    Z = Enum.KeyCode.Z,
    X = Enum.KeyCode.X,
    C = Enum.KeyCode.C,
    V = Enum.KeyCode.V,
    F = Enum.KeyCode.F,
}

trackConn(RunService.Heartbeat:Connect(function(dt)
    if not state.alive then return end
    local c = getChar()
    local hrp = getHRP(c)
    local hum = getHum(c)
    if not c or not hrp or not hum then return end

    if cfg.fastM1Enabled or cfg.auraFruitEnabled then
        applyFastM1()
    end

    if cfg.tpEnabled and not hum.SeatPart and hum.MoveDirection.Magnitude > 0 then
        local extra = (cfg.tpSpeed - 1) * hum.WalkSpeed
        if extra > 0 then
            hrp.CFrame = hrp.CFrame + (hum.MoveDirection * extra * dt)
        end
    end

    -- Water walk & anti water
    if cfg.waterWalkEnabled then
        if cfg.antiWaterEnabled and not hum.SeatPart and not state.noclipActive and not runtime.manualTrialGlide and not runtime.boatReturnActive and hrp.Position.Y < cfg.antiWaterThreshold then
            hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
            hrp.CFrame = CFrame.new(hrp.Position.X, 1, hrp.Position.Z) * hrp.CFrame.Rotation
        end
        if state.lastFoamState ~= true then
            pcall(function() workspace._WorldOrigin["Foam;"].CanCollide = true end)
            state.lastFoamState = true
        end
    elseif state.lastFoamState ~= false then
        pcall(function() workspace._WorldOrigin["Foam;"].CanCollide = false end)
        state.lastFoamState = false
    end

    if cfg.infinityJumpEnabled then
        if c:GetAttribute("SkyjumpBoost") ~= 3000 then
            c:SetAttribute("SkyjumpBoost", 3000)
        end
    end
    if cfg.dashLengthValue > 0 then
        state.dashModified = true
        if c:GetAttribute("DashLength") ~= cfg.dashLengthValue then
            c:SetAttribute("DashLength", cfg.dashLengthValue)
        end
    elseif state.dashModified then
        state.dashModified = false
        c:SetAttribute("DashLength", nil)
    end
    if cfg.jumpHeightEnabled then
        hum.UseJumpPower = false
        hum.JumpHeight = cfg.jumpHeightValue
    elseif hum.JumpHeight ~= 7.2 and not hum.UseJumpPower then
        hum.JumpHeight = 7.2
        hum.UseJumpPower = true
    end

    local movedByHub = (runtime.manualTrialGlide == true) or (runtime.boatReturnActive == true) or (state.gliding == true)

    -- 0. PvP Sky-Evade (tu bay vot len troi khi mau tut duoi nguong, uu tien cao nhat)
    if not movedByHub and cfg.pvpSkyEvadeEnabled and hum.Health > 0 and hum.MaxHealth > 0 then
        local hpPct = (hum.Health / hum.MaxHealth) * 100
        if not runtime.pvpEvading and hpPct <= cfg.pvpEvadeHpPct then
            runtime.pvpEvading = true
            runtime.pvpEvadeReturnPos = hrp.Position
        elseif runtime.pvpEvading and hpPct >= math.max(cfg.pvpReturnHpPct, cfg.pvpEvadeHpPct + 10) then
            runtime.pvpEvading = false
            runtime.pvpEvadeReturnPos = nil
        end
        if runtime.pvpEvading then
            local basePos = runtime.pvpEvadeReturnPos or hrp.Position
            local safeY = math.max(basePos.Y + 320, 350)
            stepMoveTowards(hrp, Vector3.new(hrp.Position.X, safeY, hrp.Position.Z), cfg.tweenSpeed, dt, false)
            movedByHub = true
        end
    elseif runtime.pvpEvading then
        runtime.pvpEvading = false
        runtime.pvpEvadeReturnPos = nil
    end

    -- 1. Island Tween (khong spike 1500 studs/s de tranh rubberband; uu tien nhuong cho manualTrialGlide)
    if not movedByHub and (cfg.islandTweenEnabled["Mirage Island"] or cfg.islandTweenEnabled["Kitsune Island"] or cfg.islandTweenEnabled["Prehistoric Island"]) then
        for name, enabled in pairs(cfg.islandTweenEnabled) do
            if enabled then
                local obj = (name == "Mirage Island" and runtime.mirage) or (name == "Kitsune Island" and runtime.kitsune) or (name == "Prehistoric Island" and runtime.prehistoric)
                local islandPos = getInstancePos(obj)
                if islandPos then
                    stepMoveTowards(hrp, islandPos + Vector3.new(0, 220, 0), cfg.tweenSpeed, dt, false)
                    movedByHub = true
                    break
                end
            end
        end
    end

    -- 2. Auto Chest Mirage (an toan ca Part lan Model, khong spike 1500, chong kẹt ruong 6s)
    if not movedByHub and cfg.autoChestMirage and runtime.mirage then
        local miragePos = getInstancePos(runtime.mirage)
        if miragePos then
            local horizDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(miragePos.X, miragePos.Z)).Magnitude
            if horizDist > 1500 then
                stepMoveTowards(hrp, miragePos + Vector3.new(0, 180, 0), cfg.tweenSpeed, dt, false)
                movedByHub = true
            elseif runtime.chestTarget and runtime.chestTarget.Parent then
                local chestPos = runtime.chestTarget.Position
                if runtime.chestTargetSince > 0 and os.clock() - runtime.chestTargetSince > 6 then
                    runtime.touchedChests[runtime.chestTarget.Parent] = true
                    runtime.chestTarget = nil
                    runtime.chestTargetSince = 0
                elseif cfg.autoChestStyle == "TP" then
                    if os.clock() - runtime.lastLootTime >= 1.2 then
                        hrp.CFrame = CFrame.new(chestPos + Vector3.new(0, 2, 0))
                        runtime.touchedChests[runtime.chestTarget.Parent] = true
                        runtime.chestTarget = nil
                        runtime.chestTargetSince = 0
                        runtime.lastLootTime = os.clock()
                    end
                    movedByHub = true
                else
                    local hDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(chestPos.X, chestPos.Z)).Magnitude
                    local dest = (hDist > 35) and Vector3.new(chestPos.X, chestPos.Y + 35, chestPos.Z) or (chestPos + Vector3.new(0, 2, 0))
                    if stepMoveTowards(hrp, dest, cfg.tweenSpeed, dt, false) and hDist <= 35 then
                        runtime.touchedChests[runtime.chestTarget.Parent] = true
                        runtime.chestTarget = nil
                        runtime.chestTargetSince = 0
                    end
                    movedByHub = true
                end
            end
        end
    end

    -- 3. Fly Boat Pro (Pause Blox Fruits ShipController bang client-only OpeBusy + lai bang BodyPosition/BodyVelocity/BodyGyro goc -> muot & server sync 100%)
    if cfg.flyBoatEnabled and not runtime.boatReturnActive then
        local boat, seat = findActiveBoat(hum, hrp)
        if boat ~= runtime.currentBoat then
            releaseBoat()
            if boat and boat.Parent then
                runtime.currentBoat = boat
                runtime.boatSeat = seat
                local p = seat or boat.PrimaryPart or boat:FindFirstChildWhichIsA("BasePart")
                runtime.boatTarget = p and p.Position or nil
                runtime.boatTargetY = p and p.Position.Y or cfg.flyBoatHeight
                local _, initYaw = (p and p.CFrame or CFrame.identity):ToEulerAnglesYXZ()
                runtime.boatHoldYaw = initYaw
                runtime.boatHoverCFrame = CFrame.Angles(0, initYaw, 0)
                runtime.boatFlyActive = false
                for _, v in ipairs(boat:GetDescendants()) do
                    if v:IsA("BasePart") then
                        table.insert(runtime.boatParts, v)
                    end
                end
            end
        else
            runtime.boatSeat = seat
        end

        if runtime.currentBoat and runtime.currentBoat.Parent and seat then
            refreshSimRadius()
            local stepDt = math.min(dt, 0.05)

            if seat.Occupant == hum then
                runtime.boatFlyActive = true
                setBoatShipControllerPaused(runtime.currentBoat, true)
                ensureBoatPhysics(seat, true)
                setBoatNoClip(runtime.boatParts, true, seat)
                setNoClip(true) -- noclip luon nhan vat dang ngoi de khong dap vao vach dao khi bay xuyen

                if not runtime.boatTargetY then runtime.boatTargetY = seat.Position.Y end
                local cam = workspace.CurrentCamera
                local moveDir = Vector3.zero
                local typing = UserInputService:GetFocusedTextBox() ~= nil

                if cam then
                    local camLook = cam.CFrame.LookVector
                    local flatCamLook = Vector3.new(camLook.X, 0, camLook.Z)
                    local flatCamRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
                    local look = camLook
                    local right = cam.CFrame.RightVector
                    if cfg.flyBoatStyle ~= "Follow Camera Look" then
                        look = (flatCamLook.Magnitude > 0.01) and flatCamLook.Unit or Vector3.new(0, 0, -1)
                        right = (flatCamRight.Magnitude > 0.01) and flatCamRight.Unit or Vector3.new(1, 0, 0)
                    end

                    if not typing then
                        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += look end
                        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= look end
                        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += right end
                        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= right end
                    end

                    -- Mobile / Gamepad thumbstick fallback
                    if moveDir.Magnitude < 0.01 and hum.MoveDirection.Magnitude > 0.05 then
                        local md = hum.MoveDirection
                        if cfg.flyBoatStyle == "Follow Camera Look" then
                            local fwdAmt = (flatCamLook.Magnitude > 0.01) and md:Dot(flatCamLook.Unit) or 1
                            moveDir = (fwdAmt >= -0.2) and camLook or -camLook
                        else
                            moveDir = Vector3.new(md.X, 0, md.Z)
                        end
                    end

                    local moveVel = Vector3.zero
                    if moveDir.Magnitude > 0.01 then
                        moveVel = moveDir.Unit * cfg.flyBoatSpeed
                    end

                    local savedM = runtime.boatOrigMovers[seat]
                    local minSeaY = (savedM and savedM.seaY) or getBoatSeaY(seat, seat:FindFirstChildOfClass("BodyPosition"))
                    if cfg.flyBoatStyle == "Follow Camera Look" then
                        if math.abs(moveVel.Y) > 1 then
                            runtime.boatTargetY = math.clamp(runtime.boatTargetY + (moveVel.Y * stepDt), minSeaY, 650)
                        end
                        runtime.boatTargetY = math.clamp(runtime.boatTargetY, seat.Position.Y - 45, seat.Position.Y + 45)
                    else
                        local dy = cfg.flyBoatHeight - runtime.boatTargetY
                        local maxVertStep = math.max(cfg.flyBoatSpeed * 0.85, 160) * stepDt
                        runtime.boatTargetY = runtime.boatTargetY + math.clamp(dy, -maxVertStep, maxVertStep)
                        runtime.boatTargetY = math.clamp(runtime.boatTargetY, seat.Position.Y - 60, seat.Position.Y + 60)
                    end

                    -- Tinh yaw/pitch an toan (khong bao gio NaN gimbal lock khi nhin thang len/xuong)
                    local yaw
                    if flatCamLook.Magnitude > 0.01 then
                        yaw = math.atan2(-flatCamLook.X, -flatCamLook.Z)
                    else
                        local _, seatYaw = seat.CFrame:ToEulerAnglesYXZ()
                        yaw = seatYaw
                    end
                    local desiredRot
                    if cfg.flyBoatStyle == "Follow Camera Look" then
                        local pitch = math.clamp(math.asin(math.clamp(camLook.Y, -1, 1)), -math.rad(45), math.rad(45))
                        desiredRot = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
                    else
                        desiredRot = CFrame.Angles(0, yaw, 0)
                    end

                    driveBoatPhysics(seat, moveVel, runtime.boatTargetY, desiredRot)
                    runtime.boatHoldYaw = yaw
                    runtime.boatTarget = seat.Position
                    runtime.boatHoverCFrame = desiredRot
                    movedByHub = true
                end
            else
                -- Da roi ghe lai:
                if cfg.flyBoatOffSeatMode == "Ha Xuong Bien" then
                    -- CHI ha xuong bien & tra ve ShipController 1 LAN duy nhat, khong spam moi frame
                    if runtime.boatFlyActive then
                        runtime.boatFlyActive = false
                        ensureBoatPhysics(seat, false, true)
                        setBoatShipControllerPaused(runtime.currentBoat, false)
                        setBoatNoClip(runtime.boatParts, false)
                        runtime.boatTarget = seat.Position
                        runtime.boatTargetY = seat.Position.Y
                        runtime.boatHoverCFrame = seat.CFrame
                    end
                elseif cfg.flyBoatOffSeatMode == "Bay Theo Minh" then
                    runtime.boatFlyActive = true
                    setBoatShipControllerPaused(runtime.currentBoat, true)
                    ensureBoatPhysics(seat, true)
                    setBoatNoClip(runtime.boatParts, true, seat)
                    local savedM = runtime.boatOrigMovers[seat]
                    local minSeaY = (savedM and savedM.seaY) or getBoatSeaY(seat, seat:FindFirstChildOfClass("BodyPosition"))
                    local goalY = math.max(hrp.Position.Y + 35, minSeaY + 10)
                    local curY = runtime.boatTargetY or seat.Position.Y
                    local maxVertStep = math.max(cfg.flyBoatSpeed * 0.85, 160) * stepDt
                    runtime.boatTargetY = math.clamp(curY + math.clamp(goalY - curY, -maxVertStep, maxVertStep), seat.Position.Y - 60, seat.Position.Y + 60)

                    local diffXZ = Vector3.new(hrp.Position.X - seat.Position.X, 0, hrp.Position.Z - seat.Position.Z)
                    local distXZ = diffXZ.Magnitude
                    local followVel = Vector3.zero
                    if distXZ > 10 then
                        local spd = math.clamp(distXZ * 4, 40, math.max(cfg.flyBoatSpeed, 300))
                        followVel = diffXZ.Unit * spd
                    end
                    local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
                    local yaw = (flatLook.Magnitude > 0.01) and math.atan2(-flatLook.X, -flatLook.Z) or (runtime.boatHoldYaw or 0)
                    runtime.boatHoldYaw = yaw
                    driveBoatPhysics(seat, followVel, runtime.boatTargetY, CFrame.Angles(0, yaw, 0))
                    runtime.boatTarget = seat.Position
                elseif runtime.boatFlyActive then
                    -- Lo lung tai cho: chi kich hoat sau khi nguoi choi da ngoi bay (khong tu nhac thuyen dang dau o ben)
                    local owned = true
                    if type(isnetworkowner) == "function" then
                        local ok, res = pcall(isnetworkowner, seat)
                        if ok and res == false then owned = false end
                    end
                    if not owned then
                        -- Server da thu hoi Network Ownership khi roi ghe: tra CanCollide de dung duoc len thuyen & dong bo boatTargetY cho lan ngoi lai
                        setBoatNoClip(runtime.boatParts, false)
                        runtime.boatTargetY = seat.Position.Y
                        runtime.boatTarget = seat.Position
                    else
                        setBoatShipControllerPaused(runtime.currentBoat, true)
                        ensureBoatPhysics(seat, true)
                        setBoatNoClip(runtime.boatParts, true, seat)
                        local holdY = runtime.boatTargetY or seat.Position.Y
                        local holdYaw = runtime.boatHoldYaw
                        if not holdYaw then
                            local _, seatYaw = seat.CFrame:ToEulerAnglesYXZ()
                            holdYaw = seatYaw
                            runtime.boatHoldYaw = holdYaw
                        end
                        driveBoatPhysics(seat, Vector3.zero, holdY, CFrame.Angles(0, holdYaw, 0))
                        runtime.boatTarget = seat.Position
                    end
                end
            end
        end
    end

    -- 4. Farm Target Tweening (Elite Boss > Extended Events/Boss/Materials/Chest > Boss > Bones > Ectoplasm > Katakuri > Raid > Dungeon)
    if not movedByHub then
        local farmTarget = (cfg.autoEliteBossEnabled and runtime.autoEliteTarget)
            or runtime.extMoveModel
            or (cfg.autoBossEnabled and runtime.autoBossTarget)
            or (cfg.autoFarmBonesEnabled and runtime.autoBoneTarget)
            or (cfg.autoEctoplasmEnabled and runtime.autoEctoplasmTarget)
            or (cfg.autoKatakuriEnabled and runtime.autoKatakuriTarget)
            or (cfg.autoRaidEnabled and runtime.autoRaidTarget)
            or (cfg.autoDungeonEnabled and runtime.autoDungeonTarget)

        if farmTarget and farmTarget.Parent then
            local tHum = farmTarget:IsA("Model") and farmTarget:FindFirstChildOfClass("Humanoid")
            if tHum and tHum.Health <= 0 then
                if farmTarget == runtime.autoEliteTarget then runtime.autoEliteTarget = nil end
                if farmTarget == runtime.extMoveModel then runtime.extMoveModel = nil end
                if farmTarget == runtime.autoBossTarget then runtime.autoBossTarget = nil end
                if farmTarget == runtime.autoBoneTarget then runtime.autoBoneTarget = nil end
                if farmTarget == runtime.autoEctoplasmTarget then runtime.autoEctoplasmTarget = nil end
                if farmTarget == runtime.autoKatakuriTarget then runtime.autoKatakuriTarget = nil end
                if farmTarget == runtime.autoRaidTarget then runtime.autoRaidTarget = nil end
                if farmTarget == runtime.autoDungeonTarget then runtime.autoDungeonTarget = nil end
            else
                local tPart = resolvePart(farmTarget)
                if tPart then
                    local inWorkspace = farmTarget:IsDescendantOf(workspace)
                    local isMob = inWorkspace and farmTarget:IsA("Model") and tHum ~= nil
                    local isSeaEvt = runtime.seaEventTargetActive and (farmTarget == runtime.extMoveModel)
                    local isRaidIsland = (farmTarget == runtime.autoRaidTarget) and not isMob
                    local yOff = isSeaEvt and math.clamp(tonumber(cfg.seaEventSafeHeight) or 72, 40, 150)
                        or (isMob and runtime.safeHeight or (isRaidIsland and 65 or 20))
                    stepMoveTowards(hrp, tPart.Position + Vector3.new(0, yOff, 0), cfg.tweenSpeed, dt, isMob)
                    if isMob and not isSeaEvt and not isEliteBossName(farmTarget.Name) and not farmTarget.Name:find("%[Boss%]") then
                        bringNearbyMobs(tPart.Position)
                    elseif runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
                        releaseAllBroughtMobs()
                    end
                    movedByHub = true
                end
            end
        elseif runtime.extMovePos then
            stepMoveTowards(hrp, runtime.extMovePos, cfg.tweenSpeed, dt, false)
            movedByHub = true
        elseif runtime.farmPatrolPos then
            stepMoveTowards(hrp, runtime.farmPatrolPos, cfg.tweenSpeed, dt, false)
            movedByHub = true
        end
    end

    if not movedByHub then
        if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
            releaseAllBroughtMobs()
        end
        if not runtime.manualTrialGlide and not runtime.boatReturnActive and not state.gliding then
            ensureAntiGravity(hrp, false)
            setNoClip(false)
        end
    end
end))

-- Dungeon Target Scanner & Portal Trigger (movement handled smoothly in Heartbeat above)
spawnLoop(0.15, function()
    if not cfg.autoDungeonEnabled then
        runtime.autoDungeonTarget = nil
        return
    end
    local c = getChar()
    local myHRP = getHRP(c)
    if not myHRP then return end
    local dungeonMap = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Dungeon")
    local enemies = (workspace:FindFirstChild("Enemies") and workspace.Enemies:GetChildren()) or {}

    local function spamAllPortals()
        if not dungeonMap or not firetouchinterest then return end
        for _, room in ipairs(dungeonMap:GetChildren()) do
            local portal = room:FindFirstChild("ExitTeleporter") or room:FindFirstChild("ExitTeleport")
            local root = portal and portal:FindFirstChild("Root")
            if root then
                pcall(function()
                    firetouchinterest(myHRP, root, 0)
                    firetouchinterest(myHRP, root, 1)
                end)
            end
        end
    end

    if runtime.lastDeath > 0 and os.clock() - runtime.lastDeath < 5 then
        spamAllPortals()
    end

    local nearestDist, bestModel = math.huge, nil
    for _, e in ipairs(enemies) do
        local eHRP = e:FindFirstChild("HumanoidRootPart")
        local eHum = e:FindFirstChildOfClass("Humanoid")
        if eHRP and eHum and eHum.Health > 0 then
            local lower = e.Name:lower()
            if not (lower:find("shadow") or lower:find("blank")) then
                local isPriority = (e.Name == "PropHitboxPlaceholder")
                local d = isPriority and 0 or (myHRP.Position - eHRP.Position).Magnitude
                if d < nearestDist then
                    nearestDist = d
                    bestModel = e
                end
                if isPriority then break end
            end
        end
    end

    runtime.autoDungeonTarget = bestModel
    if not bestModel then
        spamAllPortals()
    end
end)

-- Target Scanner & Auto Equip Loop
spawnLoop(isMobile and 0.6 or 0.4, function()
    local c = getChar()
    local myHRP = getHRP(c)
    if not myHRP then return end

    -- Auto Quest Elite Boss & Auto Elite Boss (Diablo / Deandre / Urban)
    if cfg.autoQuestEliteEnabled or cfg.autoEliteBossEnabled then
        local eliteModel = findLiveEliteBoss()
        runtime.liveEliteName = eliteModel and eliteModel.Name or nil

        if cfg.autoQuestEliteEnabled then
            if not hasEliteQuest() and (eliteModel ~= nil or os.clock() - (runtime.lastEliteQuestTry or 0) >= 8) then
                tryAcceptEliteQuest(eliteModel ~= nil)
            end
        end

        if cfg.autoEliteBossEnabled then
            if eliteModel then
                runtime.autoEliteTarget = eliteModel
                runtime.lastEliteMissingTime = 0
            else
                runtime.autoEliteTarget = nil
                if cfg.autoEliteHopEnabled then
                    if runtime.lastEliteMissingTime == 0 then runtime.lastEliteMissingTime = os.clock() end
                    if os.clock() - runtime.lastEliteMissingTime > 6 then
                        runtime.lastEliteMissingTime = 0
                        executeHop()
                    end
                end
            end
        else
            runtime.autoEliteTarget = nil
            runtime.lastEliteMissingTime = 0
        end
    else
        runtime.autoEliteTarget = nil
        runtime.lastEliteMissingTime = 0
    end

    -- Extended Farm & Events Scanner (S1/S3, F2/F3, R1/R3, W2/W6, A3/A4, B5/B6, C1-C6)
    do
        local anyExt = cfg.autoGrabFruitEnabled or cfg.autoBlazeEmberEnabled
            or cfg.autoPirateRaidEnabled or cfg.autoFactoryEnabled or cfg.autoTrialV4Enabled
            or cfg.autoSeaEventEnabled or cfg.autoSharkAnchorEnabled or cfg.autoBerryEnabled
            or cfg.autoDojoTrainerEnabled or cfg.autoDragonTalonV2Enabled or cfg.autoDracoUpgradeEnabled
            or cfg.autoBossSwordEnabled
            or cfg.autoIndraEnabled or cfg.autoSoulReaperEnabled or cfg.autoMirageGearEnabled
            or cfg.autoPrehistoricEnabled or cfg.autoKitsuneEmberEnabled or cfg.autoYamaPullEnabled
            or cfg.autoTushitaEnabled or cfg.autoCdkHelperEnabled or cfg.autoSoulGuitarEnabled
            or cfg.autoTyrantEnabled or cfg.autoDragonHunterEnabled or cfg.autoRaceV2Enabled
            or cfg.autoRaceV3QuestEnabled or cfg.autoMaterialEnabled or cfg.autoChestAllMap
        if anyExt then
            local extModel, extPos, extLbl = features.scanExtended(myHRP)
            runtime.extMoveModel = extModel
            runtime.extMovePos = extPos
            runtime.extStatusLabel = extLbl
        else
            runtime.extMoveModel = nil
            runtime.extMovePos = nil
            runtime.extStatusLabel = nil
            runtime.seaEventTargetActive = false
        end
    end

    -- Auto Boss (dung cache spawn TTL 3s + bo qua regex lap)
    if cfg.autoBossEnabled then
        features.refreshSpawnCache(false)

        local found, minDist = nil, math.huge
        local function scanBossContainer(container)
            if not container then return end
            for _, e in ipairs(container:GetChildren()) do
                if e:IsA("Model") then
                    local clean = e.Name:gsub("%[.-%]", ""):match("^%s*(.-)%s*$")
                    local full = (clean and runtime.masterBossList[clean]) or (e.Name:find("%[Boss%]") and e.Name)
                    if full and (not cfg.customBossEnabled or cfg.selectedBosses[full]) then
                        local hum = e:FindFirstChildOfClass("Humanoid")
                        local eHRP = e:FindFirstChild("HumanoidRootPart")
                        if hum and hum.Health > 0 and eHRP then
                            local d = (myHRP.Position - eHRP.Position).Magnitude
                            if d < minDist then minDist = d found = e end
                        end
                    end
                end
            end
        end
        scanBossContainer(workspace:FindFirstChild("Enemies"))
        if not found then
            scanBossContainer(ReplicatedStorage)
        end

        if found then
            runtime.autoBossTarget = found
            runtime.lastBossDeadTime = 0
        else
            -- Het boss song -> tha tu do (khong treo bay tren EnemySpawns) va cho Auto Hop chay dung
            runtime.autoBossTarget = nil
            if cfg.autoBossHopEnabled then
                if runtime.lastBossDeadTime == 0 then runtime.lastBossDeadTime = os.clock() end
                if os.clock() - runtime.lastBossDeadTime > 5 then
                    runtime.lastBossDeadTime = 0
                    executeHop()
                end
            end
        end
    else
        runtime.autoBossTarget = nil
        runtime.lastBossDeadTime = 0
    end

    local nextPatrolPos, nextPatrolLabel = nil, nil

    -- Auto Bones (quet ca FortBuilderReplicatedSpawnPositionsFolder + bay thang vao diem spawn khong dung som 300 studs)
    if cfg.autoFarmBonesEnabled then
        local found, minDist = nil, math.huge
        local enemies = workspace:FindFirstChild("Enemies")
        local function isBoneMob(n)
            for _, m in ipairs(boneMobs) do if n:find(m, 1, true) then return true end end
            return false
        end
        if enemies then
            for _, e in ipairs(enemies:GetChildren()) do
                if isBoneMob(e.Name) then
                    local hum = e:FindFirstChildOfClass("Humanoid")
                    local eHRP = e:FindFirstChild("HumanoidRootPart")
                    if hum and hum.Health > 0 and eHRP then
                        local d = (myHRP.Position - eHRP.Position).Magnitude
                        if d < minDist then minDist = d found = e end
                    end
                end
            end
        end
        if found then
            features.resetPatrol("bones")
            runtime.autoBoneTarget = found
        else
            runtime.autoBoneTarget = nil
            if not nextPatrolPos then
                local pPos, idx, tot = features.pickPatrolSpawnPos(myHRP, boneMobs, "bones", {
                    Vector3.new(-8763, 142, 6035),
                    Vector3.new(-10120, 145, 5950),
                    Vector3.new(-9500, 172, 6120),
                    Vector3.new(-9580, 12, 6240),
                })
                nextPatrolPos = pPos
                nextPatrolLabel = string.format("Auto Farm Bones | Bay kich spawn quai (%d/%d)...", idx, tot)
            end
        end
    else
        runtime.autoBoneTarget = nil
    end

    -- Auto Ectoplasm (Haunted Ship - Sea 2: vao thuyen ma & diet toan bo quai)
    if cfg.autoEctoplasmEnabled then
        local eMob, ePos, eLbl = features.scanEctoplasm(myHRP)
        runtime.autoEctoplasmTarget = eMob
        if not eMob then
            if ePos and not nextPatrolPos then nextPatrolPos = ePos end
            if eLbl and not nextPatrolLabel then nextPatrolLabel = eLbl end
        end
    else
        runtime.autoEctoplasmTarget = nil
    end

    -- Auto Katakuri / Dough King (uu tien Boss + bay thang qua vat can vao 4 cum spawn Cake Land)
    if cfg.autoKatakuriEnabled then
        local found = nil
        local enemies = workspace:FindFirstChild("Enemies")
        local map = workspace:FindFirstChild("Map")
        local mirror = map and map:FindFirstChild("MirrorDimension")
        local function findExact(name)
            for _, cont in ipairs({ enemies, ReplicatedStorage }) do
                if cont then
                    for _, e in ipairs(cont:GetChildren()) do
                        if e:IsA("Model") and e.Name:find(name, 1, true) then
                            local hum = e:FindFirstChildOfClass("Humanoid")
                            if hum and hum.Health > 0 and e:FindFirstChild("HumanoidRootPart") then return e end
                        end
                    end
                end
            end
            return nil
        end
        found = findExact("Cake Prince") or findExact("Dough King")
        if not found and mirror then
            local mPart = resolvePart(mirror)
            runtime.autoKatakuriTarget = nil
            if mPart and not nextPatrolPos then
                nextPatrolPos = mPart.Position + Vector3.new(0, 20, 0)
                nextPatrolLabel = "Auto Katakuri | Bay vao Mirror Dimension..."
            end
        elseif found then
            features.resetPatrol("katakuri")
            runtime.autoKatakuriTarget = found
        else
            local minDist = math.huge
            local function isCakeMob(n)
                for _, m in ipairs(cakeMobs) do if n:find(m, 1, true) then return true end end
                return false
            end
            if enemies then
                for _, e in ipairs(enemies:GetChildren()) do
                    if isCakeMob(e.Name) then
                        local hum = e:FindFirstChildOfClass("Humanoid")
                        local eHRP = e:FindFirstChild("HumanoidRootPart")
                        if hum and hum.Health > 0 and eHRP then
                            local d = (myHRP.Position - eHRP.Position).Magnitude
                            if d < minDist then minDist = d found = e end
                        end
                    end
                end
            end
            if found then
                features.resetPatrol("katakuri")
                runtime.autoKatakuriTarget = found
            else
                runtime.autoKatakuriTarget = nil
                if not nextPatrolPos then
                    local pPos, idx, tot = features.pickPatrolSpawnPos(myHRP, cakeMobs, "katakuri", {
                        Vector3.new(-2343, 37, -12127),
                        Vector3.new(-1531, 35, -12256),
                        Vector3.new(-1829, 35, -12984),
                        Vector3.new(-2252, 51, -12850),
                    })
                    nextPatrolPos = pPos
                    nextPatrolLabel = string.format("Auto Katakuri | Bay kich spawn quai (%d/%d)...", idx, tot)
                end
            end
        end
    else
        runtime.autoKatakuriTarget = nil
    end

    runtime.farmPatrolPos = nextPatrolPos
    runtime.farmPatrolLabel = nextPatrolLabel

    -- Auto Raid (chi danh dao trong dung lane Raid cua minh; het 5 dao bi da ra spawn tu ngung bay, tu danh lai khi vao tran moi)
    if cfg.autoRaidEnabled then
        local raidMap = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("RaidMap")
        local mainGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Main")
        local topHud = mainGui and mainGui:FindFirstChild("TopHUDList")
        local raidTimer = (topHud and topHud:FindFirstChild("RaidTimer")) or (mainGui and mainGui:FindFirstChild("Timer"))

        local timerActive = (raidTimer ~= nil and raidTimer.Visible == true)
        local raidSeconds = nil
        if timerActive and raidTimer:IsA("TextLabel") then
            local m, s = tostring(raidTimer.Text):match("(%d+):(%d+)")
            if m and s then
                raidSeconds = tonumber(m) * 60 + tonumber(s)
            end
        end

        -- Quet TOAN BO children cua RaidMap (vi server co the co nhieu tran Raid song song cung ten RaidIsland1..5)
        local allIslands = {}
        local nearestAnyDist = math.huge
        local nearestAnyInfo = nil
        if raidMap then
            for _, ch in ipairs(raidMap:GetChildren()) do
                local idx = tonumber(ch.Name:match("^RaidIsland(%d+)$"))
                if idx and idx >= 1 and idx <= 5 then
                    local part = resolvePart(ch)
                    if part then
                        local d = (myHRP.Position - part.Position).Magnitude
                        local info = { idx = idx, part = part, dist = d, pos = part.Position }
                        table.insert(allIslands, info)
                        if d < nearestAnyDist then
                            nearestAnyDist = d
                            nearestAnyInfo = info
                        end
                    end
                end
            end
        end

        local inRaid = (#allIslands > 0) and (nearestAnyDist <= 2600) and (raidTimer == nil or timerActive)

        if not inRaid then
            runtime.autoRaidTarget = nil
            runtime.raidIslandEmptySince = 0
            runtime.raidFoughtOnIsland = false
            runtime.lastRaidSeconds = 0
            runtime.raidLaneX = nil
            table.clear(runtime.clearedRaidIslands)
        else
            -- Khoa truc X cua lane Raid hien tai va cap nhat theo dao dang dung (tranh lech X ~567 studs o Dao 5 Raid Bang)
            if not runtime.raidLaneX and nearestAnyInfo then
                runtime.raidLaneX = nearestAnyInfo.pos.X
            elseif nearestAnyInfo and nearestAnyInfo.dist < 350 and math.abs(nearestAnyInfo.pos.X - runtime.raidLaneX) <= 950 then
                runtime.raidLaneX = nearestAnyInfo.pos.X
            end

            -- Chi giu cac dao thuoc dung lane Raid cua ban than (|dX| <= 950 va trong tam 2600 studs; Raid nguoi khac lech > 1300 studs)
            local islands = {}
            local island1Dist = math.huge
            for _, info in ipairs(allIslands) do
                if (not runtime.raidLaneX or math.abs(info.pos.X - runtime.raidLaneX) <= 950) and info.dist <= 2600 then
                    table.insert(islands, info)
                    if info.idx == 1 and info.dist < island1Dist then
                        island1Dist = info.dist
                    end
                end
            end

            -- Phat hien tran Raid moi (dong ho nhay tang lai hoac quay ve dao 1 sau khi da don dao 5)
            if (raidSeconds and runtime.lastRaidSeconds > 0 and raidSeconds > runtime.lastRaidSeconds + 25)
                or (island1Dist < 400 and runtime.clearedRaidIslands[5]) then
                table.clear(runtime.clearedRaidIslands)
                runtime.raidIslandEmptySince = 0
                runtime.raidFoughtOnIsland = false
                if nearestAnyInfo then runtime.raidLaneX = nearestAnyInfo.pos.X end
            end
            if raidSeconds then
                runtime.lastRaidSeconds = raidSeconds
            end

            local found, minDist = nil, math.huge
            local enemies = workspace:FindFirstChild("Enemies")
            if enemies then
                for _, e in ipairs(enemies:GetChildren()) do
                    local lower = e.Name:lower()
                    if not (lower:find("shadow") or lower:find("blank")) then
                        local hum = e:FindFirstChildOfClass("Humanoid")
                        local eHRP = e:FindFirstChild("HumanoidRootPart")
                        if hum and hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead and eHRP then
                            local d = (myHRP.Position - eHRP.Position).Magnitude
                            local sameLane = (not runtime.raidLaneX) or (math.abs(eHRP.Position.X - runtime.raidLaneX) <= 950)
                            if sameLane and d <= 1200 and d < minDist then
                                minDist = d
                                found = e
                            end
                        end
                    end
                end
            end

            if found then
                runtime.raidIslandEmptySince = 0
                runtime.raidFoughtOnIsland = true
            else
                local nearestUncleared, nearestUnclearedDist = nil, math.huge
                for _, info in ipairs(islands) do
                    if not runtime.clearedRaidIslands[info.idx] and info.dist < nearestUnclearedDist then
                        nearestUnclearedDist = info.dist
                        nearestUncleared = info
                    end
                end

                if nearestUncleared then
                    if nearestUncleared.dist < 300 then
                        local waitNeeded = runtime.raidFoughtOnIsland and 0.45 or 1.2
                        if runtime.raidIslandEmptySince == 0 then
                            runtime.raidIslandEmptySince = os.clock()
                        elseif os.clock() - runtime.raidIslandEmptySince >= waitNeeded then
                            for i = 1, nearestUncleared.idx do
                                runtime.clearedRaidIslands[i] = true
                            end
                            runtime.raidIslandEmptySince = 0
                            runtime.raidFoughtOnIsland = false
                            nearestUncleared, nearestUnclearedDist = nil, math.huge
                            for _, info in ipairs(islands) do
                                if not runtime.clearedRaidIslands[info.idx] and info.dist < nearestUnclearedDist then
                                    nearestUnclearedDist = info.dist
                                    nearestUncleared = info
                                end
                            end
                        end
                    else
                        runtime.raidIslandEmptySince = 0
                    end
                    found = nearestUncleared and nearestUncleared.part or nil
                end
            end

            runtime.autoRaidTarget = found
        end
    elseif runtime.autoRaidTarget ~= nil or runtime.raidLaneX ~= nil or runtime.raidIslandEmptySince ~= 0 or runtime.raidFoughtOnIsland or next(runtime.clearedRaidIslands) ~= nil then
        runtime.autoRaidTarget = nil
        runtime.raidIslandEmptySince = 0
        runtime.raidFoughtOnIsland = false
        runtime.lastRaidSeconds = 0
        runtime.raidLaneX = nil
        table.clear(runtime.clearedRaidIslands)
    end

    -- Auto Equip & Smart Mastery Switch while farming
    local activeTarget = runtime.autoEliteTarget or runtime.extMoveModel or runtime.autoBossTarget or runtime.autoBoneTarget or runtime.autoEctoplasmTarget or runtime.autoKatakuriTarget or runtime.autoRaidTarget or runtime.autoDungeonTarget
    local masteryHandledEquip = false
    if cfg.smartMasteryEnabled then
        local mTarget = nil
        local mPart = nil
        local mHum = nil
        if activeTarget and activeTarget.Parent and activeTarget:IsA("Model") then
            local h = activeTarget:FindFirstChildOfClass("Humanoid")
            local p = resolvePart(activeTarget)
            if h and h.Health > 0 and h.MaxHealth > 0 and p and (myHRP.Position - p.Position).Magnitude < 160 then
                mTarget, mPart, mHum = activeTarget, p, h
            end
        end
        if not mTarget then
            local nearMobs = getAuraTargets(130, true, false)
            if #nearMobs > 0 and nearMobs[1].model then
                local h = nearMobs[1].model:FindFirstChildOfClass("Humanoid")
                if h and h.Health > 0 and h.MaxHealth > 0 then
                    mTarget, mPart, mHum = nearMobs[1].model, nearMobs[1].part, h
                end
            end
        end

        if mTarget and mPart and mHum then
            masteryHandledEquip = true
            local hpPct = (mHum.Health / mHum.MaxHealth) * 100
            if hpPct <= (cfg.masteryHpThreshold or 25) then
                runtime.masteryFinishActive = true
                equipToolByType(cfg.masteryFinishWeapon)
                if os.clock() - runtime.lastMasterySkillCast >= cfg.autoSkillDelay then
                    local hasAnySkill = false
                    for _, enabled in pairs(cfg.masterySkillKeys) do
                        if enabled then hasAnySkill = true break end
                    end
                    if hasAnySkill then
                        ensureSilentAimHook()
                        local vel = mPart.AssemblyLinearVelocity
                        _G.J4F_SKILL_FARM_SILENT.active = true
                        _G.J4F_SKILL_FARM_SILENT.pos = mPart.Position + Vector3.new(vel.X, math.clamp(vel.Y, -40, 40), vel.Z) * 0.08
                        _G.J4F_SKILL_FARM_SILENT.part = mPart

                        runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
                        local myTok = runtime.skillSilentToken
                        task.delay(0.25, function()
                            if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
                                _G.J4F_SKILL_FARM_SILENT.active = false
                                _G.J4F_SKILL_FARM_SILENT.pos = nil
                                _G.J4F_SKILL_FARM_SILENT.part = nil
                            end
                        end)

                        runtime.lastMasterySkillCast = os.clock()
                        for keyName, keyEnum in pairs(keyNameMap) do
                            if cfg.masterySkillKeys[keyName] then
                                castSkillNative(keyEnum, 0.06)
                            end
                        end
                    end
                end
            else
                runtime.masteryFinishActive = false
                equipToolByType(cfg.masteryDrainWeapon)
            end
        else
            runtime.masteryFinishActive = false
        end
    else
        runtime.masteryFinishActive = false
    end

    if not masteryHandledEquip then
        if activeTarget then
            local tPart = resolvePart(activeTarget)
            if tPart and (myHRP.Position - tPart.Position).Magnitude < 150 then
                if cfg.autoEquipType == "Blox Fruit" or not (cfg.auraFruitEnabled and cfg.autoEquipFruit) then
                    equipToolByType(cfg.autoEquipType)
                end
            end
        elseif cfg.autoEquipEnabled then
            local nearby = getAuraTargets(120, cfg.auraTargetMobs, cfg.auraTargetPlayers)
            if #nearby > 0 then
                equipToolByType(cfg.autoEquipType)
            end
        end
    end

    -- Auto Skill trigger (fake input qua Global.casFunc -> vua chat vua dung chieu + Silent Quai rieng)
    if cfg.autoSkillEnabled and not (cfg.smartMasteryEnabled and runtime.masteryFinishActive) and (os.clock() - runtime.lastSkillCast >= cfg.autoSkillDelay) then
        local nearby = getAuraTargets(120, cfg.auraTargetMobs, cfg.auraTargetPlayers)
        if #nearby > 0 then
            local tgt = nearby[1]
            local tPart = tgt and tgt.part
            if tPart and tPart.Parent then
                ensureSilentAimHook()
                local vel = tPart.AssemblyLinearVelocity
                _G.J4F_SKILL_FARM_SILENT.active = true
                _G.J4F_SKILL_FARM_SILENT.pos = tPart.Position + Vector3.new(vel.X, math.clamp(vel.Y, -40, 40), vel.Z) * 0.08
                _G.J4F_SKILL_FARM_SILENT.part = tPart

                runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
                local myTok = runtime.skillSilentToken
                task.delay(0.25, function()
                    if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
                        _G.J4F_SKILL_FARM_SILENT.active = false
                        _G.J4F_SKILL_FARM_SILENT.pos = nil
                        _G.J4F_SKILL_FARM_SILENT.part = nil
                    end
                end)
            end

            runtime.lastSkillCast = os.clock()
            for keyName, keyEnum in pairs(keyNameMap) do
                if cfg.autoSkillKeys[keyName] then
                    castSkillNative(keyEnum, 0.06)
                end
            end
        end
    end

    updatePlayerESP()
    uiRefs.updateFarmStatus()
end)

-- Secondary Background Poller (Buso, Hitbox, Islands, Boats, Chests)
spawnLoop(0.5, function()
    local c = getChar()
    local hrp = getHRP(c)
    if hrp then
        runtime.safeHeight = (hrp:FindFirstChild("Buddha") or hrp:FindFirstChild("Buddha2")) and 45 or cfg.farmHeight
    end
    if cfg.autoBusoEnabled and c and not c:FindFirstChild("HasBuso") then
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("Buso") end) end
    end
    if cfg.autoObservationEnabled and c then
        tryActivateObservation(c)
    end
    if cfg.autoActiveV4Enabled and c then
        tryActivateRaceV4(c)
    end

    for tt, en in pairs(cfg.hitboxEnabled) do
        if en then expandHitbox(tt) end
    end

    updateBoatSpeeds()
    if cfg.autoFishingEnabled then
        features.stepFishingPoll()
    end

    local needIslands = cfg.autoChestMirage or cfg.autoMirageGearEnabled or cfg.mirageGearEspEnabled or cfg.islandTweenEnabled["Mirage Island"] or cfg.islandEspList["Mirage Island"]
    local needKitsune = cfg.autoKitsuneEmberEnabled or cfg.islandTweenEnabled["Kitsune Island"] or cfg.islandEspList["Kitsune Island"]
    local needPre = cfg.autoPrehistoricEnabled or cfg.islandTweenEnabled["Prehistoric Island"] or cfg.islandEspList["Prehistoric Island"]
    if needIslands then runtime.mirage = findIsland("Mirage Island") end
    if needKitsune then runtime.kitsune = findIsland("Kitsune Island") end
    if needPre then runtime.prehistoric = findIsland("Prehistoric Island") end
    updateIslandESP()

    if cfg.autoChestMirage and runtime.mirage and hrp then
        local chestFolder = workspace:FindFirstChild("ChestModels")
        if chestFolder then
            local bestChest, bestDist = nil, math.huge
            for _, chest in ipairs(chestFolder:GetChildren()) do
                if not runtime.touchedChests[chest] then
                    local n = chest.Name:lower()
                    if cfg.autoChestType == "All" or (cfg.autoChestType == "Fragment" and n:find("fragment")) or (cfg.autoChestType == "Mirage" and n:find("mirage")) then
                        local p = resolvePart(chest)
                        if p then
                            local d = (hrp.Position - p.Position).Magnitude
                            if d < bestDist then
                                bestDist = d
                                bestChest = p
                            end
                        end
                    end
                end
            end
            if bestChest ~= runtime.chestTarget then
                runtime.chestTarget = bestChest
                runtime.chestTargetSince = bestChest and os.clock() or 0
            end
            if #chestFolder:GetChildren() == 0 then
                table.clear(runtime.touchedChests)
            end
        end
    else
        runtime.chestTarget = nil
        runtime.chestTargetSince = 0
    end
end)

-- Slow 1s Loop (Katakuri Spawner, Race V3/V4, Bones Trade, Fruit Store/Random, Fruit ESP, UI Unload)
local last2s, last10s = 0, 0
spawnLoop(1.0, function()
    if Fluent and Fluent.Unloaded and state.alive then
        if cleanupSelf then pcall(cleanupSelf) end
        return
    end
    local now = os.clock()
    if runtime.pvpDropdownDirty and not (Window and Window.Minimized) and uiRefs.refreshPvpDropdowns then
        runtime.pvpDropdownDirty = false
        pcall(uiRefs.refreshPvpDropdowns)
    end
    uiRefs.updateServerStatus()
    if uiRefs.updateStatusTab then uiRefs.updateStatusTab(false) end
    updateFruitESP()
    updateBerryESP()
    features.updateFlowerESP()
    features.updateMirageGearESP()
    if uiRefs.moonStatusPara and not (Window and Window.Minimized) then
        local _, moonStr, _, mInfo = features.getMoonInfo()
        local mDesc = (mInfo and mInfo.fullDesc) or moonStr
        if mDesc ~= runtime.lastMoonStatusText then
            runtime.lastMoonStatusText = mDesc
            pcall(function() uiRefs.moonStatusPara:SetDesc(mDesc) end)
        end
    end
    if cfg.autoSpawnKatakuri then
        local commF = getCommF()
        if commF then
            pcall(function()
                commF:InvokeServer("CakePrinceSpawner", true)
                task.wait(0.1)
                commF:InvokeServer("CakePrinceSpawner")
            end)
        end
    end
    if cfg.autoRaceV3Enabled then
        local commE = getCommE()
        if commE then pcall(function() commE:FireServer("ActivateAbility") end) end
    end
    if cfg.autoStoreFruitEnabled then
        storeAllFruits()
    end
    if cfg.autoUpgradeRaceEnabled then
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("UpgradeRace", "Buy") end) end
    end
    if cfg.autoTradeBonesEnabled and now - last2s >= 2 then
        last2s = now
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("Bones", "Buy", 1, 1) end) end
    end
    if cfg.autoRandomFruitEnabled and now - last10s >= 10 then
        last10s = now
        local commF = getCommF()
        if commF then pcall(function() commF:InvokeServer("Cousin", "Buy", "DLCBoxData") end) end
    end
    if cfg.autoQuestEliteEnabled or cfg.autoEliteBossEnabled then
        refreshEliteProgress(false)
        updateEliteStatus()
    end
    if cfg.autoCraftEnabled and (now - (runtime.lastCraftAutoTry or 0) >= 8) then
        runtime.lastCraftAutoTry = now
        task.spawn(function()
            local canCraft = features.checkCraftRecipe(cfg.selectedCraftRecipe)
            if canCraft then
                features.craftRecipeKey(cfg.selectedCraftRecipe, cfg.craftQuantity, false)
            end
        end)
    end
    if cfg.autoChainGodhumanEnabled then
        features.stepFightingStyleChain()
    end
    if cfg.autoBuyLegendSwordEnabled and (now - (runtime.lastSwordDealerTry or 0) >= 8) then
        runtime.lastSwordDealerTry = now
        features.checkLegendarySwordDealer(true)
    end
    if cfg.autoBuyHakiColorEnabled and (now - (runtime.lastHakiDealerTry or 0) >= 8) then
        runtime.lastHakiDealerTry = now
        features.checkHakiColorDealer(true)
    end
    if cfg.webhookEnabled and tostring(cfg.webhookUrl or "") ~= "" then
        features.pollWebhookEvents()
    end
    if cfg.pvpAutoEnablePvp and now - runtime.pvpLastEnableTry >= 3 then
        local attrDis = (player:GetAttribute("PvpDisabled") == true)
        local main = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Main")
        local bottom = main and main:FindFirstChild("BottomHUDList")
        local pvpDis = (bottom and bottom:FindFirstChild("PvpDisabled")) or (main and main:FindFirstChild("PvpDisabled"))
        local guiDis = (pvpDis ~= nil and pvpDis:IsA("GuiObject") and pvpDis.Visible == true)
        if attrDis or guiDis then
            runtime.pvpLastEnableTry = now
            local commF = getCommF()
            if commF then pcall(function() commF:InvokeServer("EnablePvp") end) end
        end
    end
    if now % 300 < 1.2 then
        pruneHopHistory()
    end
end)

-- PvP RenderStepped Loop (FOV Circle + Silent Aim State + Camera Lock + Spectate)
trackConn(RunService.RenderStepped:Connect(function()
    if not state.alive then return end
    if not cfg.pvpAimEnabled and not cfg.pvpSpectateEnabled and not runtime.pvpEvading and not cfg.pvpShowFov then
        if not runtime.pvpIdleCleaned then
            runtime.pvpCachedTarget = nil
            runtime.pvpCachedHRP = nil
            runtime.pvpCachedHum = nil
            runtime.pvpLastTargetScan = 0
            runtime.pvpLockedPlayer = nil
            if runtime.pvpFovCircle then
                runtime.pvpFovCircle:SetVisible(false)
            end
            if _G.J4F_SILENT_STATE then
                _G.J4F_SILENT_STATE.active = false
                _G.J4F_SILENT_STATE.pos = nil
                _G.J4F_SILENT_STATE.part = nil
            end
            local cam = workspace.CurrentCamera
            local myHum = getHum()
            if cam and myHum and cam.CameraSubject ~= myHum and cam.CameraSubject and cam.CameraSubject:IsA("Humanoid") then
                pcall(function() cam.CameraSubject = myHum end)
            end
            local idleStr = "Chua khoa muc tieu nao."
            if runtime.pvpStatusText ~= idleStr then
                runtime.pvpStatusText = idleStr
                if uiRefs.pvpStatusPara then pcall(function() uiRefs.pvpStatusPara:SetDesc(idleStr) end) end
            end
            runtime.pvpIdleCleaned = true
        end
        return
    end
    runtime.pvpIdleCleaned = false

    local needTarget = cfg.pvpAimEnabled or cfg.pvpSpectateEnabled
    local tPlayer, tHRP, tHum = nil, nil, nil
    if needTarget then
        local now = os.clock()
        local cachedValid = runtime.pvpCachedHRP and runtime.pvpCachedHRP.Parent
            and runtime.pvpCachedHum and runtime.pvpCachedHum.Parent and runtime.pvpCachedHum.Health > 0
        if not cachedValid or now - runtime.pvpLastTargetScan >= 0.08 then
            runtime.pvpCachedTarget, runtime.pvpCachedHRP, runtime.pvpCachedHum = findPvpTarget()
            runtime.pvpLastTargetScan = now
        end
        tPlayer, tHRP, tHum = runtime.pvpCachedTarget, runtime.pvpCachedHRP, runtime.pvpCachedHum
    else
        runtime.pvpCachedTarget = nil
        runtime.pvpCachedHRP = nil
        runtime.pvpCachedHum = nil
        runtime.pvpLastTargetScan = 0
    end
    runtime.pvpLockedPlayer = tPlayer

    -- Update FOV circle (ScreenGui + UIStroke: luon hien tren moi executor PC/Mobile khi bat Hien Vong FOV)
    local fov = runtime.pvpFovCircle
    if cfg.pvpShowFov then
        fov = ensureFovCircle()
        if fov then
            local cam = workspace.CurrentCamera
            local center = (cfg.pvpFovCenter and cam) and Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5) or UserInputService:GetMouseLocation()
            local ringColor = (cfg.pvpAimEnabled and tPlayer) and ESP_COLORS.fovLocked or ESP_COLORS.fovIdle
            fov:Update(center, cfg.pvpFovRadius or 220, ringColor, true)
        end
    elseif fov then
        fov:SetVisible(false)
    end

    -- Silent Aim vs Camera Lock
    if cfg.pvpAimEnabled and tPlayer and tHRP then
        local predPos = getPredictedAimPos(tHRP)
        if cfg.pvpAimMode == "Silent Aim" then
            ensureSilentAimHook()
            _G.J4F_SILENT_STATE.active = true
            _G.J4F_SILENT_STATE.pos = predPos
            _G.J4F_SILENT_STATE.part = tHRP
        else
            _G.J4F_SILENT_STATE.active = false
            _G.J4F_SILENT_STATE.pos = nil
            _G.J4F_SILENT_STATE.part = nil
            local cam = workspace.CurrentCamera
            if cam and not cfg.pvpSpectateEnabled then
                local goalCF = CFrame.lookAt(cam.CFrame.Position, predPos)
                cam.CFrame = cam.CFrame:Lerp(goalCF, math.clamp(cfg.pvpCamSmooth or 0.35, 0.05, 1))
            end
        end
    else
        _G.J4F_SILENT_STATE.active = false
        _G.J4F_SILENT_STATE.pos = nil
        _G.J4F_SILENT_STATE.part = nil
    end

    -- Spectate
    if cfg.pvpSpectateEnabled and tHum and tHum.Parent then
        local cam = workspace.CurrentCamera
        if cam and cam.CameraSubject ~= tHum then
            pcall(function() cam.CameraSubject = tHum end)
        end
    elseif not cfg.pvpSpectateEnabled then
        local cam = workspace.CurrentCamera
        local myHum = getHum()
        if cam and myHum and cam.CameraSubject ~= myHum and cam.CameraSubject and cam.CameraSubject:IsA("Humanoid") then
            pcall(function() cam.CameraSubject = myHum end)
        end
    end

    -- Cap nhat trang thai muc tieu tren UI (chi ghi khi menu dang mo va chuoi thay doi)
    if not (Window and Window.Minimized) then
        local statusStr
        if tPlayer and tHRP and tHum then
            local myHRP = getHRP()
            local dist = myHRP and math.floor((myHRP.Position - tHRP.Position).Magnitude) or 0
            statusStr = string.format("[%s] %s | HP: %d/%d | %dm", cfg.pvpAimMode, tPlayer.Name, math.floor(tHum.Health), math.floor(tHum.MaxHealth), dist)
        elseif runtime.pvpEvading then
            statusStr = "Dang Sky-Evade ne don cho hoi mau..."
        else
            statusStr = "Chua khoa muc tieu nao."
        end
        if statusStr ~= runtime.pvpStatusText then
            runtime.pvpStatusText = statusStr
            if uiRefs.pvpStatusPara then pcall(function() uiRefs.pvpStatusPara:SetDesc(statusStr) end) end
        end
    end
end))

trackConn(player.Idled:Connect(function()
    if cfg.antiAfkEnabled and workspace.CurrentCamera then
        pcall(function()
            VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
            task.wait(0.5)
            VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
        end)
    end
end))

--============================================================
-- CLEANUP REGISTRATION
--============================================================
cleanupSelf = function()
    if not state.alive then return end
    cfgMgr.flushSave()
    state.alive = false
    runtime.hopInProgress = false
    runtime.manualTrialGlide = false
    runtime.boatReturnActive = false
    runtime.autoEliteTarget = nil
    runtime.autoEctoplasmTarget = nil
    runtime.farmPatrolPos = nil
    runtime.farmPatrolLabel = nil
    runtime.pvpEvading = false
    runtime.pvpCachedTarget = nil
    runtime.pvpCachedHRP = nil
    runtime.pvpCachedHum = nil
    runtime.pvpLastTargetScan = 0
    if _G.J4F_SILENT_STATE then
        _G.J4F_SILENT_STATE.active = false
        _G.J4F_SILENT_STATE.pos = nil
        _G.J4F_SILENT_STATE.part = nil
    end
    if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
    if _G.J4F_GUN_FARM_SILENT then
        _G.J4F_GUN_FARM_SILENT.active = false
        _G.J4F_GUN_FARM_SILENT.pos = nil
    end
    if _G.J4F_SKILL_FARM_SILENT then
        _G.J4F_SKILL_FARM_SILENT.active = false
        _G.J4F_SKILL_FARM_SILENT.pos = nil
        _G.J4F_SKILL_FARM_SILENT.part = nil
    end
    if runtime.pvpFovCircle then
        pcall(function() runtime.pvpFovCircle:Remove() end)
        runtime.pvpFovCircle = nil
    end
    restoreSpectateCamera()
    clearCharConns()
    if runtime.auraConnection then
        pcall(function() runtime.auraConnection:Disconnect() end)
        runtime.auraConnection = nil
    end
    if runtime.auraRenderConnection then
        pcall(function() runtime.auraRenderConnection:Disconnect() end)
        runtime.auraRenderConnection = nil
    end
    if runtime.auraSteppedConnection then
        pcall(function() runtime.auraSteppedConnection:Disconnect() end)
        runtime.auraSteppedConnection = nil
    end
    if runtime.fruitConnection then
        pcall(function() runtime.fruitConnection:Disconnect() end)
        runtime.fruitConnection = nil
    end
    if runtime.gunShootConnection then
        pcall(function() runtime.gunShootConnection:Disconnect() end)
        runtime.gunShootConnection = nil
    end
    if runtime.masteryConnection then
        pcall(function() runtime.masteryConnection:Disconnect() end)
        runtime.masteryConnection = nil
    end
    if runtime.seaRockConn then
        pcall(function() runtime.seaRockConn:Disconnect() end)
        runtime.seaRockConn = nil
    end
    if runtime.seaRockExcludeZone then
        pcall(function() runtime.seaRockExcludeZone:Destroy() end)
        runtime.seaRockExcludeZone = nil
    end
    runtime.masteryFinishActive = false
    runtime.smartTpActive = false
    runtime.seaEventTargetActive = false
    runtime.seaEventBoatDriving = false
    if uiRefs then uiRefs.activeSliderApply = nil end
    if runtime.blazeEmberConn then pcall(function() runtime.blazeEmberConn:Disconnect() end); runtime.blazeEmberConn = nil end
    if runtime.fishingConn then pcall(function() runtime.fishingConn:Disconnect() end); runtime.fishingConn = nil end
    if runtime.fishingRemoteConn then pcall(function() runtime.fishingRemoteConn:Disconnect() end); runtime.fishingRemoteConn = nil end
    syncNoClipConns(false)
    for _, conn in ipairs(state.connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(state.connections)
    uiRefs.setFpsBoost(false)
    ensureAntiGravity(getHRP(), false)
    setNoClip(false)
    releaseAllBroughtMobs()
    releaseBoat()
    for _, tt in ipairs({ "self", "others", "mob" }) do
        disableHitbox(tt)
    end
    clearBillboardMap(state.espBillboards)
    clearBillboardMap(state.islandEspBillboards)
    clearBillboardMap(state.fruitEspBillboards)
    clearBillboardMap(state.flowerEspBillboards)
    clearBillboardMap(state.gearEspBillboards)
    clearBerryESP()
    if state.lastFoamState ~= nil then
        pcall(function() workspace._WorldOrigin["Foam;"].CanCollide = false end)
    end
    local c = getChar()
    if c then
        pcall(function()
            c:SetAttribute("AttackSpeedMultiplier", 1)
            c:SetAttribute("FruitTAPCooldown", 0)
            c:SetAttribute("SkyjumpBoost", nil)
            if state.dashModified then
                c:SetAttribute("DashLength", nil)
                state.dashModified = false
            end
            local h = getHum(c)
            if h then
                h.JumpHeight = 7.2
                h.UseJumpPower = true
            end
        end)
    end
    if toggleBtnGui then
        pcall(function() toggleBtnGui:Destroy() end)
        toggleBtnGui = nil
    end
    if Fluent and not Fluent.Unloaded then
        pcall(function() Fluent:Destroy() end)
    end
    if _G.J4F_WINDOW == Window then
        _G.J4F_WINDOW = nil
    end
    if _G.J4F_BF_CLEANUP_V2 == cleanupSelf then
        _G.J4F_BF_CLEANUP_V2 = nil
    end
    _G.J4F_DIAG = nil
end
_G.J4F_BF_CLEANUP_V2 = cleanupSelf

if _G.J4F_DEBUG == true then
    _G.J4F_DIAG = { cfg = cfg, runtime = runtime, state = state, scanServers = scanServerBrowser, filterServers = filterAndSortServers }
else
    _G.J4F_DIAG = nil
end
if cfg.fpsBoostEnabled then
    uiRefs.setFpsBoost(true)
end
if (cfg.pvpAimEnabled and cfg.pvpAimMode == "Silent Aim") or cfg.autoSkillEnabled or cfg.smartMasteryEnabled then
    ensureSilentAimHook()
end
if cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
    ensureGunTargetHook()
end
if toggleBtnRef and toggleBtnRef.Parent then
    pcall(function() toggleBtnRef.Text = "J4F Hub" end)
end
syncCombatConnections()
features.syncBlazeEmberConn()
features.syncFishingConn()
applyFastM1()
uiRefs.updateFarmStatus()
uiRefs.updateServerStatus()
if uiRefs.updateStatusTab then uiRefs.updateStatusTab(true) end
uiRefs.updateConfigStatus()
updateEliteStatus()
notify("J4F Blox Fruits", string.format("Da tai xong 10/10 tab (%.1fs)! Moi tinh nang da san sang.", os.clock() - loadStartedAt), nil, 4)

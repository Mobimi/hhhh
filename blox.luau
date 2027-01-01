-- J4F Blox Fruits Hub (Bundled from bf-hub-src/01..09 - Optimized Modular Edition)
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
local roots = {}
local okH, g1 = pcall(function() return type(gethui) == "function" and gethui() or nil end)
if okH and g1 then table.insert(roots, g1) end
local okC, cg = pcall(function() return game:GetService("CoreGui") end)
if okC and cg and cg ~= g1 then table.insert(roots, cg) end
local killNames = {
J4F_FovOverlay = true,
J4F_NotifyGui = true,
J4F_TogglePill = true,
J4F_AfkOverlay = true,
Fluent = true,
FluentNotifications = true,
}
for _, root in ipairs(roots) do
local okCh, children = pcall(function() return root:GetChildren() end)
if okCh and children then
for _, ch in ipairs(children) do
pcall(function()
local shouldKill = killNames[ch.Name] == true or ch:GetAttribute("J4F_HubGui") == true
if not shouldKill and ch.Name == "ScreenGui" and ch:IsA("ScreenGui") then
if ch:FindFirstChild("J4F_DropdownPopup", true) then
shouldKill = true
else
for _, d in ipairs(ch:GetDescendants()) do
if d:IsA("TextLabel") and d.Text == "J4F Blox Fruits" then
shouldKill = true
break
end
end
end
end
if shouldKill then
ch:Destroy()
end
end)
end
end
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
local TweenService = game:GetService("TweenService")
local cachedPromptOverlay = nil
pcall(function()
local cg = game:GetService("CoreGui")
local rpg = cg and cg:FindFirstChild("RobloxPromptGui")
cachedPromptOverlay = rpg and rpg:FindFirstChild("promptOverlay") or nil
end)
local player = Players.LocalPlayer
while not player do
Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
player = Players.LocalPlayer
end
local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local state = {
alive = true,
char = nil,
hrp = nil,
hum = nil,
connections = {},
charConnections = {},
billboards = {},
espBillboards = {},
islandEspBillboards = {},
fruitEspBillboards = {},
berryEspBillboards = {},
flowerEspBillboards = {},
gearEspBillboards = {},
candyEspBillboards = {},
originalHitbox = setmetatable({}, { __mode = "k" }),
tweenVelocity = nil,
tweenAttachment = nil,
tweenCurVel = Vector3.zero,
tweenLastPos = nil,
tweenRbCooldownUntil = 0,
activeTween = nil,
activeTweenGoal = nil,
activeTweenSpeed = 0,
activeTweenHrp = nil,
origFog = nil,
origMaxZoom = nil,
afkOverlayGui = nil,
rejoinConn = nil,
rejoinErrConn = nil,
rejoinPollToken = 0,
promptOverlay = cachedPromptOverlay,
adminHopConn = nil,
gliding = false,
noclipActive = false,
noclipSteppedConn = nil,
noclipClimbHum = nil,
charAttachToken = 0,
noclipTouched = setmetatable({}, { __mode = "k" }),
lastFoamState = nil,
dashModified = false,
unbreakableModified = false,
quickReloadModified = false,
gameFastModeSeq = 0,
simRadiusOverridden = false,
origSimRadius = nil,
origMaxSimRadius = nil,
applyingCharAttr = false,
fpsBoost = {
active = false,
origGlobalShadows = nil,
origWater = nil,
origFastMode = nil,
origCloudsEnabled = nil,
origEffects = setmetatable({}, { __mode = "k" }),
origTextures = setmetatable({}, { __mode = "k" }),
origSurfaceApps = {},
origDragonstormFx = {},
saStorage = nil,
descConn = nil,
lightingConn = nil,
},
}
local cfg
local runtime
local cfgMgr = {}
local uiRefs = {}
local features = {}
local Hub = {}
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
local charParts = {}
Hub.charParts = charParts
function Hub.refreshCharParts(c)
table.clear(charParts)
state.charPartsOwner = c
if not c then return end
for _, v in ipairs(c:GetDescendants()) do
if v:IsA("BasePart") then
table.insert(charParts, v)
end
end
end
function Hub.setCachedChar(c)
state.char = c
state.hrp = c and c:FindFirstChild("HumanoidRootPart") or nil
state.hum = c and c:FindFirstChildOfClass("Humanoid") or nil
end
local function getChar()
local c = state.char
if c and c.Parent and player.Character == c then
return c
end
c = player.Character
state.char = c
if not c then
state.hrp = nil
state.hum = nil
end
return c
end
local function getHRP(c)
if not c or c == state.char then
local cur = c or getChar()
if not cur then return nil end
local h = state.hrp
if h and h.Parent == cur then return h end
h = cur:FindFirstChild("HumanoidRootPart")
state.hrp = h
return h
end
return c:FindFirstChild("HumanoidRootPart")
end
local function getHum(c)
if not c or c == state.char then
local cur = c or getChar()
if not cur then return nil end
local h = state.hum
if h and h.Parent == cur then return h end
h = cur:FindFirstChildOfClass("Humanoid")
state.hum = h
return h
end
return c:FindFirstChildOfClass("Humanoid")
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
local function getInstancePos(obj)
if not obj or not obj.Parent then return nil end
if obj:IsA("BasePart") then return obj.Position end
if obj:IsA("Model") then
local ok, cf = pcall(obj.GetPivot, obj)
if ok and cf then return cf.Position end
local p = resolvePart(obj)
return p and p.Position or nil
end
local p = resolvePart(obj)
return p and p.Position or nil
end
local function isDroppedFruitObject(obj)
if not obj or obj.Parent ~= workspace then return false end
local isTool = obj:IsA("Tool")
if not isTool and not obj:IsA("Model") then return false end
local hasFruitTag = CollectionService:HasTag(obj, "Fruit")
local hasOrigName = obj:GetAttribute("OriginalName") ~= nil
if not hasFruitTag and not hasOrigName and not obj.Name:find("Fruit", 1, true) then
return false
end
if obj:FindFirstChildOfClass("Humanoid") then return false end
if not isTool then
if obj:FindFirstChild("statue") or obj:FindFirstChild("podium") or obj:FindFirstChild("AuraRoot") then
return false
end
end
if hasFruitTag or hasOrigName then return true end
local handle = obj:FindFirstChild("Handle")
if isTool then
return (handle ~= nil and handle:IsA("BasePart")) or obj:FindFirstChild("Fruit") ~= nil
end
if not handle or not handle:IsA("BasePart") then return false end
return handle:FindFirstChildOfClass("TouchTransmitter") ~= nil
or obj:FindFirstChild("Fruit") ~= nil
or obj.Name == "Fruit "
end
function Hub.refreshSimRadius(neededRadius, allowUnlimited)
if not sethiddenproperty then return end
if not allowUnlimited then
if cfg.bringFruitEnabled then
allowUnlimited = true
elseif cfg.bringMobEnabled and (runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil or next(runtime.bringPendingMobs) ~= nil) then
local mobRad = (Hub.isMobileBringMob and Hub.isMobileBringMob())
and math.clamp(tonumber(cfg.bringMobMobileRadius) or 80, 20, 300)
or (tonumber(cfg.bringMobRadius) or 400)
neededRadius = math.max(tonumber(neededRadius) or 450, math.clamp(mobRad + 120, 250, 750))
end
end
local now = os.clock()
local targetRad = allowUnlimited and 1e9 or math.clamp(tonumber(neededRadius) or 450, 250, 750)
if state.simRadiusOverridden and (now - (runtime.lastSimRadiusSet or 0)) < 1.0 and (runtime.lastSimRadiusVal or 0) >= targetRad then
return
end
if state.simRadiusOverridden and type(gethiddenproperty) == "function" then
local okCur, curSim = pcall(gethiddenproperty, player, "SimulationRadius")
if okCur and type(curSim) == "number" then
local enough = allowUnlimited and (curSim >= 950) or (not allowUnlimited and curSim >= (targetRad - 20))
if enough then
runtime.lastSimRadiusSet = now
runtime.lastSimRadiusVal = targetRad
return
end
end
end
runtime.lastSimRadiusSet = now
runtime.lastSimRadiusVal = targetRad
if not state.simRadiusOverridden then
if type(gethiddenproperty) == "function" then
local ok1, r1 = pcall(gethiddenproperty, player, "SimulationRadius")
local ok2, r2 = pcall(gethiddenproperty, player, "MaxSimulationRadius")
state.origSimRadius = (ok1 and type(r1) == "number" and r1 > 0 and r1 < 1e6) and r1 or 1000
state.origMaxSimRadius = (ok2 and type(r2) == "number" and r2 > 0 and r2 < 1e6) and r2 or 1000
else
state.origSimRadius = 1000
state.origMaxSimRadius = 1000
end
state.simRadiusOverridden = true
end
pcall(function()
sethiddenproperty(player, "SimulationRadius", targetRad)
sethiddenproperty(player, "MaxSimulationRadius", targetRad)
end)
end
function Hub.releaseSimRadius()
if not state.simRadiusOverridden or not sethiddenproperty then return end
state.simRadiusOverridden = false
runtime.lastSimRadiusVal = 0
local r1 = state.origSimRadius or 1000
local r2 = state.origMaxSimRadius or 1000
pcall(function()
sethiddenproperty(player, "SimulationRadius", r1)
sethiddenproperty(player, "MaxSimulationRadius", r2)
end)
end
function Hub.isCharacterSeated(c, hum)
c = c or getChar()
hum = hum or getHum(c)
if hum and (hum.SeatPart ~= nil or hum.Sit == true) then return true end
if c and CollectionService:HasTag(c, "ServerSeated") then return true end
return false
end
local function applyNoClipFrame()
if not state.alive or not state.noclipActive then return end
local c = getChar()
if not c then return end
if state.charPartsOwner ~= c or #charParts == 0 then
Hub.refreshCharParts(c)
end
for i = 1, #charParts do
local p = charParts[i]
if p and p.Parent and p.CanCollide then
if state.noclipTouched[p] == nil then
state.noclipTouched[p] = true
end
p.CanCollide = false
end
end
local hum = getHum(c)
if hum and hum ~= state.noclipClimbHum and hum.Health > 0 and not Hub.isCharacterSeated(c, hum) then
state.noclipClimbHum = hum
pcall(hum.SetStateEnabled, hum, Enum.HumanoidStateType.Climbing, false)
end
end
function Hub.syncNoClipConns(active)
if active then
if not state.noclipSteppedConn then
state.noclipSteppedConn = RunService.Stepped:Connect(applyNoClipFrame)
end
else
if state.noclipSteppedConn then
pcall(function() state.noclipSteppedConn:Disconnect() end)
state.noclipSteppedConn = nil
end
end
end
local function setNoClip(enabled)
local nextActive = (enabled == true)
if not nextActive and not state.noclipActive and not state.noclipSteppedConn and next(state.noclipTouched) == nil then
return
end
state.noclipActive = nextActive
Hub.syncNoClipConns(nextActive)
local c = getChar()
if not c then
if not nextActive then state.noclipClimbHum = nil end
return
end
if state.charPartsOwner ~= c or #charParts == 0 then Hub.refreshCharParts(c) end
if nextActive then
applyNoClipFrame()
else
for p, orig in pairs(state.noclipTouched) do
if p and p.Parent then
p.CanCollide = orig
end
state.noclipTouched[p] = nil
end
local hum = state.noclipClimbHum or getHum(c)
state.noclipClimbHum = nil
if hum and hum.Parent then
pcall(hum.SetStateEnabled, hum, Enum.HumanoidStateType.Climbing, true)
end
end
end
local function stopActiveTween()
if state.activeTween then
pcall(function() state.activeTween:Cancel() end)
pcall(function() state.activeTween:Destroy() end)
state.activeTween = nil
end
state.activeTweenGoal = nil
state.activeTweenSpeed = 0
state.activeTweenHrp = nil
end
Hub.stopActiveTween = stopActiveTween
local function ensureAntiGravity(hrp, enabled)
if enabled then
if not hrp or not hrp.Parent then return end
if state.tweenAttachment then
pcall(function() state.tweenAttachment:Destroy() end)
state.tweenAttachment = nil
end
if not state.tweenVelocity or state.tweenVelocity.Parent ~= hrp or not state.tweenVelocity:IsA("BodyVelocity") then
if state.tweenVelocity then pcall(function() state.tweenVelocity:Destroy() end) end
local bv = Instance.new("BodyVelocity")
bv.Name = "J4F_AntiGrav"
bv.MaxForce = Vector3.new(1e7, 1e7, 1e7)
bv.Velocity = Vector3.zero
bv.P = 1250
bv.Parent = hrp
state.tweenVelocity = bv
end
else
stopActiveTween()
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
local function stepMoveTowards(hrp, targetPos, speed, dt, allowCloseBurst)
local hum = getHum(hrp and hrp.Parent)
if hum and hum.Sit then
hum.Sit = false
end
if not state.noclipActive then setNoClip(true) end
ensureAntiGravity(hrp, true)
local linVel = hrp.AssemblyLinearVelocity
if linVel.X * linVel.X + linVel.Y * linVel.Y + linVel.Z * linVel.Z > 0.05 then
hrp.AssemblyLinearVelocity = Vector3.zero
end
local angVel = hrp.AssemblyAngularVelocity
if angVel.X * angVel.X + angVel.Y * angVel.Y + angVel.Z * angVel.Z > 0.05 then
hrp.AssemblyAngularVelocity = Vector3.zero
end
local curPos = hrp.Position
local diff = targetPos - curPos
local dist = diff.Magnitude
local baseSpeed = math.clamp(speed or 300, 80, 600)
if dist <= 1.8 then
local _, yaw = hrp.CFrame:ToEulerAnglesYXZ()
local destCF = CFrame.new(targetPos) * CFrame.Angles(0, yaw, 0)
stopActiveTween()
state.tweenCurVel = Vector3.zero
state.tweenLastPos = targetPos
hrp.CFrame = destCF
return true
end
if dist <= 10 then
local _, yaw = hrp.CFrame:ToEulerAnglesYXZ()
local destCF = CFrame.new(targetPos) * CFrame.Angles(0, yaw, 0)
stopActiveTween()
local alpha = math.clamp((dt or 0.016) * 18, 0.2, 1)
hrp.CFrame = hrp.CFrame:Lerp(destCF, alpha)
state.tweenLastPos = hrp.Position
return false
end
local tw = state.activeTween
if tw and tw.PlaybackState == Enum.PlaybackState.Playing
and state.activeTweenHrp == hrp
and math.abs((state.activeTweenSpeed or 0) - baseSpeed) < 1
and state.activeTweenGoal and (targetPos - state.activeTweenGoal).Magnitude < 6.0 then
return false
end
local _, yaw = hrp.CFrame:ToEulerAnglesYXZ()
local destCF = CFrame.new(targetPos) * CFrame.Angles(0, yaw, 0)
stopActiveTween()
local duration = math.max(dist / baseSpeed, 0.03)
local newTw = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = destCF })
state.activeTween = newTw
state.activeTweenGoal = targetPos
state.activeTweenSpeed = baseSpeed
state.activeTweenHrp = hrp
state.tweenLastPos = curPos
newTw:Play()
return false
end
local function stepFollowTarget(hrp, targetPos, speed, dt)
if state.activeTween then stopActiveTween() end
local hum = getHum(hrp and hrp.Parent)
if hum and hum.Sit then hum.Sit = false end
if not state.noclipActive then setNoClip(true) end
ensureAntiGravity(hrp, true)
local linVel = hrp.AssemblyLinearVelocity
if linVel.X * linVel.X + linVel.Y * linVel.Y + linVel.Z * linVel.Z > 0.05 then
hrp.AssemblyLinearVelocity = Vector3.zero
end
local angVel = hrp.AssemblyAngularVelocity
if angVel.X * angVel.X + angVel.Y * angVel.Y + angVel.Z * angVel.Z > 0.05 then
hrp.AssemblyAngularVelocity = Vector3.zero
end
local curCF = hrp.CFrame
local curPos = curCF.Position
local diff = targetPos - curPos
local distSq = diff.X * diff.X + diff.Y * diff.Y + diff.Z * diff.Z
if distSq <= 2.25 then
state.tweenLastPos = curPos
return true
end
local stepDt = math.min(dt or 0.016, 0.05)
local dist = math.sqrt(distSq)
local baseSpeed = math.clamp(speed or 300, 80, 600)
local moveStep
if dist <= 12 then
moveStep = math.min(dist, math.max(dist * math.clamp(stepDt * 16, 0.2, 0.9), math.min(dist, baseSpeed * stepDt)))
else
moveStep = math.min(dist, baseSpeed * stepDt)
end
local nextPos = curPos + diff * (moveStep / dist)
hrp.CFrame = CFrame.new(nextPos) * curCF.Rotation
state.tweenLastPos = nextPos
return false
end
Hub.stepFollowTarget = stepFollowTarget
local function getSafeTransitGoal(curPos, destPos)
local dx = destPos.X - curPos.X
local dz = destPos.Z - curPos.Z
if (dx * dx + dz * dz) > 6400 then
local cruiseY = math.max(destPos.Y, 160)
if curPos.Y < 140 then
return Vector3.new(curPos.X, cruiseY, curPos.Z)
end
return Vector3.new(destPos.X, cruiseY, destPos.Z)
end
return destPos
end
Hub.getSafeTransitGoal = getSafeTransitGoal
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
local liveSpeed = speedOverride or (cfg and cfg.tweenSpeed) or 300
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
cfg = {
autoEquipEnabled = false,
autoEquipType = "Melee",
auraEnabled = false,
auraTargetMobs = true,
auraTargetPlayers = false,
auraRadius = 500,
auraDelay = 0.1,
auraSpeedStyle = "Super Fast (3-Phase)",
auraMode = "Unencode",
clickFastAttackEnabled = false,
clickFastAttackRange = 80,
clickFastAttackBurst = 2,
auraFruitEnabled = false,
autoEquipFruit = false,
auraFruitRadius = 150,
auraFruitDelay = 0.04,
fruitAimMode = "Auto (Ngang + 3D)",
fruitSelectedSkill = 1,
fruitSweep360 = true,
fruitClusterMode = true,
autoShootGunEnabled = false,
autoShootGunStyle = "Style 1: Thuong (Raycast)",
autoEquipGun = false,
autoShootGunRange = 300,
fastM1Enabled = false,
fastMeleeMultiplier = 1,
fastSwordMultiplier = 1,
fastFruitMultiplier = 3,
fastGunMultiplier = 1,
unbreakableSkillEnabled = false,
zeroSwapDelayEnabled = false,
quickGunReloadEnabled = false,
quickGunReloadPct = 50,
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
farmHeight = 15,
farmOffsetX = 0,
farmTweenStyle = "Normal (Bay Co Dinh)",
farmOrbitRadius = 16,
farmOrbitSpeed = 4,
tweenSpeed = 300,
bringMobEnabled = false,
bringMobStyle = "Normal Bring Mob (Chi Gom Khi Farm)",
bringMobRadius = 400,
bringMobMobileRadius = 80,
bringMobMobileFrontDist = 8,
bringMobShowRing = true,
autoKatakuriEnabled = false,
autoSpawnKatakuri = false,
autoFarmBonesEnabled = false,
autoTradeBonesEnabled = false,
autoEctoplasmEnabled = false,
autoBossEnabled = false,
autoBossHopEnabled = false,
autoLawRaidEnabled = false,
autoLawStopCoreBrain = true,
customBossEnabled = false,
selectedBosses = {},
autoQuestEliteEnabled = false,
autoEliteBossEnabled = false,
autoEliteHopEnabled = false,
autoMaterialEnabled = false,
selectedMaterial = "Dragon Scale",
autoChestAllMap = false,
autoChestAllStyle = "Tween",
autoChestStopSpecial = true,
autoChestNearestFirst = true,
autoChestBurstDist = 100,
autoChestHauntedShip = true,
autoKitsuneEmberEnabled = false,
autoKitsuneTradeEnabled = false,
kitsuneTradeMin = 15,
autoPrehistoricEnabled = false,
autoCollectDragonEgg = true,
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
islandTweenEnabled = { ["Mirage Island"] = false, ["Kitsune Island"] = false, ["Prehistoric Island"] = false },
islandEspList = { ["Mirage Island"] = false, ["Kitsune Island"] = false, ["Prehistoric Island"] = false },
autoChestMirage = false,
autoChestStyle = "Tween",
autoChestType = "All",
autoUpgradeRaceEnabled = false,
autoStoreFruitEnabled = false,
bringFruitEnabled = false,
bringFruitMode = "Gom Tai Cho (Max Radius - Khong Di Chuyen)",
autoRandomFruitEnabled = false,
fruitEspEnabled = false,
berryEspEnabled = false,
boatSpeed = 200,
boatSpeedStyle = "ServerSim Turbo Assist (Boost + Boiler + Gio + Khong Da)",
boatWindAssistEnabled = true,
tpBoatEnabled = false,
tpBoatSpeed = 280,
oceanGlideHeight = 24,
flyBoatEnabled = false,
flyBoatSpeed = 250,
flyBoatHeight = 135,
flyBoatStyle = "Smooth Level",
flyBoatOffSeatMode = "Lo Lung Tai Cho (Server)",
selectedBoatName = "Guardian",
currentHBT = "self",
hitboxEnabled = { self = false, others = false, mob = false },
hitboxSize = { self = 10, others = 10, mob = 15 },
showHitbox = { self = false, others = false, mob = false },
selectedBodyParts = { self = {}, others = {}, mob = {} },
mobPath = "workspace.Enemies",
pvpAimEnabled = false,
pvpAimMode = "Silent Aim",
pvpGunM1Style = "Style 1: Thuong / Phong Bat (Raycast)",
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
pvpTweenEnabled = false,
pvpTweenTarget = "",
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
uiTheme = "Dark",
uiTransparency = true,
uiAcrylic = false,
uiMinimizeKey = "RightControl",
autoSaveConfig = true,
autoLoadConfig = true,
autoLoadFarmToggles = true,
savedTeam = "Pirates",
autoGameFastModeEnabled = false,
fpsBoostEnabled = false,
fpsBoostDisableWeather = true,
fpsBoostStripTextures = false,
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
autoBerryEnabled = false,
berryCollectFilter = { ["Tat Ca (All)"] = true },
berryCollectStyle = "Tween",
autoBerryHop = false,
autoPirateRaidEnabled = false,
autoFactoryEnabled = false,
autoTrialV4Enabled = false,
trialV4RaceMode = "Auto Theo Toc Hien Tai",
autoBlazeEmberEnabled = false,
blazeEmberStyle = "Tween",
autoDracoFireFlowerEnabled = false,
dracoFireFlowerStyle = "Tween",
autoDojoTrainerEnabled = false,
autoDragonTalonV2Enabled = false,
autoDracoUpgradeEnabled = false,
dracoGearBranch = "Alpha",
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
selectedTpIsland = "Castle on the Sea",
selectedTpNpc = "Blox Fruit Dealer",
smartTpUsePortals = true,
autoBuyHakiColorEnabled = false,
autoFishingEnabled = false,
autoFishMode = "Instant Minigame (Chay -> PERFECT! -> Instant)",
autoFishGrabTreasure = true,
autoFishGotoSpot = false,
autoOpenFishChest = false,
autoBuyBaitEnabled = false,
autoFishBaitName = "Basic Bait",
autoBuyBaitName = "Basic Bait",
autoBuyBaitAmount = 50,
fishLockPosEnabled = false,
fishLockedPos = nil,
autoWinterGachaEnabled = false,
winterGachaAutoCloseSpinner = true,
winterGachaCooldownEnds = 0,
winterGachaCooldownUserId = 0,
autoFarmCandyEnabled = false,
autoCandyHopEnabled = false,
candyGiftEspEnabled = false,
autoPresentDropEnabled = false,
autoPresentStoreEnabled = true,
presentDropLeadMinutes = 5,
autoDeliverGiftsEnabled = false,
autoRestockGiftsEnabled = false,
autoSummonKrampusEnabled = false,
autoKillKrampusEnabled = false,
dodgeKrampusSkillsEnabled = true,
autoStatEnabled = false,
statSelect = "Melee",
statPointsPerTick = 5,
autoSetSpawnEnabled = false,
removeFogEnabled = false,
infiniteZoomEnabled = false,
disableDamageCounter = false,
removeKenEffectEnabled = false,
afkRenderMode = "Tat (Binh Thuong)",
autoRejoinEnabled = false,
autoHopAdminEnabled = false,
webhookEnabled = false,
webhookUrl = "",
webhookEvents = {
["God's Chalice / Fist of Darkness"] = true,
["Trai Roi / Nhat Trai"] = true,
["Mirage / Kitsune / Prehistoric"] = true,
["Blue Gear / Dragon Egg"] = true,
["Qua Su Kien / Auto Delivery"] = true,
},
}
runtime = {
lastHitTime = 0,
lastFruitAttack = 0,
fruitClusterAnchor = nil,
farmMobBaseRef = nil,
farmMobBaseY = nil,
farmMobStableAt = 0,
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
clickFastConn = nil,
zeroSwapDelayConn = nil,
lastClickFastAt = 0,
lastBringFruitAt = 0,
bringFruitBlinkBusy = false,
serverBoatAssistLastStoke = 0,
serverBoatBoostLatched = false,
oceanGlideActive = false,
auraComboIndex = 0,
auraTargetCache = nil,
auraTargetCacheAt = 0,
auraTargetCacheKey = "",
auraTargetCacheRange = 0,
auraTargetCacheMobs = nil,
auraTargetCachePlayers = nil,
fruitConnection = nil,
gunShootConnection = nil,
lastGunShootAttempt = 0,
gunFarmSilentToken = 0,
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
extMovePos = nil,
extMoveModel = nil,
extStatusLabel = nil,
allChestTarget = nil,
allChestTargetPart = nil,
allChestTargetPos = nil,
allChestTargetSince = 0,
allTouchedChests = setmetatable({}, { __mode = "k" }),
allChestPool = {},
allChestPoolAt = 0,
allChestPortalTryAt = 0,
allChestFastStatus = nil,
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
dungeonLoopRunning = false,
autoCandyTargetBox = nil,
autoCandyBoxSince = 0,
autoCandyBoxArrivedAt = 0,
autoCandyBoxLastHits = -1,
autoCandyBoxLastPos = nil,
autoCandySkipBoxes = setmetatable({}, { __mode = "k" }),
autoCandyLastMobBoxPos = nil,
autoCandyWaitMobUntil = 0,
autoCandyPostBreakUntil = 0,
autoCandyPostBreakPos = nil,
autoCandyActiveMob = nil,
autoCandyActiveMobPos = nil,
autoCandyLastPortalAt = 0,
autoCandySpillCache = {},
autoCandySpillFirstNear = {},
autoCandySpillLastClaim = {},
autoCandySkipSpills = {},
autoCandyLastHitAt = 0,
autoCandyBoxesBroken = 0,
autoCandyEmptySince = 0,
autoChimneyTarget = nil,
autoChimneyArrivedAt = 0,
autoChimneySkip = setmetatable({}, { __mode = "k" }),
autoChimneyLastRingAt = 0,
autoSantaLastRestockAt = 0,
autoKrampusLastSummonAt = 0,
autoKrampusLastGateAt = 0,
xmasStatusLastPoll = 0,
santaStatusCache = nil,
treeElfStatusCache = nil,
lastSantaStatusText = "",
lastKrampusStatusText = "",
presentDropOverrideActive = false,
presentDropMovePos = nil,
presentDropStatus = nil,
lastPresentRoundDone = 0,
presentDropLastInteract = 0,
presentDropLastStoreAt = 0,
presentDropLastPortalAt = 0,
presentDropPickedAny = false,
presentHighlightCache = setmetatable({}, { __mode = "k" }),
presentHighlightConns = {},
lastPresentFallbackScanAt = 0,
lastPresentStatusText = "",
winterGachaOverrideActive = false,
winterGachaOneShot = false,
winterGachaMovePos = nil,
winterGachaStatus = nil,
winterGachaCooldownEnds = 0,
winterGachaRollCost = 250,
winterGachaBusy = false,
winterGachaBusySince = 0,
xmasStatusPollingSince = 0,
autoCandyStallKey = nil,
autoCandyStallBestDist = math.huge,
autoCandyStallAt = 0,
winterGachaLastPortalAt = 0,
winterGachaBackoffUntil = 0,
winterGachaStartedAt = 0,
winterGachaBestDist = math.huge,
winterGachaProgressAt = 0,
winterGachaPortalFails = 0,
winterGachaLastChar = nil,
winterGachaRollsDone = 0,
winterGachaLastResult = "",
lastWinterGachaStatusText = "",
cachedIRS = nil,
cachedIRSKeys = nil,
cachedCandyItemId = nil,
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
hopScanToken = 0,
lastHopPruneAt = 0,
hopCachedRegionValues = nil,
hopCachedMatchedLabel = nil,
manualTrialGlide = false,
trialGlideToken = 0,
safeHeight = 15,
mobHitboxCache = { list = {}, lastScan = 0 },
lastDeath = 0,
lastV4Attempt = 0,
lastKenAttempt = 0,
lastBusoTry = 0,
kenLockUntil = 0,
bringAnchorPos = nil,
broughtMobs = setmetatable({}, { __mode = "k" }),
bringPendingMobs = setmetatable({}, { __mode = "k" }),
bringMobRingAdorn = nil,
farmOrbitAngle = 0,
lastSimRadiusSet = 0,
lastSimRadiusVal = 0,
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
pvpLastStatusUiAt = 0,
pvpIdleCleaned = false,
pvpDropdownDirty = false,
pvpPrioNearest = false,
pvpPrioLowest = false,
pvpGunStyle2 = false,
pvpTweenCachedName = "",
pvpTweenCachedPlr = nil,
pvpTweenCachedHRP = nil,
pvpTweenCachedHum = nil,
lastCachePruneAt = 0,
lastBoatStatusDesc = "",
fruitStoreFailAt = {},
fruitStoreFull = {},
giftStoreFailAt = {},
giftStoreBusy = false,
lastServerStatusText = "",
lastFarmStatusText = "",
configSaveToken = 0,
configSavePending = false,
autoRejoinBusy = false,
savedFarmSnapshot = nil,
lastConfigSaveTime = nil,
lastConfigStatusText = "",
blazeEmberConn = nil,
blazeEmberQueue = {},
lastEmberTp = 0,
fireFlowerWsConn = nil,
fireFlowerFxConn = nil,
fireFlowerQueue = {},
fireFlowerTracked = setmetatable({}, { __mode = "k" }),
lastFireFlowerScanAt = 0,
lastFireFlowerTp = 0,
fireFlowerClaimBusy = false,
lawBuyBusy = false,
lastLawBuyAt = 0,
lastLawSummonAt = 0,
lastLawBtnScanAt = 0,
cachedLawBtn = nil,
cachedLawBtnPart = nil,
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
fishOpenChestBusy = false,
fishChestsOpened = 0,
lastFishChestTry = 0,
fishNoBaitNotified = false,
fishLastBiteClick = 0,
fishBiteBusy = false,
fishWasPlaying = false,
fishPlayingHadChest = false,
lastSetSpawnAt = 0,
lastCandyUiAt = 0,
lastCandyStatusText = "",
fishStatusText = "Dang nghi (Chua bat)",
lastFishStatusText = "",
fishBuyBaitActive = false,
fishBuyBaitPhase = nil,
fishBuyBaitPos = nil,
fishBuyBaitLastTry = 0,
fishEquipBaitBusy = false,
fishEquipBaitLastTry = 0,
fishLockReturning = false,
lastFishWaterFailAt = 0,
lastBoatStatusAt = 0,
lastBerryEspScanAt = 0,
lastBerryScanAttrAt = 0,
cachedKenBtn = nil,
cachedBlizzardCrystals = nil,
fruitStoreBusy = false,
fruitStorePending = false,
commBusy = {},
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
cachedMirageGearCandidates = {},
mirageDescConn = nil,
cachedKitsuneIsland = nil,
kitsuneDescConn = nil,
cachedKitsuneEmbers = {},
cachedKitsuneShrine = nil,
lastKitsuneScanAt = 0,
cachedPrehistoricIsland = nil,
prehistoricDescConn = nil,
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
"autoSaveConfig", "autoLoadConfig", "autoLoadFarmToggles", "savedTeam",
"uiTheme", "uiTransparency", "uiAcrylic", "uiMinimizeKey", "autoGameFastModeEnabled", "fpsBoostEnabled", "fpsBoostDisableWeather", "fpsBoostStripTextures",
"autoEquipEnabled", "autoEquipType",
"auraTargetMobs", "auraTargetPlayers", "auraRadius", "auraDelay", "auraSpeedStyle", "auraMode",
"clickFastAttackRange", "clickFastAttackBurst",
"autoEquipFruit", "auraFruitRadius", "auraFruitDelay", "fruitAimMode", "fruitSelectedSkill", "fruitSweep360", "fruitClusterMode",
"autoEquipGun", "autoShootGunRange", "autoShootGunStyle",
"fastMeleeMultiplier", "fastSwordMultiplier", "fastFruitMultiplier", "fastGunMultiplier",
"unbreakableSkillEnabled", "zeroSwapDelayEnabled", "quickGunReloadEnabled", "quickGunReloadPct",
"autoSkillKeys", "autoSkillDelay",
"masteryDrainWeapon", "masteryFinishWeapon", "masteryHpThreshold", "masteryUseM1", "masterySkillKeys",
"autoBusoEnabled", "autoObservationEnabled", "autoRaceV3Enabled", "autoActiveV4Enabled",
"farmHeight", "farmOffsetX", "farmTweenStyle", "farmOrbitRadius", "farmOrbitSpeed", "tweenSpeed", "bringMobEnabled", "bringMobStyle", "bringMobRadius", "bringMobMobileRadius", "bringMobMobileFrontDist", "bringMobShowRing",
"autoSpawnKatakuri", "autoTradeBonesEnabled", "autoBossHopEnabled", "customBossEnabled", "selectedBosses",
"autoQuestEliteEnabled", "autoEliteHopEnabled",
"selectedMaterial", "autoChestAllStyle", "autoChestStopSpecial", "autoChestNearestFirst", "autoChestBurstDist", "autoChestHauntedShip", "autoLawStopCoreBrain",
"autoKitsuneTradeEnabled", "kitsuneTradeMin", "autoCollectDragonEgg",
"flowerEspEnabled", "mirageGearEspEnabled",
"islandEspList", "autoChestStyle", "autoChestType", "autoUpgradeRaceEnabled",
"autoStoreFruitEnabled", "bringFruitMode", "autoRandomFruitEnabled", "fruitEspEnabled", "berryEspEnabled",
"boatSpeed", "boatSpeedStyle", "boatWindAssistEnabled", "tpBoatSpeed", "oceanGlideHeight", "flyBoatSpeed", "flyBoatHeight", "flyBoatStyle", "flyBoatOffSeatMode", "selectedBoatName",
"hitboxSize", "showHitbox", "selectedBodyParts", "mobPath",
"pvpAimMode", "pvpGunM1Style", "pvpTargetPriority", "pvpFovRadius", "pvpFovCenter", "pvpPrediction", "pvpCamSmooth",
"pvpIgnoreTeamAllies", "pvpIgnoreSafeZone", "pvpTargetMobs",
"pvpUseFilterList", "pvpWhitelist", "pvpBlacklist",
"pvpEvadeHpPct", "pvpReturnHpPct", "pvpAutoEnablePvp",
"tpSpeed", "waterWalkEnabled", "antiWaterEnabled", "antiWaterThreshold",
"jumpHeightValue", "dashLengthValue", "antiAfkEnabled",
"espEnabled", "espShowText", "espShowBar", "espShowIntel",
"hopRegion", "hopSortMode", "hopAutoReexec",
"seaEventTargets", "seaEventZone", "seaEventAutoSail", "seaEventAutoReturnSeat", "seaEventSafeHeight",
"berryCollectFilter", "berryCollectStyle", "autoBerryHop",
"trialV4RaceMode", "blazeEmberStyle", "dracoFireFlowerStyle", "dracoGearBranch",
"autoStoreGrabbedFruit", "autoHopFindFruit",
"selectedCraftRecipe", "craftQuantity", "autoCraftEnabled",
"selectedEnchantWeapon", "selectedEnchantScroll",
"selectedFightingStyle", "autoChainGodhumanEnabled",
"autoBuyLegendSwordEnabled", "autoAssembleTTK", "selectedBossSword",
"selectedTpIsland", "selectedTpNpc", "smartTpUsePortals",
"autoBuyHakiColorEnabled", "autoFishMode", "autoFishGrabTreasure", "autoFishGotoSpot", "autoOpenFishChest", "autoFishBaitName", "autoBuyBaitName", "autoBuyBaitAmount", "fishLockedPos",
"autoCandyHopEnabled", "candyGiftEspEnabled", "autoPresentStoreEnabled", "presentDropLeadMinutes", "winterGachaAutoCloseSpinner", "winterGachaCooldownEnds", "winterGachaCooldownUserId",
"autoRestockGiftsEnabled", "dodgeKrampusSkillsEnabled",
"statSelect", "statPointsPerTick", "autoSetSpawnEnabled", "removeFogEnabled",
"infiniteZoomEnabled", "disableDamageCounter", "removeKenEffectEnabled",
"autoRejoinEnabled", "autoHopAdminEnabled",
"webhookEnabled", "webhookUrl", "webhookEvents",
}
cfgMgr.FARM_TOGGLE_KEYS = {
"auraEnabled", "clickFastAttackEnabled", "auraFruitEnabled", "autoShootGunEnabled", "fastM1Enabled", "autoSkillEnabled", "smartMasteryEnabled",
"autoEliteBossEnabled", "autoKatakuriEnabled", "autoFarmBonesEnabled", "autoEctoplasmEnabled", "autoBossEnabled", "autoLawRaidEnabled", "autoRaidEnabled", "autoDungeonEnabled",
"autoMaterialEnabled", "autoChestAllMap", "autoKitsuneEmberEnabled", "autoPrehistoricEnabled",
"autoIndraEnabled", "autoSoulReaperEnabled", "autoTyrantEnabled", "autoDragonHunterEnabled",
"autoYamaPullEnabled", "autoTushitaEnabled", "autoCdkHelperEnabled", "autoSoulGuitarEnabled",
"autoRaceV2Enabled", "autoRaceV3QuestEnabled", "autoMirageGearEnabled",
"autoSeaEventEnabled", "autoSharkAnchorEnabled", "autoBerryEnabled",
"autoPirateRaidEnabled", "autoFactoryEnabled", "autoTrialV4Enabled",
"autoBlazeEmberEnabled", "autoDracoFireFlowerEnabled", "autoDojoTrainerEnabled", "autoDragonTalonV2Enabled", "autoDracoUpgradeEnabled",
"autoGrabFruitEnabled", "bringFruitEnabled", "autoBossSwordEnabled", "autoFishingEnabled", "autoBuyBaitEnabled", "fishLockPosEnabled",
"autoFarmCandyEnabled", "autoPresentDropEnabled", "autoWinterGachaEnabled", "autoDeliverGiftsEnabled", "autoSummonKrampusEnabled", "autoKillKrampusEnabled", "autoStatEnabled",
"islandTweenEnabled", "autoChestMirage",
"flyBoatEnabled", "tpBoatEnabled", "hitboxEnabled", "pvpAimEnabled", "pvpSkyEvadeEnabled", "pvpSpectateEnabled",
"tpEnabled", "infinityJumpEnabled", "jumpHeightEnabled",
}
local function applyConfigKey(key, rawVal)
if key == "fishLockedPos" then
if type(rawVal) == "table" and tonumber(rawVal.x) and tonumber(rawVal.y) and tonumber(rawVal.z) then
cfg.fishLockedPos = {
x = tonumber(rawVal.x),
y = tonumber(rawVal.y),
z = tonumber(rawVal.z),
yaw = tonumber(rawVal.yaw) or 0,
sea = type(rawVal.sea) == "string" and rawVal.sea or nil,
}
else
cfg.fishLockedPos = nil
end
return
end
local defVal = cfgMgr.defaults[key]
if defVal == nil or rawVal == nil then return end
if key == "auraRadius" and type(rawVal) == "number" then
cfg.auraRadius = math.clamp(rawVal, 15, 500)
return
end
if key == "auraFruitRadius" and type(rawVal) == "number" then
cfg.auraFruitRadius = math.clamp(rawVal, 20, 150)
return
end
if key == "farmHeight" and type(rawVal) == "number" then
cfg.farmHeight = math.clamp(math.floor(rawVal + 0.5), -18, 18)
return
end
if key == "farmOffsetX" and type(rawVal) == "number" then
cfg.farmOffsetX = math.clamp(math.floor(rawVal + 0.5), -18, 18)
return
end
if key == "farmOrbitRadius" and type(rawVal) == "number" then
cfg.farmOrbitRadius = math.clamp(math.floor(rawVal + 0.5), 6, 45)
return
end
if key == "farmOrbitSpeed" and type(rawVal) == "number" then
cfg.farmOrbitSpeed = math.clamp(rawVal, 1, 12)
return
end
if key == "farmTweenStyle" and type(rawVal) == "string" then
if rawVal:find("Orbit", 1, true) then
cfg.farmTweenStyle = "Orbit (Quay Vong Quanh Muc Tieu)"
else
cfg.farmTweenStyle = "Normal (Bay Co Dinh)"
end
return
end
if key == "auraDelay" and type(rawVal) == "number" then
cfg.auraDelay = math.clamp(rawVal, 0.05, 1.0)
return
end
if (key == "fastMeleeMultiplier" or key == "fastSwordMultiplier" or key == "fastFruitMultiplier" or key == "fastGunMultiplier") and type(rawVal) == "number" then
cfg[key] = math.clamp(math.floor(rawVal + 0.5), 1, 20)
return
end
if key == "quickGunReloadPct" and type(rawVal) == "number" then
cfg.quickGunReloadPct = math.clamp(math.floor(rawVal + 0.5), 10, 90)
return
end
if key == "bringMobMobileRadius" and type(rawVal) == "number" then
cfg.bringMobMobileRadius = math.clamp(math.floor(rawVal + 0.5), 20, 300)
return
end
if key == "bringMobMobileFrontDist" and type(rawVal) == "number" then
cfg.bringMobMobileFrontDist = math.clamp(math.floor(rawVal + 0.5), 4, 60)
return
end
if key == "bringMobStyle" and type(rawVal) == "string" then
if rawVal:find("Di Dong", 1, true) then
cfg.bringMobStyle = "Bring Mob Di Dong (Vong Quanh Nhan Vat -> Truoc Mat)"
else
cfg.bringMobStyle = "Normal Bring Mob (Chi Gom Khi Farm)"
end
return
end
if key == "boatSpeedStyle" and type(rawVal) == "string" then
if rawVal:find("Ocean Glide", 1, true) then
cfg.boatSpeedStyle = "Ocean Glide (Luot Bien Sieu Toc W/A/S/D)"
else
cfg.boatSpeedStyle = "ServerSim Turbo Assist (Boost + Boiler + Gio + Khong Da)"
end
return
end
if key == "autoFishMode" then
if rawVal == "Minigame (Giu Thanh)" or rawVal == "Instant Minigame (Chay -> Instant)" then
cfg.autoFishMode = "Instant Minigame (Chay -> PERFECT! -> Instant)"
return
elseif rawVal == "Minigame (Giu Thanh Thuong)" then
cfg.autoFishMode = "Minigame (Chay -> PERFECT! -> Giu Thanh)"
return
end
end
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
function Hub.formatClockStamp()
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
local cur = cfg[key]
if not cfg.autoLoadFarmToggles and runtime.savedFarmSnapshot and runtime.savedFarmSnapshot[key] ~= nil then
local allOff = (cur == false)
if type(cur) == "table" then
allOff = true
for _, v in pairs(cur) do
if v == true then allOff = false break end
end
end
if allOff then
payload[key] = cfgMgr.deepCopy(runtime.savedFarmSnapshot[key])
else
payload[key] = cfgMgr.deepCopy(cur)
end
else
payload[key] = cfgMgr.deepCopy(cur)
end
end
local okE, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
if not okE or type(encoded) ~= "string" then
return false, "Loi encode JSON"
end
local okW, errW = pcall(writefile, cfgMgr.FILE, encoded)
if not okW then
return false, tostring(errW)
end
runtime.lastConfigSaveTime = Hub.formatClockStamp()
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
if data.hopSortMode == nil and type(data.hopMode) == "string" then
data.hopSortMode = data.hopMode
end
for _, key in ipairs(cfgMgr.PREF_KEYS) do
applyConfigKey(key, data[key])
end
runtime.savedFarmSnapshot = {}
for _, key in ipairs(cfgMgr.FARM_TOGGLE_KEYS) do
if data[key] ~= nil then
runtime.savedFarmSnapshot[key] = cfgMgr.deepCopy(data[key])
end
end
if cfg.autoLoadFarmToggles then
for _, key in ipairs(cfgMgr.FARM_TOGGLE_KEYS) do
applyConfigKey(key, data[key])
end
runtime.savedFarmSnapshot = nil
end
cfg.pvpShowFov = false
cfg.auraRadius = math.clamp(tonumber(cfg.auraRadius) or 500, 15, 500)
cfg.auraFruitRadius = math.clamp(tonumber(cfg.auraFruitRadius) or 150, 20, 150)
cfg.farmHeight = math.clamp(math.floor((tonumber(cfg.farmHeight) or 15) + 0.5), -18, 18)
cfg.farmOffsetX = math.clamp(math.floor((tonumber(cfg.farmOffsetX) or 0) + 0.5), -18, 18)
cfg.auraDelay = math.clamp(tonumber(cfg.auraDelay) or 0.1, 0.05, 1.0)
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
cfg.fishLockedPos = nil
end
cfgMgr.load(false)
cfg.pvpShowFov = false
cfg.auraRadius = math.clamp(tonumber(cfg.auraRadius) or 500, 15, 500)
cfg.auraFruitRadius = math.clamp(tonumber(cfg.auraFruitRadius) or 150, 20, 150)
cfg.farmHeight = math.clamp(math.floor((tonumber(cfg.farmHeight) or 15) + 0.5), -18, 18)
cfg.farmOffsetX = math.clamp(math.floor((tonumber(cfg.farmOffsetX) or 0) + 0.5), -18, 18)
cfg.auraDelay = math.clamp(tonumber(cfg.auraDelay) or 0.1, 0.05, 1.0)
do
local Fluent
do
local urls = {
"https://cdn.jsdelivr.net/gh/Mobimi/Fluent-quality-and-optimized@main/dist/main.lua",
"https://github.com/Mobimi/Fluent-quality-and-optimized/releases/latest/download/main.lua",
"https://raw.githubusercontent.com/Mobimi/Fluent-quality-and-optimized/main/dist/main.lua",
"https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua",
}
for i = 1, #urls do
local ok, lib = pcall(function()
return loadstring(game:HttpGet(urls[i]))()
end)
if ok and type(lib) == "table" and lib.CreateWindow then
Fluent = lib
break
end
end
end
if not Fluent then
warn("[J4F] Khong the tai Fluent UI! Kiem tra ket noi mang hoac executor HttpGet.")
return
end
local Window = Fluent:CreateWindow({
Title = "J4F Blox Fruits",
SubTitle = "Fluent Optimized",
TabWidth = isMobile and 130 or 155,
Size = isMobile and UDim2.fromOffset(480, 340) or UDim2.fromOffset(580, 440),
Acrylic = cfg.uiAcrylic == true,
Theme = cfg.uiTheme or "Dark",
TabAnimation = false,
MinimizeNotif = false,
MinimizeKey = cfgMgr.resolveKeyCode(cfg.uiMinimizeKey, Enum.KeyCode.RightControl),
})
Hub.Fluent = Fluent
Hub.Window = Window
_G.J4F_WINDOW = Window
local hubGui = (Fluent.GUI and Fluent.GUI:IsA("ScreenGui") and Fluent.GUI)
or (Window.Root and Window.Root:FindFirstAncestorOfClass("ScreenGui"))
local hubNotifGui = (Fluent.NotificationGUI and Fluent.NotificationGUI:IsA("ScreenGui")) and Fluent.NotificationGUI or nil
Hub.fluentGui = hubGui
Hub.fluentNotifGui = hubNotifGui
pcall(function()
local dedupRoots = {}
local okH, g1 = pcall(function() return type(gethui) == "function" and gethui() or nil end)
if okH and g1 then table.insert(dedupRoots, g1) end
local okC, cg = pcall(function() return game:GetService("CoreGui") end)
if okC and cg and cg ~= g1 then table.insert(dedupRoots, cg) end
for _, root in ipairs(dedupRoots) do
local okCh, chs = pcall(function() return root:GetChildren() end)
if okCh and chs then
for _, ch in ipairs(chs) do
pcall(function()
if ch ~= hubGui and ch ~= hubNotifGui and (ch.Name == "Fluent" or ch.Name == "FluentNotifications" or ch:GetAttribute("J4F_HubGui") == true) then
ch:Destroy()
end
end)
end
end
end
end)
if hubGui then
pcall(function()
if hubGui.Parent == nil then
local okH, g1 = pcall(function() return type(gethui) == "function" and gethui() or nil end)
local safeParent = (okH and g1) or game:GetService("CoreGui") or player:FindFirstChildOfClass("PlayerGui")
if safeParent then hubGui.Parent = safeParent end
end
end)
pcall(function() hubGui:SetAttribute("J4F_HubGui", true) end)
pcall(function() hubGui.Enabled = true end)
end
if Window.Root and Window.Root.Parent == nil and hubGui then
pcall(function() Window.Root.Parent = hubGui end)
end
if hubNotifGui then
pcall(function() hubNotifGui:SetAttribute("J4F_HubGui", true) end)
end
Window.Minimized = false
if Window.Root then
pcall(function() Window.Root.Visible = true end)
end
if cfg.uiTransparency == false then
pcall(function() Fluent:ToggleTransparency(false) end)
end
pcall(function()
local oldHolder = Window.ContainerHolder
if oldHolder and oldHolder:IsA("CanvasGroup") and oldHolder.Parent then
local newHolder = Instance.new("Frame")
newHolder.Name = "ContainerHolder"
newHolder.Size = oldHolder.Size
newHolder.Position = oldHolder.Position
newHolder.AnchorPoint = oldHolder.AnchorPoint
newHolder.ZIndex = oldHolder.ZIndex
newHolder.BackgroundTransparency = 1
newHolder.BorderSizePixel = 0
newHolder.ClipsDescendants = true
newHolder.Parent = oldHolder.Parent
for _, ch in ipairs(oldHolder:GetChildren()) do
ch.Parent = newHolder
end
Window.ContainerHolder = newHolder
oldHolder:Destroy()
if Window.ContainerBackMotor then
pcall(function()
if Window.ContainerBackMotor.destroy then Window.ContainerBackMotor:destroy()
elseif Window.ContainerBackMotor.stop then Window.ContainerBackMotor:stop() end
end)
Window.ContainerBackMotor = {
setGoal = function() end,
stop = function() end,
destroy = function() end,
onStep = function() end,
}
end
end
end)
local notifyGui
pcall(function()
if Fluent.NotificationGUI and Fluent.NotificationGUI:IsA("ScreenGui") then
Fluent.NotificationGUI.DisplayOrder = 1000
else
local fg = Fluent.GUI
if fg and fg:IsA("ScreenGui") and fg.Parent then
local ng = Instance.new("ScreenGui")
ng.Name = "J4F_NotifyGui"
ng.ResetOnSpawn = false
ng.DisplayOrder = 1000
ng.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ng.Parent = fg.Parent
for _, ch in ipairs(fg:GetChildren()) do
if ch:IsA("Frame") and ch ~= Window.Root and ch.AnchorPoint == Vector2.new(1, 1) and ch.Size.X.Offset == 310 then
ch.Parent = ng
break
end
end
notifyGui = ng
Hub.notifyGui = ng
end
end
end)
uiRefs.syncFns = {}
uiRefs.syncing = false
uiRefs.islandTweenToggles = {}
uiRefs.activeTabIndex = 1
uiRefs.tabBuilt = {}
uiRefs.tabBuilders = {}
uiRefs.tabObjects = {}
uiRefs.themedCallbacks = {}
local activeSliderMoveConn = nil
local activeSliderEndConn = nil
local dropdownOutsideConn = nil
local activeKeybindConn = nil
local activeKeybindResetFn = nil
local function stopSliderDrag()
if activeSliderMoveConn then
pcall(function() activeSliderMoveConn:Disconnect() end)
activeSliderMoveConn = nil
end
if activeSliderEndConn then
pcall(function() activeSliderEndConn:Disconnect() end)
activeSliderEndConn = nil
end
end
uiRefs.stopSliderDrag = stopSliderDrag
local function stopKeybindCapture()
if activeKeybindConn then
pcall(function() activeKeybindConn:Disconnect() end)
activeKeybindConn = nil
end
if activeKeybindResetFn then
local fn = activeKeybindResetFn
activeKeybindResetFn = nil
pcall(fn)
end
end
uiRefs.stopKeybindCapture = stopKeybindCapture
trackConn(UserInputService.WindowFocusReleased:Connect(function()
stopSliderDrag()
stopKeybindCapture()
end))
local FLUENT_THEMES = {
Dark = {
Accent = Color3.fromRGB(96, 205, 255),
Element = Color3.fromRGB(120, 120, 120),
ElementBorder = Color3.fromRGB(35, 35, 35),
InElementBorder = Color3.fromRGB(90, 90, 90),
ElementTransparency = 0.87,
ToggleSlider = Color3.fromRGB(120, 120, 120),
ToggleToggled = Color3.fromRGB(0, 0, 0),
SliderRail = Color3.fromRGB(120, 120, 120),
DropdownFrame = Color3.fromRGB(160, 160, 160),
DropdownHolder = Color3.fromRGB(45, 45, 45),
DropdownBorder = Color3.fromRGB(35, 35, 35),
DropdownOption = Color3.fromRGB(120, 120, 120),
Keybind = Color3.fromRGB(120, 120, 120),
Input = Color3.fromRGB(160, 160, 160),
InputFocused = Color3.fromRGB(10, 10, 10),
InputIndicator = Color3.fromRGB(150, 150, 150),
Text = Color3.fromRGB(240, 240, 240),
SubText = Color3.fromRGB(170, 170, 170),
HoverChange = 0.07,
},
Darker = {
Accent = Color3.fromRGB(72, 138, 182),
Element = Color3.fromRGB(70, 70, 70),
ElementBorder = Color3.fromRGB(25, 25, 25),
InElementBorder = Color3.fromRGB(55, 55, 55),
ElementTransparency = 0.82,
DropdownFrame = Color3.fromRGB(120, 120, 120),
DropdownHolder = Color3.fromRGB(35, 35, 35),
DropdownBorder = Color3.fromRGB(25, 25, 25),
},
Light = {
Accent = Color3.fromRGB(0, 103, 192),
Element = Color3.fromRGB(255, 255, 255),
ElementBorder = Color3.fromRGB(180, 180, 180),
InElementBorder = Color3.fromRGB(150, 150, 150),
ElementTransparency = 0.65,
ToggleSlider = Color3.fromRGB(40, 40, 40),
ToggleToggled = Color3.fromRGB(255, 255, 255),
SliderRail = Color3.fromRGB(40, 40, 40),
DropdownFrame = Color3.fromRGB(200, 200, 200),
DropdownHolder = Color3.fromRGB(240, 240, 240),
DropdownBorder = Color3.fromRGB(200, 200, 200),
DropdownOption = Color3.fromRGB(150, 150, 150),
Keybind = Color3.fromRGB(120, 120, 120),
Input = Color3.fromRGB(200, 200, 200),
InputFocused = Color3.fromRGB(100, 100, 100),
InputIndicator = Color3.fromRGB(80, 80, 80),
Text = Color3.fromRGB(0, 0, 0),
SubText = Color3.fromRGB(40, 40, 40),
HoverChange = 0.16,
},
Aqua = {
Accent = Color3.fromRGB(60, 165, 165),
Element = Color3.fromRGB(110, 160, 160),
ElementBorder = Color3.fromRGB(40, 70, 70),
InElementBorder = Color3.fromRGB(80, 110, 110),
ElementTransparency = 0.84,
ToggleSlider = Color3.fromRGB(110, 160, 160),
ToggleToggled = Color3.fromRGB(0, 0, 0),
SliderRail = Color3.fromRGB(110, 160, 160),
DropdownFrame = Color3.fromRGB(160, 200, 200),
DropdownHolder = Color3.fromRGB(40, 80, 80),
DropdownBorder = Color3.fromRGB(40, 65, 65),
DropdownOption = Color3.fromRGB(110, 160, 160),
Keybind = Color3.fromRGB(110, 160, 160),
Input = Color3.fromRGB(110, 160, 160),
InputFocused = Color3.fromRGB(20, 10, 30),
InputIndicator = Color3.fromRGB(130, 170, 170),
Text = Color3.fromRGB(240, 240, 240),
SubText = Color3.fromRGB(170, 170, 170),
HoverChange = 0.04,
},
Amethyst = {
Accent = Color3.fromRGB(97, 62, 167),
Element = Color3.fromRGB(140, 120, 160),
ElementBorder = Color3.fromRGB(60, 50, 70),
InElementBorder = Color3.fromRGB(100, 90, 110),
ElementTransparency = 0.87,
ToggleSlider = Color3.fromRGB(140, 120, 160),
ToggleToggled = Color3.fromRGB(0, 0, 0),
SliderRail = Color3.fromRGB(140, 120, 160),
DropdownFrame = Color3.fromRGB(170, 160, 200),
DropdownHolder = Color3.fromRGB(60, 45, 80),
DropdownBorder = Color3.fromRGB(50, 40, 65),
DropdownOption = Color3.fromRGB(140, 120, 160),
Keybind = Color3.fromRGB(140, 120, 160),
Input = Color3.fromRGB(140, 120, 160),
InputFocused = Color3.fromRGB(20, 10, 30),
InputIndicator = Color3.fromRGB(170, 150, 190),
Text = Color3.fromRGB(240, 240, 240),
SubText = Color3.fromRGB(170, 170, 170),
HoverChange = 0.04,
},
Rose = {
Accent = Color3.fromRGB(180, 55, 90),
Element = Color3.fromRGB(200, 120, 170),
ElementBorder = Color3.fromRGB(110, 70, 85),
InElementBorder = Color3.fromRGB(120, 90, 90),
ElementTransparency = 0.86,
ToggleSlider = Color3.fromRGB(200, 120, 170),
ToggleToggled = Color3.fromRGB(0, 0, 0),
SliderRail = Color3.fromRGB(200, 120, 170),
DropdownFrame = Color3.fromRGB(200, 160, 180),
DropdownHolder = Color3.fromRGB(120, 50, 75),
DropdownBorder = Color3.fromRGB(90, 40, 55),
DropdownOption = Color3.fromRGB(200, 120, 170),
Keybind = Color3.fromRGB(200, 120, 170),
Input = Color3.fromRGB(200, 120, 170),
InputFocused = Color3.fromRGB(20, 10, 30),
InputIndicator = Color3.fromRGB(170, 150, 190),
Text = Color3.fromRGB(240, 240, 240),
SubText = Color3.fromRGB(170, 170, 170),
HoverChange = 0.04,
},
}
local function getThemeProp(prop)
local t = FLUENT_THEMES[cfg.uiTheme or "Dark"]
if t and t[prop] ~= nil then return t[prop] end
return FLUENT_THEMES.Dark[prop]
end
local function regThemeFn(fn)
table.insert(uiRefs.themedCallbacks, fn)
end
function uiRefs.applyControlTheme()
for i = 1, #uiRefs.themedCallbacks do
pcall(uiRefs.themedCallbacks[i])
end
end
local FONT_MED = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
local FONT_REG = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
local FONT_SEC = Font.new("rbxassetid://12187365364", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
local popupRoot, popupSearch, popupScroll, popupStroke
local popupOptionPool = {}
local activeDropdownCtrl = nil
local function closeDropdownPopup()
if dropdownOutsideConn then
pcall(function() dropdownOutsideConn:Disconnect() end)
dropdownOutsideConn = nil
end
if popupRoot then
popupRoot.Visible = false
end
if activeDropdownCtrl and activeDropdownCtrl._scrollFrame then
pcall(function() activeDropdownCtrl._scrollFrame.ScrollingEnabled = true end)
end
activeDropdownCtrl = nil
end
uiRefs.closeDropdownPopup = closeDropdownPopup
local function ensurePopupCreated()
if popupRoot and popupRoot.Parent then return end
local root = Instance.new("Frame")
root.Name = "J4F_DropdownPopup"
root.Visible = false
root.ZIndex = 240
root.Size = UDim2.fromOffset(220, 260)
root.BackgroundColor3 = getThemeProp("DropdownHolder")
root.BorderSizePixel = 0
root.Parent = Fluent.GUI
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 7)
corner.Parent = root
popupStroke = Instance.new("UIStroke")
popupStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
popupStroke.Color = getThemeProp("DropdownBorder")
popupStroke.Thickness = 1
popupStroke.Parent = root
local search = Instance.new("TextBox")
search.Name = "SearchBox"
search.Visible = false
search.ZIndex = 242
search.Size = UDim2.new(1, -12, 0, 26)
search.Position = UDim2.fromOffset(6, 6)
search.BackgroundColor3 = getThemeProp("Input")
search.BackgroundTransparency = 0.85
search.BorderSizePixel = 0
search.FontFace = FONT_REG
search.TextSize = 12
search.TextColor3 = getThemeProp("Text")
search.PlaceholderColor3 = getThemeProp("SubText")
search.PlaceholderText = "Tim nhanh..."
search.Text = ""
search.ClearTextOnFocus = false
search.TextXAlignment = Enum.TextXAlignment.Left
search.Parent = root
local sCorner = Instance.new("UICorner")
sCorner.CornerRadius = UDim.new(0, 5)
sCorner.Parent = search
local sPad = Instance.new("UIPadding")
sPad.PaddingLeft = UDim.new(0, 8)
sPad.PaddingRight = UDim.new(0, 8)
sPad.Parent = search
local scroll = Instance.new("ScrollingFrame")
scroll.Name = "List"
scroll.ZIndex = 241
scroll.Size = UDim2.new(1, -10, 1, -12)
scroll.Position = UDim2.fromOffset(5, 6)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 4
scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
scroll.ScrollBarImageTransparency = 0.75
scroll.CanvasSize = UDim2.fromOffset(0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.ScrollingDirection = Enum.ScrollingDirection.Y
scroll.Parent = root
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 3)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = scroll
popupRoot = root
popupSearch = search
popupScroll = scroll
regThemeFn(function()
if not popupRoot or not popupRoot.Parent then return end
popupRoot.BackgroundColor3 = getThemeProp("DropdownHolder")
popupStroke.Color = getThemeProp("DropdownBorder")
popupSearch.BackgroundColor3 = getThemeProp("Input")
popupSearch.TextColor3 = getThemeProp("Text")
popupSearch.PlaceholderColor3 = getThemeProp("SubText")
end)
search:GetPropertyChangedSignal("Text"):Connect(function()
if activeDropdownCtrl and popupRoot.Visible then
activeDropdownCtrl:_renderPopup(search.Text)
end
end)
end
local function getPooledOptionRow(idx)
local row = popupOptionPool[idx]
if row and row.btn and row.btn.Parent == popupScroll then
return row
end
local btn = Instance.new("TextButton")
btn.Name = "Opt_" .. tostring(idx)
btn.Size = UDim2.new(1, -4, 0, 30)
btn.BackgroundColor3 = getThemeProp("DropdownOption")
btn.BackgroundTransparency = 1
btn.AutoButtonColor = false
btn.BorderSizePixel = 0
btn.Text = ""
btn.ZIndex = 243
btn.LayoutOrder = idx
btn.Parent = popupScroll
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 5)
corner.Parent = btn
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.Size = UDim2.fromOffset(4, 14)
bar.Position = UDim2.fromOffset(2, 15)
bar.AnchorPoint = Vector2.new(0, 0.5)
bar.BackgroundColor3 = getThemeProp("Accent")
bar.BackgroundTransparency = 1
bar.BorderSizePixel = 0
bar.ZIndex = 244
bar.Parent = btn
local bCorner = Instance.new("UICorner")
bCorner.CornerRadius = UDim.new(0, 2)
bCorner.Parent = bar
local lbl = Instance.new("TextLabel")
lbl.Name = "Lbl"
lbl.Size = UDim2.new(1, -16, 1, 0)
lbl.Position = UDim2.fromOffset(12, 0)
lbl.BackgroundTransparency = 1
lbl.FontFace = FONT_REG
lbl.TextSize = 13
lbl.TextColor3 = getThemeProp("Text")
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextTruncate = Enum.TextTruncate.AtEnd
lbl.ZIndex = 244
lbl.Parent = btn
row = { btn = btn, bar = bar, lbl = lbl, value = nil }
btn.MouseButton1Click:Connect(function()
if activeDropdownCtrl and row.value ~= nil then
activeDropdownCtrl:_onOptionClick(row.value)
end
end)
popupOptionPool[idx] = row
return row
end
function Window.Minimize(self)
self.Minimized = not self.Minimized
closeDropdownPopup()
stopSliderDrag()
stopKeybindCapture()
if Fluent.CloseDropdowns then
pcall(Fluent.CloseDropdowns)
end
local gui = (Fluent.GUI and Fluent.GUI:IsA("ScreenGui") and Fluent.GUI)
or Hub.fluentGui
or (self.Root and self.Root:FindFirstAncestorOfClass("ScreenGui"))
if not self.Minimized then
if gui and gui.Parent == nil then
local okH, g1 = pcall(function() return type(gethui) == "function" and gethui() or nil end)
local safeParent = (okH and g1)
or game:GetService("CoreGui")
or player:FindFirstChildOfClass("PlayerGui")
if safeParent then pcall(function() gui.Parent = safeParent end) end
end
if self.Root and self.Root.Parent == nil and gui then
pcall(function() self.Root.Parent = gui end)
end
if self.Root then
pcall(function()
local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
local absPos = self.Root.AbsolutePosition
local absSize = self.Root.AbsoluteSize
if absSize.X > 0 and absSize.Y > 0 and (
absPos.X + absSize.X < 40
or absPos.X > vp.X - 40
or absPos.Y + absSize.Y < 40
or absPos.Y > vp.Y - 40
) then
local ap = self.Root.AnchorPoint
self.Root.Position = UDim2.fromOffset(
math.floor((vp.X - absSize.X) * 0.5 + absSize.X * ap.X),
math.floor((vp.Y - absSize.Y) * 0.5 + absSize.Y * ap.Y)
)
end
end)
end
end
if gui and gui:IsA("ScreenGui") then
pcall(function() gui.Enabled = not self.Minimized end)
end
if self.Root then
pcall(function() self.Root.Visible = not self.Minimized end)
end
if Fluent.UseAcrylic and self.AcrylicPaint and self.AcrylicPaint.SetVisibility then
pcall(self.AcrylicPaint.SetVisibility, (not self.Minimized) and Fluent.Acrylic)
end
if not self.Minimized then
task.delay(0.12, function()
if not state.alive or (Window and Window.Minimized) then return end
if runtime.pvpDropdownDirty and uiRefs.refreshPvpDropdowns then
runtime.pvpDropdownDirty = false
pcall(uiRefs.refreshPvpDropdowns)
end
if uiRefs.refreshActiveTabStatus then
pcall(uiRefs.refreshActiveTabStatus)
end
end)
end
end
local toggleBtnGui
pcall(function()
local parentGui = (type(gethui) == "function" and pcall(gethui) and gethui())
or game:GetService("CoreGui")
or player:FindFirstChildOfClass("PlayerGui")
if parentGui then
local old = parentGui:FindFirstChild("J4F_TogglePill")
if old then old:Destroy() end
local sg = Instance.new("ScreenGui")
sg.Name = "J4F_TogglePill"
sg.ResetOnSpawn = false
sg.DisplayOrder = 999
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
btn.Text = "J4F Hub"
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
end)
toggleBtnGui = sg
Hub.toggleBtnGui = sg
Hub.toggleBtnRef = btn
end
end)
cleanupSelf = function()
if not state.alive then return end
state.alive = false
stopSliderDrag()
stopKeybindCapture()
closeDropdownPopup()
if runtime.blazeEmberConn then pcall(function() runtime.blazeEmberConn:Disconnect() end); runtime.blazeEmberConn = nil end
if runtime.fireFlowerWsConn then pcall(function() runtime.fireFlowerWsConn:Disconnect() end); runtime.fireFlowerWsConn = nil end
if runtime.fireFlowerFxConn then pcall(function() runtime.fireFlowerFxConn:Disconnect() end); runtime.fireFlowerFxConn = nil end
if runtime.fishingConn then pcall(function() runtime.fishingConn:Disconnect() end); runtime.fishingConn = nil end
if runtime.fishingRemoteConn then pcall(function() runtime.fishingRemoteConn:Disconnect() end); runtime.fishingRemoteConn = nil end
Hub.syncNoClipConns(false)
Hub.releaseSimRadius()
for _, conn in ipairs(state.connections) do pcall(function() conn:Disconnect() end) end
table.clear(state.connections)
if toggleBtnGui then pcall(function() toggleBtnGui:Destroy() end); toggleBtnGui = nil end
if notifyGui then pcall(function() notifyGui:Destroy() end); notifyGui = nil end
if Fluent and not Fluent.Unloaded then pcall(function() Fluent:Destroy() end) end
if Hub.fluentGui then pcall(function() Hub.fluentGui:Destroy() end); Hub.fluentGui = nil end
if Hub.fluentNotifGui then pcall(function() Hub.fluentNotifGui:Destroy() end); Hub.fluentNotifGui = nil end
if _G.J4F_WINDOW == Window then _G.J4F_WINDOW = nil end
if _G.J4F_BF_CLEANUP_V2 == cleanupSelf then _G.J4F_BF_CLEANUP_V2 = nil end
end
_G.J4F_BF_CLEANUP_V2 = cleanupSelf
if STATE and STATE.onCleanup then
STATE.onCleanup(function()
if cleanupSelf then pcall(cleanupSelf) end
end)
end
function Hub.notify(title, content, _icon, duration)
pcall(function()
Fluent:Notify({
Title = tostring(title or "J4F"),
Content = tostring(content or ""),
Duration = duration or 3,
})
end)
end
function uiRefs.regSync(fn)
table.insert(uiRefs.syncFns, fn)
end
function uiRefs.syncAll()
uiRefs.syncing = true
for i = 1, #uiRefs.syncFns do
pcall(uiRefs.syncFns[i])
end
uiRefs.syncing = false
end
function Hub.extractDropdownSingle(v)
if type(v) == "table" then return v.Title and tostring(v.Title) or nil end
if type(v) == "string" and v ~= "" then return v end
return nil
end
function Hub.extractDropdownItems(selected)
local items = {}
if type(selected) == "string" then
if selected ~= "" then table.insert(items, selected) end
elseif type(selected) == "table" then
if selected.Title then
table.insert(items, tostring(selected.Title))
else
local hasStringKey = false
for k in pairs(selected) do
if type(k) == "string" then hasStringKey = true break end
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
function Hub.bindSync(ctrl, getter)
if ctrl and ctrl.Set then
uiRefs.regSync(function() ctrl:Set(getter()) end)
end
return ctrl
end
local function createFluentRow(parentContainer, title, desc, rightReservePx, interactive)
local row = Instance.new("TextButton")
row.Size = UDim2.new(1, 0, 0, 0)
row.AutomaticSize = Enum.AutomaticSize.Y
row.BackgroundColor3 = getThemeProp("Element")
row.BackgroundTransparency = getThemeProp("ElementTransparency")
row.BorderSizePixel = 0
row.AutoButtonColor = false
row.Text = ""
row.LayoutOrder = 7
row.Parent = parentContainer
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 4)
corner.Parent = row
local stroke = Instance.new("UIStroke")
stroke.Transparency = 0.5
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Color = getThemeProp("ElementBorder")
stroke.Parent = row
local holder = Instance.new("Frame")
holder.AutomaticSize = Enum.AutomaticSize.Y
holder.BackgroundTransparency = 1
holder.Position = UDim2.fromOffset(10, 0)
holder.Size = UDim2.new(1, -(rightReservePx or 28), 0, 0)
holder.Parent = row
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.Padding = UDim.new(0, 2)
list.Parent = holder
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 10)
pad.PaddingBottom = UDim.new(0, 10)
pad.Parent = holder
local titleLbl = Instance.new("TextLabel")
titleLbl.FontFace = FONT_MED
titleLbl.Text = tostring(title or "")
titleLbl.TextColor3 = getThemeProp("Text")
titleLbl.TextSize = 13
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.TextWrapped = true
titleLbl.AutomaticSize = Enum.AutomaticSize.Y
titleLbl.Size = UDim2.new(1, 0, 0, 14)
titleLbl.BackgroundTransparency = 1
titleLbl.LayoutOrder = 1
titleLbl.Parent = holder
local descStr = tostring(desc or "")
local descLbl = Instance.new("TextLabel")
descLbl.FontFace = FONT_REG
descLbl.Text = descStr
descLbl.Visible = (descStr ~= "")
descLbl.TextColor3 = getThemeProp("SubText")
descLbl.TextSize = 12
descLbl.TextWrapped = true
descLbl.TextXAlignment = Enum.TextXAlignment.Left
descLbl.AutomaticSize = Enum.AutomaticSize.Y
descLbl.Size = UDim2.new(1, 0, 0, 14)
descLbl.BackgroundTransparency = 1
descLbl.LayoutOrder = 2
descLbl.Parent = holder
if interactive then
row.MouseEnter:Connect(function()
row.BackgroundTransparency = math.clamp(getThemeProp("ElementTransparency") - getThemeProp("HoverChange"), 0, 1)
end)
row.MouseLeave:Connect(function()
row.BackgroundTransparency = getThemeProp("ElementTransparency")
end)
end
regThemeFn(function()
if not row.Parent then return end
row.BackgroundColor3 = getThemeProp("Element")
row.BackgroundTransparency = getThemeProp("ElementTransparency")
stroke.Color = getThemeProp("ElementBorder")
titleLbl.TextColor3 = getThemeProp("Text")
descLbl.TextColor3 = getThemeProp("SubText")
end)
return row, titleLbl, descLbl, stroke
end
local function wrapContainer(container, scrollFrame)
local api = {}
function api:Section(title)
local root = Instance.new("Frame")
root.BackgroundTransparency = 1
root.Size = UDim2.new(1, 0, 0, 0)
root.AutomaticSize = Enum.AutomaticSize.Y
root.LayoutOrder = 7
root.Parent = container
local rootList = Instance.new("UIListLayout")
rootList.Padding = UDim.new(0, 6)
rootList.SortOrder = Enum.SortOrder.LayoutOrder
rootList.Parent = root
local header = Instance.new("TextLabel")
header.BackgroundTransparency = 1
header.FontFace = FONT_SEC
header.Text = tostring(title or "")
header.TextSize = 17
header.TextColor3 = getThemeProp("Text")
header.TextXAlignment = Enum.TextXAlignment.Left
header.Size = UDim2.new(1, -10, 0, 20)
header.LayoutOrder = 1
header.Parent = root
local body = Instance.new("Frame")
body.BackgroundTransparency = 1
body.Size = UDim2.new(1, 0, 0, 0)
body.AutomaticSize = Enum.AutomaticSize.Y
body.LayoutOrder = 2
body.Parent = root
local bodyList = Instance.new("UIListLayout")
bodyList.Padding = UDim.new(0, 5)
bodyList.SortOrder = Enum.SortOrder.LayoutOrder
bodyList.Parent = body
regThemeFn(function()
if header.Parent then header.TextColor3 = getThemeProp("Text") end
end)
return wrapContainer(body, scrollFrame)
end
function api:Paragraph(opts)
local descInit = opts.Desc or opts.Content or ""
local row, titleLbl, descLbl, stroke = createFluentRow(container, opts.Title or "", descInit, 22, false)
row.BackgroundTransparency = 0.92
stroke.Transparency = 0.6
local lastDesc = tostring(descInit)
return {
SetDesc = function(_, text)
local s = tostring(text or "")
if s ~= lastDesc then
lastDesc = s
descLbl.Visible = (s ~= "")
descLbl.Text = s
end
end,
SetTitle = function(_, text)
titleLbl.Text = tostring(text or "")
end,
Raw = row,
}
end
function api:Button(opts)
local row, titleLbl, descLbl = createFluentRow(container, opts.Title or "Button", opts.Desc or "", 36, true)
local chev = Instance.new("ImageLabel")
chev.Image = "rbxassetid://10709791437"
chev.Size = UDim2.fromOffset(16, 16)
chev.AnchorPoint = Vector2.new(1, 0.5)
chev.Position = UDim2.new(1, -10, 0.5, 0)
chev.BackgroundTransparency = 1
chev.ImageColor3 = getThemeProp("Text")
chev.Parent = row
regThemeFn(function()
if chev.Parent then chev.ImageColor3 = getThemeProp("Text") end
end)
if opts.Callback then
row.MouseButton1Click:Connect(function()
local ok, err = pcall(opts.Callback)
if not ok and _G.J4F_DEBUG then warn("[J4F Button]", err) end
end)
end
return {
SetTitle = function(_, t) titleLbl.Text = tostring(t or "") end,
SetDesc = function(_, d)
local s = tostring(d or "")
descLbl.Visible = (s ~= "")
descLbl.Text = s
end,
Raw = row,
}
end
function api:Toggle(opts)
local curVal = (opts.Value == true)
local row = createFluentRow(container, opts.Title or "Toggle", opts.Desc or "", 60, true)
local pill = Instance.new("Frame")
pill.Size = UDim2.fromOffset(36, 18)
pill.AnchorPoint = Vector2.new(1, 0.5)
pill.Position = UDim2.new(1, -10, 0.5, 0)
pill.BackgroundColor3 = getThemeProp("Accent")
pill.BackgroundTransparency = curVal and 0 or 1
pill.BorderSizePixel = 0
pill.Parent = row
local pCorner = Instance.new("UICorner")
pCorner.CornerRadius = UDim.new(0, 9)
pCorner.Parent = pill
local pStroke = Instance.new("UIStroke")
pStroke.Transparency = 0.5
pStroke.Color = curVal and getThemeProp("Accent") or getThemeProp("ToggleSlider")
pStroke.Parent = pill
local knob = Instance.new("ImageLabel")
knob.AnchorPoint = Vector2.new(0, 0.5)
knob.Size = UDim2.fromOffset(14, 14)
knob.Position = UDim2.new(0, curVal and 19 or 2, 0.5, 0)
knob.Image = "http://www.roblox.com/asset/?id=12266946128"
knob.BackgroundTransparency = 1
knob.ImageColor3 = curVal and getThemeProp("ToggleToggled") or getThemeProp("ToggleSlider")
knob.ImageTransparency = curVal and 0 or 0.5
knob.Parent = pill
local function applyVisual(v, animate)
pStroke.Color = v and getThemeProp("Accent") or getThemeProp("ToggleSlider")
knob.ImageColor3 = v and getThemeProp("ToggleToggled") or getThemeProp("ToggleSlider")
knob.ImageTransparency = v and 0 or 0.5
local targetPos = UDim2.new(0, v and 19 or 2, 0.5, 0)
local targetTrans = v and 0 or 1
if animate then
local ti = TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
TweenService:Create(knob, ti, { Position = targetPos }):Play()
TweenService:Create(pill, ti, { BackgroundTransparency = targetTrans }):Play()
else
knob.Position = targetPos
pill.BackgroundTransparency = targetTrans
end
end
regThemeFn(function()
if not pill.Parent then return end
pill.BackgroundColor3 = getThemeProp("Accent")
applyVisual(curVal, false)
end)
row.MouseButton1Click:Connect(function()
curVal = not curVal
applyVisual(curVal, true)
if opts.Callback and not uiRefs.syncing then
local ok, err = pcall(opts.Callback, curVal)
if not ok and _G.J4F_DEBUG then warn("[J4F Toggle]", err) end
if not opts.NoAutoSave then cfgMgr.scheduleSave() end
end
end)
return {
Set = function(_, v)
local nv = (v == true)
if nv ~= curVal then
curVal = nv
applyVisual(curVal, false)
end
end,
Raw = { Value = curVal, Frame = row },
}
end
function api:Slider(opts)
local vtbl = opts.Value or {}
local minV = vtbl.Min or 0
local maxV = vtbl.Max or 100
local step = opts.Step or 1
local rounding = (step < 1) and math.clamp(math.ceil(-math.log10(step)), 1, 3) or 0
local mult = 10 ^ rounding
local curVal = math.clamp(tonumber(vtbl.Default) or minV, minV, maxV)
local row = createFluentRow(container, opts.Title or "Slider", opts.Desc or "", 185, false)
local rail = Instance.new("Frame")
rail.Size = UDim2.fromOffset(146, 4)
rail.AnchorPoint = Vector2.new(1, 0.5)
rail.Position = UDim2.new(1, -12, 0.5, 0)
rail.BackgroundColor3 = getThemeProp("SliderRail")
rail.BackgroundTransparency = 0.4
rail.BorderSizePixel = 0
rail.Parent = row
local rCorner = Instance.new("UICorner")
rCorner.CornerRadius = UDim.new(1, 0)
rCorner.Parent = rail
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = getThemeProp("Accent")
fill.BorderSizePixel = 0
fill.Parent = rail
local fCorner = Instance.new("UICorner")
fCorner.CornerRadius = UDim.new(1, 0)
fCorner.Parent = fill
local dot = Instance.new("ImageLabel")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0, 0.5)
dot.Size = UDim2.fromOffset(14, 14)
dot.BackgroundTransparency = 1
dot.Image = "http://www.roblox.com/asset/?id=12266946128"
dot.ImageColor3 = getThemeProp("Accent")
dot.Parent = rail
local valLbl = Instance.new("TextLabel")
valLbl.FontFace = FONT_REG
valLbl.TextSize = 12
valLbl.TextColor3 = getThemeProp("SubText")
valLbl.TextXAlignment = Enum.TextXAlignment.Right
valLbl.BackgroundTransparency = 1
valLbl.Size = UDim2.fromOffset(56, 14)
valLbl.AnchorPoint = Vector2.new(1, 0.5)
valLbl.Position = UDim2.new(0, -8, 0.5, 0)
valLbl.Parent = rail
local hitBtn = Instance.new("TextButton")
hitBtn.Text = ""
hitBtn.AutoButtonColor = false
hitBtn.BackgroundTransparency = 1
hitBtn.BorderSizePixel = 0
hitBtn.Size = UDim2.new(1, 18, 0, 28)
hitBtn.Position = UDim2.fromOffset(-9, -12)
hitBtn.ZIndex = 12
hitBtn.Active = true
hitBtn.Parent = rail
local function renderVal(v)
local frac = (maxV > minV) and math.clamp((v - minV) / (maxV - minV), 0, 1) or 0
fill.Size = UDim2.fromScale(frac, 1)
dot.Position = UDim2.fromScale(frac, 0.5)
valLbl.Text = tostring(v)
end
renderVal(curVal)
local function snapVal(raw)
local snapped = minV + math.floor(((raw - minV) / step) + 0.5) * step
snapped = math.clamp(snapped, minV, maxV)
if rounding == 0 then
return math.floor(snapped + 0.5)
end
return math.floor(snapped * mult + 0.5) / mult
end
local function applyAtX(posX)
local absW = rail.AbsoluteSize.X
if absW <= 1 then return end
local scale = math.clamp((posX - rail.AbsolutePosition.X) / absW, 0, 1)
local nv = snapVal(minV + ((maxV - minV) * scale))
if nv ~= curVal then
curVal = nv
renderVal(curVal)
if opts.Callback and not uiRefs.syncing then
pcall(opts.Callback, curVal)
if not opts.NoAutoSave then cfgMgr.scheduleSave() end
end
end
end
hitBtn.InputBegan:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
stopSliderDrag()
applyAtX(input.Position.X)
activeSliderMoveConn = UserInputService.InputChanged:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
applyAtX(inp.Position.X)
end
end)
activeSliderEndConn = UserInputService.InputEnded:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
stopSliderDrag()
end
end)
end
end)
regThemeFn(function()
if not rail.Parent then return end
rail.BackgroundColor3 = getThemeProp("SliderRail")
fill.BackgroundColor3 = getThemeProp("Accent")
dot.ImageColor3 = getThemeProp("Accent")
valLbl.TextColor3 = getThemeProp("SubText")
end)
return {
Set = function(_, v)
local nv = tonumber(v)
if not nv then return end
nv = snapVal(nv)
if nv ~= curVal then
curVal = nv
renderVal(curVal)
end
end,
Raw = { Frame = row },
}
end
function api:Dropdown(opts)
local isMulti = (opts.Multi == true)
local allowNull = (opts.AllowNone ~= false)
local values = opts.Values or {}
local function toMultiMap(src)
local out = {}
if type(src) ~= "table" then return out end
for k, v in pairs(src) do
if type(k) == "number" then
if type(v) == "string" and v ~= "" then out[v] = true end
elseif type(k) == "string" and v == true then
out[k] = true
end
end
return out
end
local curVal
if isMulti then
curVal = toMultiMap(opts.Value)
else
curVal = (type(opts.Value) == "string" and opts.Value ~= "") and opts.Value or values[1]
end
local row = createFluentRow(container, opts.Title or "Dropdown", opts.Desc or "", 180, false)
local ddBtn = Instance.new("TextButton")
ddBtn.Size = UDim2.fromOffset(160, 30)
ddBtn.Position = UDim2.new(1, -10, 0.5, 0)
ddBtn.AnchorPoint = Vector2.new(1, 0.5)
ddBtn.BackgroundColor3 = getThemeProp("DropdownFrame")
ddBtn.BackgroundTransparency = 0.88
ddBtn.AutoButtonColor = false
ddBtn.BorderSizePixel = 0
ddBtn.Text = ""
ddBtn.Parent = row
local dCorner = Instance.new("UICorner")
dCorner.CornerRadius = UDim.new(0, 5)
dCorner.Parent = ddBtn
local dStroke = Instance.new("UIStroke")
dStroke.Transparency = 0.5
dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
dStroke.Color = getThemeProp("InElementBorder")
dStroke.Parent = ddBtn
local dLbl = Instance.new("TextLabel")
dLbl.FontFace = FONT_REG
dLbl.TextSize = 13
dLbl.TextColor3 = getThemeProp("Text")
dLbl.TextXAlignment = Enum.TextXAlignment.Left
dLbl.Size = UDim2.new(1, -28, 1, 0)
dLbl.Position = UDim2.fromOffset(8, 0)
dLbl.BackgroundTransparency = 1
dLbl.TextTruncate = Enum.TextTruncate.AtEnd
dLbl.Parent = ddBtn
local dIcon = Instance.new("ImageLabel")
dIcon.Image = "rbxassetid://10709790948"
dIcon.Size = UDim2.fromOffset(16, 16)
dIcon.AnchorPoint = Vector2.new(1, 0.5)
dIcon.Position = UDim2.new(1, -8, 0.5, 0)
dIcon.BackgroundTransparency = 1
dIcon.ImageColor3 = getThemeProp("SubText")
dIcon.Parent = ddBtn
regThemeFn(function()
if not ddBtn.Parent then return end
ddBtn.BackgroundColor3 = getThemeProp("DropdownFrame")
dStroke.Color = getThemeProp("InElementBorder")
dLbl.TextColor3 = getThemeProp("Text")
dIcon.ImageColor3 = getThemeProp("SubText")
end)
local rawRef = { Values = values, Value = curVal }
local ctrl = {
_scrollFrame = scrollFrame,
Raw = rawRef,
}
local function updateDisplayText()
if isMulti then
local parts = {}
for i = 1, #values do
local item = values[i]
if curVal[item] then table.insert(parts, item) end
end
dLbl.Text = (#parts > 0) and table.concat(parts, ", ") or "--"
else
dLbl.Text = (type(curVal) == "string" and curVal ~= "") and curVal or "--"
end
end
updateDisplayText()
function ctrl:_renderPopup(filterStr)
ensurePopupCreated()
local q = (type(filterStr) == "string" and filterStr ~= "") and filterStr:lower() or nil
local showSearch = (#values > 8)
popupSearch.Visible = showSearch
popupScroll.Position = UDim2.fromOffset(5, showSearch and 36 or 6)
popupScroll.Size = UDim2.new(1, -10, 1, showSearch and -42 or -12)
local accent = getThemeProp("Accent")
local optColor = getThemeProp("DropdownOption")
local txtColor = getThemeProp("Text")
local shown = 0
for i = 1, #values do
local item = tostring(values[i])
if not q or item:lower():find(q, 1, true) then
shown += 1
local pRow = getPooledOptionRow(shown)
pRow.value = item
pRow.lbl.Text = item
pRow.lbl.TextColor3 = txtColor
pRow.bar.BackgroundColor3 = accent
pRow.btn.BackgroundColor3 = optColor
local isSel = isMulti and (curVal[item] == true) or (curVal == item)
pRow.btn.BackgroundTransparency = isSel and 0.85 or 1
pRow.bar.BackgroundTransparency = isSel and 0 or 1
pRow.btn.Visible = true
end
end
for i = shown + 1, #popupOptionPool do
popupOptionPool[i].btn.Visible = false
end
local listH = math.min(math.max(shown, 1) * 33 + 8, 250)
local totalH = listH + (showSearch and 36 or 6)
local popW = math.max(ddBtn.AbsoluteSize.X + 40, 210)
local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
local posX = math.clamp(ddBtn.AbsolutePosition.X - 30, 8, math.max(8, vp.X - popW - 8))
local posY = ddBtn.AbsolutePosition.Y + ddBtn.AbsoluteSize.Y + 4
if posY + totalH > vp.Y - 8 then
posY = math.max(8, ddBtn.AbsolutePosition.Y - totalH - 4)
end
popupRoot.Size = UDim2.fromOffset(popW, totalH)
popupRoot.Position = UDim2.fromOffset(posX, posY)
end
function ctrl:_onOptionClick(item)
if isMulti then
if curVal[item] then
local cnt = 0
for _ in pairs(curVal) do cnt += 1 end
if cnt <= 1 and not allowNull then return end
curVal[item] = nil
else
curVal[item] = true
end
else
if curVal == item then
if allowNull then curVal = nil else closeDropdownPopup(); return end
else
curVal = item
end
end
rawRef.Value = curVal
updateDisplayText()
if isMulti then
self:_renderPopup(popupSearch and popupSearch.Text or "")
else
closeDropdownPopup()
end
if opts.Callback and not uiRefs.syncing then
pcall(opts.Callback, curVal)
if not opts.NoAutoSave then cfgMgr.scheduleSave() end
end
end
ddBtn.MouseButton1Click:Connect(function()
if activeDropdownCtrl == ctrl and popupRoot and popupRoot.Visible then
closeDropdownPopup()
return
end
closeDropdownPopup()
ensurePopupCreated()
activeDropdownCtrl = ctrl
popupSearch.Text = ""
if scrollFrame then pcall(function() scrollFrame.ScrollingEnabled = false end) end
ctrl:_renderPopup("")
popupRoot.Visible = true
dropdownOutsideConn = UserInputService.InputBegan:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
if not popupRoot or not popupRoot.Visible then
closeDropdownPopup()
return
end
local p = inp.Position
local rp, rs = popupRoot.AbsolutePosition, popupRoot.AbsoluteSize
local bp, bs = ddBtn.AbsolutePosition, ddBtn.AbsoluteSize
local inPopup = (p.X >= rp.X and p.X <= rp.X + rs.X and p.Y >= rp.Y and p.Y <= rp.Y + rs.Y)
local inBtn = (p.X >= bp.X and p.X <= bp.X + bs.X and p.Y >= bp.Y and p.Y <= bp.Y + bs.Y)
if not inPopup and not inBtn then
closeDropdownPopup()
end
end
end)
end)
function ctrl:Set(v)
if isMulti then
curVal = toMultiMap(v)
else
curVal = (type(v) == "string" and v ~= "") and v or nil
end
rawRef.Value = curVal
updateDisplayText()
if activeDropdownCtrl == ctrl and popupRoot and popupRoot.Visible then
ctrl:_renderPopup(popupSearch and popupSearch.Text or "")
end
end
function ctrl:Refresh(newVals)
if type(newVals) == "table" then
values = newVals
rawRef.Values = values
end
updateDisplayText()
if activeDropdownCtrl == ctrl and popupRoot and popupRoot.Visible then
ctrl:_renderPopup(popupSearch and popupSearch.Text or "")
end
end
ctrl.SetValues = ctrl.Refresh
return ctrl
end
function api:Input(opts)
local row = createFluentRow(container, opts.Title or "Input", opts.Desc or "", 180, false)
local boxFrame = Instance.new("Frame")
boxFrame.Size = UDim2.fromOffset(160, 30)
boxFrame.Position = UDim2.new(1, -10, 0.5, 0)
boxFrame.AnchorPoint = Vector2.new(1, 0.5)
boxFrame.BackgroundColor3 = getThemeProp("Input")
boxFrame.BackgroundTransparency = 0.88
boxFrame.BorderSizePixel = 0
boxFrame.Parent = row
local bCorner = Instance.new("UICorner")
bCorner.CornerRadius = UDim.new(0, 4)
bCorner.Parent = boxFrame
local bStroke = Instance.new("UIStroke")
bStroke.Transparency = 0.5
bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
bStroke.Color = getThemeProp("InElementBorder")
bStroke.Parent = boxFrame
local tb = Instance.new("TextBox")
tb.Size = UDim2.new(1, -12, 1, 0)
tb.Position = UDim2.fromOffset(6, 0)
tb.BackgroundTransparency = 1
tb.FontFace = FONT_REG
tb.TextSize = 13
tb.TextColor3 = getThemeProp("Text")
tb.PlaceholderColor3 = getThemeProp("SubText")
tb.PlaceholderText = tostring(opts.Placeholder or "")
tb.Text = tostring(opts.Value or "")
tb.ClearTextOnFocus = false
tb.TextXAlignment = Enum.TextXAlignment.Left
tb.ClipsDescendants = true
tb.Parent = boxFrame
regThemeFn(function()
if not boxFrame.Parent then return end
boxFrame.BackgroundColor3 = getThemeProp("Input")
bStroke.Color = getThemeProp("InElementBorder")
tb.TextColor3 = getThemeProp("Text")
tb.PlaceholderColor3 = getThemeProp("SubText")
end)
tb:GetPropertyChangedSignal("Text"):Connect(function()
if opts.Callback and not uiRefs.syncing then
pcall(opts.Callback, tb.Text)
if not opts.NoAutoSave then cfgMgr.scheduleSave() end
end
end)
return {
Set = function(_, v)
local s = tostring(v or "")
if tb.Text ~= s then tb.Text = s end
end,
Raw = tb,
}
end
function api:Keybind(opts)
local curKey = tostring(opts.Value or "RightControl")
local picking = false
local row = createFluentRow(container, opts.Title or "Keybind", opts.Desc or "", 130, false)
local kBtn = Instance.new("TextButton")
kBtn.Size = UDim2.fromOffset(96, 26)
kBtn.Position = UDim2.new(1, -10, 0.5, 0)
kBtn.AnchorPoint = Vector2.new(1, 0.5)
kBtn.BackgroundColor3 = getThemeProp("Keybind")
kBtn.BackgroundTransparency = 0.85
kBtn.AutoButtonColor = false
kBtn.BorderSizePixel = 0
kBtn.FontFace = FONT_REG
kBtn.TextSize = 12
kBtn.TextColor3 = getThemeProp("Text")
kBtn.Text = curKey
kBtn.Parent = row
local kCorner = Instance.new("UICorner")
kCorner.CornerRadius = UDim.new(0, 5)
kCorner.Parent = kBtn
local kStroke = Instance.new("UIStroke")
kStroke.Transparency = 0.5
kStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
kStroke.Color = getThemeProp("InElementBorder")
kStroke.Parent = kBtn
regThemeFn(function()
if not kBtn.Parent then return end
kBtn.BackgroundColor3 = getThemeProp("Keybind")
kStroke.Color = getThemeProp("InElementBorder")
kBtn.TextColor3 = getThemeProp("Text")
end)
kBtn.MouseButton1Click:Connect(function()
if picking then return end
stopKeybindCapture()
picking = true
kBtn.Text = "..."
activeKeybindResetFn = function()
picking = false
if kBtn and kBtn.Parent then kBtn.Text = curKey end
end
activeKeybindConn = UserInputService.InputBegan:Connect(function(inp, gp)
if gp then return end
if inp.UserInputType == Enum.UserInputType.Keyboard and inp.KeyCode ~= Enum.KeyCode.Unknown then
local nextKey = inp.KeyCode.Name
curKey = nextKey
stopKeybindCapture()
if opts.Callback and not uiRefs.syncing then
pcall(opts.Callback, nextKey)
if not opts.NoAutoSave then cfgMgr.scheduleSave() end
end
end
end)
end)
return {
Set = function(_, v)
curKey = tostring(v or "RightControl")
kBtn.Text = curKey
end,
Raw = kBtn,
}
end
function api:CfgToggle(cfgKey, title, desc, afterFn, extraOpts)
local o = {
Title = title,
Desc = desc,
Value = cfg[cfgKey] == true,
NoAutoSave = extraOpts and extraOpts.NoAutoSave,
Callback = function(v)
cfg[cfgKey] = v
if afterFn then afterFn(v) end
end,
}
return Hub.bindSync(api:Toggle(o), function() return cfg[cfgKey] == true end)
end
function api:CfgSlider(cfgKey, title, minV, maxV, step, desc, afterFn, extraOpts)
local isInt = (step == nil or step >= 1) and not (extraOpts and extraOpts.Float)
local o = {
Title = title,
Desc = desc,
Value = { Min = minV, Max = maxV, Default = cfg[cfgKey] },
Step = step or 1,
NoAutoSave = extraOpts and extraOpts.NoAutoSave,
Callback = function(v)
local nv = isInt and math.floor(v + 0.5) or v
if extraOpts and extraOpts.MinClamp then nv = math.max(nv, extraOpts.MinClamp) end
cfg[cfgKey] = nv
if afterFn then afterFn(nv) end
end,
}
return Hub.bindSync(api:Slider(o), function() return cfg[cfgKey] end)
end
function api:CfgDropdown(cfgKey, title, values, desc, afterFn, extraOpts)
local o = {
Title = title,
Desc = desc,
Values = values,
Value = cfg[cfgKey],
AllowNone = extraOpts and extraOpts.AllowNone,
NoAutoSave = extraOpts and extraOpts.NoAutoSave,
Callback = function(v)
local s = Hub.extractDropdownSingle(v)
if s then
cfg[cfgKey] = s
if afterFn then afterFn(s) end
end
end,
}
return Hub.bindSync(api:Dropdown(o), function() return cfg[cfgKey] end)
end
function api:CfgMultiDropdown(cfgKey, title, values, orderedKeys, desc, afterFn, extraOpts)
local allowNone = (not extraOpts) or (extraOpts.AllowNone ~= false)
local o = {
Title = title,
Desc = desc,
Values = values,
Value = cfgMgr.boolMapToArray(cfg[cfgKey], orderedKeys),
Multi = true,
AllowNone = allowNone,
NoAutoSave = extraOpts and extraOpts.NoAutoSave,
Callback = function(selected)
if selected == nil then return end
table.clear(cfg[cfgKey])
for _, item in ipairs(Hub.extractDropdownItems(selected)) do
cfg[cfgKey][item] = true
end
if afterFn then afterFn(cfg[cfgKey]) end
end,
}
return Hub.bindSync(api:Dropdown(o), function() return cfgMgr.boolMapActiveCopy(cfg[cfgKey]) end)
end
function api:CfgInput(cfgKey, title, placeholder, desc, afterFn, extraOpts)
local o = {
Title = title,
Desc = desc,
Value = cfg[cfgKey],
Placeholder = placeholder or "",
NoAutoSave = extraOpts and extraOpts.NoAutoSave,
Callback = function(v)
local s = tostring(v or "")
if extraOpts and extraOpts.NonEmpty and s == "" then return end
cfg[cfgKey] = s
if afterFn then afterFn(s) end
end,
}
return Hub.bindSync(api:Input(o), function() return cfg[cfgKey] end)
end
return api
end
function uiRefs.ensureTabBuilt(idx)
if uiRefs.tabBuilt[idx] then return end
local builder = uiRefs.tabBuilders[idx]
local ftab = uiRefs.tabObjects[idx]
if not builder or not ftab then return end
uiRefs.tabBuilt[idx] = true
local wrapped = wrapContainer(ftab.Container, ftab.ScrollFrame or ftab.ContainerFrame)
local ok, err = pcall(builder, wrapped, ftab)
if not ok then
warn("[J4F Tab Build Error #" .. tostring(idx) .. "]", err)
end
end
function uiRefs.registerTab(idx, title, icon, buildFn, buildImmediately)
local ftab = Window:AddTab({ Title = title, Icon = icon })
uiRefs.tabObjects[idx] = ftab
uiRefs.tabBuilders[idx] = buildFn
local function onActivate()
uiRefs.activeTabIndex = idx
closeDropdownPopup()
uiRefs.ensureTabBuilt(idx)
if uiRefs.refreshActiveTabStatus then
task.defer(uiRefs.refreshActiveTabStatus)
end
end
if ftab.Frame then
trackConn(ftab.Frame.InputBegan:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
onActivate()
end
end))
end
if ftab.ContainerFrame then
trackConn(ftab.ContainerFrame:GetPropertyChangedSignal("Visible"):Connect(function()
if ftab.ContainerFrame.Visible then
onActivate()
end
end))
end
if buildImmediately then
uiRefs.ensureTabBuilt(idx)
end
return ftab
end
end
do
local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
local groundFilterTbl = { nil }
local lastMissingFruitTry = 0
local lastMissingGunTry = 0
local userIdPrefix = tostring(player.UserId):sub(2, 4)
local HEX_CHARS = { "0","1","2","3","4","5","6","7","8","9","a","b","c","d","e","f" }
local hitIdBuf = { "", "", "", "", "" }
local lastEncKey = -1
local lastEncName = ""
local lastEncResult = ""
local singleHitScratch = { nil }
local bodyPartCache = setmetatable({}, { __mode = "k" })
local BODY_PARTS = {
"Head", "UpperTorso", "LowerTorso",
"RightUpperArm", "RightLowerArm", "RightHand",
"LeftUpperArm", "LeftLowerArm", "LeftHand",
"RightUpperLeg", "RightLowerLeg", "RightFoot",
"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
"ModelHitbox", "HumanoidRootPart", "Torso",
}
local auraCachePool = {}
local auraCacheScratch = {}
local auraValidScratch = {}
local auraQueryPool = {}
local auraQueryScratch = {}
local auraOtherPool = {}
local auraOtherScratch = {}
local auraNearPool = {}
local auraPrimaryCursor = 0
local EMPTY_MELEE_LIST = {}
local mobValidNameCache = setmetatable({}, { __mode = "k" })
local function isValidEnemyName(model)
local cached = mobValidNameCache[model]
if cached ~= nil then return cached end
local lower = model.Name:lower()
local ok = not (lower:find("shadow", 1, true) or lower:find("blank", 1, true))
mobValidNameCache[model] = ok
return ok
end
local function generateHitId()
hitIdBuf[1] = HEX_CHARS[math.random(1, 16)]
hitIdBuf[2] = HEX_CHARS[math.random(1, 16)]
hitIdBuf[3] = HEX_CHARS[math.random(1, 16)]
hitIdBuf[4] = HEX_CHARS[math.random(1, 16)]
hitIdBuf[5] = HEX_CHARS[math.random(1, 16)]
return userIdPrefix .. table.concat(hitIdBuf)
end
local function encodeNetName(remoteName)
local serverTime = workspace:GetServerTimeNow()
local key = math.floor(serverTime / 10 % 10) + 1
if key == lastEncKey and remoteName == lastEncName then
return lastEncResult
end
local out = table.create(#remoteName)
for i = 1, #remoteName do
out[i] = string.char(bit32.bxor(string.byte(remoteName, i), key))
end
local res = table.concat(out)
lastEncKey = key
lastEncName = remoteName
lastEncResult = res
return res
end
local function refreshCombatRemotes(force)
if not force and not (cfg.auraEnabled or cfg.clickFastAttackEnabled or cfg.auraFruitEnabled or cfg.autoShootGunEnabled or cfg.smartMasteryEnabled) then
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
Hub.refreshCombatRemotes = refreshCombatRemotes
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
Hub.equipToolByType = equipToolByType
local fruitToolLcrCache = setmetatable({}, { __mode = "k" })
local function getCachedLeftClickRemote(t)
local cached = fruitToolLcrCache[t]
if cached == false then return nil end
if cached and cached.Parent then return cached end
local found = t:FindFirstChild("LeftClickRemote", true)
fruitToolLcrCache[t] = found or false
return found
end
local function findFruitTool(equipIfNeeded)
local c = getChar()
if not c then return nil, nil end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and not t:FindFirstChild("EatRemote") then
local lcr = getCachedLeftClickRemote(t)
if t.ToolTip == "Blox Fruit" or t:GetAttribute("WeaponType") == "Demon Fruit" or lcr ~= nil then
return t, lcr
end
end
end
local bp = player:FindFirstChild("Backpack")
if bp then
local hum = getHum(c)
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and not t:FindFirstChild("EatRemote") then
local lcr = getCachedLeftClickRemote(t)
if t.ToolTip == "Blox Fruit" or t:GetAttribute("WeaponType") == "Demon Fruit" or lcr ~= nil then
if equipIfNeeded and hum and hum.Health > 0 then
hum:EquipTool(t)
local ev = t:FindFirstChild("EquipEvent")
if ev and ev:IsA("RemoteEvent") then
pcall(ev.FireServer, ev, true)
end
end
return t, lcr
end
end
end
end
return nil, nil
end
local function getBodyPart(model)
local cached = bodyPartCache[model]
if cached and cached.Parent == model then return cached end
for i = 1, #BODY_PARTS do
local p = model:FindFirstChild(BODY_PARTS[i])
if p and p:IsA("BasePart") then
bodyPartCache[model] = p
return p
end
end
local fb = model:FindFirstChildWhichIsA("BasePart")
if fb then bodyPartCache[model] = fb end
return fb
end
local function sortAuraEntry(a, b)
return a.dist < b.dist
end
local function pushAuraEntry(outTbl, entryPool, idx, model, part, hum, d)
local entry = entryPool[idx]
if not entry then
entry = {}
entryPool[idx] = entry
end
entry.model = model
entry.part = part
entry.hum = hum
entry.dist = d
outTbl[idx] = entry
end
local function getAuraTargetsInto(maxRange, includeMobs, includePlayers, outTbl, entryPool)
table.clear(outTbl)
local hrp = getHRP()
if not hrp then return outTbl end
local myPos = hrp.Position
local mx, my, mz = myPos.X, myPos.Y, myPos.Z
local maxRangeSq = maxRange * maxRange
local poolIdx = 0
if includeMobs then
local enemies = workspace:FindFirstChild("Enemies")
if enemies then
for _, e in ipairs(enemies:GetChildren()) do
if e:IsA("Model") and isValidEnemyName(e) then
local eHRP = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
local eHum = e:FindFirstChildOfClass("Humanoid")
if eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
local ep = eHRP.Position
local dx, dy, dz = mx - ep.X, my - ep.Y, mz - ep.Z
local dSq = dx * dx + dy * dy + dz * dz
if dSq <= maxRangeSq then
poolIdx += 1
pushAuraEntry(outTbl, entryPool, poolIdx, e, eHRP, eHum, math.sqrt(dSq))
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
local pp = pHRP.Position
local dx, dy, dz = mx - pp.X, my - pp.Y, mz - pp.Z
local dSq = dx * dx + dy * dy + dz * dz
if dSq <= maxRangeSq then
poolIdx += 1
pushAuraEntry(outTbl, entryPool, poolIdx, pChar, pHRP, pHum, math.sqrt(dSq))
end
end
end
end
end
if poolIdx > 1 then
table.sort(outTbl, sortAuraEntry)
end
return outTbl
end
local function getAuraTargets(maxRange, includeMobs, includePlayers)
return getAuraTargetsInto(maxRange, includeMobs, includePlayers, auraQueryScratch, auraQueryPool)
end
Hub.getAuraTargets = getAuraTargets
local cachedGlobalTbl = nil
local function getGlobalTable()
if cachedGlobalTbl ~= nil then return cachedGlobalTbl or nil end
local ok, g = pcall(function()
local gMod = ReplicatedStorage:FindFirstChild("Global")
return gMod and require(gMod) or nil
end)
cachedGlobalTbl = (ok and type(g) == "table" and g) or false
return cachedGlobalTbl or nil
end
local cachedSendHitsFn = nil
local function getSendHitsToServer()
if cachedSendHitsFn ~= nil then return cachedSendHitsFn or nil end
local g = getGlobalTable()
cachedSendHitsFn = (g and type(g.SendHitsToServer) == "function" and g.SendHitsToServer) or false
return cachedSendHitsFn or nil
end
local function getAuraTargetsCached(maxRange, includeMobs, includePlayers)
local now = os.clock()
if runtime.auraTargetCache
and runtime.auraTargetCacheRange == maxRange
and runtime.auraTargetCacheMobs == includeMobs
and runtime.auraTargetCachePlayers == includePlayers
and (now - runtime.auraTargetCacheAt) < 0.02 then
table.clear(auraValidScratch)
local n = 0
local cached = runtime.auraTargetCache
for i = 1, #cached do
local t = cached[i]
if t.model and t.model.Parent and t.part and t.part.Parent and t.hum and t.hum.Parent and t.hum.Health > 0 then
n += 1
auraValidScratch[n] = t
end
end
return auraValidScratch
end
local fresh = getAuraTargetsInto(maxRange, includeMobs, includePlayers, auraCacheScratch, auraCachePool)
runtime.auraTargetCache = fresh
runtime.auraTargetCacheRange = maxRange
runtime.auraTargetCacheMobs = includeMobs
runtime.auraTargetCachePlayers = includePlayers
runtime.auraTargetCacheAt = now
return fresh
end
Hub.getAuraTargetsCached = getAuraTargetsCached
local function fireCombatControllerHit(targets, weaponTool)
local total = #targets
if total == 0 then return false end
if not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent) then
refreshCombatRemotes(true)
end
local hrp = getHRP()
local isBuddha = (hrp ~= nil and hrp:FindFirstChild("Buddha") ~= nil)
local nearCap = isBuddha and 125 or 75
table.clear(auraNearPool)
local poolCount = 0
for i = 1, total do
local t = targets[i]
if t.dist <= nearCap then
poolCount += 1
auraNearPool[poolCount] = t
if poolCount >= 12 then break end
end
end
if poolCount == 0 then
local fallbackCap = math.min(total, 10)
for i = 1, fallbackCap do
poolCount += 1
auraNearPool[poolCount] = targets[i]
end
end
if poolCount > 1 then
auraPrimaryCursor = (auraPrimaryCursor % poolCount) + 1
else
auraPrimaryCursor = 1
end
local primaryIdx = auraPrimaryCursor
local primaryTarget = auraNearPool[primaryIdx]
local firstPart = primaryTarget and (getBodyPart(primaryTarget.model) or primaryTarget.part) or nil
table.clear(auraOtherScratch)
local otherCount = 0
for i = 1, poolCount do
if i ~= primaryIdx then
local t = auraNearPool[i]
local part = getBodyPart(t.model) or t.part
if part then
if not firstPart then
firstPart = part
else
otherCount += 1
local pair = auraOtherPool[otherCount]
if not pair then
pair = { nil, nil }
auraOtherPool[otherCount] = pair
end
pair[1] = t.model
pair[2] = part
auraOtherScratch[otherCount] = pair
if otherCount >= 10 then break end
end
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
pcall(runtime.proxyRemote.FireServer, runtime.proxyRemote, atkN, arg2, attackDur, runtime.auraComboIndex)
elseif runtime.attackRemoteDirect then
pcall(runtime.attackRemoteDirect.FireServer, runtime.attackRemoteDirect, attackDur, runtime.auraComboIndex)
end
local sent = false
if sendHits then
sent = pcall(sendHits, firstPart, auraOtherScratch)
end
if not sent and runtime.hitRemoteDirect then
local hitToken = generateHitId()
pcall(runtime.hitRemoteDirect.FireServer, runtime.hitRemoteDirect, firstPart, auraOtherScratch, nil, hitToken)
end
if not isBuddha and poolCount > 1 then
auraPrimaryCursor = (auraPrimaryCursor % poolCount) + 1
local secondTarget = auraNearPool[auraPrimaryCursor]
local secondPart = secondTarget and (getBodyPart(secondTarget.model) or secondTarget.part) or nil
if secondPart and secondPart ~= firstPart then
local sent2 = false
if sendHits then
sent2 = pcall(sendHits, secondPart, EMPTY_MELEE_LIST)
end
if not sent2 and runtime.hitRemoteDirect then
local hitToken2 = generateHitId()
pcall(runtime.hitRemoteDirect.FireServer, runtime.hitRemoteDirect, secondPart, EMPTY_MELEE_LIST, nil, hitToken2)
end
end
end
return true
end
local EMPTY_HIT_LIST = {}
local function sendSingleHit(hitPart, attackDur)
if not (hitPart and hitPart.Parent) then return false end
if not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent) then
refreshCombatRemotes(true)
end
local dur = attackDur or 0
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
pcall(runtime.proxyRemote.FireServer, runtime.proxyRemote, atkN, arg2, dur, runtime.auraComboIndex)
elseif runtime.attackRemoteDirect then
pcall(runtime.attackRemoteDirect.FireServer, runtime.attackRemoteDirect, dur, runtime.auraComboIndex)
end
local sent = false
if sendHits then
sent = pcall(sendHits, hitPart, EMPTY_HIT_LIST)
end
if not sent and runtime.hitRemoteDirect then
local hitToken = generateHitId()
pcall(runtime.hitRemoteDirect.FireServer, runtime.hitRemoteDirect, hitPart, EMPTY_HIT_LIST, nil, hitToken)
sent = true
end
return sent
end
Hub.sendSingleHit = sendSingleHit
local function performMeleeAura(forceRun)
if not forceRun then
if not cfg.auraEnabled then return end
if cfg.smartMasteryEnabled and runtime.masteryFinishActive
and (cfg.masteryFinishWeapon == "Gun" or cfg.masteryFinishWeapon == "Blox Fruit") then
return
end
end
local now = os.clock()
local minInterval = math.max(tonumber(cfg.auraDelay) or 0.1, 0.05)
if (now - runtime.lastHitTime) < minInterval then return end
runtime.lastHitTime = now
local targets = getAuraTargetsCached(math.min(cfg.auraRadius or 500, 500), cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #targets == 0 then return end
fireCombatControllerHit(targets, nil)
end
Hub.performMeleeAura = performMeleeAura
local function computeFruitAimDirFrom(originPos, targetPos, fallbackLook)
local offset = targetPos - originPos
local rawMode = cfg.fruitAimMode
local mode = (type(rawMode) == "string") and rawMode or "Auto"
local use3D = (mode:find("3D Aim", 1, true) ~= nil) or (mode:find("Auto", 1, true) ~= nil and math.abs(offset.Y) > 6)
local aimVec = use3D and offset or (offset * Vector3.new(1, 0, 1))
if aimVec.Magnitude > 0.01 then
return aimVec.Unit
end
return fallbackLook
end
local function computeFruitAimDir(hrp, targetPos)
return computeFruitAimDirFrom(hrp.Position, targetPos, hrp.CFrame.LookVector)
end
local fruitPoolScratch = {}
local fruitDistinctScratch = {}
local fruitDistinctPool = {}
local fruitClusterRef = {}
local fruitClusterX = {}
local fruitClusterY = {}
local fruitClusterZ = {}
local function pickFruitTargetAndDir(hrp, targets)
table.clear(fruitPoolScratch)
local poolCount = 0
for i = 1, #targets do
local t = targets[i]
if t.dist <= 75 then
poolCount += 1
fruitPoolScratch[poolCount] = t
end
end
local pool = (poolCount > 0) and fruitPoolScratch or targets
local poolLen = #pool
if cfg.fruitClusterMode and poolLen >= 2 then
local n = math.min(poolLen, 12)
local vCount = 0
for i = 1, n do
local t = pool[i]
local p = t and t.part
if p and p.Parent then
local pos = p.Position
vCount += 1
fruitClusterRef[vCount] = t
fruitClusterX[vCount] = pos.X
fruitClusterY[vCount] = pos.Y
fruitClusterZ[vCount] = pos.Z
end
end
if vCount >= 2 then
local myPos = hrp.Position
local lookVec = hrp.CFrame.LookVector
local CLUSTER_LINK_SQ = 900
local anchorIdx = 1
local bestScore = -1e9
for i = 1, vCount do
local tI = fruitClusterRef[i]
local ix, iy, iz = fruitClusterX[i], fruitClusterY[i], fruitClusterZ[i]
local neighbors = 0
for j = 1, vCount do
if j ~= i then
local dx = fruitClusterX[j] - ix
local dy = fruitClusterY[j] - iy
local dz = fruitClusterZ[j] - iz
if (dx * dx + dy * dy + dz * dz) <= CLUSTER_LINK_SQ then
neighbors += 1
end
end
end
local score = neighbors + ((tI.model == runtime.fruitClusterAnchor) and 0.5 or 0) - (tI.dist * 0.005)
if score > bestScore then
bestScore = score
anchorIdx = i
end
end
local anchor = fruitClusterRef[anchorIdx]
local ancX, ancY, ancZ = fruitClusterX[anchorIdx], fruitClusterY[anchorIdx], fruitClusterZ[anchorIdx]
runtime.fruitClusterAnchor = anchor.model
local ax = ancX - myPos.X
local az = ancZ - myPos.Z
local aLen = math.sqrt(ax * ax + az * az)
local adx, adz
if aLen > 0.01 then
adx, adz = ax / aLen, az / aLen
else
local lx, lz = lookVec.X, lookVec.Z
local lLen = math.sqrt(lx * lx + lz * lz)
if lLen > 0.01 then
adx, adz = lx / lLen, lz / lLen
else
adx, adz = 0, -1
end
end
local cx, cy, cz, coneCount = 0, 0, 0, 0
for i = 1, vCount do
local px, py, pz = fruitClusterX[i], fruitClusterY[i], fruitClusterZ[i]
local include = (i == anchorIdx)
if not include then
local dx, dy, dz = px - ancX, py - ancY, pz - ancZ
if (dx * dx + dy * dy + dz * dz) <= CLUSTER_LINK_SQ then
local ox, oz = px - myPos.X, pz - myPos.Z
local oLen = math.sqrt(ox * ox + oz * oz)
if oLen > 0.01 and ((ox * adx + oz * adz) / oLen) >= 0.35 then
include = true
end
end
end
if include then
cx += px
cy += py
cz += pz
coneCount += 1
end
end
if coneCount >= 2 then
table.clear(fruitClusterRef)
local centroid = Vector3.new(cx / coneCount, cy / coneCount, cz / coneCount)
return anchor, computeFruitAimDir(hrp, centroid), centroid
end
local first = fruitClusterRef[1]
if first == pool[1] and first.dist <= 8 then
local fx, fy, fz = fruitClusterX[1], fruitClusterY[1], fruitClusterZ[1]
local bestJ = nil
local bestOtherDistSq = 2025
for j = 2, vCount do
local dx = fruitClusterX[j] - fx
local dy = fruitClusterY[j] - fy
local dz = fruitClusterZ[j] - fz
local dSq = dx * dx + dy * dy + dz * dz
if dSq <= bestOtherDistSq then
bestOtherDistSq = dSq
bestJ = j
end
end
if bestJ then
local fPos = Vector3.new(fx, fy, fz)
local otherPos = Vector3.new(fruitClusterX[bestJ], fruitClusterY[bestJ], fruitClusterZ[bestJ])
table.clear(fruitClusterRef)
return first, computeFruitAimDirFrom(fPos, otherPos, lookVec), otherPos
end
end
local anchorPos = Vector3.new(ancX, ancY, ancZ)
table.clear(fruitClusterRef)
return anchor, computeFruitAimDir(hrp, anchorPos), anchorPos
else
table.clear(fruitClusterRef)
runtime.fruitClusterAnchor = nil
end
else
if poolLen < 2 then
runtime.fruitClusterAnchor = nil
end
end
local pickedTarget = pool[1]
local pickedDir = nil
local pickedPos = nil
if cfg.fruitSweep360 and poolLen > 1 then
table.clear(fruitDistinctScratch)
local dCount = 0
for i = 1, poolLen do
local t = pool[i]
if t.part and t.part.Parent then
local pos = t.part.Position
local dir = computeFruitAimDir(hrp, pos)
local dup = false
for j = 1, dCount do
if dir:Dot(fruitDistinctScratch[j].dir) > 0.85 then dup = true break end
end
if not dup then
dCount += 1
local entry = fruitDistinctPool[dCount]
if not entry then
entry = {}
fruitDistinctPool[dCount] = entry
end
entry.target = t
entry.dir = dir
entry.pos = pos
fruitDistinctScratch[dCount] = entry
if dCount >= 8 then break end
end
end
end
if dCount > 0 then
runtime.fruitSweepCursor = ((runtime.fruitSweepCursor or 0) % dCount) + 1
local entry = fruitDistinctScratch[runtime.fruitSweepCursor]
pickedTarget = entry.target
pickedDir = entry.dir
pickedPos = entry.pos
end
elseif pickedTarget and pickedTarget.part and pickedTarget.part.Parent then
pickedPos = pickedTarget.part.Position
pickedDir = computeFruitAimDir(hrp, pickedPos)
end
return pickedTarget, pickedDir, pickedPos
end
local function clearPoolEntries(pool)
for i = 1, #pool do
local e = pool[i]
if e then
e.model = nil
e.part = nil
e.hum = nil
end
end
end
local function pruneCombatPools()
clearPoolEntries(auraCachePool)
clearPoolEntries(auraQueryPool)
for i = 1, #auraOtherPool do
local p = auraOtherPool[i]
if p then p[1] = nil; p[2] = nil end
end
table.clear(auraOtherScratch)
table.clear(auraNearPool)
table.clear(auraCacheScratch)
table.clear(auraValidScratch)
table.clear(auraQueryScratch)
runtime.auraTargetCache = nil
table.clear(fruitPoolScratch)
table.clear(fruitDistinctScratch)
table.clear(fruitClusterRef)
for i = 1, #fruitDistinctPool do
local e = fruitDistinctPool[i]
if e then e.target = nil; e.dir = nil; e.pos = nil end
end
end
Hub.pruneCombatPools = pruneCombatPools
local fruitCasBind = nil
local fruitCasActiveInput = nil
local fruitCasInFlight = false
local fruitCasInFlightSince = 0
local fruitCasLastTool = nil
local fruitCasEquippedAt = 0
local fruitCasSeq = 0
local fruitCasChar = nil
local fruitCasBusyVal = nil
local fruitCasStunVal = nil
local fruitCasHoldTool = nil
local fruitCasHoldVal = nil
local fruitCasInput = {
KeyCode = Enum.KeyCode.G,
UserInputState = Enum.UserInputState.End,
UserInputType = Enum.UserInputType.Keyboard,
Position = Vector3.zero,
Changed = nil,
}
local function releaseFruitCasState(destroyBind)
fruitCasSeq += 1
if fruitCasActiveInput and fruitCasActiveInput.UserInputState ~= Enum.UserInputState.End then
fruitCasActiveInput.UserInputState = Enum.UserInputState.End
if fruitCasBind then
pcall(function() fruitCasBind:Fire("UserInputState") end)
end
end
fruitCasActiveInput = nil
fruitCasInFlight = false
fruitCasInFlightSince = 0
fruitCasLastTool = nil
fruitCasChar = nil
fruitCasBusyVal = nil
fruitCasStunVal = nil
fruitCasHoldTool = nil
fruitCasHoldVal = nil
if destroyBind then
fruitCasInput.Changed = nil
if fruitCasBind then
pcall(function() fruitCasBind:Destroy() end)
fruitCasBind = nil
end
end
end
local function aimFruitCasTarget(part, pos, holdSec)
if Hub.ensureSilentAimHook then Hub.ensureSilentAimHook() end
local sk = _G.J4F_SKILL_FARM_SILENT
if not sk then return end
runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
local myTok = runtime.skillSilentToken
sk.active = true
sk.pos = pos
sk.part = part
task.delay(holdSec or 0.18, function()
if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
_G.J4F_SKILL_FARM_SILENT.active = false
_G.J4F_SKILL_FARM_SILENT.pos = nil
_G.J4F_SKILL_FARM_SILENT.part = nil
end
end)
end
local function performFruitAuraBody(forceRun, now)
local c = getChar()
local hrp = getHRP(c)
local hum = getHum(c)
if not c or not hrp or not hum or hum.Health <= 0 then
runtime.fruitClusterAnchor = nil
if _G.J4F_DEBUG then runtime.lastFruitDebug = "no_char" end
return
end
local targets = getAuraTargetsCached(math.min(cfg.auraFruitRadius or 150, 150), cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #targets == 0 then
runtime.fruitClusterAnchor = nil
if _G.J4F_DEBUG then runtime.lastFruitDebug = "no_target" end
return
end
if not forceRun and (now - lastMissingFruitTry) < 0.6 then
return
end
local tool, leftClickRemote = findFruitTool(forceRun or cfg.autoEquipFruit)
if not tool then
lastMissingFruitTry = now
runtime.fruitClusterAnchor = nil
if _G.J4F_DEBUG then runtime.lastFruitDebug = "no_fruit_tool" end
return
end
lastMissingFruitTry = 0
runtime.lastFruitAttack = now
local skillIdx = math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)
if leftClickRemote and leftClickRemote:IsA("RemoteEvent") then
local onGround
if state.tweenVelocity ~= nil then
onGround = true
else
if groundFilterTbl[1] ~= c then
groundFilterTbl[1] = c
groundRayParams.FilterDescendantsInstances = groundFilterTbl
end
local rayDist = hum.HipHeight + hrp.Size.Y * 0.5 + 4
onGround = workspace:Raycast(hrp.Position, Vector3.new(0, -rayDist, 0), groundRayParams) ~= nil
end
local pickedTarget, pickedDir = pickFruitTargetAndDir(hrp, targets)
if pickedDir then
leftClickRemote:FireServer(pickedDir, skillIdx, onGround)
end
runtime.fruitFires = (runtime.fruitFires or 0) + 1
if _G.J4F_DEBUG then
runtime.lastFruitDebug = string.format("fired_lcr(s%d):%s->%s", skillIdx, tostring(tool.Name), tostring(pickedTarget and pickedTarget.model.Name or "?"))
end
elseif tool:GetAttribute("MovesetV2") == true then
if tool.Parent ~= c then
if forceRun or cfg.autoEquipFruit then
pcall(hum.EquipTool, hum, tool)
fruitCasLastTool = tool
fruitCasEquippedAt = now
if _G.J4F_DEBUG then runtime.lastFruitDebug = "equipping_v2:" .. tostring(tool.Name) end
else
if _G.J4F_DEBUG then runtime.lastFruitDebug = "need_equip_v2:" .. tostring(tool.Name) end
end
return
end
if fruitCasLastTool ~= tool then
fruitCasLastTool = tool
fruitCasEquippedAt = now
end
if (now - fruitCasEquippedAt) < 0.12 then return end
local gMod = getGlobalTable()
local casFn = gMod and type(gMod.casFunc) == "function" and gMod.casFunc or nil
if not casFn then
if _G.J4F_DEBUG then runtime.lastFruitDebug = "no_casfunc:" .. tostring(tool.Name) end
return
end
if fruitCasInFlight then
if (now - fruitCasInFlightSince) > 2.5 then
fruitCasInFlight = false
else
return
end
end
if gMod.busy and gMod.busy ~= false then return end
if fruitCasChar ~= c then
fruitCasChar = c
fruitCasBusyVal = c:FindFirstChild("Busy")
fruitCasStunVal = c:FindFirstChild("Stun")
end
if not (fruitCasBusyVal and fruitCasBusyVal.Parent == c) then
fruitCasBusyVal = c:FindFirstChild("Busy")
end
if fruitCasBusyVal and fruitCasBusyVal.Value == true then return end
if not (fruitCasStunVal and fruitCasStunVal.Parent == c) then
fruitCasStunVal = c:FindFirstChild("Stun")
end
if fruitCasStunVal and tonumber(fruitCasStunVal.Value) and fruitCasStunVal.Value > 0 then return end
if fruitCasHoldTool ~= tool or not (fruitCasHoldVal and fruitCasHoldVal.Parent == tool) then
fruitCasHoldTool = tool
fruitCasHoldVal = tool:FindFirstChild("Holding")
end
if fruitCasHoldVal and fruitCasHoldVal.Value == true then return end
local cdEnd = c:GetAttribute("TAPBloxFruitCooldownClientEnd")
if type(cdEnd) == "number" and (cdEnd - tick()) > 0.02 then return end
local pickedTarget, _, pickedPos = pickFruitTargetAndDir(hrp, targets)
if not (pickedTarget and pickedTarget.part and pickedTarget.part.Parent) then return end
local aimPos = pickedPos or pickedTarget.part.Position
aimFruitCasTarget(pickedTarget.part, aimPos, 0.18)
if not fruitCasBind then
fruitCasBind = Instance.new("BindableEvent")
end
local bindRef = fruitCasBind
fruitCasSeq += 1
local mySeq = fruitCasSeq
fruitCasInput.Changed = bindRef.Event
fruitCasInput.UserInputState = Enum.UserInputState.Begin
fruitCasActiveInput = fruitCasInput
fruitCasInFlight = true
fruitCasInFlightSince = now
runtime.fruitFires = (runtime.fruitFires or 0) + 1
if _G.J4F_DEBUG then
runtime.lastFruitDebug = string.format("fired_cas:%s->%s", tostring(tool.Name), tostring(pickedTarget.model.Name))
end
task.delay(0.05, function()
if fruitCasSeq == mySeq and fruitCasInput.UserInputState ~= Enum.UserInputState.End then
fruitCasInput.UserInputState = Enum.UserInputState.End
if bindRef == fruitCasBind then
pcall(function() bindRef:Fire("UserInputState") end)
end
end
if fruitCasSeq == mySeq and fruitCasActiveInput == fruitCasInput then
fruitCasActiveInput = nil
end
end)
task.spawn(function()
local okCas, errCas = pcall(casFn, "DevilFruit", Enum.UserInputState.Begin, fruitCasInput, Enum.KeyCode.G)
fruitCasInFlight = false
if not okCas and _G.J4F_DEBUG then
runtime.lastFruitDebug = "cas_err:" .. tostring(errCas)
end
end)
else
fireCombatControllerHit(targets, tool)
runtime.fruitFires = (runtime.fruitFires or 0) + 1
if _G.J4F_DEBUG then
runtime.lastFruitDebug = "fired_cc:" .. tostring(tool.Name) .. "->" .. tostring(targets[1].model.Name)
end
end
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
local ok, err = pcall(performFruitAuraBody, forceRun, now)
if not ok then
table.clear(fruitClusterRef)
if _G.J4F_DEBUG then runtime.lastFruitDebug = "err:" .. tostring(err) end
end
end
Hub.performFruitAura = performFruitAura
local gunFarmSilent = _G.J4F_GUN_FARM_SILENT or {}
gunFarmSilent.active = false
gunFarmSilent.style2 = false
gunFarmSilent.part = nil
gunFarmSilent.rig = nil
gunFarmSilent.pos = nil
_G.J4F_GUN_FARM_SILENT = gunFarmSilent
local function clearGunFarmSilent()
runtime.gunFarmSilentToken = (runtime.gunFarmSilentToken or 0) + 1
local gf = _G.J4F_GUN_FARM_SILENT
if gf then
gf.active = false
gf.style2 = false
gf.part = nil
gf.rig = nil
gf.pos = nil
end
end
local pvpGunLock = _G.J4F_PVP_GUN_LOCK or {}
pvpGunLock.active = false
pvpGunLock.style2 = false
pvpGunLock.part = nil
pvpGunLock.rig = nil
pvpGunLock.pos = nil
_G.J4F_PVP_GUN_LOCK = pvpGunLock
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
local function computeStyle2AimPos(originPos, targetPart, range)
local c = getChar()
local gunTool = nil
if c then
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and (t.ToolTip == "Gun" or t:GetAttribute("WeaponType") == "Gun") then
gunTool = t
break
end
end
end
local gName = gunTool and gunTool.Name or ""
local isProj = (range == nil)
or gName:find("Skull Guitar", 1, true) ~= nil
or gName:find("Soul Guitar", 1, true) ~= nil
or gName:find("Bazooka", 1, true) ~= nil
or gName:find("Cannon", 1, true) ~= nil
if isProj and typeof(originPos) == "Vector3" then
local vel = targetPart.AssemblyLinearVelocity
if vel.Magnitude > 300 then vel = vel.Unit * 300 end
local dist = (targetPart.Position - originPos).Magnitude
local spd = (gName:find("Cannon", 1, true) and 170)
or (gName:find("Bazooka", 1, true) and 225)
or 350
return targetPart.Position + vel * math.clamp(dist / spd, 0.02, 0.42)
end
return targetPart.Position
end
cu.GetTargetPosition = function(self, originPos, aimPos, range, ...)
local gunFarm = _G.J4F_GUN_FARM_SILENT
local gl = _G.J4F_PVP_GUN_LOCK
if gunFarm and gunFarm.active then
if gunFarm.style2 and gunFarm.part and gunFarm.part.Parent then
aimPos = computeStyle2AimPos(originPos, gunFarm.part, range)
elseif gunFarm.pos then
aimPos = gunFarm.pos
end
elseif gl and gl.active and gl.style2 and gl.part and gl.part.Parent then
aimPos = computeStyle2AimPos(originPos, gl.part, range)
else
local st = _G.J4F_SILENT_STATE
if st and st.active and st.pos then
aimPos = st.pos
end
end
return origGetTargetPos(self, originPos, aimPos, range, ...)
end
if type(cu.CreateShootAngles) == "function" then
if not _G.J4F_ORIG_CREATE_SHOOT_ANGLES then
_G.J4F_ORIG_CREATE_SHOOT_ANGLES = cu.CreateShootAngles
end
local origCreateShootAngles = _G.J4F_ORIG_CREATE_SHOOT_ANGLES
cu.CreateShootAngles = function(self, opts, ...)
local gunFarm = _G.J4F_GUN_FARM_SILENT
local gl = _G.J4F_PVP_GUN_LOCK
local farmStyle2 = (gunFarm and gunFarm.active and gunFarm.style2 and gunFarm.part and gunFarm.part.Parent)
local pvpStyle2 = (gl and gl.active and gl.style2 and gl.part and gl.part.Parent)
if farmStyle2 or pvpStyle2 then
local count = math.max(1, tonumber(type(opts) == "table" and opts.BulletSpreadCount) or 1)
local out = table.create(count)
for i = 1, count do
out[i] = { Angle = CFrame.identity }
end
return out
end
return origCreateShootAngles(self, opts, ...)
end
end
_G.J4F_GUN_SILENT_HOOKED = true
state.gunTargetHooked = true
end
local cachedEffectMod = nil
local function invokeGunEffectPlay(effObj, a1)
effObj:play(a1)
end
local function playGunM1Effect(a1)
if cachedEffectMod == nil then
local okE, eff = pcall(require, ReplicatedStorage.Effect)
cachedEffectMod = (okE and eff) or false
end
if cachedEffectMod and type(cachedEffectMod.new) == "function" then
local okNew, effObj = pcall(cachedEffectMod.new, "Gun_M1.RequestM1")
if okNew and effObj then
pcall(invokeGunEffectPlay, effObj, a1)
end
end
end
local function getStyle2Target(a1, a2)
if type(a1) ~= "table" or a1.AttackerIsMob then return nil, nil end
local gunFarm = _G.J4F_GUN_FARM_SILENT
local src = (gunFarm and gunFarm.active and gunFarm.style2 and gunFarm.part and gunFarm.part.Parent)
and gunFarm
or _G.J4F_PVP_GUN_LOCK
if not (src and src.active and src.style2 and src.part and src.part.Parent) then return nil, nil end
local targetPart = src.part
local targetRig = src.rig or targetPart.Parent
local hum = targetRig and targetRig:FindFirstChildOfClass("Humanoid")
if not (targetRig and not targetRig:FindFirstChildOfClass("ForceField") and hum and hum.Health > 0) then
return nil, nil
end
local maxRange = ((type(a2) == "table" and tonumber(a2.Range)) or 500) + 15
if typeof(a1.origin) == "Vector3" and (a1.origin - targetPart.Position).Magnitude > maxRange then
return nil, nil
end
return targetPart, targetRig
end
local netMod = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local Net = netMod and require(netMod) or nil
local shootGunEv = Net and Net:RemoteEvent("ShootGunEvent") or nil
if shootGunEv then
_G.J4F_GUN_SHOOT_DISPATCH = {
single = function(a1, a2)
local targetPart, targetRig = getStyle2Target(a1, a2)
if targetPart and targetRig then
a1.TargetPosition = targetPart.Position
a1.HitLimb = targetPart
singleHitScratch[1] = targetPart
shootGunEv:FireServer(targetPart.Position, singleHitScratch)
singleHitScratch[1] = nil
if okCU and cu and type(cu.ApplyDamageHighlight) == "function" then
pcall(cu.ApplyDamageHighlight, cu, targetRig, a1.AttackerCharacter or player.Character, (type(a2) == "table" and a2.Name) or "Gun", "Gun")
end
task.spawn(playGunM1Effect, a1)
return true
end
return false
end,
shotgun = function(a1, a2)
local targetPart, targetRig = getStyle2Target(a1, a2)
if targetPart and targetRig then
a1.TargetPosition = targetPart.Position
local pellets = (type(a1.Angles) == "table" and #a1.Angles > 0 and #a1.Angles)
or (type(a2) == "table" and tonumber(a2.BulletSpreadCount))
or 7
local items = table.create(pellets)
for i = 1, pellets do
items[i] = targetPart
end
shootGunEv:FireServer(targetPart.Position, items, a1.Seed)
if okCU and cu and type(cu.ApplyDamageHighlight) == "function" then
pcall(cu.ApplyDamageHighlight, cu, targetRig, a1.AttackerCharacter or player.Character, (type(a2) == "table" and a2.Name) or "Gun", "Gun")
end
task.spawn(playGunM1Effect, a1)
return true
end
return false
end,
}
end
if not _G.J4F_GUN_SHOOTTYPES_HOOKED and type(hookfunction) == "function" then
pcall(function()
local shootTypes = ReplicatedStorage:FindFirstChild("Modules")
and ReplicatedStorage.Modules:FindFirstChild("CombatUtil")
and ReplicatedStorage.Modules.CombatUtil:FindFirstChild("ShootTypes")
if not shootTypes then return end
local wrapFn = (type(newcclosure) == "function") and newcclosure or function(f) return f end
local singleMod = shootTypes:FindFirstChild("HitscanSingleShot")
if singleMod then
local singleFn = require(singleMod)
if type(singleFn) == "function" then
local oldSingle
oldSingle = hookfunction(singleFn, wrapFn(function(a1, a2)
local disp = _G.J4F_GUN_SHOOT_DISPATCH
if disp and disp.single and disp.single(a1, a2) then return end
return oldSingle(a1, a2)
end))
end
end
local shotgunMod = shootTypes:FindFirstChild("HitscanShotgun")
if shotgunMod then
local shotgunFn = require(shotgunMod)
if type(shotgunFn) == "function" then
local oldShotgun
oldShotgun = hookfunction(shotgunFn, wrapFn(function(a1, a2)
local disp = _G.J4F_GUN_SHOOT_DISPATCH
if disp and disp.shotgun and disp.shotgun(a1, a2) then return end
return oldShotgun(a1, a2)
end))
end
end
_G.J4F_GUN_SHOOTTYPES_HOOKED = true
end)
end
end
Hub.ensureGunTargetHook = ensureGunTargetHook
function Hub.cleanupCombatHooks()
releaseFruitCasState(true)
if runtime.zeroSwapDelayConn then
pcall(function() runtime.zeroSwapDelayConn:Disconnect() end)
runtime.zeroSwapDelayConn = nil
end
_G.J4F_GUN_SHOOT_DISPATCH = nil
local okCU, cu = pcall(function()
local mod = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("CombatUtil")
return mod and require(mod) or nil
end)
if okCU and type(cu) == "table" then
if _G.J4F_ORIG_GET_TARGET_POS then
cu.GetTargetPosition = _G.J4F_ORIG_GET_TARGET_POS
end
if _G.J4F_ORIG_CREATE_SHOOT_ANGLES then
cu.CreateShootAngles = _G.J4F_ORIG_CREATE_SHOOT_ANGLES
end
end
state.gunTargetHooked = false
end
local function findNearestGunMob(myPos, maxRange)
local enemies = workspace:FindFirstChild("Enemies")
if not enemies then return nil, nil end
local bestMob, bestHRP, bestDist = nil, nil, maxRange
for _, e in ipairs(enemies:GetChildren()) do
if e:IsA("Model") and isValidEnemyName(e) then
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
clearGunFarmSilent()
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
clearGunFarmSilent()
return
end
local gunTool = getEquippedGun(c)
if not gunTool then
if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
clearGunFarmSilent()
if (forceRun or cfg.autoEquipGun) and (forceRun or (now - lastMissingGunTry) >= 0.6) then
local equipped = equipToolByType("Gun")
lastMissingGunTry = equipped and 0 or now
end
return
end
lastMissingGunTry = 0
local mob, mobHRP = findNearestGunMob(hrp.Position, cfg.autoShootGunRange or 300)
if not mob or not mobHRP then
if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
clearGunFarmSilent()
return
end
local isStyle2 = tostring(cfg.autoShootGunStyle or ""):find("Style 2", 1, true) ~= nil
local mobVel = mobHRP.AssemblyLinearVelocity
local aimPos = mobHRP.Position + Vector3.new(mobVel.X, math.clamp(mobVel.Y, -40, 40), mobVel.Z) * 0.08
local gf = _G.J4F_GUN_FARM_SILENT
if gunTool:GetAttribute("IsAutoShooting") then
if isStyle2 then ensureGunTargetHook() end
runtime.gunFarmSilentToken = (runtime.gunFarmSilentToken or 0) + 1
gf.active = true
gf.style2 = isStyle2
gf.part = mobHRP
gf.rig = mob
gf.pos = aimPos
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
runtime.gunFarmSilentToken = (runtime.gunFarmSilentToken or 0) + 1
local myTok = runtime.gunFarmSilentToken
gf.active = true
gf.style2 = isStyle2
gf.part = mobHRP
gf.rig = mob
gf.pos = aimPos
pcall(function()
cc:Attack(gunTool, fakeInput)
end)
if not gunTool:GetAttribute("IsAutoShooting") then
if isStyle2 then
task.delay(0.18, function()
if runtime.gunFarmSilentToken == myTok then
clearGunFarmSilent()
end
end)
else
clearGunFarmSilent()
end
runtime.gunGatlingStop = nil
end
end
Hub.performAutoShootGun = performAutoShootGun
local function isHoldingMeleeOrSword(c)
if not c then return nil end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and (t.ToolTip == "Melee" or t.ToolTip == "Sword") then
return t
end
end
return nil
end
local function triggerManualClickFastAttack()
if not cfg.clickFastAttackEnabled or not state.alive then return end
if UserInputService:GetFocusedTextBox() ~= nil then return end
local c = getChar()
local hum = getHum(c)
if not c or not hum or hum.Health <= 0 then return end
if not isHoldingMeleeOrSword(c) then return end
local now = os.clock()
if (now - (runtime.lastClickFastAt or 0)) < 0.04 then return end
runtime.lastClickFastAt = now
local range = math.min(tonumber(cfg.clickFastAttackRange) or 80, 500)
local targets = getAuraTargets(range, cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #targets == 0 then return end
fireCombatControllerHit(targets, nil)
local burst = math.clamp(math.floor(tonumber(cfg.clickFastAttackBurst) or 2), 1, 3)
for i = 1, burst - 1 do
task.delay(0.045 * i, function()
if not state.alive or not cfg.clickFastAttackEnabled then return end
local cc = getChar()
local ch = getHum(cc)
if not cc or not ch or ch.Health <= 0 or not isHoldingMeleeOrSword(cc) then return end
local subTargets = getAuraTargets(range, cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #subTargets > 0 then fireCombatControllerHit(subTargets, nil) end
end)
end
end
local function multToTapCd(mult)
local m = math.max(tonumber(mult) or 1, 1)
if m <= 1 then return 0 end
if m >= 20 then return 0.95 end
return math.clamp(1 - (1 / m), 0, 0.95)
end
local function applyFastM1()
if state.applyingCharAttr then return end
local c = getChar()
if not c then return end
local meleeCd = cfg.fastM1Enabled and multToTapCd(cfg.fastMeleeMultiplier) or 0
local swordCd = cfg.fastM1Enabled and multToTapCd(cfg.fastSwordMultiplier) or 0
if cfg.clickFastAttackEnabled then
local clickCd = multToTapCd(3)
meleeCd = math.max(meleeCd, clickCd)
swordCd = math.max(swordCd, clickCd)
end
local fruitCd = cfg.fastM1Enabled and multToTapCd(cfg.fastFruitMultiplier) or (cfg.auraFruitEnabled and 0.95 or 0)
local gunCd = cfg.fastM1Enabled and multToTapCd(cfg.fastGunMultiplier) or 0
state.applyingCharAttr = true
if c:GetAttribute("AttackSpeedMultiplier") ~= 1 then
c:SetAttribute("AttackSpeedMultiplier", 1)
end
if c:GetAttribute("MeleeTAPCooldown") ~= meleeCd then
c:SetAttribute("MeleeTAPCooldown", meleeCd)
end
if c:GetAttribute("SwordTAPCooldown") ~= swordCd then
c:SetAttribute("SwordTAPCooldown", swordCd)
end
if c:GetAttribute("FruitTAPCooldown") ~= fruitCd then
c:SetAttribute("FruitTAPCooldown", fruitCd)
end
if c:GetAttribute("GunTAPCooldown") ~= gunCd then
c:SetAttribute("GunTAPCooldown", gunCd)
end
if cfg.unbreakableSkillEnabled then
if c:GetAttribute("UnbreakableAll") ~= true then
c:SetAttribute("UnbreakableAll", true)
end
state.unbreakableModified = true
elseif state.unbreakableModified then
if c:GetAttribute("UnbreakableAll") ~= nil then
c:SetAttribute("UnbreakableAll", nil)
end
state.unbreakableModified = false
end
if cfg.quickGunReloadEnabled then
local qr = math.clamp(1 - (tonumber(cfg.quickGunReloadPct) or 50) / 100, 0.1, 0.95)
if c:GetAttribute("RelicQuickReload") ~= qr then
c:SetAttribute("RelicQuickReload", qr)
end
state.quickReloadModified = true
elseif state.quickReloadModified then
if c:GetAttribute("RelicQuickReload") ~= nil then
c:SetAttribute("RelicQuickReload", nil)
end
state.quickReloadModified = false
end
state.applyingCharAttr = false
end
Hub.applyFastM1 = applyFastM1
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
if runtime.auraConnection then pcall(function() runtime.auraConnection:Disconnect() end); runtime.auraConnection = nil end
if runtime.auraRenderConnection then pcall(function() runtime.auraRenderConnection:Disconnect() end); runtime.auraRenderConnection = nil end
if runtime.auraSteppedConnection then pcall(function() runtime.auraSteppedConnection:Disconnect() end); runtime.auraSteppedConnection = nil end
if cfg.auraEnabled then
runtime.auraConnection = RunService.Heartbeat:Connect(function() performMeleeAura(false) end)
end
if cfg.auraFruitEnabled and not runtime.fruitConnection then
runtime.fruitConnection = RunService.Heartbeat:Connect(function() performFruitAura(false) end)
applyFastM1()
elseif not cfg.auraFruitEnabled and runtime.fruitConnection then
pcall(function() runtime.fruitConnection:Disconnect() end)
runtime.fruitConnection = nil
runtime.fruitClusterAnchor = nil
releaseFruitCasState(false)
applyFastM1()
end
if not cfg.auraEnabled and not cfg.auraFruitEnabled then
pruneCombatPools()
end
if cfg.autoShootGunEnabled and not runtime.gunShootConnection then
runtime.gunShootConnection = RunService.Heartbeat:Connect(function() performAutoShootGun(false) end)
elseif not cfg.autoShootGunEnabled and runtime.gunShootConnection then
pcall(function() runtime.gunShootConnection:Disconnect() end)
runtime.gunShootConnection = nil
if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
clearGunFarmSilent()
end
if cfg.smartMasteryEnabled and not runtime.masteryConnection then
runtime.masteryConnection = RunService.Heartbeat:Connect(performSmartMasteryAttack)
elseif not cfg.smartMasteryEnabled and runtime.masteryConnection then
pcall(function() runtime.masteryConnection:Disconnect() end)
runtime.masteryConnection = nil
runtime.masteryFinishActive = false
if not cfg.autoShootGunEnabled then
if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
clearGunFarmSilent()
end
end
if cfg.clickFastAttackEnabled and not runtime.clickFastConn then
runtime.clickFastConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
if gameProcessed then return end
local it = input.UserInputType
if it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
triggerManualClickFastAttack()
end
end)
applyFastM1()
elseif not cfg.clickFastAttackEnabled and runtime.clickFastConn then
pcall(function() runtime.clickFastConn:Disconnect() end)
runtime.clickFastConn = nil
applyFastM1()
end
if cfg.zeroSwapDelayEnabled and not runtime.zeroSwapDelayConn then
runtime.zeroSwapDelayConn = RunService.Heartbeat:Connect(function()
local g = getGlobalTable()
if not g then return end
local eq = g.equipTimer
if type(eq) == "number" and eq > 0 and eq ~= math.huge then
g.equipTimer = 0
end
if not g.busy then
local tc = g.tapCooldown
if type(tc) == "number" then
local rem = tc - os.clock()
if rem > 0 and rem <= 1.0 then
g.tapCooldown = 0
end
end
end
end)
elseif not cfg.zeroSwapDelayEnabled and runtime.zeroSwapDelayConn then
pcall(function() runtime.zeroSwapDelayConn:Disconnect() end)
runtime.zeroSwapDelayConn = nil
end
if cfg.auraEnabled or cfg.clickFastAttackEnabled or cfg.auraFruitEnabled or cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
local missingDirect = not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent)
local missingEncode = (cfg.auraMode == "Encode") and (not (runtime.proxyRemote and runtime.proxyRemote.Parent) or not runtime.seedVal)
if missingDirect or missingEncode then
task.spawn(refreshCombatRemotes, true)
end
end
end
Hub.syncCombatConnections = syncCombatConnections
end
do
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
local HITBOX_COL_SELF = Color3.fromRGB(0, 255, 100)
local HITBOX_COL_OTHERS = Color3.fromRGB(255, 60, 60)
local HITBOX_COL_MOB = Color3.fromRGB(255, 165, 0)
local function applyHitboxPart(p, size, show, color)
local targetSize = Vector3.new(size, size, size)
if p.Size ~= targetSize then p.Size = targetSize end
local targetTrans = show and 0.55 or 1
if p.Transparency ~= targetTrans then p.Transparency = targetTrans end
if p.CanCollide then p.CanCollide = false end
if show then
if p.Color ~= color then p.Color = color end
if p.Material ~= Enum.Material.ForceField then p.Material = Enum.Material.ForceField end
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
for n in pairs(cfg.selectedBodyParts.self) do
local p = c:FindFirstChild(n)
if p then restoreHitboxPart(p) end
end
elseif tt == "others" then
for _, p in ipairs(Players:GetPlayers()) do
if p.Character then
for n in pairs(cfg.selectedBodyParts.others) do
local pt = p.Character:FindFirstChild(n)
if pt then restoreHitboxPart(pt) end
end
end
end
elseif tt == "mob" then
local playerChars = {}
for _, plr in ipairs(Players:GetPlayers()) do
if plr.Character then playerChars[plr.Character] = true end
end
local toRestore = {}
for p in pairs(state.originalHitbox) do
if p and p.Parent then
local isPlayerPart = false
for ch in pairs(playerChars) do
if p:IsDescendantOf(ch) then isPlayerPart = true break end
end
if not isPlayerPart then table.insert(toRestore, p) end
else
state.originalHitbox[p] = nil
end
end
for _, p in ipairs(toRestore) do restoreHitboxPart(p) end
table.clear(runtime.mobHitboxCache.list)
end
end
Hub.disableHitbox = disableHitbox
local function expandHitbox(tt)
local c = getChar()
if tt == "self" and c then
for n, e in pairs(cfg.selectedBodyParts.self) do
if e then
local p = c:FindFirstChild(n)
if p and p:IsA("BasePart") then
saveOrigPart(p)
applyHitboxPart(p, cfg.hitboxSize.self, cfg.showHitbox.self, HITBOX_COL_SELF)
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
applyHitboxPart(pt, cfg.hitboxSize.others, cfg.showHitbox.others, HITBOX_COL_OTHERS)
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
if seg and seg ~= "" then cur = cur and cur:FindFirstChild(seg) end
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
applyHitboxPart(pt, cfg.hitboxSize.mob, cfg.showHitbox.mob, HITBOX_COL_MOB)
end
end
end
end
end
end
end
Hub.expandHitbox = expandHitbox
local islandPatterns = {
["Mirage Island"] = { "mysticisland", "mirage island", "mirageisland" },
["Kitsune Island"] = { "kitsuneisland", "kitsune island" },
["Prehistoric Island"] = { "prehistoricisland", "prehistoric island" },
}
local function findIsland(islandName)
local pats = islandPatterns[islandName]
if not pats then return nil end
local mapFolder = workspace:FindFirstChild("Map")
if mapFolder then
for _, v in ipairs(mapFolder:GetChildren()) do
local lower = v.Name:lower()
for i = 1, #pats do
if lower:find(pats[i], 1, true) then return v end
end
end
end
local wo = workspace:FindFirstChild("_WorldOrigin")
local locs = wo and wo:FindFirstChild("Locations")
if locs then
for _, v in ipairs(locs:GetChildren()) do
local lower = v.Name:lower()
for i = 1, #pats do
if lower:find(pats[i], 1, true) then return v end
end
end
end
return nil
end
Hub.findIsland = findIsland
local function clearBillboardMap(tbl)
if next(tbl) == nil then return end
for k, bb in pairs(tbl) do
if bb and bb.Parent then pcall(function() bb:Destroy() end) end
tbl[k] = nil
end
end
Hub.clearBillboardMap = clearBillboardMap
local espMetaByBB = setmetatable({}, { __mode = "k" })
Hub.espMetaByBB = espMetaByBB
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
Hub.createLabelBillboard = createLabelBillboard
local function formatShortNum(n)
n = tonumber(n) or 0
if n >= 1e6 then return string.format("%.1fM", n / 1e6)
elseif n >= 1e3 then return string.format("%.0fK", n / 1e3) end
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
Hub.isPlayerAlly = isPlayerAlly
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
Hub.ESP_COLORS = ESP_COLORS
local espIntelScratch = {}
local function getPlayerPvpIntel(p, c)
local isSafe = (c:FindFirstChildOfClass("ForceField") ~= nil) or (c:GetAttribute("InSafeZone") == true)
local inCombat = (c:GetAttribute("InCombat") == true)
local pvpDisabled = (p:GetAttribute("PvpDisabled") == true)
or (c:GetAttribute("PvpDisabled") == true)
or (c:FindFirstChild("PvpDisabled") ~= nil)
local isAlly = isPlayerAlly(p)
local statusTag, statusColor
if isSafe then statusTag, statusColor = "[SAFE]", ESP_COLORS.safe
elseif pvpDisabled then statusTag, statusColor = "[PvP OFF]", ESP_COLORS.pvpOff
elseif inCombat then statusTag, statusColor = "[COMBAT]", ESP_COLORS.combat
elseif isAlly then statusTag, statusColor = "[ALLY]", ESP_COLORS.ally
else statusTag, statusColor = "[PvP ON]", ESP_COLORS.pvpOn end
table.clear(espIntelScratch)
local ls = p:FindFirstChild("leaderstats")
local bountyVal = ls and (ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty"))
if bountyVal and bountyVal:IsA("ValueBase") then
local num = tonumber(bountyVal.Value) or 0
if num > 0 then table.insert(espIntelScratch, "B:" .. formatShortNum(num)) end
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
if next(state.espBillboards) ~= nil then clearBillboardMap(state.espBillboards) end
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
if not bb or not bb.Parent or bb.Parent ~= pChar or not meta then
if bb and bb.Parent then pcall(function() bb:Destroy() end) end
local newBB, lbl = createLabelBillboard("J4F_PlayerESP", pHRP, ESP_COLORS.white)
newBB.Size = UDim2.new(0, 270, 0, 50)
newBB.StudsOffset = Vector3.new(0, 3.8, 0)
if lbl then lbl.Size = UDim2.new(1, 0, 0, 18) end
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
lbl = lbl, barBg = barBg, barFill = barFill, intelLbl = intelLbl,
lastEnabled = true, lastShowText = nil, lastShowBar = nil, lastShowIntel = nil,
lastText = nil, lastColor = nil, lastPctInt = -1, lastIntel = nil,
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
if meta.lastShowText ~= wantText then meta.lastShowText = wantText; lbl.Visible = wantText end
if wantText then
local dist = myPos and math.floor((myPos - pHRP.Position).Magnitude) or 0
local nextText = wantIntel
and string.format("%s [%dm] • %d%% %s", p.DisplayName, dist, pctInt, statusTag)
or string.format("%s [%dm] • %d%%", p.DisplayName, dist, pctInt)
if meta.lastText ~= nextText then meta.lastText = nextText; lbl.Text = nextText end
local nextColor = wantIntel and statusColor or ESP_COLORS.white
if meta.lastColor ~= nextColor then meta.lastColor = nextColor; lbl.TextColor3 = nextColor end
end
end
local barBg = meta.barBg
if barBg then
if meta.lastShowBar ~= wantBar then meta.lastShowBar = wantBar; barBg.Visible = wantBar end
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
if meta.lastShowIntel ~= showIntel then meta.lastShowIntel = showIntel; intelLbl.Visible = showIntel end
if showIntel and meta.lastIntel ~= intelText then meta.lastIntel = intelText; intelLbl.Text = intelText end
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
Hub.updatePlayerESP = updatePlayerESP
local ISLAND_ESP_COLORS = {
["Mirage Island"] = Color3.fromRGB(80, 220, 255),
["Kitsune Island"] = Color3.fromRGB(165, 130, 255),
["Prehistoric Island"] = Color3.fromRGB(255, 160, 75),
}
local function updateIslandESP()
local any = false
for _, v in pairs(cfg.islandEspList) do
if v then any = true break end
end
if not any then
if next(state.islandEspBillboards) ~= nil then clearBillboardMap(state.islandEspBillboards) end
return
end
local hrp = getHRP()
local active = {}
for name, en in pairs(cfg.islandEspList) do
if en then
local obj = (name == "Mirage Island" and runtime.mirage) or (name == "Kitsune Island" and runtime.kitsune) or (name == "Prehistoric Island" and runtime.prehistoric)
if obj then
local part = resolvePart(obj)
if part then
active[obj] = true
local bb = state.islandEspBillboards[obj]
if not bb or not bb.Parent then
local newBB = createLabelBillboard("J4F_IslandESP", part, ISLAND_ESP_COLORS[name] or Color3.new(1, 1, 1))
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
Hub.updateIslandESP = updateIslandESP
local function updateFruitESP()
if not cfg.fruitEspEnabled then
if next(state.fruitEspBillboards) ~= nil then clearBillboardMap(state.fruitEspBillboards) end
return
end
local hrp = getHRP()
local active = {}
for _, obj in ipairs(workspace:GetChildren()) do
if isDroppedFruitObject(obj) then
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
Hub.updateFruitESP = updateFruitESP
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
Hub.clearBerryESP = clearBerryESP
local function updateBerryESP(force)
if not cfg.berryEspEnabled then
if next(state.berryEspBillboards) ~= nil then clearBerryESP() end
return
end
local now = os.clock()
if not force and (now - (runtime.lastBerryEspScanAt or 0)) < 2.5 then return end
runtime.lastBerryEspScanAt = now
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
local hasAny, primaryName, primaryAttrKey = false, nil, nil
for attrName, attrVal in pairs(bush:GetAttributes()) do
if type(attrName) == "string" and attrName:sub(1, 12) == "_BerryCFrame" and type(attrVal) == "string" and attrVal:find("Berry", 1, true) then
hasAny = true
counts[attrVal] = (counts[attrVal] or 0) + 1
if not primaryName then primaryName = attrVal; primaryAttrKey = attrName end
end
end
if not hasAny then return end
local parentModel = bush.Parent
local pos = nil
local bushCF = parentModel:GetAttribute("CFrame")
if typeof(bushCF) == "CFrame" then
local localOffset = primaryAttrKey and parentModel:GetAttribute(primaryAttrKey)
pos = (typeof(localOffset) == "CFrame") and bushCF:ToWorldSpace(localOffset).Position or bushCF.Position
end
if not pos then pos = getInstancePos(parentModel) end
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
if lbl then lbl.Size = UDim2.new(1, 0, 1, 0) end
entry = { att = att, bb = newBB, lbl = lbl, lastPos = targetWorldPos, lastColor = berryColor, lastText = nil }
state.berryEspBillboards[bush] = entry
elseif not entry.lastPos or (entry.lastPos - targetWorldPos).Magnitude > 0.1 then
entry.lastPos = targetWorldPos
entry.att.WorldPosition = targetWorldPos
end
local lbl = entry.lbl
if lbl then
if entry.lastColor ~= berryColor then entry.lastColor = berryColor; lbl.TextColor3 = berryColor end
local dist = hrp and math.floor((hrp.Position - pos).Magnitude) or 0
local text = string.format("%s [%dm]", displayName, dist)
if entry.lastText ~= text then entry.lastText = text; lbl.Text = text end
end
end
for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do processBush(bush) end
for _, bush in ipairs(CollectionService:GetTagged("BerryBushStreamed")) do processBush(bush) end
for bush, entry in pairs(state.berryEspBillboards) do
if not active[bush] then
if entry.bb and entry.bb.Parent then pcall(function() entry.bb:Destroy() end) end
if entry.att and entry.att.Parent then pcall(function() entry.att:Destroy() end) end
state.berryEspBillboards[bush] = nil
end
end
table.clear(seenBushes); table.clear(active); table.clear(counts); table.clear(parts)
end
Hub.updateBerryESP = updateBerryESP
local silentState = _G.J4F_SILENT_STATE or {}
silentState.active = false
silentState.pos = nil
silentState.part = nil
silentState.player = player
_G.J4F_SILENT_STATE = silentState
_G.J4F_SKILL_FARM_SILENT = { active = false, pos = nil, part = nil }
local function isNameInSet(setTbl, name)
if type(setTbl) ~= "table" or type(name) ~= "string" or name == "" then return false end
if setTbl[name] == true then return true end
local lower = name:lower()
for k, v in pairs(setTbl) do
if v == true and type(k) == "string" and k:lower() == lower then return true end
end
return false
end
Hub.isNameInSet = isNameInSet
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
Hub.removeNameFromSet = removeNameFromSet
local function isTargetInSafeZone(otherChar)
if not otherChar then return false end
if otherChar:FindFirstChildOfClass("ForceField") then return true end
if otherChar:GetAttribute("InSafeZone") == true then return true end
return false
end
local function getPredictedAimPos(part)
local vel = part.AssemblyLinearVelocity
if vel.Magnitude > 300 then vel = vel.Unit * 300 end
return part.Position + (vel * (cfg.pvpPrediction or 0))
end
Hub.getPredictedAimPos = getPredictedAimPos
local function getPvpPlayerNames()
local list = { "Auto (Gan Chuot)" }
for _, p in ipairs(Players:GetPlayers()) do
if p ~= player then table.insert(list, p.Name) end
end
return list
end
Hub.getPvpPlayerNames = getPvpPlayerNames
local pvpPartCache = setmetatable({}, { __mode = "k" })
local function getCachedRigParts(model)
if not model then return nil, nil, nil, nil end
local entry = pvpPartCache[model]
if not entry then
entry = {}
pvpPartCache[model] = entry
end
local hrp = entry.hrp
if not (hrp and hrp.Parent == model) then
hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
entry.hrp = hrp
end
local hum = entry.hum
if not (hum and hum.Parent == model) then
hum = model:FindFirstChildOfClass("Humanoid")
entry.hum = hum
end
local head = entry.head
if head == nil or (head ~= false and head.Parent ~= model) then
head = model:FindFirstChild("Head") or false
entry.head = head
end
local torso = entry.torso
if torso == nil or (torso ~= false and torso.Parent ~= model) then
torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or false
entry.torso = torso
end
if entry.isInvalidMob == nil then
local lower = model.Name:lower()
entry.lowerName = lower
entry.isInvalidMob = (lower:find("shadow", 1, true) ~= nil) or (lower:find("blank", 1, true) ~= nil)
end
return hrp, hum, (head or nil), (torso or nil), entry.isInvalidMob
end
local function syncPvpModeFlags()
local prioMode = tostring(cfg.pvpTargetPriority or "Gan Chuot (FOV)")
runtime.pvpPrioNearest = prioMode:find("Nearest", 1, true) ~= nil
runtime.pvpPrioLowest = prioMode:find("Lowest", 1, true) ~= nil
runtime.pvpGunStyle2 = tostring(cfg.pvpGunM1Style or ""):find("Style 2", 1, true) ~= nil
end
Hub.syncPvpModeFlags = syncPvpModeFlags
syncPvpModeFlags()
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
local pHRP, pHum, pHead, pTorso = getCachedRigParts(c)
if not pHRP or not pHum or pHum.Health <= 0 or pHum:GetState() == Enum.HumanoidStateType.Dead then
return false, nil, nil
end
return true, pHRP, pHum, isBlacklisted, pHead, pTorso
end
local function getFovCenterXY(cam)
if cam and (cfg.pvpFovCenter or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter) then
local vp = cam.ViewportSize
return vp.X * 0.5, vp.Y * 0.5
end
local loc = UserInputService:GetMouseLocation()
return loc.X, loc.Y
end
Hub.getFovCenterXY = getFovCenterXY
local function getFovCenter(cam)
local cx, cy = getFovCenterXY(cam)
return Vector2.new(cx, cy)
end
Hub.getFovCenter = getFovCenter
local function fovPartDistSq(part, cam, refX, refY)
if not (part and part:IsA("BasePart")) then return math.huge end
local sp = cam:WorldToViewportPoint(part.Position)
if sp.Z > 0 then
local dx = sp.X - refX
local dy = sp.Y - refY
return dx * dx + dy * dy
end
return math.huge
end
local function getTargetFovDistSq(hrp, head, torso, cam, refX, refY, fovSq)
local best = fovPartDistSq(hrp, cam, refX, refY)
if head and head ~= hrp then
local d = fovPartDistSq(head, cam, refX, refY)
if d < best then best = d end
end
if torso and torso ~= hrp then
local d = fovPartDistSq(torso, cam, refX, refY)
if d < best then best = d end
end
if best <= fovSq then
return best
end
return nil
end
local function findPvpTarget(camArg, refXArg, refYArg)
local cam = camArg or workspace.CurrentCamera
local myHRP = getHRP()
if not cam or not myHRP then return nil, nil, nil end
if cfg.pvpTargetName and cfg.pvpTargetName ~= "Auto (Gan Chuot)" then
local chosen = Players:FindFirstChild(cfg.pvpTargetName)
local ok, pHRP, pHum = isValidPvpPlayer(chosen)
if ok then return chosen, pHRP, pHum end
return nil, nil, nil
end
local refX, refY = refXArg, refYArg
if refX == nil or refY == nil then
refX, refY = getFovCenterXY(cam)
end
local fovLimit = cfg.pvpFovRadius or 220
local fovSq = fovLimit * fovLimit
local useNearest = (runtime.pvpPrioNearest == true)
local useLowestHp = (runtime.pvpPrioLowest == true)
local bestP, bestHRP, bestHum, bestScore = nil, nil, nil, math.huge
local bestBlackP, bestBlackHRP, bestBlackHum, bestBlackScore = nil, nil, nil, math.huge
for _, p in ipairs(Players:GetPlayers()) do
local ok, pHRP, pHum, isBlacklisted, pHead, pTorso = isValidPvpPlayer(p)
if ok then
local worldDist = (myHRP.Position - pHRP.Position).Magnitude
if worldDist <= 1200 then
local distSq = getTargetFovDistSq(pHRP, pHead, pTorso, cam, refX, refY, fovSq)
if distSq then
local score = useLowestHp and pHum.Health or (useNearest and worldDist or distSq)
if isBlacklisted then
if score < bestBlackScore then
bestBlackScore = score; bestBlackP, bestBlackHRP, bestBlackHum = p, pHRP, pHum
end
elseif score < bestScore then
bestScore = score; bestP, bestHRP, bestHum = p, pHRP, pHum
end
end
end
end
end
if bestBlackHRP then return bestBlackP, bestBlackHRP, bestBlackHum end
if not bestHRP and cfg.pvpTargetMobs then
local enemies = workspace:FindFirstChild("Enemies")
if enemies then
for _, e in ipairs(enemies:GetChildren()) do
if e:IsA("Model") then
local eHRP, eHum, eHead, eTorso, isInvalidMob = getCachedRigParts(e)
if not isInvalidMob and eHRP and eHum and eHum.Health > 0 and eHum:GetState() ~= Enum.HumanoidStateType.Dead then
local worldDist = (myHRP.Position - eHRP.Position).Magnitude
if worldDist <= 1200 then
local distSq = getTargetFovDistSq(eHRP, eHead, eTorso, cam, refX, refY, fovSq)
if distSq then
local score = useLowestHp and eHum.Health or (useNearest and worldDist or distSq)
if score < bestScore then
bestScore = score; bestP, bestHRP, bestHum = e, eHRP, eHum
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
Hub.findPvpTarget = findPvpTarget
local function ensureSilentAimHook()
if state.silentAimHooked then return end
if Hub.ensureGunTargetHook then Hub.ensureGunTargetHook() end
local ok, rsMouse = pcall(function()
local mod = ReplicatedStorage:FindFirstChild("Mouse")
return mod and require(mod) or nil
end)
if not ok or type(rsMouse) ~= "table" then return end
local mt = getmetatable(rsMouse)
if type(mt) ~= "table" then return end
_G.J4F_RS_MOUSE_REF = rsMouse
if not _G.J4F_RS_MOUSE_REAL then
_G.J4F_RS_MOUSE_ORIG_INDEX = mt.__index
_G.J4F_RS_MOUSE_ORIG_NEWINDEX = mt.__newindex
_G.J4F_RS_MOUSE_REAL = {
hit = rawget(rsMouse, "Hit"),
target = rawget(rsMouse, "Target"),
}
else
local curHit = rawget(rsMouse, "Hit")
local curTarget = rawget(rsMouse, "Target")
if curHit ~= nil then _G.J4F_RS_MOUSE_REAL.hit = curHit end
if curTarget ~= nil then _G.J4F_RS_MOUSE_REAL.target = curTarget end
end
rawset(rsMouse, "Hit", nil)
rawset(rsMouse, "Target", nil)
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
local origRes
if type(origIndex) == "function" then origRes = origIndex(self, "Hit")
elseif type(origIndex) == "table" then origRes = origIndex["Hit"] end
return realState.hit or origRes or CFrame.new()
elseif key == "Target" then
local sk = _G.J4F_SKILL_FARM_SILENT
local st = (sk and sk.active and sk.part and sk.part.Parent) and sk or _G.J4F_SILENT_STATE
if st and st.active and st.part and st.part.Parent then
return st.part
end
if type(origIndex) == "function" then origIndex(self, "Target")
elseif type(origIndex) == "table" then realState.target = origIndex["Target"] end
return realState.target
end
if type(origIndex) == "function" then return origIndex(self, key)
elseif type(origIndex) == "table" then return origIndex[key] end
return nil
end
mt.__newindex = function(self, key, val)
if key == "Hit" then realState.hit = val; return
elseif key == "Target" then realState.target = val; return end
if type(origNewIndex) == "function" then origNewIndex(self, key, val)
else rawset(self, key, val) end
end
_G.J4F_RS_MOUSE_HOOKED = true
state.silentAimHooked = true
end
Hub.ensureSilentAimHook = ensureSilentAimHook
uiRefs.ensureSilentAimHook = ensureSilentAimHook
local function unhookSilentAim()
local rsMouse = _G.J4F_RS_MOUSE_REF
if type(rsMouse) == "table" and _G.J4F_RS_MOUSE_HOOKED then
local mt = getmetatable(rsMouse)
if type(mt) == "table" then
mt.__index = _G.J4F_RS_MOUSE_ORIG_INDEX
mt.__newindex = _G.J4F_RS_MOUSE_ORIG_NEWINDEX
end
rawset(rsMouse, "Hit", nil)
rawset(rsMouse, "Target", nil)
_G.J4F_RS_MOUSE_HOOKED = false
end
state.silentAimHooked = false
end
Hub.unhookSilentAim = unhookSilentAim
local function syncSilentAimHook()
local isStyle2Gun = cfg.pvpAimEnabled and tostring(cfg.pvpGunM1Style or ""):find("Style 2", 1, true) ~= nil
if isStyle2Gun and Hub.ensureGunTargetHook then
Hub.ensureGunTargetHook()
end
local need = (cfg.pvpAimEnabled and cfg.pvpAimMode == "Silent Aim")
or cfg.autoSkillEnabled
or cfg.smartMasteryEnabled
or (runtime.seaEventTargetActive == true)
or (_G.J4F_SKILL_FARM_SILENT and _G.J4F_SKILL_FARM_SILENT.active == true)
if need then
ensureSilentAimHook()
elseif state.silentAimHooked then
unhookSilentAim()
end
end
Hub.syncSilentAimHook = syncSilentAimHook
local function restoreSpectateCamera()
local cam = workspace.CurrentCamera
local hum = getHum()
if cam and hum and cam.CameraSubject ~= hum then
pcall(function() cam.CameraSubject = hum end)
end
end
Hub.restoreSpectateCamera = restoreSpectateCamera
local function ensureFovCircle()
local cur = runtime.pvpFovCircle
if cur and cur.gui and cur.gui.Parent then return cur end
if cur and cur.Remove then pcall(cur.Remove) end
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
local lastRadius, lastColor, lastVisible, lastX, lastY = 220, stroke.Color, false, -1, -1
return {
gui = sg, ring = ring, stroke = stroke,
SetVisible = function(_, vis)
vis = (vis == true)
if lastVisible ~= vis then lastVisible = vis; ring.Visible = vis end
end,
UpdateXY = function(_, cxRaw, cyRaw, radius, color, visible)
visible = (visible == true)
if lastVisible ~= visible then lastVisible = visible; ring.Visible = visible end
if not visible then return end
if cxRaw and cyRaw then
local cx = math.floor(cxRaw + 0.5)
local cy = math.floor(cyRaw + 0.5)
if cx ~= lastX or cy ~= lastY then lastX, lastY = cx, cy; ring.Position = UDim2.fromOffset(cx, cy) end
end
if radius and radius ~= lastRadius then
lastRadius = radius
local d = math.floor(radius * 2 + 0.5)
ring.Size = UDim2.fromOffset(d, d)
end
if color and color ~= lastColor then lastColor = color; stroke.Color = color end
end,
Update = function(_, center, radius, color, visible)
visible = (visible == true)
if lastVisible ~= visible then lastVisible = visible; ring.Visible = visible end
if not visible then return end
if center then
local cx = math.floor(center.X + 0.5)
local cy = math.floor(center.Y + 0.5)
if cx ~= lastX or cy ~= lastY then lastX, lastY = cx, cy; ring.Position = UDim2.fromOffset(cx, cy) end
end
if radius and radius ~= lastRadius then
lastRadius = radius
local d = math.floor(radius * 2 + 0.5)
ring.Size = UDim2.fromOffset(d, d)
end
if color and color ~= lastColor then lastColor = color; stroke.Color = color end
end,
Remove = function() pcall(function() sg:Destroy() end) end,
}
end)
if ok and obj then runtime.pvpFovCircle = obj end
return runtime.pvpFovCircle
end
Hub.ensureFovCircle = ensureFovCircle
end
do
local notify = Hub.notify
local Window = Hub.Window
local function releaseMob(model)
local saved = runtime.broughtMobs[model]
if not saved then return end
runtime.broughtMobs[model] = nil
if model and model.Parent then
local hum = (saved.hum and saved.hum.Parent == model) and saved.hum or model:FindFirstChildOfClass("Humanoid")
if hum and hum.Health > 0 then
pcall(function()
hum.WalkSpeed = saved.walkSpeed
hum.JumpPower = saved.jumpPower
end)
end
if saved.collideParts then
for _, p in ipairs(saved.collideParts) do
if p and p.Parent then
p.CanCollide = true
end
end
end
end
end
local function releaseAllBroughtMobs()
runtime.bringAnchorPos = nil
runtime.lastBringScanAt = 0
table.clear(runtime.bringPendingMobs)
local list = runtime.bringReleaseScratch
table.clear(list)
for model in pairs(runtime.broughtMobs) do
table.insert(list, model)
end
for _, model in ipairs(list) do
releaseMob(model)
end
table.clear(list)
if not runtime.boatFlyActive and not runtime.boatReturnActive and not runtime.seaEventBoatDriving then
Hub.releaseSimRadius()
end
end
local function isBossMobName(name)
if type(name) ~= "string" or name == "" then return false end
return name == "Order"
or name:find("Order [", 1, true) ~= nil
or name:find("[Boss]", 1, true) ~= nil
or name:find("[Raid Boss]", 1, true) ~= nil
or name:find("Cake Prince", 1, true) ~= nil
or name:find("Dough King", 1, true) ~= nil
or (Hub.isEliteBossName ~= nil and Hub.isEliteBossName(name))
end
Hub.isBossMobName = isBossMobName
local function isBossMobModel(model)
if not model then return false end
if isBossMobName(model.Name) then return true end
local cid = model:GetAttribute("CaveEnemyId")
if type(cid) == "string" and cid:find("Boss", 1, true) ~= nil then return true end
return false
end
Hub.isBossMobModel = isBossMobModel
local function hasNetOwnership(part)
if not (part and part.Parent) or part.Anchored then return false end
if type(isnetworkowner) ~= "function" then return true end
local ok, owned = pcall(isnetworkowner, part)
return ok and owned == true
end
local function canBringMobCandidate(model, eHRP, eHum)
if not (model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent) then return false end
if eHum.Health <= 0 or eHum:GetState() == Enum.HumanoidStateType.Dead then return false end
if eHRP.Anchored or eHum.EvaluateStateMachine == false then return false end
if model.Name == "PropHitboxPlaceholder" then return false end
if model:GetAttribute("CaveEnemyView") == true or eHRP:GetAttribute("CaveEnemyPartId") ~= nil then return false end
local caveEnemyId = model:GetAttribute("CaveEnemyId")
if type(caveEnemyId) == "string" then
local caveId = model:GetAttribute("CaveId")
local myParty = player:GetAttribute("CaveDungeonParty")
if not caveId or not myParty or caveId ~= myParty then
return false
end
end
return true
end
local function isFarmOrbitStyle()
return type(cfg.farmTweenStyle) == "string" and cfg.farmTweenStyle:find("Orbit", 1, true) ~= nil
end
Hub.isFarmOrbitStyle = isFarmOrbitStyle
local function isMobileBringMob()
return type(cfg.bringMobStyle) == "string" and cfg.bringMobStyle:find("Di Dong", 1, true) ~= nil
end
local function syncBringMobRing()
local hrp = getHRP()
local shouldShow = state.alive and cfg.bringMobEnabled and isMobileBringMob() and cfg.bringMobShowRing and hrp ~= nil
if not shouldShow then
if runtime.bringMobRingAdorn then
pcall(function() runtime.bringMobRingAdorn:Destroy() end)
runtime.bringMobRingAdorn = nil
end
return
end
local adorn = runtime.bringMobRingAdorn
if not (adorn and adorn.Parent) then
adorn = Instance.new("CylinderHandleAdornment")
adorn.Name = "J4F_BringMobRing"
adorn.AlwaysOnTop = false
adorn.ZIndex = 1
adorn.Height = 0.25
adorn.Color3 = Color3.fromRGB(0, 210, 255)
adorn.Transparency = 0.45
local parentInst = nil
local okH, g = pcall(function() return type(gethui) == "function" and gethui() or nil end)
if okH and g then
parentInst = g
else
local okCG, cg = pcall(function() return game:GetService("CoreGui") end)
if okCG and cg then parentInst = cg end
end
adorn.Parent = parentInst or workspace.Terrain
runtime.bringMobRingAdorn = adorn
end
local r = math.clamp(tonumber(cfg.bringMobMobileRadius) or 80, 20, 300)
adorn.Adornee = hrp
adorn.Radius = r
adorn.InnerRadius = math.max(r - 0.8, 0)
adorn.CFrame = CFrame.new(0, -2.6, 0) * CFrame.Angles(math.rad(90), 0, 0)
end
local function collectMobCollideParts(model, eHRP)
local parts = {}
for _, p in ipairs(model:GetChildren()) do
if p:IsA("BasePart") and p.CanCollide then
table.insert(parts, p)
end
end
if eHRP and eHRP.Parent == model and eHRP.CanCollide and not table.find(parts, eHRP) then
table.insert(parts, eHRP)
end
return parts
end
local function initBringEntry(model, eHRP, eHum, reuse)
if reuse then
reuse.hrp = eHRP
reuse.hum = eHum
if not reuse.collideParts then
reuse.walkSpeed = eHum.WalkSpeed
reuse.jumpPower = eHum.JumpPower
reuse.collideParts = collectMobCollideParts(model, eHRP)
end
return reuse
end
return {
walkSpeed = eHum.WalkSpeed,
jumpPower = eHum.JumpPower,
hum = eHum,
hrp = eHRP,
collideParts = collectMobCollideParts(model, eHRP),
}
end
local function stepMobileBringMob(hrp)
if not cfg.bringMobEnabled or not isMobileBringMob() or not hrp or not hrp.Parent then
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil or next(runtime.bringPendingMobs) ~= nil then
releaseAllBroughtMobs()
end
return
end
local c = hrp.Parent
local hum = getHum(c)
if not hum or hum.Health <= 0 or hum.Sit or hum.SeatPart ~= nil then
if next(runtime.broughtMobs) ~= nil or next(runtime.bringPendingMobs) ~= nil then
releaseAllBroughtMobs()
end
return
end
local enemies = workspace:FindFirstChild("Enemies")
if not enemies then return end
local radius = math.clamp(tonumber(cfg.bringMobMobileRadius) or 80, 20, 300)
Hub.refreshSimRadius(math.clamp(radius + 120, 250, 750), false)
local myPos = hrp.Position
local mx, my, mz = myPos.X, myPos.Y, myPos.Z
local radiusSq = radius * radius
local frontDist = math.clamp(tonumber(cfg.bringMobMobileFrontDist) or 8, 4, 60)
local maxHoldDist = math.max(radius + 35, frontDist + 25)
local maxHoldDistSq = maxHoldDist * maxHoldDist
local lv = hrp.CFrame.LookVector
local lx, lz = lv.X, lv.Z
local lLen = math.sqrt(lx * lx + lz * lz)
local fx, fz = 0, -1
if lLen > 0.01 then fx, fz = lx / lLen, lz / lLen end
local fpx, fpy, fpz = mx + fx * frontDist, my, mz + fz * frontDist
local frontPos = Vector3.new(fpx, fpy, fpz)
runtime.bringAnchorPos = myPos
local now = os.clock()
local scratch = runtime.bringReleaseScratch
if now - (runtime.lastBringScanAt or 0) >= 0.10 then
runtime.lastBringScanAt = now
table.clear(scratch)
for model, saved in pairs(runtime.broughtMobs) do
if not canBringMobCandidate(model, saved.hrp, saved.hum) then
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
releaseMob(model)
end
table.clear(scratch)
for model, pend in pairs(runtime.bringPendingMobs) do
if not canBringMobCandidate(model, pend.hrp, pend.hum) then
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
runtime.bringPendingMobs[model] = nil
end
table.clear(scratch)
for _, e in ipairs(enemies:GetChildren()) do
if e:IsA("Model") then
local existing = runtime.broughtMobs[e]
local pend = runtime.bringPendingMobs[e]
local eHRP = (existing and existing.hrp and existing.hrp.Parent == e) and existing.hrp
or (pend and pend.hrp and pend.hrp.Parent == e) and pend.hrp
or e:FindFirstChild("HumanoidRootPart")
if eHRP and eHRP.Parent then
local ep = eHRP.Position
local dx, dy, dz = ep.X - mx, ep.Y - my, ep.Z - mz
if (dx * dx + dy * dy + dz * dz) <= radiusSq then
local eHum = (existing and existing.hum and existing.hum.Parent == e) and existing.hum
or (pend and pend.hum and pend.hum.Parent == e) and pend.hum
or e:FindFirstChildOfClass("Humanoid")
if canBringMobCandidate(e, eHRP, eHum) then
if hasNetOwnership(eHRP) then
runtime.bringPendingMobs[e] = nil
if not existing then
runtime.broughtMobs[e] = initBringEntry(e, eHRP, eHum, pend)
else
existing.hum = eHum
existing.hrp = eHRP
end
elseif not existing then
if pend then
pend.hrp = eHRP
pend.hum = eHum
else
runtime.bringPendingMobs[e] = { hrp = eHRP, hum = eHum }
end
end
elseif pend then
runtime.bringPendingMobs[e] = nil
end
end
end
end
end
end
table.clear(scratch)
for model, pend in pairs(runtime.bringPendingMobs) do
local eHRP, eHum = pend.hrp, pend.hum
if not (model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent)
or eHum.Health <= 0 or eHRP.Anchored then
table.insert(scratch, model)
else
local ep = eHRP.Position
local dx, dy, dz = ep.X - mx, ep.Y - my, ep.Z - mz
if (dx * dx + dy * dy + dz * dz) > maxHoldDistSq then
table.insert(scratch, model)
elseif hasNetOwnership(eHRP) then
runtime.broughtMobs[model] = initBringEntry(model, eHRP, eHum, pend)
table.insert(scratch, model)
end
end
end
for _, model in ipairs(scratch) do
runtime.bringPendingMobs[model] = nil
end
table.clear(scratch)
if next(runtime.broughtMobs) == nil then return end
local holdCF = CFrame.new(frontPos)
for model, saved in pairs(runtime.broughtMobs) do
local eHRP = saved.hrp
local eHum = saved.hum
if model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent
and eHum.Health > 0 and not eHRP.Anchored then
local ep = eHRP.Position
local dx, dy, dz = ep.X - mx, ep.Y - my, ep.Z - mz
if (dx * dx + dy * dy + dz * dz) <= maxHoldDistSq then
if hasNetOwnership(eHRP) then
if eHum.WalkSpeed ~= 0 then eHum.WalkSpeed = 0 end
if eHum.JumpPower ~= 0 then eHum.JumpPower = 0 end
if saved.collideParts then
for _, p in ipairs(saved.collideParts) do
if p and p.Parent and p.CanCollide then p.CanCollide = false end
end
elseif eHRP.CanCollide then
eHRP.CanCollide = false
end
local odx, ody, odz = ep.X - fpx, ep.Y - fpy, ep.Z - fpz
local vel = eHRP.AssemblyLinearVelocity
if (odx * odx + ody * ody + odz * odz) > 0.16
or (vel.X * vel.X + vel.Y * vel.Y + vel.Z * vel.Z) > 1 then
eHRP.AssemblyLinearVelocity = Vector3.zero
eHRP.AssemblyAngularVelocity = Vector3.zero
eHRP.CFrame = holdCF
end
else
runtime.bringPendingMobs[model] = saved
table.insert(scratch, model)
end
else
table.insert(scratch, model)
end
else
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
releaseMob(model)
end
table.clear(scratch)
end
local function bringNearbyMobs(targetPos)
if not cfg.bringMobEnabled or not targetPos then
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil or next(runtime.bringPendingMobs) ~= nil then
releaseAllBroughtMobs()
end
return
end
local enemies = workspace:FindFirstChild("Enemies")
if not enemies then return end
local radius = cfg.bringMobRadius or 400
Hub.refreshSimRadius(math.clamp(radius + 120, 250, 750), false)
if not runtime.bringAnchorPos or (targetPos - runtime.bringAnchorPos).Magnitude > 40 then
runtime.bringAnchorPos = targetPos
runtime.lastBringScanAt = 0
end
local anchorPos = runtime.bringAnchorPos
local ax, ay, az = anchorPos.X, anchorPos.Y, anchorPos.Z
local radiusSq = radius * radius
local maxHoldDist = radius + 35
local maxHoldDistSq = maxHoldDist * maxHoldDist
local now = os.clock()
local scratch = runtime.bringReleaseScratch
if now - (runtime.lastBringScanAt or 0) >= 0.10 then
runtime.lastBringScanAt = now
table.clear(scratch)
for model, saved in pairs(runtime.broughtMobs) do
if not canBringMobCandidate(model, saved.hrp, saved.hum) then
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
releaseMob(model)
end
table.clear(scratch)
for model, pend in pairs(runtime.bringPendingMobs) do
if not canBringMobCandidate(model, pend.hrp, pend.hum) then
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
runtime.bringPendingMobs[model] = nil
end
table.clear(scratch)
for _, e in ipairs(enemies:GetChildren()) do
if e:IsA("Model") then
local existing = runtime.broughtMobs[e]
local pend = runtime.bringPendingMobs[e]
local eHRP = (existing and existing.hrp and existing.hrp.Parent == e) and existing.hrp
or (pend and pend.hrp and pend.hrp.Parent == e) and pend.hrp
or e:FindFirstChild("HumanoidRootPart")
if eHRP and eHRP.Parent then
local ep = eHRP.Position
local dx, dy, dz = ep.X - ax, ep.Y - ay, ep.Z - az
if (dx * dx + dy * dy + dz * dz) <= radiusSq then
local eHum = (existing and existing.hum and existing.hum.Parent == e) and existing.hum
or (pend and pend.hum and pend.hum.Parent == e) and pend.hum
or e:FindFirstChildOfClass("Humanoid")
if canBringMobCandidate(e, eHRP, eHum) then
if hasNetOwnership(eHRP) then
runtime.bringPendingMobs[e] = nil
if not existing then
runtime.broughtMobs[e] = initBringEntry(e, eHRP, eHum, pend)
else
existing.hum = eHum
existing.hrp = eHRP
end
elseif not existing then
if pend then
pend.hrp = eHRP
pend.hum = eHum
else
runtime.bringPendingMobs[e] = { hrp = eHRP, hum = eHum }
end
end
elseif pend then
runtime.bringPendingMobs[e] = nil
end
end
end
end
end
end
table.clear(scratch)
for model, pend in pairs(runtime.bringPendingMobs) do
local eHRP, eHum = pend.hrp, pend.hum
if not (model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent)
or eHum.Health <= 0 or eHRP.Anchored then
table.insert(scratch, model)
else
local ep = eHRP.Position
local dx, dy, dz = ep.X - ax, ep.Y - ay, ep.Z - az
if (dx * dx + dy * dy + dz * dz) > maxHoldDistSq then
table.insert(scratch, model)
elseif hasNetOwnership(eHRP) then
runtime.broughtMobs[model] = initBringEntry(model, eHRP, eHum, pend)
table.insert(scratch, model)
end
end
end
for _, model in ipairs(scratch) do
runtime.bringPendingMobs[model] = nil
end
table.clear(scratch)
if next(runtime.broughtMobs) == nil then return end
local holdCF = CFrame.new(anchorPos)
for model, saved in pairs(runtime.broughtMobs) do
local eHRP = saved.hrp
local eHum = saved.hum
if model and model.Parent and eHRP and eHRP.Parent and eHum and eHum.Parent
and eHum.Health > 0 and not eHRP.Anchored then
local ep = eHRP.Position
local dx, dy, dz = ep.X - ax, ep.Y - ay, ep.Z - az
if (dx * dx + dy * dy + dz * dz) <= maxHoldDistSq then
if hasNetOwnership(eHRP) then
if eHum.WalkSpeed ~= 0 then eHum.WalkSpeed = 0 end
if eHum.JumpPower ~= 0 then eHum.JumpPower = 0 end
if saved.collideParts then
for _, p in ipairs(saved.collideParts) do
if p and p.Parent and p.CanCollide then p.CanCollide = false end
end
elseif eHRP.CanCollide then
eHRP.CanCollide = false
end
local vel = eHRP.AssemblyLinearVelocity
if (dx * dx + dy * dy + dz * dz) > 0.16
or (vel.X * vel.X + vel.Y * vel.Y + vel.Z * vel.Z) > 1 then
eHRP.AssemblyLinearVelocity = Vector3.zero
eHRP.AssemblyAngularVelocity = Vector3.zero
eHRP.CFrame = holdCF
end
else
runtime.bringPendingMobs[model] = saved
table.insert(scratch, model)
end
else
table.insert(scratch, model)
end
else
table.insert(scratch, model)
end
end
for _, model in ipairs(scratch) do
releaseMob(model)
end
table.clear(scratch)
end
local function pressKeyHold(keyEnum, holdSec)
pcall(function()
VirtualInputManager:SendKeyEvent(true, keyEnum, false, game)
task.delay(holdSec or 0.06, function()
pcall(function() VirtualInputManager:SendKeyEvent(false, keyEnum, false, game) end)
end)
end)
end
local cachedGlobalMod = nil
local function getGlobalMod()
if cachedGlobalMod == nil then
local okG, g = pcall(function()
local mod = ReplicatedStorage:FindFirstChild("Global")
return mod and require(mod) or nil
end)
cachedGlobalMod = (okG and g) or false
end
return cachedGlobalMod or nil
end
local function castSkillNative(keyEnum, holdSec)
local g = getGlobalMod()
if g and type(g.casFunc) == "function" then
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
local g = getGlobalMod()
if g and g.OM then
pcall(function()
g.OM.radius = 0
g.OM:setActive(true)
end)
end
local commE = getCommE()
if commE then
pcall(commE.FireServer, commE, "Ken", true)
end
local btn = runtime.cachedKenBtn
if not (btn and btn.Parent) then
local hud = player.PlayerGui:FindFirstChild("Main")
btn = hud and hud:FindFirstChild("BoundActionKen", true) or nil
runtime.cachedKenBtn = btn
end
if btn then pcall(btn.SetAttribute, btn, "Selected", true) end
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
Hub.releaseAllBroughtMobs = releaseAllBroughtMobs
Hub.bringNearbyMobs = bringNearbyMobs
Hub.isMobileBringMob = isMobileBringMob
Hub.syncBringMobRing = syncBringMobRing
Hub.stepMobileBringMob = stepMobileBringMob
Hub.pressKeyHold = pressKeyHold
Hub.castSkillNative = castSkillNative
Hub.tryActivateObservation = tryActivateObservation
Hub.tryActivateRaceV4 = tryActivateRaceV4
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
if Hub.Window and Hub.Window.Minimized then return end
if uiRefs.activeTabIndex ~= 4 then return end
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
Hub.isEliteBossName = isEliteBossName
Hub.findLiveEliteBoss = findLiveEliteBoss
Hub.getActiveQuestText = getActiveQuestText
Hub.hasEliteQuest = hasEliteQuest
Hub.updateEliteStatus = updateEliteStatus
Hub.refreshEliteProgress = refreshEliteProgress
Hub.tryAcceptEliteQuest = tryAcceptEliteQuest
function Hub.getFoamPart()
local wo = workspace:FindFirstChild("_WorldOrigin")
if not wo then return nil end
local wcf = wo:FindFirstChild("WaterCFrame")
local foam = (wcf and wcf:FindFirstChild("Foam;")) or wo:FindFirstChild("Foam;")
return (foam and foam:IsA("BasePart")) and foam or nil
end
function Hub.syncWaterWalkFoam()
local want = (cfg.waterWalkEnabled == true) and not (cfg.autoFishingEnabled == true)
local foam = Hub.getFoamPart()
if not foam then return end
if state.lastFoamState == want and foam.CanCollide == want then return end
local ok = pcall(function()
foam.CanCollide = want
end)
if ok then state.lastFoamState = want end
end
function Hub.applyCharMovementAttrs(c)
if state.applyingCharAttr then return end
c = c or getChar()
if not c then return end
state.applyingCharAttr = true
if cfg.infinityJumpEnabled then
if c:GetAttribute("SkyjumpBoost") ~= 3000 then
c:SetAttribute("SkyjumpBoost", 3000)
end
elseif c:GetAttribute("SkyjumpBoost") == 3000 then
c:SetAttribute("SkyjumpBoost", nil)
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
local hum = getHum(c)
if hum then
if cfg.jumpHeightEnabled then
if hum.UseJumpPower then hum.UseJumpPower = false end
if hum.JumpHeight ~= cfg.jumpHeightValue then hum.JumpHeight = cfg.jumpHeightValue end
elseif hum.JumpHeight ~= 7.2 and not hum.UseJumpPower then
hum.JumpHeight = 7.2
hum.UseJumpPower = true
end
end
state.applyingCharAttr = false
end
local function attachCharacter(c)
clearCharConns()
state.charAttachToken = (state.charAttachToken or 0) + 1
local myTok = state.charAttachToken
Hub.setCachedChar(c)
local charParts = Hub.charParts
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
trackCharConn(c.ChildAdded:Connect(function(ch)
if ch.Name == "HumanoidRootPart" then state.hrp = ch
elseif ch:IsA("Humanoid") then state.hum = ch end
end))
trackCharConn(c.ChildRemoved:Connect(function(ch)
if ch == state.hrp then state.hrp = nil
elseif ch == state.hum then state.hum = nil end
end))
Hub.refreshCharParts(c)
local hum = c:WaitForChild("Humanoid", 10)
if not state.alive or player.Character ~= c or state.charAttachToken ~= myTok then return end
local hrp = c:WaitForChild("HumanoidRootPart", 5)
if not state.alive or player.Character ~= c or state.charAttachToken ~= myTok then return end
state.hum = hum
state.hrp = hrp
Hub.refreshCharParts(c)
local function onFastM1Attr()
if not state.applyingCharAttr and (cfg.fastM1Enabled or cfg.auraFruitEnabled or cfg.clickFastAttackEnabled or cfg.unbreakableSkillEnabled or cfg.quickGunReloadEnabled) then
Hub.applyFastM1()
end
end
trackCharConn(c:GetAttributeChangedSignal("AttackSpeedMultiplier"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("MeleeTAPCooldown"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("SwordTAPCooldown"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("FruitTAPCooldown"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("GunTAPCooldown"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("UnbreakableAll"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("RelicQuickReload"):Connect(onFastM1Attr))
trackCharConn(c:GetAttributeChangedSignal("SkyjumpBoost"):Connect(function()
if not state.applyingCharAttr and cfg.infinityJumpEnabled then
Hub.applyCharMovementAttrs(c)
end
end))
trackCharConn(c:GetAttributeChangedSignal("DashLength"):Connect(function()
if not state.applyingCharAttr and cfg.dashLengthValue > 0 then
Hub.applyCharMovementAttrs(c)
end
end))
if hum then
trackCharConn(hum:GetPropertyChangedSignal("JumpHeight"):Connect(function()
if not state.applyingCharAttr and cfg.jumpHeightEnabled then
Hub.applyCharMovementAttrs(c)
end
end))
trackCharConn(hum.Died:Connect(function()
runtime.lastDeath = os.clock()
ensureAntiGravity(nil, false)
setNoClip(false)
end))
end
task.spawn(function()
local energy = c:WaitForChild("RaceEnergy", 10)
if not state.alive or player.Character ~= c or state.charAttachToken ~= myTok then return end
if energy and energy:IsA("NumberValue") then
trackCharConn(energy.Changed:Connect(function(val)
if val >= 1 and cfg.autoActiveV4Enabled then tryActivateRaceV4(c) end
end))
end
local busy = c:FindFirstChild("Busy")
if busy and busy:IsA("BoolValue") then
trackCharConn(busy.Changed:Connect(function(val)
if not val and cfg.autoActiveV4Enabled then tryActivateRaceV4(c) end
end))
end
local stun = c:FindFirstChild("Stun")
if stun and stun:IsA("NumberValue") then
trackCharConn(stun.Changed:Connect(function(val)
if val <= 0 and cfg.autoActiveV4Enabled then tryActivateRaceV4(c) end
end))
end
end)
task.defer(function()
if not state.alive or player.Character ~= c then return end
if player.Team and (player.Team.Name == "Pirates" or player.Team.Name == "Marines") and cfg.savedTeam ~= player.Team.Name then
cfg.savedTeam = player.Team.Name
if cfgMgr and cfgMgr.scheduleSave then cfgMgr.scheduleSave() end
end
if cfg.auraEnabled or cfg.clickFastAttackEnabled or cfg.auraFruitEnabled or cfg.autoShootGunEnabled or cfg.smartMasteryEnabled or cfg.zeroSwapDelayEnabled then
local needSync = (cfg.auraEnabled and not runtime.auraConnection)
or (cfg.auraFruitEnabled and not runtime.fruitConnection)
or (cfg.autoShootGunEnabled and not runtime.gunShootConnection)
or (cfg.smartMasteryEnabled and not runtime.masteryConnection)
or (cfg.clickFastAttackEnabled and not runtime.clickFastConn)
or (cfg.zeroSwapDelayEnabled and not runtime.zeroSwapDelayConn)
or not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent)
if needSync and Hub.syncCombatConnections then
Hub.syncCombatConnections()
end
end
Hub.applyFastM1()
Hub.applyCharMovementAttrs(c)
Hub.syncWaterWalkFoam()
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
end)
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
function features.refreshSpawnCache(force)
local now = os.clock()
if not force and (now - (runtime.lastSpawnCacheAt or 0)) < 3.0 and #runtime.cachedSpawnEntries > 0 then
return runtime.cachedSpawnEntries
end
runtime.lastSpawnCacheAt = now
local entries = runtime.cachedSpawnEntries
table.clear(entries)
local gridSeen = {}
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
local gx, gy, gz = math.floor(pos.X * 0.125), math.floor(pos.Y * 0.125), math.floor(pos.Z * 0.125)
local dup = false
for dx = -1, 1 do
for dy = -1, 1 do
for dz = -1, 1 do
local key = (gx + dx) .. "," .. (gy + dy) .. "," .. (gz + dz)
local bucket = gridSeen[key]
if bucket then
for b = 1, #bucket do
local ex = bucket[b]
if (ex - pos).Magnitude < 8 then
dup = true
break
end
end
end
if dup then break end
end
if dup then break end
end
if dup then break end
end
if not dup then
local gKey = gx .. "," .. gy .. "," .. gz
local bucket = gridSeen[gKey]
if not bucket then
bucket = {}
gridSeen[gKey] = bucket
end
table.insert(bucket, pos)
table.insert(entries, { name = n, pos = pos })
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
st = { idx = 1, arrivedAt = 0, locked = false, lastUsed = os.clock() }
runtime.patrolState[patrolKey] = st
else
st.lastUsed = os.clock()
end
if st.idx < 1 or st.idx > #clusters then
st.idx = 1
st.arrivedAt = 0
end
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
local function isPosInHauntedShip(pos, shipIntPivot)
if not pos or pos.Z <= 24000 then return false end
if shipIntPivot then
return (pos - shipIntPivot).Magnitude < 3500
end
return pos.X > -500 and pos.X < 3500
end
local function resolveChestPart(obj)
if not obj or not obj.Parent then return nil end
if obj:IsA("BasePart") then return obj end
if obj:IsA("Model") then
return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
end
return nil
end
local function getHauntedShipPortals()
local map = workspace:FindFirstChild("Map")
local shipExt = map and map:FindFirstChild("GhostShip")
local shipInt = map and map:FindFirstChild("GhostShipInterior")
local hasShip = (shipExt ~= nil) or (shipInt ~= nil)
if not hasShip then
return false, nil, nil, nil, nil, nil
end
local extTouch = shipExt and shipExt:FindFirstChild("Teleport")
local extSpawn = shipExt and shipExt:FindFirstChild("TeleportSpawn")
local intTouch = shipInt and shipInt:FindFirstChild("Teleport")
local intSpawn = shipInt and shipInt:FindFirstChild("TeleportSpawn")
local extTouchPart = (extTouch and extTouch:IsA("BasePart")) and extTouch or nil
local intTouchPart = (intTouch and intTouch:IsA("BasePart")) and intTouch or nil
local extSpawnPos = (extSpawn and extSpawn:IsA("BasePart") and extSpawn.Position)
or (extTouchPart and extTouchPart.Position)
or Vector3.new(-6496.9, 89.0, -116.5)
local intSpawnPos = (intSpawn and intSpawn:IsA("BasePart") and intSpawn.Position)
or (intTouchPart and intTouchPart.Position)
or features.HAUNTED_SHIP_PORTAL
or Vector3.new(920.5, 154.9, 32839.0)
local shipIntPivot = shipInt and shipInt:GetPivot().Position or Vector3.new(919.8, 200.8, 33135.1)
return true, extTouchPart, extSpawnPos, intTouchPart, intSpawnPos, shipIntPivot
end
local function touchChestPart(myHRP, part)
if not (myHRP and part and part.Parent) or type(firetouchinterest) ~= "function" then return end
pcall(function()
firetouchinterest(myHRP, part, 0)
firetouchinterest(myHRP, part, 1)
end)
end
local function refreshAllChestPool(now, shipIntPivot)
local pool = runtime.allChestPool
if not pool then
pool = {}
runtime.allChestPool = pool
end
table.clear(pool)
runtime.allChestPoolAt = now
local seen = {}
local touched = runtime.allTouchedChests
local function addObj(obj)
if not obj or not obj.Parent or seen[obj] then return end
seen[obj] = true
local touchedAt = touched[obj]
if touchedAt and (now - touchedAt < 180) then return end
if obj:GetAttribute("IsDisabled") == true then return end
local part = resolveChestPart(obj)
if not part then return end
local pos = part.Position
table.insert(pool, {
obj = obj,
part = part,
pos = pos,
inShip = isPosInHauntedShip(pos, shipIntPivot),
})
end
local cm = workspace:FindFirstChild("ChestModels")
if cm then
for _, ch in ipairs(cm:GetChildren()) do
addObj(ch)
end
end
for _, ch in ipairs(CollectionService:GetTagged("_ChestTagged")) do
addObj(ch)
end
end
local function pickNextAllChest(myPos, now, playerInShip, extPortalPos, allowShip)
local pool = runtime.allChestPool
if not pool or #pool == 0 then return "none", nil, 0 end
local touched = runtime.allTouchedChests
local nearestFirst = (cfg.autoChestNearestFirst ~= false)
local mx, my, mz = myPos.X, myPos.Y, myPos.Z
local bestIn, bestInDistSq = nil, math.huge
local bestOut, bestOutDistSq = nil, math.huge
for i = #pool, 1, -1 do
local entry = pool[i]
local obj, part = entry.obj, entry.part
local touchedAt = obj and touched[obj] or nil
if not obj or not obj.Parent or not part or not part.Parent
or obj:GetAttribute("IsDisabled") == true
or (touchedAt and (now - touchedAt < 180)) then
table.remove(pool, i)
else
local p = part.Position
entry.pos = p
local dx, dy, dz = p.X - mx, p.Y - my, p.Z - mz
local dSq = dx * dx + dy * dy + dz * dz
if entry.inShip then
if not bestIn or (nearestFirst and dSq < bestInDistSq) then
bestIn = entry
bestInDistSq = dSq
end
else
if not bestOut or (nearestFirst and dSq < bestOutDistSq) then
bestOut = entry
bestOutDistSq = dSq
end
end
end
end
if playerInShip then
if bestIn then
return "chest", bestIn, math.sqrt(bestInDistSq)
elseif bestOut then
return "exit_ship", nil, 0
end
return "none", nil, 0
end
if allowShip and bestIn and extPortalPos then
local portalDist = (myPos - extPortalPos).Magnitude + 40
local bestOutDist = bestOut and math.sqrt(bestOutDistSq) or math.huge
if not bestOut or (nearestFirst and portalDist < bestOutDist) then
return "enter_ship", nil, portalDist
end
end
if bestOut then
return "chest", bestOut, math.sqrt(bestOutDistSq)
end
return "none", nil, 0
end
function features.resetAllChestState()
runtime.allChestTarget = nil
runtime.allChestTargetPart = nil
runtime.allChestTargetPos = nil
runtime.allChestTargetSince = 0
runtime.allChestFastStatus = nil
if runtime.allChestPool then table.clear(runtime.allChestPool) end
runtime.allChestPoolAt = 0
end
function features.scanAllMapChest(_myHRP)
if cfg.autoChestStopSpecial then
local hasChalice = features.hasInventoryItem("God's Chalice")
local hasFist = features.hasInventoryItem("Fist of Darkness")
if hasChalice or hasFist then
local foundItem = hasChalice and "God's Chalice" or "Fist of Darkness"
cfg.autoChestAllMap = false
features.resetAllChestState()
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
return nil, nil, runtime.allChestFastStatus or "Auto Chest All | Dang quet ruong..."
end
function features.stepAutoChestFast(hrp, dt)
if not cfg.autoChestAllMap or not hrp or not hrp.Parent then return false end
local now = os.clock()
local myPos = hrp.Position
local allowShip = (cfg.autoChestHauntedShip ~= false)
local hasShip, extTouchPart, extSpawnPos, intTouchPart, intSpawnPos, shipIntPivot = getHauntedShipPortals()
local playerInShip = hasShip and isPosInHauntedShip(myPos, shipIntPivot)
local extPortalRef = (hasShip and allowShip) and (extTouchPart and extTouchPart.Position or extSpawnPos) or nil
if not runtime.allChestPool or #runtime.allChestPool == 0 or (now - (runtime.allChestPoolAt or 0)) >= 1.0 then
refreshAllChestPool(now, shipIntPivot)
end
local curObj = runtime.allChestTarget
if curObj then
local curPart = runtime.allChestTargetPart
local curDist = (curPart and curPart.Parent) and (myPos - curPart.Position).Magnitude or math.huge
local collected = (not curObj.Parent)
or (curObj:GetAttribute("IsDisabled") == true)
or (not (curPart and curPart.Parent))
or curDist <= 11.5
or (now - (runtime.allChestTargetSince or 0)) > 5.0
if collected then
if curPart and curPart.Parent and curDist <= 14 then
touchChestPart(hrp, curPart)
end
runtime.allTouchedChests[curObj] = now
runtime.allChestTarget = nil
runtime.allChestTargetPart = nil
runtime.allChestTargetPos = nil
runtime.allChestTargetSince = 0
stopActiveTween()
end
end
local mode, entry, dist = pickNextAllChest(myPos, now, playerInShip, extPortalRef, hasShip and allowShip)
if mode == "none" and (now - (runtime.allChestPoolAt or 0)) >= 0.25 then
refreshAllChestPool(now, shipIntPivot)
mode, entry, dist = pickNextAllChest(myPos, now, playerInShip, extPortalRef, hasShip and allowShip)
end
if mode == "enter_ship" then
local portalPos = (extTouchPart and extTouchPart.Position or extSpawnPos) + Vector3.new(0, 2, 0)
local pDist = (myPos - portalPos).Magnitude
if pDist <= 18 then
touchChestPart(hrp, extTouchPart)
if (now - (runtime.allChestPortalTryAt or 0)) >= 1.5 then
runtime.allChestPortalTryAt = now
local dest = intSpawnPos
task.spawn(function()
local commF = getCommF()
if commF then pcall(function() commF:InvokeServer("requestEntrance", dest) end) end
end)
end
end
stepMoveTowards(hrp, portalPos, cfg.tweenSpeed, dt, false)
runtime.allChestFastStatus = string.format("Auto Chest | Vao cong Haunted Ship (%dm)", math.floor(pDist))
return true
elseif mode == "exit_ship" then
local exitPos = (intTouchPart and intTouchPart.Position or intSpawnPos) + Vector3.new(0, 2, 0)
local eDist = (myPos - exitPos).Magnitude
if eDist <= 18 then
touchChestPart(hrp, intTouchPart)
if (now - (runtime.allChestPortalTryAt or 0)) >= 1.5 then
runtime.allChestPortalTryAt = now
local dest = extSpawnPos
task.spawn(function()
local commF = getCommF()
if commF then pcall(function() commF:InvokeServer("requestEntrance", dest) end) end
end)
end
end
stepMoveTowards(hrp, exitPos, cfg.tweenSpeed, dt, false)
runtime.allChestFastStatus = string.format("Auto Chest | Ra cong Haunted Ship (%dm)", math.floor(eDist))
return true
elseif mode == "chest" and entry and entry.part and entry.part.Parent then
if entry.obj ~= runtime.allChestTarget then
runtime.allChestTarget = entry.obj
runtime.allChestTargetPart = entry.part
runtime.allChestTargetPos = entry.part.Position
runtime.allChestTargetSince = now
end
local targetPos = entry.part.Position + Vector3.new(0, 1.5, 0)
local diff = targetPos - myPos
local curDist = diff.Magnitude
if cfg.autoChestAllStyle == "TP" and curDist <= 1500 then
if (now - (runtime.lastAllChestLoot or 0)) >= 0.35 then
stopActiveTween()
hrp.CFrame = CFrame.new(targetPos) * hrp.CFrame.Rotation
touchChestPart(hrp, entry.part)
runtime.allTouchedChests[entry.obj] = now
runtime.allChestTarget = nil
runtime.allChestTargetPart = nil
runtime.allChestTargetPos = nil
runtime.allChestTargetSince = 0
runtime.lastAllChestLoot = now
else
stepMoveTowards(hrp, targetPos, cfg.tweenSpeed, dt, false)
end
else
local burstDist = math.clamp(tonumber(cfg.autoChestBurstDist) or 100, 30, 250)
if curDist <= burstDist then
stopActiveTween()
if not state.noclipActive then setNoClip(true) end
ensureAntiGravity(hrp, true)
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
local burstSpeed = math.max((cfg.tweenSpeed or 300) * 4.5, 1600)
local step = burstSpeed * math.min(dt or 0.016, 0.05)
if curDist <= step + 8 then
hrp.CFrame = CFrame.new(targetPos) * hrp.CFrame.Rotation
touchChestPart(hrp, entry.part)
runtime.allTouchedChests[entry.obj] = now
runtime.allChestTarget = nil
runtime.allChestTargetPart = nil
runtime.allChestTargetPos = nil
runtime.allChestTargetSince = 0
else
hrp.CFrame = CFrame.new(myPos + diff.Unit * step) * hrp.CFrame.Rotation
end
else
stepMoveTowards(hrp, targetPos, cfg.tweenSpeed, dt, false)
end
end
runtime.allChestFastStatus = string.format(
"Auto Chest | %s (%dm)%s",
entry.obj.Name,
math.floor(dist),
playerInShip and " [Haunted Ship]" or ""
)
return true
end
runtime.allChestFastStatus = "Auto Chest | Da het ruong kha dung, dang cho spawn..."
return false
end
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
local RANGED_SKILL_KEYMAP = {
Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F,
}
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
local anyKey = false
for kName, kEnum in pairs(RANGED_SKILL_KEYMAP) do
if cfg.autoSkillKeys[kName] then
anyKey = true
Hub.castSkillNative(kEnum, 0.06)
end
end
if not anyKey then
Hub.castSkillNative(Enum.KeyCode.Z, 0.06)
Hub.castSkillNative(Enum.KeyCode.X, 0.06)
Hub.castSkillNative(Enum.KeyCode.C, 0.06)
end
end
function uiRefs.updateFarmStatus()
if not uiRefs.farmStatusPara then return end
if Window and Window.Minimized then return end
if uiRefs.activeTabIndex ~= 4 then return end
local text = "Dang nghi (Idle)"
local activeIsland = (cfg.islandTweenEnabled["Mirage Island"] and "Mirage Island")
or (cfg.islandTweenEnabled["Kitsune Island"] and "Kitsune Island")
or (cfg.islandTweenEnabled["Prehistoric Island"] and "Prehistoric Island")
or nil
if runtime.winterGachaOverrideActive and runtime.winterGachaStatus then
text = runtime.winterGachaStatus
elseif runtime.presentDropOverrideActive and runtime.presentDropStatus then
text = runtime.presentDropStatus
elseif activeIsland then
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
function Hub.syncDungeonLoop()
if not cfg.autoDungeonEnabled then
runtime.autoDungeonTarget = nil
return
end
if runtime.dungeonLoopRunning then return end
runtime.dungeonLoopRunning = true
task.spawn(function()
local lastPortalSpamAt = 0
while state.alive and cfg.autoDungeonEnabled do
pcall(function()
local c = getChar()
local myHRP = getHRP(c)
if not myHRP then return end
local dungeonMap = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Dungeon")
local enemies = (workspace:FindFirstChild("Enemies") and workspace.Enemies:GetChildren()) or {}
local function spamAllPortals()
if not dungeonMap or not firetouchinterest then return end
local nowP = os.clock()
if (nowP - lastPortalSpamAt) < 1.0 then return end
lastPortalSpamAt = nowP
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
if d < nearestDist then nearestDist = d; bestModel = e end
if isPriority then break end
end
end
end
runtime.autoDungeonTarget = bestModel
if not bestModel then spamAllPortals() end
end)
task.wait(0.15)
end
runtime.autoDungeonTarget = nil
runtime.dungeonLoopRunning = false
end)
end
function uiRefs.stopAllFarm()
local offKeys = {
"autoEliteBossEnabled", "autoQuestEliteEnabled", "autoBossEnabled", "autoLawRaidEnabled", "autoFarmBonesEnabled",
"autoEctoplasmEnabled", "autoKatakuriEnabled", "autoRaidEnabled", "autoDungeonEnabled",
"autoChestMirage", "autoMaterialEnabled", "autoChestAllMap", "autoKitsuneEmberEnabled",
"autoPrehistoricEnabled", "autoIndraEnabled", "autoSoulReaperEnabled", "autoTyrantEnabled",
"autoDragonHunterEnabled", "autoYamaPullEnabled", "autoTushitaEnabled", "autoCdkHelperEnabled",
"autoSoulGuitarEnabled", "autoRaceV2Enabled", "autoRaceV3QuestEnabled", "autoMirageGearEnabled",
"autoSeaEventEnabled", "autoSharkAnchorEnabled", "autoBerryEnabled",
"autoPirateRaidEnabled", "autoFactoryEnabled", "autoTrialV4Enabled",
"autoBlazeEmberEnabled", "autoDracoFireFlowerEnabled", "autoDojoTrainerEnabled", "autoDragonTalonV2Enabled", "autoDracoUpgradeEnabled",
"autoGrabFruitEnabled", "autoBossSwordEnabled", "autoFishingEnabled",
"autoFarmCandyEnabled", "autoPresentDropEnabled", "autoWinterGachaEnabled", "autoDeliverGiftsEnabled", "autoSummonKrampusEnabled", "autoKillKrampusEnabled",
}
for i = 1, #offKeys do cfg[offKeys[i]] = false end
for k in pairs(cfg.islandTweenEnabled) do cfg.islandTweenEnabled[k] = false end
runtime.autoEliteTarget = nil
runtime.lastEliteMissingTime = 0
runtime.extMoveModel = nil
runtime.extMovePos = nil
runtime.extStatusLabel = nil
runtime.seaEventTargetActive = false
if runtime.seaEventBoatDriving and Hub.releaseBoat then
Hub.releaseBoat()
runtime.seaEventBoatDriving = false
end
if features.syncBlazeEmberConn then features.syncBlazeEmberConn() end
if features.syncDracoFireFlowerConn then features.syncDracoFireFlowerConn() end
if features.syncFishingConn then features.syncFishingConn() end
if features.stopSmartTeleport then features.stopSmartTeleport() end
if features.resetAllChestState then features.resetAllChestState() end
runtime.autoBossTarget = nil
runtime.cachedLawBtn = nil
runtime.cachedLawBtnPart = nil
runtime.lastLawSummonAt = 0
runtime.autoBoneTarget = nil
runtime.autoEctoplasmTarget = nil
runtime.autoKatakuriTarget = nil
runtime.farmPatrolPos = nil
runtime.farmPatrolLabel = nil
runtime.autoRaidTarget = nil
runtime.autoDungeonTarget = nil
if features.resetCandyState then features.resetCandyState() end
if features.resetPresentDropState then features.resetPresentDropState() end
if features.resetWinterGachaState then features.resetWinterGachaState() end
runtime.autoChimneyTarget = nil
runtime.autoChimneyArrivedAt = 0
runtime.chestTarget = nil
runtime.chestTargetSince = 0
runtime.lastBossDeadTime = 0
runtime.raidIslandEmptySince = 0
runtime.raidLaneX = nil
table.clear(runtime.clearedRaidIslands)
table.clear(runtime.cachedSpawnEntries)
runtime.lastSpawnCacheAt = 0
runtime.cachedKitsuneIsland = nil
runtime.cachedKitsuneShrine = nil
table.clear(runtime.cachedKitsuneEmbers)
runtime.cachedPrehistoricIsland = nil
table.clear(runtime.cachedPrehistoricEggs)
table.clear(runtime.cachedPrehistoricPrompts)
runtime.cachedBlueGearIsland = nil
runtime.cachedBlueGearPart = nil
runtime.cachedMirageHighPart = nil
runtime.autoCandyActiveMob = nil
releaseAllBroughtMobs()
local prevSync = uiRefs.syncing
uiRefs.syncing = true
local stopToggleKeys = {
"autoEliteBossToggle", "autoQuestEliteToggle", "autoBossToggle", "autoLawRaidToggle", "autoFarmBonesToggle", "autoEctoplasmToggle",
"autoKatakuriToggle", "autoRaidToggle", "autoDungeonToggle", "autoChestMirageToggle",
"autoMaterialToggle", "autoChestAllToggle", "autoKitsuneToggle", "autoPrehistoricToggle",
"autoIndraToggle", "autoSoulReaperToggle", "autoTyrantToggle", "autoDragonHunterToggle",
"autoYamaToggle", "autoTushitaToggle", "autoCdkToggle", "autoSoulGuitarToggle",
"autoRaceV2Toggle", "autoRaceV3Toggle", "autoMirageGearToggle",
"autoSeaEventToggle", "autoSharkAnchorToggle", "autoBerryToggle",
"autoPirateRaidToggle", "autoFactoryToggle", "autoTrialV4Toggle",
"autoBlazeEmberToggle", "autoDracoFireFlowerToggle", "autoDojoTrainerToggle", "autoDragonTalonV2Toggle", "autoDracoUpgradeToggle",
"autoGrabFruitToggle", "autoBossSwordToggle", "autoFishingToggle",
"autoFarmCandyToggle", "autoPresentDropToggle", "autoWinterGachaToggle", "autoDeliverGiftsToggle", "autoSummonKrampusToggle", "autoKillKrampusToggle",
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
end
do
local notify = Hub.notify
local findIsland = Hub.findIsland
local clearBillboardMap = Hub.clearBillboardMap
local createLabelBillboard = Hub.createLabelBillboard
local espMetaByBB = Hub.espMetaByBB
local getActiveQuestText = Hub.getActiveQuestText
local refreshEliteProgress = Hub.refreshEliteProgress
local function disconnectField(key)
if runtime[key] then
pcall(function() runtime[key]:Disconnect() end)
runtime[key] = nil
end
end
local function classifyKitsuneDesc(ch)
if ch:IsA("BasePart") or ch:IsA("Model") then
local n = ch.Name:lower()
if n:find("azureember") or n:find("embertemplate") or n:find("blueember") then
table.insert(runtime.cachedKitsuneEmbers, ch)
elseif not runtime.cachedKitsuneShrine and (ch.Name == "ShrineActive" or ch.Name == "KitsuneStatue") then
runtime.cachedKitsuneShrine = ch
end
end
end
function features.scanKitsuneShrine(myHRP)
local kit = runtime.kitsune or findIsland("Kitsune Island")
if not kit then
disconnectField("kitsuneDescConn")
runtime.cachedKitsuneIsland = nil
runtime.cachedKitsuneShrine = nil
table.clear(runtime.cachedKitsuneEmbers)
return nil, nil, "Kitsune Shrine | Dang cho Kitsune Island..."
end
if runtime.cachedKitsuneIsland ~= kit then
disconnectField("kitsuneDescConn")
runtime.cachedKitsuneIsland = kit
runtime.lastKitsuneScanAt = os.clock()
table.clear(runtime.cachedKitsuneEmbers)
runtime.cachedKitsuneShrine = nil
for _, ch in ipairs(kit:GetDescendants()) do
classifyKitsuneDesc(ch)
end
runtime.kitsuneDescConn = kit.DescendantAdded:Connect(function(ch)
if state.alive and runtime.cachedKitsuneIsland == kit then
classifyKitsuneDesc(ch)
end
end)
end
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
local function classifyPrehistoricDesc(d)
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
function features.scanPrehistoric(myHRP)
local pre = runtime.prehistoric or findIsland("Prehistoric Island")
if not pre then
disconnectField("prehistoricDescConn")
runtime.cachedPrehistoricIsland = nil
table.clear(runtime.cachedPrehistoricEggs)
table.clear(runtime.cachedPrehistoricPrompts)
return nil, nil, "Prehistoric | Dang cho Prehistoric Island..."
end
if runtime.cachedPrehistoricIsland ~= pre then
disconnectField("prehistoricDescConn")
runtime.cachedPrehistoricIsland = pre
runtime.lastPrehistoricScanAt = os.clock()
table.clear(runtime.cachedPrehistoricEggs)
table.clear(runtime.cachedPrehistoricPrompts)
for _, d in ipairs(pre:GetDescendants()) do
classifyPrehistoricDesc(d)
end
runtime.prehistoricDescConn = pre.DescendantAdded:Connect(function(d)
if state.alive and runtime.cachedPrehistoricIsland == pre then
classifyPrehistoricDesc(d)
end
end)
end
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
local LAW_LAB_FALLBACK_POS = Vector3.new(-5545, 225, -5937)
local cachedLawStandPos = nil
local function isOrderBossName(name)
return type(name) == "string" and (name == "Order" or name:find("Order [", 1, true) ~= nil)
end
local function getLawMicrochipTool()
local c = player.Character
if c then
for _, ch in ipairs(c:GetChildren()) do
if ch:IsA("Tool") and ch.Name == "Microchip" then return ch end
end
end
local bp = player:FindFirstChildOfClass("Backpack")
if bp then
for _, ch in ipairs(bp:GetChildren()) do
if ch:IsA("Tool") and ch.Name == "Microchip" then return ch end
end
end
return nil
end
local function getLawFragments()
local data = player:FindFirstChild("Data")
local fr = data and data:FindFirstChild("Fragments")
return (fr and tonumber(fr.Value)) or nil
end
local function resolveLawStandPos(rsModel, mainPart)
local mr = rsModel and rsModel:FindFirstChild("MainRaid")
if mr then
local col = mr:FindFirstChild("Color")
if col and col:IsA("BasePart") then
return Vector3.new(col.Position.X, col.Position.Y - 4.5, col.Position.Z)
end
local okBB, cf, sz = pcall(function() return mr:GetBoundingBox() end)
if okBB and cf and sz then
return Vector3.new(cf.Position.X, cf.Position.Y - sz.Y * 0.5 + 4, cf.Position.Z)
end
end
return mainPart and (mainPart.Position + Vector3.new(0, 3, 0)) or LAW_LAB_FALLBACK_POS
end
local function findLawRaidButton(circleIsland)
local cachedBtn = runtime.cachedLawBtn
local cachedPart = runtime.cachedLawBtnPart
if cachedBtn and cachedBtn.Parent and cachedPart and cachedPart.Parent then
return cachedBtn, cachedPart, cachedLawStandPos or (cachedPart.Position + Vector3.new(0, 3, 0))
end
runtime.cachedLawBtn = nil
runtime.cachedLawBtnPart = nil
cachedLawStandPos = nil
if not circleIsland then return nil, nil, nil end
local rs1 = circleIsland:FindFirstChild("RaidSummon")
if not rs1 then return nil, nil, nil end
local btnModel = rs1:FindFirstChild("Button")
local mainPart = btnModel and btnModel:FindFirstChild("Main")
local foundBtn = mainPart and (mainPart:FindFirstChildOfClass("ClickDetector") or mainPart:FindFirstChildOfClass("ProximityPrompt"))
if foundBtn and mainPart then
cachedLawStandPos = resolveLawStandPos(rs1, mainPart)
runtime.cachedLawBtn = foundBtn
runtime.cachedLawBtnPart = mainPart
return foundBtn, mainPart, cachedLawStandPos
end
local now = os.clock()
if (now - (runtime.lastLawBtnScanAt or 0)) >= 2.0 then
runtime.lastLawBtnScanAt = now
local alt = rs1:FindFirstChildWhichIsA("ClickDetector", true)
or rs1:FindFirstChildWhichIsA("ProximityPrompt", true)
if alt then
local p = alt.Parent
if p and not p:IsA("BasePart") then p = resolvePart(p) end
if p and p:IsA("BasePart") then
cachedLawStandPos = resolveLawStandPos(rs1, p)
runtime.cachedLawBtn = alt
runtime.cachedLawBtnPart = p
return alt, p, cachedLawStandPos
end
end
end
return nil, nil, resolveLawStandPos(rs1, nil)
end
local function hasCoreBrainItem()
local c = player.Character
if c then
for _, ch in ipairs(c:GetChildren()) do
if ch:IsA("Tool") and (ch.Name == "Core Brain" or ch.Name:find("Core Brain", 1, true) ~= nil) then
return true
end
end
end
local bp = player:FindFirstChildOfClass("Backpack")
if bp then
for _, ch in ipairs(bp:GetChildren()) do
if ch:IsA("Tool") and (ch.Name == "Core Brain" or ch.Name:find("Core Brain", 1, true) ~= nil) then
return true
end
end
end
return (features.hasInventoryItem and features.hasInventoryItem("Core Brain")) or false
end
function features.scanLawRaid(myHRP)
if cfg.autoLawStopCoreBrain and hasCoreBrainItem() then
cfg.autoLawRaidEnabled = false
runtime.cachedLawBtn = nil
runtime.cachedLawBtnPart = nil
runtime.lastLawSummonAt = 0
if uiRefs.autoLawRaidToggle then
local prev = uiRefs.syncing
uiRefs.syncing = true
uiRefs.autoLawRaidToggle:Set(false)
uiRefs.syncing = prev
end
if cfgMgr and cfgMgr.scheduleSave then cfgMgr.scheduleSave() end
uiRefs.updateFarmStatus()
notify("Auto Law STOP!", "Da nhan duoc Core Brain! Tu dong dung Auto Law Raid de giu do!", nil, 6)
return nil, nil, nil
end
local map = workspace:FindFirstChild("Map")
local circleIsland = map and map:FindFirstChild("CircleIsland")
local wo = workspace:FindFirstChild("_WorldOrigin")
local locs = wo and wo:FindFirstChild("Locations")
local isSea2 = (Lighting:GetAttribute("MAP") == "Sea2")
or (circleIsland ~= nil)
or (locs and (locs:FindFirstChild("Hot and Cold") ~= nil or locs:FindFirstChild("Hot  and Cold") ~= nil))
if not isSea2 then
return nil, nil, "Auto Law | Chi hoat dong o Sea 2 (Hot and Cold)"
end
local enemies = workspace:FindFirstChild("Enemies")
if enemies then
for _, e in ipairs(enemies:GetChildren()) do
if isOrderBossName(e.Name) then
local eHRP = e:FindFirstChild("HumanoidRootPart")
local eHum = e:FindFirstChildOfClass("Humanoid")
if eHRP and eHum and eHum.Health > 0 then
return e, nil, "Auto Law | Dang danh " .. e.Name
end
end
end
end
for _, obj in ipairs(ReplicatedStorage:GetChildren()) do
if isOrderBossName(obj.Name) then
local op = getInstancePos(obj)
if op then
return nil, op + Vector3.new(0, 15, 0), "Auto Law | Bay toi boss Order (Law)"
end
end
end
local lawBtn, lawBtnPart, standPos = findLawRaidButton(circleIsland)
local roomPos = standPos or LAW_LAB_FALLBACK_POS
local now = os.clock()
local chip = getLawMicrochipTool()
if not chip and (now - (runtime.lastLawSummonAt or 0)) < 6.0 then
return nil, roomPos, "Auto Law | Dang cho boss Order (Law) xuat hien..."
end
if chip then
local dist = (myHRP.Position - roomPos).Magnitude
local btnOk = (not lawBtnPart) or (myHRP.Position - lawBtnPart.Position).Magnitude <= 30
if dist > 14 or not btnOk then
return nil, roomPos, string.format("Auto Law | Bay vao phong kich hoat Law (%dm)", math.floor(dist))
end
if chip.Parent ~= getChar() then
pcall(function()
local hum = getHum()
if hum then hum:EquipTool(chip) end
end)
end
if (now - (runtime.lastLawSummonAt or 0)) >= 2.5 then
runtime.lastLawSummonAt = now
if lawBtn and lawBtn:IsA("ClickDetector") and type(fireclickdetector) == "function" then
pcall(fireclickdetector, lawBtn)
elseif lawBtn and lawBtn:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
pcall(fireproximityprompt, lawBtn)
elseif lawBtnPart then
features.triggerPromptOn(lawBtnPart)
end
end
return nil, roomPos, "Auto Law | Kich hoat nut mo phong Law..."
end
local frags = getLawFragments()
if frags ~= nil and frags < 1000 then
return nil, nil, string.format("Auto Law | Thieu Fragments de mua Microchip (%d/1000)", math.floor(frags))
end
if not runtime.lawBuyBusy and (now - (runtime.lastLawBuyAt or 0)) >= 4.0 then
runtime.lawBuyBusy = true
runtime.lastLawBuyAt = now
task.spawn(function()
pcall(function()
local commF = getCommF()
if commF then
pcall(function() commF:InvokeServer("BlackbeardReward", "Microchip", "1") end)
pcall(function() commF:InvokeServer("BlackbeardReward", "Microchip", "2") end)
end
end)
runtime.lawBuyBusy = false
end)
end
return nil, roomPos, "Auto Law | Dang mua Microchip (1000 Frag) & bay vao phong..."
end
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
function features.scanDragonHunter(myHRP)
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
if isFullMoon and (myHRP.Position - gravePos).Magnitude <= 35 and os.clock() - (runtime.lastCdkTry or 0) >= 4 then
runtime.lastCdkTry = os.clock()
local commF = getCommF()
if commF then
pcall(function() commF:InvokeServer("gravestoneEvent", 2) end)
pcall(function() commF:InvokeServer("gravestoneEvent", 2, true) end)
end
end
local zombie = features.findMobFromList(myHRP, { "Living Zombie" }, false)
if zombie and (myHRP.Position - gravePos).Magnitude < 1200 then
return zombie, nil, "Soul Guitar | Gom & diet Living Zombie"
end
if isFullMoon then
return nil, gravePos + Vector3.new(0, 6, 0), "Soul Guitar | FULL MOON -> Cau nguyen tai Gravestone"
end
return nil, nil, "Soul Guitar | Cho Full Moon (" .. moonStr .. ")"
end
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
local function classifyMirageDesc(d)
if d:IsA("BasePart") then
if d.Name == "Gear" or d.Name:lower():find("bluegear") then
table.insert(runtime.cachedMirageGearCandidates, d)
elseif not runtime.cachedMirageHighPart and d.Name == "HighestPoint" then
runtime.cachedMirageHighPart = d
end
elseif not runtime.cachedMirageHighPart and d.Name == "HighestPoint" then
runtime.cachedMirageHighPart = d
end
end
function features.findMirageBlueGear()
local mir = runtime.mirage or findIsland("Mirage Island")
if not mir then
disconnectField("mirageDescConn")
runtime.cachedBlueGearIsland = nil
runtime.cachedBlueGearPart = nil
runtime.cachedMirageHighPart = nil
table.clear(runtime.cachedMirageGearCandidates)
return nil
end
if runtime.cachedBlueGearIsland ~= mir then
disconnectField("mirageDescConn")
runtime.cachedBlueGearIsland = mir
runtime.cachedBlueGearPart = nil
runtime.cachedMirageHighPart = nil
runtime.lastBlueGearScanAt = os.clock()
table.clear(runtime.cachedMirageGearCandidates)
for _, d in ipairs(mir:GetDescendants()) do
classifyMirageDesc(d)
end
runtime.mirageDescConn = mir.DescendantAdded:Connect(function(d)
if state.alive and runtime.cachedBlueGearIsland == mir then
classifyMirageDesc(d)
end
end)
end
local cached = runtime.cachedBlueGearPart
if cached and cached.Parent and cached:IsDescendantOf(mir) and cached.Transparency < 0.99 then
return cached
end
runtime.cachedBlueGearPart = nil
local cands = runtime.cachedMirageGearCandidates
for i = #cands, 1, -1 do
local p = cands[i]
if p and p.Parent then
if p.Transparency < 0.99 then
runtime.cachedBlueGearPart = p
return p
end
else
table.remove(cands, i)
end
end
return nil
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
function features.syncBlazeEmberConn()
local want = (cfg.autoBlazeEmberEnabled == true)
if want and not runtime.blazeEmberConn then
local rem = features.getNetRemote("RE/DragonDojoEmber")
if rem and rem:IsA("RemoteEvent") then
runtime.blazeEmberConn = rem.OnClientEvent:Connect(function(payload)
if not state.alive then return end
if type(payload) == "table" and payload.Context == "SpawnEmber" and type(payload.Embers) == "table" then
local q = runtime.blazeEmberQueue
local exp = os.clock() + 35
for _, cf in ipairs(payload.Embers) do
local pos = (typeof(cf) == "CFrame") and cf.Position or ((typeof(cf) == "Vector3") and cf or nil)
if pos then
if #q >= 64 then table.remove(q, 1) end
table.insert(q, { pos = pos, expires = exp })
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
local DRACO_FIRE_FLOWER_MESH = "rbxassetid://140183986630882"
local function isFireFlowerInstance(obj)
if not obj or not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end
local chars = workspace:FindFirstChild("Characters")
local enemies = workspace:FindFirstChild("Enemies")
if (chars and obj:IsDescendantOf(chars)) or (enemies and obj:IsDescendantOf(enemies)) then
return false
end
local low = obj.Name:lower()
if low:find("plainflower", 1, true) or low:find("frost", 1, true) then
return false
end
if low == "fireflower" or low == "fire flower" or low == "dracofireflower"
or low:find("fireflower", 1, true) ~= nil
or low:find("fire flower", 1, true) ~= nil then
return true
end
if obj:IsA("MeshPart") and obj.MeshId == DRACO_FIRE_FLOWER_MESH then
return true
end
if obj:IsA("Model") then
local prim = obj.PrimaryPart
if prim and prim:IsA("MeshPart") and prim.MeshId == DRACO_FIRE_FLOWER_MESH then
return true
end
for _, ch in ipairs(obj:GetChildren()) do
if ch:IsA("MeshPart") and (ch.MeshId == DRACO_FIRE_FLOWER_MESH or ch.Name == "DracoFireFlower") then
return true
end
end
end
return false
end
local function scanFireFlowerContainers(tracked)
local pg = player:FindFirstChildOfClass("PlayerGui")
local roots = {
workspace,
workspace:FindFirstChild("_WorldOrigin"),
pg and pg:FindFirstChild("WorldDrops") or nil,
}
for i = 1, 3 do
local root = roots[i]
if root then
for _, ch in ipairs(root:GetChildren()) do
if isFireFlowerInstance(ch) then
tracked[ch] = true
end
end
end
end
end
function features.syncDracoFireFlowerConn()
if state.alive and cfg.autoDracoFireFlowerEnabled then
if not runtime.fireFlowerWsConn then
scanFireFlowerContainers(runtime.fireFlowerTracked)
runtime.lastFireFlowerScanAt = os.clock()
runtime.fireFlowerWsConn = workspace.ChildAdded:Connect(function(ch)
if state.alive and cfg.autoDracoFireFlowerEnabled and isFireFlowerInstance(ch) then
runtime.fireFlowerTracked[ch] = true
end
end)
end
if not runtime.fireFlowerFxConn then
local effMod = ReplicatedStorage:FindFirstChild("Effect")
local bindable = effMod and effMod:FindFirstChild("Bindable")
if bindable and bindable:IsA("BindableEvent") then
runtime.fireFlowerFxConn = bindable.Event:Connect(function(action, mod, entries, meta)
if not state.alive or not cfg.autoDracoFireFlowerEnabled then return end
if action ~= "spawn" then return end
local isFireFx = (typeof(mod) == "Instance" and mod.Name == "FireFlowerSpawn")
or (type(meta) == "table" and type(meta.Name) == "string" and meta.Name:find("FireFlowerSpawn", 1, true) ~= nil)
if isFireFx and type(entries) == "table" and typeof(entries.CFrame) == "CFrame" then
local q = runtime.fireFlowerQueue
if #q >= 20 then
table.remove(q, 1)
end
table.insert(q, {
pos = entries.CFrame.Position,
expires = os.clock() + 90,
})
end
end)
end
end
else
if runtime.fireFlowerWsConn then
pcall(function() runtime.fireFlowerWsConn:Disconnect() end)
runtime.fireFlowerWsConn = nil
end
if runtime.fireFlowerFxConn then
pcall(function() runtime.fireFlowerFxConn:Disconnect() end)
runtime.fireFlowerFxConn = nil
end
table.clear(runtime.fireFlowerQueue)
table.clear(runtime.fireFlowerTracked)
end
end
function features.scanDracoFireFlower(myHRP)
features.syncDracoFireFlowerConn()
local now = os.clock()
local tracked = runtime.fireFlowerTracked
if (now - (runtime.lastFireFlowerScanAt or 0)) >= 1.5 then
runtime.lastFireFlowerScanAt = now
scanFireFlowerContainers(tracked)
end
local bestPos, bestDist = nil, math.huge
local bestObj, bestBush, bestParentName, bestAttrKey, bestQIdx = nil, nil, nil, nil, nil
local worldPositions = {}
for obj in pairs(tracked) do
if not obj or not obj.Parent then
tracked[obj] = nil
else
local bp = resolvePart(obj)
if bp and bp.Parent and bp.Transparency < 1 then
local pos = bp.Position
table.insert(worldPositions, pos)
local d = (myHRP.Position - pos).Magnitude
if d < bestDist then
bestDist = d
bestPos = pos
bestObj = obj
bestBush = nil
bestParentName = nil
bestAttrKey = nil
bestQIdx = nil
end
end
end
end
for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
local parentModel = bush and bush.Parent
if parentModel then
local bushCF = parentModel:GetAttribute("CFrame")
for attrKey, attrVal in pairs(bush:GetAttributes()) do
if type(attrKey) == "string" and attrKey:sub(1, 12) == "_BerryCFrame"
and type(attrVal) == "string" then
local lowVal = attrVal:lower()
if lowVal:find("fireflower", 1, true) or lowVal:find("fire flower", 1, true) then
local pos = nil
if typeof(bushCF) == "CFrame" then
local localOff = parentModel:GetAttribute(attrKey)
pos = (typeof(localOff) == "CFrame") and bushCF:ToWorldSpace(localOff).Position or bushCF.Position
end
if not pos then pos = getInstancePos(parentModel) end
if pos then
table.insert(worldPositions, pos)
local d = (myHRP.Position - pos).Magnitude
if d < bestDist then
bestDist = d
bestPos = pos
bestObj = nil
bestBush = bush
bestParentName = parentModel.Name
bestAttrKey = attrKey
bestQIdx = nil
end
end
end
end
end
end
end
local q = runtime.fireFlowerQueue
for i = #q, 1, -1 do
local entry = q[i]
if not entry or now > (entry.expires or 0) then
table.remove(q, i)
else
local dup = false
for j = 1, #worldPositions do
if (worldPositions[j] - entry.pos).Magnitude <= 12 then
dup = true
break
end
end
if not dup then
local d = (myHRP.Position - entry.pos).Magnitude
if d < bestDist then
bestDist = d
bestPos = entry.pos
bestObj = nil
bestBush = nil
bestParentName = nil
bestAttrKey = nil
bestQIdx = i
end
end
end
end
if bestPos then
if cfg.dracoFireFlowerStyle == "TP" and bestDist <= 1500 and (now - (runtime.lastFireFlowerTp or 0)) >= 0.45 then
runtime.lastFireFlowerTp = now
myHRP.CFrame = CFrame.new(bestPos + Vector3.new(0, 2, 0))
bestDist = 0
end
if bestDist <= 16 then
if bestBush then
if not runtime.fireFlowerClaimBusy then
runtime.fireFlowerClaimBusy = true
local pName, aKey, bInst = bestParentName, bestAttrKey, bestBush
task.spawn(function()
pcall(function()
local claimRF = features.getNetWrapper("RF", "ClaimBerry")
if claimRF then
pcall(function() claimRF:InvokeServer(pName, aKey) end)
end
features.triggerPromptOn(bInst)
end)
runtime.fireFlowerClaimBusy = false
end)
end
elseif bestObj then
features.triggerPromptOn(bestObj)
if type(firetouchinterest) == "function" then
local bp = resolvePart(bestObj)
if bp and bp.Parent then
pcall(function()
firetouchinterest(myHRP, bp, 0)
firetouchinterest(myHRP, bp, 1)
end)
end
end
end
if bestQIdx and bestDist <= 10 then
table.remove(q, bestQIdx)
end
end
return nil, bestPos + Vector3.new(0, 2, 0), string.format("Draco Hoa Lua | Nhat Fire Flower (%dm)", math.floor(bestDist))
end
return nil, nil, nil
end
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
if activeRace == "Cyborg" then
return nil, activeCenter + Vector3.new(0, 130, 0), "Trial V4 (Cyborg) | Bay cao ne bom an toan"
end
local now = os.clock()
if runtime.cachedTrialGoalRace == activeRace and (now - (runtime.lastTrialGoalScanAt or 0)) < 3.0 then
if runtime.cachedTrialGoalPos and (myHRP.Position - runtime.cachedTrialGoalPos).Magnitude > 12 then
return nil, runtime.cachedTrialGoalPos + Vector3.new(0, 3, 0), "Trial V4 (" .. activeRace .. ") | Bay ve dich!"
elseif not runtime.cachedTrialGoalPos then
return nil, activeCenter + Vector3.new(0, 35, 0), "Trial V4 (" .. activeRace .. ") | Dang trong phong Trial"
end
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
local cachedCandyClaimRemote = nil
local function getCandyClaimRemote()
if cachedCandyClaimRemote and cachedCandyClaimRemote.Parent then
return cachedCandyClaimRemote
end
local rem = ReplicatedStorage:FindFirstChild("Remotes")
local ev = rem and rem:FindFirstChild("HalloweenEvent")
if ev and ev:IsA("RemoteEvent") then
cachedCandyClaimRemote = ev
return ev
end
cachedCandyClaimRemote = nil
return nil
end
function features.resetCandyState()
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxSince = 0
runtime.autoCandyBoxArrivedAt = 0
runtime.autoCandyBoxLastHits = -1
runtime.autoCandyBoxLastPos = nil
runtime.autoCandyLastMobBoxPos = nil
runtime.autoCandyWaitMobUntil = 0
runtime.autoCandyPostBreakUntil = 0
runtime.autoCandyPostBreakPos = nil
runtime.autoCandyActiveMob = nil
runtime.autoCandyActiveMobPos = nil
runtime.autoCandyEmptySince = 0
if runtime.autoCandySpillCache then table.clear(runtime.autoCandySpillCache) end
if runtime.autoCandySpillFirstNear then table.clear(runtime.autoCandySpillFirstNear) end
if runtime.autoCandySpillLastClaim then table.clear(runtime.autoCandySpillLastClaim) end
if runtime.autoCandySkipSpills then table.clear(runtime.autoCandySkipSpills) end
end
local function getGiftBoxPartAndPos(box)
if not box or not box.Parent then return nil, nil end
local p = box.PrimaryPart or box:FindFirstChild("Core")
if not p then
local rig = box:FindFirstChild("GiftBox")
p = (rig and rig:FindFirstChild("BoxBody")) or box:FindFirstChildWhichIsA("BasePart", true)
end
if p and p:IsA("BasePart") then
return p, p.Position
end
return nil, nil
end
local function findGiftBoxHitPart(box)
if not box or not box.Parent then return nil end
local rig = box:FindFirstChild("GiftBox")
local body = rig and rig:FindFirstChild("BoxBody")
if body and body:IsA("BasePart") and CollectionService:HasTag(body, "M1HitRegistry") then
return body
end
for _, d in ipairs(box:GetDescendants()) do
if d:IsA("BasePart") and CollectionService:HasTag(d, "M1HitRegistry") then
return d
end
end
return (body and body:IsA("BasePart") and body) or box.PrimaryPart or box:FindFirstChild("Core")
end
local function equipCandyHitWeapon()
local c = getChar()
if c then
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and (t.ToolTip == "Melee" or t.ToolTip == "Sword") then
return t
end
end
end
if Hub.equipToolByType then
return Hub.equipToolByType("Melee") or Hub.equipToolByType("Sword") or Hub.equipToolByType(cfg.autoEquipType)
end
return nil
end
function features.hitGiftBox(box)
local now = os.clock()
if (now - (runtime.autoCandyLastHitAt or 0)) < 0.12 then return end
local hitPart = findGiftBoxHitPart(box)
if not hitPart then return end
equipCandyHitWeapon()
if Hub.sendSingleHit then
if Hub.sendSingleHit(hitPart, 0) then
runtime.autoCandyLastHitAt = now
end
return
end
if not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent) then
if Hub.refreshCombatRemotes then Hub.refreshCombatRemotes(true) end
end
if runtime.attackRemoteDirect and runtime.hitRemoteDirect then
pcall(function()
runtime.attackRemoteDirect:FireServer(0)
runtime.hitRemoteDirect:FireServer(hitPart)
end)
runtime.autoCandyLastHitAt = now
end
end
function features.hitCandyMobFallback(mob)
if cfg.auraEnabled or cfg.auraFruitEnabled then return end
local now = os.clock()
if (now - (runtime.autoCandyLastHitAt or 0)) < 0.15 then return end
local mobPart = mob and (mob:FindFirstChild("Head") or mob:FindFirstChild("HumanoidRootPart") or mob:FindFirstChildWhichIsA("BasePart"))
if not mobPart then return end
equipCandyHitWeapon()
if Hub.sendSingleHit then
if Hub.sendSingleHit(mobPart, 0.45) then
runtime.autoCandyLastHitAt = now
end
return
end
if not (runtime.attackRemoteDirect and runtime.attackRemoteDirect.Parent and runtime.hitRemoteDirect and runtime.hitRemoteDirect.Parent) then
if Hub.refreshCombatRemotes then Hub.refreshCombatRemotes(true) end
end
if runtime.attackRemoteDirect and runtime.hitRemoteDirect then
pcall(function()
runtime.attackRemoteDirect:FireServer(0.45)
runtime.hitRemoteDirect:FireServer(mobPart, {})
end)
runtime.autoCandyLastHitAt = now
end
end
function features.stepCandyFast(myHRP)
local now = os.clock()
local myPos = myHRP.Position
local spillCache = runtime.autoCandySpillCache
if spillCache and #spillCache > 0 then
local claimRemote = getCandyClaimRemote()
if claimRemote then
local lastClaimMap = runtime.autoCandySpillLastClaim
for i = 1, #spillCache do
local entry = spillCache[i]
if entry.folder and entry.folder.Parent and (myPos - entry.pos).Magnitude <= 6.8 then
if (now - (lastClaimMap[entry.key] or 0)) >= 0.12 then
lastClaimMap[entry.key] = now
pcall(function()
claimRemote:FireServer("CandySpillClaim", entry.name, entry.idx)
end)
end
end
end
end
end
local trackedBox = runtime.autoCandyTargetBox
if trackedBox and trackedBox.Parent and trackedBox:GetAttribute("GiftBoxState") ~= "Broken" then
local boxPos = runtime.autoCandyBoxLastPos
if boxPos and (myPos - boxPos).Magnitude <= 16 then
features.hitGiftBox(trackedBox)
return
end
end
local activeMob = runtime.autoCandyActiveMob
if activeMob and activeMob.Parent then
local mHRP = activeMob:FindFirstChild("HumanoidRootPart")
local mHum = activeMob:FindFirstChildOfClass("Humanoid")
if mHRP and mHum and mHum.Health > 0 and (myPos - mHRP.Position).Magnitude <= 65 then
features.hitCandyMobFallback(activeMob)
end
end
end
function features.scanCandyFarm(myHRP)
local now = os.clock()
local myPos = myHRP.Position
local tracked = runtime.autoCandyTargetBox
if tracked then
local broken = (not tracked.Parent) or (tracked:GetAttribute("GiftBoxState") == "Broken")
if broken then
runtime.autoCandyBoxesBroken = (runtime.autoCandyBoxesBroken or 0) + 1
local lastPos = runtime.autoCandyBoxLastPos
if lastPos and (myPos - lastPos).Magnitude <= 40 then
local isMobBox = tracked.Parent and tracked:GetAttribute("GiftBoxMob") == true
runtime.autoCandyPostBreakPos = lastPos
runtime.autoCandyPostBreakUntil = now + (isMobBox and 1.35 or 0.90)
end
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxSince = 0
runtime.autoCandyBoxArrivedAt = 0
runtime.autoCandyBoxLastHits = -1
end
end
local prevMob = runtime.autoCandyActiveMob
if prevMob then
local mHum = prevMob.Parent and prevMob:FindFirstChildOfClass("Humanoid")
local dead = (not prevMob.Parent) or (not mHum) or (mHum.Health <= 0)
if dead then
local lastMobPos = runtime.autoCandyActiveMobPos
if lastMobPos and (myPos - lastMobPos).Magnitude <= 90 then
runtime.autoCandyPostBreakPos = lastMobPos
runtime.autoCandyPostBreakUntil = math.max(runtime.autoCandyPostBreakUntil or 0, now + 0.85)
end
runtime.autoCandyActiveMob = nil
runtime.autoCandyActiveMobPos = nil
end
end
local function checkCandyTravelStall(key, dist, curNow)
if runtime.autoCandyStallKey ~= key then
runtime.autoCandyStallKey = key
runtime.autoCandyStallBestDist = dist
runtime.autoCandyStallAt = curNow
return false
end
if dist < (runtime.autoCandyStallBestDist or math.huge) - 2 then
runtime.autoCandyStallBestDist = dist
runtime.autoCandyStallAt = curNow
return false
end
return (curNow - (runtime.autoCandyStallAt or curNow)) >= 5.0
end
local curLockBox = runtime.autoCandyTargetBox
if curLockBox and curLockBox.Parent and curLockBox:GetAttribute("GiftBoxState") ~= "Broken" then
local skipUntil = runtime.autoCandySkipBoxes[curLockBox]
if not skipUntil or now >= skipUntil then
local _, lPos = getGiftBoxPartAndPos(curLockBox)
if lPos then
local lDist = (myPos - lPos).Magnitude
local lHits = tonumber(curLockBox:GetAttribute("GiftBoxHits")) or 0
if lHits > 0 or lDist <= 28 or (runtime.autoCandyBoxArrivedAt or 0) > 0 then
runtime.autoCandyBoxLastPos = lPos
if lHits ~= runtime.autoCandyBoxLastHits then
runtime.autoCandyBoxLastHits = lHits
runtime.autoCandyBoxArrivedAt = now
runtime.autoCandyStallAt = now
runtime.autoCandyStallBestDist = lDist
elseif lDist <= 20 then
if (runtime.autoCandyBoxArrivedAt or 0) == 0 then
runtime.autoCandyBoxArrivedAt = now
elseif (now - runtime.autoCandyBoxArrivedAt) > 4.5 then
runtime.autoCandySkipBoxes[curLockBox] = now + 30
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxSince = 0
runtime.autoCandyBoxArrivedAt = 0
runtime.autoCandyBoxLastPos = nil
runtime.autoCandyStallKey = nil
return nil, lPos + Vector3.new(0, 6, 0), "Auto Candy | Bo qua hop qua bi ket..."
end
else
runtime.autoCandyBoxArrivedAt = 0
if checkCandyTravelStall(curLockBox, lDist, now) then
runtime.autoCandySkipBoxes[curLockBox] = now + 25
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxSince = 0
runtime.autoCandyBoxLastPos = nil
runtime.autoCandyStallKey = nil
return nil, lPos + Vector3.new(0, 6, 0), "Auto Candy | Bo qua hop qua khong bay toi duoc..."
end
end
if lDist <= 16 then
features.hitGiftBox(curLockBox)
end
return nil, lPos + Vector3.new(0, 4, 0), string.format("Auto Candy | Dang pha hop qua (%dm | %d/3 hit | Da pha: %d)", math.floor(lDist), lHits, runtime.autoCandyBoxesBroken or 0)
end
end
end
end
local bestMob, bestMobHRP, bestMobDist = nil, nil, math.huge
for _, inst in ipairs(CollectionService:GetTagged("ChristmasGiftMob")) do
if inst:IsA("Model") then
local mHum = inst:FindFirstChildOfClass("Humanoid")
local mHRP = inst:FindFirstChild("HumanoidRootPart")
if mHum and mHum.Health > 0 and mHRP then
local d = (myPos - mHRP.Position).Magnitude
local inRange = (d <= 220) or (inst == runtime.autoCandyActiveMob and d <= 450)
if inRange and d < bestMobDist then
bestMobDist = d; bestMob = inst; bestMobHRP = mHRP
end
end
end
end
if bestMob and bestMobHRP then
runtime.autoCandyPostBreakUntil = 0
runtime.autoCandyWaitMobUntil = 0
runtime.autoCandyActiveMob = bestMob
runtime.autoCandyActiveMobPos = bestMobHRP.Position
if bestMobDist <= 65 then
features.hitCandyMobFallback(bestMob)
end
return bestMob, nil, string.format("Auto Candy | Diet quai hop qua: %s (Da pha: %d)", bestMob.Name, runtime.autoCandyBoxesBroken or 0)
end
local claimRemote = getCandyClaimRemote()
local spillCache = runtime.autoCandySpillCache
local firstNearMap = runtime.autoCandySpillFirstNear
local lastClaimMap = runtime.autoCandySpillLastClaim
local skipSpills = runtime.autoCandySkipSpills
local cacheCount = 0
local nearestSpillPos, nearestSpillDist, nearestSpillKey = nil, math.huge, nil
for _, tagName in ipairs({ "HolidayRewardSpill", "HalloweenCandySpill" }) do
for _, folder in ipairs(CollectionService:GetTagged(tagName)) do
local owner = folder:GetAttribute("SpillOwner")
if owner == nil or owner == player.UserId then
local fName = folder.Name
for attrKey, attrVal in pairs(folder:GetAttributes()) do
if typeof(attrVal) == "Vector3" then
local idx = tonumber(attrKey:match("^Candy_(%d+)$")) or tonumber(attrKey:match("^Chest_.+_(%d+)$"))
if idx then
local spillKey = fName .. ":" .. tostring(idx)
local skipUntil = skipSpills[spillKey]
if skipUntil and now >= skipUntil then
skipSpills[spillKey] = nil
skipUntil = nil
end
if not skipUntil then
cacheCount += 1
local entry = spillCache[cacheCount]
if not entry then
entry = {}
spillCache[cacheCount] = entry
end
entry.folder = folder
entry.name = fName
entry.idx = idx
entry.key = spillKey
entry.pos = attrVal
local d = (myPos - attrVal).Magnitude
if d <= 6.8 then
if claimRemote and (now - (lastClaimMap[spillKey] or 0)) >= 0.12 then
lastClaimMap[spillKey] = now
pcall(function()
claimRemote:FireServer("CandySpillClaim", fName, idx)
end)
end
local firstNear = firstNearMap[spillKey]
if not firstNear then
firstNearMap[spillKey] = now
elseif (now - firstNear) >= 2.5 then
skipSpills[spillKey] = now + 25
firstNearMap[spillKey] = nil
cacheCount -= 1
d = math.huge
end
else
firstNearMap[spillKey] = nil
end
if d <= 350 and d < nearestSpillDist then
nearestSpillDist = d
nearestSpillPos = attrVal
nearestSpillKey = spillKey
end
end
end
end
end
end
end
end
for i = #spillCache, cacheCount + 1, -1 do
spillCache[i] = nil
end
if cacheCount == 0 then
table.clear(firstNearMap)
table.clear(lastClaimMap)
end
if nearestSpillPos then
if nearestSpillKey and nearestSpillDist > 6.8 and checkCandyTravelStall(nearestSpillKey, nearestSpillDist, now) then
skipSpills[nearestSpillKey] = now + 25
runtime.autoCandyStallKey = nil
else
runtime.autoCandyPostBreakUntil = 0
return nil, nearestSpillPos + Vector3.new(0, 1.2, 0), string.format("Auto Candy | Nhat keo roi (%dm)", math.floor(nearestSpillDist))
end
end
if now < (runtime.autoCandyPostBreakUntil or 0) and runtime.autoCandyPostBreakPos then
return nil, runtime.autoCandyPostBreakPos + Vector3.new(0, 8, 0), "Auto Candy | Cho quai / keo roi..."
end
local boxFolder = workspace:FindFirstChild("ChristmasGiftBoxes")
local trackedValid, trackedPos, trackedDist = false, nil, math.huge
local curTarget = runtime.autoCandyTargetBox
if curTarget and curTarget.Parent and curTarget:GetAttribute("GiftBoxState") ~= "Broken" then
local skipUntil = runtime.autoCandySkipBoxes[curTarget]
if not skipUntil or now >= skipUntil then
local _, pos = getGiftBoxPartAndPos(curTarget)
if pos then
trackedValid = true
trackedPos = pos
trackedDist = (myPos - pos).Magnitude
end
end
end
local bestBox, bestPos, bestDist = nil, nil, math.huge
if boxFolder then
for _, box in ipairs(boxFolder:GetChildren()) do
if box:IsA("Model") and box:GetAttribute("GiftBoxState") ~= "Broken" then
local skipUntil = runtime.autoCandySkipBoxes[box]
if not skipUntil or now >= skipUntil then
local _, pos = getGiftBoxPartAndPos(box)
if pos then
local d = (myPos - pos).Magnitude
if d < bestDist then
bestDist = d; bestBox = box; bestPos = pos
end
end
end
end
end
end
local chosenBox, chosenPos, chosenDist = bestBox, bestPos, bestDist
if trackedValid and (not bestBox or (bestDist + 12 >= trackedDist)) then
chosenBox = curTarget
chosenPos = trackedPos
chosenDist = trackedDist
end
if not chosenBox or not chosenPos then
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxArrivedAt = 0
runtime.autoCandyBoxLastPos = nil
if cfg.autoCandyHopEnabled then
if (runtime.autoCandyEmptySince or 0) == 0 then
runtime.autoCandyEmptySince = now
elseif (now - runtime.autoCandyEmptySince) >= 5 then
runtime.autoCandyEmptySince = 0
if Hub.executeHop then Hub.executeHop() end
end
end
return nil, nil, string.format("Auto Candy | Het hop qua, dang cho respawn... (Da pha: %d)", runtime.autoCandyBoxesBroken or 0)
end
runtime.autoCandyEmptySince = 0
local curHits = tonumber(chosenBox:GetAttribute("GiftBoxHits")) or 0
if runtime.autoCandyTargetBox ~= chosenBox then
runtime.autoCandyTargetBox = chosenBox
runtime.autoCandyBoxSince = now
runtime.autoCandyBoxArrivedAt = (chosenDist <= 20) and now or 0
runtime.autoCandyBoxLastHits = curHits
runtime.autoCandyBoxLastPos = chosenPos
else
runtime.autoCandyBoxLastPos = chosenPos
if curHits ~= runtime.autoCandyBoxLastHits then
runtime.autoCandyBoxLastHits = curHits
runtime.autoCandyBoxArrivedAt = now
elseif chosenDist <= 20 then
if (runtime.autoCandyBoxArrivedAt or 0) == 0 then
runtime.autoCandyBoxArrivedAt = now
elseif (now - runtime.autoCandyBoxArrivedAt) > 4.5 then
runtime.autoCandySkipBoxes[chosenBox] = now + 30
runtime.autoCandyTargetBox = nil
runtime.autoCandyBoxSince = 0
runtime.autoCandyBoxArrivedAt = 0
runtime.autoCandyBoxLastPos = nil
return nil, chosenPos + Vector3.new(0, 6, 0), "Auto Candy | Bo qua hop qua bi ket..."
end
elseif chosenDist > 28 then
runtime.autoCandyBoxArrivedAt = 0
end
end
if chosenDist > 3500 and features.SEA3_PORTALS and (now - (runtime.autoCandyLastPortalAt or 0)) >= 4.0 then
local bestPortal, bestPortalDist = nil, chosenDist
for _, pPos in ipairs(features.SEA3_PORTALS) do
local dFromPortal = (pPos - chosenPos).Magnitude
if dFromPortal + 2500 < bestPortalDist then
bestPortalDist = dFromPortal
bestPortal = pPos
end
end
if bestPortal then
local commF = getCommF()
if commF then
runtime.autoCandyLastPortalAt = now
task.spawn(function()
pcall(function() commF:InvokeServer("requestEntrance", bestPortal) end)
end)
end
end
end
if chosenDist <= 16 then
features.hitGiftBox(chosenBox)
end
return nil, chosenPos + Vector3.new(0, 4, 0), string.format("Auto Candy | Hop qua (%dm | %d/3 hit | Da pha: %d)", math.floor(chosenDist), curHits, runtime.autoCandyBoxesBroken or 0)
end
local candyEspCandidates = {}
local candyEspPool = {}
local candyEspActive = {}
local CANDY_ESP_COLOR = Color3.fromRGB(255, 210, 90)
local function sortCandyEsp(a, b) return a.dist < b.dist end
function features.updateCandyBoxESP()
if not cfg.candyGiftEspEnabled then
clearBillboardMap(state.candyEspBillboards)
return
end
local hrp = getHRP()
local boxFolder = workspace:FindFirstChild("ChristmasGiftBoxes")
if not hrp or not boxFolder then
clearBillboardMap(state.candyEspBillboards)
return
end
table.clear(candyEspCandidates)
local cCount = 0
local myPos = hrp.Position
for _, box in ipairs(boxFolder:GetChildren()) do
if box:IsA("Model") and box:GetAttribute("GiftBoxState") ~= "Broken" then
local part, pos = getGiftBoxPartAndPos(box)
if part and pos then
cCount += 1
local e = candyEspPool[cCount]
if not e then e = {}; candyEspPool[cCount] = e end
e.box = box; e.part = part; e.dist = (myPos - pos).Magnitude
candyEspCandidates[cCount] = e
end
end
end
if cCount > 1 then table.sort(candyEspCandidates, sortCandyEsp) end
table.clear(candyEspActive)
local limit = math.min(cCount, 20)
for i = 1, limit do
local entry = candyEspCandidates[i]
local obj = entry.box
candyEspActive[obj] = true
local bb = state.candyEspBillboards[obj]
if not bb or not bb.Parent then
local newBB = createLabelBillboard("J4F_CandyBoxESP", entry.part, CANDY_ESP_COLOR)
newBB.Parent = obj
state.candyEspBillboards[obj] = newBB
bb = newBB
end
local bbMeta = espMetaByBB[bb]
local lbl = (bbMeta and bbMeta.lbl) or bb:FindFirstChild("InfoLabel")
if lbl then
local nextText = string.format("[Gift Box] %dm", math.floor(entry.dist))
if not bbMeta or bbMeta.lastText ~= nextText then
if bbMeta then bbMeta.lastText = nextText end
lbl.Text = nextText
end
end
end
for obj, bb in pairs(state.candyEspBillboards) do
if not candyEspActive[obj] then
if bb then pcall(function() bb:Destroy() end) end
state.candyEspBillboards[obj] = nil
end
end
table.clear(candyEspCandidates)
table.clear(candyEspActive)
for i = 1, #candyEspPool do
local e = candyEspPool[i]
if e then e.box = nil; e.part = nil end
end
end
local NORTH_POLE_POS = Vector3.new(-1132, 65, -14500)
local TREE_ELF_POS = Vector3.new(-1311, 32, -14694.5)
local KRAMPUS_GATE_FALLBACK = Vector3.new(-1284.2, 42, -14689.1)
local xmasStatusPolling = false
local function getChristmasNpcPos(npcName, fallbackPos)
local npcs = workspace:FindFirstChild("NPCs")
local npc = npcs and npcs:FindFirstChild(npcName)
if npc and npc:IsA("Model") then
local ok, p = pcall(function() return npc:GetPivot().Position end)
if ok and typeof(p) == "Vector3" then return p end
end
return fallbackPos
end
local function getKrampusGatePos()
local ok, pos = pcall(function()
local ps = player:FindFirstChild("PlayerScripts")
local cl = ps and ps:FindFirstChild("ChristmasLocal")
local kg = cl and cl:FindFirstChild("KrampusGate")
local cfgMod = kg and kg:FindFirstChild("Config")
local kgCfg = cfgMod and require(cfgMod)
local map = workspace:FindFirstChild("Map")
local island = (kgCfg and map) and map:FindFirstChild(kgCfg.ISLAND) or nil
if island and type(kgCfg.frame) == "function" then
return kgCfg.frame(island).Position
end
return nil
end)
if ok and typeof(pos) == "Vector3" then return pos end
return KRAMPUS_GATE_FALLBACK
end
local function getTreeElfItemCounts(statusTbl)
local stockHave, stockNeed = 0, 10
local ornHave, ornNeed = 0, 30
if type(statusTbl) == "table" and type(statusTbl.Items) == "table" then
for _, it in ipairs(statusTbl.Items) do
if type(it) == "table" then
if it.Item == "Christmas Stocking" then
stockHave = tonumber(it.Have) or 0
stockNeed = tonumber(it.Need) or 10
elseif it.Item == "Christmas Ornament" then
ornHave = tonumber(it.Have) or 0
ornNeed = tonumber(it.Need) or 30
end
end
end
end
return stockHave, stockNeed, ornHave, ornNeed
end
local PRESENT_PAD_FALLBACK = Vector3.new(-1095, 36, -14528)
local function getPresentPadPos()
local pad = workspace:FindFirstChild("PresentPad")
if pad then
if pad:IsA("BasePart") then
return pad.Position + Vector3.new(0, pad.Size.Y * 0.5 + 3.5, 0)
elseif pad:IsA("Model") then
local ok, p = pcall(function() return pad:GetPivot().Position end)
if ok and typeof(p) == "Vector3" then return p + Vector3.new(0, 8, 0) end
end
end
return PRESENT_PAD_FALLBACK
end
local function getPresentCountdownInfo()
local serverNow = workspace:GetServerTimeNow()
local nextAt = tonumber(workspace:GetAttribute("ChristmasPresentsAt"))
local lastDropped = tonumber(workspace:GetAttribute("ChristmasPresentsDropped")) or 0
local remSec = nextAt and (nextAt - serverNow) or nil
local sinceDrop = (lastDropped > 0) and (serverNow - lastDropped) or math.huge
return remSec, sinceDrop, lastDropped
end
local function isHolidayGiftTool(t)
if not t or not t:IsA("Tool") then return false end
local nl = t.Name:lower()
if nl == "sunken chest" or nl:find("sunken chest", 1, true) then return false end
if t:GetAttribute("ToolType") == "HolidayGift" then return true end
if t:FindFirstChild("ConsumeEvent") ~= nil
and (nl:find("gift", 1, true) or nl:find("present", 1, true) or nl:find("holiday", 1, true)) then
return true
end
return false
end
features.isHolidayGiftTool = isHolidayGiftTool
local function isEventGiftTool(t)
if isHolidayGiftTool(t) then return true end
if not t or not t:IsA("Tool") then return false end
local nameLower = t.Name:lower()
if nameLower == "sunken chest" or nameLower:find("sunken chest", 1, true) then return false end
if t:FindFirstChild("EatRemote") ~= nil then return true end
if t:GetAttribute("OriginalName") ~= nil
and t.ToolTip ~= "Melee" and t.ToolTip ~= "Sword" and t.ToolTip ~= "Gun" and t.ToolTip ~= "Blox Fruit" then
return true
end
return false
end
local function findEventGiftTool()
local c = getChar()
if c then
for _, t in ipairs(c:GetChildren()) do
if isEventGiftTool(t) then return t end
end
end
local bp = player:FindFirstChild("Backpack")
if bp then
for _, t in ipairs(bp:GetChildren()) do
if isEventGiftTool(t) then return t end
end
end
return nil
end
local function storeEventGiftTool(tool, ignoreCooldown)
if not tool or not tool.Parent then return false end
local now = os.clock()
if not ignoreCooldown and (now - (runtime.presentDropLastStoreAt or 0)) < 0.75 then return false end
if isHolidayGiftTool(tool) then
local key = tostring(tool:GetAttribute("ItemId") or tool.Name)
local failUntil = runtime.giftStoreFailAt[key]
if not ignoreCooldown and failUntil and now < failUntil then return false end
runtime.presentDropLastStoreAt = now
local c, hum = getChar(), getHum()
local bp = player:FindFirstChild("Backpack")
if not c or not hum or hum.Health <= 0 then return false end
local prevTool = c:FindFirstChildOfClass("Tool")
if prevTool == tool then prevTool = nil end
if tool.Parent ~= c then
pcall(function() hum:EquipTool(tool) end)
local t0 = os.clock()
while tool.Parent ~= c and (os.clock() - t0) < 0.6 do
task.wait(0.05)
end
end
if tool.Parent ~= c or not c:FindFirstChild("ConsumeEvent", true) then
runtime.giftStoreFailAt[key] = os.clock() + 10
if tool.Parent == c then pcall(function() hum:UnequipTools() end) end
return false
end
local commF = getCommF()
local stored = false
if commF then
local ok, res = pcall(function() return commF:InvokeServer("StoreHolidayGift") end)
if ok and (res == true or not tool.Parent) then
stored = true
end
end
if not tool.Parent then stored = true end
if stored then
runtime.giftStoreFailAt[key] = nil
else
runtime.giftStoreFailAt[key] = os.clock() + 10
end
if prevTool and prevTool.Parent == bp then
pcall(function() hum:EquipTool(prevTool) end)
elseif not stored and tool.Parent == c then
pcall(function() hum:UnequipTools() end)
end
return stored
end
runtime.presentDropLastStoreAt = now
if Hub.storeAllFruits then
local stored = Hub.storeAllFruits(ignoreCooldown)
return (stored or 0) > 0
end
return false
end
function features.storeAllHolidayGifts(ignoreCooldown)
if runtime.giftStoreBusy then
if ignoreCooldown then notify("Gift Store", "Dang cat hop qua, doi chut nhe...", "gift", 2) end
return 0
end
local now = os.clock()
local c = getChar()
local bp = player:FindFirstChild("Backpack")
local list = nil
local function pushGiftTools(container)
if not container then return end
for _, t in ipairs(container:GetChildren()) do
if isHolidayGiftTool(t) then
local key = tostring(t:GetAttribute("ItemId") or t.Name)
local failUntil = runtime.giftStoreFailAt[key]
if ignoreCooldown or not failUntil or now >= failUntil then
if not list then list = {} end
table.insert(list, t)
end
end
end
end
pushGiftTools(c)
pushGiftTools(bp)
if not list or #list == 0 then
if ignoreCooldown then notify("Gift Store", "Khong co Holiday Gift nao trong balo de cat.", "gift", 2.5) end
return 0
end
local function runBatch()
runtime.giftStoreBusy = true
local stored = 0
pcall(function()
for _, t in ipairs(list) do
if not state.alive then break end
if t and t.Parent and storeEventGiftTool(t, ignoreCooldown) then
stored += 1
end
end
end)
runtime.giftStoreBusy = false
if ignoreCooldown then
notify("Gift Store", stored > 0 and ("Da cat " .. tostring(stored) .. " hop qua vao kho!") or "Khong the cat hop qua (kiem tra kho da day chua).", "gift", 3)
elseif stored > 0 then
notify("Gift Store", "Tu dong cat " .. tostring(stored) .. " hop qua vao kho!", "gift", 3)
end
return stored
end
if ignoreCooldown then
return runBatch()
end
task.spawn(runBatch)
return 0
end
local PRESENT_EXCLUDE_ROOTS = {
Characters = true, Enemies = true, ChristmasGiftBoxes = true, NPCs = true, Boats = true,
}
local function isExcludedPresentObj(obj)
if not obj or not obj:IsDescendantOf(workspace) then return true end
local nl = obj.Name:lower()
if nl == "presentpad" or nl == "presentcountdown" or nl == "christmasgiftboxes"
or nl == "christmasgiftsacks" or nl == "christmasgiftbox" or nl == "giftsack" then
return true
end
local cur = obj
while cur and cur.Parent ~= workspace do
if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then return true end
cur = cur.Parent
end
if cur and PRESENT_EXCLUDE_ROOTS[cur.Name] then return true end
if cur and cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then return true end
return false
end
local function detachPresentHighlightWatchers()
local conns = runtime.presentHighlightConns
if conns then
for i = 1, #conns do
pcall(function() conns[i]:Disconnect() end)
end
table.clear(conns)
end
if runtime.presentHighlightCache then
table.clear(runtime.presentHighlightCache)
end
end
local function isAdornmentActive(d)
if not d then return false end
if d:IsA("Highlight") then return d.Enabled ~= false end
if d:IsA("SelectionBox") then return d.Visible ~= false end
return false
end
local function ensurePresentHighlightWatchers()
if #runtime.presentHighlightConns > 0 then return end
local cache = runtime.presentHighlightCache
local charsFolder = workspace:FindFirstChild("Characters")
local function trackInst(d)
if not (d:IsA("Highlight") or d:IsA("SelectionBox")) then return end
local myChar = player.Character
if (myChar and d:IsDescendantOf(myChar)) or (charsFolder and d:IsDescendantOf(charsFolder)) then return end
cache[d] = true
end
local roots = { workspace, Lighting }
for _, r in ipairs(roots) do
if r then
local ok, conn = pcall(function() return r.DescendantAdded:Connect(trackInst) end)
if ok and conn then table.insert(runtime.presentHighlightConns, conn) end
end
end
end
local PRESENT_GIFT_FOLDERS = { "Presents", "ChristmasPresents", "Gifts", "ChristmasGifts", "DroppedPresents", "DroppedGifts" }
local function findHighlightedPresent(padPos)
local bestObj, bestPart, bestPos, bestDist = nil, nil, nil, math.huge
local function consider(obj, maxDist)
if not obj or isExcludedPresentObj(obj) then return end
local part = nil
if obj:IsA("BasePart") then
part = obj
elseif obj:IsA("Tool") then
part = obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart", true)
elseif obj:IsA("Model") then
part = obj.PrimaryPart or obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart", true)
end
if not (part and part.Parent) then return end
local d = (padPos - part.Position).Magnitude
if d <= maxDist and d < bestDist then
bestDist = d; bestObj = obj; bestPart = part; bestPos = part.Position
end
end
local hlCache = runtime.presentHighlightCache
if hlCache then
for d in pairs(hlCache) do
if not d or not d.Parent then
hlCache[d] = nil
elseif isAdornmentActive(d) then
local target = d.Adornee or d.Parent
if target then
consider(target, 450)
end
end
end
end
local nowClk = os.clock()
local doFallbackScan = (not bestObj) and ((nowClk - (runtime.lastPresentFallbackScanAt or 0)) >= 1.5)
if doFallbackScan then
runtime.lastPresentFallbackScanAt = nowClk
for _, d in ipairs(Lighting:GetDescendants()) do
if isAdornmentActive(d) then
hlCache[d] = true
local target = d.Adornee or d.Parent
if target and target ~= Lighting then consider(target, 450) end
end
end
local pad = workspace:FindFirstChild("PresentPad")
if pad then
for _, d in ipairs(pad:GetDescendants()) do
if isAdornmentActive(d) then
hlCache[d] = true
local target = d.Adornee or d.Parent
if target then consider(target, 450) end
end
end
end
for _, ch in ipairs(workspace:GetChildren()) do
local hl = ch:FindFirstChildOfClass("Highlight") or ch:FindFirstChildOfClass("SelectionBox")
if isAdornmentActive(hl) then
hlCache[hl] = true
consider(hl.Adornee or ch, 450)
end
end
for _, fName in ipairs(PRESENT_GIFT_FOLDERS) do
local f = workspace:FindFirstChild(fName)
if f then
for _, ch in ipairs(f:GetChildren()) do
local hl = ch:FindFirstChildOfClass("Highlight") or ch:FindFirstChildOfClass("SelectionBox")
if isAdornmentActive(hl) then
hlCache[hl] = true
consider(hl.Adornee or ch, 450)
end
end
end
end
end
if bestObj then return bestObj, bestPart, bestPos end
if not doFallbackScan then return nil, nil, nil end
local containers = { workspace }
for _, fName in ipairs(PRESENT_GIFT_FOLDERS) do
local f = workspace:FindFirstChild(fName)
if f then table.insert(containers, f) end
end
for _, cont in ipairs(containers) do
for _, ch in ipairs(cont:GetChildren()) do
local nl = ch.Name:lower()
if (nl:find("present", 1, true) or nl:find("gift", 1, true)) and not isExcludedPresentObj(ch) then
local hasInteract = ch:IsA("Tool")
or ch:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
or ch:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
or ch:FindFirstChildWhichIsA("TouchTransmitter", true) ~= nil
if hasInteract or not nl:find("giantpresent", 1, true) then
consider(ch, 420)
end
end
end
end
return bestObj, bestPart, bestPos
end
function features.resetPresentDropState()
detachPresentHighlightWatchers()
runtime.presentDropOverrideActive = false
runtime.presentDropMovePos = nil
runtime.presentDropStatus = nil
runtime.presentDropPickedAny = false
end
function features.scanPresentDrop(myHRP)
if not cfg.autoPresentDropEnabled then
if runtime.presentDropOverrideActive then features.resetPresentDropState() end
return false
end
local now = os.clock()
local remSec, sinceDrop, lastDropped = getPresentCountdownInfo()
local leadSec = math.clamp(tonumber(cfg.presentDropLeadMinutes) or 5, 0.5, 10) * 60
local inPreWindow = (remSec ~= nil and remSec <= leadSec and remSec > -10)
local inDropWindow = (lastDropped > 0 and sinceDrop >= -2 and sinceDrop <= 95 and runtime.lastPresentRoundDone ~= lastDropped)
if not inPreWindow and not inDropWindow then
if runtime.presentDropOverrideActive then features.resetPresentDropState() end
return false
end
runtime.presentDropOverrideActive = true
if inDropWindow or (remSec ~= nil and remSec <= 15) then
ensurePresentHighlightWatchers()
end
local c, hum = getChar(), getHum()
if c and hum and Hub.isCharacterSeated and Hub.isCharacterSeated(c, hum) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
local padPos = getPresentPadPos()
local myPos = myHRP.Position
local padDist = (myPos - padPos).Magnitude
if padDist > 3500 and features.SEA3_PORTALS and (now - (runtime.presentDropLastPortalAt or 0)) >= 4.0 then
local bestPortal, bestPortalDist = nil, padDist
for _, pPos in ipairs(features.SEA3_PORTALS) do
local dFromPortal = (pPos - padPos).Magnitude
if dFromPortal + 2500 < bestPortalDist then
bestPortalDist = dFromPortal
bestPortal = pPos
end
end
if bestPortal then
local commF = getCommF()
if commF then
runtime.presentDropLastPortalAt = now
task.spawn(function()
pcall(function() commF:InvokeServer("requestEntrance", bestPortal) end)
end)
end
end
end
if inDropWindow then
if cfg.autoPresentStoreEnabled then
local giftTool = findEventGiftTool()
if giftTool then
local gName = tostring(giftTool.Name)
if storeEventGiftTool(giftTool, false) then
runtime.presentDropPickedAny = true
notify("Auto Delivery", "Da nhat & cat qua vao kho: " .. gName, "gift", 4)
if cfg.webhookEnabled and cfg.webhookEvents and cfg.webhookEvents["Qua Su Kien / Auto Delivery"] and features.sendWebhook then
features.sendWebhook(
"Auto Delivery: Da Nhat & Cat Qua!",
"Vat pham: **" .. gName .. "**\nTrang thai: Da store vao kho thanh cong.",
5763719,
"present_store_" .. tostring(lastDropped) .. "_" .. gName,
120
)
end
elseif sinceDrop >= 12 and giftTool.Parent and cfg.webhookEnabled and cfg.webhookEvents and cfg.webhookEvents["Qua Su Kien / Auto Delivery"] and features.sendWebhook then
features.sendWebhook(
"Auto Delivery: Da Nhat Qua!",
"Vat pham: **" .. gName .. "**\nTrang thai: Dang giu trong balo (chua tu store duoc).",
16766720,
"present_bag_" .. tostring(lastDropped) .. "_" .. gName,
120
)
end
end
end
local obj, part, pPos = findHighlightedPresent(padPos)
if obj and part and pPos then
runtime.presentDropMovePos = pPos + Vector3.new(0, 1.5, 0)
local dist = (myPos - pPos).Magnitude
if dist <= 15 and (now - (runtime.presentDropLastInteract or 0)) >= 0.25 then
runtime.presentDropLastInteract = now
if fireproximityprompt then
for _, pp in ipairs(obj:GetDescendants()) do
if pp:IsA("ProximityPrompt") and pp.Enabled then pcall(fireproximityprompt, pp) end
end
if obj:IsA("ProximityPrompt") and obj.Enabled then pcall(fireproximityprompt, obj) end
end
if fireclickdetector then
for _, cd in ipairs(obj:GetDescendants()) do
if cd:IsA("ClickDetector") then pcall(fireclickdetector, cd) end
end
if obj:IsA("ClickDetector") then pcall(fireclickdetector, obj) end
end
if firetouchinterest then
pcall(function() firetouchinterest(myHRP, part, 0); firetouchinterest(myHRP, part, 1) end)
end
end
runtime.presentDropStatus = string.format("Auto Delivery | Nhat qua co vien mau (%dm)", math.floor(dist))
return true
end
local hasGiftNow = (findEventGiftTool() ~= nil)
if (runtime.presentDropPickedAny and not hasGiftNow) or sinceDrop >= 25 or sinceDrop >= 90 then
runtime.lastPresentRoundDone = lastDropped
features.resetPresentDropState()
return false
end
runtime.presentDropMovePos = padPos
runtime.presentDropStatus = "Auto Delivery | Dang cho qua roi xuong PresentPad..."
return true
end
runtime.presentDropPickedAny = false
runtime.presentDropMovePos = padPos
local clamped = math.max(remSec or 0, 0)
runtime.presentDropStatus = string.format("Auto Delivery | Cho tai PresentPad (%02d:%02d)", math.floor(clamped / 60), math.floor(clamped) % 60)
return true
end
function features.getCandyCount()
if runtime.cachedIRS == nil then
local ok1, irs = pcall(function() return require(ReplicatedStorage.ItemReplicationService) end)
local ok2, keys = pcall(function() return require(ReplicatedStorage.ItemReplicationService.KEYS) end)
local ok3, iid = pcall(function() return require(ReplicatedStorage.Economy.ItemId) end)
runtime.cachedIRS = (ok1 and irs) or false
runtime.cachedIRSKeys = (ok2 and keys) or false
local cid = 591
if ok3 and iid and iid.getId then
local okId, resId = pcall(function() return iid.getId("Candy", "Material"):asNullable() end)
if okId and tonumber(resId) then cid = tonumber(resId) end
end
runtime.cachedCandyItemId = cid
end
local irs, keys = runtime.cachedIRS, runtime.cachedIRSKeys
if irs and irs.IsInitialized and keys and keys.QUANTITY then
local okQ, q = pcall(function() return irs:ReadItem(keys.QUANTITY, runtime.cachedCandyItemId or 591) end)
if okQ and tonumber(q) and tonumber(q) >= 0 then
return tonumber(q)
end
end
local fallback = 0
pcall(function()
local data = player:FindFirstChild("Data")
local cVal = data and data:FindFirstChild("Candies")
if cVal and tonumber(cVal.Value) then
fallback = tonumber(cVal.Value)
else
fallback = tonumber(player:GetAttribute("Candies")) or tonumber(player:GetAttribute("Candy")) or 0
end
end)
return fallback
end
local function getWinterGachaNpcPos()
local wsNpcs = workspace:FindFirstChild("NPCs")
local npc = wsNpcs and wsNpcs:FindFirstChild("Blox Fruit Gacha")
if not npc then
local rsNpcs = ReplicatedStorage:FindFirstChild("NPCs")
npc = rsNpcs and rsNpcs:FindFirstChild("Blox Fruit Gacha")
end
if npc then
local okP, cf = pcall(function() return npc:GetPivot() end)
if okP and typeof(cf) == "CFrame" then
return cf.Position + Vector3.new(0, 3, 4), true
end
end
local sea = (features.getCurrentSeaName and features.getCurrentSeaName()) or "Sea 3"
if sea == "Sea 1" then
return Vector3.new(-1314, 15, 344), false
elseif sea == "Sea 2" then
return Vector3.new(-380, 77, 298), false
end
return Vector3.new(-12488.67, 338, -7445.76), false
end
function features.resetWinterGachaState()
runtime.winterGachaOverrideActive = false
runtime.winterGachaOneShot = false
runtime.winterGachaMovePos = nil
runtime.winterGachaStatus = nil
runtime.winterGachaStartedAt = 0
runtime.winterGachaBestDist = math.huge
runtime.winterGachaProgressAt = 0
runtime.winterGachaPortalFails = 0
runtime.winterGachaLastChar = nil
runtime.winterGachaBusy = false
runtime.winterGachaBusySince = 0
end
local function closeSpinnerSafe()
if cfg.winterGachaAutoCloseSpinner == false then return end
task.spawn(function()
local okM, sp = pcall(function() return require(ReplicatedStorage.Controllers.UI.Spinner) end)
if not okM or type(sp) ~= "table" or not sp.Close then return end
local t0 = os.clock()
while os.clock() - t0 < 3.0 do
local okO, isOpen = pcall(function() return sp.IsOpen and sp:IsOpen() end)
if okO and isOpen then
task.wait(0.25)
pcall(function() sp:Close() end)
task.wait(0.3)
local okO2, stillOpen = pcall(function() return sp.IsOpen and sp:IsOpen() end)
if okO2 and stillOpen then
pcall(function() sp:Close() end)
end
break
end
task.wait(0.2)
end
end)
end
local function getWinterGachaCooldownEnds()
local rt = tonumber(runtime.winterGachaCooldownEnds) or 0
local saved = (cfg.winterGachaCooldownUserId == player.UserId) and (tonumber(cfg.winterGachaCooldownEnds) or 0) or 0
if saved > rt then
runtime.winterGachaCooldownEnds = saved
rt = saved
end
return rt
end
local function setWinterGachaCooldownEnds(ts)
local v = tonumber(ts) or 0
runtime.winterGachaCooldownEnds = v
cfg.winterGachaCooldownEnds = v
cfg.winterGachaCooldownUserId = player.UserId
if cfgMgr and cfgMgr.scheduleSave then cfgMgr.scheduleSave() end
end
function features.scanWinterGacha(myHRP)
if not cfg.autoWinterGachaEnabled and not runtime.winterGachaOneShot then
if runtime.winterGachaOverrideActive then features.resetWinterGachaState() end
return false
end
local now = os.clock()
local serverNow = workspace:GetServerTimeNow()
if runtime.winterGachaBusy then
if (now - (runtime.winterGachaBusySince or 0)) > 20 then
runtime.winterGachaBusy = false
runtime.winterGachaBusySince = 0
else
runtime.winterGachaOverrideActive = true
return true
end
end
if now < (runtime.winterGachaBackoffUntil or 0) then
if runtime.winterGachaOverrideActive then
runtime.winterGachaOverrideActive = false
runtime.winterGachaMovePos = nil
end
return false
end
local cost = tonumber(runtime.winterGachaRollCost) or 250
local candy = features.getCandyCount()
local cdEnds = getWinterGachaCooldownEnds()
local cdRem = cdEnds - serverNow
if candy < cost then
if runtime.winterGachaOneShot then
notify("Winter Gacha", "Thieu Candy (" .. tostring(candy) .. "/" .. tostring(cost) .. ") - hay farm them keo!", nil, 3.5)
runtime.winterGachaOneShot = false
end
runtime.winterGachaOverrideActive = false
runtime.winterGachaMovePos = nil
runtime.winterGachaStatus = nil
runtime.winterGachaStartedAt = 0
runtime.winterGachaBestDist = math.huge
runtime.winterGachaProgressAt = 0
runtime.winterGachaPortalFails = 0
runtime.winterGachaLastChar = nil
return false
end
if cdRem > 1 then
if runtime.winterGachaOneShot then
local rem = math.ceil(cdRem)
local cdMsg = (rem >= 3600)
and string.format("Dang hoi chieu: %02d:%02d:%02d", math.floor(rem / 3600), math.floor((rem % 3600) / 60), rem % 60)
or string.format("Dang hoi chieu: %02d:%02d", math.floor(rem / 60), rem % 60)
notify("Winter Gacha", cdMsg, nil, 3.5)
runtime.winterGachaOneShot = false
end
runtime.winterGachaOverrideActive = false
runtime.winterGachaMovePos = nil
runtime.winterGachaStatus = nil
runtime.winterGachaStartedAt = 0
runtime.winterGachaBestDist = math.huge
runtime.winterGachaProgressAt = 0
runtime.winterGachaPortalFails = 0
runtime.winterGachaLastChar = nil
return false
end
runtime.winterGachaOverrideActive = true
if (runtime.winterGachaStartedAt or 0) == 0 then runtime.winterGachaStartedAt = now end
local c, hum = getChar(), getHum()
if not c or not hum or hum.Health <= 0 then
runtime.winterGachaMovePos = nil
runtime.winterGachaBestDist = math.huge
runtime.winterGachaProgressAt = now
runtime.winterGachaLastChar = nil
runtime.winterGachaStatus = "Winter Gacha | Dang cho hoi sinh..."
return true
end
if runtime.presentDropOverrideActive and features.resetPresentDropState then
features.resetPresentDropState()
end
if Hub.isCharacterSeated and Hub.isCharacterSeated(c, hum) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
local npcPos, isLiveNpc = getWinterGachaNpcPos()
local dist = (myHRP.Position - npcPos).Magnitude
local needTravel = (isLiveNpc and dist > 18) or (not isLiveNpc and dist > 12)
if needTravel then
if runtime.winterGachaLastChar ~= c or (runtime.winterGachaProgressAt or 0) == 0 then
runtime.winterGachaLastChar = c
runtime.winterGachaBestDist = dist
runtime.winterGachaProgressAt = now
runtime.winterGachaPortalFails = 0
elseif dist < (runtime.winterGachaBestDist or math.huge) - 8 then
runtime.winterGachaBestDist = dist
runtime.winterGachaProgressAt = now
elseif (now - runtime.winterGachaProgressAt) > 18 then
runtime.winterGachaBackoffUntil = now + 10
features.resetWinterGachaState()
notify("Winter Gacha", "Bi ket khi bay toi NPC Gacha (thu lai sau 10s).", nil, 3.5)
return false
end
if dist > 2500
and ((features.getCurrentSeaName and features.getCurrentSeaName()) == "Sea 3")
and (runtime.winterGachaPortalFails or 0) < 2
and (now - (runtime.winterGachaLastPortalAt or 0)) >= 8.0 then
local commF = getCommF()
if commF then
runtime.winterGachaLastPortalAt = now
runtime.winterGachaPortalFails = (runtime.winterGachaPortalFails or 0) + 1
task.spawn(function()
pcall(function() commF:InvokeServer("requestEntrance", Vector3.new(-12465, 375, -7552)) end)
end)
end
end
runtime.winterGachaMovePos = npcPos
runtime.winterGachaStatus = string.format("Winter Gacha (Uu Tien) | Bay toi NPC (%dm) | Candy: %d/%d", math.floor(dist), candy, cost)
return true
end
runtime.winterGachaMovePos = npcPos
runtime.winterGachaBusy = true
runtime.winterGachaBusySince = os.clock()
runtime.winterGachaStatus = "Winter Gacha | Dang kiem tra & quay..."
task.spawn(function()
local okRun = pcall(function()
local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local rf = net and net:FindFirstChild("RF/GachaNetworkRF")
if not rf then
runtime.winterGachaBackoffUntil = os.clock() + 30
runtime.winterGachaLastResult = "Khong tim thay RF/GachaNetworkRF"
return
end
local okC, chk = pcall(function()
return rf:InvokeServer({ Context = "Check", BoxName = "Winter26Gacha" })
end)
if not okC or type(chk) ~= "table" then
runtime.winterGachaBackoffUntil = os.clock() + 15
return
end
if type(chk.Price) == "table" and tonumber(chk.Price.Value) then
runtime.winterGachaRollCost = tonumber(chk.Price.Value)
end
if type(chk.Cooldown) == "table" and tonumber(chk.Cooldown.TimeEnds) and chk.Cooldown.RequirementMet == false then
setWinterGachaCooldownEnds(math.max(tonumber(chk.Cooldown.TimeEnds), workspace:GetServerTimeNow() + 60))
end
if chk.PaidRandomItemsRestricted and chk.PaidRandomItemsRestricted.Value == true then
runtime.winterGachaLastResult = "Bi han che theo khu vuc (Region)"
runtime.winterGachaBackoffUntil = os.clock() + 300
notify("Winter Gacha", "Gacha bi khoa tai khu vuc cua ban!", nil, 4)
return
end
if chk.Level and chk.Level.RequirementMet == false then
runtime.winterGachaLastResult = tostring(chk.Level.ErrorMessage or "Chua du Level 50")
runtime.winterGachaBackoffUntil = os.clock() + 120
return
end
if chk.Cooldown and chk.Cooldown.RequirementMet == false then
if getWinterGachaCooldownEnds() <= workspace:GetServerTimeNow() + 1 then
setWinterGachaCooldownEnds(workspace:GetServerTimeNow() + 60)
end
runtime.winterGachaLastResult = tostring(chk.Cooldown.ErrorMessage or "Dang hoi chieu")
return
end
if chk.Price and chk.Price.RequirementMet == false then
runtime.winterGachaLastResult = tostring(chk.Price.ErrorMessage or "Khong du Candy")
runtime.winterGachaBackoffUntil = os.clock() + 5
return
end
if chk.RequirementsMet == false and type(chk.ErrorMessage) == "string" then
runtime.winterGachaLastResult = chk.ErrorMessage
runtime.winterGachaBackoffUntil = os.clock() + 5
return
end
local okP, p1, p2 = pcall(function()
return rf:InvokeServer({ Context = "Purchase", BoxName = "Winter26Gacha" })
end)
if okP and p1 then
local nextEnds = workspace:GetServerTimeNow() + 3600
setWinterGachaCooldownEnds(nextEnds)
runtime.winterGachaRollsDone = (runtime.winterGachaRollsDone or 0) + 1
runtime.winterGachaLastResult = "Quay thanh cong! (Tong: " .. tostring(runtime.winterGachaRollsDone) .. ")"
notify("Winter Gacha", "Da quay Winter26Gacha thanh cong! (Luot #" .. tostring(runtime.winterGachaRollsDone) .. " - hen 1 gio sau)", "gift", 4)
closeSpinnerSafe()
task.wait(0.8)
local okC2, chk2 = pcall(function()
return rf:InvokeServer({ Context = "Check", BoxName = "Winter26Gacha" })
end)
if okC2 and type(chk2) == "table" and type(chk2.Cooldown) == "table" then
local tEnds = tonumber(chk2.Cooldown.TimeEnds)
if tEnds and tEnds > workspace:GetServerTimeNow() + 5 then
setWinterGachaCooldownEnds(tEnds)
elseif chk2.Cooldown.RequirementMet == true
and tonumber(chk2.Cooldown.RollTotal)
and (tonumber(chk2.Cooldown.RollCount) or 0) < tonumber(chk2.Cooldown.RollTotal) then
setWinterGachaCooldownEnds(0)
end
end
else
local errMsg = (type(p2) == "table" and p2.ErrorMessage) or (type(p1) == "table" and p1.ErrorMessage) or tostring(p2 or p1 or "Loi quay")
runtime.winterGachaLastResult = tostring(errMsg)
runtime.winterGachaBackoffUntil = os.clock() + 10
notify("Winter Gacha", "Khong quay duoc: " .. tostring(errMsg), nil, 3.5)
end
end)
if not okRun then
runtime.winterGachaBackoffUntil = os.clock() + 10
end
runtime.winterGachaOneShot = false
runtime.winterGachaStartedAt = 0
runtime.winterGachaBestDist = math.huge
runtime.winterGachaProgressAt = 0
runtime.winterGachaPortalFails = 0
runtime.winterGachaLastChar = nil
runtime.winterGachaBusy = false
runtime.winterGachaOverrideActive = false
runtime.winterGachaMovePos = nil
runtime.winterGachaStatus = nil
if features.renderChristmasStatuses then features.renderChristmasStatuses() end
end)
return true
end
function features.renderChristmasStatuses()
if not uiRefs or (Hub.Window and Hub.Window.Minimized) or uiRefs.activeTabIndex ~= 5 then return end
if uiRefs.winterGachaStatusPara then
local candy = features.getCandyCount and features.getCandyCount() or 0
local cost = tonumber(runtime.winterGachaRollCost) or 250
local cdRem = math.max(0, math.floor(getWinterGachaCooldownEnds() - workspace:GetServerTimeNow()))
local cdStr
if cdRem <= 0 then
cdStr = "San sang"
elseif cdRem >= 3600 then
cdStr = string.format("Cho %02d:%02d:%02d", math.floor(cdRem / 3600), math.floor((cdRem % 3600) / 60), cdRem % 60)
else
cdStr = string.format("Cho %02d:%02d", math.floor(cdRem / 60), cdRem % 60)
end
local wText
if runtime.winterGachaOverrideActive and runtime.winterGachaStatus then
wText = runtime.winterGachaStatus
else
local tail = (runtime.winterGachaLastResult and runtime.winterGachaLastResult ~= "") and (" | " .. runtime.winterGachaLastResult) or ""
wText = string.format("Candy: %d/%d | Cooldown: %s | Da quay: %d%s", candy, cost, cdStr, runtime.winterGachaRollsDone or 0, tail)
end
if wText ~= runtime.lastWinterGachaStatusText then
runtime.lastWinterGachaStatusText = wText
pcall(function() uiRefs.winterGachaStatusPara:SetDesc(wText) end)
end
end
if uiRefs.presentDropStatusPara then
local remSec = getPresentCountdownInfo()
local pText
if runtime.presentDropOverrideActive and runtime.presentDropStatus then
pText = runtime.presentDropStatus
elseif remSec ~= nil then
local clamped = math.max(math.floor(remSec), 0)
local hh = math.floor(clamped / 3600)
local mm = math.floor((clamped % 3600) / 60)
local ss = clamped % 60
local leadSec = math.floor(math.clamp(tonumber(cfg.presentDropLeadMinutes) or 5, 0.5, 10) * 60)
local lmm = math.floor(leadSec / 60)
local lss = leadSec % 60
local st = cfg.autoPresentDropEnabled and string.format("Dang canh (<= %02d:%02d se bay)", lmm, lss) or "Dang tat"
pText = string.format("Phat qua tiep: %02d:%02d:%02d | Trang thai: %s", hh, mm, ss, st)
else
pText = "Chua doc duoc dong ho ChristmasPresentsAt"
end
if pText ~= runtime.lastPresentStatusText then
runtime.lastPresentStatusText = pText
pcall(function() uiRefs.presentDropStatusPara:SetDesc(pText) end)
end
end
if uiRefs.santaStatusPara then
local sc = runtime.santaStatusCache
local sText
if type(sc) == "table" then
local left = tonumber(sc.Left) or 0
local limit = tonumber(sc.Limit) or 8
local owned = tonumber(sc.Owned) or 0
local resetIn = math.max(0, math.floor((tonumber(sc.Reset) or 0) - workspace:GetServerTimeNow()))
local mm = math.floor(resetIn / 60)
local ss = resetIn % 60
sText = string.format("Luot giao: %d/%d | Stocking: %d | Reset: %02dm %02ds", left, limit, owned, mm, ss)
else
sText = "Chua doc duoc trang thai Santa (doi cap nhat...)"
end
if sText ~= runtime.lastSantaStatusText then
runtime.lastSantaStatusText = sText
pcall(function() uiRefs.santaStatusPara:SetDesc(sText) end)
end
end
if uiRefs.krampusStatusPara then
local fightState = workspace:GetAttribute("ChristmasKrampusFight")
local stateLabel = (type(fightState) == "string" and fightState ~= "") and fightState or "San sang"
local te = runtime.treeElfStatusCache
local sHave, sNeed, oHave, oNeed = getTreeElfItemCounts(te)
local kText = (type(te) == "table")
and string.format("Cong/Tran: %s | Stocking: %d/%d | Ornament: %d/%d", stateLabel, sHave, sNeed, oHave, oNeed)
or string.format("Cong/Tran: %s | Chua doc duoc nguyen lieu Tree Elf", stateLabel)
if kText ~= runtime.lastKrampusStatusText then
runtime.lastKrampusStatusText = kText
pcall(function() uiRefs.krampusStatusPara:SetDesc(kText) end)
end
end
end
function features.updateChristmasStatuses(force)
features.renderChristmasStatuses()
local now = os.clock()
if xmasStatusPolling then
if (now - (runtime.xmasStatusPollingSince or 0)) > 20 then
xmasStatusPolling = false
runtime.xmasStatusPollingSince = 0
else
return
end
end
if not force and (now - (runtime.xmasStatusLastPoll or 0)) < 8 then
return
end
runtime.xmasStatusLastPoll = now
xmasStatusPolling = true
runtime.xmasStatusPollingSince = now
task.spawn(function()
local rem = ReplicatedStorage:FindFirstChild("Remotes")
if rem then
local rSanta = rem:FindFirstChild("ChristmasSanta")
if rSanta and rSanta:IsA("RemoteFunction") then
local ok, res = pcall(function() return rSanta:InvokeServer("Status") end)
if ok and type(res) == "table" then runtime.santaStatusCache = res end
end
local rElf = rem:FindFirstChild("ChristmasTreeElf")
if rElf and rElf:IsA("RemoteFunction") then
local ok, res = pcall(function() return rElf:InvokeServer("Status") end)
if ok and type(res) == "table" then runtime.treeElfStatusCache = res end
end
end
xmasStatusPolling = false
features.renderChristmasStatuses()
end)
end
function features.scanDeliverGifts(myHRP)
local now = os.clock()
local myPos = myHRP.Position
local c = getChar()
features.updateChristmasStatuses(false)
if (c and CollectionService:HasTag(c, "ChristmasIndoors")) or CollectionService:HasTag(player, "ChristmasIndoors") then
local rings = workspace:FindFirstChild("ChristmasTalkRings")
if rings then
local bestRingPos, bestRingDist = nil, math.huge
for _, ch in ipairs(rings:GetChildren()) do
local p = getInstancePos(ch)
if p then
local d = (myPos - p).Magnitude
if d < bestRingDist then bestRingDist = d; bestRingPos = p end
end
end
if bestRingPos then
if bestRingDist <= 12 and (now - (runtime.autoChimneyLastRingAt or 0)) >= 0.65 then
runtime.autoChimneyLastRingAt = now
pcall(function()
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.ButtonX, false, game)
task.wait(0.04)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.ButtonX, false, game)
end)
end
return nil, bestRingPos + Vector3.new(0, 2, 0), "Auto Giao Qua | Dang giao qua trong nha..."
end
end
return nil, nil, "Auto Giao Qua | Dang vao ong khoi..."
end
local spentUntil = player:GetAttribute("ChristmasDeliveriesSpent")
local isSpent = (type(spentUntil) == "number" and spentUntil > workspace:GetServerTimeNow())
local sc = runtime.santaStatusCache
if type(sc) == "table" and (tonumber(sc.Left) or 0) <= 0 then
isSpent = true
end
if isSpent then
if cfg.autoRestockGiftsEnabled then
local owned = (type(sc) == "table" and tonumber(sc.Owned)) or 0
if owned >= 10 then
local santaPos = getChristmasNpcPos("Santa Claus", NORTH_POLE_POS)
local d = (myPos - santaPos).Magnitude
if d <= 16 and (now - (runtime.autoSantaLastRestockAt or 0)) >= 3.5 then
runtime.autoSantaLastRestockAt = now
task.spawn(function()
local rem = ReplicatedStorage:FindFirstChild("Remotes")
local rSanta = rem and rem:FindFirstChild("ChristmasSanta")
if rSanta and rSanta:IsA("RemoteFunction") then
pcall(function() rSanta:InvokeServer("Restock") end)
end
features.updateChristmasStatuses(true)
end)
end
return nil, santaPos + Vector3.new(0, 4, 0), string.format("Auto Giao Qua | Doi 10 Stocking tai Santa (%dm)", math.floor(d))
end
end
return nil, nil, nil
end
local bestChimney, bestDist = nil, math.huge
for _, part in ipairs(CollectionService:GetTagged("ChristmasChimneyMouth")) do
if part:IsA("BasePart") and part:IsDescendantOf(workspace) and part:GetAttribute("Open") == true then
local skipUntil = runtime.autoChimneySkip[part]
if not skipUntil or now >= skipUntil then
local d = (myPos - part.Position).Magnitude
if d < bestDist then
bestDist = d
bestChimney = part
end
end
end
end
if not bestChimney then
local npDist = (myPos - NORTH_POLE_POS).Magnitude
if npDist > 150 then
return nil, NORTH_POLE_POS + Vector3.new(0, 35, 0), string.format("Auto Giao Qua | Bay ve North Pole (%dm)", math.floor(npDist))
end
return nil, nil, "Auto Giao Qua | Dang cho ong khoi mo..."
end
if runtime.autoChimneyTarget ~= bestChimney then
runtime.autoChimneyTarget = bestChimney
runtime.autoChimneyArrivedAt = (bestDist <= 12) and now or 0
elseif bestDist <= 12 then
if (runtime.autoChimneyArrivedAt or 0) == 0 then
runtime.autoChimneyArrivedAt = now
elseif (now - runtime.autoChimneyArrivedAt) > 6.5 then
runtime.autoChimneySkip[bestChimney] = now + 30
runtime.autoChimneyTarget = nil
runtime.autoChimneyArrivedAt = 0
return nil, bestChimney.Position + Vector3.new(0, 8, 0), "Auto Giao Qua | Bo qua ong khoi bi ket..."
end
elseif bestDist > 20 then
runtime.autoChimneyArrivedAt = 0
end
return nil, bestChimney.Position + Vector3.new(0, 2.2, 0), string.format("Auto Giao Qua | Nhay ong khoi (%dm)", math.floor(bestDist))
end
function features.summonKrampusNow()
task.spawn(function()
local rem = ReplicatedStorage:FindFirstChild("Remotes")
local rElf = rem and rem:FindFirstChild("ChristmasTreeElf")
if not (rElf and rElf:IsA("RemoteFunction")) then
notify("Krampus", "Khong tim thay remote ChristmasTreeElf!", "alert-circle", 3)
return
end
local ok, res = pcall(function() return rElf:InvokeServer("Summon") end)
notify("Krampus", ok and ("Ket qua trieu hoi: " .. tostring(res)) or ("Loi: " .. tostring(res)), nil, 3.5)
features.updateChristmasStatuses(true)
end)
end
function features.scanKrampus(myHRP)
local now = os.clock()
local myPos = myHRP.Position
features.updateChristmasStatuses(false)
if cfg.autoKillKrampusEnabled then
local bossModel, bossHRP = nil, nil
for _, container in ipairs({ workspace:FindFirstChild("Enemies"), ReplicatedStorage }) do
if container then
for _, e in ipairs(container:GetChildren()) do
if e:IsA("Model") and e.Name:find("Krampus", 1, true) then
local hum = e:FindFirstChildOfClass("Humanoid")
local eHRP = e:FindFirstChild("HumanoidRootPart")
if hum and hum.Health > 0 and eHRP then
bossModel = e
bossHRP = eHRP
break
end
end
end
end
if bossModel then break end
end
if bossModel and bossHRP then
if cfg.dodgeKrampusSkillsEnabled then
local map = workspace:FindFirstChild("Map")
local arena = map and map:FindFirstChild("KrampusArena")
if arena and arena:GetAttribute("KrampusArenaState") == "Blizzard" then
local crystals = runtime.cachedBlizzardCrystals
if not (crystals and crystals.Parent) then
local nowClk = os.clock()
crystals = arena:FindFirstChild("BlizzardCrystals")
if not crystals and (nowClk - (runtime.lastBlizzardCrystalScanAt or 0)) >= 2.5 then
runtime.lastBlizzardCrystalScanAt = nowClk
crystals = workspace:FindFirstChild("BlizzardCrystals", true)
end
runtime.cachedBlizzardCrystals = crystals
end
local bestCPos, bestCDist = nil, math.huge
if crystals then
for _, ch in ipairs(crystals:GetChildren()) do
local cp = getInstancePos(ch)
if cp then
local d = (myPos - cp).Magnitude
if d < bestCDist then bestCDist = d; bestCPos = cp end
end
end
end
local dodgePos = bestCPos and (bestCPos + Vector3.new(0, 6, 0)) or (bossHRP.Position + Vector3.new(0, 85, 0))
return nil, dodgePos, "Auto Krampus | Dang ne Bao Tuyet (Blizzard)..."
end
end
return bossModel, nil, string.format("Auto Krampus | Dang danh %s", bossModel.Name)
end
end
local fightState = workspace:GetAttribute("ChristmasKrampusFight")
if fightState == "Open" then
local gatePos = getKrampusGatePos()
local d = (myPos - gatePos).Magnitude
if d <= 18 and (now - (runtime.autoKrampusLastGateAt or 0)) >= 1.5 then
runtime.autoKrampusLastGateAt = now
local rem = ReplicatedStorage:FindFirstChild("Remotes")
local rGate = rem and rem:FindFirstChild("ChristmasKrampusGate")
if rGate and rGate:IsA("RemoteEvent") then
pcall(function() rGate:FireServer("Enter") end)
end
end
return nil, gatePos, string.format("Auto Krampus | Vao cong Krampus (%dm)", math.floor(d))
elseif fightState == "Summoning" then
local gatePos = getKrampusGatePos()
return nil, gatePos + Vector3.new(0, 12, 0), "Auto Krampus | Cho cong Krampus mo..."
end
if cfg.autoSummonKrampusEnabled and (fightState == nil or fightState == "Cleared") then
local te = runtime.treeElfStatusCache
if type(te) == "table" and te.Open ~= false then
local sHave, sNeed, oHave, oNeed = getTreeElfItemCounts(te)
if sHave >= sNeed and oHave >= oNeed then
local elfPos = getChristmasNpcPos("Tree Elf", TREE_ELF_POS)
local d = (myPos - elfPos).Magnitude
if d <= 16 and (now - (runtime.autoKrampusLastSummonAt or 0)) >= 3.5 then
runtime.autoKrampusLastSummonAt = now
features.summonKrampusNow()
end
return nil, elfPos + Vector3.new(0, 4, 0), string.format("Auto Krampus | Trieu hoi tai Tree Elf (%dm)", math.floor(d))
end
end
end
return nil, nil, nil
end
end
do
local notify = Hub.notify
local Window = Hub.Window
local executeHop = function() if Hub.executeHop then Hub.executeHop() end end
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
local function isServerBoat(boat)
return boat ~= nil and boat:IsA("Model") and boat:GetAttribute("ServerSim") == true
end
local boatSeatCache = setmetatable({}, { __mode = "k" })
local function getBoatSeat(boat)
if not boat or not boat.Parent then return nil end
local cached = boatSeatCache[boat]
if cached and cached.Parent and cached:IsDescendantOf(boat) then return cached end
local seat = boat:FindFirstChildOfClass("VehicleSeat")
or boat:FindFirstChild("VehicleSeat")
or boat:FindFirstChild("VehicleSeat", true)
if seat then boatSeatCache[boat] = seat end
return seat
end
local function isSeatedOnBoatSeat(seat, hum)
if not seat or not seat.Parent then return false end
if seat:IsA("VehicleSeat") or seat:IsA("Seat") then
return hum ~= nil and seat.Occupant == hum
end
return seat:GetAttribute("ServerSeatOccupant") == player.UserId
end
local function sitOnBoatSeat(seat, hum)
if not seat or not seat.Parent then return end
if seat:IsA("VehicleSeat") or seat:IsA("Seat") then
if hum then pcall(function() seat:Sit(hum) end) end
return
end
local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local ssRem = net and net:FindFirstChild("RE/ServerSeat")
if ssRem and ssRem:IsA("RemoteEvent") then
pcall(function() ssRem:FireServer("Sit", seat) end)
end
end
local function standFromBoat(hum)
local c = getChar()
if c and CollectionService:HasTag(c, "ServerSeated") then
local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local ssRem = net and net:FindFirstChild("RE/ServerSeat")
if ssRem and ssRem:IsA("RemoteEvent") then
pcall(function() ssRem:FireServer("Stand", nil) end)
end
end
if hum and hum.Sit then
pcall(function() hum.Sit = false end)
end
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
local boatMoverCache = setmetatable({}, { __mode = "k" })
local function getBoatMovers(seat)
if not seat or not seat.Parent then return nil, nil, nil end
local entry = boatMoverCache[seat]
if not entry then
entry = {}
boatMoverCache[seat] = entry
end
local bp = entry.bp
if not (bp and bp.Parent == seat) then
bp = seat:FindFirstChildOfClass("BodyPosition") or false
entry.bp = bp
end
local bv = entry.bv
if not (bv and bv.Parent == seat) then
bv = seat:FindFirstChildOfClass("BodyVelocity") or false
entry.bv = bv
end
local bg = entry.bg
if not (bg and bg.Parent == seat) then
bg = seat:FindFirstChildOfClass("BodyGyro") or false
entry.bg = bg
end
return bp or nil, bv or nil, bg or nil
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
if runtime.bringAnchorPos == nil and next(runtime.broughtMobs) == nil then
Hub.releaseSimRadius()
end
end
local function findOwnedBoat()
local boats = workspace:FindFirstChild("Boats")
if not boats then return nil, nil end
for _, boat in ipairs(boats:GetChildren()) do
if boat:IsA("Model") then
local owner = boat:FindFirstChild("Owner")
if owner and tostring(owner.Value) == player.Name then
return boat, getBoatSeat(boat)
end
end
end
return nil, nil
end
local function findActiveBoat(hum, hrp)
local boats = workspace:FindFirstChild("Boats")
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
local myBoat, mySeat = nil, nil
if boats then
local uid = player.UserId
local myName = player.Name
local needOwned = not (runtime.currentBoat and runtime.currentBoat.Parent == boats) and (hrp ~= nil)
for _, b in ipairs(boats:GetChildren()) do
if b:IsA("Model") then
if isServerBoat(b) then
local seat = getBoatSeat(b)
if seat and seat:GetAttribute("ServerSeatOccupant") == uid then
return b, seat
end
end
if needOwned and not myBoat then
local owner = b:FindFirstChild("Owner")
if owner and tostring(owner.Value) == myName then
myBoat = b
mySeat = getBoatSeat(b)
end
end
end
end
end
if runtime.currentBoat and runtime.currentBoat.Parent == boats then
local seat = runtime.boatSeat
if not seat or seat.Parent ~= runtime.currentBoat then
seat = getBoatSeat(runtime.currentBoat)
end
return runtime.currentBoat, seat
end
if myBoat and mySeat and hrp and (mySeat.Position - hrp.Position).Magnitude <= 200 then
return myBoat, mySeat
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
local curHRP = getHRP()
if curHRP and (curHRP.Position - tikiDealerPos).Magnitude > 600 then
local hum = getHum()
if hum and hum.Health > 0 then
hum.Health = 0
end
local newChar = nil
local charConn = player.CharacterAdded:Connect(function(ch) newChar = ch end)
local waitStart = os.clock()
while not newChar and state.alive and runtime.boatReturnActive and (os.clock() - waitStart) < 15 do
task.wait(0.1)
end
if charConn then pcall(function() charConn:Disconnect() end) end
if not newChar or not state.alive or not runtime.boatReturnActive then return abort() end
newChar:WaitForChild("HumanoidRootPart", 10)
newChar:WaitForChild("Humanoid", 10)
task.wait(0.8)
end
if not state.alive or not runtime.boatReturnActive then return abort() end
curHRP = getHRP()
if not curHRP then return abort("Khong tim thay nhan vat sau khi hoi sinh!") end
if (curHRP.Position - tikiDealerPos).Magnitude > 12 then
local arrived = glideToPosition(tikiDealerPos, nil, function()
return not runtime.boatReturnActive
end)
if not arrived or not runtime.boatReturnActive then return abort() end
task.wait(0.2)
end
local commF = getCommF()
if not commF then return abort("Khong tim thay CommF_!") end
pcall(function()
commF:InvokeServer("BuyBoat", cfg.selectedBoatName)
end)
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
local hum = getHum()
curHRP = getHRP()
if not hum or not curHRP then return abort() end
local sitStart = os.clock()
while state.alive and runtime.boatReturnActive and seat.Parent and not isSeatedOnBoatSeat(seat, hum) and os.clock() - sitStart < 4 do
curHRP.CFrame = seat.CFrame + Vector3.new(0, 2.5, 0)
sitOnBoatSeat(seat, hum)
task.wait(0.2)
end
if not isSeatedOnBoatSeat(seat, hum) then
return abort("Khong ngoi duoc len ghe lai thuyen!")
end
if isServerBoat(myBoat) then
return abort("Da mua & ngoi len thuyen ServerSim! (Update moi game khoa bay thuyen phia Server, hay lai thuong.)")
end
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
Hub.refreshSimRadius(550)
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
return
end)
end
local function updateBoatSpeeds(forceScan)
local function setBoatStatus(desc)
if uiRefs.boatStatusPara and not (Window and Window.Minimized) and uiRefs.activeTabIndex == 7 then
if desc ~= runtime.lastBoatStatusDesc then
runtime.lastBoatStatusDesc = desc
pcall(function() uiRefs.boatStatusPara:SetDesc(desc) end)
end
end
end
if not forceScan then
local tabOpen = (uiRefs.activeTabIndex == 7) and not (Window and Window.Minimized)
if not tabOpen and not cfg.flyBoatEnabled and not cfg.tpBoatEnabled and not cfg.autoSeaEventEnabled and not cfg.autoSharkAnchorEnabled then
return
end
local hum = getHum()
local boat, _seat = findActiveBoat(hum, getHRP())
if boat and isServerBoat(boat) then
setBoatStatus("Thuyen ServerSim (Update moi): Game khoa toc do & bay phia Server (chi con giu lai/mua thuyen)")
return
end
local legacySeat = hum and hum.SeatPart
if legacySeat and legacySeat:IsA("VehicleSeat") then
if legacySeat.MaxSpeed ~= cfg.boatSpeed then
legacySeat.MaxSpeed = cfg.boatSpeed
end
setBoatStatus("Dang lai thuyen (MaxSpeed: " .. tostring(cfg.boatSpeed) .. ")")
return
end
if (Window and Window.Minimized) or uiRefs.activeTabIndex ~= 7 then return end
local boats = workspace:FindFirstChild("Boats")
local legacyCount, serverCount = 0, 0
if boats then
for _, b in ipairs(boats:GetChildren()) do
if isServerBoat(b) then
serverCount += 1
elseif getBoatSeat(b) then
legacyCount += 1
end
end
end
local desc
if legacyCount > 0 then
desc = "San sang tang toc " .. legacyCount .. " thuyen cu (" .. cfg.boatSpeed .. ")"
elseif serverCount > 0 then
desc = "Thuyen ServerSim (" .. serverCount .. "): Update moi game khoa toc do & bay phia Server"
else
desc = "Chua co thuyen nao trong map"
end
setBoatStatus(desc)
return
end
local boats = workspace:FindFirstChild("Boats")
if not boats then
setBoatStatus("Khong thay folder Boats")
return
end
local count, serverCount = 0, 0
for _, b in ipairs(boats:GetChildren()) do
if isServerBoat(b) then
serverCount += 1
else
local vs = getBoatSeat(b)
if vs and vs:IsA("VehicleSeat") then
if vs.MaxSpeed ~= cfg.boatSpeed then
vs.MaxSpeed = cfg.boatSpeed
end
count += 1
end
end
end
local desc
if count > 0 then
desc = "Dang tang toc " .. count .. " thuyen cu (" .. cfg.boatSpeed .. ")"
elseif serverCount > 0 then
desc = "Thuyen ServerSim (" .. serverCount .. "): Update moi game khoa toc do & bay phia Server"
else
desc = "Chua co thuyen nao trong map"
end
setBoatStatus(desc)
end
local function isPhysicalFruitTool(v)
if not v or not v:IsA("Tool") then return false end
if v:GetAttribute("ToolType") == "HolidayGift" or v:FindFirstChild("ConsumeEvent") then return false end
if v:FindFirstChild("EatRemote") ~= nil then return true end
if v:GetAttribute("OriginalName") ~= nil
and v.ToolTip ~= "Blox Fruit" and v.ToolTip ~= "Melee" and v.ToolTip ~= "Sword" and v.ToolTip ~= "Gun" then
return true
end
return false
end
local function getFruitStorageCap()
local data = player:FindFirstChild("Data")
local capVal = data and data:FindFirstChild("FruitCap")
local cap = capVal and tonumber(capVal.Value)
return (cap and cap >= 1) and cap or 1
end
local function getOwnedFruitQty(tool)
local itemId = tool:GetAttribute("ItemId")
if type(itemId) ~= "number" then return nil end
if runtime.cachedIRS == nil then
local ok1, irs = pcall(function() return require(ReplicatedStorage.ItemReplicationService) end)
local ok2, keys = pcall(function() return require(ReplicatedStorage.ItemReplicationService.KEYS) end)
runtime.cachedIRS = (ok1 and irs) or false
runtime.cachedIRSKeys = (ok2 and keys) or false
end
local irs, keys = runtime.cachedIRS, runtime.cachedIRSKeys
if irs and irs.IsInitialized and keys and keys.QUANTITY then
local okQ, q = pcall(function() return irs:ReadItem(keys.QUANTITY, itemId) end)
if okQ then return tonumber(q) or 0 end
end
return nil
end
local function storeAllFruits(ignoreCooldown)
if runtime.fruitStoreBusy then return 0, 0 end
local commF = getCommF()
local c = getChar()
if not commF or not c then return 0, 0 end
runtime.fruitStoreBusy = true
local now = os.clock()
local cap = getFruitStorageCap()
local items, stored, skippedFull = {}, 0, 0
local bp = player:FindFirstChild("Backpack")
if bp then for _, v in ipairs(bp:GetChildren()) do table.insert(items, v) end end
for _, v in ipairs(c:GetChildren()) do table.insert(items, v) end
for _, v in ipairs(items) do
if isPhysicalFruitTool(v) then
local orig = tostring(v:GetAttribute("OriginalName") or v.Name)
local owned = getOwnedFruitQty(v)
local failUntil = runtime.fruitStoreFailAt[orig]
if owned ~= nil and owned >= cap then
runtime.fruitStoreFull[orig] = cap
runtime.fruitStoreFailAt[orig] = now + 60
skippedFull += 1
elseif not ignoreCooldown and failUntil and now < failUntil then
if (runtime.fruitStoreFull[orig] or 0) >= cap then skippedFull += 1 end
else
local ok, res = pcall(function()
return commF:InvokeServer("StoreFruit", orig, v)
end)
if ok and typeof(res) == "number" then
runtime.fruitStoreFull[orig] = math.max(res, cap)
runtime.fruitStoreFailAt[orig] = now + 60
skippedFull += 1
elseif ok and (res == true or not v.Parent) then
runtime.fruitStoreFull[orig] = nil
runtime.fruitStoreFailAt[orig] = nil
stored += 1
else
runtime.fruitStoreFailAt[orig] = now + 10
end
end
end
end
runtime.fruitStoreBusy = false
return stored, skippedFull
end
function Hub.scheduleAutoStoreFruit()
if runtime.fruitStoreBusy or runtime.fruitStorePending then return end
runtime.fruitStorePending = true
task.delay(0.35, function()
runtime.fruitStorePending = false
if state.alive then storeAllFruits(false) end
end)
end
local cachedBoatDriving, cachedBoatInput, cachedBoatSim
local origBoatInputSample = nil
local boatInputHooked = false
local function getBoatDrivingModules()
if cachedBoatDriving ~= nil or cachedBoatInput ~= nil or cachedBoatSim ~= nil then
return cachedBoatDriving or nil, cachedBoatInput or nil, cachedBoatSim or nil
end
local ok, drv, inp, sim = pcall(function()
local bc = ReplicatedStorage:FindFirstChild("Controllers") and ReplicatedStorage.Controllers:FindFirstChild("BoatController")
local bMod = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Boats")
local dMod = bc and bc:FindFirstChild("Driving")
local iMod = bc and bc:FindFirstChild("Input")
local sMod = bMod and bMod:FindFirstChild("Sim")
return dMod and require(dMod) or false, iMod and require(iMod) or false, sMod and require(sMod) or false
end)
cachedBoatDriving = (ok and drv) or false
cachedBoatInput = (ok and inp) or false
cachedBoatSim = (ok and sim) or false
return cachedBoatDriving or nil, cachedBoatInput or nil, cachedBoatSim or nil
end
local function syncBoatInputHook(enable)
local Driving, Input, Sim = getBoatDrivingModules()
if not Input or type(Input.sample) ~= "function" then return end
if enable then
if boatInputHooked then return end
origBoatInputSample = Input.sample
boatInputHooked = true
Input.sample = function(...)
local out = origBoatInputSample(...)
if type(out) ~= "table" then return out end
if not state.alive or not cfg.tpBoatEnabled or not tostring(cfg.boatSpeedStyle or ""):find("ServerSim", 1, true) then
return out
end
local d = (Driving and type(Driving.get) == "function") and Driving.get() or nil
if not d then return out end
local st = (d.predictor and d.predictor.current) or (d.view and d.view.newest)
local params = d.params
if params and params.booster ~= nil and st then
local fuel = tonumber(st.fuel) or 0
local boostCd = tonumber(st.boostCooldown) or 0
if not runtime.serverBoatBoostLatched and fuel >= 0.92 and boostCd == 0 then
runtime.serverBoatBoostLatched = true
elseif runtime.serverBoatBoostLatched and fuel <= 0.08 then
runtime.serverBoatBoostLatched = false
end
if runtime.serverBoatBoostLatched then
out.boost = true
end
end
if cfg.boatWindAssistEnabled and math.abs(tonumber(out.steer) or 0) < 12
and st and d.world and type(d.world.wind) == "function"
and Sim and type(Sim.wrapAngle) == "function" and type(Sim.encodeAxis) == "function" then
local okW, wx, wz = pcall(d.world.wind, st.position.X, st.position.Z, st.tick)
if okW and type(wx) == "number" and type(wz) == "number" and (wx * wx + wz * wz) > 0.01 then
local targetYaw = math.atan2(-wx, -wz)
local diff = Sim.wrapAngle(targetYaw - (tonumber(st.yaw) or 0))
local absDiff = math.abs(diff)
if absDiff >= 0.04 then
local steerNorm = (absDiff > 0.35)
and math.clamp(-diff * 1.6, -1, 1)
or math.clamp(-diff * 1.2, -0.25, 0.25)
out.steer = Sim.encodeAxis(steerNorm)
end
end
end
return out
end
elseif boatInputHooked then
boatInputHooked = false
if origBoatInputSample then
Input.sample = origBoatInputSample
origBoatInputSample = nil
end
end
end
local function releaseServerBoatTurboAssist()
syncBoatInputHook(false)
if not runtime.serverBoatBoostLatched then return end
runtime.serverBoatBoostLatched = false
local _, Input = getBoatDrivingModules()
if Input and type(Input.setBoostPressed) == "function" then
pcall(function() Input.setBoostPressed(false) end)
end
end
local function stepServerBoatTurboAssist(boat, seat, hum, hrp)
syncBoatInputHook(true)
local Driving, Input, Sim = getBoatDrivingModules()
local d = (Driving and type(Driving.get) == "function") and Driving.get() or nil
if not d then
if runtime.serverBoatBoostLatched then
runtime.serverBoatBoostLatched = false
if Input and type(Input.setBoostPressed) == "function" then
pcall(function() Input.setBoostPressed(false) end)
end
end
return false
end
local st = (d.predictor and d.predictor.current) or (d.view and d.view.newest)
local params = d.params
local curBoat = d.model or boat
if params and params.booster ~= nil and st and Input and type(Input.setBoostPressed) == "function" then
local fuel = tonumber(st.fuel) or 0
local boostCd = tonumber(st.boostCooldown) or 0
if not runtime.serverBoatBoostLatched and fuel >= 0.92 and boostCd == 0 then
runtime.serverBoatBoostLatched = true
pcall(function() Input.setBoostPressed(true) end)
elseif runtime.serverBoatBoostLatched and fuel <= 0.08 then
runtime.serverBoatBoostLatched = false
pcall(function() Input.setBoostPressed(false) end)
end
elseif runtime.serverBoatBoostLatched then
runtime.serverBoatBoostLatched = false
if Input and type(Input.setBoostPressed) == "function" then
pcall(function() Input.setBoostPressed(false) end)
end
end
if params and params.boiler ~= nil and st and (tonumber(st.fuel) or 1) < 0.85 and curBoat and curBoat.Parent then
local now = os.clock()
if (now - (runtime.serverBoatAssistLastStoke or 0)) >= 1.5 and type(fireproximityprompt) == "function" then
runtime.serverBoatAssistLastStoke = now
for _, desc in ipairs(curBoat:GetDescendants()) do
if desc:IsA("ProximityPrompt") and desc.Enabled then
local hint = (tostring(desc.Name) .. " " .. tostring(desc.ActionText) .. " " .. tostring(desc.ObjectText)):lower()
if hint:find("stoke", 1, true) or hint:find("boiler", 1, true)
or hint:find("fuel", 1, true) or hint:find("coal", 1, true) or hint:find("fire", 1, true) then
pcall(fireproximityprompt, desc)
end
end
end
end
end
local nowClk = os.clock()
if uiRefs.boatStatusPara and st and not (Window and Window.Minimized) and uiRefs.activeTabIndex == 7 and (nowClk - (runtime.lastBoatStatusAt or 0)) >= 0.3 then
runtime.lastBoatStatusAt = nowClk
local windDeg = nil
if d.world and type(d.world.wind) == "function" and Sim and type(Sim.wrapAngle) == "function" then
local okW, wx, wz = pcall(d.world.wind, st.position.X, st.position.Z, st.tick)
if okW and type(wx) == "number" and type(wz) == "number" and (wx * wx + wz * wz) > 0.01 then
windDeg = math.floor(math.abs(math.deg(Sim.wrapAngle(math.atan2(-wx, -wz) - (tonumber(st.yaw) or 0)))) + 0.5)
end
end
local windStr = windDeg and string.format("+%d%% (%d°)", math.floor((tonumber(st.windBoost) or 0) * 100), windDeg)
or string.format("+%d%%", math.floor((tonumber(st.windBoost) or 0) * 100))
local desc = string.format(
"ServerSim Turbo%s | Speed: %.0f | Fuel: %d%% | Wind: %s | Cruise: %d%%",
cfg.boatWindAssistEnabled and " + Gio" or "",
math.abs(tonumber(st.speed) or 0),
math.floor((tonumber(st.fuel) or 0) * 100),
windStr,
math.floor((tonumber(st.cruise) or 0) * 100)
)
if desc ~= runtime.lastBoatStatusDesc then
runtime.lastBoatStatusDesc = desc
pcall(function() uiRefs.boatStatusPara:SetDesc(desc) end)
end
end
return true
end
local function stepOceanGlide(c, hrp, hum, dt)
if not c or not hrp or not hum or hum.Health <= 0 then return false end
local seated = Hub.isCharacterSeated and Hub.isCharacterSeated(c, hum) or false
local cam = workspace.CurrentCamera
local look = Vector3.new(0, 0, -1)
local right = Vector3.new(1, 0, 0)
if cam then
local fl = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
local fr = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
if fl.Magnitude > 0.01 then look = fl.Unit end
if fr.Magnitude > 0.01 then right = fr.Unit end
end
local moveDir = Vector3.zero
if UserInputService:GetFocusedTextBox() == nil then
if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += look end
if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= look end
if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += right end
if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= right end
end
if moveDir.Magnitude < 0.01 and hum.MoveDirection.Magnitude > 0.05 then
moveDir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
end
if not seated then
setNoClip(true)
ensureAntiGravity(hrp, true)
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end
local speed = math.clamp(tonumber(cfg.tpBoatSpeed) or 280, 50, 400)
if moveDir.Magnitude > 0.01 then
local u = moveDir.Unit
local stepDt = math.min(dt, 0.05)
local nx = hrp.Position.X + u.X * speed * stepDt
local nz = hrp.Position.Z + u.Z * speed * stepDt
if seated then
hrp.CFrame = CFrame.new(nx, hrp.Position.Y, nz) * hrp.CFrame.Rotation
else
hrp.CFrame = CFrame.new(nx, hrp.Position.Y, nz) * CFrame.Angles(0, math.atan2(-u.X, -u.Z), 0)
end
end
if uiRefs.boatStatusPara and not (Window and Window.Minimized) and uiRefs.activeTabIndex == 7 then
local desc
if seated and CollectionService:HasTag(c, "ServerSeated") then
desc = "Ocean Glide: Dang ngoi ghe ServerSim (Server khoa vi tri) -> bam Space nhay khoi ghe de luot 300+ studs/s!"
else
desc = "Ocean Glide: Dang luot bien (" .. tostring(speed) .. " studs/s)"
end
if desc ~= runtime.lastBoatStatusDesc then
runtime.lastBoatStatusDesc = desc
pcall(function() uiRefs.boatStatusPara:SetDesc(desc) end)
end
end
runtime.oceanGlideActive = true
return true
end
Hub.releaseServerBoatTurboAssist = releaseServerBoatTurboAssist
Hub.stepServerBoatTurboAssist = stepServerBoatTurboAssist
Hub.stepOceanGlide = stepOceanGlide
Hub.getBoatSeaY = getBoatSeaY
Hub.isServerBoat = isServerBoat
Hub.getBoatSeat = getBoatSeat
Hub.isSeatedOnBoatSeat = isSeatedOnBoatSeat
Hub.sitOnBoatSeat = sitOnBoatSeat
Hub.standFromBoat = standFromBoat
Hub.setBoatShipControllerPaused = setBoatShipControllerPaused
Hub.setBoatNoClip = setBoatNoClip
Hub.ensureBoatPhysics = ensureBoatPhysics
Hub.driveBoatPhysics = driveBoatPhysics
Hub.releaseBoat = releaseBoat
Hub.findOwnedBoat = findOwnedBoat
Hub.findActiveBoat = findActiveBoat
Hub.resummonBoatAndReturn = resummonBoatAndReturn
Hub.updateBoatSpeeds = updateBoatSpeeds
Hub.storeAllFruits = storeAllFruits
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
function features.scanDroppedFruit(myHRP)
local bestObj, bestPart, bestDist = nil, nil, math.huge
for _, obj in ipairs(workspace:GetChildren()) do
if isDroppedFruitObject(obj) then
local h = obj:FindFirstChild("Handle")
local part = (h and h:IsA("BasePart")) and h or resolvePart(obj)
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
Hub.scheduleAutoStoreFruit()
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
local fruitTouchCache = setmetatable({}, { __mode = "k" })
local function getFruitTouchParts(obj)
local cached = fruitTouchCache[obj]
if cached then
local valid = false
for i = #cached, 1, -1 do
local p = cached[i]
if p and p.Parent and p:IsDescendantOf(obj) then
valid = true
else
table.remove(cached, i)
end
end
if valid then return cached end
fruitTouchCache[obj] = nil
end
local list = nil
for _, tt in ipairs(obj:GetDescendants()) do
if tt:IsA("TouchTransmitter") and tt.Parent and tt.Parent:IsA("BasePart") then
if not list then list = {} end
table.insert(list, tt.Parent)
end
end
if list then fruitTouchCache[obj] = list end
return list
end
function features.bringDroppedFruits(myHRP, forceNotify)
local c = getChar()
local hum = getHum(c)
if not c or not myHRP or not hum or hum.Health <= 0 then
if forceNotify then notify("Bring Fruit", "Khong tim thay nhan vat de gom trai.", "alert-circle", 2.5) end
return 0
end
local destCF = myHRP.CFrame
local pulled = 0
local farObj, farPart = nil, nil
for _, obj in ipairs(workspace:GetChildren()) do
if isDroppedFruitObject(obj) then
local handle = obj:FindFirstChild("Handle")
local part = (handle and handle:IsA("BasePart")) and handle or resolvePart(obj)
if part and part.Parent then
if pulled == 0 then
Hub.refreshSimRadius(1e9, true)
end
pulled += 1
if not farObj then
farObj = obj
farPart = part
end
pcall(function()
part.CanCollide = false
part.AssemblyLinearVelocity = Vector3.zero
part.AssemblyAngularVelocity = Vector3.zero
if obj:IsA("Model") then
obj:PivotTo(destCF)
else
part.CFrame = destCF
end
end)
if handle and handle:IsA("BasePart") and handle ~= part then
pcall(function()
handle.CanCollide = false
handle.AssemblyLinearVelocity = Vector3.zero
handle.AssemblyAngularVelocity = Vector3.zero
handle.CFrame = destCF
end)
end
local hasFTI = type(firetouchinterest) == "function"
if hasFTI then
pcall(function()
firetouchinterest(myHRP, part, 0)
firetouchinterest(myHRP, part, 1)
end)
if handle and handle:IsA("BasePart") and handle ~= part then
pcall(function()
firetouchinterest(myHRP, handle, 0)
firetouchinterest(myHRP, handle, 1)
end)
end
end
local touchParts = getFruitTouchParts(obj)
if touchParts then
for i = 1, #touchParts do
local tp = touchParts[i]
if tp and tp.Parent then
pcall(function()
tp.CanCollide = false
tp.AssemblyLinearVelocity = Vector3.zero
tp.AssemblyAngularVelocity = Vector3.zero
tp.CFrame = destCF
if hasFTI then
firetouchinterest(myHRP, tp, 0)
firetouchinterest(myHRP, tp, 1)
end
end)
end
end
end
if obj:IsA("Tool") then
pcall(function() hum:EquipTool(obj) end)
end
end
end
end
if pulled == 0 and state.simRadiusOverridden
and not runtime.boatFlyActive and not runtime.boatReturnActive and not runtime.seaEventBoatDriving
and runtime.bringAnchorPos == nil and next(runtime.broughtMobs) == nil then
Hub.releaseSimRadius()
elseif pulled > 0 and forceNotify and not cfg.bringFruitEnabled then
task.delay(3, function()
if state.alive and not cfg.bringFruitEnabled and state.simRadiusOverridden
and not runtime.boatFlyActive and not runtime.boatReturnActive and not runtime.seaEventBoatDriving
and runtime.bringAnchorPos == nil and next(runtime.broughtMobs) == nil then
Hub.releaseSimRadius()
end
end)
end
if pulled > 0 and (cfg.autoStoreFruitEnabled or cfg.autoStoreGrabbedFruit) then
Hub.scheduleAutoStoreFruit()
end
if tostring(cfg.bringFruitMode or ""):find("Bay Nhanh", 1, true) and farObj and farPart and not runtime.bringFruitBlinkBusy then
runtime.bringFruitBlinkBusy = true
task.spawn(function()
local ok, _ = pcall(function()
task.wait(0.35)
if not state.alive or not farObj or farObj.Parent ~= workspace or not farPart or not farPart.Parent then return end
local curHrp = getHRP()
if not curHrp then return end
local returnPos = curHrp.Position
glideToPosition(farPart.Position, cfg.tweenSpeed, function()
return not state.alive or not farObj.Parent or farObj.Parent ~= workspace
end)
local h2 = getHRP()
local hum2 = getHum()
if h2 and farPart and farPart.Parent then
if type(firetouchinterest) == "function" then
pcall(function()
firetouchinterest(h2, farPart, 0)
firetouchinterest(h2, farPart, 1)
end)
end
if farObj:IsA("Tool") and hum2 then
pcall(function() hum2:EquipTool(farObj) end)
end
end
if cfg.autoStoreFruitEnabled or cfg.autoStoreGrabbedFruit then
storeAllFruits(true)
end
task.wait(0.25)
if state.alive then
glideToPosition(returnPos, cfg.tweenSpeed, function()
return not state.alive
end)
end
end)
runtime.bringFruitBlinkBusy = false
ensureAntiGravity(getHRP(), false)
setNoClip(false)
if not ok then return end
end)
end
if forceNotify then
notify("Bring Fruit", pulled > 0 and ("Da gom " .. tostring(pulled) .. " trai roi (Max Radius)!") or "Khong co trai nao dang roi tren map.", "apple", 3)
end
return pulled
end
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
local berryAttrCache = setmetatable({}, { __mode = "k" })
function features.scanBerry(myHRP)
local filter = cfg.berryCollectFilter or {}
local acceptAll = (filter["Tat Ca (All)"] == true) or (next(filter) == nil)
local now = os.clock()
local refreshAttrs = (now - (runtime.lastBerryScanAttrAt or 0)) >= 2.5
if refreshAttrs then runtime.lastBerryScanAttrAt = now end
local bestBush, bestParentName, bestAttrKey, bestBerryName, bestPos, bestDist = nil, nil, nil, nil, nil, math.huge
for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
if bush and bush.Parent then
local parentModel = bush.Parent
local cachedList = berryAttrCache[bush]
if refreshAttrs or not cachedList then
cachedList = nil
local bushCF = parentModel:GetAttribute("CFrame")
for attrKey, attrVal in pairs(bush:GetAttributes()) do
if type(attrKey) == "string" and attrKey:sub(1, 12) == "_BerryCFrame"
and type(attrVal) == "string" and attrVal:find("Berry", 1, true) then
local pos = nil
if typeof(bushCF) == "CFrame" then
local localOff = parentModel:GetAttribute(attrKey)
pos = (typeof(localOff) == "CFrame") and bushCF:ToWorldSpace(localOff).Position or bushCF.Position
end
if not pos then pos = getInstancePos(parentModel) end
if pos then
if not cachedList then cachedList = {} end
table.insert(cachedList, { key = attrKey, name = attrVal, pos = pos, parentName = parentModel.Name })
end
end
end
berryAttrCache[bush] = cachedList or false
end
if cachedList then
for i = 1, #cachedList do
local item = cachedList[i]
if acceptAll or filter[item.name] == true then
local d = (myHRP.Position - item.pos).Magnitude
if d < bestDist then
bestDist = d
bestBush = bush
bestParentName = item.parentName
bestAttrKey = item.key
bestBerryName = item.name
bestPos = item.pos
end
end
end
end
end
end
if bestBush and bestPos then
runtime.berryEmptySince = 0
if cfg.berryCollectStyle == "TP" and bestDist <= 380 and (now - (runtime.lastBerryClaim or 0) >= 0.85) then
myHRP.CFrame = CFrame.new(bestPos + Vector3.new(0, 2.5, 0))
bestDist = 0
end
if bestDist <= 14 and not runtime.berryClaimBusy and (now - (runtime.lastBerryClaim or 0) >= 0.38) then
runtime.lastBerryClaim = now
runtime.berryClaimBusy = true
local pName, aKey, bInst = bestParentName, bestAttrKey, bestBush
task.spawn(function()
pcall(function()
local claimRF = features.getNetWrapper("RF", "ClaimBerry")
if claimRF then
pcall(function() claimRF:InvokeServer(pName, aKey) end)
end
features.triggerPromptOn(bInst)
end)
berryAttrCache[bInst] = nil
runtime.berryClaimBusy = false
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
if Hub.isCharacterSeated(getChar(), hum) then
standFromBoat(hum)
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
local boat, seat = findOwnedBoat()
if boat and seat and hum then
if not isSeatedOnBoatSeat(seat, hum) then
if runtime.seaEventBoatDriving then
releaseBoat()
runtime.seaEventBoatDriving = false
end
if cfg.seaEventAutoReturnSeat then
local dSeat = (myHRP.Position - seat.Position).Magnitude
if dSeat <= 10 then
sitOnBoatSeat(seat, hum)
end
return nil, seat.Position + Vector3.new(0, 2.5, 0), string.format("Sea Event | Quay ve ghe thuyen (%dm)", math.floor(dSeat))
end
elseif cfg.seaEventAutoSail then
if isServerBoat(boat) then
return nil, nil, "Sea Event | Dang ngoi thuyen ServerSim (lai tay ra " .. tostring(cfg.seaEventZone) .. ")"
end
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
if not uiRefs or not uiRefs.fishStatusPara or (Window and Window.Minimized) or uiRefs.activeTabIndex ~= 7 then return end
local full = string.format("%s | Da cau: %d | Ruong: %d", tostring(runtime.fishStatusText or "Dang nghi"), runtime.fishCaughtCount or 0, runtime.fishChestCount or 0)
if full ~= runtime.lastFishStatusText then
runtime.lastFishStatusText = full
pcall(function() uiRefs.fishStatusPara:SetDesc(full) end)
end
end
local FISH_WATER_ANGLES = { 0, 35, -35, 70, -70, 120, -120, 180 }
local FISH_WATER_SCALES = { 0.78, 0.55, 0.92 }
local fishRayParams = RaycastParams.new()
fishRayParams.FilterType = Enum.RaycastFilterType.Exclude
local fishIgnoreScratch = {}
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
table.clear(fishIgnoreScratch)
local n = 1
fishIgnoreScratch[n] = c
local charsF = workspace:FindFirstChild("Characters"); if charsF then n += 1; fishIgnoreScratch[n] = charsF end
local enemF = workspace:FindFirstChild("Enemies"); if enemF then n += 1; fishIgnoreScratch[n] = enemF end
local woF = workspace:FindFirstChild("_WorldOrigin"); if woF then n += 1; fishIgnoreScratch[n] = woF end
fishRayParams.FilterDescendantsInstances = fishIgnoreScratch
local rp = fishRayParams
local baseLook = hrp.CFrame.LookVector
local flatBase = Vector3.new(baseLook.X, 0, baseLook.Z)
if flatBase.Magnitude < 0.01 then flatBase = Vector3.new(0, 0, -1) end
flatBase = flatBase.Unit
local foundPos = nil
for i = 1, #FISH_WATER_ANGLES do
local dir = (CFrame.Angles(0, math.rad(FISH_WATER_ANGLES[i]), 0) * flatBase)
for j = 1, #FISH_WATER_SCALES do
local launchVec = dir * (maxLaunch * FISH_WATER_SCALES[j])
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
local boatModel, boatLocalPos = nil, nil
local fp = runtime.cachedFishPosMod
if fp then
local hum = getHum(c)
local seatPart = hum and hum.SeatPart or nil
if not seatPart and Hub.isCharacterSeated(c, hum) then
local _, bSeat = findActiveBoat(hum, hrp)
seatPart = bSeat
end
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
if not cfg.autoFishingEnabled or runtime.fishCatchBusy or runtime.presentDropOverrideActive or runtime.winterGachaOverrideActive then return end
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
pcall(function() rf:InvokeServer("Catching", true, { fastBite = true }) end)
if isBoss then
task.wait(0.25)
pcall(function() rf:InvokeServer("ProceedBossBattle") end)
task.wait(0.2)
pcall(function() rf:InvokeServer("ProceedBossBattle") end)
end
local treasureProg = (cfg.autoFishGrabTreasure and hasTreasure) and 1 or 0
task.wait(hasTreasure and 0.4 or 0.18)
local okCatch, catchRes = pcall(function()
return rf:InvokeServer("Catch", 1, treasureProg, 1)
end)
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
local cachedDialogueCtrl = nil
local function getDialogueCtrl()
if cachedDialogueCtrl ~= nil then return cachedDialogueCtrl or nil end
local ok, dc = pcall(function()
local mod = ReplicatedStorage:FindFirstChild("DialogueController")
return mod and require(mod) or false
end)
cachedDialogueCtrl = (ok and dc) or false
return cachedDialogueCtrl or nil
end
local function closeFishDialogueIfOpen()
local dc = getDialogueCtrl()
if not dc or type(dc.close) ~= "function" then return false end
local hasSession = (dc.Active == true) or (dc.Terminating == true)
if not hasSession and type(dc.getActiveDialogue) == "function" then
local ok, sess = pcall(dc.getActiveDialogue)
if ok and sess ~= nil then hasSession = true end
end
if hasSession then
pcall(dc.close)
return true
end
return false
end
local function syncFishingNoDialogueTag(active)
if active then
if not CollectionService:HasTag(player, "NO_DIALOGUE") then
pcall(function() CollectionService:AddTag(player, "NO_DIALOGUE") end)
state.fishingNoDialogueAdded = true
end
return closeFishDialogueIfOpen()
else
if state.fishingNoDialogueAdded then
state.fishingNoDialogueAdded = false
pcall(function() CollectionService:RemoveTag(player, "NO_DIALOGUE") end)
end
return false
end
end
Hub.syncFishingNoDialogueTag = syncFishingNoDialogueTag
local function dismissCaughtFish()
local rf = features.getFishingRemotes()
task.spawn(function()
task.wait(0.15)
syncFishingNoDialogueTag(true)
if rf then pcall(function() rf:InvokeServer("RemoveBobberFish") end) end
task.wait(0.65)
if not state.alive or not cfg.autoFishingEnabled then return end
syncFishingNoDialogueTag(true)
if rf then pcall(function() rf:InvokeServer("RemoveBobberFish") end) end
end)
end
local function triggerFishingBiteReact(fState)
if runtime.fishBiteBusy then return end
runtime.fishBiteBusy = true
runtime.fishLastBiteClick = os.clock()
features.updateFishStatus("Phat hien dau ! do -> Giat can vao Minigame...")
task.spawn(function()
local rod = fState and (fState.rod or fState.currentFishingRod)
if rod and rod.Parent then
local prevSkill = rod:GetAttribute("ActiveSkill")
pcall(function() rod:SetAttribute("ActiveSkill", "Instant Reaction") end)
local t0 = os.clock()
while state.alive and cfg.autoFishingEnabled and fState.isBiting and not fState.playing and (os.clock() - t0) < 0.20 do
RunService.Heartbeat:Wait()
end
if rod.Parent and rod:GetAttribute("ActiveSkill") == "Instant Reaction" then
pcall(function() rod:SetAttribute("ActiveSkill", prevSkill) end)
end
end
if state.alive and cfg.autoFishingEnabled and fState and fState.isBiting and not fState.playing then
pcall(function()
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.ButtonR2, false, game)
task.wait(0.03)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.ButtonR2, false, game)
end)
end
runtime.fishBiteBusy = false
end)
end
function features.syncFishingConn()
if Hub.syncWaterWalkFoam then Hub.syncWaterWalkFoam() end
syncFishingNoDialogueTag(cfg.autoFishingEnabled == true)
local mode = tostring(cfg.autoFishMode or "Instant Minigame (Chay -> PERFECT! -> Instant)")
local isRemoteMode = mode:find("Remote", 1, true) ~= nil
local isInstantMinigame = mode:find("Instant", 1, true) ~= nil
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
runtime.fishWasPlaying = false
runtime.fishPlayingHadChest = false
features.updateFishStatus("Dang cho quang can (Remote)...")
elseif cfg.autoFishingEnabled and not isRemoteMode then
if runtime.fishingRemoteConn then
pcall(function() runtime.fishingRemoteConn:Disconnect() end)
runtime.fishingRemoteConn = nil
end
if not runtime.fishingConn then
local lastFishModeVal = nil
local cachedFishInstant = true
runtime.fishingConn = RunService.Heartbeat:Connect(function()
if not state.alive or not cfg.autoFishingEnabled or runtime.presentDropOverrideActive or runtime.winterGachaOverrideActive then return end
local rawMode = cfg.autoFishMode
if rawMode ~= lastFishModeVal then
lastFishModeVal = rawMode
cachedFishInstant = tostring(rawMode or "Instant Minigame (Chay -> PERFECT! -> Instant)"):find("Instant", 1, true) ~= nil
end
local curInstant = cachedFishInstant
local fState = features.getFishingState()
if not fState then return end
if fState.playing then
runtime.fishWasPlaying = true
local hasChest = (fState.treasurePos ~= nil) or (type(fState.currentFish) == "table" and fState.currentFish.TreasureData ~= nil)
if hasChest then
runtime.fishPlayingHadChest = true
end
fState.velocity = 0
if curInstant then
fState.playerPos = fState.fishPos or 0.5
if (tonumber(fState.elapsed) or 0) > 0.02 then
if cfg.autoFishGrabTreasure and hasChest then
fState.treasureProgress = 1
end
local maxProg = (type(fState.currentFish) == "table" and tonumber(fState.currentFish.MaxProgress)) or 1
fState.progress = math.max(maxProg, 1)
features.updateFishStatus(hasChest and "Minigame Instant (Co Ruong)!" or "Minigame Instant!")
end
else
local goal = fState.fishPos or 0.5
if cfg.autoFishGrabTreasure and fState.treasurePos and (fState.treasureProgress or 0) < 1 then
goal = math.clamp(fState.treasurePos + 0.02, 0.05, 0.95)
fState.treasureProgress = math.max(fState.treasureProgress or 0, 0.98)
end
fState.playerPos = goal
end
return
end
if runtime.fishWasPlaying then
runtime.fishWasPlaying = false
runtime.fishCaughtCount = (runtime.fishCaughtCount or 0) + 1
if runtime.fishPlayingHadChest and cfg.autoFishGrabTreasure then
runtime.fishChestCount = (runtime.fishChestCount or 0) + 1
end
runtime.fishPlayingHadChest = false
runtime.fishCastAt = 0
runtime.lastFishActionAt = os.clock()
dismissCaughtFish()
features.updateFishStatus("Da cat ca! Chuan bi tha can dot tiep...")
return
end
if fState.isBiting and not runtime.fishBiteBusy and (os.clock() - (runtime.fishLastBiteClick or 0)) >= 0.4 then
triggerFishingBiteReact(fState)
end
end)
end
features.updateFishStatus(isInstantMinigame and "Che do Instant Minigame (Tha chay -> ! -> Instant)" or "Dang chay che do Minigame thuong...")
else
if runtime.fishingConn then
pcall(function() runtime.fishingConn:Disconnect() end)
runtime.fishingConn = nil
end
if runtime.fishingRemoteConn then
pcall(function() runtime.fishingRemoteConn:Disconnect() end)
runtime.fishingRemoteConn = nil
end
runtime.fishWasPlaying = false
runtime.fishPlayingHadChest = false
runtime.fishBiteBusy = false
runtime.fishWaitingBite = false
runtime.fishCatchBusy = false
runtime.fishCastBusy = false
runtime.fishCastAt = 0
runtime.fishNoBaitNotified = false
runtime.fishLastRod = nil
runtime.fishEquipBaitBusy = false
runtime.fishEquipBaitLastTry = 0
features.updateFishStatus("Dang nghi (Chua bat)")
end
end
local function findUnopenedSunkenChest(c)
local function isChestTool(t)
return t and t:IsA("Tool")
and (t.Name == "Sunken Chest" or t:GetAttribute("TreasureName") ~= nil)
and t:GetAttribute("IsOpened") ~= true
and t:FindFirstChild("RemoteEvent") ~= nil
end
if c then
for _, t in ipairs(c:GetChildren()) do
if isChestTool(t) then return t end
end
end
local bp = player:FindFirstChild("Backpack")
if bp then
for _, t in ipairs(bp:GetChildren()) do
if isChestTool(t) then return t end
end
end
return nil
end
function features.openAllSunkenChests(manualNotify)
if runtime.fishOpenChestBusy then return end
local c = getChar()
local hum = getHum(c)
if not c or not hum or hum.Health <= 0 then return end
local fState = features.getFishingState()
local busyFishing = fState and (fState.holding or fState.playing or fState.isThrowing or fState.isBiting or fState.bobber)
if busyFishing then
if manualNotify then
notify("Mo Ruong Cau Ca", "Dang cau ca, doi xong luot nay roi bam lai!", nil, 2.5)
end
return
end
if not findUnopenedSunkenChest(c) then
if manualNotify then
notify("Mo Ruong Cau Ca", "Khong co Sunken Chest nao trong balo.", nil, 2.5)
end
return
end
runtime.fishOpenChestBusy = true
features.updateFishStatus("Dang mo Sunken Chest...")
task.spawn(function()
local opened = 0
local wasHoldingRod = false
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and t:FindFirstChild("FishingRodData") then
wasHoldingRod = true
break
end
end
while state.alive do
local curC = getChar()
local curHum = getHum(curC)
if not curC or not curHum or curHum.Health <= 0 then break end
local chest = findUnopenedSunkenChest(curC)
if not chest then break end
if chest.Parent ~= curC then
pcall(function() curHum:EquipTool(chest) end)
local wt = os.clock()
while state.alive and chest.Parent ~= curC and (os.clock() - wt) < 0.5 do
task.wait(0.05)
end
end
local re = chest:FindFirstChild("RemoteEvent")
if state.alive and chest.Parent == curC and re and re:IsA("RemoteEvent") then
pcall(function() re:FireServer("Visual") end)
task.wait(0.38)
if state.alive and chest.Parent == curC then
pcall(function() chest:SetAttribute("IsOpened", true) end)
pcall(function() re:FireServer("Open") end)
local wt = os.clock()
while state.alive and chest.Parent ~= nil and (os.clock() - wt) < 1.2 do
task.wait(0.08)
end
opened += 1
runtime.fishChestsOpened = (runtime.fishChestsOpened or 0) + 1
end
else
break
end
task.wait(0.15)
end
if cfg.autoFishingEnabled or wasHoldingRod then
local curC = getChar()
local curHum = getHum(curC)
local bp = player:FindFirstChild("Backpack")
if curC and curHum and curHum.Health > 0 and bp then
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and t:FindFirstChild("FishingRodData") then
pcall(function() curHum:EquipTool(t) end)
break
end
end
end
end
runtime.fishOpenChestBusy = false
runtime.lastFishActionAt = os.clock()
features.updateFishStatus(opened > 0 and ("Da mo " .. opened .. " Sunken Chest! Tiep tuc cau...") or "Khong mo duoc Sunken Chest")
if manualNotify then
notify("Mo Ruong Cau Ca", opened > 0 and ("Da mo " .. opened .. " Sunken Chest!") or "Khong co Sunken Chest nao trong balo.", nil, 3)
end
end)
end
function features.stepAutoOpenFishChest()
if not cfg.autoOpenFishChest or runtime.fishOpenChestBusy or runtime.fishCastBusy then return end
local now = os.clock()
if (now - (runtime.lastFishChestTry or 0)) < 1.5 then return end
local c = getChar()
local hum = getHum(c)
if not c or not hum or hum.Health <= 0 then return end
local fState = features.getFishingState()
if fState and (fState.holding or fState.playing or fState.isThrowing or fState.isBiting or fState.bobber or fState.reelingIn) then
return
end
if findUnopenedSunkenChest(c) then
runtime.lastFishChestTry = now
features.openAllSunkenChests(false)
end
end
features.BAIT_LIST = { "Basic Bait", "Kelp Bait", "Good Bait", "Abyssal Bait", "Frozen Bait", "Epic Bait", "Carnivore Bait", "Spicy Bait", "Sweet Bait" }
features.BUYABLE_BAIT_LIST = { "Basic Bait", "Kelp Bait", "Good Bait", "Abyssal Bait", "Frozen Bait", "Epic Bait", "Carnivore Bait" }
features.BAIT_VENDOR = {
["Basic Bait"] = "Fisherman",
["Kelp Bait"] = "Angler",
["Good Bait"] = "Angler",
["Abyssal Bait"] = "Angler",
["Frozen Bait"] = "Angler",
["Epic Bait"] = "Angler",
["Carnivore Bait"] = "Angler",
}
local cachedIdMapMod, cachedItemRepMod = nil, nil
function features.getBaitQty(baitName)
if cachedIdMapMod == nil then
local ok1, m1 = pcall(function() return require(ReplicatedStorage.IdMap) end)
cachedIdMapMod = (ok1 and type(m1) == "table") and m1 or false
end
if cachedItemRepMod == nil then
local ok2, m2 = pcall(function() return require(ReplicatedStorage.Util.ItemReplication) end)
cachedItemRepMod = (ok2 and type(m2) == "table") and m2 or false
end
local id = cachedIdMapMod and cachedIdMapMod.Bait and cachedIdMapMod.Bait[baitName]
if id and cachedItemRepMod and cachedItemRepMod.Quantity and type(cachedItemRepMod.Quantity.readClient) == "function" then
local okQ, q = pcall(cachedItemRepMod.Quantity.readClient, id)
if okQ then return tonumber(q) or 0 end
end
return nil
end
function features.findBaitNpcPos(npcName)
for _, folderName in ipairs({ "NPCs" }) do
local wsNpcs = workspace:FindFirstChild(folderName)
local rsNpcs = ReplicatedStorage:FindFirstChild(folderName)
local npc = (wsNpcs and wsNpcs:FindFirstChild(npcName)) or (rsNpcs and rsNpcs:FindFirstChild(npcName))
if npc then
local p = getInstancePos(npc)
if p then return p end
end
end
if npcName == "Angler" then
return Vector3.new(4902.27, 973.80, 520.23)
end
return Vector3.new(25.45, 9.96, 5346.39)
end
function features.equipBait(baitName)
local commF = getCommF()
if not commF then return false end
local ok, res = pcall(function()
return commF:InvokeServer("LoadItem", baitName, { "Usables" })
end)
return ok and res ~= false
end
function features.ensureSelectedBait(fState)
local targetBait = tostring(cfg.autoFishBaitName or "Basic Bait")
local fData = player:FindFirstChild("Data") and player.Data:FindFirstChild("FishingData")
local selectedBait = fData and fData:GetAttribute("SelectedBait")
if selectedBait == targetBait then
return true
end
local hasAnyBait = (selectedBait ~= nil and selectedBait ~= "None")
if hasAnyBait and (runtime.fishCastBusy or runtime.fishCatchBusy or runtime.fishWaitingBite
or (fState and (fState.holding or fState.playing or fState.isThrowing or fState.isBiting or fState.bobber or fState.reelingIn))) then
return true
end
local qty = features.getBaitQty(targetBait)
if qty ~= nil and qty <= 0 then
return false
end
local now = os.clock()
if not runtime.fishEquipBaitBusy and (now - (runtime.fishEquipBaitLastTry or 0)) >= 2.0 then
runtime.fishEquipBaitBusy = true
runtime.fishEquipBaitLastTry = now
features.updateFishStatus("Dang tu trang bi moi: " .. targetBait .. "...")
task.spawn(function()
pcall(features.equipBait, targetBait)
runtime.fishEquipBaitBusy = false
end)
end
return hasAnyBait
end
function features.updateFishLockStatus(force)
if not uiRefs or not uiRefs.fishLockStatusPara then return end
if not force and ((Window and Window.Minimized) or uiRefs.activeTabIndex ~= 7) then return end
local lp = cfg.fishLockedPos
local desc
if type(lp) == "table" and lp.x and lp.y and lp.z then
local st = cfg.fishLockPosEnabled and "BAT" or "TAT"
desc = string.format("[%s] %s | (%.0f, %.0f, %.0f)", st, tostring(lp.sea or "?"), lp.x, lp.y, lp.z)
else
desc = "Chua khoa vi tri nao. Bam nut 'Khoa Vi Tri Dung Cau Hien Tai' truoc khi bat."
end
if desc ~= runtime.lastFishLockStatusText then
runtime.lastFishLockStatusText = desc
pcall(function() uiRefs.fishLockStatusPara:SetDesc(desc) end)
end
end
function features.runBuyBaitTrip(manualNotify)
if runtime.fishBuyBaitActive then
if manualNotify then notify("Auto Mua Moi", "Dang di mua moi roi, doi chut nhe...", nil, 2.5) end
return false
end
local c, hum, hrp = getChar(), getHum(), getHRP()
if not c or not hum or not hrp or hum.Health <= 0 then
if manualNotify then notify("Auto Mua Moi", "Khong tim thay nhan vat!", "alert-circle", 2.5) end
return false
end
local buyBait = tostring(cfg.autoBuyBaitName or "Basic Bait")
local wantAmount = math.clamp(math.floor((tonumber(cfg.autoBuyBaitAmount) or 50) / 10 + 0.5) * 10, 10, 90)
local qty = features.getBaitQty(buyBait)
if qty ~= nil and qty >= 90 then
if manualNotify then notify("Auto Mua Moi", "Da dat toi da 90 " .. buyBait .. " trong tui!", nil, 3) end
return false
end
local maxCanAdd = (qty ~= nil) and math.max(90 - qty, 0) or wantAmount
local batches = math.clamp(math.floor(math.min(wantAmount, maxCanAdd) / 10), 1, 9)
local npcName = features.BAIT_VENDOR[buyBait] or "Fisherman"
local npcPos = features.findBaitNpcPos(npcName)
local npcGoal = npcPos + Vector3.new(0, 4, 0)
local lp = cfg.fishLockedPos
local returnPos, returnYaw
if cfg.fishLockPosEnabled and type(lp) == "table" and lp.x and lp.y and lp.z and (not lp.sea or lp.sea == features.getCurrentSeaName()) then
returnPos = Vector3.new(lp.x, lp.y, lp.z)
returnYaw = tonumber(lp.yaw) or 0
else
returnPos = hrp.Position
local _, y = hrp.CFrame:ToEulerAnglesYXZ()
returnYaw = y
end
runtime.fishBuyBaitActive = true
runtime.fishBuyBaitPos = npcGoal
features.updateFishStatus(string.format("Auto Bait: Bay toi %s mua %s (x%d)...", npcName, buyBait, batches * 10))
if manualNotify then
notify("Auto Mua Moi", string.format("Dang bay toi %s mua %d %s...", npcName, batches * 10, buyBait), "shopping-cart", 3)
end
task.spawn(function()
local boughtBatches = 0
local stalledToNpc = false
local function waitUntilNear(destPos, arriveDist)
local bestDist = math.huge
local progressAt = os.clock()
local lastChar = getChar()
while state.alive and runtime.fishBuyBaitActive and (manualNotify or cfg.autoBuyBaitEnabled)
and not runtime.winterGachaOverrideActive and not runtime.presentDropOverrideActive do
local curChar = getChar()
local curHrp = getHRP(curChar)
local curHum = getHum(curChar)
local now = os.clock()
if not curChar or not curHrp or not curHum or curHum.Health <= 0 then
bestDist = math.huge
progressAt = now
lastChar = nil
task.wait(0.2)
else
local d = (curHrp.Position - destPos).Magnitude
if d <= arriveDist then return true end
if curChar ~= lastChar then
lastChar = curChar
bestDist = d
progressAt = now
elseif d < bestDist - 8 then
bestDist = d
progressAt = now
elseif (now - progressAt) > 18 then
return false
end
task.wait(0.15)
end
end
return false
end
pcall(function()
local arrivedNpc = waitUntilNear(npcGoal, 14)
if not arrivedNpc then
stalledToNpc = true
return
end
local craftRF = features.getNetWrapper("RF", "Craft")
if craftRF then
local ok1, r1 = pcall(function() return craftRF:InvokeServer("Craft", buyBait, batches, {}) end)
if ok1 and r1 ~= false and r1 ~= nil then
boughtBatches = batches
elseif batches > 1 then
for _ = 1, batches do
if not state.alive or not runtime.fishBuyBaitActive or (not manualNotify and not cfg.autoBuyBaitEnabled) or runtime.winterGachaOverrideActive or runtime.presentDropOverrideActive then break end
local curQty = features.getBaitQty(buyBait)
if curQty ~= nil and curQty >= 90 then break end
local ok2, r2 = pcall(function() return craftRF:InvokeServer("Craft", buyBait, 1, {}) end)
if ok2 and r2 ~= false and r2 ~= nil then
boughtBatches += 1
task.wait(0.12)
else
break
end
end
end
end
task.wait(0.25)
local fData = player:FindFirstChild("Data") and player.Data:FindFirstChild("FishingData")
local curSel = fData and fData:GetAttribute("SelectedBait")
if buyBait == tostring(cfg.autoFishBaitName or "Basic Bait") or curSel == nil or curSel == "None" then
features.equipBait(buyBait)
end
runtime.fishBuyBaitPos = returnPos
features.updateFishStatus(boughtBatches > 0
and string.format("Auto Bait: Da mua %d %s, quay ve cho cu...", boughtBatches * 10, buyBait)
or "Auto Bait: Quay ve cho cu...")
local arrivedBack = waitUntilNear(returnPos, 4)
if runtime.winterGachaOverrideActive or runtime.presentDropOverrideActive then return end
local finalHrp = getHRP()
if state.alive and finalHrp and (arrivedBack or (finalHrp.Position - returnPos).Magnitude <= 12) then
finalHrp.CFrame = CFrame.new(returnPos) * CFrame.Angles(0, returnYaw, 0)
ensureAntiGravity(finalHrp, false)
setNoClip(false)
end
runtime.fishNoBaitNotified = false
end)
runtime.fishBuyBaitActive = false
runtime.fishBuyBaitPos = nil
if manualNotify then
notify("Auto Mua Moi", boughtBatches > 0
and string.format("Da mua %d %s & quay ve cho cu!", boughtBatches * 10, buyBait)
or (stalledToNpc and ("Chua toi duoc " .. npcName .. " (bi ket hoac bi gian doan).") or ("Khong mua duoc " .. buyBait .. " (kiem tra Beli / nguyen lieu / Trust Angler).")), nil, 3.5)
end
end)
return true
end
function features.stepAutoBuyBait()
if not cfg.autoBuyBaitEnabled or runtime.fishBuyBaitActive or runtime.presentDropOverrideActive or runtime.winterGachaOverrideActive then
return
end
local buyBait = tostring(cfg.autoBuyBaitName or "Basic Bait")
local fData = player:FindFirstChild("Data") and player.Data:FindFirstChild("FishingData")
local selectedBait = fData and fData:GetAttribute("SelectedBait")
local qty = features.getBaitQty(buyBait)
if qty ~= nil and qty > 2 then return end
if qty == nil and selectedBait ~= nil and selectedBait ~= "None" then return end
local now = os.clock()
if (now - (runtime.fishBuyBaitLastTry or 0)) < 8 then return end
runtime.fishBuyBaitLastTry = now
features.runBuyBaitTrip(false)
end
function features.stepFishingPoll()
if not cfg.autoFishingEnabled or runtime.presentDropOverrideActive or runtime.winterGachaOverrideActive then return end
if runtime.fishOpenChestBusy or runtime.fishBuyBaitActive then return end
if not runtime.fishingConn and not runtime.fishingRemoteConn then
features.syncFishingConn()
end
if syncFishingNoDialogueTag(true) then
local rf = features.getFishingRemotes()
if rf then task.spawn(function() pcall(function() rf:InvokeServer("RemoveBobberFish") end) end) end
end
local c = getChar()
local hum = getHum(c)
local hrp = getHRP(c)
if not c or not hum or not hrp or hum.Health <= 0 then return end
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
local fState, fCtrl = features.getFishingState()
if cfg.autoBuyBaitEnabled then
features.stepAutoBuyBait()
if runtime.fishBuyBaitActive then return end
end
features.ensureSelectedBait(fState)
local fData = player:FindFirstChild("Data") and player.Data:FindFirstChild("FishingData")
local bait = fData and fData:GetAttribute("SelectedBait")
if bait == nil or bait == "None" then
local targetBait = tostring(cfg.autoFishBaitName or "Basic Bait")
if runtime.fishEquipBaitBusy then
features.updateFishStatus("Dang tu trang bi moi: " .. targetBait .. "...")
return
end
features.updateFishStatus(cfg.autoBuyBaitEnabled
and ("Het " .. targetBait .. " -> Dang tu mua/trang bi bait...")
or ("Het " .. targetBait .. " trong tui! Hay bat Auto Mua Moi hoac doi loai moi."))
if not runtime.fishNoBaitNotified and not cfg.autoBuyBaitEnabled then
runtime.fishNoBaitNotified = true
notify("Auto Fishing", "Het " .. targetBait .. " trong tui hoac chua chon moi cau!", nil, 4)
end
return
else
runtime.fishNoBaitNotified = false
end
local isRemoteMode = tostring(cfg.autoFishMode or "Instant Minigame (Chay -> Instant)"):find("Remote", 1, true) ~= nil
if cfg.fishLockPosEnabled and type(cfg.fishLockedPos) == "table" then
local lp = cfg.fishLockedPos
if lp.x and lp.y and lp.z and (not lp.sea or lp.sea == features.getCurrentSeaName()) then
local p = hrp.Position
local dx, dy, dz = p.X - lp.x, p.Y - lp.y, p.Z - lp.z
if (dx * dx + dy * dy + dz * dz) > 16 then
features.updateFishStatus(string.format("Dang bay ve vi tri khoa (%.0fm)...", math.sqrt(dx * dx + dy * dy + dz * dz)))
return
end
end
end
if cfg.autoFishGotoSpot and not cfg.fishLockPosEnabled and (not runtime.fishWaitingBite and not runtime.fishCatchBusy) and (not fState or not fState.playing) then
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
if fState and fState.isBiting and fState.currentFish then
features.handleRemoteFishBite(fState.currentFish)
return
end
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
if cfg.autoOpenFishChest and (not fState or (not fState.bobber and not fState.holding and not fState.playing and not fState.isBiting and not fState.isThrowing)) and not runtime.fishWaitingBite and findUnopenedSunkenChest(c) then
features.openAllSunkenChests(false)
return
end
if (now - (runtime.lastFishWaterFailAt or 0)) < 1.0 then return end
local waterPos, boatModel, boatLocalPos = features.findFishWaterPos(c, hrp, rodTool)
if not waterPos then
runtime.lastFishWaterFailAt = now
runtime.lastFishActionAt = now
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
if not fState or not fCtrl then return end
if rodTool and rodTool.Parent == c and fState.currentFishingRod ~= rodTool then
fState.currentFishingRod = rodTool
if runtime.fishLastRod ~= rodTool then
local rf = features.getFishingRemotes()
if rf then
runtime.fishLastRod = rodTool
task.spawn(function() pcall(function() rf:InvokeServer("RodEquipped") end) end)
end
end
end
if not fState.bobber and fState.isBobbing and not fState.playing and not fState.isThrowing then
fState.isBobbing = false
end
if fState.holding and not runtime.fishCastBusy and not fState.playing then
local heldFor = tick() - (fState.StartedCastingAt or 0)
if heldFor >= 0.4 or heldFor < 0 then
runtime.lastFishActionAt = now
features.updateFishStatus("Phat hien can bi treo -> Tu khoi phuc tha lai...")
task.spawn(function() pcall(function() fCtrl:Cleanup() end) end)
end
return
end
if fState.playing or fState.reelingIn or fState.holding or fState.isThrowing or fState.isBiting then return end
if fState.bobber and (runtime.fishCastAt or 0) > 0 and (now - runtime.fishCastAt) > 25 then
runtime.fishCastAt = 0
runtime.lastFishActionAt = now
features.updateFishStatus("Qua 25s chua thay dau ! -> thu can tha lai...")
task.spawn(function()
pcall(function() fCtrl:Cleanup() end)
end)
return
end
if rodTool and not runtime.fishCastBusy and fState.currentFishingRod == rodTool
and fCtrl:IsIdle() and not fState.bobber
and not fState.isThrowing and not fState.isBiting and not fState.holding
and not fState.playing and not fState.reelingIn and not fCtrl:IsInCombatOrBusy()
and (now - (runtime.lastFishActionAt or 0)) >= 1.1 then
if cfg.autoOpenFishChest and findUnopenedSunkenChest(c) then
features.openAllSunkenChests(false)
return
end
if (now - (runtime.lastFishWaterFailAt or 0)) < 1.0 then return end
local waterPos = features.findFishWaterPos(c, hrp, rodTool)
if not waterPos then
runtime.lastFishWaterFailAt = now
runtime.lastFishActionAt = now
features.updateFishStatus("Khong thay mat nuoc quanh day! Hay dung gan nuoc.")
return
end
if not Hub.isCharacterSeated(c, hum) then
local flat = Vector3.new(waterPos.X - hrp.Position.X, 0, waterPos.Z - hrp.Position.Z)
if flat.Magnitude > 0.5 then
hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat)
end
end
runtime.fishCastBusy = true
runtime.lastFishActionAt = now
features.updateFishStatus("Dang keo thanh luc cho PERFECT! (>= 98)...")
task.spawn(function()
task.spawn(function()
pcall(function() fCtrl:Activated() end)
end)
local waitHoldStart = os.clock()
while state.alive and cfg.autoFishingEnabled and not fState.holding and (os.clock() - waitHoldStart) < 1.5 do
RunService.Heartbeat:Wait()
end
if not state.alive or not cfg.autoFishingEnabled or not fState.holding then
runtime.fishCastBusy = false
runtime.lastFishActionAt = os.clock()
return
end
local lcb = nil
pcall(function()
if fState.Components and type(fState.Components.Get) == "function" then
lcb = fState.Components:Get("LineCastBar")
end
end)
local holdStart = os.clock()
local hitPerfect = false
while state.alive and cfg.autoFishingEnabled and fState.holding and (os.clock() - holdStart) < 2.8 do
RunService.Heartbeat:Wait()
local curC = getChar()
local curHrp = getHRP(curC)
local curHum = getHum(curC)
if curC and curHrp and curHum and not Hub.isCharacterSeated(curC, curHum) then
local flat = Vector3.new(waterPos.X - curHrp.Position.X, 0, waterPos.Z - curHrp.Position.Z)
if flat.Magnitude > 0.5 then
curHrp.CFrame = CFrame.lookAt(curHrp.Position, curHrp.Position + flat)
end
end
local elapsedCast = tick() - (fState.StartedCastingAt or 0)
if elapsedCast >= 0.22 and ((lcb and (tonumber(lcb.CastStrength) or 0) >= 98) or (not lcb and elapsedCast >= 0.6)) then
hitPerfect = (lcb ~= nil) and ((tonumber(lcb.CastStrength) or 0) >= 98)
if not (fState.surfaceData and fState.surfaceData.Valid) then
local freshWater = (curC and curHrp and features.findFishWaterPos(curC, curHrp, rodTool)) or waterPos
fState.surfaceData = { Position = freshWater, Valid = true }
end
break
end
end
if state.alive and cfg.autoFishingEnabled and fState.holding then
if not (fState.surfaceData and fState.surfaceData.Valid) then
fState.surfaceData = { Position = waterPos, Valid = true }
end
pcall(function() fCtrl:Deactivated() end)
end
task.wait(0.35)
runtime.fishCastAt = os.clock()
runtime.lastFishActionAt = os.clock()
runtime.fishCastBusy = false
features.updateFishStatus(hitPerfect and "Da tha can PERFECT! | Dang cho dau ! do..." or "Da tha can | Dang cho dau ! do...")
end)
end
end
end
do
local notify = Hub.notify
local Window = Hub.Window
local Fluent = Hub.Fluent
local findIsland = Hub.findIsland
local isEliteBossName = Hub.isEliteBossName
local HOP_HISTORY_FILE = "j4f_bf_hop_history.json"
local HOP_HISTORY_TTL = 1200 -- 20 phut
local HUB_LOADSTRING_URLS = {
"https://cdn.jsdelivr.net/gh/Mobimi/hhhh@main/blox.luau",
"https://mobimi.github.io/hhhh/blox.luau",
"https://raw.githubusercontent.com/Mobimi/hhhh/main/blox.luau",
}
local function setHopStatus(msg)
if uiRefs.hopStatusPara then
pcall(function() uiRefs.hopStatusPara:SetDesc(msg) end)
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
local function queueHubOnTeleport(forceQueue)
if not (cfg.hopAutoReexec or forceQueue) or runtime.hopReexecQueued then return end
local qFn = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
if type(qFn) ~= "function" then return end
runtime.hopReexecQueued = true
local loader = 'if not game:IsLoaded() then game.Loaded:Wait() end; task.wait(1.5); local u={"'
.. table.concat(HUB_LOADSTRING_URLS, '","')
.. '"}; for i=1,#u do local ok,b=pcall(game.HttpGet,game,u[i]); if ok and type(b)=="string" and #b>1000 then local f=loadstring(b); if type(f)=="function" then f(); break end end end'
pcall(qFn, loader)
end
features.queueHubOnTeleport = queueHubOnTeleport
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
local function scanServerBrowser()
if runtime.hopScanning then
while runtime.hopScanning and state.alive do task.wait(0.05) end
return runtime.hopScannedServers, runtime.hopLastRegionCount or 0
end
if #runtime.hopScannedServers > 0 and (os.clock() - (runtime.hopLastScanTime or 0)) < 3 then
return runtime.hopScannedServers, runtime.hopLastRegionCount or 0
end
runtime.hopScanning = true
runtime.hopScanToken = (runtime.hopScanToken or 0) + 1
local myScanTok = runtime.hopScanToken
local sb = ReplicatedStorage:FindFirstChild("__ServerBrowser")
local maxP = Players.MaxPlayers or 12
local merged = {}
local list = {}
local regionCounts = {}
local function ingestList(res)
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
return added
end
if sb and sb:IsA("RemoteFunction") then
local ok, res, curJob = pcall(function() return sb:InvokeServer("list") end)
if state.alive and runtime.hopScanToken == myScanTok and (not ok or type(res) ~= "table") then
task.wait(0.35)
if state.alive and runtime.hopScanToken == myScanTok then
ok, res, curJob = pcall(function() return sb:InvokeServer("list") end)
end
end
if ok and state.alive and runtime.hopScanToken == myScanTok and type(res) == "table" then
if type(curJob) == "string" and curJob ~= "" then
runtime.hopCurrentJobId = curJob
end
ingestList(res)
end
end
if runtime.hopScanToken ~= myScanTok then
return list, 0
end
runtime.hopScannedServers = list
runtime.hopLastScanTime = os.clock()
runtime.hopScanning = false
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
runtime.hopCachedRegionValues = dropdownValues
runtime.hopCachedMatchedLabel = matchedLabel
if uiRefs.hopRegionDropdown then
local prevSync = uiRefs.syncing
uiRefs.syncing = true
pcall(function() uiRefs.hopRegionDropdown:Refresh(dropdownValues) end)
if matchedLabel then
pcall(function() uiRefs.hopRegionDropdown:Set(matchedLabel) end)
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
if s.id ~= game.JobId and (not runtime.hopCurrentJobId or s.id ~= runtime.hopCurrentJobId)
and not runtime.hoppedServers[s.id]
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
if a.lastUpdate ~= b.lastUpdate then return a.lastUpdate > b.lastUpdate end
return a.bounty < b.bounty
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
task.delay(0.7, function()
if state.alive and runtime.hopInProgress and runtime.hopAttemptToken == myAttempt then
tryNextHopCandidate()
end
end)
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
local nextTok = (runtime.hopAttemptToken or 0) + 1
runtime.hopAttemptToken = nextTok
setHopStatus(string.format(
"Server #%d that bai (%s) -> dang thu server ke...",
runtime.hopQueueIndex,
tostring(teleportResult and teleportResult.Name or "Fail")
))
task.delay(0.7, function()
if state.alive and runtime.hopInProgress and runtime.hopAttemptToken == nextTok then
tryNextHopCandidate()
end
end)
end))
local function triggerScanRegions()
setHopStatus("Dang quet danh sach server & Region tu __ServerBrowser...")
task.spawn(function()
local list, regionCount = scanServerBrowser()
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
table.clear(runtime.hopScannedServers)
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
if #runtime.hopScannedServers == 0 or (os.clock() - runtime.hopLastScanTime > 45) then
setHopStatus("Dang quet server (" .. tostring(cfg.hopRegion) .. ")...")
scanServerBrowser()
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
function Hub.clearHopCacheIfIdle()
if not runtime.hopInProgress and not runtime.hopScanning
and #runtime.hopScannedServers > 0
and runtime.hopLastScanTime > 0
and (os.clock() - runtime.hopLastScanTime) >= 90 then
table.clear(runtime.hopScannedServers)
end
end
function Hub.pruneRuntimeCaches()
local now = os.clock()
if runtime.autoCandySpillCache then
for i = #runtime.autoCandySpillCache, 1, -1 do
local entry = runtime.autoCandySpillCache[i]
if not entry or not entry.folder or not entry.folder.Parent then
table.remove(runtime.autoCandySpillCache, i)
end
end
end
if runtime.autoCandySkipSpills then
for k, exp in pairs(runtime.autoCandySkipSpills) do
if type(exp) ~= "number" or now >= exp then runtime.autoCandySkipSpills[k] = nil end
end
end
if runtime.autoCandySpillFirstNear then
for k, ts in pairs(runtime.autoCandySpillFirstNear) do
if type(ts) ~= "number" or (now - ts) > 120 then runtime.autoCandySpillFirstNear[k] = nil end
end
end
if runtime.autoCandySpillLastClaim then
for k, ts in pairs(runtime.autoCandySpillLastClaim) do
if type(ts) ~= "number" or (now - ts) > 120 then runtime.autoCandySpillLastClaim[k] = nil end
end
end
if runtime.blazeEmberQueue then
for i = #runtime.blazeEmberQueue, 1, -1 do
local entry = runtime.blazeEmberQueue[i]
if not entry or now > (entry.expires or 0) then
table.remove(runtime.blazeEmberQueue, i)
end
end
end
if runtime.webhookSentCache then
for k, ts in pairs(runtime.webhookSentCache) do
if type(ts) ~= "number" or (now - ts) > 1200 then runtime.webhookSentCache[k] = nil end
end
end
if runtime.fruitStoreFailAt then
for k, exp in pairs(runtime.fruitStoreFailAt) do
if type(exp) ~= "number" or now >= exp then
runtime.fruitStoreFailAt[k] = nil
if runtime.fruitStoreFull then runtime.fruitStoreFull[k] = nil end
end
end
end
if runtime.giftStoreFailAt then
for k, exp in pairs(runtime.giftStoreFailAt) do
if type(exp) ~= "number" or now >= exp then runtime.giftStoreFailAt[k] = nil end
end
end
if runtime.patrolState then
for k, st in pairs(runtime.patrolState) do
if type(st) ~= "table" or (st.lastUsed and (now - st.lastUsed) > 300) then
runtime.patrolState[k] = nil
end
end
end
if runtime.cachedKitsuneIsland and not runtime.cachedKitsuneIsland.Parent then
if runtime.kitsuneDescConn then pcall(function() runtime.kitsuneDescConn:Disconnect() end); runtime.kitsuneDescConn = nil end
runtime.cachedKitsuneIsland = nil; runtime.cachedKitsuneShrine = nil; table.clear(runtime.cachedKitsuneEmbers)
end
if runtime.cachedPrehistoricIsland and not runtime.cachedPrehistoricIsland.Parent then
if runtime.prehistoricDescConn then pcall(function() runtime.prehistoricDescConn:Disconnect() end); runtime.prehistoricDescConn = nil end
runtime.cachedPrehistoricIsland = nil; table.clear(runtime.cachedPrehistoricEggs); table.clear(runtime.cachedPrehistoricPrompts)
end
if runtime.cachedBlueGearIsland and not runtime.cachedBlueGearIsland.Parent then
if runtime.mirageDescConn then pcall(function() runtime.mirageDescConn:Disconnect() end); runtime.mirageDescConn = nil end
runtime.cachedBlueGearIsland = nil; runtime.cachedBlueGearPart = nil; runtime.cachedMirageHighPart = nil
if runtime.cachedMirageGearCandidates then table.clear(runtime.cachedMirageGearCandidates) end
end
if runtime.cachedBlueGearPart and not runtime.cachedBlueGearPart.Parent then runtime.cachedBlueGearPart = nil end
if runtime.cachedMirageHighPart and not runtime.cachedMirageHighPart.Parent then runtime.cachedMirageHighPart = nil end
if runtime.cachedBlizzardCrystals and not runtime.cachedBlizzardCrystals.Parent then runtime.cachedBlizzardCrystals = nil end
if runtime.cachedKenBtn and not runtime.cachedKenBtn.Parent then runtime.cachedKenBtn = nil end
local fb = state.fpsBoost
if fb and fb.origSurfaceApps then
for sa, origParent in pairs(fb.origSurfaceApps) do
if not sa or not sa.Parent or not origParent or not origParent:IsDescendantOf(workspace) then
fb.origSurfaceApps[sa] = nil
if sa and sa.Parent and sa.Parent == fb.saStorage then
pcall(function() sa:Destroy() end)
end
end
end
end
if Hub.pruneCombatPools then Hub.pruneCombatPools() end
if (now - (runtime.lastHopPruneAt or 0)) >= 300 then
runtime.lastHopPruneAt = now
pruneHopHistory()
end
end
Hub.pruneHopHistory = pruneHopHistory
Hub.scanServerBrowser = scanServerBrowser
Hub.filterAndSortServers = filterAndSortServers
Hub.triggerScanRegions = triggerScanRegions
Hub.startServerHop = startServerHop
Hub.executeHop = executeHop
Hub.rejoinCurrentServer = rejoinCurrentServer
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
local RARE_BOSS_KEYS = {
{ pat = "rip_indra", label = "rip_indra" },
{ pat = "dough king", label = "Dough King" },
{ pat = "cake prince", label = "Cake Prince" },
{ pat = "soul reaper", label = "Soul Reaper" },
{ pat = "tyrant of the skies", label = "Tyrant of the Skies" },
{ pat = "cursed captain", label = "Cursed Captain" },
{ pat = "darkbeard", label = "Darkbeard" },
{ pat = "leviathan", label = "Leviathan" },
}
function features.getServerEventsSnapshot()
local hrp = getHRP()
local myPos = hrp and hrp.Position or nil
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
if isDroppedFruitObject(obj) then
table.insert(fruitNames, tostring(obj:GetAttribute("OriginalName") or obj.Name))
end
end
local islLine = (#islParts > 0) and ("Dao: " .. table.concat(islParts, ", ")) or "Dao hiem: Khong co"
local fruitLine = (#fruitNames > 0) and ("Trai roi: " .. table.concat(fruitNames, ", ")) or "Trai roi: Khong co"
local islandsDesc = islLine .. "\n" .. fruitLine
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
for i = 1, #RARE_BOSS_KEYS do
local rb = RARE_BOSS_KEYS[i]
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
footer = { text = "J4F Hub • " .. Hub.formatClockStamp() },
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
if isDroppedFruitObject(obj) then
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
if runtime.commBusy.craft then return false end
local key = features.resolveRecipeKey(labelOrKey or cfg.selectedCraftRecipe)
local amount = math.clamp(math.floor(tonumber(qty) or tonumber(cfg.craftQuantity) or 1), 1, 10)
local craftRF = features.getNetWrapper("RF", "Craft")
if not craftRF then
if not silent then notify("Remote Craft", "Khong tim thay RF/Craft!", nil, 3) end
return false
end
runtime.commBusy.craft = true
local ok, res = pcall(function()
return craftRF:InvokeServer("Craft", key, amount, {})
end)
runtime.commBusy.craft = false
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
if runtime.commBusy.swordDealer then return end
local commF = getCommF()
if not commF then return end
runtime.commBusy.swordDealer = true
task.spawn(function()
pcall(function()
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
runtime.commBusy.swordDealer = false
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
if runtime.commBusy.hakiDealer then return end
local commF = getCommF()
if not commF then return end
runtime.commBusy.hakiDealer = true
task.spawn(function()
pcall(function()
local ok1, r1 = pcall(function() return commF:InvokeServer("ColorsDealer", "1") end)
local ok2, r2 = pcall(function() return commF:InvokeServer("ColorsDealer", "2") end)
local msg = tostring(r2 or (ok1 and r1) or "")
if ok2 and type(r2) == "string" and (r2:lower():find("bought") or r2:lower():find("winter") or r2:lower():find("pure red") or r2:lower():find("snow white")) then
notify("Haki Color Dealer", "Da mua mau Haki: " .. r2, nil, 5)
if cfg.webhookEnabled and cfg.webhookEvents["Legendary Sword / Haki Dealer"] then
features.sendWebhook("Legendary Haki Color!", r2, 10181046, "haki_" .. r2, 300)
end
elseif not silent then
notify("Haki Color Dealer", msg ~= "" and ("Barista: " .. msg) or "Da kiem tra Barista Cousin.", nil, 3)
end
end)
runtime.commBusy.hakiDealer = false
end)
end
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
function features.scanExtended(myHRP)
local m, p, lbl = nil, nil, nil
if cfg.autoGrabFruitEnabled then
m, p, lbl = features.scanDroppedFruit(myHRP)
if m or p then return m, p, lbl end
end
if cfg.autoBlazeEmberEnabled then
m, p, lbl = features.scanBlazeEmber(myHRP)
if m or p then return m, p, lbl end
end
if cfg.autoDracoFireFlowerEnabled then
m, p, lbl = features.scanDracoFireFlower(myHRP)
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
if cfg.autoSummonKrampusEnabled or cfg.autoKillKrampusEnabled then
m, p, lbl = features.scanKrampus(myHRP)
if m or p or lbl then return m, p, lbl end
end
if cfg.autoDeliverGiftsEnabled then
m, p, lbl = features.scanDeliverGifts(myHRP)
if m or p or lbl then return m, p, lbl end
end
if cfg.autoFarmCandyEnabled then
m, p, lbl = features.scanCandyFarm(myHRP)
if m or p or lbl then return m, p, lbl end
end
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
if cfg.autoLawRaidEnabled then
m, p, lbl = features.scanLawRaid(myHRP)
if m or p or lbl then return m, p, lbl end
end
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
function uiRefs.updateStatusTab(force)
if not force then
if Window and Window.Minimized then return end
if uiRefs.activeTabIndex ~= 1 then return end
end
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
sea, plrCount, maxPlr, pingMs and (tostring(pingMs) .. "ms") or "N/A", uptimeStr, shortJob
)
if oDesc ~= runtime.lastStatusOverviewText then
runtime.lastStatusOverviewText = oDesc
pcall(function() uiRefs.statusOverviewPara:SetDesc(oDesc) end)
end
end
end
function uiRefs.updateServerStatus()
if not uiRefs.serverStatusPara then return end
if (Window and Window.Minimized) or uiRefs.activeTabIndex ~= 10 then return end
local pingMs = nil
pcall(function()
local net = Stats and Stats:FindFirstChild("Network")
local item = net and net:FindFirstChild("ServerStatsItem")
local dataPing = item and item:FindFirstChild("Data Ping")
if dataPing then pingMs = math.floor(dataPing:GetValue() + 0.5) end
end)
local plrCount = #Players:GetPlayers()
local maxPlr = Players.MaxPlayers or 12
local jobId = tostring(game.JobId or "")
local shortJob = (jobId ~= "") and jobId:sub(1, 8) or "N/A"
local text = string.format(
"Ping: %s | Nguoi choi: %d/%d | JobId: %s",
pingMs and (tostring(pingMs) .. "ms") or "N/A", plrCount, maxPlr, shortJob
)
if text ~= runtime.lastServerStatusText then
runtime.lastServerStatusText = text
pcall(function() uiRefs.serverStatusPara:SetDesc(text) end)
end
end
local FPS_BOOST_CLASSES = {
ParticleEmitter = true, Trail = true, Beam = true,
Smoke = true, Fire = true, Sparkles = true,
PointLight = true, SpotLight = true, SurfaceLight = true,
}
local FPS_BOOST_POST_CLASSES = {
BloomEffect = true, BlurEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true,
}
local FPS_TRANSIENT_FOLDERS = {
Characters = true, Enemies = true, _WorldOrigin = true,
ChristmasGiftBoxes = true, ChristmasRoomFx = true,
Terrain = true, FogBanks = true, Effects = true,
}
local FPS_WEATHER_FOLDERS = {
SnowPrecipitation = true, RainPrecipitation = true, AshPrecipitation = true,
Fireflies = true, LightningCache = true,
}
function uiRefs.setGameFastMode(enabled)
state.gameFastModeSeq = (state.gameFastModeSeq or 0) + 1
local mySeq = state.gameFastModeSeq
task.spawn(function()
local gMod = ReplicatedStorage:FindFirstChild("Global")
local okG, g = pcall(function() return gMod and require(gMod) or nil end)
if not okG or type(g) ~= "table" then g = nil end
local smMod = ReplicatedStorage:FindFirstChild("Controllers")
and ReplicatedStorage.Controllers:FindFirstChild("UI")
and ReplicatedStorage.Controllers.UI:FindFirstChild("SettingsMenu")
local okSM, sm = pcall(function() return smMod and require(smMod) or nil end)
if not okSM or type(sm) ~= "table" then sm = nil end
local utilFolder = ReplicatedStorage:FindFirstChild("Util")
local fmtMod = utilFolder and utilFolder:FindFirstChild("FastModeToggle")
local vfxInst = utilFolder and utilFolder:FindFirstChild("FastModeVFX")
if enabled == true then
local deadline = os.clock() + 5
while not workspace:FindFirstChild("Map") and os.clock() < deadline do
if not state.alive or state.gameFastModeSeq ~= mySeq then return end
task.wait(0.25)
end
if not state.alive or state.gameFastModeSeq ~= mySeq then return end
local vfxOn = vfxInst and vfxInst:GetAttribute("FastMode") == true
if g and g.FastMode == true and not vfxOn and not g.reducing then
g.FastMode = false
end
if sm and type(sm.Perform) == "function" then
pcall(sm.Perform, sm, { Type = "FastMode", On = true })
end
if state.alive and state.gameFastModeSeq == mySeq and g and g.FastMode ~= true and not g.reducing then
local okFmt, fmt = pcall(function() return fmtMod and require(fmtMod) or nil end)
if okFmt and type(fmt) == "function" then
pcall(fmt, true)
end
end
else
if not g or g.FastMode ~= true then return end
if sm and type(sm.Perform) == "function" then
pcall(sm.Perform, sm, { Type = "FastMode", On = false })
end
if g and g.FastMode == true then
local okFmt, fmt = pcall(function() return fmtMod and require(fmtMod) or nil end)
if okFmt and type(fmt) == "function" then
pcall(fmt, false)
end
end
end
end)
end
function uiRefs.refreshFpsBoost()
if cfg.fpsBoostEnabled then
uiRefs.setFpsBoost(false)
uiRefs.setFpsBoost(true)
end
end
function uiRefs.setFpsBoost(enabled)
local fb = state.fpsBoost
fb.token = (fb.token or 0) + 1
local myToken = fb.token
if enabled then
if fb.active then return end
fb.active = true
local disableWeather = (cfg.fpsBoostDisableWeather ~= false)
local stripTextures = (cfg.fpsBoostStripTextures == true)
if fb.origGlobalShadows == nil then fb.origGlobalShadows = Lighting.GlobalShadows end
Lighting.GlobalShadows = false
pcall(function()
local gMod = ReplicatedStorage:FindFirstChild("Global")
local g = gMod and require(gMod)
if type(g) == "table" then
if fb.origFastMode == nil then fb.origFastMode = (g.FastMode == true) end
g.FastMode = true
end
end)
for _, ch in ipairs(Lighting:GetChildren()) do
if FPS_BOOST_POST_CLASSES[ch.ClassName] then
if fb.origEffects[ch] == nil then fb.origEffects[ch] = ch.Enabled end
if ch.Enabled then ch.Enabled = false end
end
end
if not fb.lightingConn then
fb.lightingConn = Lighting.ChildAdded:Connect(function(ch)
if not fb.active or not state.alive then return end
if FPS_BOOST_POST_CLASSES[ch.ClassName] then
if fb.origEffects[ch] == nil then fb.origEffects[ch] = ch.Enabled end
if ch.Enabled then ch.Enabled = false end
end
end)
end
local terrain = workspace.Terrain
if terrain then
if not fb.origWater then
fb.origWater = {
waveSize = terrain.WaterWaveSize,
waveSpeed = terrain.WaterWaveSpeed,
refl = terrain.WaterReflectance,
}
terrain.WaterWaveSize = 0
terrain.WaterWaveSpeed = 0
terrain.WaterReflectance = 0
end
if disableWeather then
local clouds = terrain:FindFirstChildOfClass("Clouds")
if clouds then
if fb.origCloudsEnabled == nil then fb.origCloudsEnabled = clouds.Enabled end
if clouds.Enabled then clouds.Enabled = false end
end
end
end
if stripTextures and not fb.saStorage then
local storage = Instance.new("Folder")
storage.Name = "J4F_SurfaceAppCache"
fb.saStorage = storage
end
local cachedMapFolder = workspace:FindFirstChild("Map")
local cachedWoFolder = workspace:FindFirstChild("_WorldOrigin")
local function isTransientDesc(inst)
local cur = inst
while cur and cur.Parent and cur.Parent ~= workspace do
cur = cur.Parent
end
return cur ~= nil and FPS_TRANSIENT_FOLDERS[cur.Name] == true
end
local function isUnderMap(inst)
if not (cachedMapFolder and cachedMapFolder.Parent) then
cachedMapFolder = workspace:FindFirstChild("Map")
end
return cachedMapFolder ~= nil and inst:IsDescendantOf(cachedMapFolder)
end
local function isWeatherInst(inst)
if not (cachedWoFolder and cachedWoFolder.Parent) then
cachedWoFolder = workspace:FindFirstChild("_WorldOrigin")
end
if cachedWoFolder and inst:IsDescendantOf(cachedWoFolder) then
local cur = inst
while cur and cur.Parent ~= cachedWoFolder do
cur = cur.Parent
end
if cur and FPS_WEATHER_FOLDERS[cur.Name] then return true end
end
if workspace.Terrain and inst:IsDescendantOf(workspace.Terrain) then
if inst.ClassName == "Clouds" then return true end
local cur = inst
while cur and cur.Parent ~= workspace.Terrain do
cur = cur.Parent
end
local n = cur and cur.Name:lower() or ""
if n:find("rain", 1, true) or n:find("snow", 1, true) or n:find("wind", 1, true) or n:find("splash", 1, true) then
return true
end
end
return false
end
local function disableEffect(inst, trackOrig, inMap)
if not inst then return end
local cn = inst.ClassName
if cn == "Clouds" then
if disableWeather then
if fb.origCloudsEnabled == nil then fb.origCloudsEnabled = inst.Enabled end
if inst.Enabled then inst.Enabled = false end
end
return
end
if stripTextures and inMap then
if cn == "Decal" or cn == "Texture" then
if fb.origTextures[inst] == nil then fb.origTextures[inst] = inst.Transparency end
if inst.Transparency ~= 1 then inst.Transparency = 1 end
return
elseif cn == "SurfaceAppearance" and fb.saStorage then
if fb.origSurfaceApps[inst] == nil and inst.Parent then
fb.origSurfaceApps[inst] = inst.Parent
pcall(function() inst.Parent = fb.saStorage end)
end
return
end
end
if not FPS_BOOST_CLASSES[cn] then return end
if not disableWeather and isWeatherInst(inst) then return end
if trackOrig and fb.origEffects[inst] == nil then
fb.origEffects[inst] = inst.Enabled
end
if inst.Enabled then inst.Enabled = false end
end
fb.pendingQueue = fb.pendingQueue or {}
table.clear(fb.pendingQueue)
fb.pendingHead = 1
fb.pendingTail = 0
fb.drainActive = false
local function processPendingInst(inst)
if not inst or not inst.Parent then return end
local cn = inst.ClassName
if cn == "Clouds" then
if disableWeather then
if fb.origCloudsEnabled == nil then fb.origCloudsEnabled = inst.Enabled end
if inst.Enabled then inst.Enabled = false end
end
return
end
local isTex = stripTextures and (cn == "Decal" or cn == "Texture" or cn == "SurfaceAppearance")
if isTex then
if isUnderMap(inst) then disableEffect(inst, true, true) end
return
end
if not FPS_BOOST_CLASSES[cn] then return end
if not disableWeather and isWeatherInst(inst) then return end
if inst.Enabled then
if not isTransientDesc(inst) and fb.origEffects[inst] == nil then
fb.origEffects[inst] = true
end
inst.Enabled = false
end
end
if not fb.descConn then
fb.descConn = workspace.DescendantAdded:Connect(function(inst)
if not fb.active or not state.alive then return end
local cn = inst.ClassName
if cn == "Clouds" then
if disableWeather then
if fb.origCloudsEnabled == nil then fb.origCloudsEnabled = inst.Enabled end
if inst.Enabled then inst.Enabled = false end
end
return
end
if FPS_BOOST_CLASSES[cn] then
if not disableWeather and isWeatherInst(inst) then return end
if inst.Enabled then
if not isTransientDesc(inst) and fb.origEffects[inst] == nil then
fb.origEffects[inst] = true
end
inst.Enabled = false
end
return
end
if not (stripTextures and (cn == "Decal" or cn == "Texture" or cn == "SurfaceAppearance")) then
return
end
local q = fb.pendingQueue
local tail = fb.pendingTail + 1
fb.pendingTail = tail
q[tail] = inst
if not fb.drainActive then
fb.drainActive = true
task.spawn(function()
while fb.active and state.alive and fb.token == myToken do
RunService.Heartbeat:Wait()
if not fb.active or not state.alive or fb.token ~= myToken then break end
local count = 0
while fb.pendingHead <= fb.pendingTail and count < 100 do
local h = fb.pendingHead
local item = q[h]
q[h] = nil
fb.pendingHead = h + 1
processPendingInst(item)
count += 1
end
if fb.pendingHead > fb.pendingTail then
table.clear(q)
fb.pendingHead = 1
fb.pendingTail = 0
fb.drainActive = false
break
end
end
if fb.token == myToken then
fb.drainActive = false
end
end)
end
end)
end
local function applyDragonstormFx()
local fx = ReplicatedStorage:FindFirstChild("FX")
local gm1 = fx and fx:FindFirstChild("Gun_M1")
local dsM1 = gm1 and gm1:FindFirstChild("Dragonstorm_M1")
if not dsM1 then return false end
fb.origDragonstormFx = fb.origDragonstormFx or {}
local savedMap = fb.origDragonstormFx
local explode = dsM1:FindFirstChild("Explode")
if explode then
local emitters = {}
local keep = nil
for _, d in ipairs(explode:GetDescendants()) do
if d:IsA("ParticleEmitter") and d:GetAttribute("VfxDrop") ~= true then
table.insert(emitters, d)
if not keep and d.Name == "Impact" then
keep = d
end
end
end
if not keep then
for _, d in ipairs(emitters) do
if (tonumber(d:GetAttribute("EmitCount")) or 0) > 0 then
keep = d
break
end
end
end
for _, d in ipairs(emitters) do
if savedMap[d] == nil then
if d == keep then
savedMap[d] = { emitCount = d:GetAttribute("EmitCount"), lifetime = d.Lifetime }
else
savedMap[d] = { emitCount = d:GetAttribute("EmitCount") }
end
end
pcall(function()
if d == keep then
d:SetAttribute("EmitCount", 1)
d.Lifetime = NumberRange.new(0.06, 0.10)
else
d:SetAttribute("EmitCount", 0)
end
end)
end
end
for _, partName in ipairs({ "MiniCrackle1", "MiniCrackle2" }) do
local mc = dsM1:FindFirstChild(partName)
if mc then
for _, d in ipairs(mc:GetDescendants()) do
if d:IsA("ParticleEmitter") then
local isVfxDrop = (d:GetAttribute("VfxDrop") == true)
local origEmit = (not isVfxDrop) and d:GetAttribute("EmitCount") or nil
if savedMap[d] == nil then
savedMap[d] = { enabled = d.Enabled, rate = d.Rate, emitCount = origEmit }
end
pcall(function()
d.Enabled = false
d.Rate = 0
if not isVfxDrop and origEmit ~= nil then
d:SetAttribute("EmitCount", 0)
end
end)
elseif d:IsA("Trail") then
if savedMap[d] == nil then
savedMap[d] = { enabled = d.Enabled }
end
pcall(function()
d.Enabled = false
end)
end
end
end
end
return true
end
if not applyDragonstormFx() then
task.delay(3, function()
if fb.active and state.alive and fb.token == myToken then
applyDragonstormFx()
end
end)
end
task.spawn(function()
local scanned = 0
local mapFolder = cachedMapFolder or workspace:FindFirstChild("Map")
for _, top in ipairs(workspace:GetChildren()) do
if not fb.active or not state.alive or fb.token ~= myToken then return end
local isTransient = (FPS_TRANSIENT_FOLDERS[top.Name] == true)
local inMap = (mapFolder ~= nil and top == mapFolder)
if not isTransient then
disableEffect(top, true, inMap)
if inMap then
for _, islandChild in ipairs(top:GetChildren()) do
if not fb.active or not state.alive or fb.token ~= myToken then return end
disableEffect(islandChild, true, true)
local sub = islandChild:GetDescendants()
for i = 1, #sub do
if not fb.active or not state.alive or fb.token ~= myToken then return end
disableEffect(sub[i], true, true)
scanned += 1
if scanned % 800 == 0 then task.wait() end
end
sub = nil
end
else
local sub = top:GetDescendants()
for i = 1, #sub do
if not fb.active or not state.alive or fb.token ~= myToken then return end
disableEffect(sub[i], true, false)
scanned += 1
if scanned % 800 == 0 then task.wait() end
end
sub = nil
end
end
end
end)
else
if fb.descConn then pcall(function() fb.descConn:Disconnect() end); fb.descConn = nil end
if fb.lightingConn then pcall(function() fb.lightingConn:Disconnect() end); fb.lightingConn = nil end
if fb.pendingQueue then table.clear(fb.pendingQueue) end
fb.pendingHead = 1
fb.pendingTail = 0
fb.drainActive = false
if not fb.active and fb.origGlobalShadows == nil and not fb.origWater and fb.origFastMode == nil
and fb.origCloudsEnabled == nil and next(fb.origEffects) == nil
and next(fb.origTextures) == nil and next(fb.origSurfaceApps) == nil
and (not fb.origDragonstormFx or next(fb.origDragonstormFx) == nil) then
return
end
fb.active = false
if fb.origFastMode ~= nil then
if not cfg.autoGameFastModeEnabled then
pcall(function()
local gMod = ReplicatedStorage:FindFirstChild("Global")
local g = gMod and require(gMod)
if type(g) == "table" then g.FastMode = fb.origFastMode end
end)
end
fb.origFastMode = nil
end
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
if fb.origCloudsEnabled ~= nil then
local terrain = workspace.Terrain
local clouds = terrain and terrain:FindFirstChildOfClass("Clouds")
if clouds then pcall(function() clouds.Enabled = fb.origCloudsEnabled end) end
fb.origCloudsEnabled = nil
end
for inst, origEnabled in pairs(fb.origEffects) do
if inst and inst.Parent then pcall(function() inst.Enabled = origEnabled end) end
fb.origEffects[inst] = nil
end
for inst, origTrans in pairs(fb.origTextures) do
if inst and inst.Parent then pcall(function() inst.Transparency = origTrans end) end
fb.origTextures[inst] = nil
end
for sa, origParent in pairs(fb.origSurfaceApps) do
if sa and origParent and origParent.Parent then
pcall(function() sa.Parent = origParent end)
end
fb.origSurfaceApps[sa] = nil
end
if fb.origDragonstormFx then
for inst, orig in pairs(fb.origDragonstormFx) do
if inst and inst.Parent then
pcall(function()
if orig.enabled ~= nil then inst.Enabled = orig.enabled end
if orig.rate ~= nil then inst.Rate = orig.rate end
if orig.lifetime ~= nil then inst.Lifetime = orig.lifetime end
if orig.emitCount ~= nil then inst:SetAttribute("EmitCount", orig.emitCount) end
end)
end
fb.origDragonstormFx[inst] = nil
end
end
if fb.saStorage then
pcall(function() fb.saStorage:Destroy() end)
fb.saStorage = nil
end
end
end
local FOG_CONTAINERS = {
Fog = true,
FogBanks = true,
CaveFog = true,
WhiteoutAir = true,
SeaRimAir = true,
}
function uiRefs.setRemoveFog(enabled)
if enabled then
if not state.origFog then
local atmosMap = setmetatable({}, { __mode = "k" })
for _, v in ipairs(Lighting:GetChildren()) do
if v:IsA("Atmosphere") then
atmosMap[v] = { density = v.Density, haze = v.Haze, glare = v.Glare }
end
end
local postFX = setmetatable({}, { __mode = "k" })
for _, fxName in ipairs({ "EnvironmentBlurEffect", "EnvironmentDepthOfFieldEffect" }) do
local fx = Lighting:FindFirstChild(fxName)
if fx and fx:IsA("PostEffect") then
postFX[fx] = fx.Enabled
end
end
local vtMod, fogBanksWasOn = nil, true
pcall(function()
local util = ReplicatedStorage:FindFirstChild("Util")
local mod = util and util:FindFirstChild("VisualToggles")
if mod then
vtMod = require(mod)
if type(vtMod) == "table" and type(vtMod.isOn) == "function" then
fogBanksWasOn = vtMod.isOn("FogBanks")
end
end
end)
local envLayer = nil
pcall(function()
local mods = ReplicatedStorage:FindFirstChild("Modules")
local leMod = mods and mods:FindFirstChild("LightingEnvironment")
if leMod then
local le = require(leMod)
local env = (type(le) == "table" and type(le.get) == "function") and le.get() or nil
if env and type(env.CreateLayer) == "function" then
envLayer = env:CreateLayer("J4F_RemoveFog", 9999999, {
AtmosphereEnabled = false,
Atmosphere = { Density = 0, Haze = 0, Glare = 0, Offset = 0 },
Lighting = { FogEnd = 1e9, FogStart = 0 },
BlurEffect = { Size = 0 },
DepthOfFieldEffect = { FarIntensity = 0, NearIntensity = 0 },
}, 1)
end
end
end)
state.origFog = {
fogEnd = Lighting.FogEnd,
fogStart = Lighting.FogStart,
fakeFogAttr = Lighting:GetAttribute("FakeFog"),
atmos = atmosMap,
postFX = postFX,
vtMod = vtMod,
fogBanksWasOn = fogBanksWasOn,
envLayer = envLayer,
childConn = nil,
guiConn = nil,
folderConns = {},
loopToken = 0,
hiddenParts = setmetatable({}, { __mode = "k" }),
hiddenVfx = setmetatable({}, { __mode = "k" }),
hiddenGuis = setmetatable({}, { __mode = "k" }),
watchedFolders = setmetatable({}, { __mode = "k" }),
}
end
local fogState = state.origFog
pcall(function()
if fogState.vtMod and type(fogState.vtMod.set) == "function" then
fogState.vtMod.set("FogBanks", false)
end
end)
local function hideFogPart(inst)
if not inst then return end
if inst:IsA("BasePart") then
if inst.LocalTransparencyModifier ~= 1 then
inst.LocalTransparencyModifier = 1
end
fogState.hiddenParts[inst] = true
elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
if fogState.hiddenVfx[inst] == nil then
fogState.hiddenVfx[inst] = inst.Enabled
end
if inst.Enabled then inst.Enabled = false end
end
end
local function hideFogGui(gui)
if gui and gui.Name == "CaveFogHaze" and gui:IsA("LayerCollector") then
if fogState.hiddenGuis[gui] == nil then
fogState.hiddenGuis[gui] = gui.Enabled
end
if gui.Enabled then gui.Enabled = false end
end
end
local function watchFogFolder(folder)
if not folder or fogState.watchedFolders[folder] then return end
fogState.watchedFolders[folder] = true
for _, ch in ipairs(folder:GetDescendants()) do
hideFogPart(ch)
end
local conn = folder.DescendantAdded:Connect(function(inst)
if state.origFog and state.alive then hideFogPart(inst) end
end)
table.insert(fogState.folderConns, conn)
end
for cName in pairs(FOG_CONTAINERS) do
watchFogFolder(workspace:FindFirstChild(cName))
end
if not fogState.wsChildAttached then
fogState.wsChildAttached = true
local wc = workspace.ChildAdded:Connect(function(ch)
if not state.origFog or not state.alive then return end
if FOG_CONTAINERS[ch.Name] then
watchFogFolder(ch)
end
end)
table.insert(fogState.folderConns, wc)
end
local pg = player:FindFirstChildOfClass("PlayerGui")
if pg then
hideFogGui(pg:FindFirstChild("CaveFogHaze"))
if not fogState.guiConn then
fogState.guiConn = pg.ChildAdded:Connect(function(ch)
if state.origFog and state.alive then hideFogGui(ch) end
end)
end
end
local function applyFogNow()
if Lighting.FogEnd < 1e8 then Lighting.FogEnd = 1e9 end
if Lighting.FogStart ~= 0 then Lighting.FogStart = 0 end
if Lighting:GetAttribute("FakeFog") == true then Lighting:SetAttribute("FakeFog", false) end
if not fogState.envLayer then
for obj in pairs(fogState.atmos) do
if obj and obj.Parent then
if obj.Density ~= 0 then obj.Density = 0 end
if obj.Haze ~= 0 then obj.Haze = 0 end
if obj.Glare ~= 0 then obj.Glare = 0 end
end
end
for fx in pairs(fogState.postFX) do
if fx and fx.Parent and fx.Enabled then fx.Enabled = false end
end
end
if fogState.hiddenParts then
for part in pairs(fogState.hiddenParts) do
if part and part.Parent then
if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
else
fogState.hiddenParts[part] = nil
end
end
end
if fogState.hiddenVfx then
for vfx in pairs(fogState.hiddenVfx) do
if vfx and vfx.Parent then
if vfx.Enabled then vfx.Enabled = false end
else
fogState.hiddenVfx[vfx] = nil
end
end
end
if fogState.hiddenGuis then
for gui in pairs(fogState.hiddenGuis) do
if gui and gui.Parent then
if gui.Enabled then gui.Enabled = false end
else
fogState.hiddenGuis[gui] = nil
end
end
end
end
if not fogState.childConn then
fogState.childConn = Lighting.ChildAdded:Connect(function(ch)
if not state.origFog or not state.alive then return end
if fogState.envLayer then return end
if ch:IsA("Atmosphere") then
if fogState.atmos[ch] == nil then
fogState.atmos[ch] = { density = ch.Density, haze = ch.Haze, glare = ch.Glare }
end
ch.Density = 0; ch.Haze = 0; ch.Glare = 0
elseif (ch.Name == "EnvironmentBlurEffect" or ch.Name == "EnvironmentDepthOfFieldEffect") and ch:IsA("PostEffect") then
if fogState.postFX[ch] == nil then fogState.postFX[ch] = ch.Enabled end
ch.Enabled = false
end
end)
end
pcall(applyFogNow)
pcall(function() RunService:UnbindFromRenderStep("J4F_RemoveFog") end)
fogState.loopToken = (fogState.loopToken or 0) + 1
local myFogTok = fogState.loopToken
task.spawn(function()
while state.alive and state.origFog == fogState and fogState.loopToken == myFogTok do
task.wait(0.5)
if not state.alive or state.origFog ~= fogState or fogState.loopToken ~= myFogTok then break end
pcall(applyFogNow)
end
end)
elseif state.origFog then
local fogState = state.origFog
local hadEnvLayer = fogState.envLayer ~= nil
fogState.loopToken = (fogState.loopToken or 0) + 1
pcall(function() RunService:UnbindFromRenderStep("J4F_RemoveFog") end)
if fogState.envLayer then
pcall(function() fogState.envLayer:Destroy(0) end)
fogState.envLayer = nil
end
if fogState.guiConn then pcall(function() fogState.guiConn:Disconnect() end); fogState.guiConn = nil end
if fogState.childConn then pcall(function() fogState.childConn:Disconnect() end); fogState.childConn = nil end
if fogState.folderConns then
for i = 1, #fogState.folderConns do
pcall(function() fogState.folderConns[i]:Disconnect() end)
end
table.clear(fogState.folderConns)
end
pcall(function()
if fogState.vtMod and type(fogState.vtMod.set) == "function" then
fogState.vtMod.set("FogBanks", fogState.fogBanksWasOn ~= false)
end
Lighting:SetAttribute("FakeFog", fogState.fakeFogAttr)
Lighting.FogEnd = fogState.fogEnd
Lighting.FogStart = fogState.fogStart
if not hadEnvLayer then
for obj, orig in pairs(fogState.atmos) do
if obj and obj.Parent then
obj.Density = orig.density
obj.Haze = orig.haze
obj.Glare = orig.glare
end
end
for fx, origEnabled in pairs(fogState.postFX) do
if fx and fx.Parent then fx.Enabled = origEnabled end
end
end
if fogState.hiddenParts then
for part in pairs(fogState.hiddenParts) do
if part and part.Parent then part.LocalTransparencyModifier = 0 end
fogState.hiddenParts[part] = nil
end
end
if fogState.hiddenVfx then
for vfx, origEnabled in pairs(fogState.hiddenVfx) do
if vfx and vfx.Parent then vfx.Enabled = origEnabled end
fogState.hiddenVfx[vfx] = nil
end
end
if fogState.hiddenGuis then
for gui, origEnabled in pairs(fogState.hiddenGuis) do
if gui and gui.Parent then gui.Enabled = origEnabled end
fogState.hiddenGuis[gui] = nil
end
end
local fogFolder = workspace:FindFirstChild("Fog")
if fogFolder then
for _, ch in ipairs(fogFolder:GetChildren()) do
if ch:IsA("BasePart") then ch.LocalTransparencyModifier = 0 end
end
end
end)
state.origFog = nil
end
end
function uiRefs.setInfiniteZoom(enabled)
if enabled then
if state.origMaxZoom == nil then
pcall(function() state.origMaxZoom = player.CameraMaxZoomDistance end)
end
pcall(function() player.CameraMaxZoomDistance = 1500 end)
elseif state.origMaxZoom ~= nil then
pcall(function() player.CameraMaxZoomDistance = state.origMaxZoom end)
state.origMaxZoom = nil
end
end
function uiRefs.setDisableDamageCounter(enabled)
local wantEnabled = not (enabled == true)
pcall(function()
local assets = ReplicatedStorage:FindFirstChild("Assets")
local guiDir = assets and assets:FindFirstChild("GUI")
local tmpl = guiDir and guiDir:FindFirstChild("DamageCounter")
if tmpl then
if tmpl:IsA("BillboardGui") or tmpl:IsA("ScreenGui") then
tmpl.Enabled = wantEnabled
elseif tmpl:IsA("GuiObject") then
tmpl.Visible = wantEnabled
end
end
local pg = player:FindFirstChild("PlayerGui")
if pg then
for _, ch in ipairs(pg:GetChildren()) do
if ch.Name == "DamageCounter" then
if ch:IsA("ScreenGui") or ch:IsA("BillboardGui") then
ch.Enabled = wantEnabled
elseif ch:IsA("GuiObject") then
ch.Visible = wantEnabled
end
end
end
end
end)
end
local KEN_FX_NAMES = { "KenColor", "ColorCorrection", "Blur" }
local function applyRemoveKenEffect(enabled)
local wantOn = (enabled == true)
for i = 1, #KEN_FX_NAMES do
local obj = Lighting:FindFirstChild(KEN_FX_NAMES[i])
if obj and obj:IsA("PostEffect") then
if wantOn then
if obj.Name == "KenColor" or (obj:IsA("BlurEffect") and obj.Size > 0) then
obj.Enabled = false
elseif obj:IsA("ColorCorrectionEffect") and obj.TintColor ~= Color3.new(1, 1, 1) and obj.Name:lower():find("ken") then
obj.Enabled = false
end
elseif obj.Name == "KenColor" then
obj.Enabled = true
end
end
end
local pg = player:FindFirstChild("PlayerGui")
local kenGui = pg and (pg:FindFirstChild("Ken") or pg:FindFirstChild("ObservationOverlay"))
if kenGui then
if kenGui:IsA("ScreenGui") then
kenGui.Enabled = not wantOn
elseif kenGui:IsA("GuiObject") then
kenGui.Visible = not wantOn
end
end
end
function uiRefs.setRemoveKenEffect(enabled)
pcall(applyRemoveKenEffect, enabled)
end
function uiRefs.setAfkRenderMode(mode)
if state.afkOverlayGui then
pcall(function() state.afkOverlayGui:Destroy() end)
state.afkOverlayGui = nil
end
if not mode or mode == "Tat (Binh Thuong)" then
pcall(function() RunService:Set3dRenderingEnabled(true) end)
return
end
local isWhite = tostring(mode):find("Trang", 1, true) ~= nil
pcall(function()
local root = (type(gethui) == "function" and pcall(gethui) and gethui()) or game:GetService("CoreGui")
local old = root:FindFirstChild("J4F_AfkOverlay")
if old then old:Destroy() end
local sg = Instance.new("ScreenGui")
sg.Name = "J4F_AfkOverlay"
sg.IgnoreGuiInset = true
sg.ResetOnSpawn = false
sg.DisplayOrder = 50
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = isWhite and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
bg.BorderSizePixel = 0
bg.Parent = sg
local btn = Instance.new("TextButton")
btn.Size = UDim2.fromOffset(180, 34)
btn.Position = UDim2.new(0.5, -90, 0, 18)
btn.BackgroundColor3 = isWhite and Color3.fromRGB(30, 30, 35) or Color3.fromRGB(235, 235, 240)
btn.TextColor3 = isWhite and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
btn.Font = Enum.Font.GothamSemibold
btn.TextSize = 13
btn.Text = "Tat Man Hinh AFK"
btn.AutoButtonColor = true
btn.Parent = sg
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = btn
btn.MouseButton1Click:Connect(function()
cfg.afkRenderMode = "Tat (Binh Thuong)"
uiRefs.setAfkRenderMode("Tat (Binh Thuong)")
if uiRefs.syncAll then uiRefs.syncAll() end
end)
sg.Parent = root
state.afkOverlayGui = sg
RunService:Set3dRenderingEnabled(false)
end)
end
function features.syncAutoRejoin()
state.rejoinPollToken = (state.rejoinPollToken or 0) + 1
if state.rejoinConn then
pcall(function() state.rejoinConn:Disconnect() end)
state.rejoinConn = nil
end
if state.rejoinErrConn then
pcall(function() state.rejoinErrConn:Disconnect() end)
state.rejoinErrConn = nil
end
if not cfg.autoRejoinEnabled then
runtime.autoRejoinBusy = false
return
end
local setId = setthreadidentity or setidentity
if type(setId) == "function" then
pcall(setId, 8)
end
local function triggerAutoRejoin()
if not state.alive or not cfg.autoRejoinEnabled or runtime.autoRejoinBusy then return end
runtime.autoRejoinBusy = true
pcall(function() cfgMgr.flushSave() end)
runtime.hopReexecQueued = false
queueHubOnTeleport(true)
task.spawn(function()
local delays = { 1.5, 3, 5, 7, 10, 10, 12, 15, 15, 20 }
for attempt = 1, #delays do
if not state.alive or not cfg.autoRejoinEnabled then break end
task.wait(delays[attempt])
if not state.alive or not cfg.autoRejoinEnabled then break end
pcall(function()
TeleportService:Teleport(game.PlaceId, player)
end)
end
runtime.autoRejoinBusy = false
end)
end
local overlay = state.promptOverlay
if not (overlay and overlay.Parent) then
pcall(function()
local cg = game:GetService("CoreGui")
local promptGui = cg and cg:FindFirstChild("RobloxPromptGui")
overlay = promptGui and promptGui:FindFirstChild("promptOverlay") or nil
if overlay then state.promptOverlay = overlay end
end)
end
if overlay then
pcall(function()
if overlay:FindFirstChild("ErrorPrompt") then
triggerAutoRejoin()
end
state.rejoinConn = overlay.ChildAdded:Connect(function(ch)
if state.alive and cfg.autoRejoinEnabled and ch.Name == "ErrorPrompt" then
triggerAutoRejoin()
end
end)
end)
end
pcall(function()
local gs = game:GetService("GuiService")
state.rejoinErrConn = gs.ErrorMessageChanged:Connect(function()
if not state.alive or not cfg.autoRejoinEnabled then return end
local okM, msg = pcall(function() return gs:GetErrorMessage() end)
local okC, code = pcall(function() return gs:GetErrorCode() end)
if (okM and type(msg) == "string" and msg ~= "")
or (okC and code ~= nil and code ~= Enum.ConnectionError.OK) then
triggerAutoRejoin()
end
end)
end)
if not state.rejoinConn and not state.rejoinErrConn then
local myTok = state.rejoinPollToken
task.spawn(function()
local gs = nil
pcall(function() gs = game:GetService("GuiService") end)
while state.alive and cfg.autoRejoinEnabled and state.rejoinPollToken == myTok do
local hit = false
if overlay and overlay.Parent then
local okP, ep = pcall(function() return overlay:FindFirstChild("ErrorPrompt") end)
if okP and ep then hit = true end
end
if not hit and gs then
local okM, msg = pcall(function() return gs:GetErrorMessage() end)
local okC, code = pcall(function() return gs:GetErrorCode() end)
if (okM and type(msg) == "string" and msg ~= "")
or (okC and code ~= nil and code ~= Enum.ConnectionError.OK) then
hit = true
end
end
if hit then
triggerAutoRejoin()
break
end
task.wait(2.0)
end
end)
end
end
function features.autoSelectTeamIfNeeded()
if not runtime.teamWatcherAttached then
runtime.teamWatcherAttached = true
trackConn(player:GetPropertyChangedSignal("Team"):Connect(function()
if not state.alive then return end
local t = player.Team
if t and (t.Name == "Pirates" or t.Name == "Marines") and cfg.savedTeam ~= t.Name then
cfg.savedTeam = t.Name
if cfgMgr and cfgMgr.scheduleSave then cfgMgr.scheduleSave() end
end
end))
end
if not (cfg.autoRejoinEnabled or cfg.autoLoadFarmToggles) then return end
local needTeam = (player.Team == nil)
if not needTeam and not player.Character then
local pg = player:FindFirstChild("PlayerGui")
local main = pg and pg:FindFirstChild("Main")
local ct = main and main:FindFirstChild("ChooseTeam")
if ct and ct.Visible then needTeam = true end
end
if not needTeam then return end
local wantTeam = (cfg.savedTeam == "Marines") and "Marines" or "Pirates"
task.spawn(function()
for _ = 1, 6 do
if not state.alive then break end
if player.Team ~= nil and player.Character ~= nil then break end
local commF = getCommF()
if commF then
pcall(function() commF:InvokeServer("SetTeam", wantTeam) end)
end
task.wait(1.2)
end
end)
end
function features.syncAdminHop()
if state.adminHopConn then
pcall(function() state.adminHopConn:Disconnect() end)
state.adminHopConn = nil
end
if not cfg.autoHopAdminEnabled then return end
state.adminHopConn = Players.PlayerAdded:Connect(function(p)
if not state.alive or not cfg.autoHopAdminEnabled or p == player then return end
local isAdmin = false
pcall(function()
if p:GetAttribute("Admin") == true or p:GetRankInGroup(4372130) >= 100 then
isAdmin = true
end
end)
if isAdmin then
notify("Anti Admin", "Phat hien Admin vao server (" .. p.Name .. "), dang hop ngay!", nil, 4)
if Hub.executeHop then Hub.executeHop() end
end
end)
end
function features.stepAutoStat()
if not cfg.autoStatEnabled then return end
local data = player:FindFirstChild("Data")
local pts = data and data:FindFirstChild("Points")
if not pts or pts.Value <= 0 then return end
local commF = getCommF()
if not commF then return end
local amt = math.min(pts.Value, math.max(1, math.floor(tonumber(cfg.statPointsPerTick) or 5)))
pcall(function() commF:InvokeServer("AddPoint", cfg.statSelect or "Melee", amt) end)
end
function features.updateCandyStatus()
if not uiRefs or not uiRefs.candyStatusPara or (Window and Window.Minimized) or uiRefs.activeTabIndex ~= 5 then return end
local candies = (features.getCandyCount and features.getCandyCount()) or 0
local desc = string.format("Candies: %d | Hop qua da pha: %d", candies, runtime.autoCandyBoxesBroken or 0)
if desc ~= runtime.lastCandyStatusText then
runtime.lastCandyStatusText = desc
pcall(function() uiRefs.candyStatusPara:SetDesc(desc) end)
end
end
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
function uiRefs.refreshActiveTabStatus()
if not state.alive or (Window and Window.Minimized) then return end
local idx = uiRefs.activeTabIndex
if idx == 1 then
uiRefs.updateStatusTab(true)
elseif idx == 3 then
if runtime.pvpDropdownDirty and uiRefs.refreshPvpDropdowns then
runtime.pvpDropdownDirty = false
uiRefs.refreshPvpDropdowns()
end
elseif idx == 4 then
if uiRefs.updateFarmStatus then uiRefs.updateFarmStatus() end
if Hub.updateEliteStatus then Hub.updateEliteStatus() end
elseif idx == 5 then
if features.updateCandyStatus then features.updateCandyStatus() end
if features.updateChristmasStatuses then features.updateChristmasStatuses(true) end
elseif idx == 6 and uiRefs.moonStatusPara then
local _, moonStr, _, mInfo = features.getMoonInfo()
local mDesc = (mInfo and mInfo.fullDesc) or moonStr
runtime.lastMoonStatusText = mDesc
pcall(function() uiRefs.moonStatusPara:SetDesc(mDesc) end)
elseif idx == 7 then
if Hub.updateBoatSpeeds then Hub.updateBoatSpeeds(false) end
if features.updateFishStatus then features.updateFishStatus(nil) end
if features.updateFishLockStatus then features.updateFishLockStatus() end
elseif idx == 10 then
uiRefs.updateServerStatus()
elseif idx == 11 then
uiRefs.updateConfigStatus()
end
end
function uiRefs.applyLoadedConfigEffects()
pcall(function() Fluent:SetTheme(cfg.uiTheme or "Dark") end)
if uiRefs.applyControlTheme then uiRefs.applyControlTheme() end
pcall(function() Fluent:ToggleTransparency(cfg.uiTransparency ~= false) end)
pcall(function() Fluent:ToggleAcrylic(cfg.uiAcrylic == true) end)
local kc = cfgMgr.resolveKeyCode(cfg.uiMinimizeKey, Enum.KeyCode.RightControl)
pcall(function()
Fluent.MinimizeKey = kc
Window.MinimizeKey = kc
end)
if cfg.autoGameFastModeEnabled and uiRefs.setGameFastMode then
uiRefs.setGameFastMode(true)
end
uiRefs.setFpsBoost(cfg.fpsBoostEnabled == true)
if features.updateFishLockStatus then features.updateFishLockStatus(true) end
uiRefs.setRemoveFog(cfg.removeFogEnabled == true)
uiRefs.setInfiniteZoom(cfg.infiniteZoomEnabled == true)
uiRefs.setDisableDamageCounter(cfg.disableDamageCounter == true)
uiRefs.setRemoveKenEffect(cfg.removeKenEffectEnabled == true)
uiRefs.setAfkRenderMode(cfg.afkRenderMode)
features.syncAutoRejoin()
features.syncAdminHop()
if Hub.syncPvpModeFlags then Hub.syncPvpModeFlags() end
if Hub.syncSilentAimHook then Hub.syncSilentAimHook() end
if cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
if Hub.ensureGunTargetHook then Hub.ensureGunTargetHook() end
end
if Hub.syncCombatConnections then Hub.syncCombatConnections() end
if Hub.syncDungeonLoop then Hub.syncDungeonLoop() end
if Hub.applyFastM1 then Hub.applyFastM1() end
if Hub.applyCharMovementAttrs then Hub.applyCharMovementAttrs() end
if Hub.syncWaterWalkFoam then Hub.syncWaterWalkFoam() end
if Hub.updateBoatSpeeds then Hub.updateBoatSpeeds(true) end
if not cfg.bringMobEnabled and Hub.releaseAllBroughtMobs then Hub.releaseAllBroughtMobs() end
if uiRefs.updateBringMobStyleUi then uiRefs.updateBringMobStyleUi() end
if uiRefs.updateFarmTweenStyleUi then uiRefs.updateFarmTweenStyleUi() end
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
if not cfg.flyBoatEnabled and Hub.releaseBoat then Hub.releaseBoat() end
if not cfg.pvpSpectateEnabled and Hub.restoreSpectateCamera then Hub.restoreSpectateCamera() end
if not cfg.espEnabled and Hub.clearBillboardMap then Hub.clearBillboardMap(state.espBillboards) end
if not cfg.fruitEspEnabled and Hub.clearBillboardMap then Hub.clearBillboardMap(state.fruitEspBillboards) end
if not cfg.berryEspEnabled then
if Hub.clearBerryESP then Hub.clearBerryESP() end
else
if Hub.updateBerryESP then Hub.updateBerryESP() end
end
if features.updateFlowerESP then features.updateFlowerESP() end
if features.updateMirageGearESP then features.updateMirageGearESP() end
if features.syncBlazeEmberConn then features.syncBlazeEmberConn() end
if features.syncDracoFireFlowerConn then features.syncDracoFireFlowerConn() end
if features.syncFishingConn then features.syncFishingConn() end
if Hub.updateIslandESP then Hub.updateIslandESP() end
for _, tt in ipairs({ "self", "others", "mob" }) do
if not cfg.hitboxEnabled[tt] and Hub.disableHitbox then Hub.disableHitbox(tt) end
end
uiRefs.refreshActiveTabStatus()
end
end
do
local Fluent = Hub.Fluent
local Window = Hub.Window
local notify = Hub.notify
local extractDropdownSingle = Hub.extractDropdownSingle
local extractDropdownItems = Hub.extractDropdownItems
local bindSync = Hub.bindSync
local loadStartedAt = os.clock()
uiRefs.registerTab(1, "Trang Thai", "home", function(TabStatus)
local SecQuick = TabStatus:Section("Thao Tac Nhanh (Quick Actions)")
SecQuick:Button({
Title = "Dung Moi Auto Farm (1 Click)",
Desc = "Tat nhanh tat ca farm, aura, tween dao va tha quai",
Callback = function() if uiRefs.stopAllFarm then uiRefs.stopAllFarm() end end,
})
SecQuick:Button({
Title = "Vao Hai Tac (Pirates)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("SetTeam", "Pirates") end) end end,
})
SecQuick:Button({
Title = "Vao Hai Quan (Marines)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("SetTeam", "Marines") end) end end,
})
local SecStatEvents = TabStatus:Section("Thoi Gian Su Kien (Pirate Raid & Factory)")
uiRefs.statusPirateRaidPara = SecStatEvents:Paragraph({ Title = "Pirate Raid (Castle - Sea 3)", Desc = "Dang kiem tra..." })
uiRefs.statusFactoryPara = SecStatEvents:Paragraph({ Title = "Factory Raid / Core (Sea 2)", Desc = "Dang kiem tra..." })
SecStatEvents:Button({
Title = "Check Thoi Gian Factory & Pirate Raid Ngay",
Desc = "Hien thong bao nhanh thoi gian con lai cua Pirate Raid (Sea 3) & Factory (Sea 2)",
Callback = function()
local _, pDesc = features.getPirateRaidStatus()
local _, fDesc = features.getFactoryStatus()
uiRefs.updateStatusTab(true)
notify("Factory & Pirate Raid", "Pirate Raid: " .. pDesc .. "\nFactory: " .. fDesc, nil, 6)
end,
})
local SecStatMoon = TabStatus:Section("Check Mat Trang (Moon Status)")
uiRefs.statusMoonPara = SecStatMoon:Paragraph({ Title = "Mat Trang & Gio Game", Desc = "Dang doc pha mat trang..." })
SecStatMoon:Button({
Title = "Check Moon Ngay",
Desc = "Bao ngay pha trang, gio game va uoc tinh con bao lau den Full Moon",
Callback = function()
local _, _, _, info = features.getMoonInfo()
uiRefs.updateStatusTab(true)
notify("Check Moon", info and info.fullDesc or "Chua ro pha trang", nil, 6)
end,
})
local SecStatWorld = TabStatus:Section("Dao Hiem, Trai Roi & Boss Server")
uiRefs.statusIslandsPara = SecStatWorld:Paragraph({ Title = "Dao Hiem & Trai Ac Quy", Desc = "Dang quet..." })
uiRefs.statusBossesPara = SecStatWorld:Paragraph({ Title = "Boss & Elite Trong Server", Desc = "Dang quet..." })
SecStatWorld:Button({
Title = "Lam Moi & Check Status Ngay",
Desc = "Cap nhat lai toan bo thong so trong tab Status va hien thong bao",
Callback = function()
uiRefs.updateStatusTab(true)
local islDesc, bossDesc = features.getServerEventsSnapshot()
notify("Server Status", islDesc .. "\n" .. bossDesc, nil, 6)
end,
})
SecStatWorld:Button({
Title = "Check Legendary Sword Dealer (Tu Xa)",
Desc = "Kiem tra xem Dealer kiem TTK co dang ban trong server khong",
Callback = function() features.checkLegendarySwordDealer(false) end,
})
SecStatWorld:Button({
Title = "Check Barista Haki Color (Tu Xa)",
Desc = "Kiem tra xem NPC ban mau Haki hiem co dang co trong server khong",
Callback = function() features.checkHakiColorDealer(false) end,
})
local SecStatServer = TabStatus:Section("Thong Tin Server")
uiRefs.statusOverviewPara = SecStatServer:Paragraph({ Title = "Tong Quan Server", Desc = "Dang tai thong tin server..." })
SecStatServer:Button({
Title = "Copy JobId Server",
Desc = "Sao chep JobId server hien tai de gui ban be / rejoin",
Callback = function()
local jobId = tostring(game.JobId or "")
if jobId == "" then notify("Server Status", "Khong lay duoc JobId server hien tai.", nil, 2.5); return end
local clipFn = setclipboard or toclipboard
if type(clipFn) == "function" then
local ok = pcall(clipFn, jobId)
notify("Server Status", ok and ("Da copy JobId: " .. jobId:sub(1, 14) .. "...") or "Khong the copy JobId.", nil, 2.5)
else
notify("Server Status", "JobId: " .. jobId, nil, 5)
end
end,
})
end, true)
uiRefs.registerTab(2, "Chien Dau", "swords", function(TabCombat)
local SecMelee = TabCombat:Section("Aura Melee / Sword")
SecMelee:CfgDropdown("autoEquipType", "Auto Equip Khi Farm", { "Melee", "Sword", "Blox Fruit", "Gun" })
SecMelee:CfgToggle("autoEquipEnabled", "Auto Equip Khi Khong Dung Farm", "Tu cam vu khi da chon khi Aura bat gap quai")
SecMelee:CfgToggle("auraEnabled", "Aura Melee / Sword (Fast Attack)", nil, Hub.syncCombatConnections)
SecMelee:CfgToggle("auraTargetMobs", "Danh Quai (Mobs)")
SecMelee:CfgToggle("auraTargetPlayers", "Danh Nguoi Choi (PvP)")
SecMelee:CfgSlider("auraRadius", "Aura Melee Range (Toi da 500)", 15, 500, 5)
SecMelee:CfgSlider("auraDelay", "Aura Melee Delay (giay)", 0.05, 1.0, 0.01, "Mac dinh 0.1s, toi thieu 0.05s", nil, { Float = true, MinClamp = 0.05 })
SecMelee:CfgDropdown("auraSpeedStyle", "Kieu Toc Do Aura (Style)",
{ "Super Fast (3-Phase)", "Nhanh (Render + Heartbeat)", "Thuong (Heartbeat)" },
"Super Fast chay 3 pha (RenderStepped + Stepped + Heartbeat), tach khoi gioi han FPS",
Hub.syncCombatConnections)
bindSync(SecMelee:Dropdown({
Title = "Melee Attack Mode",
Values = { "Unencode (CombatUtil)", "Encode (Net Proxy XOR)" },
Value = (cfg.auraMode == "Encode") and "Encode (Net Proxy XOR)" or "Unencode (CombatUtil)",
Callback = function(v)
local s = extractDropdownSingle(v)
if s then
cfg.auraMode = s:find("Encode") and "Encode" or "Unencode"
if cfg.auraMode == "Encode" and cfg.auraEnabled then task.spawn(Hub.refreshCombatRemotes, true) end
end
end,
}), function() return (cfg.auraMode == "Encode") and "Encode (Net Proxy XOR)" or "Unencode (CombatUtil)" end)
local SecClickAtk = TabCombat:Section("Fast Attack Tu Click (Melee / Sword)")
SecClickAtk:CfgToggle("clickFastAttackEnabled", "Bat Click Fast Attack (Tu Bam Nhanh + Tang Tam)", "Khi cam Melee/Sword va bam chuot/cham man hinh se danh nhanh & xa hon ma van an sat thuong", Hub.syncCombatConnections)
SecClickAtk:CfgSlider("clickFastAttackRange", "Tam Danh Click Fast Attack", 25, 500, 5)
SecClickAtk:CfgSlider("clickFastAttackBurst", "So Don Moi Lan Click (Burst)", 1, 3, 1)
local SecFruit = TabCombat:Section("Aura Fruit (M1 Trai)")
SecFruit:CfgToggle("auraFruitEnabled", "Aura Fruit (M1 Trai Ac Quy)", "Ho tro LeftClickRemote + MovesetV2 (casFunc tu dong moi trai nhu Ice/Light/Dark...) + CombatController, map FruitTAPCooldown = 0.95", Hub.syncCombatConnections)
SecFruit:CfgToggle("autoEquipFruit", "Tu Cam Trai Truoc Khi Danh")
SecFruit:CfgSlider("auraFruitRadius", "Aura Fruit Range (Toi da 150)", 20, 150, 5)
SecFruit:CfgSlider("auraFruitDelay", "Aura Fruit Delay (giay)", 0.035, 2.0, 0.005, "Toi thieu 0.035s (thap hon server se drop don)", nil, { Float = true, MinClamp = 0.035 })
SecFruit:CfgDropdown("fruitAimMode", "Huong Ban M1 Trai", { "Auto (Ngang + 3D)", "Horizontal (Ngang)", "3D Aim (Tren Cao)" })
SecFruit:CfgToggle("fruitSweep360", "Danh Xung Quanh 360° (Truoc/Sau/2 Ben)", "Xoay vong tung nhip qua moi quai quanh nhan vat de khong bi server chan cooldown")
SecFruit:CfgToggle("fruitClusterMode", "Gom Quai Bang Don M1 (Tam Cum / Neo)", "Ban M1 huong ve tam cum / con neo de don quai vao 1 cho (uu tien hon Xoay 360°)")
bindSync(SecFruit:Dropdown({
Title = "Chon Đon Danh M1",
Values = { "Đòn 1", "Đòn 2", "Đòn 3", "Đòn 4", "Đòn 5" },
Value = "Đòn " .. tostring(math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)),
Callback = function(v)
local s = extractDropdownSingle(v)
local n = s and tonumber(s:match("%d+"))
if n then cfg.fruitSelectedSkill = math.clamp(n, 1, 5) end
end,
}), function() return "Đòn " .. tostring(math.clamp(tonumber(cfg.fruitSelectedSkill) or 1, 1, 5)) end)
local SecGun = TabCombat:Section("Auto Shoot Gun")
SecGun:CfgToggle("autoShootGunEnabled", "Tu Dong Ban Sung (Farm Gun + Silent Quai)", "Goi CombatController:Attack theo dung reload/cooldown sung, tich hop Silent Quai rieng", function(v)
if v then Hub.ensureGunTargetHook() end
Hub.syncCombatConnections()
end)
SecGun:CfgDropdown("autoShootGunStyle", "Kieu Ban Sung Farm (Gun M1)", {
"Style 1: Thuong (Raycast)",
"Style 2: Khoa Cung 100% Trung (Xuyen Vat Can)",
}, "Style 1: ban thuong theo huong quai | Style 2: 100% trung quai trong tam sung (khong lech dan / xuyen vat can)", function()
if cfg.autoShootGunEnabled or cfg.smartMasteryEnabled then
Hub.ensureGunTargetHook()
end
end)
SecGun:CfgToggle("autoEquipGun", "Tu Cam Sung Truoc Khi Ban")
SecGun:CfgSlider("autoShootGunRange", "Tam Tu Dong Ban Sung", 50, 600, 10)
SecGun:CfgToggle("quickGunReloadEnabled", "Giam Thoi Gian Nap Dan Sung (RelicQuickReload)", "Rut ngan reload cho sung ban tung vien/bang dan (Acidum, Kabucha, Bizarre, Magma, Bazooka, Skull Guitar...); khong anh huong Dragonstorm", Hub.applyFastM1)
SecGun:CfgSlider("quickGunReloadPct", "% Giam Thoi Gian Nap Dan", 10, 90, 5, "Muc giam reload phia client (toi da toi nguong server cho phep)", Hub.applyFastM1)
local SecSkill = TabCombat:Section("Fast M1 & Auto Skill")
SecSkill:CfgToggle("fastM1Enabled", "Fast M1 (Tang Toc M1 Tach Rieng 4 He)", "Tach rieng Melee/Sword/Fruit/GunTAPCooldown (khong dung chung AttackSpeedMultiplier nen khong lam hong Dragonstorm)", Hub.applyFastM1)
SecSkill:CfgSlider("fastMeleeMultiplier", "Melee Speed Multi (MeleeTAPCooldown)", 1, 20, 1, nil, Hub.applyFastM1)
SecSkill:CfgSlider("fastSwordMultiplier", "Sword Speed Multi (SwordTAPCooldown)", 1, 20, 1, nil, Hub.applyFastM1)
SecSkill:CfgSlider("fastFruitMultiplier", "Fruit M1 Speed Multi (FruitTAPCooldown)", 1, 20, 1, "Tang toc danh thuong Trai Ac Quy (FruitTAPCooldown)", Hub.applyFastM1)
SecSkill:CfgSlider("fastGunMultiplier", "Gun Speed Multi (GunTAPCooldown)", 1, 20, 1, "Mac dinh 1x de Dragonstorm khong bi vuot tran server (0 dame); co the tang cho sung thuong", Hub.applyFastM1)
SecSkill:CfgToggle("unbreakableSkillEnabled", "Chong Ngat Chieu Khi Gong (UnbreakableAll)", "Giu chieu Fruit/Melee/Sword khong bi cat ngang khi an damage hoac dinh stun nhe", Hub.applyFastM1)
SecSkill:CfgToggle("zeroSwapDelayEnabled", "Bo Delay Doi Vu Khi & Noi Chieu (Zero Swap/Tap Lock)", "Xoa khoa cung 100ms khi doi vu khi & 33-350ms sau khi tung chieu de noi combo dinh tay", Hub.syncCombatConnections)
SecSkill:CfgToggle("autoSkillEnabled", "Auto Skill Khi Co Quai Gan", "Goi truc tiep Global.casFunc (vua chat vua tung chieu) + Silent Quai rieng", function(v)
if not v and _G.J4F_SKILL_FARM_SILENT then
_G.J4F_SKILL_FARM_SILENT.active = false
_G.J4F_SKILL_FARM_SILENT.pos = nil
_G.J4F_SKILL_FARM_SILENT.part = nil
end
Hub.syncSilentAimHook()
end)
SecSkill:CfgMultiDropdown("autoSkillKeys", "Chon Phim Skill", { "Z", "X", "C", "V", "F" }, { "Z", "X", "C", "V", "F" })
SecSkill:CfgSlider("autoSkillDelay", "Auto Skill Delay (giay)", 0.15, 2.0, 0.05, nil, nil, { Float = true })
local SecMastery = TabCombat:Section("Smart Mastery Switch")
SecMastery:CfgToggle("smartMasteryEnabled", "Bat Smart Mastery Switch", "Rut mau bang vu khi chinh -> duoi % HP tu doi sang vu khi ket lieu & tam dung Aura cu", function(v)
if v then Hub.ensureGunTargetHook() else runtime.masteryFinishActive = false end
Hub.syncSilentAimHook()
Hub.syncCombatConnections()
end)
SecMastery:CfgDropdown("masteryDrainWeapon", "Mastery: Vu Khi Rut Mau (Chinh)", { "Melee", "Sword", "Blox Fruit", "Gun" })
SecMastery:CfgDropdown("masteryFinishWeapon", "Mastery: Vu Khi Ket Lieu (Cay Mastery)", { "Blox Fruit", "Gun", "Sword", "Melee" })
SecMastery:CfgSlider("masteryHpThreshold", "Mastery: Chuyen Khi Quai Con <= % HP", 5, 85, 5)
SecMastery:CfgToggle("masteryUseM1", "Mastery: Tu Danh M1 / Ban Sung Khi Chuyen", "Tu dong ban Sung / M1 Fruit / Aura Melee-Sword bang dung mon ket lieu da chon")
SecMastery:CfgMultiDropdown("masterySkillKeys", "Mastery: Phim Skill Ket Lieu", { "Z", "X", "C", "V", "F" }, { "Z", "X", "C", "V", "F" })
local SecBuffs = TabCombat:Section("Haki & Race Buffs")
SecBuffs:CfgToggle("autoBusoEnabled", "Auto Buso Haki")
SecBuffs:CfgToggle("autoObservationEnabled", "Auto Observation (Haki Quan Sat)", "Tu bat Ken khi con song, khong bi break va chua bat", function(v) if v then Hub.tryActivateObservation(getChar()) end end)
SecBuffs:CfgToggle("autoRaceV3Enabled", "Auto Race V3")
SecBuffs:CfgToggle("autoActiveV4Enabled", "Auto Active Race V4", "Bat theo su kien day thanh RaceEnergy (tranh loi khi chet)", function(v) if v then Hub.tryActivateRaceV4(getChar()) end end)
SecBuffs:CfgToggle("removeKenEffectEnabled", "Xoa Hieu Ung Mo Man Hinh Ken (Remove Observation Effect)", "Giu tam nhin ro khi bat Haki Quan Sat", uiRefs.setRemoveKenEffect)
end)
local function clearPvpTweenCache()
runtime.pvpTweenCachedName = ""
runtime.pvpTweenCachedPlr = nil
runtime.pvpTweenCachedHRP = nil
runtime.pvpTweenCachedHum = nil
end
local function onServerPlayerListChanged()
if not state.alive then return end
if (Window and Window.Minimized) or uiRefs.activeTabIndex ~= 3 then
runtime.pvpDropdownDirty = true
elseif uiRefs.refreshPvpDropdowns then
task.defer(uiRefs.refreshPvpDropdowns)
end
end
trackConn(Players.PlayerAdded:Connect(onServerPlayerListChanged))
trackConn(Players.PlayerRemoving:Connect(onServerPlayerListChanged))
uiRefs.registerTab(3, "PvP & ESP", "crosshair", function(TabPvP)
local SecAim = TabPvP:Section("Aimbot & Target Lock")
uiRefs.pvpStatusPara = SecAim:Paragraph({ Title = "Trang Thai Muc Tieu PvP", Desc = "Chua khoa muc tieu nao." })
SecAim:CfgToggle("pvpAimEnabled", "Bat Aimbot / Target Lock", "Ho tro ca Silent Aim (khong xoay cam) lan Camera Lock (xoay cam muot)", function(v)
if not v then _G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil end
Hub.syncSilentAimHook()
end)
SecAim:CfgDropdown("pvpAimMode", "Che Do Aim", { "Silent Aim", "Camera Lock" }, nil, function(s)
if s ~= "Silent Aim" then _G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil end
Hub.syncSilentAimHook()
end)
SecAim:CfgDropdown("pvpGunM1Style", "Kieu Ban Thuong Sung (Gun M1)", {
"Style 1: Thuong / Phong Bat (Raycast)",
"Style 2: Khoa Cung FOV (100% Trung)",
}, "Style 1: ban thuong theo huong aim (de phong bat, co the truot) | Style 2: muc tieu trong FOV + trong tam sung la 100% trung (khong lech dan / xuyen vat can)", function()
if Hub.syncPvpModeFlags then Hub.syncPvpModeFlags() end
Hub.syncSilentAimHook()
end)
SecAim:CfgDropdown("pvpTargetPriority", "Uu Tien Khoa Muc Tieu (Trong FOV)",
{ "Gan Chuot (FOV)", "Nearest (Gan Nhat)", "Lowest Health (Mau Thap Nhat)" },
"Gan Chuot (mac dinh) | Nearest (gan nhan vat nhat) | Lowest Health (mau thap nhat)",
function()
if Hub.syncPvpModeFlags then Hub.syncPvpModeFlags() end
runtime.pvpLastTargetScan = 0
end)
local pvpTargetDropdown = SecAim:Dropdown({
Title = "Chon Muc Tieu",
Values = Hub.getPvpPlayerNames(),
Value = cfg.pvpTargetName,
NoAutoSave = true,
Callback = function(v)
local s = extractDropdownSingle(v)
if s then cfg.pvpTargetName = s; runtime.pvpLastTargetScan = 0 end
end,
})
local function getPvpFilterValues(selectedSet, alwaysInclude)
local seen, list = {}, {}
local function push(name)
if type(name) == "string" and name ~= "" and not seen[name:lower()] then
seen[name:lower()] = true
table.insert(list, name)
end
end
if type(alwaysInclude) == "string" then push(alwaysInclude) end
if type(selectedSet) == "table" then
for k, v in pairs(selectedSet) do if v == true then push(k) end end
end
local serverNames = {}
for _, p in ipairs(Players:GetPlayers()) do
if p ~= player then table.insert(serverNames, p.Name) end
end
table.sort(serverNames, function(a, b) return a:lower() < b:lower() end)
for _, n in ipairs(serverNames) do push(n) end
return list
end
local function getPvpTweenPlayerNames()
local list = {}
for _, p in ipairs(Players:GetPlayers()) do
if p ~= player then table.insert(list, p.Name) end
end
table.sort(list, function(a, b) return a:lower() < b:lower() end)
if #list == 0 then table.insert(list, "(Khong co nguoi choi nao)") end
return list
end
local pvpWhitelistDropdown, pvpBlacklistDropdown, pvpTweenTargetDropdown
local function refreshPvpPlayerDropdowns()
runtime.pvpDropdownDirty = false
local fresh = Hub.getPvpPlayerNames()
if pvpTargetDropdown then pvpTargetDropdown:Refresh(fresh) end
if pvpTweenTargetDropdown then pvpTweenTargetDropdown:Refresh(getPvpTweenPlayerNames()) end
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
SecAim:Button({
Title = "Lam Moi Danh Sach Nguoi Choi",
Callback = function()
local fresh = refreshPvpPlayerDropdowns()
notify("PvP", "Da cap nhat " .. math.max(#fresh - 1, 0) .. " nguoi choi.", nil, 2)
end,
})
SecAim:CfgSlider("pvpFovRadius", "Ban Kinh Vong FOV", 60, 800, 10)
SecAim:CfgToggle("pvpShowFov", "Hien Vong FOV", "Luon tat khi moi chay script, chi hien khi bat tay", nil, { NoAutoSave = true })
SecAim:CfgToggle("pvpFovCenter", "Tam FOV Giua Man Hinh (Mobile)", "Giu vong FOV o chinh giua man hinh thay vi theo con tro chuot")
SecAim:CfgSlider("pvpPrediction", "Du Doan Van Toc (Prediction)", 0.00, 0.30, 0.01, "Don dau huong chay doi thu (giay)", nil, { Float = true })
SecAim:CfgSlider("pvpCamSmooth", "Do Muot Camera Lock", 0.10, 1.00, 0.05, "0.1 = sieu muot, 1.0 = khoa cung tuc thi", nil, { Float = true })
local SecTween = TabPvP:Section("Tween To Player (Bay Theo Nguoi Choi)")
pvpTweenTargetDropdown = SecTween:Dropdown({
Title = "Chon Nguoi Choi De Bay Theo",
Desc = "Tu dong cap nhat khi co nguoi vao/ra server",
Values = getPvpTweenPlayerNames(),
Value = cfg.pvpTweenTarget,
NoAutoSave = true,
Callback = function(v)
local s = extractDropdownSingle(v)
if s and s:sub(1, 1) ~= "(" then
cfg.pvpTweenTarget = s
clearPvpTweenCache()
end
end,
})
SecTween:CfgToggle("pvpTweenEnabled", "Bat Tween Theo Player", "Bay bam theo nguoi choi da chon lien tuc (ke ca khi ho chet/hoi sinh); chi dung khi ban tu tat", function(v)
if not v then
clearPvpTweenCache()
if Hub.stopActiveTween then Hub.stopActiveTween() end
end
end, { NoAutoSave = true })
local SecFilter = TabPvP:Section("Whitelist / Blacklist & Bo Loc")
SecFilter:CfgToggle("pvpUseFilterList", "Bat Loc Whitelist / Blacklist", "Bat: khong aim Whitelist, uu tien aim Blacklist. Tat: bo qua ca 2 danh sach", function() runtime.pvpLastTargetScan = 0 end)
pvpWhitelistDropdown = SecFilter:Dropdown({
Title = "Whitelist (Khong Bi Aim)",
Desc = "Chon nguoi khong bi aim (mac dinh: Mahiru2k10)",
Values = getPvpFilterValues(cfg.pvpWhitelist, "Mahiru2k10"),
Value = cfg.pvpWhitelist,
Multi = true,
AllowNone = true,
Callback = function(selected)
local newSet, changedBlack = {}, false
for _, name in ipairs(extractDropdownItems(selected)) do
newSet[name] = true
if Hub.removeNameFromSet(cfg.pvpBlacklist, name) then changedBlack = true end
end
table.clear(cfg.pvpWhitelist)
for k in pairs(newSet) do cfg.pvpWhitelist[k] = true end
if changedBlack and pvpBlacklistDropdown then
local prevSync = uiRefs.syncing; uiRefs.syncing = true
pvpBlacklistDropdown:Set(cfg.pvpBlacklist)
uiRefs.syncing = prevSync
end
runtime.pvpLastTargetScan = 0
end,
})
pvpBlacklistDropdown = SecFilter:Dropdown({
Title = "Blacklist (Bi Aim)",
Desc = "Chon nguoi uu tien bi aim (bo qua Ally)",
Values = getPvpFilterValues(cfg.pvpBlacklist),
Value = cfg.pvpBlacklist,
Multi = true,
AllowNone = true,
Callback = function(selected)
local newSet, changedWhite = {}, false
for _, name in ipairs(extractDropdownItems(selected)) do
newSet[name] = true
if Hub.removeNameFromSet(cfg.pvpWhitelist, name) then changedWhite = true end
end
table.clear(cfg.pvpBlacklist)
for k in pairs(newSet) do cfg.pvpBlacklist[k] = true end
if changedWhite and pvpWhitelistDropdown then
local prevSync = uiRefs.syncing; uiRefs.syncing = true
pvpWhitelistDropdown:Set(cfg.pvpWhitelist)
uiRefs.syncing = prevSync
end
runtime.pvpLastTargetScan = 0
end,
})
SecFilter:CfgToggle("pvpIgnoreTeamAllies", "Bo Qua Dong Minh / Team")
SecFilter:CfgToggle("pvpIgnoreSafeZone", "Bo Qua SafeZone / Bat Tu")
SecFilter:CfgToggle("pvpTargetMobs", "Aim Ca Quai (Test Silent / Farm Skill)", "Bat len de khoa ca quai trong vong FOV neu khong co nguoi choi")
local SecSurv = TabPvP:Section("Sinh Ton & Ho Tro PvP")
SecSurv:CfgToggle("pvpSkyEvadeEnabled", "Safe Mode / Sky-Evade (Tu Bay Ne Khi Mau Thap)", "Tu bay vot len troi khi mau tut duoi nguong, cho hoi mau roi ha xuong", function(v)
if not v then runtime.pvpEvading = false; runtime.pvpEvadeReturnPos = nil end
end)
SecSurv:CfgSlider("pvpEvadeHpPct", "% HP Kich Hoat Sky-Evade", 10, 60, 5)
SecSurv:CfgSlider("pvpReturnHpPct", "% HP Quay Lai Danh Tiep", 40, 95, 5)
SecSurv:CfgToggle("pvpSpectateEnabled", "Spectate Muc Tieu", "Xem goc nhin nguoi dang khoa trong PvP", function(v) if not v then Hub.restoreSpectateCamera() end end)
SecSurv:CfgToggle("pvpAutoEnablePvp", "Auto Enable PvP", "Tu dong bat lai PvP neu dang bi tat")
local SecEsp = TabPvP:Section("Player ESP & PvP Intel")
SecEsp:CfgToggle("espEnabled", "Player ESP", nil, function(v) if not v then Hub.clearBillboardMap(state.espBillboards) end end)
SecEsp:CfgToggle("espShowText", "ESP: Hien Ten & Khoang Cach")
SecEsp:CfgToggle("espShowBar", "ESP: Hien Thanh Mau")
SecEsp:CfgToggle("espShowIntel", "ESP: Hien PvP Intel (PvP/Ken/V4/Vu Khi)", "Hien trang thai PvP ON/OFF/SAFE/COMBAT/ALLY, Bounty, Ken, Race V4 %, Stun va vu khi")
end)
uiRefs.registerTab(4, "Farm & Boss", "skull", function(TabFarm)
local SecCore = TabFarm:Section("Cai Dat Farm Chung")
uiRefs.farmStatusPara = SecCore:Paragraph({ Title = "Trang Thai Farm", Desc = "Dang nghi (Idle)" })
SecCore:Button({
Title = "Dung Moi Auto Farm",
Desc = "Tat nhanh Elite, Boss, Bones, Katakuri, Raid, Dungeon, Chest Mirage va Tween Dao",
Callback = uiRefs.stopAllFarm,
})
SecCore:CfgDropdown("farmTweenStyle", "Kieu Tween Farm (Style)", {
"Normal (Bay Co Dinh)",
"Orbit (Quay Vong Quanh Muc Tieu)",
}, "Normal: bay co dinh tren/duoi/lech X | Orbit: luot quay vong tron quanh muc tieu (boss & quai de ne don)", function()
if uiRefs.updateFarmTweenStyleUi then uiRefs.updateFarmTweenStyleUi() end
end)
SecCore:CfgSlider("farmHeight", "Dieu Chinh Truc Y Khi Farm (-18 den +18)", -18, 18, 1, "Do lech truc Y so voi quai (am = duoi quai, duong = tren dau quai)", function(v)
local hrp = getHRP()
if not (hrp and (hrp:FindFirstChild("Buddha") or hrp:FindFirstChild("Buddha2"))) then
runtime.safeHeight = v
end
end)
uiRefs.farmOffsetXSlider = SecCore:CfgSlider("farmOffsetX", "Dieu Chinh Truc X Khi Farm (-18 den +18)", -18, 18, 1, "Do lech truc X so voi quai (am = lech am X, duong = lech duong X)")
uiRefs.farmOrbitRadiusSlider = SecCore:CfgSlider("farmOrbitRadius", "Ban Kinh Orbit (studs)", 6, 45, 1, "Khoang cach vong quay quanh quai / boss")
uiRefs.farmOrbitSpeedSlider = SecCore:CfgSlider("farmOrbitSpeed", "Toc Do Quay Orbit", 1, 12, 0.5, "Toc do luot quanh muc tieu (rad/s)", nil, { Float = true })
function uiRefs.updateFarmTweenStyleUi()
local isOrbit = Hub.isFarmOrbitStyle and Hub.isFarmOrbitStyle() or false
if uiRefs.farmOffsetXSlider and uiRefs.farmOffsetXSlider.Raw and uiRefs.farmOffsetXSlider.Raw.Frame then
uiRefs.farmOffsetXSlider.Raw.Frame.Visible = not isOrbit
end
if uiRefs.farmOrbitRadiusSlider and uiRefs.farmOrbitRadiusSlider.Raw and uiRefs.farmOrbitRadiusSlider.Raw.Frame then
uiRefs.farmOrbitRadiusSlider.Raw.Frame.Visible = isOrbit
end
if uiRefs.farmOrbitSpeedSlider and uiRefs.farmOrbitSpeedSlider.Raw and uiRefs.farmOrbitSpeedSlider.Raw.Frame then
uiRefs.farmOrbitSpeedSlider.Raw.Frame.Visible = isOrbit
end
end
uiRefs.updateFarmTweenStyleUi()
uiRefs.farmTweenSlider = bindSync(SecCore:Slider({
Title = "Toc Do Tween (Dung Chung Toan Hub)",
Value = { Min = 100, Max = 600, Default = cfg.tweenSpeed },
Step = 10,
Callback = function(v) uiRefs.setUnifiedTweenSpeed(v, uiRefs.farmTweenSlider) end,
}), function() return cfg.tweenSpeed end)
SecCore:CfgToggle("bringMobEnabled", "Bring Mob (Gom Quai)", "Giu quai mem (khong Anchor) chi khi client giu Network Ownership, tu nha khi ra xa (gom ca Boss khi giu ownership, mat ownership tu nha & lay lai trong 1 frame)", function(v)
if not v then Hub.releaseAllBroughtMobs() end
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
end)
SecCore:CfgDropdown("bringMobStyle", "Kieu Bring Mob (Style)", {
"Normal Bring Mob (Chi Gom Khi Farm)",
"Bring Mob Di Dong (Vong Quanh Nhan Vat -> Truoc Mat)",
}, "Normal: chi gom khi bat Auto Farm | Di Dong: quai buoc vao vong quanh nhan vat tu gom truoc mat (chay ca khi khong bat farm)", function()
Hub.releaseAllBroughtMobs()
if uiRefs.updateBringMobStyleUi then uiRefs.updateBringMobStyleUi() end
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
end)
uiRefs.bringMobNormalRadiusSlider = SecCore:CfgSlider("bringMobRadius", "Pham Vi Gom Quai (Normal)", 80, 600, 10)
uiRefs.bringMobMobileRadiusSlider = SecCore:CfgSlider("bringMobMobileRadius", "Do Rong Vong Gom Quai Di Dong", 20, 300, 5, "Ban kinh vong quanh nhan vat (studs); quai vao vong se tu gom truoc mat", function()
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
end)
uiRefs.bringMobMobileFrontDistSlider = SecCore:CfgSlider("bringMobMobileFrontDist", "Khoang Cach Gian Xa Quai (Di Dong)", 4, 60, 1, "Khoang cach dat cum quai phia truoc mat nhan vat (studs); tang len de ne quai va trung mat")
uiRefs.bringMobShowRingToggle = SecCore:CfgToggle("bringMobShowRing", "Hien Vong Gom Quai Di Dong", "Hien vong tron mau xanh quanh chan de canh tam gom quai (0% CPU)", function()
if Hub.syncBringMobRing then Hub.syncBringMobRing() end
end)
function uiRefs.updateBringMobStyleUi()
local isMobStyle = Hub.isMobileBringMob and Hub.isMobileBringMob() or false
if uiRefs.bringMobNormalRadiusSlider and uiRefs.bringMobNormalRadiusSlider.Raw and uiRefs.bringMobNormalRadiusSlider.Raw.Frame then
uiRefs.bringMobNormalRadiusSlider.Raw.Frame.Visible = not isMobStyle
end
if uiRefs.bringMobMobileRadiusSlider and uiRefs.bringMobMobileRadiusSlider.Raw and uiRefs.bringMobMobileRadiusSlider.Raw.Frame then
uiRefs.bringMobMobileRadiusSlider.Raw.Frame.Visible = isMobStyle
end
if uiRefs.bringMobMobileFrontDistSlider and uiRefs.bringMobMobileFrontDistSlider.Raw and uiRefs.bringMobMobileFrontDistSlider.Raw.Frame then
uiRefs.bringMobMobileFrontDistSlider.Raw.Frame.Visible = isMobStyle
end
if uiRefs.bringMobShowRingToggle and uiRefs.bringMobShowRingToggle.Raw and uiRefs.bringMobShowRingToggle.Raw.Frame then
uiRefs.bringMobShowRingToggle.Raw.Frame.Visible = isMobStyle
end
end
uiRefs.updateBringMobStyleUi()
SecCore:CfgToggle("autoSetSpawnEnabled", "Auto Set Spawn Point", "Tu luu diem hoi sinh tai dao hien tai moi 15 giay")
local SecElite = TabFarm:Section("Elite Hunter (Diablo / Deandre / Urban)")
uiRefs.eliteStatusPara = SecElite:Paragraph({ Title = "Trang Thai Elite Hunter", Desc = "Tien do: ... | Boss: Chua quet | Quest: Chua nhan" })
uiRefs.autoQuestEliteToggle = SecElite:CfgToggle("autoQuestEliteEnabled", "Auto Quest Elite Boss", "Tu dong nhan nhiem vu Elite Hunter (Sea 3) tu xa khi co Elite Boss spawn", function(v)
if v then
task.spawn(function()
Hub.refreshEliteProgress(true)
local elite = Hub.findLiveEliteBoss()
Hub.tryAcceptEliteQuest(elite ~= nil)
end)
end
Hub.updateEliteStatus()
end)
uiRefs.autoEliteBossToggle = SecElite:CfgToggle("autoEliteBossEnabled", "Auto Elite Boss", "Tu tim (ca Enemies & ReplicatedStorage) va bay den danh Diablo / Deandre / Urban", function(v)
if v then task.spawn(Hub.refreshEliteProgress, true)
else runtime.autoEliteTarget = nil; runtime.lastEliteMissingTime = 0 end
uiRefs.updateFarmStatus(); Hub.updateEliteStatus()
end)
SecElite:CfgToggle("autoEliteHopEnabled", "Auto Hop Neu Khong Co Elite Boss", "Tu hop server sau 6s neu server hien tai khong co Diablo / Deandre / Urban", function(v)
if not v then runtime.lastEliteMissingTime = 0 end
end)
SecElite:Button({
Title = "Kiem Tra Tien Do Elite (Yama 30/30)",
Callback = function()
task.spawn(function()
Hub.refreshEliteProgress(true)
local elite = Hub.findLiveEliteBoss()
runtime.liveEliteName = elite and elite.Name or nil
Hub.updateEliteStatus()
notify("Elite Hunter", string.format("Tien do: %s/30 | Boss hien tai: %s", tostring(runtime.eliteProgress or "?"), runtime.liveEliteName or "Khong co"), nil, 3)
end)
end,
})
local SecBoss = TabFarm:Section("Auto Farm Boss")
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
uiRefs.autoBossToggle = SecBoss:CfgToggle("autoBossEnabled", "Auto Farm Boss", nil, function(v) if not v then runtime.autoBossTarget = nil end uiRefs.updateFarmStatus() end)
SecBoss:CfgToggle("autoBossHopEnabled", "Auto Hop Neu Het Boss")
SecBoss:CfgToggle("customBossEnabled", "Chi Farm Boss Da Chon")
local bossDropdown = SecBoss:CfgMultiDropdown("selectedBosses", "Chon Danh Sach Boss", collectBossNames())
SecBoss:Button({
Title = "Lam Moi Danh Sach Boss",
Desc = "Quet lai Boss tu EnemySpawns va giu nguyen cac Boss da tick",
Callback = function()
local fresh = collectBossNames()
local prevSync = uiRefs.syncing; uiRefs.syncing = true
bossDropdown:Refresh(fresh)
bossDropdown:Set(cfgMgr.boolMapActiveCopy(cfg.selectedBosses))
uiRefs.syncing = prevSync
notify("Boss Scanner", "Da quet thay " .. #fresh .. " Boss.", "refresh-cw")
end,
})
uiRefs.autoLawRaidToggle = SecBoss:CfgToggle("autoLawRaidEnabled", "Auto Law Raid (Mua Chip + Mo Phong + Danh Order)", "Vong lap tu dong o Sea 2: mua Microchip (1000 Frag) -> bay vao phong Hot & Cold bam nut -> danh boss Order -> lap lai", function(v)
if not v then
runtime.cachedLawBtn = nil
runtime.cachedLawBtnPart = nil
runtime.lastLawSummonAt = 0
end
uiRefs.updateFarmStatus()
end)
SecBoss:CfgToggle("autoLawStopCoreBrain", "Tu Dung Auto Law Khi Co Core Brain", "Phat hien Core Brain trong balo/kho se tu tat ngay Auto Law Raid va thong bao de giu do")
local SecKata = TabFarm:Section("Katakuri / Bones / Ectoplasm (Haunted Ship)")
uiRefs.autoKatakuriToggle = SecKata:CfgToggle("autoKatakuriEnabled", "Auto Farm Katakuri / Dough King", nil, function(v)
if not v then runtime.autoKatakuriTarget = nil; features.resetPatrol("katakuri") end
uiRefs.updateFarmStatus()
end)
SecKata:CfgToggle("autoSpawnKatakuri", "Auto Spawn Katakuri V1")
uiRefs.autoFarmBonesToggle = SecKata:CfgToggle("autoFarmBonesEnabled", "Auto Farm Bones (Xuong)", nil, function(v)
if not v then runtime.autoBoneTarget = nil; features.resetPatrol("bones") end
uiRefs.updateFarmStatus()
end)
SecKata:CfgToggle("autoTradeBonesEnabled", "Auto Doi Bones (Random Surprise)")
uiRefs.autoEctoplasmToggle = SecKata:CfgToggle("autoEctoplasmEnabled", "Auto Farm Ectoplasm (Haunted Ship - Sea 2)", "Tu vao Haunted Ship & diet sach toan bo quai tren thuyen ma (Deckhand / Engineer / Steward / Officer / Cursed Captain)", function(v)
if not v then runtime.autoEctoplasmTarget = nil; features.resetPatrol("ectoplasm") end
uiRefs.updateFarmStatus()
end)
local SecMat = TabFarm:Section("Materials & Farm Ruong Toan Map (A3 / A4)")
SecMat:CfgDropdown("selectedMaterial", "Chon Nguyen Lieu (Materials)", features.MATERIAL_LIST)
uiRefs.autoMaterialToggle = SecMat:CfgToggle("autoMaterialEnabled", "Auto Farm Materials Da Chon", "Tu bay den dung bai quai cua nguyen lieu da chon (ho tro ca Sea 1 / 2 / 3)", uiRefs.updateFarmStatus)
uiRefs.autoChestAllToggle = SecMat:CfgToggle("autoChestAllMap", "Auto Farm Chest Toan Map (Beli / Chalice / Fist)", "Quet ca ChestModels lan _ChestTagged toan map", function(v)
if not v then
if features.resetAllChestState then features.resetAllChestState() else runtime.allChestTarget = nil; runtime.allChestTargetSince = 0 end
end
uiRefs.updateFarmStatus()
end)
SecMat:CfgDropdown("autoChestAllStyle", "Kieu Nhat Ruong Toan Map", { "Tween", "TP" })
SecMat:CfgToggle("autoChestStopSpecial", "Tu Dung Khi Nhat God's Chalice / Fist of Darkness", "Tu dong tat Auto Chest ngay lap tuc va bao thong bao de khong mat do hiem")
SecMat:CfgToggle("autoChestNearestFirst", "Uu Tien Lum Ruong Gan Nhat (All Chest)", "Quet dong thoi ca ChestModels + _ChestTagged va luon chon ruong gan nhat, vua cham dao huong tuc thi")
SecMat:CfgSlider("autoChestBurstDist", "Khoang Cach Tang Toc Khi Gan Ruong (Studs)", 30, 250, 5, "Khi cach ruong trong tam nay se lap tuc day toc do bay cuc nhanh qua ruong")
SecMat:CfgToggle("autoChestHauntedShip", "Auto Vao/Ra Cong Haunted Ship (Sea 2)", "Tu bay toi cong Haunted Ship de lum het ruong ben trong roi tu ra lai cong ngoai")
local SecRaid = TabFarm:Section("Raid & Dungeon")
uiRefs.autoRaidToggle = SecRaid:CfgToggle("autoRaidEnabled", "Auto Raid", "Chi danh dao gan nhat, xong 5 dao bi da ve spawn tu ngung bay va tu danh lai khi vao tran moi", function(v)
runtime.raidIslandEmptySince = 0; runtime.raidLaneX = nil; table.clear(runtime.clearedRaidIslands)
if not v then runtime.autoRaidTarget = nil end
uiRefs.updateFarmStatus()
end)
uiRefs.autoDungeonToggle = SecRaid:CfgToggle("autoDungeonEnabled", "Auto Dungeon", nil, function(v)
if not v then runtime.autoDungeonTarget = nil end
Hub.syncDungeonLoop()
uiRefs.updateFarmStatus()
end)
end)
uiRefs.registerTab(5, "Event Farm", "flame", function(TabEvent)
local SecXmas = TabEvent:Section("Su Kien Giang Sinh (Winter Gacha / Delivery / Candy / Santa / Krampus)")
uiRefs.winterGachaStatusPara = SecXmas:Paragraph({ Title = "Winter Gacha (Random Trai Su Kien)", Desc = "Candy: .../250 | Cooldown: San sang" })
uiRefs.autoWinterGachaToggle = SecXmas:CfgToggle("autoWinterGachaEnabled", "Auto Random Trai Su Kien (Uu Tien #1)", "Du 250 Candy + het cooldown se tam dung MOI farm (ke ca Auto Delivery), bay ve Blox Fruit Gacha quay roi tu chay lai farm; thieu Candy se tiep tuc farm", function(v)
if not v and features.resetWinterGachaState then features.resetWinterGachaState() end
uiRefs.updateFarmStatus()
end)
SecXmas:CfgToggle("winterGachaAutoCloseSpinner", "Tu Dong Dong Spinner Sau Khi Quay", "Tu dong dong man hinh quay & xoa blur de khong bi ket khi dang treo farm")
SecXmas:Button({
Title = "Random Winter Gacha Ngay (1 Click)",
Desc = "Bay toi Blox Fruit Gacha quay 1 luot neu du 250 Candy",
Callback = function()
runtime.winterGachaBackoffUntil = 0
runtime.winterGachaOneShot = true
notify("Winter Gacha", "Da xep lich bay toi Blox Fruit Gacha de quay 1 luot...", nil, 2.5)
end,
})
uiRefs.presentDropStatusPara = SecXmas:Paragraph({ Title = "Dong Ho Phat Qua (PresentPad)", Desc = "Dang doc dong ho ChristmasPresentsAt..." })
uiRefs.autoPresentDropToggle = SecXmas:CfgToggle("autoPresentDropEnabled", "Auto Delivery (Tam Dung Moi Farm Khi Toi Gio)", "Con <= so phut cai dat se tam dung moi farm, bay toi PresentPad doi qua vien mau, nhat & store vao kho; xong tu quay lai farm", function(v)
if not v and features.resetPresentDropState then features.resetPresentDropState() end
uiRefs.updateFarmStatus()
end)
SecXmas:CfgSlider("presentDropLeadMinutes", "Bay Truoc Gio Phat Qua (Phut)", 0.5, 5, 0.5, "Mac dinh 5 phut; keo xuong 1-2 phut de farm keo them truoc khi ve PresentPad", nil, { Float = true })
SecXmas:CfgToggle("autoPresentStoreEnabled", "Tu Dong Cat Hop Qua Vao Kho (Store)", "Tu cam Holiday Gift va goi StoreHolidayGift (hoat dong ca khi nhat tu PresentPad lan trong balo)")
SecXmas:Button({
Title = "Cat Tat Ca Hop Qua Vao Kho Ngay (1 Click)",
Desc = "Tu cam tung Holiday Gift trong balo va goi StoreHolidayGift cat vao kho",
Callback = function()
if features.storeAllHolidayGifts then
task.spawn(function() features.storeAllHolidayGifts(true) end)
end
end,
})
SecXmas:Button({
Title = "Bay Toi O Tron PresentPad Ngay",
Callback = function()
if features.smartTeleportTo then
features.smartTeleportTo(Vector3.new(-1095, 36, -14528), "PresentPad (North Pole)")
end
end,
})
uiRefs.candyStatusPara = SecXmas:Paragraph({ Title = "Trang Thai Candy & Hop Qua", Desc = "Candies: ... | Hop qua da pha: 0" })
uiRefs.autoFarmCandyToggle = SecXmas:CfgToggle("autoFarmCandyEnabled", "Auto Farm Candy (Hop Qua + Quai + Keo Roi)", "Tu bay pha hop qua (ChristmasGiftBoxes), doi & diet quai neu hop ra quai va nhat keo roi", function(v)
if not v then
if features.resetCandyState then features.resetCandyState() end
end
uiRefs.updateFarmStatus()
end)
SecXmas:CfgToggle("candyGiftEspEnabled", "ESP Hop Qua (Christmas Gift Box)", "Hien vi tri & khoang cach 20 hop qua gan nhat tren map", function(v)
if not v then Hub.clearBillboardMap(state.candyEspBillboards) end
end)
SecXmas:CfgToggle("autoCandyHopEnabled", "Auto Hop Server Khi Het Hop Qua", "Tu hop server sau 5s neu map khong con hop qua nao", function(v)
if not v then runtime.autoCandyEmptySince = 0 end
end)
uiRefs.santaStatusPara = SecXmas:Paragraph({ Title = "Trang Thai Santa & Luot Giao", Desc = "Chua doc duoc trang thai Santa (doi cap nhat...)" })
uiRefs.autoDeliverGiftsToggle = SecXmas:CfgToggle("autoDeliverGiftsEnabled", "Auto Giao Qua Ong Khoi", "Tu bay toi ong khoi mo & giao qua trong nha; het luot se nhuong cho Auto Candy / Restock", function(v)
if not v then runtime.autoChimneyTarget = nil; runtime.autoChimneyArrivedAt = 0 end
uiRefs.updateFarmStatus()
end)
SecXmas:CfgToggle("autoRestockGiftsEnabled", "Tu Doi 10 Stocking Lay Them 8 Luot (Santa)", "Khi het luot & du 10 Christmas Stocking se tu bay ve Santa restock")
SecXmas:Button({
Title = "Bay Toi North Pole (Santa & Tree Elf)",
Callback = function()
if features.smartTeleportTo then
features.smartTeleportTo(Vector3.new(-1132, 65, -14500), "North Pole")
end
end,
})
uiRefs.krampusStatusPara = SecXmas:Paragraph({ Title = "Trang Thai Krampus & Nguyen Lieu", Desc = "Cong/Tran: ... | Stocking: .../10 | Ornament: .../30" })
uiRefs.autoSummonKrampusToggle = SecXmas:CfgToggle("autoSummonKrampusEnabled", "Auto Summon Krampus (10 Stocking + 30 Ornament)", "Du nguyen lieu se tu bay ve Tree Elf trieu hoi & vao cong; thieu se nhuong Auto Candy farm tiep", uiRefs.updateFarmStatus)
uiRefs.autoKillKrampusToggle = SecXmas:CfgToggle("autoKillKrampusEnabled", "Auto Vao Cong & Diet Boss Krampus", "Tu vao cong Krampus khi mo va bay danh boss Krampus", uiRefs.updateFarmStatus)
SecXmas:CfgToggle("dodgeKrampusSkillsEnabled", "Tu Ne Bao Tuyet (Blizzard) Khi Danh Krampus", "Tu nup canh pha le BlizzardCrystal hoac bay cao khi Arena vao pha Blizzard")
SecXmas:Button({
Title = "Trieu Hoi Krampus Ngay (Gan Tree Elf)",
Desc = "Goi remote ChristmasTreeElf:InvokeServer('Summon') khi dang dung gan Tree Elf",
Callback = function()
if features.summonKrampusNow then features.summonKrampusNow() end
end,
})
local SecServerEv = TabEvent:Section("Su Kien Server & Boss Trieu Hoi (Raid / Factory / Indra / Reaper / Tyrant)")
uiRefs.autoPirateRaidToggle = SecServerEv:CfgToggle("autoPirateRaidEnabled", "Auto Pirate Raid (Castle on the Sea - Sea 3)", "Co hai tac cong Castle tu uu tien bay ve don sach lay Trai Ac Quy free roi farm tiep", function(v)
if not v then runtime.pirateRaidLastSeen = 0 end
uiRefs.updateFarmStatus()
end)
uiRefs.autoFactoryToggle = SecServerEv:CfgToggle("autoFactoryEnabled", "Auto Factory / Core (Sea 2)", "Nha May mo cua tu uu tien bay ve pha Core lay Trai Ac Quy free", uiRefs.updateFarmStatus)
uiRefs.autoIndraToggle = SecServerEv:CfgToggle("autoIndraEnabled", "Auto Rip_Indra (Tu Dat God's Chalice & Danh)", "Co Chalice tu bay dat len be Castle; khi rip_indra spawn tu bay den danh", uiRefs.updateFarmStatus)
uiRefs.autoSoulReaperToggle = SecServerEv:CfgToggle("autoSoulReaperEnabled", "Auto Soul Reaper (Tu Dat Hallow Essence & Danh)", "Co Hallow Essence tu dat tai Haunted Castle; khi Soul Reaper spawn tu bay den danh", uiRefs.updateFarmStatus)
uiRefs.autoTyrantToggle = SecServerEv:CfgToggle("autoTyrantEnabled", "Auto Tyrant of the Skies (Tiki Outpost)", "Tu farm quai Tiki nap 4 Eyes va bay danh Tyrant of the Skies khi spawn", uiRefs.updateFarmStatus)
end)
uiRefs.registerTab(6, "Dao, Toc & Vu Khi", "compass", function(TabIslands)
local SecMirage = TabIslands:Section("Dao Mirage (ESP / Tween / Chest / Blue Gear)")
uiRefs.islandTweenSlider = bindSync(SecMirage:Slider({
Title = "Toc Do Tween (Dung Chung Toan Hub)",
Value = { Min = 100, Max = 600, Default = cfg.tweenSpeed },
Step = 10,
Callback = function(v) uiRefs.setUnifiedTweenSpeed(v, uiRefs.islandTweenSlider) end,
}), function() return cfg.tweenSpeed end)
bindSync(SecMirage:Toggle({
Title = "Mirage Island ESP",
Value = cfg.islandEspList["Mirage Island"],
Callback = function(v) cfg.islandEspList["Mirage Island"] = v end,
}), function() return cfg.islandEspList["Mirage Island"] end)
uiRefs.islandTweenToggles["Mirage Island"] = bindSync(SecMirage:Toggle({
Title = "Tween Mirage Island",
Value = cfg.islandTweenEnabled["Mirage Island"],
Callback = function(v) cfg.islandTweenEnabled["Mirage Island"] = v; uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Mirage Island"] end)
uiRefs.autoChestMirageToggle = SecMirage:CfgToggle("autoChestMirage", "Auto Chest Mirage (Fix do cao)", nil, function(v)
if not v then runtime.chestTarget = nil; runtime.chestTargetSince = 0 end
uiRefs.updateFarmStatus()
end)
SecMirage:CfgDropdown("autoChestStyle", "Chest Style", { "Tween", "TP" })
SecMirage:CfgDropdown("autoChestType", "Loai Ruong Mirage", { "All", "Fragment", "Mirage" })
uiRefs.moonStatusPara = SecMirage:Paragraph({ Title = "Trang Thai Mat Trang (Full Moon)", Desc = "Dang kiem tra pha mat trang..." })
SecMirage:CfgToggle("mirageGearEspEnabled", "Mirage Blue Gear ESP", "Hien vi tri Blue Gear tren dao Mirage", features.updateMirageGearESP)
uiRefs.autoMirageGearToggle = SecMirage:CfgToggle("autoMirageGearEnabled", "Auto Mirage Blue Gear (Nhin Trang + V3 + Nhat)", "Bay len dinh Mirage, quay camera nhin len trang, bat V3 va bay nhat Blue Gear", uiRefs.updateFarmStatus)
local SecKitsune = TabIslands:Section("Dao Kitsune (ESP / Tween / Azure Ember / Shrine)")
bindSync(SecKitsune:Toggle({
Title = "Kitsune Island ESP",
Value = cfg.islandEspList["Kitsune Island"],
Callback = function(v) cfg.islandEspList["Kitsune Island"] = v end,
}), function() return cfg.islandEspList["Kitsune Island"] end)
uiRefs.islandTweenToggles["Kitsune Island"] = bindSync(SecKitsune:Toggle({
Title = "Tween Kitsune Island",
Value = cfg.islandTweenEnabled["Kitsune Island"],
Callback = function(v) cfg.islandTweenEnabled["Kitsune Island"] = v; uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Kitsune Island"] end)
uiRefs.autoKitsuneToggle = SecKitsune:CfgToggle("autoKitsuneEmberEnabled", "Auto Kitsune Azure Ember", "Tu bay nhat Azure Ember khi Kitsune Island spawn", uiRefs.updateFarmStatus)
SecKitsune:CfgToggle("autoKitsuneTradeEnabled", "Auto Trade Tai Kitsune Shrine", "Du so Ember toi thieu se tu bay ve Shrine doi qua")
SecKitsune:CfgSlider("kitsuneTradeMin", "So Azure Ember Toi Thieu De Trade", 10, 25, 1)
local SecDragon = TabIslands:Section("Toc Rong, Prehistoric & Dragon Dojo (Draco / Hydra)")
bindSync(SecDragon:Toggle({
Title = "Prehistoric Island ESP",
Value = cfg.islandEspList["Prehistoric Island"],
Callback = function(v) cfg.islandEspList["Prehistoric Island"] = v end,
}), function() return cfg.islandEspList["Prehistoric Island"] end)
uiRefs.islandTweenToggles["Prehistoric Island"] = bindSync(SecDragon:Toggle({
Title = "Tween Prehistoric Island",
Value = cfg.islandTweenEnabled["Prehistoric Island"],
Callback = function(v) cfg.islandTweenEnabled["Prehistoric Island"] = v; uiRefs.updateFarmStatus() end,
}), function() return cfg.islandTweenEnabled["Prehistoric Island"] end)
uiRefs.autoPrehistoricToggle = SecDragon:CfgToggle("autoPrehistoricEnabled", "Auto Prehistoric Volcano (Va Nut + Lava Golem)", "Tu va vet nut nui lua (Volcano Pressure), danh Lava Golem bao ve di tich", uiRefs.updateFarmStatus)
SecDragon:CfgToggle("autoCollectDragonEgg", "Tu Nhat Dragon Egg & Dinosaur Bones")
uiRefs.autoDragonHunterToggle = SecDragon:CfgToggle("autoDragonHunterEnabled", "Auto Dragon Hunter Quest (Hydra - Bo Belt)", "Tu nhan quest Dragon Hunter (RF/DragonHunter), danh quai Hydra & nhat Blaze Ember (khong lam Dojo Belt)", uiRefs.updateFarmStatus)
uiRefs.autoBlazeEmberToggle = SecDragon:CfgToggle("autoBlazeEmberEnabled", "Auto Lum Cuc Lua (Blaze Ember - Doc Lap)", "Bat su kien DragonDojoEmber + quet cuc lua roi o Hydra va tu lum ngay lap tuc", function()
features.syncBlazeEmberConn(); uiRefs.updateFarmStatus()
end)
SecDragon:CfgDropdown("blazeEmberStyle", "Kieu Lum Blaze Ember", { "Tween", "TP" })
uiRefs.autoDracoFireFlowerToggle = SecDragon:CfgToggle("autoDracoFireFlowerEnabled", "Auto Nhat Hoa Lua (Draco Fire Flower)", "Tu dong bat & nhat Hoa Lua (Fire Flower) cho nhiem vu toc Draco V2 (chay doc lap, uu tien chen ngang Farm khi hoa spawn)", function()
features.syncDracoFireFlowerConn(); uiRefs.updateFarmStatus()
end)
SecDragon:CfgDropdown("dracoFireFlowerStyle", "Kieu Nhat Hoa Lua (Draco)", { "Tween", "TP" })
uiRefs.autoDojoTrainerToggle = SecDragon:CfgToggle("autoDojoTrainerEnabled", "Auto Nhan & Tra Quest Dojo Trainer", "Tu bay toi Dojo Trainer (Hydra) nhan va tra nhiem vu Belt/Dojo", uiRefs.updateFarmStatus)
uiRefs.autoDragonTalonV2Toggle = SecDragon:CfgToggle("autoDragonTalonV2Enabled", "Auto Nang Cap Dragon Talon V2", "Tu giao tiep voi Dragon Talon Sage (Uzoth) khi du dieu kien", uiRefs.updateFarmStatus)
SecDragon:CfgDropdown("dracoGearBranch", "Nhanh Gear Toc Draco", { "Alpha", "Omega" })
uiRefs.autoDracoUpgradeToggle = SecDragon:CfgToggle("autoDracoUpgradeEnabled", "Auto Nang Gear Toc Draco (TempleClock)", "Tu gan diem Gear (Alpha Thorn Mail / Omega Cometic Field) cho toc Draco", uiRefs.updateFarmStatus)
local SecRace = TabIslands:Section("Toc V2 / V3 / V4 & Trial")
SecRace:CfgToggle("flowerEspEnabled", "Flower ESP (Hoa Do / Xanh / Vang V2)", nil, features.updateFlowerESP)
uiRefs.autoRaceV2Toggle = SecRace:CfgToggle("autoRaceV2Enabled", "Auto Race V2 (Alchemist + Nhat Hoa)", "Tu nhan quest Alchemist, nhat Hoa Xanh/Do va farm Swan Pirate lay Hoa Vang", uiRefs.updateFarmStatus)
uiRefs.autoRaceV3Toggle = SecRace:CfgToggle("autoRaceV3QuestEnabled", "Auto Race V3 Quest (Arowe)", "Tu nhan & hoan thanh quest Arowe (ho tro san Diamond/Jeremy/Fajita cho Human V3)", uiRefs.updateFarmStatus)
SecRace:CfgDropdown("trialV4RaceMode", "Chon Toc Cho Auto Trial V4",
{ "Auto Theo Toc Hien Tai", "Human", "Mink", "Shark", "Angel", "Ghoul", "Cyborg", "Draco" },
"Mac dinh tu nhan dien toc hien tai cua ban, hoac chon tay trong 7 toc")
uiRefs.autoTrialV4Toggle = SecRace:CfgToggle("autoTrialV4Enabled", "Auto Hoan Thanh Ai Trial V4 (7 Toc)", "Chi kich hoat khi ban da vao ben trong phong Trial (Human/Mink/Shark/Angel/Ghoul/Cyborg/Draco)", uiRefs.updateFarmStatus)
SecRace:CfgToggle("autoUpgradeRaceEnabled", "Auto Upgrade Race (V4 Gear)")
local function startTrialGlide(targetPos, portalPos)
runtime.trialGlideToken = (runtime.trialGlideToken or 0) + 1
local myToken = runtime.trialGlideToken
runtime.manualTrialGlide = true
task.spawn(function()
if portalPos then
local hrp, commF = getHRP(), getCommF()
if hrp and commF and (hrp.Position - targetPos).Magnitude > (portalPos - targetPos).Magnitude + 1500 then
pcall(function() commF:InvokeServer("requestEntrance", portalPos) end)
task.wait(0.8)
end
end
if not state.alive or runtime.trialGlideToken ~= myToken then return end
glideToPosition(targetPos, nil, function()
return not runtime.manualTrialGlide or runtime.trialGlideToken ~= myToken
end)
if runtime.trialGlideToken == myToken then runtime.manualTrialGlide = false end
end)
end
SecRace:Button({ Title = "Bay Len Dinh Great Tree", Callback = function() startTrialGlide(Vector3.new(3035, 2281, -7328), Vector3.new(-5075.5, 314.5, -3150.0)) end })
SecRace:Button({ Title = "Bay Toi Ancient One", Callback = function() startTrialGlide(Vector3.new(28974.22, 14878.98, -119.07)) end })
SecRace:Button({ Title = "Bay Toi Clocks", Callback = function() startTrialGlide(Vector3.new(29560.44, 15090.96, -86.41)) end })
SecRace:Button({
Title = "Dung Bay Thu Cong (Stop Glide)",
Callback = function()
runtime.trialGlideToken = (runtime.trialGlideToken or 0) + 1
runtime.manualTrialGlide = false
ensureAntiGravity(getHRP(), false)
setNoClip(false)
end,
})
local SecWeap = TabIslands:Section("Vu Khi Hiem (CDK / Yama / Tushita / Soul Guitar)")
uiRefs.autoYamaToggle = SecWeap:CfgToggle("autoYamaPullEnabled", "Auto Pull Yama (Du 30 Elite)", "Kiem tra du 30 Elite roi tu bay xuong phong bi mat Hydra rut Yama", uiRefs.updateFarmStatus)
uiRefs.autoTushitaToggle = SecWeap:CfgToggle("autoTushitaEnabled", "Auto Tushita (5 Duoc + Longma Boss)", "Dang cam Holy Torch se tu bay dot 5 duoc Floating Turtle; co Longma tu bay danh", uiRefs.updateFarmStatus)
uiRefs.autoCdkToggle = SecWeap:CfgToggle("autoCdkHelperEnabled", "Auto CDK Helper (Trial & Cursed Skeleton)", "Theo doi tien do Yama/Tushita CDK, tu danh quai Trial & Cursed Skeleton Boss", uiRefs.updateFarmStatus)
uiRefs.autoSoulGuitarToggle = SecWeap:CfgToggle("autoSoulGuitarEnabled", "Auto Soul Guitar (Full Moon Gravestone + Zombies)", "Full Moon tu bay ra Gravestone cau nguyen va gom danh 6 Living Zombie", uiRefs.updateFarmStatus)
end)
uiRefs.registerTab(7, "Bien, Cau Ca & Thuyen", "anchor", function(TabFruit)
local SecFish = TabFruit:Section("Auto Cau Ca (Instant Minigame & Remote)")
uiRefs.fishStatusPara = SecFish:Paragraph({ Title = "Trang Thai Cau Ca", Desc = "Dang nghi (Chua bat) | Da cau: 0 | Ruong: 0" })
SecFish:CfgDropdown("autoFishMode", "Che Do Cau Ca", { "Instant Minigame (Chay -> PERFECT! -> Instant)", "Minigame (Chay -> PERFECT! -> Giu Thanh)", "Remote (Nhanh + Tu Nhat Ruong)" }, "Tu tha can chay dung muc xanh PERFECT! (>=98), cho dau ! do giat can vao minigame roi instant ngay", features.syncFishingConn)
uiRefs.autoFishingToggle = SecFish:CfgToggle("autoFishingEnabled", "Auto Cau Ca (Tha Chay -> PERFECT! -> ! -> Instant)", "Tu cam can + tu trang bi moi da chon, tha moi PERFECT!, doi ! do vao minigame roi instant", features.syncFishingConn)
SecFish:CfgDropdown("autoFishBaitName", "Chon Loai Moi Cau (Auto Equip)", features.BAIT_LIST, "Auto Cau Ca se tu dong trang bi dung loai moi nay neu co trong tui", function()
runtime.fishEquipBaitLastTry = 0
runtime.fishNoBaitNotified = false
end)
SecFish:CfgToggle("autoFishGrabTreasure", "Luon Lay Ruong Kho Bau Khi Co (Treasure Chest)", "Khi ca co TreasureData/Ruong se tu dong dat tien do ruong 100%")
SecFish:CfgToggle("autoFishGotoSpot", "Tu Bay Toi Diem Cau Ca Gan Nhat (ActiveFishingSpots)")
SecFish:CfgToggle("autoOpenFishChest", "Auto Mo Ruong Cau Ca (Sunken Chest)", "Tu dong cam & mo toan bo Sunken Chest trong balo giua cac luot cau (khong lam gian doan cau)")
SecFish:Button({
Title = "Mo Tat Ca Ruong Cau Ca Ngay (1 Click)",
Desc = "Mo het toan bo Sunken Chest dang co trong balo ngay lap tuc",
Callback = function()
if features.openAllSunkenChests then features.openAllSunkenChests(true) end
end,
})
SecFish:Button({
Title = "Mo Bang Fish Index (1 Click)",
Callback = function()
local fi = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("FishIndex")
if fi then fi.Enabled = not fi.Enabled
else notify("Fish Index", "Khong tim thay PlayerGui.FishIndex.", nil, 2.5) end
end,
})
SecFish:CfgDropdown("autoBuyBaitName", "Chon Loai Moi De Mua (Fisherman / Angler)", features.BUYABLE_BAIT_LIST)
SecFish:CfgSlider("autoBuyBaitAmount", "So Luong Moi Mua (Toi Da 90 Bait)", 10, 90, 10, "Moi luot mua toi da 90 bait (10 bait / lan craft; khong mua vuot qua 90 trong tui)")
SecFish:CfgToggle("autoBuyBaitEnabled", "Auto Mua Moi Cau (Tu Di Mua + Quay Ve)", "Het/sap het moi se tu bay toi Fisherman/Angler mua moi, tu trang bi va quay ve dung vi tri cu/vi tri khoa", function(v)
if not v then
runtime.fishBuyBaitActive = false
runtime.fishBuyBaitPos = nil
end
end)
SecFish:Button({
Title = "Mua Moi Cau Ngay (1 Click -> Bay Mua + Quay Ve)",
Desc = "Bay toi Fisherman/Angler mua dung loai & so luong moi da chon (toi da 90) roi tu quay ve cho cu",
Callback = function()
if features.runBuyBaitTrip then features.runBuyBaitTrip(true) end
end,
})
uiRefs.fishLockStatusPara = SecFish:Paragraph({ Title = "Vi Tri Khoa Cau Ca (Lock Pos)", Desc = "Chua khoa vi tri nao. Bam nut 'Khoa Vi Tri Dung Cau Hien Tai' truoc khi bat." })
SecFish:Button({
Title = "Khoa Vi Tri Dung Cau Hien Tai (Lock Pos)",
Desc = "Luu toa do + huong nhin hien tai de chong bi pha/giet khi treo cau ca",
Callback = function()
local hrp = getHRP()
if not hrp then notify("Lock Fish Pos", "Khong tim thay nhan vat!", "alert-circle", 2.5); return end
local pos = hrp.Position
local _, yaw = hrp.CFrame:ToEulerAnglesYXZ()
cfg.fishLockedPos = { x = pos.X, y = pos.Y, z = pos.Z, yaw = yaw, sea = features.getCurrentSeaName() }
local savedOk = (cfgMgr and cfgMgr.save and cfgMgr.save()) or false
if not savedOk and cfgMgr and cfgMgr.scheduleSave then cfgMgr.scheduleSave() end
if features.updateFishLockStatus then features.updateFishLockStatus(true) end
notify("Lock Fish Pos", string.format("Da khoa & luu vi tri %s (%.0f, %.0f, %.0f)!", tostring(cfg.fishLockedPos.sea), pos.X, pos.Y, pos.Z), "map-pin", 3)
end,
})
SecFish:CfgToggle("fishLockPosEnabled", "Bat Khoa Vi Tri Dung Cau (Tu Bay Ve Khi Bi Pha)", "Chi bay ve khi bi day lech > 3 studs hoac hoi sinh (dung yen = 0% CPU); chi tam nhuong cho Winter Gacha / Auto Delivery (va Auto Mua Moi) roi tu quay lai", function(v)
if not v then
runtime.fishLockReturning = false
ensureAntiGravity(getHRP(), false)
setNoClip(false)
elseif type(cfg.fishLockedPos) ~= "table" then
notify("Lock Fish Pos", "Hay bam 'Khoa Vi Tri Dung Cau Hien Tai' truoc!", "alert-circle", 3)
end
if features.updateFishLockStatus then features.updateFishLockStatus() end
end)
if features.updateFishLockStatus then features.updateFishLockStatus(true) end
local SecSea = TabFruit:Section("Auto Sea Events & Shark Anchor (S1 / S3)")
SecSea:CfgMultiDropdown("seaEventTargets", "Chon Muc Tieu Sea Event Can Danh", features.SEA_EVENT_TARGET_LIST, nil, "Tich chon rieng tung loai quai bien muon tu dong tieu diet")
local function onSeaToggleOff()
if not cfg.autoSeaEventEnabled and not cfg.autoSharkAnchorEnabled then
runtime.seaEventTargetActive = false
if runtime.seaEventBoatDriving then Hub.releaseBoat(); runtime.seaEventBoatDriving = false end
end
uiRefs.updateFarmStatus()
end
uiRefs.autoSeaEventToggle = SecSea:CfgToggle("autoSeaEventEnabled", "Bat Auto Danh Sea Event Da Chon (S1)", "Tu bay do cao an toan ne chieu va danh cac muc tieu bien da tich chon", onSeaToggleOff)
SecSea:CfgSlider("seaEventSafeHeight", "Do Cao Ne Chieu Sea Event", 45, 140, 2)
SecSea:CfgToggle("seaEventAutoReturnSeat", "Danh Xong Tu Quay Ve Ghe Thuyen")
SecSea:CfgDropdown("seaEventZone", "Vung Bien Danger Zone Muon Lai Ra", { "Zone 2", "Zone 3", "Zone 4", "Zone 5", "Zone 6" })
SecSea:CfgToggle("seaEventAutoSail", "Tu Lai Thuyen Ra Danger Zone Da Chon", "Ngoi tren thuyen cua ban se tu lai ra vung bien da chon khi chua co quai", function(v)
if not v and runtime.seaEventBoatDriving then Hub.releaseBoat(); runtime.seaEventBoatDriving = false end
end)
uiRefs.autoSharkAnchorToggle = SecSea:CfgToggle("autoSharkAnchorEnabled", "Auto San Shark Anchor (S3 - Magnet + Anchored TS)", "Tu kiem tra/craft Monster Magnet va uu tien san Anchored Terror Shark", onSeaToggleOff)
SecSea:Button({ Title = "Craft Monster Magnet Ngay (1 Click)", Callback = function() task.spawn(features.craftRecipeKey, "SharkAnchor", 1, false) end })
local SecBoat = TabFruit:Section("Thuyen, TP Boat, Fly Boat & Mua Thuyen")
uiRefs.boatStatusPara = SecBoat:Paragraph({ Title = "Trang Thai Thuyen", Desc = "Dang quet thuyen..." })
SecBoat:CfgSlider("boatSpeed", "Toc Do Thuyen (Boat MaxSpeed)", 150, 700, 10, "Chi ap dung thuyen cu (thuyen ServerSim update moi bi game khoa phia Server)", function() Hub.updateBoatSpeeds(true) end)
SecBoat:CfgDropdown("boatSpeedStyle", "Kieu Tang Toc Thuyen / Di Bien", {
"ServerSim Turbo Assist (Boost + Boiler + Gio + Khong Da)",
"Ocean Glide (Luot Bien Sieu Toc W/A/S/D)",
}, "ServerSim Turbo toi uu toc do thuyen moi (Boost + Boiler + Huong Gio); Ocean Glide luot bien W/A/S/D (bam Space roi ghe)", function()
if Hub.releaseServerBoatTurboAssist then Hub.releaseServerBoatTurboAssist() end
runtime.oceanGlideActive = false
end)
SecBoat:CfgToggle("tpBoatEnabled", "Bat Tang Toc Thuyen / Ocean Glide", "Chay theo kieu da chon o tren", function(v)
if not v then
if Hub.releaseServerBoatTurboAssist then Hub.releaseServerBoatTurboAssist() end
runtime.oceanGlideActive = false
ensureAntiGravity(getHRP(), false)
setNoClip(false)
end
end)
SecBoat:CfgToggle("boatWindAssistEnabled", "Tu Be Lai An Huong Gio (WindBoost + Cruise)", "Tu dong chinh lai theo chieu gio khi ban khong bam A/D (giu goc em <= 0.25 de an ca +20% Cruise)")
SecBoat:CfgSlider("tpBoatSpeed", "Toc Do Ocean Glide (Studs/s)", 50, 400, 10)
local flyBoatToggle = SecBoat:CfgToggle("flyBoatEnabled", "Fly Boat (Bay Thuyen Pro)", "Chi hoat dong voi thuyen cu (thuyen ServerSim update moi bi game khoa phia Server)", function(v)
if not v then Hub.releaseBoat() end
end)
SecBoat:CfgSlider("flyBoatSpeed", "Toc Do Fly Boat", 100, 1000, 10)
SecBoat:CfgSlider("flyBoatHeight", "Do Cao Fly Boat", 20, 600, 5)
SecBoat:CfgDropdown("flyBoatStyle", "Kieu Bay Thuyen", { "Smooth Level", "Follow Camera Look" })
SecBoat:CfgDropdown("flyBoatOffSeatMode", "Khi Roi Ghe Thuyen", { "Lo Lung Tai Cho (Server)", "Bay Theo Minh", "Ha Xuong Bien" }, "Giu Anchored=false + LinearVelocity de ben Server & nguoi khac thay thuyen van bay")
SecBoat:CfgDropdown("selectedBoatName", "Chon Thuyen De Mua Lai", { "Guardian", "MarineGrandBrigade", "GrandBrigade", "Miracle", "The Sentinel", "Lantern", "Beast Hunter", "Sleigh" })
SecBoat:Button({
Title = "Reset -> Mua Thuyen (Tiki) -> Bay Ve Cho Cu",
Desc = "Luu toa do hien tai, reset ve Tiki mua thuyen va bay nguoc ra dung Speed & Do Cao Fly Boat",
Callback = function() Hub.resummonBoatAndReturn(flyBoatToggle) end,
})
SecBoat:Button({
Title = "TP Mua Thuyen Da Chon (Tiki)",
Desc = "TP giu cung tai Boat Dealer Tiki (-16930, 9, 439) va goi mua ngay lap tuc",
Callback = function()
task.spawn(function()
local hrp, hum, commF = getHRP(), getHum(), getCommF()
if not hrp or not commF then notify("Mua Thuyen", "Khong tim thay nhan vat hoac CommF_!", "alert-circle"); return end
local boatName = tostring(cfg.selectedBoatName or "Guardian")
local dealerCF = CFrame.new(-16930, 9, 439)
if hum and Hub.isCharacterSeated(getChar(), hum) then Hub.standFromBoat(hum) end
if runtime.buyBoatPinConn then pcall(function() runtime.buyBoatPinConn:Disconnect() end); runtime.buyBoatPinConn = nil end
local pinning = true
local pinStart = os.clock()
local pinConn
pinConn = RunService.Heartbeat:Connect(function()
if not pinning or not state.alive or (os.clock() - pinStart) >= 15 then
pinning = false
if pinConn then pcall(function() pinConn:Disconnect() end) end
if runtime.buyBoatPinConn == pinConn then runtime.buyBoatPinConn = nil end
pinConn = nil
return
end
local curHrp = getHRP()
if curHrp then curHrp.CFrame = dealerCF; curHrp.AssemblyLinearVelocity = Vector3.zero; curHrp.AssemblyAngularVelocity = Vector3.zero end
end)
runtime.buyBoatPinConn = pinConn
local bought, lastRes = false, nil
pcall(function()
for attempt = 1, 3 do
if not state.alive or not pinning then break end
local curHrp = getHRP()
if curHrp then curHrp.CFrame = dealerCF; curHrp.AssemblyLinearVelocity = Vector3.zero; curHrp.AssemblyAngularVelocity = Vector3.zero end
local okBuy, res = pcall(function() return commF:InvokeServer("BuyBoat", boatName) end)
lastRes = res
if okBuy and (res == 1 or res == true or typeof(res) == "Instance") then bought = true; break end
if attempt < 3 then RunService.Heartbeat:Wait() end
end
end)
pinning = false
if pinConn then pcall(function() pinConn:Disconnect() end) end
if runtime.buyBoatPinConn == pinConn then runtime.buyBoatPinConn = nil end
pinConn = nil
if bought then
notify("Mua Thuyen", "Da mua thuyen: " .. boatName, "check-circle")
else
local detail = (lastRes ~= nil) and (" [" .. tostring(lastRes) .. "]") or ""
notify("Mua Thuyen", "Khong mua duoc " .. boatName .. detail .. " (neu qua xa Tiki hay dung nut Reset -> Mua Thuyen).", "alert-circle")
end
end)
end,
})
SecBoat:Button({
Title = "Keo Thuyen Cua Minh Ve Day",
Callback = function()
local hrp = getHRP()
local boats = workspace:FindFirstChild("Boats")
if not boats or not hrp then return end
for _, boat in ipairs(boats:GetChildren()) do
local owner = boat:FindFirstChild("Owner")
if owner and tostring(owner.Value) == player.Name then
if Hub.isServerBoat(boat) then
notify("Thuyen ServerSim", "Thuyen update moi do Server dieu khien nen khong the keo client-side.", "alert-circle", 3)
break
end
local seat = Hub.getBoatSeat(boat)
local targetCFrame = hrp.CFrame * CFrame.new(0, 6, -12)
if boat.PrimaryPart then boat:PivotTo(targetCFrame) elseif seat then seat.CFrame = targetCFrame end
if cfg.flyBoatEnabled then runtime.boatTarget = targetCFrame.Position end
break
end
end
end,
})
local SecFruitBerry = TabFruit:Section("Trai Ac Quy, Bring Fruit & Berry")
SecFruitBerry:CfgToggle("fruitEspEnabled", "Fruit ESP (Trai Roi Tren Map)")
SecFruitBerry:CfgToggle("bringFruitEnabled", "Bring Fruit (Gom Trai Roi - Khong Gioi Han Tam)", "Dung SimulationRadius toi da (1e9) gom moi trai dang roi/spawn tren toan map thang vao nguoi de cham & nhat ngay", function(v)
if not v and not runtime.boatFlyActive and not runtime.boatReturnActive and not runtime.seaEventBoatDriving and not cfg.bringMobEnabled then
Hub.releaseSimRadius()
end
end)
SecFruitBerry:CfgDropdown("bringFruitMode", "Kieu Bring Fruit (Khong Gioi Han Tam)", {
"Gom Tai Cho (Max Radius - Khong Di Chuyen)",
"Gom + Bay Nhanh Trai Xa (Quay Ve Cho Cu)",
}, "Che do 1 gom tai cho bang Max SimRadius; che do 2 tu bay lay roi quay ve neu trai qua xa bi Server giu")
SecFruitBerry:Button({
Title = "Gom Tat Ca Trai Roi Ngay (1 Click)",
Callback = function()
local h = getHRP()
if h and features.bringDroppedFruits then features.bringDroppedFruits(h, true) end
end,
})
uiRefs.autoGrabFruitToggle = SecFruitBerry:CfgToggle("autoGrabFruitEnabled", "Auto Nhat Trai Ac Quy Roi Tren Map (W2)", "Phat hien trai roi tren map se tu bay toi nhat ngay lap tuc", function(v)
if not v then runtime.fruitMissingSince = 0 end
uiRefs.updateFarmStatus()
end)
SecFruitBerry:CfgToggle("autoStoreGrabbedFruit", "Tu Cat Kho Ngay Khi Nhat Trai Roi")
SecFruitBerry:CfgToggle("autoHopFindFruit", "Auto Hop Server San Trai Roi", "Khong thay trai roi sau 8 giay se tu doi server")
SecFruitBerry:CfgToggle("autoStoreFruitEnabled", "Auto Cat Trai Vao Kho (Store Thong Minh)", "Tu kiem tra kho (FruitCap / ItemReplicationService), trai da co du trong kho se bo qua khong spam")
SecFruitBerry:CfgToggle("autoRandomFruitEnabled", "Auto Random Fruit (Zioles/Cousin)")
SecFruitBerry:Button({
Title = "Cat Tat Ca Trai Ngay (1 Click)",
Callback = function()
local count, skipped = Hub.storeAllFruits(true)
if count > 0 and skipped > 0 then
notify("Fruit Store", string.format("Da cat %d trai! (Bo qua %d trai da day kho)", count, skipped), "package")
elseif count > 0 then
notify("Fruit Store", "Da cat " .. count .. " trai!", "package")
elseif skipped > 0 then
notify("Fruit Store", "Bo qua " .. skipped .. " trai da co san trong kho (day FruitCap).", "package")
else
notify("Fruit Store", "Khong co trai nao de cat.", "package")
end
end,
})
SecFruitBerry:Button({
Title = "Random Fruit Ngay (1 Click)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("Cousin", "Buy", "DLCBoxData") end) end end,
})
SecFruitBerry:CfgToggle("berryEspEnabled", "Berry ESP (White Cloud, Pink Pig...)", "Quet toan map qua BerryBush (hien ten + mau rieng tung loai Berry)", Hub.updateBerryESP)
SecFruitBerry:CfgMultiDropdown("berryCollectFilter", "Loc Loai Berry Can Hai (F2)", features.BERRY_FILTER_VALUES, nil, "Chon Tat Ca hoac tich rieng mau Berry muon hai", function(map)
if next(map) == nil then map["Tat Ca (All)"] = true end
end, { AllowNone = false })
SecFruitBerry:CfgDropdown("berryCollectStyle", "Kieu Hai Berry", { "Tween", "TP" })
uiRefs.autoBerryToggle = SecFruitBerry:CfgToggle("autoBerryEnabled", "Auto Hai Berry Toan Map (RF/ClaimBerry)", "Quet sach bui BerryBush tren map va hai tu dong", function(v)
if not v then runtime.berryEmptySince = 0 end
uiRefs.updateFarmStatus()
end)
SecFruitBerry:CfgToggle("autoBerryHop", "Auto Hop Khi Hai Sach Berry")
end)
uiRefs.registerTab(8, "Che Tao & Shop", "hammer", function(TabWorkshop)
local SecCraft = TabWorkshop:Section("Che Tao Tu Xa - Remote Craft (W3)")
uiRefs.craftStatusPara = SecCraft:Paragraph({ Title = "Nguyen Lieu & Trang Thai Recipe", Desc = "Chon vat pham va bam Kiem Tra Nguyen Lieu de xem so luong thieu/du." })
SecCraft:CfgDropdown("selectedCraftRecipe", "Chon Vat Pham Che Tao", features.RECIPE_LIST, nil, function(s) task.spawn(features.checkCraftRecipe, s) end)
SecCraft:CfgSlider("craftQuantity", "So Luong Craft (cho Scroll / Potion)", 1, 10, 1)
SecCraft:Button({ Title = "Kiem Tra Nguyen Lieu Recipe Da Chon", Callback = function() task.spawn(function() local _, d = features.checkCraftRecipe(cfg.selectedCraftRecipe); notify("Remote Craft", d, nil, 4) end) end })
SecCraft:Button({ Title = "Craft Ngay Vat Pham Da Chon (Tu Xa)", Callback = function() task.spawn(features.craftRecipeKey, cfg.selectedCraftRecipe, cfg.craftQuantity, false) end })
SecCraft:CfgToggle("autoCraftEnabled", "Auto Craft Khi Du Nguyen Lieu", "Kiem tra moi 8 giay va tu dong che tao ngay khi gom du nguyen lieu")
local SecEnch = TabWorkshop:Section("Dap Sao & Phu Phep Scroll Tu Xa (W4)")
uiRefs.enchantStatusPara = SecEnch:Paragraph({ Title = "Ket Qua Phu Phep Gan Nhat", Desc = "Chon Sword/Gun dang co trong Balo de dap sao hoac ep Scroll tu xa." })
local initWeaponList = features.getUpgradeableWeapons()
if cfg.selectedEnchantWeapon == "" and initWeaponList[1] and initWeaponList[1]:sub(1, 1) ~= "(" then
cfg.selectedEnchantWeapon = initWeaponList[1]
end
local enchantWeaponDd = bindSync(SecEnch:Dropdown({
Title = "Chon Vu Khi (Sword / Gun Trong Balo)",
Values = initWeaponList,
Value = (cfg.selectedEnchantWeapon ~= "" and cfg.selectedEnchantWeapon) or initWeaponList[1],
Callback = function(v)
local s = extractDropdownSingle(v)
if s and s:sub(1, 1) ~= "(" then cfg.selectedEnchantWeapon = s end
end,
}), function() return cfg.selectedEnchantWeapon end)
SecEnch:Button({
Title = "Lam Moi Danh Sach Vu Khi",
Callback = function() local fresh = features.getUpgradeableWeapons(); enchantWeaponDd:Refresh(fresh); notify("Vu Khi", "Da quet " .. tostring(#fresh) .. " Sword/Gun trong Balo.", nil, 2) end,
})
SecEnch:Button({ Title = "Dap Sao Vu Khi Da Chon (Upgrade Grade)", Desc = "Nang sao truc tiep tu xa (khong can chay toi Blacksmith)", Callback = function() task.spawn(features.upgradeSelectedWeapon) end })
SecEnch:CfgDropdown("selectedEnchantScroll", "Chon Loai Scroll Phu Phep", features.ENCHANT_SCROLL_LIST)
SecEnch:Button({ Title = "Ep Phu Phep Scroll Len Vu Khi Da Chon", Desc = "Luu y: Se thay the dong phu phep hien tai cua vu khi!", Callback = function() task.spawn(features.enchantSelectedWeapon) end })
local SecStyle = TabWorkshop:Section("Vo Thuat - Fighting Styles (W5)")
SecStyle:CfgDropdown("selectedFightingStyle", "Chon Vo Muon Mua / Doi", features.FIGHTING_STYLE_LIST)
SecStyle:Button({ Title = "Mua / Doi Ngay Vo Da Chon (1 Click Tu Xa)", Callback = function() task.spawn(features.buyFightingStyle, cfg.selectedFightingStyle, false) end })
SecStyle:CfgToggle("autoChainGodhumanEnabled", "Auto Cay Chuoi Vo -> Godhuman (Du 400 Mas Tu Doi)", "Khi vo Melee dang cam dat 400 Mastery tu dong doi sang vo tiep theo trong chuoi Godhuman")
local SecLegend = TabWorkshop:Section("Kiem Hiem (TTK / Boss) & Mau Haki Hiem (W6 / U3)")
SecLegend:CfgToggle("autoBuyLegendSwordEnabled", "Auto Mua Kiem Legendary Sword Dealer (Shisui/Wando/Saddi)", "Kiem tra Dealer moi 8 giay va tu mua kiem chua co")
SecLegend:CfgToggle("autoAssembleTTK", "Tu Ghep True Triple Katana (TTK) Khi Du 3 Kiem")
SecLegend:Button({ Title = "Check & Mua Kiem Legendary Dealer Ngay", Callback = function() features.checkLegendarySwordDealer(false) end })
SecLegend:CfgDropdown("selectedBossSword", "Chon Kiem Boss Muon San", features.BOSS_SWORD_LIST)
uiRefs.autoBossSwordToggle = SecLegend:CfgToggle("autoBossSwordEnabled", "Auto San Kiem Boss Da Chon (W6)", "Tu bay danh Boss roi kiem da chon va tu dung ngay khi co kiem", uiRefs.updateFarmStatus)
SecLegend:CfgToggle("autoBuyHakiColorEnabled", "Auto Mua Mau Haki Hiem (Barista Cousin - U3)", "Tu mua Winter Sky / Pure Red / Snow White khi Barista ban trong server")
SecLegend:Button({ Title = "Check & Mua Mau Haki Ngay (1 Click)", Callback = function() features.checkHakiColorDealer(false) end })
local SecStat = TabWorkshop:Section("Tu Dong Cong Diem Stat & Reset Stat")
SecStat:CfgDropdown("statSelect", "Chon Nhanh Cong Diem", { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" })
SecStat:CfgSlider("statPointsPerTick", "So Diem Cong Moi Lan", 1, 50, 1)
SecStat:CfgToggle("autoStatEnabled", "Auto Cong Diem Stat")
SecStat:Button({
Title = "Reset Stat (Mua Bang F)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("BlackbeardReward", "Refund", "2") end) end end,
})
end)
uiRefs.registerTab(9, "Hitbox", "box", function(TabHitbox)
local SecCfg = TabHitbox:Section("Cau Hinh Hitbox")
local hbToggleUi, hbSizeUi, hbShowUi
local partToggleUis = {}
bindSync(SecCfg:Dropdown({
Title = "Doi Tuong Hitbox",
Values = { "Self", "Players", "Mobs" },
Value = "Self",
NoAutoSave = true,
Callback = function(v)
local s = extractDropdownSingle(v)
if not s then return end
local map = { Self = "self", Players = "others", Mobs = "mob" }
cfg.currentHBT = map[s] or "self"
local prevSync = uiRefs.syncing; uiRefs.syncing = true
if hbToggleUi then pcall(function() hbToggleUi:Set(cfg.hitboxEnabled[cfg.currentHBT]) end) end
if hbSizeUi then pcall(function() hbSizeUi:Set(cfg.hitboxSize[cfg.currentHBT]) end) end
if hbShowUi then pcall(function() hbShowUi:Set(cfg.showHitbox[cfg.currentHBT]) end) end
for p, tog in pairs(partToggleUis) do pcall(function() tog:Set(cfg.selectedBodyParts[cfg.currentHBT][p] == true) end) end
uiRefs.syncing = prevSync
end,
}), function() local rev = { self = "Self", others = "Players", mob = "Mobs" }; return rev[cfg.currentHBT] or "Self" end)
hbToggleUi = bindSync(SecCfg:Toggle({
Title = "Bat Hitbox",
Value = cfg.hitboxEnabled[cfg.currentHBT],
Callback = function(v) cfg.hitboxEnabled[cfg.currentHBT] = v; if not v then Hub.disableHitbox(cfg.currentHBT) end end,
}), function() return cfg.hitboxEnabled[cfg.currentHBT] end)
hbSizeUi = bindSync(SecCfg:Slider({
Title = "Hitbox Size",
Value = { Min = 5, Max = 500, Default = cfg.hitboxSize[cfg.currentHBT] },
Step = 1,
Callback = function(v) cfg.hitboxSize[cfg.currentHBT] = v end,
}), function() return cfg.hitboxSize[cfg.currentHBT] end)
hbShowUi = bindSync(SecCfg:Toggle({
Title = "Hien Khung Hitbox (ForceField)",
Value = cfg.showHitbox[cfg.currentHBT],
Callback = function(v) cfg.showHitbox[cfg.currentHBT] = v end,
}), function() return cfg.showHitbox[cfg.currentHBT] end)
SecCfg:CfgInput("mobPath", "Mob Folder Path (cho che do Mobs)", "workspace.Enemies", nil, function() runtime.mobHitboxCache.lastScan = 0 end, { NonEmpty = true })
SecCfg:Button({
Title = "Reset Cau Hinh Hitbox Hien Tai",
Callback = function()
local cur = cfg.currentHBT
cfg.hitboxEnabled[cur] = false; cfg.hitboxSize[cur] = 10; cfg.showHitbox[cur] = false
for _, pName in ipairs(bodyPartNames) do
cfg.selectedBodyParts[cur][pName] = false
if partToggleUis[pName] then pcall(function() partToggleUis[pName]:Set(false) end) end
end
Hub.disableHitbox(cur)
if hbToggleUi then pcall(function() hbToggleUi:Set(false) end) end
if hbSizeUi then pcall(function() hbSizeUi:Set(10) end) end
if hbShowUi then pcall(function() hbShowUi:Set(false) end) end
cfgMgr.scheduleSave()
end,
})
local SecParts = TabHitbox:Section("Chon Bo Phan (Body Parts)")
for _, pName in ipairs(bodyPartNames) do
partToggleUis[pName] = bindSync(SecParts:Toggle({
Title = "Bo Phan: " .. pName,
Value = cfg.selectedBodyParts[cfg.currentHBT][pName] == true,
Callback = function(v) cfg.selectedBodyParts[cfg.currentHBT][pName] = v end,
}), function() return cfg.selectedBodyParts[cfg.currentHBT][pName] == true end)
end
end)
uiRefs.registerTab(10, "Di Chuyen & Server", "map-pin", function(TabUtils)
local SecWorld = TabUtils:Section("Chuyen Sea (World Travel)")
SecWorld:Button({
Title = "Qua Sea 1 (First Sea)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("TravelMain") end) end end,
})
SecWorld:Button({
Title = "Qua Sea 2 (Second Sea)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("TravelDressrosa") end) end end,
})
SecWorld:Button({
Title = "Qua Sea 3 (Third Sea)",
Callback = function() local c = getCommF(); if c then pcall(function() c:InvokeServer("TravelZou") end) end end,
})
local SecTp = TabUtils:Section("Teleport Dao & NPC Thong Minh (U1)")
local islandTpNames = features.getIslandTpList()
if not table.find(islandTpNames, cfg.selectedTpIsland) and islandTpNames[1] then cfg.selectedTpIsland = islandTpNames[1] end
local npcTpNames = features.getNpcTpList()
if not table.find(npcTpNames, cfg.selectedTpNpc) and npcTpNames[1] then cfg.selectedTpNpc = npcTpNames[1] end
SecTp:CfgDropdown("selectedTpIsland", "Chon Dao / Khu Vuc Teleport", islandTpNames)
SecTp:Button({
Title = "Bay / Teleport Toi Dao Da Chon",
Callback = function()
local pos = features.getIslandTpMap()[cfg.selectedTpIsland]
if pos then features.smartTeleportTo(pos, cfg.selectedTpIsland)
else notify("Smart Teleport", "Khong tim thay toa do dao nay o Sea hien tai.", nil, 2.5) end
end,
})
SecTp:CfgDropdown("selectedTpNpc", "Chon NPC / Diem Quan Trong", npcTpNames)
SecTp:Button({
Title = "Bay / Teleport Toi NPC Da Chon",
Callback = function()
local pos = features.CURATED_NPCS[cfg.selectedTpNpc]
if pos then features.smartTeleportTo(pos, cfg.selectedTpNpc) end
end,
})
SecTp:CfgToggle("smartTpUsePortals", "Tu Di Tat Qua Cong Portal Sea 3 (Instant Shortcut)", "Tu nhay cong Castle / Mansion / Hydra truoc roi moi bay doan ngan con lai")
SecTp:Button({ Title = "Dung Bay Teleport Ngay", Callback = function() features.stopSmartTeleport(); notify("Smart Teleport", "Da dung bay teleport.", nil, 2) end })
local SecMove = TabUtils:Section("Di Chuyen & Nhan Vat")
SecMove:CfgToggle("tpEnabled", "TP Walk Speed")
SecMove:CfgSlider("tpSpeed", "He So Toc Do Di Bo", 1, 12, 0.5, nil, nil, { Float = true })
SecMove:CfgToggle("infinityJumpEnabled", "Infinity Sky Jump", nil, function() Hub.applyCharMovementAttrs() end)
SecMove:CfgToggle("jumpHeightEnabled", "Custom Jump Height", nil, function() Hub.applyCharMovementAttrs() end)
SecMove:CfgSlider("jumpHeightValue", "Jump Height", 7.2, 400, 1, nil, function() Hub.applyCharMovementAttrs() end, { Float = true })
SecMove:CfgSlider("dashLengthValue", "Dash Length", 0, 300, 5, nil, function() Hub.applyCharMovementAttrs() end)
SecMove:CfgToggle("waterWalkEnabled", "Water Walk (Di Tren Nuoc)", nil, Hub.syncWaterWalkFoam)
SecMove:CfgToggle("antiWaterEnabled", "Anti Water (Chong Chim)")
SecMove:CfgToggle("infiniteZoomEnabled", "Infinite Camera Zoom", "Mo rong zoom toi da len 1500 stud", uiRefs.setInfiniteZoom)
local SecHop = TabUtils:Section("Server Info & Hopper Pro")
uiRefs.serverStatusPara = SecHop:Paragraph({ Title = "Trang Thai Server Hien Tai", Desc = "Dang do ping & thong tin server..." })
SecHop:Button({
Title = "Copy JobId",
Desc = "Sao chep JobId server hien tai vao clipboard",
Callback = function()
local jobId = tostring(game.JobId or "")
if jobId == "" then notify("Server Info", "Khong lay duoc JobId server hien tai.", nil, 2.5); return end
local clipFn = setclipboard or toclipboard
if type(clipFn) == "function" then
local ok = pcall(clipFn, jobId)
notify("Server Info", ok and ("Da copy JobId: " .. jobId:sub(1, 12) .. "...") or "Khong the copy JobId vao clipboard.", nil, 2.5)
else
notify("Server Info", "Executor khong ho tro clipboard. JobId: " .. jobId:sub(1, 12) .. "...", nil, 3)
end
end,
})
uiRefs.hopStatusPara = SecHop:Paragraph({ Title = "Server Hopper Pro (Region)", Desc = "Bam Scan Server de lay danh sach Region that, chon Kieu Hop roi bam Hop." })
SecHop:Button({ Title = "1. Scan Server & Cap Nhat Region", Desc = "Quet truc tiep tu __ServerBrowser (co Region, so nguoi & Bounty that)", Callback = Hub.triggerScanRegions })
do
local initRegions = runtime.hopCachedRegionValues or { "All Regions", "Singapore", "Hong Kong", "Malaysia", "Indonesia", "Japan", "United States", "Germany" }
local hasSaved = false
for _, r in ipairs(initRegions) do
if (r:gsub("%s*%(%d+%)$", "")):lower() == tostring(cfg.hopRegion or "All Regions"):lower() then hasSaved = true; break end
end
if not hasSaved and type(cfg.hopRegion) == "string" and cfg.hopRegion ~= "" then
table.insert(initRegions, cfg.hopRegion)
end
uiRefs.hopRegionDropdown = bindSync(SecHop:Dropdown({
Title = "2. Chon Region Server",
Values = initRegions,
Value = runtime.hopCachedMatchedLabel or cfg.hopRegion,
Callback = function(v)
local s = extractDropdownSingle(v)
if s then cfg.hopRegion = (s:gsub("%s*%(%d+%)$", "")) end
end,
}), function()
local rawVals = uiRefs.hopRegionDropdown and uiRefs.hopRegionDropdown.Raw and uiRefs.hopRegionDropdown.Raw.Values
if type(rawVals) == "table" then
local target = tostring(cfg.hopRegion or "All Regions"):lower()
for _, opt in ipairs(rawVals) do
if type(opt) == "string" and (opt:gsub("%s*%(%d+%)$", "")):lower() == target then return opt end
end
end
return cfg.hopRegion
end)
end
SecHop:CfgDropdown("hopSortMode", "3. Kieu Hop", { "Lowest Player (It Nguoi Nhat)", "High Bounty (Bounty Cao Nhat)" })
SecHop:Button({ Title = "4. Hop Server Ngay", Desc = "Hop dung Region & Kieu Hop da chon, tu thu server ke neu day/loi (bam lai de huy)", Callback = function() Hub.startServerHop() end })
SecHop:CfgToggle("hopAutoReexec", "Tu Chay Lai Hub Sau Khi Hop", "Dung queue_on_teleport tu nap lai script tu GitHub khi qua server moi")
SecHop:Button({ Title = "Rejoin Server Hien Tai", Callback = Hub.rejoinCurrentServer })
local SecAfk = TabUtils:Section("Bao Ve AFK (Auto Rejoin & Anti Admin)")
SecAfk:CfgToggle("antiAfkEnabled", "Anti AFK")
SecAfk:CfgToggle("autoRejoinEnabled", "Auto Rejoin Khi Bi Kick / Rot Mang", "Tu luu config, queue chay lai hub (queue_on_teleport), retry rejoin khi bi kick/rot mang va tu chon lai team", features.syncAutoRejoin)
SecAfk:CfgToggle("autoHopAdminEnabled", "Auto Hop Khi Co Admin Vao Server", "Kiem tra rank group Blox Fruits & attribute Admin", features.syncAdminHop)
end)
uiRefs.registerTab(11, "Cai Dat & FPS", "settings", function(TabSettings)
local themeList = { "Dark", "Darker", "Light", "Aqua", "Amethyst", "Rose" }
pcall(function() if type(Fluent.Themes) == "table" and #Fluent.Themes > 0 then themeList = Fluent.Themes end end)
local SecUi = TabSettings:Section("Giao Dien & Toi Uu FPS")
SecUi:CfgDropdown("uiTheme", "Chon Giao Dien (Theme)", themeList, nil, function(s)
pcall(function() Fluent:SetTheme(s) end)
uiRefs.applyControlTheme()
end)
SecUi:CfgToggle("uiTransparency", "Hieu Ung Trong Suot (Transparency)", nil, function(v) pcall(function() Fluent:ToggleTransparency(v) end) end)
SecUi:CfgToggle("uiAcrylic", "Hieu Ung Acrylic Blur", "Mac dinh tat de mo hub sieu nhe", function(v) pcall(function() Fluent:ToggleAcrylic(v) end) end)
bindSync(SecUi:Keybind({
Title = "Phim Tat An/Hien Hub",
Value = cfg.uiMinimizeKey,
Callback = function(v)
local kc = cfgMgr.resolveKeyCode(v, nil)
if kc then
cfg.uiMinimizeKey = kc.Name
pcall(function() Fluent.MinimizeKey = kc; Window.MinimizeKey = kc end)
end
end,
}), function() return cfg.uiMinimizeKey end)
SecUi:CfgToggle("autoGameFastModeEnabled", "Auto Fast Mode (Bat Fast Mode Chinh Thuc Cua Game)", "Tu dong bat Fast Mode goc cua Blox Fruits (FastModeToggle + FastModeVFX + OptimizerActor + dong bo nut Settings) moi khi vao game / rejoin", uiRefs.setGameFastMode)
SecUi:CfgToggle("fpsBoostEnabled", "FPS Boost Pro (Update Moi)", "Bat FastMode, tat bong/nuoc dong/den/Particle/Trail/Beam/PostFX (giu nguyen Highlight & ESP)", uiRefs.setFpsBoost)
SecUi:CfgToggle("fpsBoostDisableWeather", "FPS Boost: Tat Tuyet / Mua / Gio / May (Update Moi)", "Tat SnowPrecipitation, RainPrecipitation, Clouds & hieu ung thoi tiet", uiRefs.refreshFpsBoost)
SecUi:CfgToggle("fpsBoostStripTextures", "FPS Boost: An SurfaceAppearance & Texture Map (Sieu Nhe)", "An 226+ SurfaceAppearance & Decal/Texture tren map de giam tai GPU toi da (co the bat lai)", uiRefs.refreshFpsBoost)
SecUi:CfgToggle("removeFogEnabled", "Remove Fog (Ca Sea 6 / Leviathan)", "Xoa Fog qua LightingEnvironment, WhiteoutAir, CaveFog, SeaRimAir, FakeFog & FogBanks trong Sea Danger 1-6 (tat di se khoi phuc)", uiRefs.setRemoveFog)
SecUi:CfgToggle("disableDamageCounter", "Tat So Sat Thuong (Damage Counter)", "An so dame bay len de do lag khi danh quai dong", uiRefs.setDisableDamageCounter)
SecUi:CfgDropdown("afkRenderMode", "Man Hinh AFK (Tiet Kiem GPU)", { "Tat (Binh Thuong)", "Man Hinh Den (Tiet Kiem GPU)", "Man Hinh Trang" }, "Tat 3D render de treo may sieu nhe (khong tu luu khi rejoin)", uiRefs.setAfkRenderMode, { NoAutoSave = true })
local SecCfg = TabSettings:Section("Config & Auto Save")
uiRefs.configStatusPara = SecCfg:Paragraph({ Title = "Trang Thai Config", Desc = "Tu dong luu: BAT | File: j4f_bf_config.json" })
SecCfg:CfgToggle("autoSaveConfig", "Tu Dong Luu Config (Auto Save)", "Moi khi chinh bat ky nut / thanh truot / danh sach nao se tu luu vao j4f_bf_config.json", function() cfgMgr.save(); uiRefs.updateConfigStatus() end, { NoAutoSave = true })
SecCfg:CfgToggle("autoLoadConfig", "Tu Load Config Khi Vao Game", "Tu dong nap j4f_bf_config.json (Region Hop, Tween, PvP, Whitelist, Theme...) khi mo hub", function() cfgMgr.save() end, { NoAutoSave = true })
SecCfg:CfgToggle("autoLoadFarmToggles", "Load Ca Trang Thai Bat Farm", "Mac dinh BAT — tu chay lai cac nut Farm/Aura/Su Kien da luu khi vao lai game hoac rejoin", function() cfgMgr.save() end, { NoAutoSave = true })
SecCfg:Button({
Title = "Luu Config Ngay",
Desc = "Luu cau hinh hien tai vao j4f_bf_config.json",
Callback = function()
local ok, err = cfgMgr.save()
notify("Config", ok and ("Da luu cau hinh vao " .. cfgMgr.FILE) or ("Loi luu config: " .. tostring(err)), nil, 2.5)
end,
})
SecCfg:Button({
Title = "Tai Lai Config",
Desc = "Doc lai j4f_bf_config.json va dong bo giao dien",
Callback = function()
local ok, err = cfgMgr.load(true)
if ok then uiRefs.syncAll(); uiRefs.applyLoadedConfigEffects(); notify("Config", "Da tai lai cau hinh tu " .. cfgMgr.FILE, nil, 2.5)
else notify("Config", "Khong tai duoc config: " .. tostring(err), nil, 3) end
end,
})
SecCfg:Button({
Title = "Reset Mac Dinh",
Desc = "Dua toan bo cau hinh ve mac dinh an toan (giu Mahiru2k10 trong Whitelist)",
Callback = function()
cfgMgr.reset(); uiRefs.syncAll(); uiRefs.applyLoadedConfigEffects()
if cfg.autoSaveConfig then cfgMgr.save() end
notify("Config", "Da dat lai cau hinh mac dinh.", nil, 2.5)
end,
})
local SecHook = TabSettings:Section("Discord Webhook Bao Do Hiem (U4)")
SecHook:CfgInput("webhookUrl", "Discord Webhook URL", "Dan link Discord Webhook vao day...")
SecHook:CfgMultiDropdown("webhookEvents", "Chon Su Kien Bao Discord", {
"God's Chalice / Fist of Darkness", "Trai Roi / Nhat Trai", "Mirage / Kitsune / Prehistoric",
"Blue Gear / Dragon Egg", "Qua Su Kien / Auto Delivery", "Full Moon", "Legendary Sword / Haki Dealer",
})
SecHook:CfgToggle("webhookEnabled", "Bat Thong Bao Discord Webhook")
SecHook:Button({
Title = "Gui Tin Nhan Test Webhook",
Callback = function()
local ok, msg = features.sendWebhook("Test Webhook J4F Hub", "Ket noi Discord Webhook thanh cong!", 5763719, "test", 0)
notify("Discord Webhook", ok and "Da gui tin nhan test toi Discord!" or ("Loi: " .. tostring(msg)), nil, 3)
end,
})
local SecSys = TabSettings:Section("He Thong")
SecSys:Button({
Title = "Load Infinite Yield",
Callback = function() pcall(function() loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))() end) end,
})
SecSys:Button({
Title = "Unload & Don Dep Hub",
Desc = "Ngat toan bo loop, ket noi va xoa GUI sach se",
Callback = function() if cleanupSelf then cleanupSelf() end end,
})
end)
pcall(function() Window:SelectTab(1) end)
local keyNameMap = {
Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F,
}
trackConn(RunService.Heartbeat:Connect(function(dt)
if not state.alive then return end
local hasFarmTarget = (cfg.autoEliteBossEnabled and runtime.autoEliteTarget ~= nil)
or (runtime.extMoveModel ~= nil)
or (cfg.autoBossEnabled and runtime.autoBossTarget ~= nil)
or (cfg.autoFarmBonesEnabled and runtime.autoBoneTarget ~= nil)
or (cfg.autoEctoplasmEnabled and runtime.autoEctoplasmTarget ~= nil)
or (cfg.autoKatakuriEnabled and runtime.autoKatakuriTarget ~= nil)
or (cfg.autoRaidEnabled and runtime.autoRaidTarget ~= nil)
or (cfg.autoDungeonEnabled and runtime.autoDungeonTarget ~= nil)
or (runtime.extMovePos ~= nil)
or (runtime.farmPatrolPos ~= nil)
local hasIslandMove = cfg.islandTweenEnabled["Mirage Island"] or cfg.islandTweenEnabled["Kitsune Island"] or cfg.islandTweenEnabled["Prehistoric Island"]
local needWork = cfg.tpEnabled or cfg.tpBoatEnabled or cfg.bringFruitEnabled or cfg.pvpSkyEvadeEnabled or runtime.pvpEvading or cfg.pvpTweenEnabled
or cfg.fishLockPosEnabled or runtime.fishBuyBaitActive
or hasIslandMove or cfg.autoChestMirage or cfg.flyBoatEnabled or cfg.autoFarmCandyEnabled or runtime.winterGachaOverrideActive or runtime.presentDropOverrideActive
or hasFarmTarget or cfg.autoChestAllMap or runtime.manualTrialGlide or runtime.boatReturnActive or state.gliding
or state.noclipActive or state.tweenVelocity ~= nil or runtime.bringAnchorPos ~= nil
or (cfg.bringMobEnabled and Hub.isMobileBringMob and Hub.isMobileBringMob())
if not needWork then
if cfg.waterWalkEnabled and cfg.antiWaterEnabled then
local c = getChar()
local hrp = getHRP(c)
if hrp and hrp.Position.Y < cfg.antiWaterThreshold then
local hum = getHum(c)
if hum and not Hub.isCharacterSeated(c, hum) then
hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
hrp.CFrame = CFrame.new(hrp.Position.X, 1, hrp.Position.Z) * hrp.CFrame.Rotation
end
end
end
return
end
local c = getChar()
local hrp = getHRP(c)
local hum = getHum(c)
if not c or not hrp or not hum then return end
if hum.Health <= 0 then
if state.activeTween then stopActiveTween() end
return
end
if cfg.autoFarmCandyEnabled and not runtime.winterGachaOverrideActive and not runtime.presentDropOverrideActive and features.stepCandyFast then
features.stepCandyFast(hrp)
end
if cfg.bringFruitEnabled and features.bringDroppedFruits and (os.clock() - (runtime.lastBringFruitAt or 0)) >= 0.25 then
runtime.lastBringFruitAt = os.clock()
features.bringDroppedFruits(hrp, false)
end
if cfg.tpEnabled and not Hub.isCharacterSeated(c, hum) and hum.MoveDirection.Magnitude > 0 then
local extra = (cfg.tpSpeed - 1) * hum.WalkSpeed
if extra > 0 then
hrp.CFrame = hrp.CFrame + (hum.MoveDirection * extra * dt)
end
end
if cfg.waterWalkEnabled and cfg.antiWaterEnabled and not Hub.isCharacterSeated(c, hum) and not state.noclipActive
and not runtime.manualTrialGlide and not runtime.boatReturnActive and hrp.Position.Y < cfg.antiWaterThreshold then
hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
hrp.CFrame = CFrame.new(hrp.Position.X, 1, hrp.Position.Z) * hrp.CFrame.Rotation
end
local movedByHub = (runtime.manualTrialGlide == true) or (runtime.boatReturnActive == true) or (state.gliding == true)
if not movedByHub and runtime.winterGachaOverrideActive and runtime.winterGachaMovePos then
runtime.fishLockReturning = false
if (hum.Sit or hum.SeatPart ~= nil) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
Hub.stepFollowTarget(hrp, Hub.getSafeTransitGoal(hrp.Position, runtime.winterGachaMovePos), cfg.tweenSpeed, dt)
movedByHub = true
end
if not movedByHub and runtime.presentDropOverrideActive and runtime.presentDropMovePos then
runtime.fishLockReturning = false
if (hum.Sit or hum.SeatPart ~= nil) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
Hub.stepFollowTarget(hrp, Hub.getSafeTransitGoal(hrp.Position, runtime.presentDropMovePos), cfg.tweenSpeed, dt)
movedByHub = true
end
if not movedByHub and runtime.fishBuyBaitActive and runtime.fishBuyBaitPos then
if (hum.Sit or hum.SeatPart ~= nil) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
Hub.stepFollowTarget(hrp, Hub.getSafeTransitGoal(hrp.Position, runtime.fishBuyBaitPos), cfg.tweenSpeed, dt)
movedByHub = true
end
if not movedByHub and cfg.fishLockPosEnabled and type(cfg.fishLockedPos) == "table" then
local lp = cfg.fishLockedPos
if lp.x and lp.y and lp.z and (not lp.sea or lp.sea == features.getCurrentSeaName()) then
local curPos = hrp.Position
local dx, dy, dz = curPos.X - lp.x, curPos.Y - lp.y, curPos.Z - lp.z
local distSq = dx * dx + dy * dy + dz * dz
if distSq > 9 then
if (hum.Sit or hum.SeatPart ~= nil) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
Hub.stepFollowTarget(hrp, Hub.getSafeTransitGoal(hrp.Position, Vector3.new(lp.x, lp.y, lp.z)), cfg.tweenSpeed, dt)
runtime.fishLockReturning = true
elseif runtime.fishLockReturning then
hrp.CFrame = CFrame.new(lp.x, lp.y, lp.z) * CFrame.Angles(0, tonumber(lp.yaw) or 0, 0)
ensureAntiGravity(hrp, false)
setNoClip(false)
runtime.fishLockReturning = false
end
movedByHub = true
end
elseif runtime.fishLockReturning then
runtime.fishLockReturning = false
end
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
if not movedByHub and cfg.pvpTweenEnabled then
local tName = cfg.pvpTweenTarget
if type(tName) == "string" and tName ~= "" and tName:sub(1, 1) ~= "(" then
local tPlr = runtime.pvpTweenCachedPlr
local tHRP = runtime.pvpTweenCachedHRP
local tHum = runtime.pvpTweenCachedHum
if runtime.pvpTweenCachedName ~= tName or not (tPlr and tPlr.Parent == Players) then
tPlr = Players:FindFirstChild(tName)
runtime.pvpTweenCachedName = tName
runtime.pvpTweenCachedPlr = tPlr
tHRP = nil
tHum = nil
end
if tPlr then
local tChar = tPlr.Character
if not tChar then
tHRP = nil
tHum = nil
else
if not (tHRP and tHRP.Parent == tChar) then
tHRP = tChar:FindFirstChild("HumanoidRootPart")
end
if not (tHum and tHum.Parent == tChar) then
tHum = tChar:FindFirstChildOfClass("Humanoid")
end
end
else
tHRP = nil
tHum = nil
end
runtime.pvpTweenCachedHRP = tHRP
runtime.pvpTweenCachedHum = tHum
if tHRP and (not tHum or tHum.Health > 0) then
if (hum.Sit or hum.SeatPart ~= nil) and Hub.standFromBoat then
Hub.standFromBoat(hum)
end
if runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
local tPos = tHRP.Position
Hub.stepFollowTarget(hrp, Vector3.new(tPos.X, tPos.Y + 3, tPos.Z), cfg.tweenSpeed, dt)
movedByHub = true
end
elseif runtime.pvpTweenCachedPlr ~= nil or runtime.pvpTweenCachedHRP ~= nil then
clearPvpTweenCache()
end
end
if not movedByHub and hasIslandMove then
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
runtime.chestTarget = nil; runtime.chestTargetSince = 0
elseif cfg.autoChestStyle == "TP" then
if os.clock() - runtime.lastLootTime >= 1.2 then
hrp.CFrame = CFrame.new(chestPos + Vector3.new(0, 2, 0))
runtime.touchedChests[runtime.chestTarget.Parent] = true
runtime.chestTarget = nil; runtime.chestTargetSince = 0
runtime.lastLootTime = os.clock()
end
movedByHub = true
else
local hDist = (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(chestPos.X, chestPos.Z)).Magnitude
local dest = (hDist > 35) and Vector3.new(chestPos.X, chestPos.Y + 35, chestPos.Z) or (chestPos + Vector3.new(0, 2, 0))
if stepMoveTowards(hrp, dest, cfg.tweenSpeed, dt, false) and hDist <= 35 then
runtime.touchedChests[runtime.chestTarget.Parent] = true
runtime.chestTarget = nil; runtime.chestTargetSince = 0
end
movedByHub = true
end
end
end
end
if cfg.flyBoatEnabled and not runtime.boatReturnActive then
local boat, seat = Hub.findActiveBoat(hum, hrp)
if boat and Hub.isServerBoat(boat) then
if runtime.currentBoat then Hub.releaseBoat() end
boat, seat = nil, nil
end
if boat ~= runtime.currentBoat then
Hub.releaseBoat()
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
if v:IsA("BasePart") then table.insert(runtime.boatParts, v) end
end
end
else
runtime.boatSeat = seat
end
if runtime.currentBoat and runtime.currentBoat.Parent and seat then
Hub.refreshSimRadius(550)
local stepDt = math.min(dt, 0.05)
if seat.Occupant == hum then
runtime.boatFlyActive = true
Hub.setBoatShipControllerPaused(runtime.currentBoat, true)
Hub.ensureBoatPhysics(seat, true)
Hub.setBoatNoClip(runtime.boatParts, true, seat)
setNoClip(true)
if not runtime.boatTargetY then runtime.boatTargetY = seat.Position.Y end
local cam = workspace.CurrentCamera
local moveDir = Vector3.zero
local typing = UserInputService:GetFocusedTextBox() ~= nil
if cam then
local camLook = cam.CFrame.LookVector
local flatCamLook = Vector3.new(camLook.X, 0, camLook.Z)
local flatCamRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
local look, right = camLook, cam.CFrame.RightVector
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
if moveDir.Magnitude < 0.01 and hum.MoveDirection.Magnitude > 0.05 then
local md = hum.MoveDirection
if cfg.flyBoatStyle == "Follow Camera Look" then
local fwdAmt = (flatCamLook.Magnitude > 0.01) and md:Dot(flatCamLook.Unit) or 1
moveDir = (fwdAmt >= -0.2) and camLook or -camLook
else
moveDir = Vector3.new(md.X, 0, md.Z)
end
end
local moveVel = (moveDir.Magnitude > 0.01) and (moveDir.Unit * cfg.flyBoatSpeed) or Vector3.zero
local savedM = runtime.boatOrigMovers[seat]
local minSeaY = (savedM and savedM.seaY) or Hub.getBoatSeaY(seat, seat:FindFirstChildOfClass("BodyPosition"))
if cfg.flyBoatStyle == "Follow Camera Look" then
if math.abs(moveVel.Y) > 1 then
runtime.boatTargetY = math.clamp(runtime.boatTargetY + (moveVel.Y * stepDt), minSeaY, 650)
end
runtime.boatTargetY = math.clamp(runtime.boatTargetY, seat.Position.Y - 45, seat.Position.Y + 45)
else
local dy = cfg.flyBoatHeight - runtime.boatTargetY
local maxVertStep = math.max(cfg.flyBoatSpeed * 0.85, 160) * stepDt
runtime.boatTargetY = math.clamp(runtime.boatTargetY + math.clamp(dy, -maxVertStep, maxVertStep), seat.Position.Y - 60, seat.Position.Y + 60)
end
local yaw
if flatCamLook.Magnitude > 0.01 then yaw = math.atan2(-flatCamLook.X, -flatCamLook.Z)
else local _, seatYaw = seat.CFrame:ToEulerAnglesYXZ(); yaw = seatYaw end
local desiredRot = (cfg.flyBoatStyle == "Follow Camera Look")
and (CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.clamp(math.asin(math.clamp(camLook.Y, -1, 1)), -math.rad(45), math.rad(45)), 0, 0))
or CFrame.Angles(0, yaw, 0)
Hub.driveBoatPhysics(seat, moveVel, runtime.boatTargetY, desiredRot)
runtime.boatHoldYaw = yaw; runtime.boatTarget = seat.Position; runtime.boatHoverCFrame = desiredRot
movedByHub = true
end
else
if cfg.flyBoatOffSeatMode == "Ha Xuong Bien" then
if runtime.boatFlyActive then
runtime.boatFlyActive = false
Hub.ensureBoatPhysics(seat, false, true)
Hub.setBoatShipControllerPaused(runtime.currentBoat, false)
Hub.setBoatNoClip(runtime.boatParts, false)
runtime.boatTarget = seat.Position; runtime.boatTargetY = seat.Position.Y; runtime.boatHoverCFrame = seat.CFrame
end
elseif cfg.flyBoatOffSeatMode == "Bay Theo Minh" then
runtime.boatFlyActive = true
Hub.setBoatShipControllerPaused(runtime.currentBoat, true)
Hub.ensureBoatPhysics(seat, true)
Hub.setBoatNoClip(runtime.boatParts, true, seat)
local savedM = runtime.boatOrigMovers[seat]
local minSeaY = (savedM and savedM.seaY) or Hub.getBoatSeaY(seat, seat:FindFirstChildOfClass("BodyPosition"))
local goalY = math.max(hrp.Position.Y + 35, minSeaY + 10)
local curY = runtime.boatTargetY or seat.Position.Y
local maxVertStep = math.max(cfg.flyBoatSpeed * 0.85, 160) * stepDt
runtime.boatTargetY = math.clamp(curY + math.clamp(goalY - curY, -maxVertStep, maxVertStep), seat.Position.Y - 60, seat.Position.Y + 60)
local diffXZ = Vector3.new(hrp.Position.X - seat.Position.X, 0, hrp.Position.Z - seat.Position.Z)
local distXZ = diffXZ.Magnitude
local followVel = (distXZ > 10) and (diffXZ.Unit * math.clamp(distXZ * 4, 40, math.max(cfg.flyBoatSpeed, 300))) or Vector3.zero
local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
local yaw = (flatLook.Magnitude > 0.01) and math.atan2(-flatLook.X, -flatLook.Z) or (runtime.boatHoldYaw or 0)
runtime.boatHoldYaw = yaw
Hub.driveBoatPhysics(seat, followVel, runtime.boatTargetY, CFrame.Angles(0, yaw, 0))
runtime.boatTarget = seat.Position
elseif runtime.boatFlyActive then
local owned = true
if type(isnetworkowner) == "function" then
local ok, res = pcall(isnetworkowner, seat)
if ok and res == false then owned = false end
end
if not owned then
Hub.setBoatNoClip(runtime.boatParts, false)
runtime.boatTargetY = seat.Position.Y; runtime.boatTarget = seat.Position
else
Hub.setBoatShipControllerPaused(runtime.currentBoat, true)
Hub.ensureBoatPhysics(seat, true)
Hub.setBoatNoClip(runtime.boatParts, true, seat)
local holdY = runtime.boatTargetY or seat.Position.Y
local holdYaw = runtime.boatHoldYaw
if not holdYaw then local _, sy = seat.CFrame:ToEulerAnglesYXZ(); holdYaw = sy; runtime.boatHoldYaw = holdYaw end
Hub.driveBoatPhysics(seat, Vector3.zero, holdY, CFrame.Angles(0, holdYaw, 0))
runtime.boatTarget = seat.Position
end
end
end
end
end
if cfg.tpBoatEnabled and not cfg.flyBoatEnabled and not runtime.boatReturnActive and not runtime.winterGachaOverrideActive and not runtime.presentDropOverrideActive then
local bStyle = tostring(cfg.boatSpeedStyle or "ServerSim Turbo Assist (Boost + Boiler + Gio + Khong Da)")
if bStyle:find("Ocean Glide", 1, true) then
if Hub.releaseServerBoatTurboAssist then Hub.releaseServerBoatTurboAssist() end
if not movedByHub and Hub.stepOceanGlide and Hub.stepOceanGlide(c, hrp, hum, dt) then
movedByHub = true
end
else
runtime.oceanGlideActive = false
local boat, seat = Hub.findActiveBoat(hum, hrp)
if Hub.stepServerBoatTurboAssist then
Hub.stepServerBoatTurboAssist(boat, seat, hum, hrp)
end
end
else
if Hub.releaseServerBoatTurboAssist then
Hub.releaseServerBoatTurboAssist()
end
if runtime.oceanGlideActive then
runtime.oceanGlideActive = false
end
end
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
local tPos = tPart.Position
local baseY = tPos.Y
if isMob and not isSeaEvt then
local mobVy = tPart.AssemblyLinearVelocity.Y
if runtime.farmMobBaseRef ~= farmTarget or runtime.farmMobBaseY == nil then
local keepPrev = runtime.farmMobBaseY ~= nil
and math.abs(mobVy) > 4
and tPos.Y > runtime.farmMobBaseY + 6
and ((tPos.X - hrp.Position.X) ^ 2 + (tPos.Z - hrp.Position.Z) ^ 2) <= 14400
runtime.farmMobBaseRef = farmTarget
if not keepPrev then
runtime.farmMobBaseY = tPos.Y
end
runtime.farmMobStableAt = 0
else
if tPos.Y < runtime.farmMobBaseY then
runtime.farmMobBaseY = tPos.Y
runtime.farmMobStableAt = 0
elseif tPos.Y > runtime.farmMobBaseY + 2 then
if math.abs(mobVy) < 2.5 and (tPos.Y - runtime.farmMobBaseY) <= 18 then
local nowClk = os.clock()
if runtime.farmMobStableAt == 0 then
runtime.farmMobStableAt = nowClk
elseif (nowClk - runtime.farmMobStableAt) >= 0.45 then
runtime.farmMobBaseY = tPos.Y
runtime.farmMobStableAt = 0
end
else
runtime.farmMobStableAt = 0
end
else
runtime.farmMobStableAt = 0
end
end
baseY = runtime.farmMobBaseY
else
runtime.farmMobBaseRef = nil
runtime.farmMobBaseY = nil
runtime.farmMobStableAt = 0
end
local useOrbit = isMob and Hub.isFarmOrbitStyle and Hub.isFarmOrbitStyle()
if useOrbit then
local orbR = math.clamp(tonumber(cfg.farmOrbitRadius) or 16, 6, 45)
local orbSpd = math.clamp(tonumber(cfg.farmOrbitSpeed) or 4, 1, 12)
local stepDt = math.min(dt or 0.016, 0.05)
runtime.farmOrbitAngle = ((runtime.farmOrbitAngle or 0) + stepDt * orbSpd) % (math.pi * 2)
local goalPos = Vector3.new(tPos.X + math.cos(runtime.farmOrbitAngle) * orbR, baseY + yOff, tPos.Z + math.sin(runtime.farmOrbitAngle) * orbR)
Hub.stepFollowTarget(hrp, goalPos, cfg.tweenSpeed, dt)
local curP = hrp.Position
local hdx, hdz = curP.X - tPos.X, curP.Z - tPos.Z
if (hdx * hdx + hdz * hdz) <= (orbR + 18) * (orbR + 18) then
local lookAtP = Vector3.new(tPos.X, curP.Y, tPos.Z)
if (lookAtP - curP).Magnitude > 0.5 then
hrp.CFrame = CFrame.lookAt(curP, lookAtP)
end
end
else
local xOff = (isMob and not isSeaEvt) and math.clamp(tonumber(cfg.farmOffsetX) or 0, -18, 18) or 0
stepMoveTowards(hrp, Vector3.new(tPos.X + xOff, baseY + yOff, tPos.Z), cfg.tweenSpeed, dt, isMob)
end
if isMob and not isSeaEvt then
if Hub.isMobileBringMob and Hub.isMobileBringMob() then
Hub.stepMobileBringMob(hrp)
else
Hub.bringNearbyMobs(Vector3.new(tPos.X, baseY, tPos.Z))
end
elseif runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
movedByHub = true
end
end
elseif runtime.extMovePos then
stepMoveTowards(hrp, runtime.extMovePos, cfg.tweenSpeed, dt, false)
movedByHub = true
elseif cfg.autoChestAllMap and features.stepAutoChestFast and features.stepAutoChestFast(hrp, dt) then
movedByHub = true
elseif runtime.farmPatrolPos then
stepMoveTowards(hrp, runtime.farmPatrolPos, cfg.tweenSpeed, dt, false)
movedByHub = true
end
end
if not movedByHub then
runtime.farmMobBaseRef = nil
runtime.farmMobBaseY = nil
runtime.farmMobStableAt = 0
if cfg.bringMobEnabled and Hub.isMobileBringMob and Hub.isMobileBringMob() then
Hub.stepMobileBringMob(hrp)
elseif runtime.bringAnchorPos ~= nil or next(runtime.broughtMobs) ~= nil then
Hub.releaseAllBroughtMobs()
end
if not runtime.manualTrialGlide and not runtime.boatReturnActive and not state.gliding then
ensureAntiGravity(hrp, false)
setNoClip(false)
end
end
end))
local function isBoneMobName(n)
for i = 1, #boneMobs do if n:find(boneMobs[i], 1, true) then return true end end
return false
end
local function isCakeMobName(n)
for i = 1, #cakeMobs do if n:find(cakeMobs[i], 1, true) then return true end end
return false
end
local function findExactMobInList(name, list, rsList)
if list then
for i = 1, #list do
local e = list[i]
if e:IsA("Model") and e.Name:find(name, 1, true) then
local hum = e:FindFirstChildOfClass("Humanoid")
if hum and hum.Health > 0 and e:FindFirstChild("HumanoidRootPart") then return e end
end
end
end
local rList = rsList or ReplicatedStorage:GetChildren()
for i = 1, #rList do
local e = rList[i]
if e:IsA("Model") and e.Name:find(name, 1, true) then
local hum = e:FindFirstChildOfClass("Humanoid")
if hum and hum.Health > 0 and e:FindFirstChild("HumanoidRootPart") then return e end
end
end
return nil
end
local function scanBossList(list, myPos)
if not list then return nil end
local found, minDist = nil, math.huge
for i = 1, #list do
local e = list[i]
if e:IsA("Model") then
local clean = e.Name:gsub("%[.-%]", ""):match("^%s*(.-)%s*$")
local full = (clean and runtime.masterBossList[clean]) or (e.Name:find("%[Boss%]") and e.Name)
if full and (not cfg.customBossEnabled or cfg.selectedBosses[full]) then
local hum = e:FindFirstChildOfClass("Humanoid")
local eHRP = e:FindFirstChild("HumanoidRootPart")
if hum and hum.Health > 0 and eHRP then
local d = (myPos - eHRP.Position).Magnitude
if d < minDist then minDist = d; found = e end
end
end
end
end
return found
end
spawnLoop(isMobile and 0.6 or 0.4, function()
local c = getChar()
local myHRP = getHRP(c)
if not myHRP then return end
if features.renderChristmasStatuses then
features.renderChristmasStatuses()
end
if features.scanWinterGacha and features.scanWinterGacha(myHRP) then
runtime.autoEliteTarget = nil
runtime.extMoveModel = nil
runtime.extMovePos = nil
runtime.extStatusLabel = runtime.winterGachaStatus
runtime.autoBossTarget = nil
runtime.autoBoneTarget = nil
runtime.autoEctoplasmTarget = nil
runtime.autoKatakuriTarget = nil
runtime.autoRaidTarget = nil
runtime.autoDungeonTarget = nil
runtime.farmPatrolPos = nil
runtime.farmPatrolLabel = nil
runtime.chestTarget = nil
runtime.allChestTarget = nil
return
end
if features.scanPresentDrop and features.scanPresentDrop(myHRP) then
runtime.autoEliteTarget = nil
runtime.extMoveModel = nil
runtime.extMovePos = nil
runtime.extStatusLabel = runtime.presentDropStatus
runtime.autoBossTarget = nil
runtime.autoBoneTarget = nil
runtime.autoEctoplasmTarget = nil
runtime.autoKatakuriTarget = nil
runtime.autoRaidTarget = nil
runtime.autoDungeonTarget = nil
runtime.farmPatrolPos = nil
runtime.farmPatrolLabel = nil
return
end
if cfg.autoQuestEliteEnabled or cfg.autoEliteBossEnabled then
local eliteModel = Hub.findLiveEliteBoss()
runtime.liveEliteName = eliteModel and eliteModel.Name or nil
if cfg.autoQuestEliteEnabled then
if not Hub.hasEliteQuest() and (eliteModel ~= nil or os.clock() - (runtime.lastEliteQuestTry or 0) >= 8) then
Hub.tryAcceptEliteQuest(eliteModel ~= nil)
end
end
if cfg.autoEliteBossEnabled then
if eliteModel then
runtime.autoEliteTarget = eliteModel; runtime.lastEliteMissingTime = 0
else
runtime.autoEliteTarget = nil
if cfg.autoEliteHopEnabled then
if runtime.lastEliteMissingTime == 0 then runtime.lastEliteMissingTime = os.clock() end
if os.clock() - runtime.lastEliteMissingTime > 6 then
runtime.lastEliteMissingTime = 0
Hub.executeHop()
end
end
end
else
runtime.autoEliteTarget = nil; runtime.lastEliteMissingTime = 0
end
elseif runtime.autoEliteTarget ~= nil or runtime.lastEliteMissingTime ~= 0 then
runtime.autoEliteTarget = nil; runtime.lastEliteMissingTime = 0
end
do
local anyExt = cfg.autoGrabFruitEnabled or cfg.autoBlazeEmberEnabled or cfg.autoDracoFireFlowerEnabled
or cfg.autoPirateRaidEnabled or cfg.autoFactoryEnabled or cfg.autoTrialV4Enabled
or cfg.autoFarmCandyEnabled or cfg.autoDeliverGiftsEnabled or cfg.autoSummonKrampusEnabled or cfg.autoKillKrampusEnabled
or cfg.autoSeaEventEnabled or cfg.autoSharkAnchorEnabled or cfg.autoBerryEnabled
or cfg.autoDojoTrainerEnabled or cfg.autoDragonTalonV2Enabled or cfg.autoDracoUpgradeEnabled
or cfg.autoBossSwordEnabled
or cfg.autoIndraEnabled or cfg.autoSoulReaperEnabled or cfg.autoMirageGearEnabled or cfg.autoLawRaidEnabled
or cfg.autoPrehistoricEnabled or cfg.autoKitsuneEmberEnabled or cfg.autoYamaPullEnabled
or cfg.autoTushitaEnabled or cfg.autoCdkHelperEnabled or cfg.autoSoulGuitarEnabled
or cfg.autoTyrantEnabled or cfg.autoDragonHunterEnabled or cfg.autoRaceV2Enabled
or cfg.autoRaceV3QuestEnabled or cfg.autoMaterialEnabled or cfg.autoChestAllMap
if anyExt then
local extModel, extPos, extLbl = features.scanExtended(myHRP)
runtime.extMoveModel = extModel; runtime.extMovePos = extPos; runtime.extStatusLabel = extLbl
elseif runtime.extMoveModel ~= nil or runtime.extMovePos ~= nil or runtime.extStatusLabel ~= nil or runtime.seaEventTargetActive then
runtime.extMoveModel = nil; runtime.extMovePos = nil; runtime.extStatusLabel = nil; runtime.seaEventTargetActive = false
end
end
local enemiesFolder = workspace:FindFirstChild("Enemies")
local enemiesList = nil
if enemiesFolder and (cfg.autoBossEnabled or cfg.autoFarmBonesEnabled or cfg.autoKatakuriEnabled or cfg.autoRaidEnabled) then
enemiesList = enemiesFolder:GetChildren()
end
local rsChildren = (cfg.autoBossEnabled or cfg.autoKatakuriEnabled) and ReplicatedStorage:GetChildren() or nil
if cfg.autoBossEnabled then
features.refreshSpawnCache(false)
local found = scanBossList(enemiesList, myHRP.Position)
if not found then found = scanBossList(rsChildren, myHRP.Position) end
if found then
runtime.autoBossTarget = found; runtime.lastBossDeadTime = 0
else
runtime.autoBossTarget = nil
if cfg.autoBossHopEnabled then
if runtime.lastBossDeadTime == 0 then runtime.lastBossDeadTime = os.clock() end
if os.clock() - runtime.lastBossDeadTime > 5 then runtime.lastBossDeadTime = 0; Hub.executeHop() end
end
end
elseif runtime.autoBossTarget ~= nil or runtime.lastBossDeadTime ~= 0 then
runtime.autoBossTarget = nil; runtime.lastBossDeadTime = 0
end
local nextPatrolPos, nextPatrolLabel = nil, nil
if cfg.autoFarmBonesEnabled then
local found, minDist = nil, math.huge
if enemiesList then
for i = 1, #enemiesList do
local e = enemiesList[i]
if isBoneMobName(e.Name) then
local hum = e:FindFirstChildOfClass("Humanoid")
local eHRP = e:FindFirstChild("HumanoidRootPart")
if hum and hum.Health > 0 and eHRP then
local d = (myHRP.Position - eHRP.Position).Magnitude
if d < minDist then minDist = d; found = e end
end
end
end
end
if found then
features.resetPatrol("bones"); runtime.autoBoneTarget = found
else
runtime.autoBoneTarget = nil
if not nextPatrolPos then
local pPos, idx, tot = features.pickPatrolSpawnPos(myHRP, boneMobs, "bones", {
Vector3.new(-8763, 142, 6035), Vector3.new(-10120, 145, 5950),
Vector3.new(-9500, 172, 6120), Vector3.new(-9580, 12, 6240),
})
nextPatrolPos = pPos
nextPatrolLabel = string.format("Auto Farm Bones | Bay kich spawn quai (%d/%d)...", idx, tot)
end
end
else
runtime.autoBoneTarget = nil
end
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
if cfg.autoKatakuriEnabled then
local map = workspace:FindFirstChild("Map")
local mirror = map and map:FindFirstChild("MirrorDimension")
local found = findExactMobInList("Cake Prince", enemiesList, rsChildren) or findExactMobInList("Dough King", enemiesList, rsChildren)
if not found and mirror then
local mPart = resolvePart(mirror)
runtime.autoKatakuriTarget = nil
if mPart and not nextPatrolPos then
nextPatrolPos = mPart.Position + Vector3.new(0, 20, 0)
nextPatrolLabel = "Auto Katakuri | Bay vao Mirror Dimension..."
end
elseif found then
features.resetPatrol("katakuri"); runtime.autoKatakuriTarget = found
else
local minDist = math.huge
if enemiesList then
for i = 1, #enemiesList do
local e = enemiesList[i]
if isCakeMobName(e.Name) then
local hum = e:FindFirstChildOfClass("Humanoid")
local eHRP = e:FindFirstChild("HumanoidRootPart")
if hum and hum.Health > 0 and eHRP then
local d = (myHRP.Position - eHRP.Position).Magnitude
if d < minDist then minDist = d; found = e end
end
end
end
end
if found then
features.resetPatrol("katakuri"); runtime.autoKatakuriTarget = found
else
runtime.autoKatakuriTarget = nil
if not nextPatrolPos then
local pPos, idx, tot = features.pickPatrolSpawnPos(myHRP, cakeMobs, "katakuri", {
Vector3.new(-2343, 37, -12127), Vector3.new(-1531, 35, -12256),
Vector3.new(-1829, 35, -12984), Vector3.new(-2252, 51, -12850),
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
if cfg.autoRaidEnabled then
local raidMap = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("RaidMap")
local mainGui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Main")
local topHud = mainGui and mainGui:FindFirstChild("TopHUDList")
local raidTimer = (topHud and topHud:FindFirstChild("RaidTimer")) or (mainGui and mainGui:FindFirstChild("Timer"))
local timerActive = (raidTimer ~= nil and raidTimer.Visible == true)
local raidSeconds = nil
if timerActive and raidTimer:IsA("TextLabel") then
local m, s = tostring(raidTimer.Text):match("(%d+):(%d+)")
if m and s then raidSeconds = tonumber(m) * 60 + tonumber(s) end
end
local allIslands, nearestAnyDist, nearestAnyInfo = {}, math.huge, nil
if raidMap then
for _, ch in ipairs(raidMap:GetChildren()) do
local idx = tonumber(ch.Name:match("^RaidIsland(%d+)$"))
if idx and idx >= 1 and idx <= 5 then
local part = resolvePart(ch)
if part then
local d = (myHRP.Position - part.Position).Magnitude
local info = { idx = idx, part = part, dist = d, pos = part.Position }
table.insert(allIslands, info)
if d < nearestAnyDist then nearestAnyDist = d; nearestAnyInfo = info end
end
end
end
end
local inRaid = (#allIslands > 0) and (nearestAnyDist <= 2600) and (raidTimer == nil or timerActive)
if not inRaid then
runtime.autoRaidTarget = nil; runtime.raidIslandEmptySince = 0; runtime.raidFoughtOnIsland = false
runtime.lastRaidSeconds = 0; runtime.raidLaneX = nil; table.clear(runtime.clearedRaidIslands)
else
if not runtime.raidLaneX and nearestAnyInfo then
runtime.raidLaneX = nearestAnyInfo.pos.X
elseif nearestAnyInfo and nearestAnyInfo.dist < 350 and math.abs(nearestAnyInfo.pos.X - runtime.raidLaneX) <= 950 then
runtime.raidLaneX = nearestAnyInfo.pos.X
end
local islands, island1Dist = {}, math.huge
for _, info in ipairs(allIslands) do
if (not runtime.raidLaneX or math.abs(info.pos.X - runtime.raidLaneX) <= 950) and info.dist <= 2600 then
table.insert(islands, info)
if info.idx == 1 and info.dist < island1Dist then island1Dist = info.dist end
end
end
if (raidSeconds and runtime.lastRaidSeconds > 0 and raidSeconds > runtime.lastRaidSeconds + 25)
or (island1Dist < 400 and runtime.clearedRaidIslands[5]) then
table.clear(runtime.clearedRaidIslands); runtime.raidIslandEmptySince = 0; runtime.raidFoughtOnIsland = false
if nearestAnyInfo then runtime.raidLaneX = nearestAnyInfo.pos.X end
end
if raidSeconds then runtime.lastRaidSeconds = raidSeconds end
local found, minDist = nil, math.huge
if enemiesList then
for i = 1, #enemiesList do
local e = enemiesList[i]
local lower = e.Name:lower()
if not (lower:find("shadow") or lower:find("blank")) then
local hum = e:FindFirstChildOfClass("Humanoid")
local eHRP = e:FindFirstChild("HumanoidRootPart")
if hum and hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead and eHRP then
local d = (myHRP.Position - eHRP.Position).Magnitude
local sameLane = (not runtime.raidLaneX) or (math.abs(eHRP.Position.X - runtime.raidLaneX) <= 950)
if sameLane and d <= 1200 and d < minDist then minDist = d; found = e end
end
end
end
end
if found then
runtime.raidIslandEmptySince = 0; runtime.raidFoughtOnIsland = true
else
local nearestUncleared, nearestUnclearedDist = nil, math.huge
for _, info in ipairs(islands) do
if not runtime.clearedRaidIslands[info.idx] and info.dist < nearestUnclearedDist then
nearestUnclearedDist = info.dist; nearestUncleared = info
end
end
if nearestUncleared then
if nearestUncleared.dist < 300 then
local waitNeeded = runtime.raidFoughtOnIsland and 0.45 or 1.2
if runtime.raidIslandEmptySince == 0 then
runtime.raidIslandEmptySince = os.clock()
elseif os.clock() - runtime.raidIslandEmptySince >= waitNeeded then
for i = 1, nearestUncleared.idx do runtime.clearedRaidIslands[i] = true end
runtime.raidIslandEmptySince = 0; runtime.raidFoughtOnIsland = false
nearestUncleared, nearestUnclearedDist = nil, math.huge
for _, info in ipairs(islands) do
if not runtime.clearedRaidIslands[info.idx] and info.dist < nearestUnclearedDist then
nearestUnclearedDist = info.dist; nearestUncleared = info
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
runtime.autoRaidTarget = nil; runtime.raidIslandEmptySince = 0; runtime.raidFoughtOnIsland = false
runtime.lastRaidSeconds = 0; runtime.raidLaneX = nil; table.clear(runtime.clearedRaidIslands)
end
local activeTarget = runtime.autoEliteTarget or runtime.extMoveModel or runtime.autoBossTarget or runtime.autoBoneTarget or runtime.autoEctoplasmTarget or runtime.autoKatakuriTarget or runtime.autoRaidTarget or runtime.autoDungeonTarget
local masteryHandledEquip = false
if cfg.smartMasteryEnabled then
local mTarget, mPart, mHum = nil, nil, nil
if activeTarget and activeTarget.Parent and activeTarget:IsA("Model") then
local h = activeTarget:FindFirstChildOfClass("Humanoid")
local p = resolvePart(activeTarget)
if h and h.Health > 0 and h.MaxHealth > 0 and p and (myHRP.Position - p.Position).Magnitude < 160 then
mTarget, mPart, mHum = activeTarget, p, h
end
end
if not mTarget then
local nearMobs = Hub.getAuraTargets(130, true, false)
if #nearMobs > 0 and nearMobs[1].model then
local h = nearMobs[1].model:FindFirstChildOfClass("Humanoid")
if h and h.Health > 0 and h.MaxHealth > 0 then mTarget, mPart, mHum = nearMobs[1].model, nearMobs[1].part, h end
end
end
if mTarget and mPart and mHum then
masteryHandledEquip = true
local hpPct = (mHum.Health / mHum.MaxHealth) * 100
if hpPct <= (cfg.masteryHpThreshold or 25) then
runtime.masteryFinishActive = true
Hub.equipToolByType(cfg.masteryFinishWeapon)
if os.clock() - runtime.lastMasterySkillCast >= cfg.autoSkillDelay then
local hasAnySkill = false
for _, enabled in pairs(cfg.masterySkillKeys) do if enabled then hasAnySkill = true; break end end
if hasAnySkill then
Hub.ensureSilentAimHook()
local vel = mPart.AssemblyLinearVelocity
_G.J4F_SKILL_FARM_SILENT.active = true
_G.J4F_SKILL_FARM_SILENT.pos = mPart.Position + Vector3.new(vel.X, math.clamp(vel.Y, -40, 40), vel.Z) * 0.08
_G.J4F_SKILL_FARM_SILENT.part = mPart
runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
local myTok = runtime.skillSilentToken
task.delay(0.25, function()
if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
_G.J4F_SKILL_FARM_SILENT.active = false; _G.J4F_SKILL_FARM_SILENT.pos = nil; _G.J4F_SKILL_FARM_SILENT.part = nil
end
end)
runtime.lastMasterySkillCast = os.clock()
for keyName, keyEnum in pairs(keyNameMap) do
if cfg.masterySkillKeys[keyName] then Hub.castSkillNative(keyEnum, 0.06) end
end
end
end
else
runtime.masteryFinishActive = false
Hub.equipToolByType(cfg.masteryDrainWeapon)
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
Hub.equipToolByType(cfg.autoEquipType)
end
end
elseif cfg.autoEquipEnabled then
local nearby = Hub.getAuraTargets(120, cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #nearby > 0 then Hub.equipToolByType(cfg.autoEquipType) end
end
end
if cfg.autoSkillEnabled and not (cfg.smartMasteryEnabled and runtime.masteryFinishActive) and (os.clock() - runtime.lastSkillCast >= cfg.autoSkillDelay) then
local nearby = Hub.getAuraTargets(120, cfg.auraTargetMobs, cfg.auraTargetPlayers)
if #nearby > 0 then
local tgt = nearby[1]
local tPart = tgt and tgt.part
if tPart and tPart.Parent then
Hub.ensureSilentAimHook()
local vel = tPart.AssemblyLinearVelocity
_G.J4F_SKILL_FARM_SILENT.active = true
_G.J4F_SKILL_FARM_SILENT.pos = tPart.Position + Vector3.new(vel.X, math.clamp(vel.Y, -40, 40), vel.Z) * 0.08
_G.J4F_SKILL_FARM_SILENT.part = tPart
runtime.skillSilentToken = (runtime.skillSilentToken or 0) + 1
local myTok = runtime.skillSilentToken
task.delay(0.25, function()
if runtime.skillSilentToken == myTok and _G.J4F_SKILL_FARM_SILENT then
_G.J4F_SKILL_FARM_SILENT.active = false; _G.J4F_SKILL_FARM_SILENT.pos = nil; _G.J4F_SKILL_FARM_SILENT.part = nil
end
end)
end
runtime.lastSkillCast = os.clock()
for keyName, keyEnum in pairs(keyNameMap) do
if cfg.autoSkillKeys[keyName] then Hub.castSkillNative(keyEnum, 0.06) end
end
end
end
if cfg.espEnabled or next(state.espBillboards) ~= nil then Hub.updatePlayerESP() end
uiRefs.updateFarmStatus()
end)
local function spawnCommAction(key, fn)
local busyMap = runtime.commBusy
if not busyMap then busyMap = {}; runtime.commBusy = busyMap end
if busyMap[key] then return end
busyMap[key] = true
task.spawn(function()
pcall(fn)
busyMap[key] = false
end)
end
spawnLoop(0.5, function()
local c = getChar()
local hrp = getHRP(c)
if hrp then
runtime.safeHeight = (hrp:FindFirstChild("Buddha") or hrp:FindFirstChild("Buddha2")) and 45 or cfg.farmHeight
end
if cfg.autoBusoEnabled and c and not c:FindFirstChild("HasBuso") then
local now = os.clock()
if (now - (runtime.lastBusoTry or 0)) >= 2.5 then
runtime.lastBusoTry = now
spawnCommAction("buso", function()
local commF = getCommF()
if commF then commF:InvokeServer("Buso") end
end)
end
end
if cfg.autoObservationEnabled and c then Hub.tryActivateObservation(c) end
if cfg.autoActiveV4Enabled and c then Hub.tryActivateRaceV4(c) end
for tt, en in pairs(cfg.hitboxEnabled) do
if en then Hub.expandHitbox(tt) end
end
Hub.updateBoatSpeeds()
if cfg.autoBuyBaitEnabled and features.stepAutoBuyBait then features.stepAutoBuyBait() end
if cfg.autoFishingEnabled then features.stepFishingPoll() end
local needIslands = cfg.autoChestMirage or cfg.autoMirageGearEnabled or cfg.mirageGearEspEnabled or cfg.islandTweenEnabled["Mirage Island"] or cfg.islandEspList["Mirage Island"]
local needKitsune = cfg.autoKitsuneEmberEnabled or cfg.islandTweenEnabled["Kitsune Island"] or cfg.islandEspList["Kitsune Island"]
local needPre = cfg.autoPrehistoricEnabled or cfg.islandTweenEnabled["Prehistoric Island"] or cfg.islandEspList["Prehistoric Island"]
if needIslands then runtime.mirage = Hub.findIsland("Mirage Island") end
if needKitsune then runtime.kitsune = Hub.findIsland("Kitsune Island") end
if needPre then runtime.prehistoric = Hub.findIsland("Prehistoric Island") end
if cfg.islandEspList["Mirage Island"] or cfg.islandEspList["Kitsune Island"] or cfg.islandEspList["Prehistoric Island"] or next(state.islandEspBillboards) ~= nil then
Hub.updateIslandESP()
end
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
if d < bestDist then bestDist = d; bestChest = p end
end
end
end
end
if bestChest ~= runtime.chestTarget then
runtime.chestTarget = bestChest
runtime.chestTargetSince = bestChest and os.clock() or 0
end
if #chestFolder:GetChildren() == 0 then table.clear(runtime.touchedChests) end
end
else
runtime.chestTarget = nil; runtime.chestTargetSince = 0
end
end)
local last2s, last10s = 0, 0
spawnLoop(1.0, function()
if Fluent and Fluent.Unloaded and state.alive then
if cleanupSelf then pcall(cleanupSelf) end
return
end
local now = os.clock()
if runtime.pvpDropdownDirty and not (Window and Window.Minimized) and uiRefs.activeTabIndex == 3 and uiRefs.refreshPvpDropdowns then
runtime.pvpDropdownDirty = false
pcall(uiRefs.refreshPvpDropdowns)
end
if not (Window and Window.Minimized) then
local tabIdx = uiRefs.activeTabIndex
if tabIdx == 1 then uiRefs.updateStatusTab(false)
elseif tabIdx == 5 then
if features.updateCandyStatus then features.updateCandyStatus() end
if features.updateChristmasStatuses then features.updateChristmasStatuses(false) end
elseif tabIdx == 10 then uiRefs.updateServerStatus()
elseif tabIdx == 6 and uiRefs.moonStatusPara then
local _, moonStr, _, mInfo = features.getMoonInfo()
local mDesc = (mInfo and mInfo.fullDesc) or moonStr
if mDesc ~= runtime.lastMoonStatusText then
runtime.lastMoonStatusText = mDesc
pcall(function() uiRefs.moonStatusPara:SetDesc(mDesc) end)
end
end
end
if cfg.autoStatEnabled and features.stepAutoStat then spawnCommAction("stat", features.stepAutoStat) end
if cfg.autoOpenFishChest and features.stepAutoOpenFishChest then features.stepAutoOpenFishChest() end
if cfg.autoSetSpawnEnabled and (now - (runtime.lastSetSpawnAt or 0) >= 15) then
runtime.lastSetSpawnAt = now
task.spawn(function()
local c = getCommF()
if c then pcall(function() c:InvokeServer("SetSpawnPoint") end) end
end)
end
if cfg.removeKenEffectEnabled and uiRefs.setRemoveKenEffect then uiRefs.setRemoveKenEffect(true) end
if cfg.fruitEspEnabled or next(state.fruitEspBillboards) ~= nil then Hub.updateFruitESP() end
if cfg.berryEspEnabled or next(state.berryEspBillboards) ~= nil then Hub.updateBerryESP() end
if cfg.flowerEspEnabled or next(state.flowerEspBillboards) ~= nil then features.updateFlowerESP() end
if cfg.mirageGearEspEnabled or next(state.gearEspBillboards) ~= nil then features.updateMirageGearESP() end
if cfg.candyGiftEspEnabled or next(state.candyEspBillboards) ~= nil then features.updateCandyBoxESP() end
if cfg.autoSpawnKatakuri and (now - (runtime.lastKataSpawnTry or 0) >= 3) then
runtime.lastKataSpawnTry = now
spawnCommAction("kataSpawn", function()
local commF = getCommF()
if commF then
commF:InvokeServer("CakePrinceSpawner", true)
task.wait(0.1)
commF:InvokeServer("CakePrinceSpawner")
end
end)
end
if cfg.autoRaceV3Enabled then
local commE = getCommE()
if commE then pcall(commE.FireServer, commE, "ActivateAbility") end
end
if cfg.autoStoreFruitEnabled then spawnCommAction("storeFruit", Hub.storeAllFruits) end
if cfg.autoPresentStoreEnabled and features.storeAllHolidayGifts then
spawnCommAction("storeGift", function() features.storeAllHolidayGifts(false) end)
end
if cfg.autoUpgradeRaceEnabled and (now - (runtime.lastRaceUpgradeTry or 0) >= 3) then
runtime.lastRaceUpgradeTry = now
spawnCommAction("upgradeRace", function()
local commF = getCommF()
if commF then commF:InvokeServer("UpgradeRace", "Buy") end
end)
end
if cfg.autoTradeBonesEnabled and now - last2s >= 2 then
last2s = now
spawnCommAction("tradeBones", function()
local commF = getCommF()
if commF then commF:InvokeServer("Bones", "Buy", 1, 1) end
end)
end
if cfg.autoRandomFruitEnabled and now - last10s >= 10 then
last10s = now
spawnCommAction("randomFruit", function()
local commF = getCommF()
if commF then commF:InvokeServer("Cousin", "Buy", "DLCBoxData") end
end)
end
if cfg.autoQuestEliteEnabled or cfg.autoEliteBossEnabled then
Hub.refreshEliteProgress(false); Hub.updateEliteStatus()
end
if cfg.autoCraftEnabled and (now - (runtime.lastCraftAutoTry or 0) >= 8) then
runtime.lastCraftAutoTry = now
task.spawn(function()
if features.checkCraftRecipe(cfg.selectedCraftRecipe) then
features.craftRecipeKey(cfg.selectedCraftRecipe, cfg.craftQuantity, false)
end
end)
end
if cfg.autoChainGodhumanEnabled then features.stepFightingStyleChain() end
if cfg.autoBuyLegendSwordEnabled and (now - (runtime.lastSwordDealerTry or 0) >= 8) then
runtime.lastSwordDealerTry = now; features.checkLegendarySwordDealer(true)
end
if cfg.autoBuyHakiColorEnabled and (now - (runtime.lastHakiDealerTry or 0) >= 8) then
runtime.lastHakiDealerTry = now; features.checkHakiColorDealer(true)
end
if cfg.webhookEnabled and tostring(cfg.webhookUrl or "") ~= "" then features.pollWebhookEvents() end
if cfg.pvpAutoEnablePvp and now - runtime.pvpLastEnableTry >= 3 then
local attrDis = (player:GetAttribute("PvpDisabled") == true)
local main = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Main")
local bottom = main and main:FindFirstChild("BottomHUDList")
local pvpDis = (bottom and bottom:FindFirstChild("PvpDisabled")) or (main and main:FindFirstChild("PvpDisabled"))
local guiDis = (pvpDis ~= nil and pvpDis:IsA("GuiObject") and pvpDis.Visible == true)
if attrDis or guiDis then
runtime.pvpLastEnableTry = now
spawnCommAction("enablePvp", function()
local commF = getCommF()
if commF then commF:InvokeServer("EnablePvp") end
end)
end
end
Hub.clearHopCacheIfIdle()
if (now - (runtime.lastCachePruneAt or 0)) >= 60 then
runtime.lastCachePruneAt = now
if Hub.pruneRuntimeCaches then Hub.pruneRuntimeCaches() end
end
end)
trackConn(RunService.RenderStepped:Connect(function()
if not state.alive then return end
if not cfg.pvpAimEnabled and not cfg.pvpSpectateEnabled and not runtime.pvpEvading and not cfg.pvpShowFov then
if not runtime.pvpIdleCleaned then
runtime.pvpCachedTarget = nil; runtime.pvpCachedHRP = nil; runtime.pvpCachedHum = nil
runtime.pvpLastTargetScan = 0; runtime.pvpLockedPlayer = nil
if runtime.pvpFovCircle then runtime.pvpFovCircle:SetVisible(false) end
if _G.J4F_SILENT_STATE then
_G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil; _G.J4F_SILENT_STATE.part = nil
end
if _G.J4F_PVP_GUN_LOCK then
_G.J4F_PVP_GUN_LOCK.active = false; _G.J4F_PVP_GUN_LOCK.style2 = false
_G.J4F_PVP_GUN_LOCK.part = nil; _G.J4F_PVP_GUN_LOCK.rig = nil; _G.J4F_PVP_GUN_LOCK.pos = nil
end
local cam, myHum = workspace.CurrentCamera, getHum()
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
local cam = workspace.CurrentCamera
local refX, refY = nil, nil
if needTarget or cfg.pvpShowFov then
if Hub.getFovCenterXY then
refX, refY = Hub.getFovCenterXY(cam)
else
local loc = UserInputService:GetMouseLocation()
refX, refY = loc.X, loc.Y
end
end
local tPlayer, tHRP, tHum = nil, nil, nil
if needTarget then
local nowRs = os.clock()
local cachedT = runtime.pvpCachedTarget
local cachedHRP = runtime.pvpCachedHRP
local cachedHum = runtime.pvpCachedHum
local cachedValid = cachedT ~= nil and cachedHRP ~= nil and cachedHRP.Parent ~= nil and cachedHum ~= nil and cachedHum.Parent ~= nil and cachedHum.Health > 0
if not cachedValid or (nowRs - (runtime.pvpLastTargetScan or 0)) >= 0.055 then
tPlayer, tHRP, tHum = Hub.findPvpTarget(cam, refX, refY)
runtime.pvpCachedTarget, runtime.pvpCachedHRP, runtime.pvpCachedHum = tPlayer, tHRP, tHum
runtime.pvpLastTargetScan = nowRs
else
tPlayer, tHRP, tHum = cachedT, cachedHRP, cachedHum
end
else
runtime.pvpCachedTarget = nil; runtime.pvpCachedHRP = nil; runtime.pvpCachedHum = nil; runtime.pvpLastTargetScan = 0
end
runtime.pvpLockedPlayer = tPlayer
local fov = runtime.pvpFovCircle
if cfg.pvpShowFov then
fov = Hub.ensureFovCircle()
if fov then
local ringColor = (cfg.pvpAimEnabled and tPlayer) and Hub.ESP_COLORS.fovLocked or Hub.ESP_COLORS.fovIdle
if fov.UpdateXY then
fov:UpdateXY(refX, refY, cfg.pvpFovRadius or 220, ringColor, true)
else
fov:Update(Vector2.new(refX, refY), cfg.pvpFovRadius or 220, ringColor, true)
end
end
elseif fov then
fov:SetVisible(false)
end
if cfg.pvpAimEnabled and tPlayer and tHRP then
local predPos = Hub.getPredictedAimPos(tHRP)
local isStyle2 = (runtime.pvpGunStyle2 == true)
local gl = _G.J4F_PVP_GUN_LOCK
if gl then
gl.active = true
gl.style2 = isStyle2
gl.part = tHRP
gl.rig = tHRP.Parent
gl.pos = predPos
end
if isStyle2 and Hub.ensureGunTargetHook then
Hub.ensureGunTargetHook()
end
if cfg.pvpAimMode == "Silent Aim" then
Hub.ensureSilentAimHook()
_G.J4F_SILENT_STATE.active = true; _G.J4F_SILENT_STATE.pos = predPos; _G.J4F_SILENT_STATE.part = tHRP
else
_G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil; _G.J4F_SILENT_STATE.part = nil
if cam and not cfg.pvpSpectateEnabled then
local goalCF = CFrame.lookAt(cam.CFrame.Position, predPos)
cam.CFrame = cam.CFrame:Lerp(goalCF, math.clamp(cfg.pvpCamSmooth or 0.35, 0.05, 1))
end
end
else
_G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil; _G.J4F_SILENT_STATE.part = nil
if _G.J4F_PVP_GUN_LOCK then
_G.J4F_PVP_GUN_LOCK.active = false; _G.J4F_PVP_GUN_LOCK.style2 = false
_G.J4F_PVP_GUN_LOCK.part = nil; _G.J4F_PVP_GUN_LOCK.rig = nil; _G.J4F_PVP_GUN_LOCK.pos = nil
end
end
if cfg.pvpSpectateEnabled and tHum and tHum.Parent then
if cam and cam.CameraSubject ~= tHum then pcall(function() cam.CameraSubject = tHum end) end
elseif not cfg.pvpSpectateEnabled then
local myHum = getHum()
if cam and myHum and cam.CameraSubject ~= myHum and cam.CameraSubject and cam.CameraSubject:IsA("Humanoid") then
pcall(function() cam.CameraSubject = myHum end)
end
end
if uiRefs.pvpStatusPara and not (Window and Window.Minimized) and uiRefs.activeTabIndex == 3 then
local now = os.clock()
if now - (runtime.pvpLastStatusUiAt or 0) >= 0.15 then
runtime.pvpLastStatusUiAt = now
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
pcall(function() uiRefs.pvpStatusPara:SetDesc(statusStr) end)
end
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
runtime.pvpCachedTarget = nil; runtime.pvpCachedHRP = nil; runtime.pvpCachedHum = nil
runtime.pvpLastTargetScan = 0
clearPvpTweenCache()
if features.resetPresentDropState then features.resetPresentDropState() end
if _G.J4F_SILENT_STATE then _G.J4F_SILENT_STATE.active = false; _G.J4F_SILENT_STATE.pos = nil; _G.J4F_SILENT_STATE.part = nil end
if _G.J4F_PVP_GUN_LOCK then
_G.J4F_PVP_GUN_LOCK.active = false; _G.J4F_PVP_GUN_LOCK.style2 = false
_G.J4F_PVP_GUN_LOCK.part = nil; _G.J4F_PVP_GUN_LOCK.rig = nil; _G.J4F_PVP_GUN_LOCK.pos = nil
end
if runtime.gunGatlingStop then pcall(runtime.gunGatlingStop) end
if _G.J4F_GUN_FARM_SILENT then
_G.J4F_GUN_FARM_SILENT.active = false; _G.J4F_GUN_FARM_SILENT.style2 = false
_G.J4F_GUN_FARM_SILENT.part = nil; _G.J4F_GUN_FARM_SILENT.rig = nil; _G.J4F_GUN_FARM_SILENT.pos = nil
end
if _G.J4F_SKILL_FARM_SILENT then _G.J4F_SKILL_FARM_SILENT.active = false; _G.J4F_SKILL_FARM_SILENT.pos = nil; _G.J4F_SKILL_FARM_SILENT.part = nil end
Hub.unhookSilentAim()
if runtime.pvpFovCircle then pcall(function() runtime.pvpFovCircle:Remove() end); runtime.pvpFovCircle = nil end
Hub.restoreSpectateCamera()
clearCharConns()
if runtime.auraConnection then pcall(function() runtime.auraConnection:Disconnect() end); runtime.auraConnection = nil end
if runtime.auraRenderConnection then pcall(function() runtime.auraRenderConnection:Disconnect() end); runtime.auraRenderConnection = nil end
if runtime.auraSteppedConnection then pcall(function() runtime.auraSteppedConnection:Disconnect() end); runtime.auraSteppedConnection = nil end
if runtime.clickFastConn then pcall(function() runtime.clickFastConn:Disconnect() end); runtime.clickFastConn = nil end
if runtime.zeroSwapDelayConn then pcall(function() runtime.zeroSwapDelayConn:Disconnect() end); runtime.zeroSwapDelayConn = nil end
if runtime.fruitConnection then pcall(function() runtime.fruitConnection:Disconnect() end); runtime.fruitConnection = nil end
runtime.fruitClusterAnchor = nil
runtime.farmMobBaseRef = nil
runtime.farmMobBaseY = nil
runtime.farmMobStableAt = 0
if runtime.gunShootConnection then pcall(function() runtime.gunShootConnection:Disconnect() end); runtime.gunShootConnection = nil end
if runtime.masteryConnection then pcall(function() runtime.masteryConnection:Disconnect() end); runtime.masteryConnection = nil end
if runtime.blazeEmberConn then pcall(function() runtime.blazeEmberConn:Disconnect() end); runtime.blazeEmberConn = nil end
if runtime.fireFlowerWsConn then pcall(function() runtime.fireFlowerWsConn:Disconnect() end); runtime.fireFlowerWsConn = nil end
if runtime.fireFlowerFxConn then pcall(function() runtime.fireFlowerFxConn:Disconnect() end); runtime.fireFlowerFxConn = nil end
if runtime.fishingConn then pcall(function() runtime.fishingConn:Disconnect() end); runtime.fishingConn = nil end
if runtime.buyBoatPinConn then pcall(function() runtime.buyBoatPinConn:Disconnect() end); runtime.buyBoatPinConn = nil end
if runtime.fishingRemoteConn then pcall(function() runtime.fishingRemoteConn:Disconnect() end); runtime.fishingRemoteConn = nil end
if runtime.kitsuneDescConn then pcall(function() runtime.kitsuneDescConn:Disconnect() end); runtime.kitsuneDescConn = nil end
if runtime.prehistoricDescConn then pcall(function() runtime.prehistoricDescConn:Disconnect() end); runtime.prehistoricDescConn = nil end
if runtime.mirageDescConn then pcall(function() runtime.mirageDescConn:Disconnect() end); runtime.mirageDescConn = nil end
runtime.fishBuyBaitActive = false
runtime.fishBuyBaitPos = nil
runtime.fishLockReturning = false
runtime.fishLastRod = nil
if Hub.cleanupCombatHooks then Hub.cleanupCombatHooks() end
if Hub.pruneCombatPools then Hub.pruneCombatPools() end
if _G.J4F_RS_MOUSE_REAL then _G.J4F_RS_MOUSE_REAL.target = nil end
if Hub.syncFishingNoDialogueTag then Hub.syncFishingNoDialogueTag(false) end
if state.rejoinConn then pcall(function() state.rejoinConn:Disconnect() end); state.rejoinConn = nil end
if state.rejoinErrConn then pcall(function() state.rejoinErrConn:Disconnect() end); state.rejoinErrConn = nil end
runtime.autoRejoinBusy = false
if state.adminHopConn then pcall(function() state.adminHopConn:Disconnect() end); state.adminHopConn = nil end
if uiRefs.stopSliderDrag then uiRefs.stopSliderDrag() end
if uiRefs.stopKeybindCapture then uiRefs.stopKeybindCapture() end
if uiRefs.closeDropdownPopup then uiRefs.closeDropdownPopup() end
Hub.syncNoClipConns(false)
for _, conn in ipairs(state.connections) do pcall(function() conn:Disconnect() end) end
table.clear(state.connections)
if Hub.stopActiveTween then Hub.stopActiveTween() end
uiRefs.setFpsBoost(false)
if uiRefs.setRemoveFog then uiRefs.setRemoveFog(false) end
if uiRefs.setInfiniteZoom then uiRefs.setInfiniteZoom(false) end
if uiRefs.setDisableDamageCounter then uiRefs.setDisableDamageCounter(false) end
if uiRefs.setRemoveKenEffect then uiRefs.setRemoveKenEffect(false) end
if uiRefs.setAfkRenderMode then uiRefs.setAfkRenderMode("Tat (Binh Thuong)") end
ensureAntiGravity(getHRP(), false)
setNoClip(false)
Hub.releaseAllBroughtMobs()
if runtime.bringMobRingAdorn then pcall(function() runtime.bringMobRingAdorn:Destroy() end); runtime.bringMobRingAdorn = nil end
if Hub.releaseServerBoatTurboAssist then Hub.releaseServerBoatTurboAssist() end
runtime.oceanGlideActive = false
Hub.releaseBoat()
Hub.releaseSimRadius()
for _, tt in ipairs({ "self", "others", "mob" }) do Hub.disableHitbox(tt) end
Hub.clearBillboardMap(state.espBillboards)
Hub.clearBillboardMap(state.islandEspBillboards)
Hub.clearBillboardMap(state.fruitEspBillboards)
Hub.clearBillboardMap(state.flowerEspBillboards)
Hub.clearBillboardMap(state.gearEspBillboards)
Hub.clearBillboardMap(state.candyEspBillboards)
Hub.clearBerryESP()
if state.lastFoamState ~= nil then
pcall(function()
local fp = Hub.getFoamPart and Hub.getFoamPart()
if fp then fp.CanCollide = false end
end)
end
local c = getChar()
if c then
pcall(function()
c:SetAttribute("AttackSpeedMultiplier", 1)
c:SetAttribute("MeleeTAPCooldown", 0)
c:SetAttribute("SwordTAPCooldown", 0)
c:SetAttribute("FruitTAPCooldown", 0)
c:SetAttribute("GunTAPCooldown", 0)
if state.unbreakableModified then c:SetAttribute("UnbreakableAll", nil); state.unbreakableModified = false end
if state.quickReloadModified then c:SetAttribute("RelicQuickReload", nil); state.quickReloadModified = false end
c:SetAttribute("SkyjumpBoost", nil)
if state.dashModified then c:SetAttribute("DashLength", nil); state.dashModified = false end
local h = getHum(c)
if h then h.JumpHeight = 7.2; h.UseJumpPower = true end
end)
end
if Hub.toggleBtnGui then pcall(function() Hub.toggleBtnGui:Destroy() end); Hub.toggleBtnGui = nil end
if Hub.notifyGui then pcall(function() Hub.notifyGui:Destroy() end); Hub.notifyGui = nil end
if Fluent and not Fluent.Unloaded then pcall(function() Fluent:Destroy() end) end
if Hub.fluentGui then pcall(function() Hub.fluentGui:Destroy() end); Hub.fluentGui = nil end
if Hub.fluentNotifGui then pcall(function() Hub.fluentNotifGui:Destroy() end); Hub.fluentNotifGui = nil end
if _G.J4F_WINDOW == Window then _G.J4F_WINDOW = nil end
if _G.J4F_BF_CLEANUP_V2 == cleanupSelf then _G.J4F_BF_CLEANUP_V2 = nil end
_G.J4F_DIAG = nil
end
_G.J4F_BF_CLEANUP_V2 = cleanupSelf
if _G.J4F_DEBUG == true then
_G.J4F_DIAG = { cfg = cfg, runtime = runtime, state = state, Hub = Hub, uiRefs = uiRefs, features = features }
else
_G.J4F_DIAG = nil
end
if uiRefs.applyLoadedConfigEffects then uiRefs.applyLoadedConfigEffects() end
if features.autoSelectTeamIfNeeded then features.autoSelectTeamIfNeeded() end
uiRefs.updateStatusTab(true)
notify("J4F Blox Fruits", string.format("San sang trong %.2fs! (Lazy 11 Tab + Zero-GC + 0 CanvasGroup)", os.clock() - loadStartedAt), nil, 3.5)
end

--[[
    manex Beta 0.42 (complete)
    Fixed: the menu always appears now. Every module is guarded, so one broken
           module cannot stop the menu. Failures are listed in
           Protection > Diagnostics. A red error box shows if the menu fails.
    Includes: Bhop, Hitbox (Weapon / Enemies sphere + Touch Assist),
              Hit Sound (damage-confirmed), ESP, Auto Dodge (Slide), Auto Attack,
              Item Spam, Stealth, Hat, Star Trail, FOV circle, Auto Aim, Orbit
    NOTE: code up to the Auto Aim bind was your original 0.40 upload.
          Everything after it is a reconstruction (the upload was cut off).
    All effects are client-side, only you see them.
]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local CoreGui          = game:GetService("CoreGui")
local Workspace        = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local StarterGui       = game:GetService("StarterGui")
local VirtualUser      = game:GetService("VirtualUser")
local Lighting         = game:GetService("Lighting")
local SoundService     = game:GetService("SoundService")
local Debris           = game:GetService("Debris")
local StatsService     = game:GetService("Stats")
local ContentProvider  = game:GetService("ContentProvider")

local LocalPlayer = Players.LocalPlayer

print("[manex] Loading UI 0.42...")

-- remove previous instances
do
    local names = {
        "manex_premium_030", "manex_premium_036", "manex_premium_037", "manex_premium_038",
        "manex_premium_039", "manex_premium_040", "manex_premium_041", "manex_premium_042",
        "manex_esp", "manex_tracers", "manex_fx", "manex_stats", "manex_fov",
        "manex_hats", "manex_particles", "manex_error",
    }
    local function sweep(container)
        if not container then return end
        for _, n in ipairs(names) do
            local old = container:FindFirstChild(n)
            if old then pcall(function() old:Destroy() end) end
        end
    end
    pcall(function() sweep(CoreGui) end)
    pcall(function() sweep(LocalPlayer:FindFirstChildOfClass("PlayerGui")) end)
    pcall(function() sweep(Workspace) end)
    pcall(function() RunService:UnbindFromRenderStep("manex_aim") end)
end

local Theme = {
    Bg = Color3.fromRGB(14, 14, 18),
    Panel = Color3.fromRGB(22, 22, 30),
    Item = Color3.fromRGB(34, 34, 46),
    Accent = Color3.fromRGB(130, 80, 255),
    Text = Color3.fromRGB(245, 245, 250),
    TextDim = Color3.fromRGB(140, 140, 160),
    ToggleOn = Color3.fromRGB(130, 80, 255),
    ToggleOff = Color3.fromRGB(45, 45, 55),
}

local PALETTE = {
    Purple = Color3.fromRGB(150, 100, 255),
    Red    = Color3.fromRGB(255, 80, 80),
    Cyan   = Color3.fromRGB(80, 220, 255),
    Green  = Color3.fromRGB(90, 255, 140),
    Gold   = Color3.fromRGB(255, 205, 80),
    Pink   = Color3.fromRGB(255, 120, 200),
    White  = Color3.fromRGB(255, 255, 255),
}
local PALETTE_ORDER = {"Purple", "Red", "Cyan", "Green", "Gold", "Pink", "White", "Rainbow"}
local HAT_COLORS = {"Default", "Purple", "Red", "Cyan", "Green", "Gold", "Pink", "White", "Rainbow"}
local SHOW_ON = {"Me", "Players", "NPCs", "Everyone"}
local TARGETS = {"Players", "NPCs", "Both"}

local function paletteColor(name)
    if name == "Rainbow" then
        return Color3.fromHSV((os.clock() * 0.25) % 1, 0.75, 1)
    end
    return PALETTE[name] or PALETTE.Purple
end

local State = {
    IsDestroyed = false, IsMinimized = false,
    -- ESP
    ESPEnabled = false, ESPTarget = "Both",
    ShowHighlight = true, ShowDistance = true, ShowBox = false,
    ESPName = true, ESPHealth = true, ESPTool = true,
    ESPMaxDist = 500, ESPColorMode = "Type", ESPTextSize = 13, ESPFade = true,
    -- Tracer lines
    TracerEnabled = false, TracerTarget = "Both",
    -- Auto Aim
    AutoLock = false, AimTarget = "Players", Range = 150, AimSmooth = 35,
    AimPart = "Head", FaceTarget = true, WallCheck = true, AimPriority = "Distance",
    -- FOV circle
    CircleEnabled = false, CircleLimit = true, CircleRadius = 150,
    CircleThickness = 2, CircleFill = 0, CircleColor = "Purple",
    -- Hitbox
    HitEnabled = false, HitMode = "Weapon", HitTarget = "Players",
    HitSize = 12, HitShow = true, HitColor = "Cyan", HitReal = true,
    -- Auto Attack
    AtkEnabled = false, AtkTarget = "Both", AtkRange = 12, AtkItem = "Auto",
    AtkRate = 6, AtkFace = true, AtkWall = false,
    -- Item Spam (equip / unequip)
    SpamEnabled = false, SpamItem = "", SpamRate = 6, SpamUse = true,
    -- Auto Dodge
    DodgeEnabled = false, DodgeTarget = "Both", DodgeDetect = "All", DodgeStyle = "Slide",
    DodgeTime = 18, -- slide time in 0.01s units
    DodgeSens = 7, DodgeRange = 22, DodgeDistance = 12, DodgeCooldown = 3, -- cooldown in 0.1s
    -- Movement
    SpeedEnabled = false, SpeedValue = 32,
    JumpEnabled = false, JumpValue = 50,
    FlyEnabled = false, FlySpeed = 50,
    TPFollowEnabled = false, FollowMode = "All", NameLoopTarget = "",
    TPFollowDist = 6, OrbitEnabled = true, OrbitSpeed = 180, OrbitHeight = 0,
    -- Bhop
    BhopEnabled = false, BhopMode = "Auto", BhopSpeedGain = true, BhopGainStep = 3,
    BhopMaxBoost = 45, BhopAir = true,
    -- Hit sound / effects / sword ESP
    SwordESP = false, SwordColor = "Purple", SwordFill = 55,
    SwordHitSound = false, HitDetect = "Both", HitSoundPreset = "Slash", HitSoundId = "",
    HitVolume = 6, HitPitch = 10, HitPitchVar = true, HitCooldown = 1, -- cooldown in 0.1s
    HitKillSound = false, HitKillPreset = "Ping",
    HitFlash = false,
    HitParticles = false, HitParticleColor = "Cyan", HitParticleAmount = 14,
    -- Shared effect range (Show On = Players / NPCs / Everyone)
    FxRange = 90,
    -- Star trail (particles)
    StarEnabled = false, StarShow = "Me", StarColor = "Purple", StarSize = 3,
    StarRate = 18, StarLife = 12, StarSpread = 45, StarFloat = 3,
    StarTransparency = 35, StarOnlyMoving = true, StarHalo = true, StarTexture = "",
    -- Visual hat
    HatEnabled = false, HatShow = "Me", HatStyle = "Farmer", HatColor = "Default",
    HatScale = 100, HatLift = 0, HatGlow = true, HatGlowColor = "Purple", HatThrough = true,
    -- Stealth / Anti-Ban
    StealthEnabled = false, StealthJitter = true, StealthSmooth = true, StealthSilent = false,
    -- Misc
    StatsEnabled = false,
    AntiKick = true, AntiDesync = true, AntiAFK = true,
    FOVEnabled = false, FOVValue = 70,
    LightEnabled = false, LightMode = "Fullbright", LightValue = 3,
}

pcall(function() StarterGui:SetCore("SendNotification", {Title = "manex", Text = "UI 0.42 Loaded", Duration = 3}) end)

local rtConns = {}
local function track(c) rtConns[#rtConns + 1] = c; return c end

local function getHum()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function isPointer(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end

local PLAYER_COLOR = Color3.fromRGB(255, 80, 80)
local NPC_COLOR = Color3.fromRGB(80, 200, 255)

local function modeFlags(mode)
    return mode ~= "NPCs", mode ~= "Players"
end
local function modeNeedsNPC(m)
    return m == "NPCs" or m == "Everyone" or m == "Both" or m == "All"
end

-- ═══════════════ GUI MOUNTING + MODULE GUARD ═══════════════
local Guis = {}
local function mount(inst)
    local ok = pcall(function() inst.Parent = CoreGui end)
    if not ok or inst.Parent ~= CoreGui then
        pcall(function() inst.Parent = LocalPlayer:WaitForChild("PlayerGui", 5) end)
    end
    Guis[#Guis + 1] = inst
    return inst
end

local Errors = {}
local function safe(name, fn)
    local ok, e = pcall(fn)
    if not ok then
        Errors[#Errors + 1] = name .. ": " .. tostring(e)
        warn("[manex] module " .. name .. " failed: " .. tostring(e))
    end
    return ok
end

-- stubs so the menu never calls a missing function when a module failed
local function noop() end
local Fly = {Set = noop}
local Bhop = {boost = 0, speed = 0, base = nil, Tick = noop, Cleanup = noop}
local Light = {Apply = noop, RestoreAll = noop}
local Hitbox = {Status = "module not loaded", RestoreAll = noop}
local HitFX = {
    Prepare = noop, Test = noop, Cleanup = noop,
    SoundStatus = function() return "module not loaded" end,
}
local Stars = {Refresh = noop, Force = noop, Clear = noop}
local Hat = {Request = noop, Clear = noop}
local Dodge = {Cleanup = noop}
local ESP = {Clear = noop}
local Tracers = {Clear = noop}

-- ═══════════════ STEALTH / ANTI-BAN HELPERS ═══════════════
-- None of this can guarantee a game won't ban you. It only avoids the most
-- obvious automation signatures: exact-interval actions, long instant
-- teleports, and a stream of notifications.
local Stealth = {}
do
    local activeTween

    function Stealth.JitterDuration(sec)
        if State.StealthEnabled and State.StealthJitter then
            return sec * (0.85 + math.random() * 0.3)
        end
        return sec
    end

    -- Only long jumps are tweened, short moves (orbit steps) stay instant
    function Stealth.Move(root, targetCFrame, studs)
        if State.StealthEnabled and State.StealthSmooth and studs > 20 then
            if activeTween and activeTween.PlaybackState == Enum.PlaybackState.Playing then return end
            local dur = math.clamp(studs / 80, 0.1, 0.35)
            activeTween = TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {CFrame = targetCFrame})
            activeTween:Play()
        else
            root.CFrame = targetCFrame
        end
    end

    function Stealth.Notify(title, text)
        if State.StealthEnabled and State.StealthSilent then return end
        pcall(function() StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = 4}) end)
    end
end

-- Swing events: Hitbox touch assist and hit-sound detection listen to these
local SwingListeners = {}
local lastSwingFire = -1
local function fireSwing()
    local now = os.clock()
    if now - lastSwingFire < 0.03 then return end
    lastSwingFire = now
    for _, f in ipairs(SwingListeners) do pcall(f) end
end

-- ═══════════════ LIGHT MODULE (Bright / Fullbright) ═══════════════
safe("Light", function()
    local props = {"Brightness", "Ambient", "OutdoorAmbient", "FogEnd", "GlobalShadows"}
    local saved = {}
    for _, p in ipairs(props) do
        local ok, v = pcall(function() return Lighting[p] end)
        if ok then saved[p] = v end
    end
    local function set(p, v) pcall(function() Lighting[p] = v end) end

    function Light.Apply()
        if not State.LightEnabled then return end
        if State.LightMode == "Bright" then
            set("Brightness", State.LightValue)
        else
            set("Ambient", Color3.fromRGB(255, 255, 255))
            set("OutdoorAmbient", Color3.fromRGB(255, 255, 255))
            set("FogEnd", 1e6)
            set("GlobalShadows", false)
        end
    end
    function Light.RestoreAll()
        for p, v in pairs(saved) do set(p, v) end
    end
end)

-- ═══════════════ FLY MODULE ═══════════════
safe("Fly", function()
    local bv, bg, conn, controls
    local savedPlatformStand

    local function getMoveVector()
        if controls == nil then
            local ok, result = pcall(function()
                local pm = LocalPlayer:WaitForChild("PlayerScripts", 2):WaitForChild("PlayerModule", 2)
                return require(pm):GetControls()
            end)
            controls = ok and result or false
        end
        if controls then
            local ok, v = pcall(function() return controls:GetMoveVector() end)
            if ok and typeof(v) == "Vector3" then return v end
        end
        local k = UserInputService
        local x = (k:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (k:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
        local z = (k:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (k:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
        return Vector3.new(x, 0, z)
    end

    local function cleanup()
        if conn then conn:Disconnect(); conn = nil end
        if bv then bv:Destroy(); bv = nil end
        if bg then bg:Destroy(); bg = nil end
        local char = LocalPlayer.Character
        local h = char and char:FindFirstChildOfClass("Humanoid")
        if h then h.PlatformStand = savedPlatformStand or false end
        savedPlatformStand = nil
    end

    function Fly.Set(on)
        cleanup()
        State.FlyEnabled = on
        if not on then return end

        conn = RunService.RenderStepped:Connect(function()
            if State.IsDestroyed or not State.FlyEnabled then return end
            local char = LocalPlayer.Character
            local h = char and char:FindFirstChildOfClass("Humanoid")
            local r = char and char:FindFirstChild("HumanoidRootPart")
            local cam = Workspace.CurrentCamera
            if not (h and r and cam) or h.Health <= 0 then return end

            if savedPlatformStand == nil then savedPlatformStand = h.PlatformStand end
            h.PlatformStand = true

            if not bv or bv.Parent ~= r then
                if bv then bv:Destroy() end
                bv = Instance.new("BodyVelocity")
                bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                bv.Velocity = Vector3.new(0, 0, 0)
                bv.Parent = r
            end
            if not bg or bg.Parent ~= r then
                if bg then bg:Destroy() end
                bg = Instance.new("BodyGyro")
                bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
                bg.P = 9e4
                bg.D = 1e3
                bg.Parent = r
            end

            local dir = cam.CFrame:VectorToWorldSpace(getMoveVector())
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end

            if dir.Magnitude > 0.01 then
                bv.Velocity = dir.Unit * State.FlySpeed
            else
                bv.Velocity = Vector3.new(0, 0, 0)
            end
            bg.CFrame = cam.CFrame
        end)
    end
end)

-- ═══════════════ BHOP ═══════════════
-- Auto mode hops while you move. Hold mode follows the touch jump button or Space.
-- Speed gain is applied to WalkSpeed AND to your air velocity, so it still works
-- when the game keeps resetting WalkSpeed.
safe("Bhop", function()
    local jumpHeld = false
    local jumpConns = {}
    local lastHop, groundT, lastBind = -10, 0, -10

    local function bindJumpButton()
        for _, c in ipairs(jumpConns) do c:Disconnect() end
        jumpConns = {}
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local btn = pg and pg:FindFirstChild("JumpButton", true)
        if btn and btn:IsA("GuiObject") then
            jumpConns[#jumpConns + 1] = btn.InputBegan:Connect(function(i)
                if isPointer(i) then jumpHeld = true end
            end)
            jumpConns[#jumpConns + 1] = btn.InputEnded:Connect(function(i)
                if isPointer(i) then jumpHeld = false end
            end)
        end
    end

    local function reset(h)
        if h and Bhop.base then
            h.WalkSpeed = (State.SpeedEnabled and State.SpeedValue) or Bhop.base
        end
        Bhop.base = nil
        Bhop.boost = 0
        Bhop.speed = 0
    end

    track(LocalPlayer.CharacterAdded:Connect(function()
        Bhop.base = nil
        Bhop.boost = 0
    end))

    function Bhop.Cleanup()
        for _, c in ipairs(jumpConns) do c:Disconnect() end
        jumpConns = {}
        reset(getHum())
    end

    function Bhop.Tick(dt)
        if State.IsDestroyed then return end
        local h, r = getHum(), getRoot()
        if not (h and r) then return end
        if not State.BhopEnabled then
            if Bhop.base then reset(h) end
            return
        end

        local now = os.clock()
        if Bhop.base == nil then Bhop.base = h.WalkSpeed end
        local baseNow = State.SpeedEnabled and State.SpeedValue or Bhop.base

        local move = h.MoveDirection
        local moving = move.Magnitude > 0.1
        local grounded = h.FloorMaterial ~= Enum.Material.Air
        if grounded then groundT = groundT + dt else groundT = 0 end

        local want
        if State.BhopMode == "Auto" then
            want = moving
        else
            if UserInputService.TouchEnabled and #jumpConns == 0 and now - lastBind > 2 then
                lastBind = now
                bindJumpButton()
            end
            want = jumpHeld or UserInputService:IsKeyDown(Enum.KeyCode.Space)
        end

        if want and grounded and not State.FlyEnabled and now - lastHop > 0.16 then
            lastHop = now
            h.Jump = true
            pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end)
            if State.BhopSpeedGain then
                Bhop.boost = math.min(Bhop.boost + State.BhopGainStep, State.BhopMaxBoost)
            end
        elseif grounded and groundT > 0.2 and not (want and moving) then
            Bhop.boost = math.max(Bhop.boost - 80 * dt, 0)
        end

        local target = baseNow + (State.BhopSpeedGain and Bhop.boost or 0)
        h.WalkSpeed = target

        if State.BhopAir and not grounded and moving then
            local v = r.AssemblyLinearVelocity
            local desired = move.Unit * target
            local hv = Vector3.new(v.X, 0, v.Z):Lerp(desired, math.clamp(dt * 8, 0, 1))
            r.AssemblyLinearVelocity = Vector3.new(hv.X, v.Y, hv.Z)
        end

        local v2 = r.AssemblyLinearVelocity
        Bhop.speed = Vector3.new(v2.X, 0, v2.Z).Magnitude
    end
end)

-- ═══════════════ TARGETING (event-driven NPC cache) ═══════════════
local npcSet = {}
local npcScanned = false

local function considerHumanoid(d)
    if d:IsA("Humanoid") then
        local m = d.Parent
        if m and m:IsA("Model") then npcSet[m] = true end
    end
end

local function fullNPCScan()
    for _, d in ipairs(Workspace:GetDescendants()) do considerHumanoid(d) end
end

track(Workspace.DescendantAdded:Connect(function(d)
    if npcScanned and not State.IsDestroyed then considerHumanoid(d) end
end))

task.spawn(function()
    while not State.IsDestroyed do
        local needNPCs = (State.ESPEnabled and State.ESPTarget ~= "Players")
            or (State.AutoLock and State.AimTarget ~= "Players")
            or (State.AtkEnabled and State.AtkTarget ~= "Players")
            or (State.TracerEnabled and State.TracerTarget ~= "Players")
            or (State.TPFollowEnabled and (State.FollowMode == "All" or State.FollowMode == "NPCs"))
            or (State.DodgeEnabled and State.DodgeTarget ~= "Players")
            or (State.HitEnabled and State.HitMode == "Enemies" and State.HitTarget ~= "Players")
            or (State.SwordHitSound or State.HitFlash or State.HitParticles)
            or (State.HatEnabled and modeNeedsNPC(State.HatShow))
            or (State.StarEnabled and modeNeedsNPC(State.StarShow))
        if needNPCs and not npcScanned then
            pcall(fullNPCScan)
            npcScanned = true
        end
        task.wait(1)
    end
end)

local function collectTargets(wantPlayers, wantNPCs)
    local out = {}
    if wantPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then
                out[#out + 1] = {model = p.Character, player = p}
            end
        end
    end
    if wantNPCs and npcScanned then
        local mine = LocalPlayer.Character
        for m in pairs(npcSet) do
            if not m.Parent then
              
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
    Bg = Color3.fromRGB(6, 10, 8),
    Panel = Color3.fromRGB(10, 18, 14),
    Item = Color3.fromRGB(16, 30, 23),
    Accent = Color3.fromRGB(0, 255, 156),
    Text = Color3.fromRGB(200, 255, 225),
    TextDim = Color3.fromRGB(90, 140, 115),
    ToggleOn = Color3.fromRGB(0, 255, 156),
    ToggleOff = Color3.fromRGB(28, 44, 36),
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
                npcSet[m] = nil
            elseif m ~= mine and not Players:GetPlayerFromCharacter(m) then
                out[#out + 1] = {model = m}
            end
        end
    end
    return out
end

local FX_MAX_OTHERS = 10
local function fxModels(mode)
    local out = {}
    local char = LocalPlayer.Character
    local me = getRoot()
    if (mode == "Me" or mode == "Everyone") and char then
        out[#out + 1] = {model = char, dist = 0}
    end
    local wantP = mode == "Players" or mode == "Everyone"
    local wantN = mode == "NPCs" or mode == "Everyone"
    if (wantP or wantN) and me then
        local others = {}
        for _, t in ipairs(collectTargets(wantP, wantN)) do
            local r = t.model:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - me.Position).Magnitude
                if d <= State.FxRange then
                    others[#others + 1] = {model = t.model, dist = d}
                end
            end
        end
        table.sort(others, function(a, b) return a.dist < b.dist end)
        for i = 1, math.min(#others, FX_MAX_OTHERS) do
            out[#out + 1] = others[i]
        end
    end
    return out
end

local function getAimPart(model)
    local n = State.AimPart
    if n == "Head" then
        return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
    elseif n == "Torso" then
        return model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
    end
    return model:FindFirstChild("HumanoidRootPart")
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function isVisible(part, model)
    local cam = Workspace.CurrentCamera
    if not cam then return false end
    local ignore = {}
    if LocalPlayer.Character then ignore[1] = LocalPlayer.Character end
    local origin = cam.CFrame.Position
    local dir = part.Position - origin
    for _ = 1, 6 do
        rayParams.FilterDescendantsInstances = ignore
        local res = Workspace:Raycast(origin, dir, rayParams)
        if not res then return true end
        local hit = res.Instance
        if hit:IsDescendantOf(model) then return true end
        if hit.Transparency >= 0.95 or not hit.CanCollide then
            ignore[#ignore + 1] = hit
        else
            return false
        end
    end
    return false
end

local function getBestTarget()
    local root = getRoot()
    local cam = Workspace.CurrentCamera
    if not (root and cam) then return nil end
    local center = cam.ViewportSize / 2
    local wantP, wantN = modeFlags(State.AimTarget)
    local best, bestScore
    for _, t in ipairs(collectTargets(wantP, wantN)) do
        local m = t.model
        local h = m:FindFirstChildOfClass("Humanoid")
        local r = m:FindFirstChild("HumanoidRootPart")
        local part = getAimPart(m)
        if h and r and part and h.Health > 0 then
            local d = (r.Position - root.Position).Magnitude
            if d <= State.Range then
                local score = d
                local ok = true
                if State.CircleLimit or State.AimPriority == "Crosshair" then
                    local sp, onScreen = cam:WorldToViewportPoint(part.Position)
                    if not onScreen or sp.Z <= 0 then
                        ok = false
                    else
                        local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if State.CircleLimit and State.CircleEnabled and sd > State.CircleRadius then
                            ok = false
                        end
                        if State.AimPriority == "Crosshair" then score = sd end
                    end
                end
                if ok and (not bestScore or score < bestScore) then
                    if not State.WallCheck or isVisible(part, m) then
                        best, bestScore = {model = m, part = part, root = r}, score
                    end
                end
            end
        end
    end
    return best
end

-- Auto Aim (camera + body facing, no Shift Lock needed)
safe("AutoAim", function()
    RunService:BindToRenderStep("manex_aim", Enum.RenderPriority.Camera.Value + 1, function()
        if State.IsDestroyed or not State.AutoLock then return end
        local cam = Workspace.CurrentCamera
        local root = getRoot()
        local hum = getHum()
        if not (cam and root and hum) or hum.Health <= 0 then return end

        local t = getBestTarget()
        if not t then return end

        local alpha = math.clamp(1 - State.AimSmooth / 100, 0.02, 1)
        cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, t.part.Position), alpha)

        if State.FaceTarget and not State.FlyEnabled then
            local flat = Vector3.new(t.root.Position.X, root.Position.Y, t.root.Position.Z)
            if (flat - root.Position).Magnitude > 0.1 then
                root.CFrame = CFrame.lookAt(root.Position, flat)
            end
        end
    end)
end)

-- ═══════════════ RECONSTRUCTED FROM HERE (original upload was cut off) ═══════════════

-- ═══════════════ FOLDERS ═══════════════
local fxFolder = Instance.new("Folder")
fxFolder.Name = "manex_fx"
mount(fxFolder)

local particlesFolder = Instance.new("Folder")
particlesFolder.Name = "manex_particles"
particlesFolder.Parent = Workspace
Guis[#Guis + 1] = particlesFolder

-- ═══════════════ FOV CIRCLE ═══════════════
safe("FOVCircle", function()
    local fovGui = Instance.new("ScreenGui")
    fovGui.Name = "manex_fov"
    fovGui.ResetOnSpawn = false
    fovGui.IgnoreGuiInset = true
    fovGui.DisplayOrder = 997
    mount(fovGui)

    local circleFrame = Instance.new("Frame")
    circleFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    circleFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    circleFrame.Size = UDim2.new(0, State.CircleRadius * 2, 0, State.CircleRadius * 2)
    circleFrame.BackgroundColor3 = PALETTE.Purple
    circleFrame.BackgroundTransparency = 1
    circleFrame.BorderSizePixel = 0
    circleFrame.Active = false
    circleFrame.Visible = false
    circleFrame.Parent = fovGui
    Instance.new("UICorner", circleFrame).CornerRadius = UDim.new(1, 0)
    local circleStroke = Instance.new("UIStroke", circleFrame)
    circleStroke.Color = PALETTE.Purple
    circleStroke.Thickness = State.CircleThickness

    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed then return end
        circleFrame.Visible = State.CircleEnabled
        if not State.CircleEnabled then return end
        local r = State.CircleRadius
        circleFrame.Size = UDim2.new(0, r * 2, 0, r * 2)
        local c = paletteColor(State.CircleColor)
        circleStroke.Color = c
        circleStroke.Thickness = State.CircleThickness
        circleFrame.BackgroundColor3 = c
        circleFrame.BackgroundTransparency = 1 - State.CircleFill / 100
    end))
end)

-- ═══════════════ ESP ═══════════════
safe("ESP", function()
    local espFolder = Instance.new("Folder")
    espFolder.Name = "manex_esp"
    mount(espFolder)

    local espObjs = {}
    local ESP_HL_CAP = 28

    local function clearESP(model)
        local o = espObjs[model]
        if o then
            for _, inst in pairs(o) do
                if typeof(inst) == "Instance" then inst:Destroy() end
            end
            espObjs[model] = nil
        end
    end

    function ESP.Clear()
        local keys = {}
        for m in pairs(espObjs) do keys[#keys + 1] = m end
        for _, m in ipairs(keys) do clearESP(m) end
    end

    local function healthColor(f)
        return Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(80, 255, 120), math.clamp(f, 0, 1))
    end

    local function makeESP(model, root)
        local hl = Instance.new("Highlight")
        hl.Adornee = model
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillTransparency = 0.6
        hl.Parent = espFolder

        local bb = Instance.new("BillboardGui")
        bb.Adornee = root
        bb.Size = UDim2.new(0, 170, 0, 46)
        bb.StudsOffset = Vector3.new(0, 3.5, 0)
        bb.AlwaysOnTop = true
        bb.LightInfluence = 0
        bb.Parent = espFolder

        local nameL = Instance.new("TextLabel")
        nameL.Size = UDim2.new(1, 0, 0, 16)
        nameL.BackgroundTransparency = 1
        nameL.TextStrokeTransparency = 0.45
        nameL.TextSize = State.ESPTextSize
        nameL.Font = Enum.Font.GothamBold
        nameL.Text = ""
        nameL.Parent = bb

        local barBg = Instance.new("Frame")
        barBg.Size = UDim2.new(0, 110, 0, 6)
        barBg.Position = UDim2.new(0.5, -55, 0, 19)
        barBg.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
        barBg.BackgroundTransparency = 0.2
        barBg.BorderSizePixel = 0
        barBg.Parent = bb
        Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
        local barStroke = Instance.new("UIStroke", barBg)
        barStroke.Color = Color3.fromRGB(0, 0, 0)
        barStroke.Thickness = 1
        barStroke.Transparency = 0.3

        local barFill = Instance.new("Frame")
        barFill.Size = UDim2.new(1, 0, 1, 0)
        barFill.BackgroundColor3 = Color3.fromRGB(80, 255, 120)
        barFill.BorderSizePixel = 0
        barFill.Parent = barBg
        Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

        local info = Instance.new("TextLabel")
        info.Size = UDim2.new(1, 0, 0, 14)
        info.Position = UDim2.new(0, 0, 0, 28)
        info.BackgroundTransparency = 1
        info.TextColor3 = Theme.Text
        info.TextStrokeTransparency = 0.5
        info.TextSize = 11
        info.Font = Enum.Font.GothamMedium
        info.Text = ""
        info.Parent = bb

        local box = Instance.new("SelectionBox")
        box.Adornee = model
        box.LineThickness = 0.03
        box.SurfaceTransparency = 1
        box.Parent = espFolder

        local o = {hl = hl, bb = bb, nameL = nameL, barBg = barBg, barFill = barFill, info = info, box = box, frac = 1, vis = true, visT = 0}
        espObjs[model] = o
        return o
    end

    local acc = 0
    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end
        acc = acc + dt
        if acc < 0.05 then return end
        acc = 0

        local now = os.clock()
        local myRoot = getRoot()
        local list = {}
        if State.ESPEnabled and myRoot then
            local wantP, wantN = modeFlags(State.ESPTarget)
            for _, t in ipairs(collectTargets(wantP, wantN)) do
                local m = t.model
                local r = m:FindFirstChild("HumanoidRootPart")
                local h = m:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 then
                    local d = (r.Position - myRoot.Position).Magnitude
                    if d <= State.ESPMaxDist then
                        list[#list + 1] = {m = m, r = r, h = h, d = d, t = t}
                    end
                end
            end
            table.sort(list, function(a, b) return a.d < b.d end)
        end

        local wanted = {}
        local visChecks = 0
        for i, e in ipairs(list) do
            local m = e.m
            wanted[m] = true
            local o = espObjs[m]
            if not o or not o.bb.Parent then
                clearESP(m)
                o = makeESP(m, e.r)
            end

            local frac = e.h.MaxHealth > 0 and (e.h.Health / e.h.MaxHealth) or 0
            o.frac = o.frac + (frac - o.frac) * 0.4

            local color
            local mode = State.ESPColorMode
            if mode == "Health" then
                color = healthColor(o.frac)
            elseif mode == "Visible" then
                if now - o.visT > 0.25 and visChecks < 10 then
                    visChecks = visChecks + 1
                    o.visT = now
                    local part = m:FindFirstChild("Head") or e.r
                    o.vis = isVisible(part, m)
                end
                color = o.vis and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(255, 80, 80)
            elseif mode == "Rainbow" then
                color = Color3.fromHSV((os.clock() * 0.25 + i * 0.08) % 1, 0.75, 1)
            else
                color = e.t.player and PLAYER_COLOR or NPC_COLOR
            end

            local fade = State.ESPFade and math.clamp(e.d / State.ESPMaxDist, 0, 1) or 0

            o.nameL.Visible = State.ESPName
            o.nameL.TextSize = State.ESPTextSize
            o.nameL.TextColor3 = color
            o.nameL.Text = e.t.player and e.t.player.DisplayName or m.Name

            o.barBg.Visible = State.ESPHealth
            o.barFill.Size = UDim2.new(math.clamp(o.frac, 0, 1), 0, 1, 0)
            o.barFill.BackgroundColor3 = healthColor(o.frac)

            local parts = {}
            if State.ESPHealth then parts[#parts + 1] = math.floor(e.h.Health + 0.5) .. " HP" end
            if State.ShowDistance then parts[#parts + 1] = math.floor(e.d) .. "m" end
            if State.ESPTool then
                local tool = m:FindFirstChildOfClass("Tool")
                if tool then parts[#parts + 1] = tool.Name end
            end
            o.info.Visible = #parts > 0
            o.info.Text = table.concat(parts, "  |  ")

            o.hl.Enabled = State.ShowHighlight and i <= ESP_HL_CAP
            o.hl.FillColor = color
            o.hl.OutlineColor = color
            o.hl.FillTransparency = 0.55 + 0.35 * fade
            o.hl.OutlineTransparency = 0.05 + 0.5 * fade

            o.box.Visible = State.ShowBox
            o.box.Color3 = color
        end

        local stale = {}
        for m in pairs(espObjs) do
            if not wanted[m] then stale[#stale + 1] = m end
        end
        for _, m in ipairs(stale) do clearESP(m) end
    end))
end)

-- ═══════════════ TRACER LINES ═══════════════
safe("Tracers", function()
    local tracerGui = Instance.new("ScreenGui")
    tracerGui.Name = "manex_tracers"
    tracerGui.ResetOnSpawn = false
    tracerGui.IgnoreGuiInset = true
    tracerGui.DisplayOrder = 998
    mount(tracerGui)

    local tracers = {}

    local function clearTracer(model)
        local l = tracers[model]
        if l then l:Destroy(); tracers[model] = nil end
    end

    function Tracers.Clear()
        local keys = {}
        for m in pairs(tracers) do keys[#keys + 1] = m end
        for _, m in ipairs(keys) do clearTracer(m) end
    end

    local function makeTracer(color)
        local f = Instance.new("Frame")
        f.AnchorPoint = Vector2.new(0.5, 0.5)
        f.BackgroundColor3 = color
        f.BorderSizePixel = 0
        f.Size = UDim2.new(0, 0, 0, 1.5)
        f.Parent = tracerGui
        return f
    end

    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed then return end
        local cam = Workspace.CurrentCamera
        local wanted = {}

        if cam and State.TracerEnabled then
            local vp = cam.ViewportSize
            local origin = Vector2.new(vp.X / 2, vp.Y)
            local wantP, wantN = modeFlags(State.TracerTarget)
            for _, t in ipairs(collectTargets(wantP, wantN)) do
                local m = t.model
                local r = m:FindFirstChild("HumanoidRootPart")
                local h = m:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 then
                    local sp, onScreen = cam:WorldToViewportPoint(r.Position)
                    if onScreen and sp.Z > 0 then
                        wanted[m] = true
                        local line = tracers[m]
                        if not line then
                            line = makeTracer(t.player and PLAYER_COLOR or NPC_COLOR)
                            tracers[m] = line
                        end
                        local target = Vector2.new(sp.X, sp.Y)
                        local diff = target - origin
                        line.Size = UDim2.new(0, diff.Magnitude, 0, 1.5)
                        line.Position = UDim2.new(0, (origin.X + target.X) / 2, 0, (origin.Y + target.Y) / 2)
                        line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
                    end
                end
            end
        end

        local stale = {}
        for m in pairs(tracers) do
            if not wanted[m] then stale[#stale + 1] = m end
        end
        for _, m in ipairs(stale) do clearTracer(m) end
    end))
end)

-- ═══════════════ HITBOX (weapon reach / enemy range sphere + touch assist) ═══════════════
-- Weapon : enlarges your held tool's Handle (real reach when the game detects hits on your client).
-- Enemies: never resizes enemy parts. Shows a sphere locked to each target root. The sphere
--          radius is the range inside which Touch Assist fires touch events while you swing.
safe("Hitbox", function()
    local origProps = {}
    local weaponAdorn
    local sphereAdorns = {}
    local acc = 0
    local pulseUntil, lastFire = 0, 0
    local canTouch = firetouchinterest ~= nil

    SwingListeners[#SwingListeners + 1] = function() pulseUntil = os.clock() + 0.35 end

    local function restorePart(p)
        local o = origProps[p]
        if o and p.Parent then
            pcall(function()
                p.Size = o.size
                p.CanCollide = o.collide
                p.Massless = o.massless
            end)
        end
        origProps[p] = nil
    end

    local function restoreWeapon(except)
        local list = {}
        for p in pairs(origProps) do
            if p ~= except then list[#list + 1] = p end
        end
        for _, p in ipairs(list) do restorePart(p) end
        if not except and weaponAdorn then
            weaponAdorn:Destroy()
            weaponAdorn = nil
        end
    end

    local function clearSpheres()
        local list = {}
        for k in pairs(sphereAdorns) do list[#list + 1] = k end
        for _, k in ipairs(list) do
            sphereAdorns[k]:Destroy()
            sphereAdorns[k] = nil
        end
    end

    function Hitbox.RestoreAll()
        restoreWeapon(nil)
        clearSpheres()
    end

    local function handleOf(tool)
        return tool and (tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart"))
    end

    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end
        local now = os.clock()

        if not State.HitEnabled then
            if next(origProps) ~= nil or weaponAdorn or next(sphereAdorns) ~= nil then
                Hitbox.RestoreAll()
            end
            Hitbox.Status = "Off"
            return
        end

        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        local handle = handleOf(tool)
        local me = getRoot()

        -- Touch Assist pulses (during a swing window)
        if State.HitMode == "Enemies" and State.HitReal and canTouch and handle and me
            and now < pulseUntil and now - lastFire >= 0.06 then
            lastFire = now
            local wantP, wantN = modeFlags(State.HitTarget)
            local radius = State.HitSize / 2
            local n = 0
            for _, t in ipairs(collectTargets(wantP, wantN)) do
                local r = t.model:FindFirstChild("HumanoidRootPart")
                local h = t.model:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 and (r.Position - me.Position).Magnitude <= radius then
                    n = n + 1
                    for _, pn in ipairs({"HumanoidRootPart", "Head", "UpperTorso", "Torso"}) do
                        local part = t.model:FindFirstChild(pn)
                        if part and part:IsA("BasePart") then
                            pcall(function()
                                firetouchinterest(handle, part, 0)
                                firetouchinterest(handle, part, 1)
                            end)
                        end
                    end
                    if n >= 3 then break end
                end
            end
        end

        acc = acc + dt
        if acc < 0.1 then return end
        acc = 0

        if State.HitMode == "Weapon" then
            clearSpheres()
            if handle and handle:IsA("BasePart") then
                restoreWeapon(handle)
                if not origProps[handle] then
                    origProps[handle] = {size = handle.Size, collide = handle.CanCollide, massless = handle.Massless}
                end
                local v = Vector3.new(State.HitSize, State.HitSize, State.HitSize)
                pcall(function()
                    if handle.Size ~= v then handle.Size = v end
                    handle.CanCollide = false
                    handle.Massless = true
                end)
                if State.HitShow then
                    if not weaponAdorn or not weaponAdorn.Parent then
                        weaponAdorn = Instance.new("BoxHandleAdornment")
                        weaponAdorn.AlwaysOnTop = true
                        weaponAdorn.ZIndex = 1
                        weaponAdorn.Transparency = 0.78
                        weaponAdorn.Parent = fxFolder
                    end
                    weaponAdorn.Adornee = handle
                    weaponAdorn.Size = handle.Size
                    weaponAdorn.Color3 = paletteColor(State.HitColor)
                elseif weaponAdorn then
                    weaponAdorn:Destroy()
                    weaponAdorn = nil
                end
                Hitbox.Status = "Weapon: handle extended to " .. State.HitSize .. " studs"
            else
                restoreWeapon(nil)
                Hitbox.Status = "Weapon: equip a tool first"
            end
        else
            restoreWeapon(nil)
            local wanted = {}
            if me and State.HitShow then
                local wantP, wantN = modeFlags(State.HitTarget)
                local list = {}
                for _, t in ipairs(collectTargets(wantP, wantN)) do
                    local r = t.model:FindFirstChild("HumanoidRootPart")
                    local h = t.model:FindFirstChildOfClass("Humanoid")
                    if r and h and h.Health > 0 then
                        local d = (r.Position - me.Position).Magnitude
                        if d <= 200 then list[#list + 1] = {r = r, d = d} end
                    end
                end
                table.sort(list, function(a, b) return a.d < b.d end)
                for i = 1, math.min(#list, 12) do
                    local r = list[i].r
                    wanted[r] = true
                    local a = sphereAdorns[r]
                    if not a or not a.Parent then
                        a = Instance.new("SphereHandleAdornment")
                        a.AlwaysOnTop = true
                        a.ZIndex = 1
                        a.Transparency = 0.82
                        a.Adornee = r
                        a.Parent = fxFolder
                        sphereAdorns[r] = a
                    end
                    a.Radius = State.HitSize / 2
                    a.Color3 = paletteColor(State.HitColor)
                end
            end
            local stale = {}
            for r in pairs(sphereAdorns) do
                if not wanted[r] then stale[#stale + 1] = r end
            end
            for _, r in ipairs(stale) do
                sphereAdorns[r]:Destroy()
                sphereAdorns[r] = nil
            end
            if State.HitReal and canTouch then
                Hitbox.Status = "Enemies: Touch Assist ON (swing inside the sphere)"
            elseif State.HitReal then
                Hitbox.Status = "Enemies: visual only (this executor lacks firetouchinterest)"
            else
                Hitbox.Status = "Enemies: Touch Assist off, visual only"
            end
        end
    end))
end)

-- ═══════════════ HIT SOUND + HIT EFFECTS (damage-confirmed, preloaded) ═══════════════
local HIT_SOUNDS = {
    Slash    = "rbxasset://sounds/swordslash.wav",
    Lunge    = "rbxasset://sounds/swordlunge.wav",
    Unsheath = "rbxasset://sounds/unsheath.wav",
    Ping     = "rbxasset://sounds/electronicpingshort.wav",
    Oof      = "rbxasset://sounds/uuhhh.mp3",
    Splat    = "rbxasset://sounds/splat.wav",
    Snap     = "rbxasset://sounds/snap.mp3",
    Click    = "rbxasset://sounds/clickfast.wav",
}
local HIT_ORDER = {"Slash", "Lunge", "Unsheath", "Ping", "Oof", "Splat", "Snap", "Click", "Custom"}
local KILL_ORDER = {"Ping", "Oof", "Splat", "Snap", "Click", "Slash", "Lunge", "Unsheath"}

local function resolveSoundId(preset, custom)
    if preset == "Custom" then
        local digits = tostring(custom or ""):match("%d+")
        if digits and #digits >= 3 then return "rbxassetid://" .. digits end
        return nil
    end
    return HIT_SOUNDS[preset]
end

safe("HitFX", function()
    local SWING_WINDOW = 1.0
    local lastSwing, lastHit = -10, -10
    local hpCache = setmetatable({}, {__mode = "k"})
    local soundBank, soundOK = {}, {}
    local curTool
    local toolConns = {}
    local swordHl
    local acc = 0

    SwingListeners[#SwingListeners + 1] = function() lastSwing = os.clock() end

    local function active()
        return State.SwordHitSound or State.HitFlash or State.HitParticles
    end

    local function prepare(id)
        if soundBank[id] then return soundBank[id] end
        local s = Instance.new("Sound")
        s.Name = "manex_snd"
        s.SoundId = id
        s.Volume = 0
        s.Parent = SoundService
        soundBank[id] = s
        task.spawn(function()
            pcall(function() ContentProvider:PreloadAsync({s}) end)
            local t0 = os.clock()
            while not s.IsLoaded and os.clock() - t0 < 3 and not State.IsDestroyed do
                task.wait(0.1)
            end
            soundOK[id] = s.IsLoaded and s.TimeLength > 0
        end)
        return s
    end

    function HitFX.Prepare()
        local id = resolveSoundId(State.HitSoundPreset, State.HitSoundId)
        if id then prepare(id) end
        if State.HitKillSound then
            local kid = resolveSoundId(State.HitKillPreset, "")
            if kid then prepare(kid) end
        end
        prepare(HIT_SOUNDS.Slash)
    end

    function HitFX.SoundStatus()
        local id = resolveSoundId(State.HitSoundPreset, State.HitSoundId)
        if not id then return "Sound: enter a valid Custom ID" end
        local ok = soundOK[id]
        if ok == nil then return "Sound: not loaded yet" end
        if ok then return "Sound: ready" end
        return "Sound: failed to load, falling back to Slash"
    end

    local function playId(id)
        if soundOK[id] == false then id = HIT_SOUNDS.Slash end
        local src = prepare(id)
        local speed = State.HitPitch / 10
        if State.HitPitchVar then speed = speed * (0.94 + math.random() * 0.12) end
        local c = src:Clone()
        c.Volume = math.clamp(State.HitVolume / 10, 0, 1)
        c.PlaybackSpeed = math.max(speed, 0.1)
        c.Parent = SoundService
        c:Play()
        Debris:AddItem(c, 4)
    end

    function HitFX.Test()
        local id = resolveSoundId(State.HitSoundPreset, State.HitSoundId) or HIT_SOUNDS.Slash
        playId(id)
    end

    local function flash(model)
        local f = Instance.new("Highlight")
        f.Adornee = model
        f.FillColor = Color3.fromRGB(255, 255, 255)
        f.OutlineColor = Color3.fromRGB(255, 255, 255)
        f.FillTransparency = 0.25
        f.OutlineTransparency = 0
        f.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        f.Parent = fxFolder
        TweenService:Create(f, TweenInfo.new(0.25), {FillTransparency = 1, OutlineTransparency = 1}):Play()
        Debris:AddItem(f, 0.4)
    end

    local function burst(pos)
        local part = Instance.new("Part")
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Transparency = 1
        part.Size = Vector3.new(0.2, 0.2, 0.2)
        part.Position = pos
        part.Parent = particlesFolder
        local att = Instance.new("Attachment", part)
        local em = Instance.new("ParticleEmitter")
        em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        em.Color = ColorSequence.new(paletteColor(State.HitParticleColor))
        em.LightEmission = 1
        em.LightInfluence = 0
        em.Rate = 0
        em.Lifetime = NumberRange.new(0.3, 0.6)
        em.Speed = NumberRange.new(10, 22)
        em.SpreadAngle = Vector2.new(180, 180)
        em.Drag = 4
        em.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.6),
            NumberSequenceKeypoint.new(1, 0),
        })
        em.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1),
        })
        em.Parent = att
        em:Emit(State.HitParticleAmount)
        Debris:AddItem(part, 1.2)
    end

    local function onHit(model, killed, pos)
        local now = os.clock()
        if now - lastHit < State.HitCooldown / 10 then return end
        lastHit = now
        if State.SwordHitSound then
            local id
            if killed and State.HitKillSound then
                id = resolveSoundId(State.HitKillPreset, "")
            else
                id = resolveSoundId(State.HitSoundPreset, State.HitSoundId)
            end
            playId(id or HIT_SOUNDS.Slash)
        end
        if State.HitFlash then flash(model) end
        if State.HitParticles and pos then burst(pos) end
    end

    local function characterOf(inst)
        local cur = inst
        while cur and cur ~= Workspace do
            if cur:IsA("Model") and cur:FindFirstChildOfClass("Humanoid") then
                return cur
            end
            cur = cur.Parent
        end
        return nil
    end

    local function onTouched(other)
        if State.IsDestroyed or not active() or State.HitDetect == "Damage" then return end
        if os.clock() - lastSwing > SWING_WINDOW then return end
        local model = characterOf(other)
        if not model or model == LocalPlayer.Character then return end
        local h = model:FindFirstChildOfClass("Humanoid")
        if not h or h.Health <= 0 then return end
        onHit(model, false, other.Position)
    end

    local function disconnectTool()
        for _, c in ipairs(toolConns) do c:Disconnect() end
        toolConns = {}
        curTool = nil
    end

    local function bindTool(tool)
        disconnectTool()
        curTool = tool
        toolConns[#toolConns + 1] = tool.Activated:Connect(fireSwing)
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("BasePart") then
                toolConns[#toolConns + 1] = d.Touched:Connect(onTouched)
            end
        end
        toolConns[#toolConns + 1] = tool.DescendantAdded:Connect(function(d)
            if d:IsA("BasePart") then
                toolConns[#toolConns + 1] = d.Touched:Connect(onTouched)
            end
        end)
    end

    -- any tap / click outside the UI counts as a swing attempt
    track(UserInputService.InputBegan:Connect(function(input, processed)
        if State.IsDestroyed or processed then return end
        if isPointer(input) and active() then lastSwing = os.clock() end
    end))

    function HitFX.Cleanup()
        disconnectTool()
        if swordHl then swordHl:Destroy(); swordHl = nil end
    end

    -- tool tracking + Sword ESP
    track(RunService.Heartbeat:Connect(function()
        if State.IsDestroyed then return end
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool ~= curTool then
            if tool then bindTool(tool) else disconnectTool() end
        end
        if State.SwordESP and tool then
            if not swordHl or swordHl.Parent ~= fxFolder then
                swordHl = Instance.new("Highlight")
                swordHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                swordHl.Parent = fxFolder
            end
            local c = paletteColor(State.SwordColor)
            swordHl.Adornee = tool
            swordHl.FillColor = c
            swordHl.OutlineColor = c
            swordHl.FillTransparency = 1 - State.SwordFill / 100
            swordHl.Enabled = true
        elseif swordHl then
            swordHl.Enabled = false
        end
    end))

    -- damage-confirmed detection: an enemy's health drops shortly after your swing
    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed or not active() or State.HitDetect == "Touch" then return end
        acc = acc + dt
        if acc < 0.05 then return end
        acc = 0
        local me = getRoot()
        if not me then return end
        local now = os.clock()
        local reach = 30 + (State.HitEnabled and State.HitSize or 0)
        for _, t in ipairs(collectTargets(true, true)) do
            local m = t.model
            local h = m:FindFirstChildOfClass("Humanoid")
            local r = m:FindFirstChild("HumanoidRootPart")
            if h and r and (r.Position - me.Position).Magnitude <= reach then
                local prev = hpCache[h]
                if prev and h.Health < prev and now - lastSwing <= SWING_WINDOW then
                    onHit(m, h.Health <= 0, r.Position)
                end
                hpCache[h] = h.Health
            end
        end
    end))

    task.spawn(function()
        HitFX.Prepare()
    end)
end)

-- ═══════════════ AUTO ATTACK + ITEM SPAM ═══════════════
safe("Combat", function()
    local nextAtk, nextSpam = 0, 0

    local function findTool(name)
        local lw = string.lower(name or "")
        if lw == "" then return nil end
        local char = LocalPlayer.Character
        local function match(t)
            return t:IsA("Tool") and string.find(string.lower(t.Name), lw, 1, true) ~= nil
        end
        if char then
            for _, t in ipairs(char:GetChildren()) do
                if match(t) then return t, true end
            end
        end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            for _, t in ipairs(bp:GetChildren()) do
                if match(t) then return t, false end
            end
        end
        return nil
    end

    track(RunService.Heartbeat:Connect(function()
        if State.IsDestroyed then return end
        local now = os.clock()
        local root, hum = getRoot(), getHum()
        if not (root and hum) or hum.Health <= 0 then return end

        -- Auto Attack
        if State.AtkEnabled and now >= nextAtk then
            local wantP, wantN = modeFlags(State.AtkTarget)
            local bestPos, bd
            for _, t in ipairs(collectTargets(wantP, wantN)) do
                local r = t.model:FindFirstChild("HumanoidRootPart")
                local h = t.model:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 then
                    local d = (r.Position - root.Position).Magnitude
                    if d <= State.AtkRange and (not bd or d < bd) then
                        local ok = true
                        if State.AtkWall then
                            ok = isVisible(t.model:FindFirstChild("Head") or r, t.model)
                        end
                        if ok then bestPos, bd = r.Position, d end
                    end
                end
            end
            if not bestPos then
                nextAtk = now + 0.05
            else
                local char = LocalPlayer.Character
                local tool = char and char:FindFirstChildOfClass("Tool")
                local item = State.AtkItem
                if item ~= "" and string.lower(item) ~= "auto" then
                    local t, equipped = findTool(item)
                    if t and not equipped then
                        pcall(function() hum:EquipTool(t) end)
                        nextAtk = now + 0.15
                        tool = nil
                    elseif t then
                        tool = t
                    end
                end
                if tool and tool.Parent == char then
                    if State.AtkFace then
                        root.CFrame = CFrame.lookAt(root.Position, Vector3.new(bestPos.X, root.Position.Y, bestPos.Z))
                    end
                    pcall(function() tool:Activate() end)
                    fireSwing()
                    nextAtk = now + Stealth.JitterDuration(1 / math.max(State.AtkRate, 1))
                else
                    nextAtk = now + 0.1
                end
            end
        end

        -- Item Spam (equip / unequip)
        if State.SpamEnabled and now >= nextSpam then
            local t, equipped = findTool(State.SpamItem)
            if t then
                if equipped then
                    if State.SpamUse then
                        pcall(function() t:Activate() end)
                        fireSwing()
                    end
                    pcall(function() hum:UnequipTools() end)
                else
                    pcall(function() hum:EquipTool(t) end)
                end
            end
            nextSpam = now + Stealth.JitterDuration(1 / math.max(State.SpamRate, 1))
        end
    end))
end)

-- ═══════════════ STAR TRAIL (GPU particles) ═══════════════
safe("StarTrail", function()
    local DEFAULT_TEX = "rbxasset://textures/particles/sparkles_main.dds"
    local entries = {}
    local listAcc, tickAcc = 10, 0

    local function texId()
        local d = tostring(State.StarTexture or ""):match("%d+")
        if d and #d >= 3 then return "rbxassetid://" .. d end
        return DEFAULT_TEX
    end

    local function colorSeq()
        if State.StarColor == "Rainbow" then
            local h = (os.clock() * 0.2) % 1
            return ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromHSV(h, 0.7, 1)),
                ColorSequenceKeypoint.new(0.5, Color3.fromHSV((h + 0.15) % 1, 0.7, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromHSV((h + 0.3) % 1, 0.7, 1)),
            })
        end
        return ColorSequence.new(paletteColor(State.StarColor))
    end

    local function apply(e, halo)
        local size = State.StarSize * 0.25
        local baseT = State.StarTransparency / 100
        local life = State.StarLife / 10
        e.Texture = texId()
        e.Color = colorSeq()
        e.LightEmission = 1
        e.LightInfluence = 0
        e.LockedToPart = false
        e.Lifetime = NumberRange.new(life * 0.7, life)
        e.Speed = NumberRange.new(0.2, 1.5)
        e.SpreadAngle = Vector2.new(State.StarSpread, State.StarSpread)
        e.Acceleration = Vector3.new(0, State.StarFloat * 0.5, 0)
        e.Drag = 1
        e.EmissionDirection = Enum.NormalId.Top
        e.Rotation = NumberRange.new(0, 360)
        e.ZOffset = 0
        if halo then
            local t = math.min(1, baseT + 0.45)
            e.RotSpeed = NumberRange.new(0, 0)
            e.Size = NumberSequence.new({
                NumberSequenceKeypoint.new(0, size * 2.2),
                NumberSequenceKeypoint.new(1, 0),
            })
            e.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.1, t),
                NumberSequenceKeypoint.new(1, 1),
            })
        else
            e.RotSpeed = NumberRange.new(-120, 120)
            e.Size = NumberSequence.new({
                NumberSequenceKeypoint.new(0, size * 0.5),
                NumberSequenceKeypoint.new(0.15, size),
                NumberSequenceKeypoint.new(1, 0),
            })
            e.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.08, baseT),
                NumberSequenceKeypoint.new(0.65, baseT),
                NumberSequenceKeypoint.new(1, 1),
            })
        end
    end

    local function build(model)
        local root = model:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local old = root:FindFirstChild("manex_star_att")
        if old then old:Destroy() end

        local att = Instance.new("Attachment")
        att.Name = "manex_star_att"
        att.Position = Vector3.new(0, -2.4, 0)
        att.Parent = root

        local em = Instance.new("ParticleEmitter")
        em.Name = "Stars"
        em.Rate = 0
        em.Enabled = false
        apply(em, false)
        em.Parent = att

        local halo = Instance.new("ParticleEmitter")
        halo.Name = "Halo"
        halo.Rate = 0
        halo.Enabled = false
        apply(halo, true)
        halo.Parent = att

        entries[model] = {att = att, em = em, halo = halo, root = root}
    end

    local function sync()
        local want = {}
        for _, e in ipairs(fxModels(State.StarShow)) do want[e.model] = true end
        for m in pairs(want) do
            local en = entries[m]
            if not en or not en.att.Parent then
                entries[m] = nil
                build(m)
            end
        end
        local stale = {}
        for m in pairs(entries) do
            if not want[m] or not m.Parent then stale[#stale + 1] = m end
        end
        for _, m in ipairs(stale) do
            pcall(function() entries[m].att:Destroy() end)
            entries[m] = nil
        end
    end

    local function tick()
        local seq = State.StarColor == "Rainbow" and colorSeq() or nil
        for _, en in pairs(entries) do
            if en.root.Parent then
                local v = en.root.AssemblyLinearVelocity
                local speed = Vector3.new(v.X, 0, v.Z).Magnitude
                local moving = speed > 1.5
                local on = State.StarEnabled and (moving or not State.StarOnlyMoving)
                local rate = State.StarRate * math.clamp(speed / 16, 0.5, 2)
                if not moving then rate = State.StarRate * 0.5 end
                en.em.Enabled = on
                en.em.Rate = rate
                en.halo.Enabled = on and State.StarHalo
                en.halo.Rate = rate * 0.35
                if seq then
                    en.em.Color = seq
                    en.halo.Color = seq
                end
            end
        end
    end

    function Stars.Refresh()
        for _, en in pairs(entries) do
            if en.att.Parent then
                apply(en.em, false)
                apply(en.halo, true)
            end
        end
    end

    function Stars.Force() listAcc = 10 end

    function Stars.Clear()
        local keys = {}
        for m in pairs(entries) do keys[#keys + 1] = m end
        for _, m in ipairs(keys) do
            pcall(function() entries[m].att:Destroy() end)
            entries[m] = nil
        end
    end

    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed or not State.StarEnabled then return end
        listAcc = listAcc + dt
        tickAcc = tickAcc + dt
        if listAcc >= 0.5 then
            listAcc = 0
            pcall(sync)
        end
        if tickAcc >= 0.1 then
            tickAcc = 0
            tick()
        end
    end))
end)

-- ═══════════════ VISUAL HAT (ESP-style glow, Halo style) ═══════════════
safe("Hat", function()
    local hats = {}
    local pending = false
    local syncAcc, rbAcc, anAcc = 10, 0, 0

    local DEFAULTS = {
        ["Farmer"]    = {main = Color3.fromRGB(226, 190, 128), band = Color3.fromRGB(150, 60, 50)},
        ["Wide Brim"] = {main = Color3.fromRGB(70, 50, 40),    band = Color3.fromRGB(200, 170, 90)},
        ["Witch"]     = {main = Color3.fromRGB(28, 26, 38),    band = Color3.fromRGB(130, 80, 255)},
        ["Halo"]      = {main = Color3.fromRGB(255, 236, 160), band = Color3.fromRGB(255, 255, 255)},
    }

    local function signature()
        return table.concat({
            State.HatStyle,
            State.HatColor == "Rainbow" and "R" or State.HatColor,
            tostring(State.HatScale),
            tostring(State.HatLift),
            tostring(State.HatGlow),
            tostring(State.HatThrough),
            State.HatGlowColor == "Rainbow" and "R" or State.HatGlowColor,
        }, "|")
    end

    local function buildHat(char)
        local head = char:FindFirstChild("Head")
        if not (head and head:IsA("BasePart")) then return nil end

        local style = State.HatStyle
        local def = DEFAULTS[style] or DEFAULTS["Farmer"]
        local mainC = def.main
        if State.HatColor ~= "Default" then mainC = paletteColor(State.HatColor) end
        local altC = mainC:Lerp(Color3.new(0, 0, 0), 0.18)
        local trimC = def.band
        local glowC = paletteColor(State.HatGlowColor)

        local k = (math.max(head.Size.X, head.Size.Z) / 2) * (State.HatScale / 100)
        local baseY = head.Size.Y / 2 + State.HatLift * 0.08 * k

        local hm = Instance.new("Model")
        hm.Name = "manex_hat"
        hm.Parent = char
        local rec = {model = hm, head = head, k = k, phase = math.random() * 6.28}

        local function prep(p)
            p.CanCollide = false
            p.CanQuery = false
            p.CanTouch = false
            p.Massless = true
            p.CastShadow = false
            p.TopSurface = Enum.SurfaceType.Smooth
            p.BottomSurface = Enum.SurfaceType.Smooth
        end

        local function disc(tag, h, dia, y, color, mat, oz)
            local p = Instance.new("Part")
            p.Name = tag
            p.Shape = Enum.PartType.Cylinder
            p.Size = Vector3.new(h * k, dia * k, dia * k)
            p.Color = color
            p.Material = mat or Enum.Material.SmoothPlastic
            prep(p)
            p.CFrame = head.CFrame * CFrame.new(0, baseY + y * k, (oz or 0) * k) * CFrame.Angles(0, 0, math.pi / 2)
            p.Parent = hm
            local w = Instance.new("WeldConstraint")
            w.Part0 = head
            w.Part1 = p
            w.Parent = p
        end

        local fabric = Enum.Material.Fabric

        if style == "Halo" then
            local R, N = 1.45, 24
            local c0 = CFrame.new(0, baseY + 1.05 * k, 0)
            local anchorPart = Instance.new("Part")
            anchorPart.Name = "HaloRoot"
            anchorPart.Size = Vector3.new(0.2, 0.2, 0.2)
            anchorPart.Transparency = 1
            prep(anchorPart)
            anchorPart.CFrame = head.CFrame * c0
            anchorPart.Parent = hm
            local weld = Instance.new("Weld")
            weld.Part0 = head
            weld.Part1 = anchorPart
            weld.C0 = c0
            weld.Parent = anchorPart
            rec.weld = weld
            rec.baseC0 = c0

            local seg = (2 * math.pi * R / N) * 1.18
            for i = 0, N - 1 do
                local th = (i / N) * math.pi * 2
                local p = Instance.new("Part")
                p.Name = "Main"
                p.Size = Vector3.new(seg * k, 0.16 * k, 0.2 * k)
                p.Color = mainC
                p.Material = Enum.Material.Neon
                prep(p)
                p.CFrame = anchorPart.CFrame * CFrame.new(math.cos(th) * R * k, 0, math.sin(th) * R * k) * CFrame.Angles(0, -th - math.pi / 2, 0)
                p.Parent = hm
                local w = Instance.new("WeldConstraint")
                w.Part0 = anchorPart
                w.Part1 = p
                w.Parent = p
            end
        elseif style == "Witch" then
            local R, H, N = 2.1, 2.5, 20
            disc("Main", 0.1, R * 2, 0.05, mainC, fabric)
            local step = H / N
            for i = 0, N - 1 do
                local t = i / N
                local r = 1.25 * (1 - t) ^ 0.9 + 0.1
                local bend = (t ^ 2.2) * 1.0
                disc(i % 2 == 0 and "Main" or "Alt", step * 1.4, r * 2, 0.1 + i * step + step * 0.5, i % 2 == 0 and mainC or altC, fabric, bend)
            end
            disc("Trim", 0.3, 2.62, 0.3, trimC, fabric)
        elseif style == "Wide Brim" then
            local R = 2.2
            disc("Main", 0.08, R * 2, 0.05, mainC, fabric)
            disc("Alt", 0.08, (R - 0.18) * 2, 0.11, altC, fabric)
            disc("Main", 1.05, 2.3, 0.12 + 0.525, mainC, fabric)
            disc("Alt", 0.07, 1.75, 0.12 + 1.05, altC, fabric)
            disc("Trim", 0.3, 2.42, 0.12 + 0.2, trimC, fabric)
        else
            local R, H, N = 2.35, 1.6, 18
            local step = H / N
            for i = 0, N - 1 do
                local t = i / N
                local r = R * (1 - t) ^ 1.25 + 0.14
                disc(i % 2 == 0 and "Main" or "Alt", step * 1.35, r * 2, 0.04 + i * step + step * 0.5, i % 2 == 0 and mainC or altC, fabric)
            end
            disc("Alt", 0.22, 0.32, 0.04 + H + 0.06, altC, fabric)
            disc("Trim", 0.07, (R + 0.2) * 2, 0.05, trimC, fabric)
        end

        if State.HatGlow then
            local hl = Instance.new("Highlight")
            hl.Adornee = hm
            hl.FillColor = glowC
            hl.OutlineColor = glowC
            hl.FillTransparency = 0.7
            hl.OutlineTransparency = 0
            hl.DepthMode = State.HatThrough and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
            hl.Parent = fxFolder
            rec.hl = hl
        end

        return rec
    end

    local function destroyRec(rec)
        pcall(function() rec.model:Destroy() end)
        if rec.hl then pcall(function() rec.hl:Destroy() end) end
    end

    local function sync()
        local want = {}
        if State.HatEnabled then
            for _, e in ipairs(fxModels(State.HatShow)) do want[e.model] = true end
        end
        local sig = signature()
        for m in pairs(want) do
            local rec = hats[m]
            local head = m:FindFirstChild("Head")
            if not rec or rec.sig ~= sig or not rec.model.Parent or rec.head ~= head then
                if rec then destroyRec(rec); hats[m] = nil end
                local nr = buildHat(m)
                if nr then
                    nr.sig = sig
                    hats[m] = nr
                end
            end
        end
        local stale = {}
        for m in pairs(hats) do
            if not want[m] or not m.Parent then stale[#stale + 1] = m end
        end
        for _, m in ipairs(stale) do
            destroyRec(hats[m])
            hats[m] = nil
        end
    end

    local function rainbowTick()
        local mainRb = State.HatColor == "Rainbow"
        local glowRb = State.HatGlow and State.HatGlowColor == "Rainbow"
        if not (mainRb or glowRb) then return end
        local c = paletteColor("Rainbow")
        local alt = c:Lerp(Color3.new(0, 0, 0), 0.18)
        for _, rec in pairs(hats) do
            if mainRb then
                for _, p in ipairs(rec.model:GetChildren()) do
                    if p:IsA("BasePart") then
                        if p.Name == "Main" then p.Color = c
                        elseif p.Name == "Alt" then p.Color = alt end
                    end
                end
            end
            if glowRb and rec.hl then
                rec.hl.FillColor = c
                rec.hl.OutlineColor = c
            end
        end
    end

    local function animate()
        local t = os.clock()
        for _, rec in pairs(hats) do
            if rec.weld and rec.weld.Parent then
                local bob = math.sin(t * 2.2 + rec.phase) * 0.07 * rec.k
                rec.weld.C0 = rec.baseC0
                    * CFrame.new(0, bob, 0)
                    * CFrame.Angles(math.sin(t * 1.3 + rec.phase) * 0.05, t * 0.8, math.cos(t * 1.1 + rec.phase) * 0.05)
            end
        end
    end

    function Hat.Request()
        if pending then return end
        pending = true
        task.delay(0.12, function()
            pending = false
            if not State.IsDestroyed then pcall(sync) end
        end)
    end

    function Hat.Clear()
        local keys = {}
        for m in pairs(hats) do keys[#keys + 1] = m end
        for _, m in ipairs(keys) do
            destroyRec(hats[m])
            hats[m] = nil
        end
    end

    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed or not State.HatEnabled then return end
        syncAcc = syncAcc + dt
        rbAcc = rbAcc + dt
        anAcc = anAcc + dt
        if syncAcc >= 0.5 then
            syncAcc = 0
            pcall(sync)
        end
        if rbAcc >= 0.1 then
            rbAcc = 0
            rainbowTick()
        end
        if anAcc >= 0.05 then
            anAcc = 0
            animate()
        end
    end))
end)

-- ═══════════════ FPS / PING HUD ═══════════════
safe("StatsHUD", function()
    local statsGui = Instance.new("ScreenGui")
    statsGui.Name = "manex_stats"
    statsGui.ResetOnSpawn = false
    statsGui.IgnoreGuiInset = true
    statsGui.DisplayOrder = 996
    mount(statsGui)

    local statsFrame = Instance.new("Frame")
    statsFrame.Size = UDim2.new(0, 150, 0, 26)
    statsFrame.Position = UDim2.new(0, 12, 0, 12)
    statsFrame.BackgroundColor3 = Theme.Bg
    statsFrame.BackgroundTransparency = 0.15
    statsFrame.BorderSizePixel = 0
    statsFrame.Active = true
    statsFrame.Visible = false
    statsFrame.Parent = statsGui
    Instance.new("UICorner", statsFrame).CornerRadius = UDim.new(0, 6)
    local statsStroke = Instance.new("UIStroke", statsFrame)
    statsStroke.Color = Theme.Accent
    statsStroke.Thickness = 1
    statsStroke.Transparency = 0.4

    local statsLabel = Instance.new("TextLabel")
    statsLabel.Size = UDim2.new(1, 0, 1, 0)
    statsLabel.BackgroundTransparency = 1
    statsLabel.TextColor3 = Theme.Text
    statsLabel.TextSize = 12
    statsLabel.Font = Enum.Font.GothamBold
    statsLabel.Text = "FPS -- | Ping --"
    statsLabel.Parent = statsFrame

    local dragging, dragStart, startPos
    statsFrame.InputBegan:Connect(function(input)
        if isPointer(input) then
            dragging = true; dragStart = input.Position; startPos = statsFrame.Position
        end
    end)
    statsFrame.InputEnded:Connect(function(input)
        if isPointer(input) then dragging = false end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and isMove(input) then
            local delta = input.Position - dragStart
            statsFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))

    local frames, acc = 0, 0
    track(RunService.RenderStepped:Connect(function(dt)
        if State.IsDestroyed then return end
        statsFrame.Visible = State.StatsEnabled
        if not State.StatsEnabled then return end
        frames = frames + 1
        acc = acc + dt
        if acc >= 0.5 then
            local fps = math.floor(frames / acc + 0.5)
            frames, acc = 0, 0
            local ping = "--"
            pcall(function()
                ping = tostring(math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)) .. "ms"
            end)
            statsLabel.Text = "FPS " .. fps .. " | Ping " .. ping
        end
    end))
end)

-- ═══════════════ FOLLOW / ORBIT ═══════════════
local orbitAngle = 0

local function findPlayerByName(q)
    q = (q or ""):lower()
    if q == "" then return nil end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and (p.Name:lower():sub(1, #q) == q or p.DisplayName:lower():sub(1, #q) == q) then
            return p
        end
    end
    return nil
end

local function nearestRoot(mode, maxDist)
    local me = getRoot()
    if not me then return nil end
    local wantP, wantN = modeFlags(mode)
    local best, bd = nil, maxDist or math.huge
    for _, t in ipairs(collectTargets(wantP, wantN)) do
        local r = t.model:FindFirstChild("HumanoidRootPart")
        local h = t.model:FindFirstChildOfClass("Humanoid")
        if r and h and h.Health > 0 then
            local d = (r.Position - me.Position).Magnitude
            if d < bd then best, bd = r, d end
        end
    end
    return best
end

local function placeAround(myRoot, tr, dt)
    local dist = State.TPFollowDist
    local pos
    if State.OrbitEnabled then
        orbitAngle = (orbitAngle + math.rad(State.OrbitSpeed) * dt) % (math.pi * 2)
        pos = tr.Position + Vector3.new(math.cos(orbitAngle) * dist, State.OrbitHeight, math.sin(orbitAngle) * dist)
    else
        pos = (tr.CFrame * CFrame.new(0, State.OrbitHeight, dist)).Position
    end
    local cf = CFrame.lookAt(pos, Vector3.new(tr.Position.X, pos.Y, tr.Position.Z))
    Stealth.Move(myRoot, cf, (pos - myRoot.Position).Magnitude)
    myRoot.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
end

-- ═══════════════ SPEED / JUMP / CAMERA FOV ═══════════════
local orig = {}
local origFov
local function restoreSpeed()
    local h = getHum()
    if h and orig.hum == h and orig.speed then h.WalkSpeed = orig.speed end
    orig.speed = nil
end
local function restoreJump()
    local h = getHum()
    if h and orig.hum == h and orig.jump then h.JumpPower = orig.jump end
    orig.jump = nil
end
local function restoreFov()
    local cam = Workspace.CurrentCamera
    if cam and origFov then cam.FieldOfView = origFov end
    origFov = nil
end

safe("Movement", function()
    local desyncAcc = 0
    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end
        local h, r = getHum(), getRoot()
        if not (h and r) then return end

        if orig.hum ~= h then orig = {hum = h} end

        if State.SpeedEnabled then
            orig.speed = orig.speed or h.WalkSpeed
            if not State.BhopEnabled then h.WalkSpeed = State.SpeedValue end
        end
        if State.JumpEnabled then
            orig.jump = orig.jump or h.JumpPower
            h.UseJumpPower = true
            h.JumpPower = State.JumpValue
        end

        Bhop.Tick(dt)

        if State.TPFollowEnabled then
            if State.FollowMode == "Name" then
                local p = findPlayerByName(State.NameLoopTarget)
                local tr = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if tr then placeAround(r, tr, dt) end
            else
                local tr = nearestRoot(State.FollowMode, State.Range)
                if tr then placeAround(r, tr, dt) end
            end
        end

        if State.AntiDesync and not State.FlyEnabled then
            desyncAcc = desyncAcc + dt
            if desyncAcc >= 0.5 then
                desyncAcc = 0
                if r.Anchored then r.Anchored = false end
                if h.PlatformStand then h.PlatformStand = false end
            end
        end

        if State.LightEnabled then Light.Apply() end
    end))

    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed or not State.FOVEnabled then return end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        origFov = origFov or cam.FieldOfView
        cam.FieldOfView = State.FOVValue
    end))
end)

-- ═══════════════ AUTO DODGE (Slide = eased glide with per-frame wall check) ═══════════════
safe("Dodge", function()
    local lastDodge = -10
    local boundHum, hpConn, lastHp
    local slide
    local dashDir, dashUntil, dashSpeed = nil, 0, 0
    local handleTrack = {}
    local cached = {}
    local cacheAcc, scanAcc = 0, 0

    local overlap = OverlapParams.new()
    overlap.FilterType = Enum.RaycastFilterType.Exclude
    overlap.MaxParts = 80
    local moveRay = RaycastParams.new()
    moveRay.FilterType = Enum.RaycastFilterType.Exclude
    moveRay.IgnoreWater = true

    local function flags()
        local d = State.DodgeDetect
        return d == "All" or d == "Attacks", d == "All" or d == "Projectiles", d == "All" or d == "On Hit"
    end

    local ATTACK_WORDS = {"attack", "slash", "swing", "strike", "punch", "stab", "slice", "combo",
        "kick", "lunge", "smash", "shoot", "fire", "cast", "skill", "m1", "hit"}
    local IGNORE_WORDS = {"idle", "walk", "run", "jump", "fall", "climb", "swim", "sit", "death",
        "hurt", "damage", "react", "stun", "emote", "dance", "wave", "point", "cheer", "laugh", "toolnone"}

    local function animThreat(m, hasTool)
        local hum = m:FindFirstChildOfClass("Humanoid")
        local animator = hum and hum:FindFirstChildOfClass("Animator")
        if not animator then return false end
        for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
            local name = string.lower((tr.Animation and tr.Animation.Name) or tr.Name or "")
            local ignored = false
            for _, w in ipairs(IGNORE_WORDS) do
                if string.find(name, w, 1, true) then ignored = true; break end
            end
            if not ignored then
                local nameHit = false
                for _, w in ipairs(ATTACK_WORDS) do
                    if string.find(name, w, 1, true) then nameHit = true; break end
                end
                local pv = tr.Priority.Value
                local isAction = pv >= Enum.AnimationPriority.Action.Value and pv < Enum.AnimationPriority.Core.Value
                if (nameHit or (isAction and hasTool)) and tr.TimePosition < math.max(0.35, tr.Length * 0.5) then
                    return true
                end
            end
        end
        return false
    end

    local function pickDirection(root, threatDir, pref)
        local flat = Vector3.new(threatDir.X, 0, threatDir.Z)
        if flat.Magnitude < 0.01 then flat = root.CFrame.LookVector end
        flat = flat.Unit
        local side = Vector3.new(-flat.Z, 0, flat.X)
        if math.random() < 0.5 then side = -side end
        local back = -flat

        local cands = {}
        if pref then cands[#cands + 1] = pref end
        cands[#cands + 1] = side
        cands[#cands + 1] = -side
        cands[#cands + 1] = (back + side).Unit
        cands[#cands + 1] = (back - side).Unit
        cands[#cands + 1] = back

        moveRay.FilterDescendantsInstances = {LocalPlayer.Character}
        local origin = root.Position
        for _, dir in ipairs(cands) do
            local d = State.DodgeDistance
            for _ = 1, 2 do
                local hit = Workspace:Raycast(origin, dir * (d + 1.5), moveRay)
                if not hit then
                    local dest = origin + dir * d
                    if State.FlyEnabled then return dir, d, dest end
                    local floor = Workspace:Raycast(dest + Vector3.new(0, 2, 0), Vector3.new(0, -16, 0), moveRay)
                    if floor then return dir, d, dest end
                end
                d = d * 0.55
            end
        end
        return nil
    end

    local function doDodge(threatDir, pref, force)
        local root = getRoot()
        if not root then return false end
        if slide then return false end
        local now = os.clock()
        local cd = State.DodgeCooldown / 10
        if force then cd = math.min(cd, 0.08) end
        if now - lastDodge < cd then return false end

        local dir, d, dest = pickDirection(root, threatDir, pref)
        if not dir then return false end

        local style = State.DodgeStyle
        if style == "Dash" then
            dashDir = dir
            dashSpeed = d / 0.12
            dashUntil = now + 0.12
        elseif style == "Blink" then
            local rot = root.CFrame - root.CFrame.Position
            root.CFrame = CFrame.new(dest) * rot
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
        else
            slide = {
                from = root.Position,
                to = Vector3.new(dest.X, root.Position.Y, dest.Z),
                t0 = now,
                dur = math.max(Stealth.JitterDuration(State.DodgeTime / 100), 0.06),
            }
        end
        lastDodge = now
        return true
    end

    local function stepSlide(dt, now)
        local r = getRoot()
        if not r then slide = nil; return end
        local a = math.clamp((now - slide.t0) / slide.dur, 0, 1)
        local e = 1 - (1 - a) ^ 3
        local lerped = slide.from:Lerp(slide.to, e)
        local cur = r.Position
        local nextPos = Vector3.new(lerped.X, cur.Y, lerped.Z)
        local step = nextPos - cur
        if step.Magnitude > 0.01 then
            moveRay.FilterDescendantsInstances = {LocalPlayer.Character}
            local hit = Workspace:Raycast(cur, step.Unit * (step.Magnitude + 1.2), moveRay)
            if hit then
                slide = nil
                local v = r.AssemblyLinearVelocity
                r.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
                return
            end
        end
        local rot = r.CFrame - r.CFrame.Position
        r.CFrame = CFrame.new(nextPos) * rot
        local v = r.AssemblyLinearVelocity
        r.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
        if a >= 1 then slide = nil end
    end

    local function refreshCache(root)
        cached = {}
        local wantP, wantN = modeFlags(State.DodgeTarget)
        local maxD = State.DodgeRange * 2.5
        local seen = {}
        for _, t in ipairs(collectTargets(wantP, wantN)) do
            local m = t.model
            local r = m:FindFirstChild("HumanoidRootPart")
            local h = m:FindFirstChildOfClass("Humanoid")
            if r and h and h.Health > 0 and (r.Position - root.Position).Magnitude <= maxD then
                cached[#cached + 1] = {model = m, root = r}
                seen[m] = true
            end
        end
        local stale = {}
        for m in pairs(handleTrack) do
            if not seen[m] then stale[#stale + 1] = m end
        end
        for _, m in ipairs(stale) do handleTrack[m] = nil end
    end

    local function scanEnemies(root, now)
        local range = State.DodgeRange
        local sens = State.DodgeSens
        local swingThresh = 34 - sens * 2.2
        local rushThresh = 22 - sens * 1.2
        for _, c in ipairs(cached) do
            local m, er = c.model, c.root
            if m.Parent and er.Parent then
                local offset = er.Position - root.Position
                local dist = offset.Magnitude
                if dist <= range and dist > 0.1 then
                    local dirToMe = -offset / dist
                    local facing = er.CFrame.LookVector:Dot(dirToMe)
                    local tool = m:FindFirstChildOfClass("Tool")
                    local threat = false

                    if facing > 0.1 and animThreat(m, tool ~= nil) then
                        threat = true
                    end

                    if not threat and tool then
                        local handle = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
                        if handle then
                            local rec = handleTrack[m]
                            if rec then
                                local dtp = now - rec.t
                                if dtp > 0.005 and dtp < 0.3 then
                                    local hv = (handle.Position - rec.pos) / dtp
                                    local rel = (hv - er.AssemblyLinearVelocity).Magnitude
                                    if rel > swingThresh and facing > 0
                                        and (handle.Position - root.Position).Magnitude <= range then
                                        threat = true
                                    end
                                end
                                rec.pos = handle.Position
                                rec.t = now
                            else
                                handleTrack[m] = {pos = handle.Position, t = now}
                            end
                        end
                    end

                    if not threat and facing > 0.5 and dist < range * 0.7 then
                        local closing = er.AssemblyLinearVelocity:Dot(dirToMe)
                        if closing > rushThresh then threat = true end
                    end

                    if threat then return offset end
                end
            end
        end
        return nil
    end

    local function scanProjectiles(root)
        local radius = State.DodgeRange * 2
        overlap.FilterDescendantsInstances = {LocalPlayer.Character}
        local parts = Workspace:GetPartBoundsInRadius(root.Position, radius, overlap)
        local minSpeed = math.max(12, 40 - State.DodgeSens * 3)
        local horizon = 0.7 + State.DodgeSens * 0.05
        for _, p in ipairs(parts) do
            if not p.Anchored then
                local vel = p.AssemblyLinearVelocity
                if vel.Magnitude > minSpeed then
                    local owner = p:FindFirstAncestorOfClass("Model")
                    if not (owner and owner:FindFirstChildOfClass("Humanoid")) then
                        local rel = p.Position - root.Position
                        local vv = vel:Dot(vel)
                        local t = -rel:Dot(vel) / vv
                        if t > 0 and t < horizon then
                            local closest = rel + vel * t
                            local hitR = 3.2 + math.max(p.Size.X, p.Size.Y, p.Size.Z) * 0.5
                            if closest.Magnitude < hitR then
                                local flatV = Vector3.new(vel.X, 0, vel.Z)
                                local pref = nil
                                if flatV.Magnitude > 0.1 then
                                    local perp = Vector3.new(-flatV.Z, 0, flatV.X).Unit
                                    local sgn = closest:Dot(perp) >= 0 and -1 or 1
                                    pref = perp * sgn
                                end
                                return rel, pref
                            end
                        end
                    end
                end
            end
        end
        return nil
    end

    local function bindHealth()
        local h = getHum()
        if h == boundHum then return end
        if hpConn then hpConn:Disconnect(); hpConn = nil end
        boundHum = h
        if not h then return end
        lastHp = h.Health
        hpConn = h.HealthChanged:Connect(function(newHp)
            local dropped = lastHp and newHp < lastHp
            lastHp = newHp
            local _, _, onHit = flags()
            if dropped and State.DodgeEnabled and onHit and not State.IsDestroyed then
                local me = getRoot()
                local tr = nearestRoot(State.DodgeTarget, State.DodgeRange * 2)
                if me then
                    doDodge(tr and (tr.Position - me.Position) or me.CFrame.LookVector, nil, true)
                end
            end
        end)
    end

    function Dodge.Cleanup()
        if hpConn then hpConn:Disconnect(); hpConn = nil end
        boundHum = nil
        dashDir = nil
        slide = nil
    end

    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end
        local now = os.clock()

        if slide then stepSlide(dt, now) end

        if dashDir then
            if now < dashUntil then
                local r = getRoot()
                if r then
                    local v = r.AssemblyLinearVelocity
                    r.AssemblyLinearVelocity = Vector3.new(dashDir.X * dashSpeed, v.Y, dashDir.Z * dashSpeed)
                end
            else
                dashDir = nil
            end
        end

        if not State.DodgeEnabled then return end
        bindHealth()
        local root, hum = getRoot(), getHum()
        if not (root and hum) or hum.Health <= 0 then return end

        local attacksOn, projOn = flags()

        cacheAcc = cacheAcc + dt
        if cacheAcc >= 0.1 then
            cacheAcc = 0
            if attacksOn then refreshCache(root) end
        end

        scanAcc = scanAcc + dt
        if scanAcc < 0.025 then return end
        scanAcc = 0
        if slide or now - lastDodge < State.DodgeCooldown / 10 then return end

        if attacksOn then
            local dirT = scanEnemies(root, now)
            if dirT then
                doDodge(dirT, nil, false)
                return
            end
        end
        if projOn then
            local dirT, pref = scanProjectiles(root)
            if dirT then doDodge(dirT, pref, false) end
        end
    end))
end)
-- ═══════════════ FPS UNLOCK + SMOOTH FPS ═══════════════
local FPSCfg = {Cap = 240, Level = "Medium"}
local function noopf() end
local FPS = {
    SetUnlock = noopf, RefreshCap = noopf,
    SetSmooth = noopf, RefreshSmooth = noopf, Cleanup = noopf,
    Status = function() return "module not loaded" end,
    SmoothStatus = function() return "module not loaded" end,
}

safe("FPS", function()
    local canCap = type(setfpscap) == "function"
    local origCap = 60
    if type(getfpscap) == "function" then
        local ok, v = pcall(getfpscap)
        if ok and type(v) == "number" and v > 0 then origCap = v end
    end

    -- live FPS counter
    local live, frames, acc = 0, 0, 0
    track(RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        acc = acc + dt
        if acc >= 0.5 then
            live = math.floor(frames / acc + 0.5)
            frames, acc = 0, 0
        end
    end))

    -- ===== UNLOCK =====
    local unlockOn = false
    local function applyCap()
        if canCap then pcall(setfpscap, FPSCfg.Cap) end
    end

    function FPS.SetUnlock(on)
        unlockOn = on
        if not canCap then return end
        if on then applyCap() else pcall(setfpscap, origCap) end
    end

    function FPS.RefreshCap()
        if unlockOn then applyCap() end
    end

    task.spawn(function()
        while not State.IsDestroyed do
            task.wait(3)
            if unlockOn then applyCap() end
        end
    end)

    function FPS.Status()
        local s
        if not canCap then
            s = "Unlock: this executor has no setfpscap"
        elseif unlockOn then
            s = "Cap set to " .. FPSCfg.Cap
        else
            s = "Cap: default"
        end
        return s .. " | Live " .. live .. " FPS"
    end

    -- ===== SMOOTH FPS =====
    local QUALITY = {Enum.QualityLevel.Level05, Enum.QualityLevel.Level03, Enum.QualityLevel.Level01}
    local active, scanning = false, false
    local gen = 0
    local conn
    local savedInst = setmetatable({}, {__mode = "k"})
    local savedLight, savedQuality, savedTerrain

    local function rank()
        local l = FPSCfg.Level
        if l == "Light" then return 1 end
        if l == "Medium" then return 2 end
        return 3
    end

    local function remember(o, prop)
        local rec = savedInst[o]
        if not rec then
            rec = {}
            savedInst[o] = rec
        end
        if rec[prop] == nil then rec[prop] = o[prop] end
    end

    local function skip(o)
        if o:IsDescendantOf(particlesFolder) then return true end
        local p = o.Parent
        if p and p.Name == "manex_star_att" then return true end
        return o:FindFirstAncestor("manex_hat") ~= nil
    end

    local function process(o, r)
        if o:IsA("Terrain") or skip(o) then return end
        if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam")
            or o:IsA("Fire") or o:IsA("Smoke") or o:IsA("Sparkles") then
            if r >= 2 then
                remember(o, "Enabled")
                o.Enabled = false
            end
        elseif o:IsA("BasePart") then
            if r >= 2 then
                remember(o, "CastShadow")
                o.CastShadow = false
            end
            if r >= 3 then
                remember(o, "Material")
                o.Material = Enum.Material.SmoothPlastic
                remember(o, "Reflectance")
                o.Reflectance = 0
            end
        elseif (o:IsA("Decal") or o:IsA("Texture")) and r >= 3 then
            remember(o, "Transparency")
            o.Transparency = 1
        end
    end

    local function applyLighting()
        local r = rank()
        if not savedLight then
            savedLight = {GlobalShadows = Lighting.GlobalShadows}
            pcall(function() savedQuality = settings().Rendering.QualityLevel end)
            local t = Workspace:FindFirstChildOfClass("Terrain")
            if t then
                savedTerrain = {}
                for _, p in ipairs({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance"}) do
                    pcall(function() savedTerrain[p] = t[p] end)
                end
            end
        end
        pcall(function() Lighting.GlobalShadows = false end)
        pcall(function() settings().Rendering.QualityLevel = QUALITY[r] end)
        for _, e in ipairs(Lighting:GetChildren()) do
            if e.Name ~= "manex_blur" and (e:IsA("BloomEffect") or e:IsA("BlurEffect")
                or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect")) then
                pcall(function()
                    remember(e, "Enabled")
                    e.Enabled = false
                end)
            end
        end
        if r >= 2 then
            local t = Workspace:FindFirstChildOfClass("Terrain")
            if t then
                pcall(function()
                    t.WaterWaveSize = 0
                    t.WaterWaveSpeed = 0
                    t.WaterReflectance = 0
                end)
            end
        end
    end

    local function restoreLighting()
        if savedLight then
            pcall(function() Lighting.GlobalShadows = savedLight.GlobalShadows end)
            savedLight = nil
        end
        if savedQuality then
            pcall(function() settings().Rendering.QualityLevel = savedQuality end)
            savedQuality = nil
        end
        if savedTerrain then
            local t = Workspace:FindFirstChildOfClass("Terrain")
            if t then
                for p, v in pairs(savedTerrain) do
                    pcall(function() t[p] = v end)
                end
            end
            savedTerrain = nil
        end
    end

    local function restoreInst()
        for o, rec in pairs(savedInst) do
            if o.Parent then
                for prop, v in pairs(rec) do
                    pcall(function() o[prop] = v end)
                end
-- ═══════════════ FPS UNLOCK + SMOOTH FPS (restore-safe) ═══════════════
local FPSCfg = {Cap = 240, Level = "Medium"}
local function noopf() end
local FPS = {
    SetUnlock = noopf, RefreshCap = noopf,
    SetSmooth = noopf, RefreshSmooth = noopf, ForceRestore = noopf, Cleanup = noopf,
    Status = function() return "module not loaded" end,
    SmoothStatus = function() return "module not loaded" end,
}

safe("FPS", function()
    local CollectionService = game:GetService("CollectionService")
    local TAG, PREFIX = "manex_fps", "mxo_"
    local PROPS = {"Enabled", "CastShadow", "Material", "Reflectance", "Transparency"}

    local canCap = type(setfpscap) == "function"
    local origCap = 60
    if type(getfpscap) == "function" then
        local ok, v = pcall(getfpscap)
        if ok and type(v) == "number" and v > 0 then origCap = v end
    end

    -- live FPS counter
    local live, frames, acc = 0, 0, 0
    track(RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        acc = acc + dt
        if acc >= 0.5 then
            live = math.floor(frames / acc + 0.5)
            frames, acc = 0, 0
        end
    end))

    -- ===== UNLOCK =====
    local unlockOn = false
    local function applyCap()
        if canCap then pcall(setfpscap, FPSCfg.Cap) end
    end

    function FPS.SetUnlock(on)
        unlockOn = on
        if not canCap then return end
        if on then applyCap() else pcall(setfpscap, origCap) end
    end

    function FPS.RefreshCap()
        if unlockOn then applyCap() end
    end

    task.spawn(function()
        while not State.IsDestroyed do
            task.wait(3)
            if unlockOn then applyCap() end
        end
    end)

    function FPS.Status()
        local s
        if not canCap then
            s = "Unlock: this executor has no setfpscap"
        elseif unlockOn then
            s = "Cap set to " .. FPSCfg.Cap
        else
            s = "Cap: default"
        end
        return s .. " | Live " .. live .. " FPS"
    end

    -- ===== SMOOTH FPS =====
    -- Every original value is stored on the object itself (attribute) and the object is
    -- tagged. Any later run of the script can find the tag and restore the real original.
    local QUALITY = {Enum.QualityLevel.Level05, Enum.QualityLevel.Level03, Enum.QualityLevel.Level01}
    local active, scanning, restoring = false, false, false
    local gen = 0
    local conn
    local lastRestored = 0

    local function rank()
        local l = FPSCfg.Level
        if l == "Light" then return 1 end
        if l == "Medium" then return 2 end
        return 3
    end

    local function remember(o, prop)
        local name = PREFIX .. prop
        if o:GetAttribute(name) == nil then
            local v = o[prop]
            if prop == "Material" then v = v.Value end
            o:SetAttribute(name, v)
        end
        CollectionService:AddTag(o, TAG)
    end

    local function restoreInst(o)
        local n = 0
        for _, prop in ipairs(PROPS) do
            local name = PREFIX .. prop
            local v = o:GetAttribute(name)
            if v ~= nil then
                local ok = pcall(function()
                    if prop == "Material" then
                        o.Material = Enum.Material:FromValue(v) or Enum.Material.Plastic
                    else
                        o[prop] = v
                    end
                end)
                o:SetAttribute(name, nil)
                if ok then n = n + 1 end
            end
        end
        CollectionService:RemoveTag(o, TAG)
        return n
    end

    local function skip(o)
        if o:IsDescendantOf(particlesFolder) then return true end
        local p = o.Parent
        if p and p.Name == "manex_star_att" then return true end
        return o:FindFirstAncestor("manex_hat") ~= nil
    end

    local function process(o, r)
        if o:IsA("Terrain") or skip(o) then return end
        if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam")
            or o:IsA("Fire") or o:IsA("Smoke") or o:IsA("Sparkles") then
            if r >= 2 then
                remember(o, "Enabled")
                o.Enabled = false
            end
        elseif o:IsA("BasePart") then
            if r >= 2 then
                remember(o, "CastShadow")
                o.CastShadow = false
            end
            if r >= 3 then
                remember(o, "Material")
                o.Material = Enum.Material.SmoothPlastic
                remember(o, "Reflectance")
                o.Reflectance = 0
            end
        elseif (o:IsA("Decal") or o:IsA("Texture")) and r >= 3 then
            remember(o, "Transparency")
            o.Transparency = 1
        end
    end

    local TERRAIN_PROPS = {"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance"}

    local function applyLighting()
        local r = rank()
        if Lighting:GetAttribute(PREFIX .. "GlobalShadows") == nil then
            Lighting:SetAttribute(PREFIX .. "GlobalShadows", Lighting.GlobalShadows)
        end
        if Lighting:GetAttribute(PREFIX .. "Quality") == nil then
            local ok, q = pcall(function() return settings().Rendering.QualityLevel end)
            if ok and q then Lighting:SetAttribute(PREFIX .. "Quality", q.Value) end
        end
        pcall(function() Lighting.GlobalShadows = false end)
        pcall(function() settings().Rendering.QualityLevel = QUALITY[r] end)
        for _, e in ipairs(Lighting:GetChildren()) do
            if e.Name ~= "manex_blur" and (e:IsA("BloomEffect") or e:IsA("BlurEffect")
                or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect")) then
                pcall(function()
                    remember(e, "Enabled")
                    e.Enabled = false
                end)
            end
        end
        if r >= 2 then
            local t = Workspace:FindFirstChildOfClass("Terrain")
            if t then
                for _, p in ipairs(TERRAIN_PROPS) do
                    pcall(function()
                        if t:GetAttribute(PREFIX .. p) == nil then
                            t:SetAttribute(PREFIX .. p, t[p])
                        end
                        t[p] = 0
                    end)
                end
            end
        end
    end

    local function restoreLighting(force)
        local hadQuality = Lighting:GetAttribute(PREFIX .. "Quality") ~= nil

        local gs = Lighting:GetAttribute(PREFIX .. "GlobalShadows")
        if gs ~= nil then
            pcall(function() Lighting.GlobalShadows = gs end)
            Lighting:SetAttribute(PREFIX .. "GlobalShadows", nil)
        end

        local q = Lighting:GetAttribute(PREFIX .. "Quality")
        if q ~= nil then
            local item = Enum.QualityLevel:FromValue(q)
            if item then
                pcall(function() settings().Rendering.QualityLevel = item end)
            end
            Lighting:SetAttribute(PREFIX .. "Quality", nil)
        elseif force and not hadQuality then
            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic end)
        end

        local t = Workspace:FindFirstChildOfClass("Terrain")
        if t then
            for _, p in ipairs(TERRAIN_PROPS) do
                local v = t:GetAttribute(PREFIX .. p)
                if v ~= nil then
                    pcall(function() t[p] = v end)
                    t:SetAttribute(PREFIX .. p, nil)
                end
            end
        end
    end

    local function restoreAll(force)
        restoring = true
        local count = 0
        local list = CollectionService:GetTagged(TAG)
        for i, o in ipairs(list) do
            count = count + restoreInst(o)
            if i % 400 == 0 then task.wait() end
        end
        restoreLighting(force)
        lastRestored = count
        restoring = false
    end

    local function scan(myGen)
        local r = rank()
        if r < 2 then return end
        local n = 0
        for _, o in ipairs(Workspace:GetDescendants()) do
            if myGen ~= gen or not active or State.IsDestroyed then return end
            pcall(process, o, r)
            n = n + 1
            if n % 250 == 0 then task.wait() end
        end
    end

    local function stopTracking()
        gen = gen + 1
        active = false
        scanning = false
        if conn then
            conn:Disconnect()
            conn = nil
        end
    end

    function FPS.SetSmooth(on)
        if on then
            gen = gen + 1
            local g = gen
            active = true
            task.spawn(function()
                while restoring and g == gen do task.wait(0.05) end
                if g ~= gen or not active then return end
                applyLighting()
                if conn then conn:Disconnect() end
                conn = Workspace.DescendantAdded:Connect(function(d)
                    if active and rank() >= 2 then pcall(process, d, rank()) end
                end)
                scanning = true
                scan(g)
                if g == gen then scanning = false end
            end)
        else
            stopTracking()
            task.spawn(restoreAll, false)
        end
    end

    function FPS.RefreshSmooth()
        if active then
            FPS.SetSmooth(false)
            FPS.SetSmooth(true)
        end
    end

    function FPS.ForceRestore()
        stopTracking()
        task.spawn(function()
            while restoring do task.wait(0.05) end
            restoreAll(true)
        end)
    end

    function FPS.SmoothStatus()
        if restoring then return "Restoring textures and effects..." end
        if not active then
            if lastRestored > 0 then
                return "Smooth FPS off | restored " .. lastRestored .. " items"
            end
            return "Smooth FPS off"
        end
        return (scanning and "Optimizing..." or "Applied") .. " (" .. FPSCfg.Level .. ") | Live " .. live .. " FPS"
    end

    function FPS.Cleanup()
        stopTracking()
        task.spawn(restoreAll, false)
        if canCap and unlockOn then pcall(setfpscap, origCap) end
    end

    -- recover anything left over from an earlier run of this script
    task.spawn(function()
        task.wait(1.5)
        if not State.IsDestroyed and not active then restoreAll(false) end
    end)
end)

-- ═══════════════ UI BUILDER (collapsible cards, search, status dots) ═══════════════
local success, err = pcall(function()
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "manex_premium_042"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.IgnoreGuiInset = true
    ScreenGui.DisplayOrder = 999
    mount(ScreenGui)

    local Main = Instance.new("Frame")
    Main.AnchorPoint = Vector2.new(0.5, 0.5)
    Main.Size = UDim2.new(0, 860, 0, 480)
    Main.Position = UDim2.new(0.5, 0, 0.5, 0)
    Main.BackgroundColor3 = Theme.Bg
    Main.BorderSizePixel = 0
    Main.Active = true
    Main.ClipsDescendants = true
    Main.Parent = ScreenGui
    Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)
    local mainStroke = Instance.new("UIStroke", Main)
    mainStroke.Color = Theme.Accent; mainStroke.Thickness = 1.5; mainStroke.Transparency = 0.5

    local maximized = false
    local function applySize()
        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local w, h
        if maximized then
            w, h = vp.X - 24, vp.Y - 24
        else
            w, h = math.min(860, vp.X - 40), math.min(480, vp.Y - 40)
        end
        Main.Size = UDim2.new(0, math.max(w, 320), 0, math.max(h, 240))
        Main.Position = UDim2.new(0.5, 0, 0.5, 0)
    end
    applySize()

    local Header = Instance.new("Frame")
    Header.Size = UDim2.new(1, 0, 0, 50)
    Header.BackgroundColor3 = Theme.Panel
    Header.BorderSizePixel = 0
    Header.Parent = Main
    Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 12)
    local headerFix = Instance.new("Frame", Header)
    headerFix.Size = UDim2.new(1, 0, 0, 20); headerFix.Position = UDim2.new(0, 0, 1, -20)
    headerFix.BackgroundColor3 = Theme.Panel; headerFix.BorderSizePixel = 0
    local headerLine = Instance.new("Frame", Header)
    headerLine.Size = UDim2.new(1, 0, 0, 2); headerLine.Position = UDim2.new(0, 0, 1, -2)
    headerLine.BackgroundColor3 = Theme.Accent; headerLine.BorderSizePixel = 0
    headerLine.BackgroundTransparency = 0.3

    local Title = Instance.new("TextLabel")
    Title.Size = UDim2.new(1, -150, 1, 0)
    Title.Position = UDim2.new(0, 20, 0, 0)
    Title.BackgroundTransparency = 1
    Title.Text = "manex <font color='#8250FF'>Premium</font>"
    Title.RichText = true
    Title.TextColor3 = Theme.Text
    Title.TextSize = 16
    Title.Font = Enum.Font.GothamBold
    Title.TextXAlignment = Enum.TextXAlignment.Left
    Title.Parent = Header

    local function headerButton(text, xOffset, color, textColor, textSize)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 28, 0, 28)
        b.Position = UDim2.new(1, xOffset, 0.5, -14)
        b.BackgroundColor3 = color
        b.Text = text
        b.TextColor3 = textColor
        b.TextSize = textSize
        b.Font = Enum.Font.GothamBold
        b.BorderSizePixel = 0
        b.Parent = Header
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end
    local MaxBtn = headerButton("[]", -105, Theme.Item, Theme.Text, 13)
    local CloseBtn = headerButton("-", -70, Theme.Item, Theme.Text, 18)
    local DestroyBtn = headerButton("X", -35, Color3.fromRGB(220, 60, 60), Color3.fromRGB(255, 255, 255), 14)

    MaxBtn.MouseButton1Click:Connect(function()
        maximized = not maximized
        applySize()
    end)

    -- Floating minimize square (48x48)
    local FloatingIcon = Instance.new("TextButton")
    FloatingIcon.Name = "MinimizeBtn"
    FloatingIcon.Size = UDim2.new(0, 48, 0, 48)
    FloatingIcon.Position = UDim2.new(0, 20, 1, -85)
    FloatingIcon.BackgroundColor3 = Theme.Bg
    FloatingIcon.Text = "MENU"
    FloatingIcon.TextColor3 = Theme.Accent
    FloatingIcon.TextSize = 11
    FloatingIcon.TextWrapped = false
    FloatingIcon.Font = Enum.Font.GothamBold
    FloatingIcon.BorderSizePixel = 0
    FloatingIcon.AutoButtonColor = false
    FloatingIcon.Visible = false
    FloatingIcon.Parent = ScreenGui
    Instance.new("UICorner", FloatingIcon).CornerRadius = UDim.new(0, 8)
    local iconStroke = Instance.new("UIStroke", FloatingIcon)
    iconStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    iconStroke.Color = Theme.Accent; iconStroke.Thickness = 2
    local iconGlow = Instance.new("UIStroke", FloatingIcon)
    iconGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    iconGlow.Color = Theme.Accent; iconGlow.Thickness = 4; iconGlow.Transparency = 0.7

    local function setMinimized(min)
        State.IsMinimized = min
        Main.Visible = not min
        FloatingIcon.Visible = min
    end

    local iconDragging, iconDragStart, iconStartPos, iconMoved = false, nil, nil, 0
    FloatingIcon.InputBegan:Connect(function(input)
        if isPointer(input) then
            iconDragging = true; iconMoved = 0
            iconDragStart = input.Position; iconStartPos = FloatingIcon.Position
        end
    end)
    FloatingIcon.InputEnded:Connect(function(input)
        if isPointer(input) and iconDragging then
            iconDragging = false
            if iconMoved < 6 then setMinimized(false) end
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if iconDragging and isMove(input) then
            local delta = input.Position - iconDragStart
            iconMoved = math.max(iconMoved, delta.Magnitude)
            FloatingIcon.Position = UDim2.new(iconStartPos.X.Scale, iconStartPos.X.Offset + delta.X, iconStartPos.Y.Scale, iconStartPos.Y.Offset + delta.Y)
        end
    end))

    CloseBtn.MouseButton1Click:Connect(function() setMinimized(true) end)
    track(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or State.IsDestroyed then return end
        if input.KeyCode == Enum.KeyCode.RightControl then setMinimized(not State.IsMinimized) end
    end))

    -- Drag main window
    local dragging, dragStart, startPos
    Header.InputBegan:Connect(function(input)
        if isPointer(input) then
            dragging = true; dragStart = input.Position; startPos = Main.Position
        end
    end)
    Header.InputEnded:Connect(function(input)
        if isPointer(input) then dragging = false end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and isMove(input) then
            local delta = input.Position - dragStart
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))

    -- Sidebar
    local Sidebar = Instance.new("Frame")
    Sidebar.Size = UDim2.new(0, 160, 1, -50)
    Sidebar.Position = UDim2.new(0, 0, 0, 50)
    Sidebar.BackgroundColor3 = Theme.Panel
    Sidebar.BorderSizePixel = 0
    Sidebar.Parent = Main
    local sideLayout = Instance.new("UIListLayout", Sidebar)
    sideLayout.Padding = UDim.new(0, 6)
    sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sideLayout.VerticalAlignment = Enum.VerticalAlignment.Top
    sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
    local sidePad = Instance.new("UIPadding", Sidebar)
    sidePad.PaddingTop = UDim.new(0, 10)

    local SearchBox = Instance.new("TextBox")
    SearchBox.LayoutOrder = 0
    SearchBox.Size = UDim2.new(1, -20, 0, 30)
    SearchBox.BackgroundColor3 = Theme.Item
    SearchBox.TextColor3 = Theme.Text
    SearchBox.PlaceholderText = "Search features..."
    SearchBox.PlaceholderColor3 = Theme.TextDim
    SearchBox.Text = ""
    SearchBox.TextSize = 12
    SearchBox.Font = Enum.Font.Gotham
    SearchBox.ClearTextOnFocus = false
    SearchBox.BorderSizePixel = 0
    SearchBox.Parent = Sidebar
    Instance.new("UICorner", SearchBox).CornerRadius = UDim.new(0, 6)

    local ContentArea = Instance.new("Frame")
    ContentArea.Size = UDim2.new(1, -170, 1, -65)
    ContentArea.Position = UDim2.new(0, 165, 0, 55)
    ContentArea.BackgroundTransparency = 1
    ContentArea.Parent = Main

    -- LayoutOrder helper (items keep the order they were added in)
    local orderCounter = setmetatable({}, {__mode = "k"})
    local function place(parent, obj)
        orderCounter[parent] = (orderCounter[parent] or 0) + 1
        obj.LayoutOrder = orderCounter[parent]
        obj.Parent = parent
        return obj
    end

    local function makePageScroll(parentFrame)
        local sc = Instance.new("ScrollingFrame")
        sc.Size = UDim2.new(1, 0, 1, 0)
        sc.BackgroundTransparency = 1
        sc.BorderSizePixel = 0
        sc.ScrollBarThickness = 3
        sc.ScrollBarImageColor3 = Theme.Accent
        sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
        sc.CanvasSize = UDim2.new(0, 0, 0, 0)
        sc.Parent = parentFrame
        local pl = Instance.new("UIListLayout", sc)
        pl.Padding = UDim.new(0, 10)
        pl.SortOrder = Enum.SortOrder.LayoutOrder
        local pp = Instance.new("UIPadding", sc)
        pp.PaddingRight = UDim.new(0, 10)
        pp.PaddingBottom = UDim.new(0, 12)
        return sc
    end

    -- Tabs
    local tabs = {}
    local activeTab = 1
    local function showTab(i)
        activeTab = i
        for idx, t in ipairs(tabs) do
            local on = idx == i
            t.page.Visible = on
            t.btn.TextColor3 = on and Theme.Text or Theme.TextDim
            t.ind.Visible = on
        end
    end

    local function CreateTab(name, iconText)
        local tabBtn = Instance.new("TextButton")
        tabBtn.LayoutOrder = #tabs + 1
        tabBtn.Size = UDim2.new(1, -20, 0, 36)
        tabBtn.BackgroundColor3 = Theme.Item
        tabBtn.Text = "  " .. iconText .. "   " .. name
        tabBtn.TextColor3 = Theme.TextDim
        tabBtn.TextSize = 13
        tabBtn.Font = Enum.Font.GothamBold
        tabBtn.TextXAlignment = Enum.TextXAlignment.Left
        tabBtn.BorderSizePixel = 0
        tabBtn.Parent = Sidebar
        Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 6)

        local ind = Instance.new("Frame", tabBtn)
        ind.Size = UDim2.new(0, 3, 0, 18)
        ind.Position = UDim2.new(0, 0, 0.5, -9)
        ind.BackgroundColor3 = Theme.Accent
        ind.BorderSizePixel = 0
        ind.Visible = false
        Instance.new("UICorner", ind).CornerRadius = UDim.new(1, 0)

        local page = Instance.new("Frame")
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.Visible = false
        page.Parent = ContentArea
        local scroll = makePageScroll(page)

        tabs[#tabs + 1] = {page = page, btn = tabBtn, ind = ind}
        local idx = #tabs
        tabBtn.MouseButton1Click:Connect(function()
            if SearchBox.Text ~= "" then SearchBox.Text = "" end
            showTab(idx)
        end)
        return scroll
    end

    local combatPage = CreateTab("Combat", "⚔")
    local visualPage = CreateTab("Visuals", "👁")
    local movePage = CreateTab("Movement", "⚡")
    local fxPage = CreateTab("Effects", "✨")
    local protectPage = CreateTab("Protection", "🛡")

    local Footer = Instance.new("TextLabel")
    Footer.LayoutOrder = 100
    Footer.Size = UDim2.new(1, -20, 0, 18)
    Footer.BackgroundTransparency = 1
    Footer.Text = "manex 0.42  |  RightCtrl = hide"
    Footer.TextColor3 = Theme.TextDim
    Footer.TextSize = 10
    Footer.Font = Enum.Font.Gotham
    Footer.Parent = Sidebar

    -- Search results page
    local resultsPage = Instance.new("Frame")
    resultsPage.Size = UDim2.new(1, 0, 1, 0)
    resultsPage.BackgroundTransparency = 1
    resultsPage.Visible = false
    resultsPage.Parent = ContentArea
    local resultsScroll = makePageScroll(resultsPage)
    local noResults = Instance.new("TextLabel")
    noResults.LayoutOrder = 9999
    noResults.Size = UDim2.new(1, 0, 0, 24)
    noResults.BackgroundTransparency = 1
    noResults.Text = "No matching feature"
    noResults.TextColor3 = Theme.TextDim
    noResults.TextSize = 12
    noResults.Font = Enum.Font.Gotham
    noResults.Visible = false
    noResults.Parent = resultsScroll

    -- ===== Components =====
    local function makeSwitch(parentFrame, xOffset, default, cb)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(0, 40, 0, 22)
        bg.Position = UDim2.new(1, xOffset, 0.5, -11)
        bg.BackgroundColor3 = default and Theme.ToggleOn or Theme.ToggleOff
        bg.BorderSizePixel = 0
        bg.Parent = parentFrame
        Instance.new("UICorner", bg).CornerRadius = UDim.new(1, 0)

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 16, 0, 16)
        dot.Position = default and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
        dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        dot.BorderSizePixel = 0
        dot.Parent = bg
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = ""
        btn.Parent = bg

        local state = default
        btn.MouseButton1Click:Connect(function()
            state = not state
            TweenService:Create(dot, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
                Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8),
            }):Play()
            bg.BackgroundColor3 = state and Theme.ToggleOn or Theme.ToggleOff
            if cb then cb(state) end
        end)
    end

    local function addToggle(parent, text, default, cb)
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, 0, 0, 28)
        holder.BackgroundTransparency = 1
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -50, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Theme.Text
        lbl.TextSize = 13
        lbl.Font = Enum.Font.Gotham
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = holder
        makeSwitch(holder, -40, default, cb)
        place(parent, holder)
    end

    local function addSlider(parent, text, min, max, def, cb)
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, 0, 0, 46)
        holder.BackgroundTransparency = 1

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -50, 0, 18)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Theme.Text
        lbl.TextSize = 13
        lbl.Font = Enum.Font.Gotham
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = holder

        local val = Instance.new("TextLabel")
        val.Size = UDim2.new(0, 50, 0, 18)
        val.Position = UDim2.new(1, -50, 0, 0)
        val.BackgroundTransparency = 1
        val.Text = tostring(def)
        val.TextColor3 = Theme.Text
        val.TextSize = 13
        val.Font = Enum.Font.GothamBold
        val.TextXAlignment = Enum.TextXAlignment.Right
        val.Parent = holder

        local hit = Instance.new("TextButton")
        hit.Size = UDim2.new(1, 0, 0, 24)
        hit.Position = UDim2.new(0, 0, 0, 22)
        hit.BackgroundTransparency = 1
        hit.Text = ""
        hit.Parent = holder

        local trk = Instance.new("Frame")
        trk.Size = UDim2.new(1, 0, 0, 6)
        trk.Position = UDim2.new(0, 0, 0.5, -3)
        trk.BackgroundColor3 = Theme.Item
        trk.BorderSizePixel = 0
        trk.Parent = hit
        Instance.new("UICorner", trk).CornerRadius = UDim.new(1, 0)

        local frac = math.clamp((def - min) / (max - min), 0, 1)
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(frac, 0, 1, 0)
        fill.BackgroundColor3 = Theme.Accent
        fill.BorderSizePixel = 0
        fill.Parent = trk
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 16, 0, 16)
        knob.Position = UDim2.new(frac, -8, 0.5, -8)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.Parent = trk
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local sliding = false
        local function updateFromX(x)
            local abs = trk.AbsolutePosition.X
            local size = trk.AbsoluteSize.X
            if size <= 0 then return end
            local f = math.clamp((x - abs) / size, 0, 1)
            local v = math.floor(min + (max - min) * f + 0.5)
            val.Text = tostring(v)
            fill.Size = UDim2.new(f, 0, 1, 0)
            knob.Position = UDim2.new(f, -8, 0.5, -8)
            if cb then cb(v) end
        end
        hit.InputBegan:Connect(function(i)
            if isPointer(i) then sliding = true; updateFromX(i.Position.X) end
        end)
        track(UserInputService.InputChanged:Connect(function(i)
            if sliding and isMove(i) then updateFromX(i.Position.X) end
        end))
        track(UserInputService.InputEnded:Connect(function(i)
            if isPointer(i) then sliding = false end
        end))
        place(parent, holder)
    end

    local function addTextBox(parent, placeholder, default, cb)
        local txt = Instance.new("TextBox")
        txt.Size = UDim2.new(1, 0, 0, 32)
        txt.BackgroundColor3 = Theme.Item
        txt.TextColor3 = Theme.Text
        txt.PlaceholderText = placeholder
        txt.PlaceholderColor3 = Theme.TextDim
        txt.Text = default
        txt.TextSize = 13
        txt.Font = Enum.Font.Gotham
        txt.BorderSizePixel = 0
        txt.ClearTextOnFocus = false
        Instance.new("UICorner", txt).CornerRadius = UDim.new(0, 6)
        txt.FocusLost:Connect(function()
            if cb then cb(txt.Text) end
        end)
        place(parent, txt)
    end

    local function addCycle(parent, text, options, startValue, cb)
        local index = 1
        for i, o in ipairs(options) do
            if o == startValue then index = i end
        end
        local holder = Instance.new("Frame")
        holder.Size = UDim2.new(1, 0, 0, 28)
        holder.BackgroundTransparency = 1

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -110, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Theme.Text
        lbl.TextSize = 13
        lbl.Font = Enum.Font.Gotham
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = holder

        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 100, 0, 22)
        b.Position = UDim2.new(1, -100, 0.5, -11)
        b.BackgroundColor3 = Theme.Item
        b.Text = options[index]
        b.TextColor3 = Theme.Text
        b.TextSize = 12
        b.Font = Enum.Font.GothamBold
        b.BorderSizePixel = 0
        b.Parent = holder
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)

        b.MouseButton1Click:Connect(function()
            index = index % #options + 1
            b.Text = options[index]
            if cb then cb(options[index]) end
        end)
        place(parent, holder)
    end

    local function addButton(parent, text, cb)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, 0, 0, 32)
        b.BackgroundColor3 = Theme.Item
        b.Text = text
        b.TextColor3 = Theme.Text
        b.TextSize = 13
        b.Font = Enum.Font.GothamBold
        b.BorderSizePixel = 0
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function() if cb then cb() end end)
        place(parent, b)
    end

    -- live status line (updated 3x per second, grows for multi-line text)
    local statusList = {}
    local function addStatus(parent, fn)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, 0, 0, 18)
        l.AutomaticSize = Enum.AutomaticSize.Y
        l.BackgroundTransparency = 1
        l.TextColor3 = Theme.TextDim
        l.TextSize = 11
        l.Font = Enum.Font.Gotham
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.TextWrapped = true
        l.Text = ""
        place(parent, l)
        statusList[#statusList + 1] = {label = l, fn = fn}
    end
    task.spawn(function()
        while not State.IsDestroyed do
            for _, s in ipairs(statusList) do
                pcall(function() s.label.Text = s.fn() end)
            end
            task.wait(0.3)
        end
    end)

  -- Collapsible feature card with status dot + search registry
    local registry = {}
    local function addFeature(parent, title, default, cb, open)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Theme.Panel
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
        local cardStroke = Instance.new("UIStroke", card)
        cardStroke.Color = Theme.Item
        cardStroke.Thickness = 1
        local cl = Instance.new("UIListLayout", card)
        cl.SortOrder = Enum.SortOrder.LayoutOrder
        cl.HorizontalAlignment = Enum.HorizontalAlignment.Center
        cl.Padding = UDim.new(0, 4)

        local head = Instance.new("Frame")
        head.LayoutOrder = 0
        head.Size = UDim2.new(1, 0, 0, 38)
        head.BackgroundTransparency = 1
        head.Parent = card

        local hasBody = open ~= nil
        local isOpen = open == true

        local dotView
        if default ~= nil then
            dotView = Instance.new("Frame")
            dotView.Size = UDim2.new(0, 8, 0, 8)
            dotView.Position = UDim2.new(0, 10, 0.5, -4)
            dotView.BackgroundColor3 = default and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(70, 70, 85)
            dotView.BorderSizePixel = 0
            dotView.Parent = head
            Instance.new("UICorner", dotView).CornerRadius = UDim.new(1, 0)
        end

        local titleBtn = Instance.new("TextButton")
        titleBtn.Size = UDim2.new(1, default ~= nil and -60 or 0, 1, 0)
        titleBtn.BackgroundTransparency = 1
        titleBtn.TextColor3 = Theme.Text
        titleBtn.TextSize = 13
        titleBtn.Font = Enum.Font.GothamBold
        titleBtn.TextXAlignment = Enum.TextXAlignment.Left
        titleBtn.AutoButtonColor = false
        titleBtn.Parent = head

        local function refreshTitle()
            local mark = hasBody and (isOpen and "v  " or ">  ") or "    "
            titleBtn.Text = (dotView and "      " or "  ") .. mark .. title
        end
        refreshTitle()

        if default ~= nil then
            makeSwitch(head, -52, default, function(s)
                dotView.BackgroundColor3 = s and Color3.fromRGB(90, 255, 140) or Color3.fromRGB(70, 70, 85)
                if cb then cb(s) end
            end)
        end

        local body
        if hasBody then
            body = Instance.new("Frame")
            body.LayoutOrder = 1
            body.Size = UDim2.new(1, -24, 0, 0)
            body.AutomaticSize = Enum.AutomaticSize.Y
            body.BackgroundTransparency = 1
            body.Visible = isOpen
            body.Parent = card
            local bl = Instance.new("UIListLayout", body)
            bl.SortOrder = Enum.SortOrder.LayoutOrder
            bl.Padding = UDim.new(0, 8)
            local bp = Instance.new("UIPadding", body)
            bp.PaddingBottom = UDim.new(0, 10)

            titleBtn.MouseButton1Click:Connect(function()
                isOpen = not isOpen
                body.Visible = isOpen
                refreshTitle()
            end)
        end

        place(parent, card)
        registry[#registry + 1] = {card = card, title = string.lower(title), page = parent, order = card.LayoutOrder}
        return body
    end

    -- search across every tab
    local searching = false
    local function applySearch()
        local q = string.lower(SearchBox.Text or "")
        if q == "" then
            if searching then
                searching = false
                for _, e in ipairs(registry) do
                    e.card.Parent = e.page
                    e.card.LayoutOrder = e.order
                end
                resultsPage.Visible = false
                noResults.Visible = false
                showTab(activeTab)
            end
            return
        end
        if not searching then
            searching = true
            for _, t in ipairs(tabs) do t.page.Visible = false end
            resultsPage.Visible = true
        end
        local n = 0
        for _, e in ipairs(registry) do
            if string.find(e.title, q, 1, true) then
                n = n + 1
                e.card.LayoutOrder = n
                e.card.Parent = resultsScroll
            else
                e.card.Parent = e.page
                e.card.LayoutOrder = e.order
            end
        end
        noResults.Visible = n == 0
    end
    SearchBox:GetPropertyChangedSignal("Text"):Connect(applySearch)

    -- ===== COMBAT TAB =====
    do
        local b = addFeature(combatPage, "Auto Aim", false, function(s) State.AutoLock = s end, true)
        addCycle(b, "Target", TARGETS, State.AimTarget, function(v) State.AimTarget = v end)
        addCycle(b, "Aim Part", {"Head", "Torso", "Root"}, State.AimPart, function(v) State.AimPart = v end)
        addCycle(b, "Closest To", {"Distance", "Crosshair"}, State.AimPriority, function(v) State.AimPriority = v end)
        addSlider(b, "Smoothness (higher = slower)", 1, 100, State.AimSmooth, function(v) State.AimSmooth = v end)
        addSlider(b, "Range", 10, 1000, State.Range, function(v) State.Range = v end)
        addToggle(b, "Wall Check", State.WallCheck, function(s) State.WallCheck = s end)
        addToggle(b, "Face Target (no Shift Lock)", State.FaceTarget, function(s) State.FaceTarget = s end)

        b = addFeature(combatPage, "FOV Circle", State.CircleEnabled, function(s) State.CircleEnabled = s end, false)
        addToggle(b, "Limit Aim To Circle", State.CircleLimit, function(s) State.CircleLimit = s end)
        addSlider(b, "Radius", 20, 600, State.CircleRadius, function(v) State.CircleRadius = v end)
        addSlider(b, "Thickness", 1, 6, State.CircleThickness, function(v) State.CircleThickness = v end)
        addSlider(b, "Fill", 0, 40, State.CircleFill, function(v) State.CircleFill = v end)
        addCycle(b, "Color", PALETTE_ORDER, State.CircleColor, function(v) State.CircleColor = v end)

        b = addFeature(combatPage, "Auto Attack", false, function(s) State.AtkEnabled = s end, false)
        addCycle(b, "Target", TARGETS, State.AtkTarget, function(v) State.AtkTarget = v end)
        addSlider(b, "Range", 3, 60, State.AtkRange, function(v) State.AtkRange = v end)
        addSlider(b, "Swings per second", 1, 20, State.AtkRate, function(v) State.AtkRate = v end)
        addTextBox(b, "Tool name (empty / Auto = held tool)", "", function(t)
            State.AtkItem = (t == "" and "Auto") or t
        end)
        addToggle(b, "Face Target", State.AtkFace, function(s) State.AtkFace = s end)
        addToggle(b, "Wall Check", State.AtkWall, function(s) State.AtkWall = s end)

        b = addFeature(combatPage, "Item Spam (equip / unequip)", false, function(s) State.SpamEnabled = s end, false)
        addTextBox(b, "Tool name (partial ok)", "", function(t) State.SpamItem = t end)
        addSlider(b, "Cycles per second", 1, 20, State.SpamRate, function(v) State.SpamRate = v end)
        addToggle(b, "Use tool when equipped", State.SpamUse, function(s) State.SpamUse = s end)

        b = addFeature(combatPage, "Hitbox", false, function(s)
            State.HitEnabled = s
            if not s then Hitbox.RestoreAll() end
        end, false)
        addCycle(b, "Mode (Weapon / Enemies)", {"Weapon", "Enemies"}, State.HitMode, function(v)
            State.HitMode = v
            Hitbox.RestoreAll()
        end)
        addCycle(b, "Enemy Target", TARGETS, State.HitTarget, function(v)
            State.HitTarget = v
            Hitbox.RestoreAll()
        end)
        addSlider(b, "Size (studs, Enemies = sphere diameter)", 2, 60, State.HitSize, function(v) State.HitSize = v end)
        addToggle(b, "Touch Assist (Enemies mode)", State.HitReal, function(s) State.HitReal = s end)
        addToggle(b, "Show Hitbox", State.HitShow, function(s) State.HitShow = s end)
        addCycle(b, "Color", PALETTE_ORDER, State.HitColor, function(v) State.HitColor = v end)
        addStatus(b, function() return Hitbox.Status end)

        b = addFeature(combatPage, "Auto Dodge", false, function(s) State.DodgeEnabled = s end, false)
        addCycle(b, "Target", TARGETS, State.DodgeTarget, function(v) State.DodgeTarget = v end)
        addCycle(b, "Detect", {"All", "Attacks", "Projectiles", "On Hit"}, State.DodgeDetect, function(v) State.DodgeDetect = v end)
        addCycle(b, "Style", {"Slide", "Dash", "Blink"}, State.DodgeStyle, function(v) State.DodgeStyle = v end)
        addSlider(b, "Slide Time (x0.01s)", 8, 40, State.DodgeTime, function(v) State.DodgeTime = v end)
        addSlider(b, "Sensitivity", 1, 10, State.DodgeSens, function(v) State.DodgeSens = v end)
        addSlider(b, "Detect Range", 5, 60, State.DodgeRange, function(v) State.DodgeRange = v end)
        addSlider(b, "Dodge Distance", 3, 30, State.DodgeDistance, function(v) State.DodgeDistance = v end)
        addSlider(b, "Cooldown (x0.1s)", 1, 30, State.DodgeCooldown, function(v) State.DodgeCooldown = v end)
    end

    -- ===== VISUALS TAB =====
    do
        local b = addFeature(visualPage, "ESP", false, function(s) State.ESPEnabled = s end, true)
        addCycle(b, "Target", TARGETS, State.ESPTarget, function(v) State.ESPTarget = v end)
        addCycle(b, "Color Mode", {"Type", "Health", "Visible", "Rainbow"}, State.ESPColorMode, function(v) State.ESPColorMode = v end)
        addToggle(b, "Name", State.ESPName, function(s) State.ESPName = s end)
        addToggle(b, "Health Bar + HP", State.ESPHealth, function(s) State.ESPHealth = s end)
        addToggle(b, "Distance", State.ShowDistance, function(s) State.ShowDistance = s end)
        addToggle(b, "Held Tool", State.ESPTool, function(s) State.ESPTool = s end)
        addToggle(b, "Outline Glow", State.ShowHighlight, function(s) State.ShowHighlight = s end)
        addToggle(b, "Box", State.ShowBox, function(s) State.ShowBox = s end)
        addToggle(b, "Fade With Distance", State.ESPFade, function(s) State.ESPFade = s end)
        addSlider(b, "Max Distance", 50, 2000, State.ESPMaxDist, function(v) State.ESPMaxDist = v end)
        addSlider(b, "Text Size", 10, 20, State.ESPTextSize, function(v) State.ESPTextSize = v end)

        b = addFeature(visualPage, "Tracer Lines", false, function(s) State.TracerEnabled = s end, false)
        addCycle(b, "Target", TARGETS, State.TracerTarget, function(v) State.TracerTarget = v end)

        b = addFeature(visualPage, "Light", false, function(s)
            State.LightEnabled = s
            if not s then Light.RestoreAll() end
        end, false)
        addCycle(b, "Mode", {"Bright", "Fullbright"}, State.LightMode, function(v)
            State.LightMode = v
            Light.RestoreAll()
        end)
        addSlider(b, "Brightness (Bright mode)", 1, 10, State.LightValue, function(v) State.LightValue = v end)

        b = addFeature(visualPage, "Camera FOV", false, function(s)
            State.FOVEnabled = s
            if not s then restoreFov() end
        end, false)
        addSlider(b, "Field of View", 30, 120, State.FOVValue, function(v) State.FOVValue = v end)

        addFeature(visualPage, "FPS / Ping Display", false, function(s) State.StatsEnabled = s end, nil)

                b = addFeature(visualPage, "FPS Unlock", false, function(s) FPS.SetUnlock(s) end, false)
        addSlider(b, "FPS Cap", 60, 240, FPSCfg.Cap, function(v)
            FPSCfg.Cap = v
            FPS.RefreshCap()
        end)
        addStatus(b, function() return FPS.Status() end)

            b = addFeature(visualPage, "Smooth FPS (less lag)", false, function(s) ...
            addCycle(b, "Level", {"Light", "Medium", "Max"}, FPSCfg.Level, function(v)
                FPSCfg.Level = v
                FPS.RefreshSmooth()
            end)
            addButton(b, "Force Restore Everything", function() FPS.ForceRestore() end)
            addStatus(b, function() return FPS.SmoothStatus() end)
        end

    -- ===== MOVEMENT TAB =====
    do
        local b = addFeature(movePage, "Speed", false, function(s)
            State.SpeedEnabled = s
            if not s then restoreSpeed() end
        end, true)
        addSlider(b, "Value", 16, 200, State.SpeedValue, function(v) State.SpeedValue = v end)

        b = addFeature(movePage, "Jump", false, function(s)
            State.JumpEnabled = s
            if not s then restoreJump() end
        end, true)
        addSlider(b, "Value", 50, 300, State.JumpValue, function(v) State.JumpValue = v end)

        b = addFeature(movePage, "Bhop", false, function(s) State.BhopEnabled = s end, true)
        addCycle(b, "Trigger (Auto = while moving)", {"Auto", "Hold"}, State.BhopMode, function(v) State.BhopMode = v end)
        addToggle(b, "Speed Gain Per Hop", State.BhopSpeedGain, function(s) State.BhopSpeedGain = s end)
        addSlider(b, "Gain Per Hop", 1, 10, State.BhopGainStep, function(v) State.BhopGainStep = v end)
        addSlider(b, "Max Bonus Speed", 10, 100, State.BhopMaxBoost, function(v) State.BhopMaxBoost = v end)
        addToggle(b, "Air Boost (keeps speed in air)", State.BhopAir, function(s) State.BhopAir = s end)
        addStatus(b, function()
            if not State.BhopEnabled then return "Bhop off" end
            return string.format("Speed %.0f | bonus +%.0f", Bhop.speed, Bhop.boost)
        end)

        b = addFeature(movePage, "Fly", false, function(s) Fly.Set(s) end, true)
        addSlider(b, "Speed", 10, 200, State.FlySpeed, function(v) State.FlySpeed = v end)

        b = addFeature(movePage, "Follow / Orbit", false, function(s) State.TPFollowEnabled = s end, false)
        addCycle(b, "Follow", {"All", "Players", "NPCs", "Name"}, State.FollowMode, function(v) State.FollowMode = v end)
        addTextBox(b, "Player name (for Name mode)", "", function(t) State.NameLoopTarget = t end)
        addToggle(b, "Orbit Around Target", State.OrbitEnabled, function(s) State.OrbitEnabled = s end)
        addSlider(b, "Orbit Speed (deg/s)", 30, 720, State.OrbitSpeed, function(v) State.OrbitSpeed = v end)
        addSlider(b, "Distance", 2, 30, State.TPFollowDist, function(v) State.TPFollowDist = v end)
        addSlider(b, "Height", -10, 20, State.OrbitHeight, function(v) State.OrbitHeight = v end)
    end

    -- ===== EFFECTS TAB =====
    do
        local b = addFeature(fxPage, "Hit Sound", false, function(s)
            State.SwordHitSound = s
            if s then HitFX.Prepare() end
        end, true)
        addCycle(b, "Detect", {"Both", "Damage", "Touch"}, State.HitDetect, function(v) State.HitDetect = v end)
        addCycle(b, "Sound", HIT_ORDER, State.HitSoundPreset, function(v)
            State.HitSoundPreset = v
            HitFX.Prepare()
        end)
        addTextBox(b, "Custom sound ID (for Custom)", "", function(t)
            State.HitSoundId = t
            HitFX.Prepare()
        end)
        addSlider(b, "Volume", 0, 10, State.HitVolume, function(v) State.HitVolume = v end)
        addSlider(b, "Pitch (10 = normal)", 5, 20, State.HitPitch, function(v) State.HitPitch = v end)
        addToggle(b, "Random Pitch", State.HitPitchVar, function(s) State.HitPitchVar = s end)
        addSlider(b, "Cooldown (x0.1s)", 0, 10, State.HitCooldown, function(v) State.HitCooldown = v end)
        addToggle(b, "Different Kill Sound", State.HitKillSound, function(s)
            State.HitKillSound = s
            HitFX.Prepare()
        end)
        addCycle(b, "Kill Sound", KILL_ORDER, State.HitKillPreset, function(v)
            State.HitKillPreset = v
            HitFX.Prepare()
        end)
        addButton(b, "Test Sound", function() HitFX.Test() end)
        addStatus(b, function() return HitFX.SoundStatus() end)

        b = addFeature(fxPage, "Hit Effects", nil, nil, false)
        addToggle(b, "Hit Flash", State.HitFlash, function(s) State.HitFlash = s end)
        addToggle(b, "Hit Particles", State.HitParticles, function(s) State.HitParticles = s end)
        addCycle(b, "Particle Color", PALETTE_ORDER, State.HitParticleColor, function(v) State.HitParticleColor = v end)
        addSlider(b, "Particle Amount", 4, 60, State.HitParticleAmount, function(v) State.HitParticleAmount = v end)

        b = addFeature(fxPage, "Sword ESP", false, function(s) State.SwordESP = s end, false)
        addCycle(b, "Glow Color", PALETTE_ORDER, State.SwordColor, function(v) State.SwordColor = v end)
        addSlider(b, "Glow", 0, 100, State.SwordFill, function(v) State.SwordFill = v end)

        b = addFeature(fxPage, "Visual Hat", false, function(s)
            State.HatEnabled = s
            if not s then Hat.Clear() end
            Hat.Request()
        end, false)
        addCycle(b, "Style", {"Farmer", "Wide Brim", "Witch", "Halo"}, State.HatStyle, function(v)
            State.HatStyle = v
            Hat.Request()
        end)
        addCycle(b, "Color", HAT_COLORS, State.HatColor, function(v) State.HatColor = v; Hat.Request() end)
        addCycle(b, "Show On", SHOW_ON, State.HatShow, function(v) State.HatShow = v; Hat.Request() end)
        addToggle(b, "ESP Glow (outline)", State.HatGlow, function(s) State.HatGlow = s; Hat.Request() end)
        addCycle(b, "Glow Color", PALETTE_ORDER, State.HatGlowColor, function(v) State.HatGlowColor = v; Hat.Request() end)
        addToggle(b, "See Through Walls", State.HatThrough, function(s) State.HatThrough = s; Hat.Request() end)
        addSlider(b, "Size (%)", 50, 200, State.HatScale, function(v) State.HatScale = v; Hat.Request() end)
        addSlider(b, "Height", -10, 10, State.HatLift, function(v) State.HatLift = v; Hat.Request() end)

        b = addFeature(fxPage, "Star Trail", false, function(s)
            State.StarEnabled = s
            if s then Stars.Force() else Stars.Clear() end
        end, false)
        addCycle(b, "Show On", SHOW_ON, State.StarShow, function(v) State.StarShow = v; Stars.Force() end)
        addCycle(b, "Color", PALETTE_ORDER, State.StarColor, function(v) State.StarColor = v; Stars.Refresh() end)
        addSlider(b, "Size", 1, 10, State.StarSize, function(v) State.StarSize = v; Stars.Refresh() end)
        addSlider(b, "Amount per second", 2, 60, State.StarRate, function(v) State.StarRate = v end)
        addSlider(b, "Length (x0.1s)", 4, 40, State.StarLife, function(v) State.StarLife = v; Stars.Refresh() end)
        addSlider(b, "Spread", 0, 180, State.StarSpread, function(v) State.StarSpread = v; Stars.Refresh() end)
        addSlider(b, "Float Up", -10, 10, State.StarFloat, function(v) State.StarFloat = v; Stars.Refresh() end)
        addSlider(b, "Transparency", 0, 90, State.StarTransparency, function(v) State.StarTransparency = v; Stars.Refresh() end)
        addToggle(b, "Soft Halo Layer", State.StarHalo, function(s) State.StarHalo = s end)
        addToggle(b, "Only While Moving", State.StarOnlyMoving, function(s) State.StarOnlyMoving = s end)
        addTextBox(b, "Custom star Image ID (optional)", "", function(t) State.StarTexture = t; Stars.Refresh() end)

        b = addFeature(fxPage, "Effect Range (Players / NPCs)", nil, nil, true)
        addSlider(b, "Range (studs)", 20, 300, State.FxRange, function(v) State.FxRange = v end)
    end

    -- ===== PROTECTION TAB =====
    do
        addFeature(protectPage, "Anti AFK", State.AntiAFK, function(s) State.AntiAFK = s end, nil)
        addFeature(protectPage, "Anti Kick", State.AntiKick, function(s) State.AntiKick = s end, nil)
        addFeature(protectPage, "Anti Desync", State.AntiDesync, function(s) State.AntiDesync = s end, nil)

        local b = addFeature(protectPage, "Stealth (reduce obvious automation)", State.StealthEnabled, function(s) State.StealthEnabled = s end, false)
        addToggle(b, "Timing Jitter", State.StealthJitter, function(s) State.StealthJitter = s end)
        addToggle(b, "Smooth Long Teleports", State.StealthSmooth, function(s) State.StealthSmooth = s end)
        addToggle(b, "Silent Notifications", State.StealthSilent, function(s) State.StealthSilent = s end)

        b = addFeature(protectPage, "Diagnostics", nil, nil, #Errors > 0)
        addStatus(b, function()
            if #Errors == 0 then return "All modules loaded OK" end
            return table.concat(Errors, "\n")
        end)
    end

            -- ===== TERMINAL x LIQUID GLASS SKIN =====
    local GREEN = Theme.Accent
    local CYAN = Color3.fromRGB(80, 220, 255)

    -- optional glass blur while the menu is open (blurs the game view behind the menu)
    local glassOn = true
    local blur = Instance.new("BlurEffect")
    blur.Name = "manex_blur"
    blur.Size = 0
    blur.Enabled = false
    blur.Parent = Lighting
    Guis[#Guis + 1] = blur
    addFeature(visualPage, "Glass Blur (menu open)", true, function(s) glassOn = s end, nil)
    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed then return end
        local want = (glassOn and Main.Visible) and 10 or 0
        blur.Size = blur.Size + (want - blur.Size) * 0.2
        blur.Enabled = blur.Size > 0.3
    end))

    -- walk every UI object once: monospace font, square corners, frosted fills
    local function skin(o)
        if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
            o.Font = Enum.Font.Code
            if o.TextSize > 12 then o.TextSize = o.TextSize - 1 end
        elseif o:IsA("UICorner") then
            local p = o.Parent
            if o.CornerRadius.Scale >= 1 then
                local small = p and p:IsA("GuiObject") and p.Size.X.Offset > 0
                    and p.Size.X.Offset <= 48 and p.Size.Y.Offset <= 48
                o.CornerRadius = UDim.new(0, small and 2 or 4)
            else
                o.CornerRadius = UDim.new(0, math.min(o.CornerRadius.Offset, 6))
            end
        elseif o:IsA("GuiObject") and o.BackgroundTransparency < 1 and o.BackgroundColor3 == Theme.Item then
            o.BackgroundTransparency = 0.35
            if (o:IsA("TextButton") or o:IsA("TextBox")) and not o:FindFirstChildOfClass("UIStroke") then
                local s = Instance.new("UIStroke")
                s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                s.Color = GREEN
                s.Transparency = 0.8
                s.Thickness = 1
                s.Parent = o
            end
        end
    end
    for _, root in ipairs({Main, FloatingIcon}) do
        skin(root)
        for _, o in ipairs(root:GetDescendants()) do skin(o) end
    end

    -- glass panels
    Main.BackgroundTransparency = 0.12
    Sidebar.BackgroundTransparency = 0.35
    Header.BackgroundTransparency = 1
    headerFix.Visible = false
    headerLine.BackgroundTransparency = 0.5
    for _, e in ipairs(registry) do
        e.card.BackgroundTransparency = 0.5
        local st = e.card:FindFirstChildOfClass("UIStroke")
        if st then st.Color = GREEN; st.Transparency = 0.78 end
    end

    -- animated glass rim
    local rimGrad = Instance.new("UIGradient")
    rimGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, GREEN),
        ColorSequenceKeypoint.new(0.5, CYAN),
        ColorSequenceKeypoint.new(1, GREEN),
    })
    rimGrad.Parent = mainStroke
    mainStroke.Transparency = 0.25
    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed then return end
        rimGrad.Rotation = (os.clock() * 25) % 360
    end))

    -- top highlight line
    local rim = Instance.new("Frame")
    rim.Size = UDim2.new(1, -24, 0, 1)
    rim.Position = UDim2.new(0, 12, 0, 1)
    rim.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    rim.BackgroundTransparency = 0
    rim.BorderSizePixel = 0
    rim.ZIndex = 6
    rim.Parent = Main
    local rg = Instance.new("UIGradient")
    rg.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.35),
        NumberSequenceKeypoint.new(1, 1),
    })
    rg.Parent = rim

    -- slow scan line
    local scan = Instance.new("Frame")
    scan.Size = UDim2.new(1, 0, 0, 36)
    scan.Position = UDim2.new(0, 0, 0, 50)
    scan.BackgroundColor3 = GREEN
    scan.BackgroundTransparency = 0
    scan.BorderSizePixel = 0
    scan.Active = false
    scan.ZIndex = 5
    scan.Parent = Main
    local sg = Instance.new("UIGradient")
    sg.Rotation = 90
    sg.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.94),
        NumberSequenceKeypoint.new(1, 1),
    })
    sg.Parent = scan
    task.spawn(function()
        while not State.IsDestroyed do
            scan.Position = UDim2.new(0, 0, 0, 50)
            local tw = TweenService:Create(scan, TweenInfo.new(4, Enum.EasingStyle.Linear), {Position = UDim2.new(0, 0, 1, 0)})
            tw:Play()
            task.wait(4.5)
        end
    end)

    -- terminal text
    SearchBox.PlaceholderText = "> grep features_"
    Footer.Text = "[v0.42] RCtrl = hide"
    FloatingIcon.Text = ">_"
    FloatingIcon.TextSize = 16
    FloatingIcon.BackgroundTransparency = 0.15
    local cursorOn = true
    task.spawn(function()
        while not State.IsDestroyed do
            Title.Text = "<font color='#00FF9C'>manex@root</font><font color='#7FA896'>:~$</font> glass"
                .. (cursorOn and "<font color='#00FF9C'>_</font>" or " ")
            cursorOn = not cursorOn
            task.wait(0.55)
        end
    end)
        
    showTab(1)

    -- Anti AFK
    track(LocalPlayer.Idled:Connect(function()
        if State.IsDestroyed or not State.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end))
    task.spawn(function()
        while not State.IsDestroyed do
            task.wait(Stealth.JitterDuration(55))
            if State.AntiAFK and not State.IsDestroyed then
                pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.new(0, 0))
                end)
            end
        end
    end)

    -- Anti kick (needs hookmetamethod)
    pcall(function()
        if not (hookmetamethod and getnamecallmethod) then return end
        local old
        old = hookmetamethod(game, "__namecall", (newcclosure or function(f) return f end)(function(self, ...)
            if State.AntiKick and not State.IsDestroyed
                and self == LocalPlayer and getnamecallmethod() == "Kick" then
                return
            end
            return old(self, ...)
        end))
    end)

    -- Destroy
    DestroyBtn.MouseButton1Click:Connect(function()
        State.IsDestroyed = true
        State.AutoLock = false
        pcall(Fly.Set, false)
        pcall(function() RunService:UnbindFromRenderStep("manex_aim") end)
        pcall(Bhop.Cleanup)
        pcall(Hitbox.RestoreAll)
        pcall(HitFX.Cleanup)
        pcall(Stars.Clear)
        pcall(Hat.Clear)
        pcall(Dodge.Cleanup)
        pcall(ESP.Clear)
        pcall(Tracers.Clear)
        pcall(restoreSpeed)
        pcall(restoreJump)
        pcall(restoreFov)
        pcall(Light.RestoreAll)
        for _, c in ipairs(rtConns) do pcall(function() c:Disconnect() end) end
        for _, g in ipairs(Guis) do pcall(function() g:Destroy() end) end
        print("[manex] Destroyed")
    end)

    if #Errors > 0 then
        pcall(function()
            StarterGui:SetCore("SendNotification", {
                Title = "manex",
                Text = #Errors .. " module(s) failed. See Protection > Diagnostics",
                Duration = 8,
            })
        end)
    end
end)

if not success then
    warn("[manex] UI error: " .. tostring(err))
    pcall(function()
        local g = Instance.new("ScreenGui")
        g.Name = "manex_error"
        g.ResetOnSpawn = false
        g.IgnoreGuiInset = true
        g.DisplayOrder = 1000
        mount(g)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -40, 0, 140)
        l.Position = UDim2.new(0, 20, 0, 20)
        l.BackgroundColor3 = Color3.fromRGB(60, 10, 10)
        l.TextColor3 = Color3.fromRGB(255, 220, 220)
        l.TextWrapped = true
        l.TextSize = 14
        l.Font = Enum.Font.GothamMedium
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = "manex menu failed to build:\n" .. tostring(err)
        l.Parent = g
    end)
end

print("[manex] Loaded OK (" .. #Errors .. " module errors)")

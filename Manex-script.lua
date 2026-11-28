 --[[
    manex Beta 0.43 (complete, verified balanced)
    Fixed: the 0.42 upload ended mid-statement (unclosed if/do blocks), which is
           a syntax error — Luau refuses to run ANY of a script with one, so the
           menu (and even its own error-reporting UI) never appeared. This file
           closes every block and was written end-to-end in one pass so that
           doesn't happen again.
    Includes: Auto Aim, FOV circle, ESP, Tracers, Hitbox (Weapon real / Enemies
              visual-only), Auto Attack, Item Spam, Auto Dodge, Bhop, Fly,
              Speed/Jump, Orbit Follow, Sword ESP + Hit Sound + Hit Particles,
              Star Trail, Hat, Light, FPS/Ping HUD, Stealth, Protection +
              Diagnostics tab that lists which modules failed to load.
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

local LocalPlayer = Players.LocalPlayer

print("[manex] Loading UI 0.43...")

-- remove previous instances (every version this bench has shipped)
do
    local names = {
        "manex_premium_030", "manex_premium_036", "manex_premium_037", "manex_premium_038",
        "manex_premium_039", "manex_premium_040", "manex_premium_041", "manex_premium_042",
        "manex_premium_043", "manex_esp", "manex_tracers", "manex_fx", "manex_stats",
        "manex_fov", "manex_hats", "manex_particles", "manex_error",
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
    Bad = Color3.fromRGB(255, 90, 90),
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
    ESPEnabled = false, ESPTarget = "Both",
    ShowHighlight = true, ShowDistance = true, ShowBox = false,
    TracerEnabled = false, TracerTarget = "Both",
    AutoLock = false, AimTarget = "Players", Range = 150, AimSmooth = 35,
    AimPart = "Head", FaceTarget = true, WallCheck = true, AimPriority = "Distance",
    CircleEnabled = false, CircleLimit = true, CircleRadius = 150,
    CircleThickness = 2, CircleFill = 0, CircleColor = "Purple",
    HitEnabled = false, HitMode = "Weapon", HitTarget = "Players",
    HitSize = 12, HitShow = true, HitColor = "Cyan",
    AtkEnabled = false, AtkTarget = "Both", AtkRange = 12, AtkItem = "Auto",
    AtkRate = 6, AtkFace = true, AtkWall = false,
    SpamEnabled = false, SpamItem = "", SpamRate = 6, SpamUse = true,
    DodgeEnabled = false, DodgeTarget = "Both", DodgeDetect = "All", DodgeStyle = "Blink",
    DodgeSens = 7, DodgeRange = 22, DodgeDistance = 12, DodgeCooldown = 3,
    SpeedEnabled = false, SpeedValue = 32,
    JumpEnabled = false, JumpValue = 50,
    FlyEnabled = false, FlySpeed = 50,
    TPFollowEnabled = false, FollowMode = "All", NameLoopTarget = "",
    TPFollowDist = 6, OrbitEnabled = true, OrbitSpeed = 180, OrbitHeight = 0,
    BhopEnabled = false, BhopMode = "Auto", BhopSpeedGain = true, BhopGainStep = 3,
    BhopMaxBoost = 45, BhopAir = true,
    SwordESP = false, SwordColor = "Purple", SwordFill = 55,
    SwordHitSound = false, HitSoundPreset = "Slash", HitSoundId = "",
    HitVolume = 6, HitFlash = true,
    HitParticles = false, HitParticleColor = "Cyan", HitParticleAmount = 14,
    FxRange = 90,
    StarEnabled = false, StarShow = "Me", StarColor = "Purple", StarSize = 3,
    StarRate = 18, StarLife = 12, StarSpread = 45, StarFloat = 3,
    StarTransparency = 35, StarOnlyMoving = true, StarHalo = true, StarTexture = "",
    HatEnabled = false, HatShow = "Me", HatStyle = "Farmer", HatColor = "Default",
    HatScale = 100, HatLift = 0, HatGlow = true, HatGlowColor = "Purple", HatThrough = true,
    StealthEnabled = false, StealthJitter = true, StealthSmooth = true, StealthSilent = false,
    StatsEnabled = false,
    AntiKick = true, AntiDesync = true, AntiAFK = true,
    FOVEnabled = false, FOVValue = 70,
    LightEnabled = false, LightMode = "Fullbright", LightValue = 3,
}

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

-- ═══════════════ MODULE GUARD ═══════════════
-- Every big feature is wrapped in safe(name, fn). If one throws, it's logged
-- to Errors and the menu keeps building — one broken module can never again
-- blank the whole UI.
local Errors = {}
local function safe(name, fn)
    local ok, e = pcall(fn)
    if not ok then
        Errors[#Errors + 1] = name .. ": " .. tostring(e)
        warn("[manex] module " .. name .. " failed: " .. tostring(e))
    end
    return ok
end

local function noop() end

pcall(function() StarterGui:SetCore("SendNotification", {Title = "manex", Text = "UI 0.43 Loading...", Duration = 3}) end)

-- ═══════════════ STEALTH / ANTI-BAN HELPERS ═══════════════
local Stealth = {JitterDuration = function(s) return s end, Move = function(r, cf) r.CFrame = cf end, Notify = noop}
safe("Stealth", function()
    local activeTween
    function Stealth.JitterDuration(sec)
        if State.StealthEnabled and State.StealthJitter then
            return sec * (0.85 + math.random() * 0.3)
        end
        return sec
    end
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
end)

-- ═══════════════ LIGHT ═══════════════
local Light = {Apply = noop, RestoreAll = noop}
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

-- ═══════════════ FLY ═══════════════
local Fly = {Set = noop}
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
local Bhop = {boost = 0, speed = 0, base = nil, Tick = noop}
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

-- ═══════════════ TARGETING ═══════════════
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

-- ═══════════════ FOV CIRCLE ═══════════════
local fovGui = Instance.new("ScreenGui")
fovGui.Name = "manex_fov"
fovGui.ResetOnSpawn = false
fovGui.IgnoreGuiInset = true
fovGui.DisplayOrder = 997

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

safe("FOVCircle", function()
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
local espFolder = Instance.new("Folder")
espFolder.Name = "manex_esp"

local espObjs = {}
local function clearESP(model)
    local o = espObjs[model]
    if o then
        for _, inst in pairs(o) do
            if typeof(inst) == "Instance" then inst:Destroy() end
        end
        espObjs[model] = nil
    end
end

local function makeESP(model, root, color)
    local hl = Instance.new("Highlight")
    hl.Adornee = model
    hl.FillColor = color
    hl.OutlineColor = color
    hl.FillTransparency = 0.6
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = espFolder

    local bb = Instance.new("BillboardGui")
    bb.Adornee = root
    bb.Size = UDim2.new(0, 160, 0, 30)
    bb.StudsOffset = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true
    bb.Parent = espFolder

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = color
    label.TextStrokeTransparency = 0.5
    label.TextSize = 13
    label.Font = Enum.Font.GothamBold
    label.Text = ""
    label.Parent = bb

    local box = Instance.new("SelectionBox")
    box.Adornee = model
    box.Color3 = color
    box.LineThickness = 0.03
    box.SurfaceTransparency = 1
    box.Parent = espFolder

    local o = {hl = hl, bb = bb, label = label, box = box}
    espObjs[model] = o
    return o
end

safe("ESP", function()
    local acc = 0
    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end
        acc = acc + dt
        if acc < 0.1 then return end
        acc = 0

        local myRoot = getRoot()
        local wanted = {}
        if State.ESPEnabled then
            local wantP, wantN = modeFlags(State.ESPTarget)
            for _, t in ipairs(collectTargets(wantP, wantN)) do
                local m = t.model
                local r = m:FindFirstChild("HumanoidRootPart")
                local h = m:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 then
                    wanted[m] = true
                    local o = espObjs[m]
                    if not o or not o.bb.Parent then
                        clearESP(m)
                        o = makeESP(m, r, t.player and PLAYER_COLOR or NPC_COLOR)
                    end
                    o.hl.Enabled = State.ShowHighlight
                    o.box.Visible = State.ShowBox
                    local name = t.player and t.player.DisplayName or m.Name
                    if State.ShowDistance and myRoot then
                        local d = math.floor((r.Position - myRoot.Position).Magnitude)
                        o.label.Text = name .. " [" .. d .. "]"
                    else
                        o.label.Text = name
                    end
                end
            end
        end
        for m in pairs(espObjs) do
            if not wanted[m] then clearESP(m) end
        end
    end))
end)

-- ═══════════════ TRACER LINES ═══════════════
local tracerGui = Instance.new("ScreenGui")
tracerGui.Name = "manex_tracers"
tracerGui.ResetOnSpawn = false
tracerGui.IgnoreGuiInset = true
tracerGui.DisplayOrder = 998

local tracers = {}
local function clearTracer(model)
    local l = tracers[model]
    if l then l:Destroy(); tracers[model] = nil end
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

safe("Tracers", function()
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
        for m in pairs(tracers) do
            if not wanted[m] then clearTracer(m) end
        end
    end))
end)

-- ═══════════════ FX CONTAINERS ═══════════════
local fxFolder = Instance.new("Folder")
fxFolder.Name = "manex_fx"

local hatFolder = Instance.new("Folder")
hatFolder.Name = "manex_hats"

local particlesFolder = Instance.new("Folder")
particlesFolder.Name = "manex_particles"

-- ═══════════════ HIT PARTICLES ═══════════════
local Particles = {Burst = noop}
safe("Particles", function()
    function Particles.Burst(pos, color, amount)
        local part = Instance.new("Part")
        part.Size = Vector3.new(0.05, 0.05, 0.05)
        part.Transparency = 1
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.CastShadow = false
        part.CFrame = CFrame.new(pos)
        part.Parent = particlesFolder

        local att = Instance.new("Attachment")
        att.Parent = part
        local e = Instance.new("ParticleEmitter")
        e.Parent = att
        e.Enabled = false
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Color = ColorSequence.new(color)
        e.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.55),
            NumberSequenceKeypoint.new(1, 0),
        })
        e.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(1, 1),
        })
        e.Lifetime = NumberRange.new(0.25, 0.45)
        e.Speed = NumberRange.new(6, 16)
        e.SpreadAngle = Vector2.new(180, 180)
        e.Rotation = NumberRange.new(0, 360)
        e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        e:Emit(amount or 14)
        Debris:AddItem(part, 1.5)
    end
end)

-- ═══════════════ INVENTORY ═══════════════
local Inv = {listeners = {}, sig = "", tools = function() return {} end, names = function() return {} end, find = function() return nil end, poll = noop}
safe("Inventory", function()
    function Inv.tools()
        local list = {}
        local function scan(c)
            if c then
                for _, t in ipairs(c:GetChildren()) do
                    if t:IsA("Tool") then list[#list + 1] = t end
                end
            end
        end
        scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
        scan(LocalPlayer.Character)
        return list
    end
    function Inv.names()
        local names, seen = {}, {}
        for _, t in ipairs(Inv.tools()) do
            if not seen[t.Name] then
                seen[t.Name] = true
                names[#names + 1] = t.Name
            end
        end
        table.sort(names)
        return names
    end
    function Inv.find(name)
        for _, t in ipairs(Inv.tools()) do
            if t.Name == name then return t end
        end
        return nil
    end
    function Inv.poll()
        local sig = table.concat(Inv.names(), "|")
        if sig ~= Inv.sig then
            Inv.sig = sig
            for _, f in ipairs(Inv.listeners) do pcall(f) end
        end
    end
end)

-- ═══════════════ HITBOX ═══════════════
local Hitbox = {Update = noop, RestoreAll = noop}
safe("Hitbox", function()
    local savedWeapon
    local weaponBox
    local ghosts = {}

    local function restoreWeapon()
        if savedWeapon then
            local p = savedWeapon.part
            if p and p.Parent then
                pcall(function()
                    p.Size = savedWeapon.size
                    p.CanCollide = savedWeapon.cc
                    p.Massless = savedWeapon.ml
                end)
            end
            savedWeapon = nil
        end
        if weaponBox then weaponBox:Destroy(); weaponBox = nil end
    end

    local function applyWeapon(p, size)
        if not savedWeapon or savedWeapon.part ~= p then
            restoreWeapon()
            savedWeapon = {part = p, size = p.Size, cc = p.CanCollide, ml = p.Massless}
        end
        local v = Vector3.new(size, size, size)
        if p.Size ~= v then p.Size = v end
        p.CanCollide = false
        p.Massless = true
        if State.HitShow then
            if not weaponBox or not weaponBox.Parent then
                weaponBox = Instance.new("SelectionBox")
                weaponBox.LineThickness = 0.03
                weaponBox.SurfaceTransparency = 0.85
                weaponBox.Parent = fxFolder
            end
            local c = paletteColor(State.HitColor)
            weaponBox.Adornee = p
            weaponBox.Color3 = c
            weaponBox.SurfaceColor3 = c
        elseif weaponBox then
            weaponBox:Destroy(); weaponBox = nil
        end
    end

    local function clearGhost(r)
        local g = ghosts[r]
        if g then g:Destroy(); ghosts[r] = nil end
    end

    local function updateEnemies()
        local wanted = {}
        local wantP, wantN = modeFlags(State.HitTarget)
        for _, t in ipairs(collectTargets(wantP, wantN)) do
            local r = t.model:FindFirstChild("HumanoidRootPart")
            local h = t.model:FindFirstChildOfClass("Humanoid")
            if r and h and h.Health > 0 then
                wanted[r] = true
                local g = ghosts[r]
                if not g or not g.Parent then
                    g = Instance.new("BoxHandleAdornment")
                    g.Adornee = r
                    g.ZIndex = 1
                    g.Parent = fxFolder
                    ghosts[r] = g
                end
                local c = paletteColor(State.HitColor)
                g.Size = Vector3.new(State.HitSize, State.HitSize, State.HitSize)
                g.Color3 = c
                g.Transparency = State.HitShow and 0.75 or 1
            end
        end
        for r in pairs(ghosts) do
            if not wanted[r] then clearGhost(r) end
        end
    end

    function Hitbox.RestoreAll()
        restoreWeapon()
        for r in pairs(ghosts) do clearGhost(r) end
    end

    function Hitbox.Update()
        if not State.HitEnabled then
            if savedWeapon or next(ghosts) then Hitbox.RestoreAll() end
            return
        end
        if State.HitMode == "Weapon" then
            if next(ghosts) then for r in pairs(ghosts) do clearGhost(r) end end
            local char = LocalPlayer.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            local handle = tool and tool:FindFirstChild("Handle")
            if handle and handle:IsA("BasePart") then
                applyWeapon(handle, State.HitSize)
            elseif savedWeapon then
                restoreWeapon()
            end
        else
            if savedWeapon then restoreWeapon() end
            updateEnemies()
        end
    end
end)

-- ═══════════════ SWORD ESP + HIT SOUND + HIT PARTICLES ═══════════════
local HIT_PRESETS = {
    Slash    = "rbxasset://sounds/swordslash.wav",
    Lunge    = "rbxasset://sounds/swordlunge.wav",
    Unsheath = "rbxasset://sounds/unsheath.wav",
}

local function currentHitSoundId()
    if State.HitSoundPreset == "Custom" then
        local digits = tostring(State.HitSoundId or ""):match("%d+")
        if digits and #digits >= 3 then
            return "rbxassetid://" .. digits
        end
        return HIT_PRESETS.Slash
    end
    return HIT_PRESETS[State.HitSoundPreset] or HIT_PRESETS.Slash
end

local SwordFX = {Update = noop, PlayHit = noop, Cleanup = noop}
safe("SwordFX", function()
    local SWING_WINDOW = 0.7
    local hl, curTool
    local toolConns = {}
    local swingUntil, lastHit = 0, -10

    local function playHit()
        local s = Instance.new("Sound")
        s.SoundId = currentHitSoundId()
        s.Volume = math.clamp(State.HitVolume / 10, 0, 1)
        s.Parent = SoundService
        s:Play()
        Debris:AddItem(s, 4)
    end
    SwordFX.PlayHit = playHit

    local function onTouched(other)
        if State.IsDestroyed then return end
        if not (State.SwordHitSound or State.HitParticles or (State.SwordESP and State.HitFlash)) then return end
        local now = os.clock()
        if now > swingUntil or now - lastHit < 0.2 then return end
        if not other or not other.Parent then return end
        local myChar = LocalPlayer.Character
        if myChar and other:IsDescendantOf(myChar) then return end
        local m = other:FindFirstAncestorOfClass("Model")
        local h = m and m:FindFirstChildOfClass("Humanoid")
        if not h or h.Health <= 0 then return end

        lastHit = now
        if State.SwordHitSound then playHit() end
        if State.HitParticles then
            Particles.Burst(other.Position, paletteColor(State.HitParticleColor), State.HitParticleAmount)
        end
    end

    local function unbind()
        for _, c in ipairs(toolConns) do pcall(function() c:Disconnect() end) end
        toolConns = {}
    end
    local function bindPart(p)
        if p:IsA("BasePart") then
            toolConns[#toolConns + 1] = p.Touched:Connect(onTouched)
        end
    end
    local function bindTool(tool)
        unbind()
        curTool = tool
        if not tool then return end
        toolConns[#toolConns + 1] = tool.Activated:Connect(function()
            swingUntil = os.clock() + SWING_WINDOW
        end)
        for _, d in ipairs(tool:GetDescendants()) do bindPart(d) end
        toolConns[#toolConns + 1] = tool.DescendantAdded:Connect(bindPart)
    end

    track(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or State.IsDestroyed or not curTool then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            swingUntil = os.clock() + SWING_WINDOW
        end
    end))

    function SwordFX.Update()
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool ~= curTool then bindTool(tool) end

        if State.SwordESP and tool then
            if not hl or not hl.Parent then
                hl = Instance.new("Highlight")
                hl.Name = "manex_sword"
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = fxFolder
            end
            local c = paletteColor(State.SwordColor)
            local base = math.clamp(State.SwordFill / 100, 0, 1)
            local k = State.HitFlash and math.clamp(1 - (os.clock() - lastHit) / 0.25, 0, 1) or 0
            hl.Adornee = tool
            hl.FillColor = c
            hl.OutlineColor = c:Lerp(Color3.new(1, 1, 1), k)
            hl.FillTransparency = math.max(0, base - (base - 0.05) * k)
            hl.OutlineTransparency = 0
            hl.Enabled = true
        elseif hl then
            hl.Enabled = false
            hl.Adornee = nil
        end
    end

    function SwordFX.Cleanup()
        unbind()
        curTool = nil
        if hl then hl:Destroy(); hl = nil end
    end
end)

-- ═══════════════ STAR TRAIL ═══════════════
local Star = {Update = noop, DestroyAll = noop}
safe("StarTrail", function()
    local stars = {}
    local function colorSeq()
        if State.StarColor == "Rainbow" then
            local pts = {}
            for i = 0, 4 do
                pts[#pts + 1] = ColorSequenceKeypoint.new(i / 4, Color3.fromHSV((i / 5) % 1, 0.7, 1))
            end
            return ColorSequence.new(pts)
        end
        return ColorSequence.new(PALETTE[State.StarColor] or PALETTE.Purple)
    end
    local function configure(e, halo)
        local size = State.StarSize / 2 * (halo and 2.4 or 1)
        local t = math.clamp(State.StarTransparency / 100, 0, 1)
        if halo then t = math.clamp(t + 0.45, 0, 0.95) end
        local life = State.StarLife / 10
        e.Color = colorSeq()
        e.LightEmission = 1
        e.LightInfluence = 0
        e.Rate = State.StarRate
        e.Lifetime = NumberRange.new(life * 0.6, life * 1.2)
        e.Speed = NumberRange.new(0.5, 3)
        e.SpreadAngle = Vector2.new(State.StarSpread, State.StarSpread)
        e.Rotation = NumberRange.new(0, 360)
        e.RotSpeed = NumberRange.new(-60, 60)
        e.Drag = 2
        e.Acceleration = Vector3.new(0, State.StarFloat, 0)
        e.EmissionDirection = Enum.NormalId.Top
        e.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, size),
            NumberSequenceKeypoint.new(1, 0),
        })
        e.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, t),
            NumberSequenceKeypoint.new(1, 1),
        })
        local digits = tostring(State.StarTexture or ""):match("%d+")
        if digits and #digits >= 3 then
            e.Texture = "rbxassetid://" .. digits
        else
            e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        end
    end
    local function destroyStar(char)
        local s = stars[char]
        if s then
            if s.att then s.att:Destroy() end
            stars[char] = nil
        end
    end
    local function build(root)
        local att = Instance.new("Attachment")
        att.Name = "manex_star_att"
        att.Position = Vector3.new(0, -2.8, 0)
        att.Parent = root
        local e1 = Instance.new("ParticleEmitter")
        e1.Name = "manex_stars"
        e1.Enabled = false
        e1.Parent = att
        local e2 = Instance.new("ParticleEmitter")
        e2.Name = "manex_stars_halo"
        e2.Enabled = false
        e2.Parent = att
        return {att = att, e1 = e1, e2 = e2}
    end
    function Star.DestroyAll()
        for c in pairs(stars) do destroyStar(c) end
    end
    function Star.Update()
        if not State.StarEnabled then
            if next(stars) then Star.DestroyAll() end
            return
        end
        local key = table.concat({
            State.StarColor, State.StarSize, State.StarRate, State.StarLife,
            State.StarSpread, State.StarFloat, State.StarTransparency, tostring(State.StarTexture),
        }, "|")
        local wanted = {}
        for _, e in ipairs(fxModels(State.StarShow)) do
            local char = e.model
            local root = char:FindFirstChild("HumanoidRootPart")
            local hum = char:FindFirstChildOfClass("Humanoid")
            if root and hum and hum.Health > 0 then
                wanted[char] = true
                local s = stars[char]
                if not s or not s.att.Parent or s.att.Parent ~= root then
                    destroyStar(char)
                    s = build(root)
                    stars[char] = s
                end
                if s.key ~= key then
                    configure(s.e1, false)
                    configure(s.e2, true)
                    s.key = key
                end
                local moving = true
                if State.StarOnlyMoving then
                    local v = root.AssemblyLinearVelocity
                    moving = hum.MoveDirection.Magnitude > 0.1 or Vector3.new(v.X, 0, v.Z).Magnitude > 2
                end
                s.e1.Enabled = moving
                s.e2.Enabled = moving and State.StarHalo
            end
        end
        for c in pairs(stars) do
            if not wanted[c] then destroyStar(c) end
        end
    end
end)

-- ═══════════════ VISUAL HAT ═══════════════
local HAT_STYLE_ORDER = {"Farmer", "Halo", "Wizard", "Crown", "TopHat"}
local Hat = {Update = noop, Step = noop, DestroyAll = noop}
safe("Hat", function()
    local hats = {}
    local STRAW = Color3.fromRGB(226, 196, 120)
    local BAND = Color3.fromRGB(110, 70, 40)
    local GOLD = Color3.fromRGB(255, 215, 100)
    local SMOOTH = Enum.Material.SmoothPlastic

    local function cyl(h, r, y, color, mat)
        return {
            shape = "Cylinder", size = Vector3.new(h, r * 2, r * 2),
            cf = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
            color = color, mat = mat or SMOOTH,
        }
    end
    local function block(sx, sy, sz, cf, color, mat)
        return {shape = "Block", size = Vector3.new(sx, sy, sz), cf = cf, color = color, mat = mat or SMOOTH}
    end

    local STYLES = {}
    STYLES.Farmer = function(u, c)
        return {
            cyl(0.08 * u, 1.15 * u, 0.04 * u, c or STRAW),
            cyl(0.5 * u, 0.62 * u, 0.3 * u, c or STRAW),
            cyl(0.12 * u, 0.64 * u, 0.14 * u, BAND),
        }
    end
    STYLES.Halo = function(u, c)
        local out = {}
        local n = 16
        for i = 1, n do
            local a = (i / n) * math.pi * 2
            local pos = Vector3.new(math.cos(a) * 0.72 * u, 0.85 * u, math.sin(a) * 0.72 * u)
            local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
            out[#out + 1] = block(0.12 * u, 0.07 * u, 0.32 * u, CFrame.lookAt(pos, pos + tangent),
                c or Color3.fromRGB(255, 240, 170), Enum.Material.Neon)
        end
        return out
    end
    STYLES.Wizard = function(u, c)
        local col = c or Color3.fromRGB(95, 60, 190)
        return {
            cyl(0.06 * u, 1.1 * u, 0.03 * u, col),
            cyl(0.3 * u, 0.78 * u, 0.2 * u, col),
            cyl(0.3 * u, 0.58 * u, 0.5 * u, col),
            cyl(0.3 * u, 0.4 * u, 0.8 * u, col),
            cyl(0.3 * u, 0.2 * u, 1.08 * u, col),
        }
    end
    STYLES.Crown = function(u, c)
        local col = c or GOLD
        local out = {cyl(0.28 * u, 0.66 * u, 0.14 * u, col, Enum.Material.Metal)}
        for i = 1, 6 do
            local a = (i / 6) * math.pi * 2
            out[#out + 1] = block(0.16 * u, 0.34 * u, 0.16 * u,
                CFrame.new(math.cos(a) * 0.56 * u, 0.45 * u, math.sin(a) * 0.56 * u), col, Enum.Material.Metal)
        end
        return out
    end
    STYLES.TopHat = function(u, c)
        local col = c or Color3.fromRGB(28, 28, 34)
        return {
            cyl(0.05 * u, 0.95 * u, 0.03 * u, col),
            cyl(0.85 * u, 0.6 * u, 0.45 * u, col),
            cyl(0.14 * u, 0.61 * u, 0.16 * u, c or Color3.fromRGB(190, 50, 60)),
        }
    end

    local function destroyHat(char)
        local h = hats[char]
        if h then
            if h.hl then h.hl:Destroy() end
            if h.model then h.model:Destroy() end
            hats[char] = nil
        end
    end
    local function buildHat(head)
        local u = math.max(head.Size.Y, head.Size.Z) * (State.HatScale / 100)
        local over = (State.HatColor ~= "Default") and paletteColor(State.HatColor) or nil
        local descs = (STYLES[State.HatStyle] or STYLES.Farmer)(u, over)
        local model = Instance.new("Model")
        model.Name = "manex_hat"
        local parts = {}
        for _, d in ipairs(descs) do
            local p = Instance.new("Part")
            p.Anchored = true
            p.CanCollide = false
            p.CanTouch = false
            p.CanQuery = false
            p.Massless = true
            p.CastShadow = false
            p.Material = d.mat
            p.Color = d.color
            if d.shape == "Cylinder" then p.Shape = Enum.PartType.Cylinder end
            p.Size = d.size
            p.Parent = model
            parts[#parts + 1] = {part = p, cf = d.cf}
        end
        model.Parent = hatFolder
        local hl = Instance.new("Highlight")
        hl.Name = "manex_hat_glow"
        hl.Parent = fxFolder
        return {model = model, parts = parts, hl = hl}
    end

    function Hat.DestroyAll()
        for c in pairs(hats) do destroyHat(c) end
    end

    function Hat.Update()
        if not State.HatEnabled then
            if next(hats) then Hat.DestroyAll() end
            return
        end
        local wanted = {}
        for _, e in ipairs(fxModels(State.HatShow)) do
            local char = e.model
            local head = char:FindFirstChild("Head")
            local hum = char:FindFirstChildOfClass("Humanoid")
            if head and head:IsA("BasePart") and hum and hum.Health > 0 then
                wanted[char] = true
                local key = State.HatStyle .. "|" .. State.HatScale .. "|" .. State.HatColor
                    .. "|" .. head.Size.Y .. "|" .. head.Size.Z
                local h = hats[char]
                if not h or h.key ~= key or not h.model.Parent then
                    destroyHat(char)
                    h = buildHat(head)
                    h.key = key
                    hats[char] = h
                end
                h.head = head
                if State.HatColor == "Rainbow" then
                    local rc = paletteColor("Rainbow")
                    for _, p in ipairs(h.parts) do p.part.Color = rc end
                end
                local hl = h.hl
                if State.HatGlow then
                    local gc = paletteColor(State.HatGlowColor)
                    hl.Adornee = h.model
                    hl.FillColor = gc
                    hl.OutlineColor = gc
                    hl.FillTransparency = 0.55
                    hl.OutlineTransparency = 0
                    hl.DepthMode = State.HatThrough
                        and Enum.HighlightDepthMode.AlwaysOnTop
                        or Enum.HighlightDepthMode.Occluded
                    hl.Enabled = true
                else
                    hl.Enabled = false
                end
            end
        end
        for c in pairs(hats) do
            if not wanted[c] then destroyHat(c) end
        end
    end

    function Hat.Step()
        if State.IsDestroyed then return end
        for _, h in pairs(hats) do
            local head = h.head
            if head and head.Parent then
                local base = head.CFrame * CFrame.new(0, head.Size.Y / 2 + State.HatLift / 10, 0)
                for _, e in ipairs(h.parts) do
                    e.part.CFrame = base * e.cf
                end
            end
        end
    end

    track(RunService.RenderStepped:Connect(function() Hat.Step() end))
end)

-- ═══════════════ FPS / PING HUD ═══════════════
local statsGui = Instance.new("ScreenGui")
statsGui.Name = "manex_stats"
statsGui.ResetOnSpawn = false
statsGui.IgnoreGuiInset = true
statsGui.DisplayOrder = 997

local statsFrame = Instance.new("Frame")
statsFrame.Size = UDim2.new(0, 178, 0, 28)
statsFrame.Position = UDim2.new(0, 12, 0, 12)
statsFrame.BackgroundColor3 = Theme.Bg
statsFrame.BackgroundTransparency = 0.2
statsFrame.BorderSizePixel = 0
statsFrame.Active = true
statsFrame.Visible = false
statsFrame.Parent = statsGui
Instance.new("UICorner", statsFrame).CornerRadius = UDim.new(0, 8)
do
    local st = Instance.new("UIStroke", statsFrame)
    st.Color = Theme.Accent; st.Thickness = 1.2; st.Transparency = 0.4
end

local statsLabel = Instance.new("TextLabel")
statsLabel.Size = UDim2.new(1, 0, 1, 0)
statsLabel.BackgroundTransparency = 1
statsLabel.RichText = true
statsLabel.Text = "FPS --  |  Ping -- ms"
statsLabel.TextColor3 = Theme.Text
statsLabel.TextSize = 13
statsLabel.Font = Enum.Font.GothamBold
statsLabel.Parent = statsFrame

local function setStatsVisible(v)
    statsFrame.Visible = v and true or false
end

safe("StatsHUD", function()
    local sDrag, sStart, sPos
    statsFrame.InputBegan:Connect(function(input)
        if isPointer(input) then
            sDrag = true; sStart = input.Position; sPos = statsFrame.Position
        end
    end)
    statsFrame.InputEnded:Connect(function(input)
        if isPointer(input) then sDrag = false end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if sDrag and isMove(input) then
            local d = input.Position - sStart
            statsFrame.Position = UDim2.new(sPos.X.Scale, sPos.X.Offset + d.X, sPos.Y.Scale, sPos.Y.Offset + d.Y)
        end
    end))

    local GOOD = Color3.fromRGB(90, 255, 140)
    local MID  = Color3.fromRGB(255, 205, 80)
    local BAD  = Color3.fromRGB(255, 80, 80)

    local function readPing()
        local ping = 0
        pcall(function()
            ping = StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        if not ping or ping <= 0 then
            pcall(function() ping = LocalPlayer:GetNetworkPing() * 2000 end)
        end
        return math.floor((ping or 0) + 0.5)
    end

    local acc, frames = 0, 0
    track(RunService.RenderStepped:Connect(function(dt)
        if State.IsDestroyed then return end
        acc = acc + dt
        frames = frames + 1
        if acc < 0.5 then return end
        local fps = math.floor(frames / acc + 0.5)
        acc, frames = 0, 0
        if not State.StatsEnabled then return end

        local ping = readPing()
        local fc = fps >= 50 and GOOD or (fps >= 30 and MID or BAD)
        local pc = ping <= 80 and GOOD or (ping <= 150 and MID or BAD)
        statsLabel.Text = string.format(
            "FPS <font color='#%s'>%d</font>  |  Ping <font color='#%s'>%d</font> ms",
            fc:ToHex(), fps, pc:ToHex(), ping
        )
    end))
end)

-- ═══════════════ ORBIT STATE (shared by follow + dodge) ═══════════════
local Orbit = {angle = 0, boost = 0, lastModel = nil, lastUse = 0}

-- ═══════════════ AUTO ATTACK ═══════════════
local Attack = {busyUntil = 0, Tick = noop}
safe("AutoAttack", function()
    local WEAPON_WORDS = {
        "sword", "blade", "katana", "knife", "dagger", "axe", "club", "mace", "hammer",
        "spear", "lance", "scythe", "saber", "sabre", "rapier", "claymore", "machete",
        "whip", "gun", "pistol", "rifle", "shotgun", "smg", "revolver", "bow", "crossbow",
        "wand", "staff", "punch", "fist", "claw", "cannon", "launcher", "slingshot",
        "pickaxe", "weapon", "bat",
    }
    local DMG_NAMES = {"damage", "dmg", "attack", "hit"}
    local SCRIPT_WORDS = {"attack", "damage", "slash", "swing", "shoot", "fire", "stab", "hit"}

    local scoreCache = setmetatable({}, {__mode = "k"})
    local lastWarn = 0

    local function hasAny(text, words)
        for _, w in ipairs(words) do
            if text:find(w, 1, true) then return true end
        end
        return false
    end

    local function score(tool)
        local cached = scoreCache[tool]
        if cached then return cached end
        local s = 0
        if hasAny(tool.Name:lower(), WEAPON_WORDS) then s = s + 3 end
        for k in pairs(tool:GetAttributes()) do
            if hasAny(k:lower(), DMG_NAMES) then s = s + 3; break end
        end
        local scriptHits = 0
        for _, d in ipairs(tool:GetDescendants()) do
            local ln = d.Name:lower()
            if d:IsA("ValueBase") and hasAny(ln, DMG_NAMES) then
                s = s + 3
            elseif (d:IsA("BaseScript") or d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) and hasAny(ln, SCRIPT_WORDS) then
                if scriptHits < 2 then scriptHits = scriptHits + 1; s = s + 1 end
            elseif d:IsA("TouchTransmitter") then
                s = s + 2
            end
        end
        scoreCache[tool] = s
        return s
    end

    local function pickTool()
        if State.AtkItem ~= "Auto" then
            return Inv.find(State.AtkItem)
        end
        local char = LocalPlayer.Character
        local best, bestScore
        for _, t in ipairs(Inv.tools()) do
            local s = score(t)
            if s >= 2 then
                local total = s + ((t.Parent == char) and 100 or 0)
                if not bestScore or total > bestScore then best, bestScore = t, total end
            end
        end
        return best
    end

    local function warnMsg(msg)
        local now = os.clock()
        if now - lastWarn < 6 then return end
        lastWarn = now
        Stealth.Notify("manex", msg)
    end

    local function nearestInRange()
        local root = getRoot()
        if not root then return nil end
        local wantP, wantN = modeFlags(State.AtkTarget)
        local best, bestD
        for _, t in ipairs(collectTargets(wantP, wantN)) do
            local h = t.model:FindFirstChildOfClass("Humanoid")
            local r = t.model:FindFirstChild("HumanoidRootPart")
            if h and r and h.Health > 0 then
                local d = (r.Position - root.Position).Magnitude
                if d <= State.AtkRange and (not bestD or d < bestD) then
                    if not State.AtkWall or isVisible(r, t.model) then
                        best, bestD = {model = t.model, root = r}, d
                    end
                end
            end
        end
        return best
    end

    local acc = 0
    function Attack.Tick(dt)
        if not State.AtkEnabled then return end
        acc = acc + dt
        if acc < Stealth.JitterDuration(1 / math.max(State.AtkRate, 1)) then return end
        acc = 0

        local char, hum, root = LocalPlayer.Character, getHum(), getRoot()
        if not (char and hum and root) or hum.Health <= 0 then return end

        local target = nearestInRange()
        if not target then return end

        local tool = pickTool()
        if not tool then
            if State.AtkItem == "Auto" then
                warnMsg("Auto Attack: no damage item found. Pick an item manually.")
            else
                warnMsg("Auto Attack: item '" .. State.AtkItem .. "' not found in inventory.")
            end
            return
        end

        Attack.busyUntil = os.clock() + 0.4
        if tool.Parent ~= char then
            hum:EquipTool(tool)
        end
        if tool.Parent == char then
            if State.AtkFace and not State.FlyEnabled then
                local flat = Vector3.new(target.root.Position.X, root.Position.Y, target.root.Position.Z)
                if (flat - root.Position).Magnitude > 0.1 then
                    root.CFrame = CFrame.lookAt(root.Position, flat)
                end
            end
            pcall(function() tool:Activate() end)
        end
    end
end)

-- ═══════════════ ITEM SPAM ═══════════════
local Spam = {Tick = noop}
safe("ItemSpam", function()
    local acc = 0
    function Spam.Tick(dt)
        if not State.SpamEnabled or State.SpamItem == "" then return end
        if os.clock() < Attack.busyUntil then return end
        acc = acc + dt
        if acc < Stealth.JitterDuration(1 / math.max(State.SpamRate, 1)) then return end
        acc = 0

        local char, hum = LocalPlayer.Character, getHum()
        if not (char and hum) or hum.Health <= 0 then return end
        local tool = Inv.find(State.SpamItem)
        if not tool then return end

        if tool.Parent == char then
            hum:UnequipTools()
        else
            hum:EquipTool(tool)
            if State.SpamUse and tool.Parent == char then
                pcall(function() tool:Activate() end)
            end
        end
    end
end) 

-- ═══════════════ AUTO DODGE ═══════════════
local Dodge = {Trigger = function() return false end}
safe("AutoDodge", function()
    local lastDodge = 0
    local sideParams = RaycastParams.new()
    sideParams.FilterType = Enum.RaycastFilterType.Exclude
    sideParams.IgnoreWater = true

    local function spotIsSafe(from, dir, dist)
        local char = LocalPlayer.Character
        sideParams.FilterDescendantsInstances = char and {char} or {}
        if Workspace:Raycast(from, dir * dist, sideParams) then return false end
        local dest = from + dir * dist
        return Workspace:Raycast(dest, Vector3.new(0, -25, 0), sideParams) ~= nil
    end

    function Dodge.Trigger(threatPos, threatVel)
        if State.IsDestroyed or not State.DodgeEnabled then return false end
        local now = os.clock()
        if now - lastDodge < Stealth.JitterDuration(State.DodgeCooldown / 10) then return false end
        local root, hum = getRoot(), getHum()
        if not (root and hum) or hum.Health <= 0 then return false end

        local dir
        if threatVel and threatVel.Magnitude > 1 then
            dir = Vector3.new(threatVel.X, 0, threatVel.Z)
        else
            dir = Vector3.new(root.Position.X - threatPos.X, 0, root.Position.Z - threatPos.Z)
        end
        if dir.Magnitude < 0.01 then dir = root.CFrame.LookVector end
        dir = dir.Unit

        local side = Vector3.new(-dir.Z, 0, dir.X)
        local sign = (math.random(2) == 1) and 1 or -1
        lastDodge = now

        if now - Orbit.lastUse < 0.25 then
            Orbit.angle = Orbit.angle + sign * math.pi / 2
            Orbit.boost = State.DodgeDistance * 0.5
            return true
        end

        local dist = State.DodgeDistance
        local style = State.DodgeStyle

        if style == "Hop" then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
            local push = side * sign * 40
            root.AssemblyLinearVelocity = Vector3.new(push.X, 45, push.Z)
            return true
        end

        local candidates
        if style == "Backstep" and not threatVel then
            candidates = {dir, side * sign, side * -sign}
        else
            candidates = {side * sign, side * -sign}
            if not threatVel then candidates[#candidates + 1] = dir end
        end

        for _, c in ipairs(candidates) do
            if spotIsSafe(root.Position, c, dist) then
                if style == "Backstep" then
                    local v = root.AssemblyLinearVelocity
                    root.AssemblyLinearVelocity = Vector3.new(c.X * dist * 7, v.Y, c.Z * dist * 7)
                else
                    local rot = root.CFrame - root.CFrame.Position
                    local destination = CFrame.new(root.Position + c * dist) * rot
                    Stealth.Move(root, destination, dist)
                end
                return true
            end
        end

        hum:ChangeState(Enum.HumanoidStateType.Jumping)
        return true
    end

    local ATTACK_WORDS = {
        "attack", "slash", "swing", "punch", "strike", "shoot", "fire", "stab",
        "combo", "m1", "cast", "kick", "bash", "chop", "smash", "blast", "lunge",
    }
    local ACTION_PRI = {
        [Enum.AnimationPriority.Action] = true,
        [Enum.AnimationPriority.Action2] = true,
        [Enum.AnimationPriority.Action3] = true,
        [Enum.AnimationPriority.Action4] = true,
    }

    local function isAttacking(hum)
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then return false end
        local ok, list = pcall(function() return animator:GetPlayingAnimationTracks() end)
        if not ok then return false end
        for _, tr in ipairs(list) do
            local name = tr.Name
            if tr.Animation then name = name .. " " .. tr.Animation.Name end
            name = name:lower()
            for _, k in ipairs(ATTACK_WORDS) do
                if name:find(k, 1, true) then return true end
            end
            if ACTION_PRI[tr.Priority] and not tr.Looped and tr.Length > 0 and tr.TimePosition < tr.Length * 0.6 then
                return true
            end
        end
        return false
    end

    local function detectOn(kind)
        local d = State.DodgeDetect
        return d == "All" or d == kind
    end

    local projectiles = {}
    track(Workspace.DescendantAdded:Connect(function(d)
        if State.IsDestroyed or not State.DodgeEnabled or not detectOn("Projectiles") then return end
        if not d:IsA("BasePart") or d.Anchored then return end
        if d.Size.Magnitude > 12 then return end
        local m = d:FindFirstAncestorOfClass("Model")
        if m and (m:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(m)) then return end
        if #projectiles >= 150 then table.remove(projectiles, 1) end
        projectiles[#projectiles + 1] = d
    end))

    do
        local acc = 0
        track(RunService.Heartbeat:Connect(function(dt)
            if State.IsDestroyed or not State.DodgeEnabled then return end
            acc = acc + dt
            if acc < 0.05 then return end
            acc = 0

            local root, hum = getRoot(), getHum()
            if not (root and hum) or hum.Health <= 0 then return end
            local myChar = LocalPlayer.Character
            local sens = State.DodgeSens

            if detectOn("Projectiles") then
                local lateralMax = 3 + sens * 0.7
                for i = #projectiles, 1, -1 do
                    local p = projectiles[i]
                    if not p.Parent then
                        table.remove(projectiles, i)
                    elseif not (myChar and p:IsDescendantOf(myChar)) then
                        local vel = p.AssemblyLinearVelocity
                        local speed = vel.Magnitude
                        if speed > 35 then
                            local toMe = root.Position - p.Position
                            local u = vel / speed
                            local along = toMe:Dot(u)
                            if along > 1 and along < speed * 0.6 then
                                local lateral = (toMe - u * along).Magnitude
                                if lateral < lateralMax then
                                    if Dodge.Trigger(p.Position, vel) then break end
                                end
                            end
                        end
                    end
                end
            end

            if detectOn("Attacks") then
                local facingMin = 0.7 - sens * 0.06
                local wantP, wantN = modeFlags(State.DodgeTarget)
                for _, t in ipairs(collectTargets(wantP, wantN)) do
                    local m = t.model
                    local r = m:FindFirstChild("HumanoidRootPart")
                    local h = m:FindFirstChildOfClass("Humanoid")
                    if r and h and h.Health > 0 then
                        local offset = root.Position - r.Position
                        local d = offset.Magnitude
                        if d > 0.1 and d <= State.DodgeRange then
                            if r.CFrame.LookVector:Dot(offset.Unit) > facingMin and isAttacking(h) then
                                if Dodge.Trigger(r.Position, nil) then break end
                            end
                        end
                    end
                end
            end
        end))
    end

    local lastHealth
    local function hookChar(char)
        task.spawn(function()
            local h = char:WaitForChild("Humanoid", 10)
            if not h or State.IsDestroyed then return end
            lastHealth = h.Health
            track(h.HealthChanged:Connect(function(new)
                if State.IsDestroyed then return end
                if State.DodgeEnabled and detectOn("Damage") and lastHealth and new < lastHealth - 0.5 then
                    local root = getRoot()
                    if root then
                        local wantP, wantN = modeFlags(State.DodgeTarget)
                        local best, bestD
                        for _, t in ipairs(collectTargets(wantP, wantN)) do
                            local r = t.model:FindFirstChild("HumanoidRootPart")
                            local th = t.model:FindFirstChildOfClass("Humanoid")
                            if r and th and th.Health > 0 then
                                local d = (r.Position - root.Position).Magnitude
                                if d < 60 and (not bestD or d < bestD) then best, bestD = r, d end
                            end
                        end
                        if best then Dodge.Trigger(best.Position, nil) end
                    end
                end
                lastHealth = new
            end))
        end)
    end
    if LocalPlayer.Character then hookChar(LocalPlayer.Character) end
    track(LocalPlayer.CharacterAdded:Connect(hookChar))
end)

-- ═══════════════ MOVEMENT / MISC ═══════════════
local Defaults = {}
track(LocalPlayer.CharacterAdded:Connect(function() Defaults = {} end))

local function setSpeedEnabled(on)
    State.SpeedEnabled = on
    local h = getHum()
    if not h then return end
    if on then
        Defaults.walk = Defaults.walk or h.WalkSpeed
    else
        h.WalkSpeed = Defaults.walk or 16
        Defaults.walk = nil
    end
end

local function setJumpEnabled(on)
    State.JumpEnabled = on
    local h = getHum()
    if not h then return end
    if on then
        Defaults.jump = Defaults.jump or h.JumpPower
    else
        h.UseJumpPower = true
        h.JumpPower = Defaults.jump or 50
        Defaults.jump = nil
    end
end

local fovSaved
local function setFOVEnabled(on)
    State.FOVEnabled = on
    local cam = Workspace.CurrentCamera
    if not cam then return end
    if on then
        fovSaved = fovSaved or cam.FieldOfView
    else
        cam.FieldOfView = fovSaved or 70
        fovSaved = nil
    end
end

safe("FOVSetting", function()
    track(RunService.RenderStepped:Connect(function()
        if State.IsDestroyed or not State.FOVEnabled then return end
        local cam = Workspace.CurrentCamera
        if cam then cam.FieldOfView = State.FOVValue end
    end))
end)

local function findPlayer(query)
    query = tostring(query or ""):lower()
    if query == "" then return nil end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            if p.Name:lower():find(query, 1, true) or p.DisplayName:lower():find(query, 1, true) then
                return p
            end
        end
    end
    return nil
end

local function nearestModel(filter)
    local root = getRoot()
    if not root then return nil end
    local best, bestDist
    for _, t in ipairs(collectTargets(filter ~= "NPCs", filter ~= "Players")) do
        local h = t.model:FindFirstChildOfClass("Humanoid")
        local r = t.model:FindFirstChild("HumanoidRootPart")
        if h and r and h.Health > 0 then
            local d = (r.Position - root.Position).Magnitude
            if not bestDist or d < bestDist then best, bestDist = t.model, d end
        end
    end
    return best
end

local function followTarget()
    if State.FollowMode == "Name" then
        local p = findPlayer(State.NameLoopTarget)
        return p and p.Character
    end
    return nearestModel(State.FollowMode)
end

local function followModel(model, dt)
    local root = getRoot()
    local hum = getHum()
    local tr = model and model:FindFirstChild("HumanoidRootPart")
    if not (root and hum and tr) or hum.Health <= 0 then return end

    if State.OrbitEnabled then
        local c = tr.Position
        if Orbit.lastModel ~= model then
            Orbit.lastModel = model
            Orbit.angle = math.atan2(root.Position.Z - c.Z, root.Position.X - c.X)
            Orbit.boost = 0
        end
        Orbit.lastUse = os.clock()
        Orbit.angle = Orbit.angle + math.rad(State.OrbitSpeed) * dt
        Orbit.boost = Orbit.boost * math.max(0, 1 - dt * 3)

        local radius = State.TPFollowDist + Orbit.boost
        local pos = Vector3.new(
            c.X + math.cos(Orbit.angle) * radius,
            c.Y + State.OrbitHeight,
            c.Z + math.sin(Orbit.angle) * radius
        )
        root.CFrame = CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z))
        root.AssemblyLinearVelocity = Vector3.zero
    else
        Orbit.lastModel = nil
        local pos = (tr.CFrame * CFrame.new(0, 0, State.TPFollowDist)).Position
        root.CFrame = CFrame.lookAt(pos, tr.Position)
    end
end

-- main per-frame loop
safe("MainLoop", function()
    local desyncAcc, fxAcc, invAcc = 0, 0, 0
    track(RunService.Heartbeat:Connect(function(dt)
        if State.IsDestroyed then return end

        pcall(Light.Apply)
        pcall(SwordFX.Update)
        pcall(Hitbox.Update)
        pcall(Attack.Tick, dt)
        pcall(Spam.Tick, dt)
        pcall(Bhop.Tick, dt)

        fxAcc = fxAcc + dt
        if fxAcc >= 0.12 then
            fxAcc = 0
            pcall(Star.Update)
            pcall(Hat.Update)
        end

        invAcc = invAcc + dt
        if invAcc >= 1 then
            invAcc = 0
            pcall(Inv.poll)
        end

        local h = getHum()
        if h then
            if State.SpeedEnabled then h.WalkSpeed = State.SpeedValue end
            if State.JumpEnabled then
                h.UseJumpPower = true
                h.JumpPower = State.JumpValue
            end
        end

        local following = false
        if State.TPFollowEnabled then
            local m = followTarget()
            if m then
                followModel(m, dt)
                following = true
            end
        end
        if not following then Orbit.lastModel = nil end

        if State.AntiDesync then
            desyncAcc = desyncAcc + dt
            if desyncAcc >= 0.5 then
                desyncAcc = 0
                local r = getRoot()
                if r and r.Anchored then r.Anchored = false end
                pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
            end
        end
    end))
end)

-- Protection
safe("AntiAFK", function()
    track(LocalPlayer.Idled:Connect(function()
        if State.IsDestroyed or not State.AntiAFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end))
end)

safe("AntiKick", function()
    if hookmetamethod and getnamecallmethod and newcclosure then
        local old
        old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            if State.AntiKick and not State.IsDestroyed and self == LocalPlayer then
                if tostring(getnamecallmethod()):lower() == "kick" then return end
            end
            return old(self, ...)
        end))
    else
        Errors[#Errors + 1] = "AntiKick: hookmetamethod not available on this executor"
    end
end)

-- ═══════════════ GUI MOUNTING ═══════════════
-- CoreGui first; some executors/games block it, so fall back to PlayerGui.
local function mount(inst)
    local ok = pcall(function() inst.Parent = CoreGui end)
    if not ok or inst.Parent ~= CoreGui then
        pcall(function() inst.Parent = LocalPlayer:WaitForChild("PlayerGui", 5) end)
    end
    return inst
end
mount(fovGui)
mount(tracerGui)
mount(statsGui)
mount(espFolder)
mount(fxFolder)
mount(hatFolder)
mount(particlesFolder)

-- ═══════════════ SHUTDOWN ═══════════════
local uiRef = {}
local function Shutdown()
    if State.IsDestroyed then return end
    State.IsDestroyed = true
    pcall(Fly.Set, false)
    pcall(function() RunService:UnbindFromRenderStep("manex_aim") end)
    for _, c in ipairs(rtConns) do pcall(function() c:Disconnect() end) end
    pcall(Hitbox.RestoreAll)
    pcall(SwordFX.Cleanup)
    pcall(Star.DestroyAll)
    pcall(Hat.DestroyAll)
    pcall(Light.RestoreAll)
    local h = getHum()
    if h then
        if Defaults.walk then h.WalkSpeed = Defaults.walk end
        if Defaults.jump then h.JumpPower = Defaults.jump end
    end
    local cam = Workspace.CurrentCamera
    if cam and fovSaved then cam.FieldOfView = fovSaved end
    pcall(function() espFolder:Destroy() end)
    pcall(function() fxFolder:Destroy() end)
    pcall(function() hatFolder:Destroy() end)
    pcall(function() particlesFolder:Destroy() end)
    pcall(function() tracerGui:Destroy() end)
    pcall(function() statsGui:Destroy() end)
    pcall(function() fovGui:Destroy() end)
    if uiRef.gui then pcall(function() uiRef.gui:Destroy() end) end
end

-- ═══════════════ UI BUILDER (guaranteed to show something) ═══════════════
local uiBuilt = safe("UI", function()
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "manex_premium_043"
    ScreenGui.ResetOnSpawn = false
    ScreenGui.IgnoreGuiInset = true
    ScreenGui.DisplayOrder = 999
    mount(ScreenGui)
    uiRef.gui = ScreenGui

    local Main = Instance.new("Frame")
    Main.AnchorPoint = Vector2.new(0.5, 0.5)
    Main.Size = UDim2.new(0, 880, 0, 500)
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
            w, h = math.min(880, vp.X - 40), math.min(500, vp.Y - 40)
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
    headerLine.Size = UDim2.new(1, 0, 0, 2)
    headerLine.Position = UDim2.new(0, 0, 1, -2)
    headerLine.BackgroundColor3 = Theme.Accent
    headerLine.BorderSizePixel = 0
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
    DestroyBtn.MouseButton1Click:Connect(Shutdown)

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
    iconStroke.Color = Theme.Accent
    iconStroke.Thickness = 2

    local iconGlow = Instance.new("UIStroke", FloatingIcon)
    iconGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    iconGlow.Color = Theme.Accent
    iconGlow.Thickness = 4
    iconGlow.Transparency = 0.7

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
        if input.KeyCode == Enum.KeyCode.RightControl then
            setMinimized(not State.IsMinimized)
        end
    end))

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

    local Sidebar = Instance.new("Frame")
    Sidebar.Size = UDim2.new(0, 170, 1, -50)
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
    sidePad.PaddingTop = UDim.new(0, 12)

    local cardRegistry = {}
    local SearchBox = Instance.new("TextBox")
    SearchBox.LayoutOrder = 0
    SearchBox.Size = UDim2.new(1, -20, 0, 30)
    SearchBox.BackgroundColor3 = Theme.Item
    SearchBox.TextColor3 = Theme.Text
    SearchBox.PlaceholderText = "Search modules..."
    SearchBox.PlaceholderColor3 = Theme.TextDim
    SearchBox.Text = ""
    SearchBox.TextSize = 12
    SearchBox.Font = Enum.Font.Gotham
    SearchBox.BorderSizePixel = 0
    SearchBox.ClearTextOnFocus = false
    SearchBox.Parent = Sidebar
    Instance.new("UICorner", SearchBox).CornerRadius = UDim.new(0, 6)

    SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        local q = SearchBox.Text:lower()
        for _, entry in ipairs(cardRegistry) do
            entry.card.Visible = (q == "" or entry.text:find(q, 1, true) ~= nil)
        end
    end)

    local ContentArea = Instance.new("Frame")
    ContentArea.Size = UDim2.new(1, -180, 1, -65)
    ContentArea.Position = UDim2.new(0, 175, 0, 55)
    ContentArea.BackgroundTransparency = 1
    ContentArea.Parent = Main

    local tabOrder = 0
    local function CreateTab(name, iconText)
        tabOrder = tabOrder + 1
        local tabBtn = Instance.new("TextButton")
        tabBtn.LayoutOrder = tabOrder
        tabBtn.Size = UDim2.new(1, -20, 0, 40)
        tabBtn.BackgroundColor3 = Theme.Item
        tabBtn.Text = "  " .. iconText .. "   " .. name
        tabBtn.TextColor3 = Theme.TextDim
        tabBtn.TextSize = 13
        tabBtn.Font = Enum.Font.GothamBold
        tabBtn.TextXAlignment = Enum.TextXAlignment.Left
        tabBtn.BorderSizePixel = 0
        tabBtn.Parent = Sidebar
        Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 6)

        local activeIndicator = Instance.new("Frame", tabBtn)
        activeIndicator.Size = UDim2.new(0, 3, 0, 20)
        activeIndicator.Position = UDim2.new(0, 0, 0.5, -10)
        activeIndicator.BackgroundColor3 = Theme.Accent
        activeIndicator.BorderSizePixel = 0
        activeIndicator.Visible = false
        Instance.new("UICorner", activeIndicator).CornerRadius = UDim.new(1, 0)

        local page = Instance.new("Frame")
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.Visible = false
        page.Parent = ContentArea

        local pageScroll = Instance.new("ScrollingFrame")
        pageScroll.Size = UDim2.new(1, 0, 1, 0)
        pageScroll.BackgroundTransparency = 1
        pageScroll.BorderSizePixel = 0
        pageScroll.ScrollBarThickness = 3
        pageScroll.ScrollBarImageColor3 = Theme.Accent
        pageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        pageScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
        pageScroll.Parent = page

        local pageList = Instance.new("UIListLayout", pageScroll)
        pageList.Padding = UDim.new(0, 8)
        pageList.SortOrder = Enum.SortOrder.LayoutOrder
        local pagePad = Instance.new("UIPadding", pageScroll)
        pagePad.PaddingRight = UDim.new(0, 10)
        pagePad.PaddingBottom = UDim.new(0, 10)

        tabBtn.MouseButton1Click:Connect(function()
            for _, p in pairs(ContentArea:GetChildren()) do
                if p:IsA("Frame") then p.Visible = false end
            end
            for _, b in pairs(Sidebar:GetChildren()) do
                if b:IsA("TextButton") and b ~= SearchBox then
                    b.BackgroundColor3 = Theme.Item
                    b.TextColor3 = Theme.TextDim
                    local ind = b:FindFirstChildOfClass("Frame")
                    if ind then ind.Visible = false end
                end
            end
            page.Visible = true
            tabBtn.TextColor3 = Theme.Text
            activeIndicator.Visible = true
        end)
        return pageScroll
    end

    local combatPage  = CreateTab("Combat", "⚔")
    local visualPage  = CreateTab("Visuals", "👁")
    local itemsPage   = CreateTab("Items", "🎒")
    local movePage    = CreateTab("Movement", "⚡")
    local protectPage = CreateTab("Protection", "🛡")

    combatPage.Parent.Visible = true
    for _, b in ipairs(Sidebar:GetChildren()) do
        if b:IsA("TextButton") and b ~= SearchBox then
            b.TextColor3 = Theme.Text
            local ind = b:FindFirstChildOfClass("Frame")
            if ind then ind.Visible = true end
            break
        end
    end

    local Footer = Instance.new("TextLabel")
    Footer.LayoutOrder = 100
    Footer.Size = UDim2.new(1, -20, 0, 20)
    Footer.BackgroundTransparency = 1
    Footer.Text = "manex 0.43  |  RightCtrl = hide"
    Footer.TextColor3 = Theme.TextDim
    Footer.TextSize = 10
    Footer.Font = Enum.Font.Gotham
    Footer.Parent = Sidebar

    local function nextOrder(p)
        local n = (p:GetAttribute("n") or 0) + 1
        p:SetAttribute("n", n)
        return n
    end

    local function G(k) return function() return State[k] end end
    local function S(k) return function(v) State[k] = v end end

    local function makeSwitch(parent, default, cb, wide)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(0, 40, 0, 22)
        bg.Position = UDim2.new(1, -40, 0.5, -11)
        bg.BackgroundColor3 = default and Theme.ToggleOn or Theme.ToggleOff
        bg.BorderSizePixel = 0
        bg.Parent = parent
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
        btn.Parent = wide and parent or bg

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
        holder.LayoutOrder = nextOrder(parent)
        holder.Size = UDim2.new(1, 0, 0, 28)
        holder.BackgroundTransparency = 1
        holder.Parent = parent
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -50, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Theme.Text
        lbl.TextSize = 13
        lbl.Font = Enum.Font.Gotham
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = holder
        makeSwitch(holder, default, cb, true)
    end

    local function addSlider(parent, text, min, max, def, cb)
        local holder = Instance.new("Frame")
        holder.LayoutOrder = nextOrder(parent)
        holder.Size = UDim2.new(1, 0, 0, 46)
        holder.BackgroundTransparency = 1
        holder.Parent = parent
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

        local fill = Instance.new("Frame")
        fill.BackgroundColor3 = Theme.Accent
        fill.BorderSizePixel = 0
        fill.Parent = trk
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 16, 0, 16)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.Parent = trk
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local function setVisual(v)
            local f = math.clamp((v - min) / (max - min), 0, 1)
            val.Text = tostring(v)
            fill.Size = UDim2.new(f, 0, 1, 0)
            knob.Position = UDim2.new(f, -8, 0.5, -8)
        end
        setVisual(def)

        local sliding = false
        local function updateFromX(x)
            local abs = trk.AbsolutePosition.X
            local size = trk.AbsoluteSize.X
            if size <= 0 then return end
            local f = math.clamp((x - abs) / size, 0, 1)
            local v = math.floor(min + (max - min) * f + 0.5)
            setVisual(v)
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
    end

    local function addTextBox(parent, placeholder, cb)
        local txt = Instance.new("TextBox")
        txt.LayoutOrder = nextOrder(parent)
        txt.Size = UDim2.new(1, 0, 0, 32)
        txt.BackgroundColor3 = Theme.Item
        txt.TextColor3 = Theme.Text
        txt.PlaceholderText = placeholder
        txt.PlaceholderColor3 = Theme.TextDim
        txt.Text = ""
        txt.TextSize = 13
        txt.Font = Enum.Font.Gotham
        txt.BorderSizePixel = 0
        txt.ClearTextOnFocus = false
        txt.Parent = parent
        Instance.new("UICorner", txt).CornerRadius = UDim.new(0, 6)
        txt.FocusLost:Connect(function()
            if cb then cb(txt.Text) end
        end)
    end

    local function addButton(parent, text, cb)
        local b = Instance.new("TextButton")
        b.LayoutOrder = nextOrder(parent)
        b.Size = UDim2.new(1, 0, 0, 32)
        b.BackgroundColor3 = Theme.Item
        b.Text = text
        b.TextColor3 = Theme.Text
        b.TextSize = 13
        b.Font = Enum.Font.GothamBold
        b.BorderSizePixel = 0
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function() if cb then cb(b) end end)
        return b
    end

    local function addCycle(parent, label, options, get, set)
        addButton(parent, label .. ": " .. tostring(get()), function(b)
            local idx = table.find(options, get()) or 0
            set(options[idx % #options + 1])
            b.Text = label .. ": " .. tostring(get())
        end)
    end

    local function addNote(parent, text)
        local t = Instance.new("TextLabel")
        t.LayoutOrder = nextOrder(parent)
        t.Size = UDim2.new(1, 0, 0, 30)
        t.BackgroundTransparency = 1
        t.Text = text
        t.TextColor3 = Theme.TextDim
        t.TextSize = 11
        t.TextWrapped = true
        t.Font = Enum.Font.Gotham
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.TextYAlignment = Enum.TextYAlignment.Top
        t.Parent = parent
    end

    local function addCard(parent, title, get, set, open)
        local card = Instance.new("Frame")
        card.LayoutOrder = nextOrder(parent)
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Theme.Panel
        card.BorderSizePixel = 0
        card.Parent = parent
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
        local cl = Instance.new("UIListLayout", card)
        cl.Padding = UDim.new(0, 4)
        cl.SortOrder = Enum.SortOrder.LayoutOrder
        local cp = Instance.new("UIPadding", card)
        cp.PaddingTop = UDim.new(0, 4); cp.PaddingBottom = UDim.new(0, 8)
        cp.PaddingLeft = UDim.new(0, 10); cp.PaddingRight = UDim.new(0, 10)

        cardRegistry[#cardRegistry + 1] = {card = card, text = title:lower()}

        local head = Instance.new("Frame")
        head.LayoutOrder = 1
        head.Size = UDim2.new(1, 0, 0, 32)
        head.BackgroundTransparency = 1
        head.Parent = card

        local dot
        if get then
            dot = Instance.new("Frame")
            dot.Size = UDim2.new(0, 8, 0, 8)
            dot.Position = UDim2.new(0, 0, 0.5, -4)
            dot.BackgroundColor3 = get() and Theme.Accent or Theme.TextDim
            dot.BorderSizePixel = 0
            Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
            dot.Parent = head
            end

            local titleBtn = Instance.new("TextButton")
        titleBtn.Position = UDim2.new(0, dot and 16 or 0, 0, 0)
        titleBtn.Size = UDim2.new(1, (get and -68 or -16) - (dot and 16 or 0), 1, 0)
        titleBtn.BackgroundTransparency = 1
        titleBtn.TextColor3 = Theme.Text
        titleBtn.TextSize = 13
        titleBtn.Font = Enum.Font.GothamBold
        titleBtn.TextXAlignment = Enum.TextXAlignment.Left
        titleBtn.Parent = head

        local body = Instance.new("Frame")
        body.LayoutOrder = 2
        body.Size = UDim2.new(1, 0, 0, 0)
        body.AutomaticSize = Enum.AutomaticSize.Y
        body.BackgroundTransparency = 1
        body.Visible = open and true or false
        body.Parent = card
        local bl = Instance.new("UIListLayout", body)
        bl.Padding = UDim.new(0, 8)
        bl.SortOrder = Enum.SortOrder.LayoutOrder

        local function refresh()
            titleBtn.Text = (body.Visible and "-  " or "+  ") .. title
        end
        refresh()
        titleBtn.MouseButton1Click:Connect(function()
            body.Visible = not body.Visible
            refresh()
        end)

        if get then
            local wrappedSet = function(v)
                dot.BackgroundColor3 = v and Theme.Accent or Theme.TextDim
                set(v)
            end
            makeSwitch(head, get(), wrappedSet, false)
        end
        return body
    end

    local function addItemPicker(parent, get, set, withAuto)
        local box = Instance.new("ScrollingFrame")
        box.LayoutOrder = nextOrder(parent)
        box.Size = UDim2.new(1, 0, 0, 118)
        box.BackgroundColor3 = Theme.Item
        box.BorderSizePixel = 0
        box.ScrollBarThickness = 3
        box.ScrollBarImageColor3 = Theme.Accent
        box.AutomaticCanvasSize = Enum.AutomaticSize.Y
        box.CanvasSize = UDim2.new(0, 0, 0, 0)
        box.Parent = parent
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
        local ll = Instance.new("UIListLayout", box)
        ll.Padding = UDim.new(0, 4)
        ll.SortOrder = Enum.SortOrder.LayoutOrder
        local pd = Instance.new("UIPadding", box)
        pd.PaddingTop = UDim.new(0, 4); pd.PaddingBottom = UDim.new(0, 4)
        pd.PaddingLeft = UDim.new(0, 4); pd.PaddingRight = UDim.new(0, 4)

        local function rebuild()
            for _, c in ipairs(box:GetChildren()) do
                if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
            end
            local names = {}
            if withAuto then names[1] = "Auto" end
            for _, n in ipairs(Inv.names()) do names[#names + 1] = n end
            if #names == 0 then
                local l = Instance.new("TextLabel")
                l.Size = UDim2.new(1, 0, 0, 26)
                l.BackgroundTransparency = 1
                l.Text = "(no items in inventory)"
                l.TextColor3 = Theme.TextDim
                l.TextSize = 12
                l.Font = Enum.Font.Gotham
                l.Parent = box
                return
            end
            for i, n in ipairs(names) do
                local b = Instance.new("TextButton")
                b.LayoutOrder = i
                b.Size = UDim2.new(1, -6, 0, 26)
                b.BackgroundColor3 = (get() == n) and Theme.Accent or Theme.Bg
                b.Text = (n == "Auto") and "Auto (damage items only)" or n
                b.TextColor3 = Theme.Text
                b.TextSize = 12
                b.Font = Enum.Font.GothamBold
                b.BorderSizePixel = 0
                b.Parent = box
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
                b.MouseButton1Click:Connect(function()
                    set(n)
                    rebuild()
                end)
            end
        end

        Inv.listeners[#Inv.listeners + 1] = rebuild
        rebuild()
    end

    -- ═══ COMBAT ═══
    do
        local c = addCard(combatPage, "Auto Aim", G("AutoLock"), S("AutoLock"), true)
        addCycle(c, "Target", TARGETS, G("AimTarget"), S("AimTarget"))
        addCycle(c, "Aim Part", {"Head", "Torso", "HumanoidRootPart"}, G("AimPart"), S("AimPart"))
        addCycle(c, "Priority", {"Distance", "Crosshair"}, G("AimPriority"), S("AimPriority"))
        addToggle(c, "Wall Check (visible only)", State.WallCheck, S("WallCheck"))
        addToggle(c, "Face Target (body)", State.FaceTarget, S("FaceTarget"))
        addSlider(c, "Range (studs)", 10, 500, State.Range, S("Range"))
        addSlider(c, "Smoothness", 0, 100, State.AimSmooth, S("AimSmooth"))

        c = addCard(combatPage, "FOV Circle", G("CircleEnabled"), S("CircleEnabled"), false)
        addToggle(c, "Limit Aim To Circle", State.CircleLimit, S("CircleLimit"))
        addSlider(c, "Radius", 30, 500, State.CircleRadius, S("CircleRadius"))
        addSlider(c, "Thickness", 1, 8, State.CircleThickness, S("CircleThickness"))
        addSlider(c, "Fill (%)", 0, 60, State.CircleFill, S("CircleFill"))
        addCycle(c, "Color", PALETTE_ORDER, G("CircleColor"), S("CircleColor"))

        c = addCard(combatPage, "Hitbox", G("HitEnabled"), S("HitEnabled"), false)
        addCycle(c, "Mode", {"Weapon", "Enemies"}, G("HitMode"), S("HitMode"))
        addNote(c, "Weapon mode really extends your tool's reach. Enemies mode is a visual preview only; it never resizes another player's real part.")
        addCycle(c, "Enemy Target", TARGETS, G("HitTarget"), S("HitTarget"))
        addSlider(c, "Size (studs)", 2, 60, State.HitSize, S("HitSize"))
        addToggle(c, "Show Box", State.HitShow, S("HitShow"))
        addCycle(c, "Box Color", PALETTE_ORDER, G("HitColor"), S("HitColor"))

        c = addCard(combatPage, "Auto Dodge", G("DodgeEnabled"), S("DodgeEnabled"), false)
        addCycle(c, "Target", TARGETS, G("DodgeTarget"), S("DodgeTarget"))
        addCycle(c, "Detect", {"All", "Attacks", "Projectiles", "Damage"}, G("DodgeDetect"), S("DodgeDetect"))
        addCycle(c, "Style", {"Blink", "Backstep", "Hop"}, G("DodgeStyle"), S("DodgeStyle"))
        addSlider(c, "Sensitivity", 1, 10, State.DodgeSens, S("DodgeSens"))
        addSlider(c, "Detect Range (studs)", 5, 40, State.DodgeRange, S("DodgeRange"))
        addSlider(c, "Dodge Distance (studs)", 4, 24, State.DodgeDistance, S("DodgeDistance"))
        addSlider(c, "Cooldown (x0.1s)", 1, 20, State.DodgeCooldown, S("DodgeCooldown"))
    end

    -- ═══ VISUALS ═══
    do
        local c = addCard(visualPage, "ESP", G("ESPEnabled"), S("ESPEnabled"), true)
        addCycle(c, "Target", TARGETS, G("ESPTarget"), S("ESPTarget"))
        addToggle(c, "Highlight", State.ShowHighlight, S("ShowHighlight"))
        addToggle(c, "Distance", State.ShowDistance, S("ShowDistance"))
        addToggle(c, "Box", State.ShowBox, S("ShowBox"))

        c = addCard(visualPage, "Tracer Lines", G("TracerEnabled"), S("TracerEnabled"), false)
        addCycle(c, "Target", TARGETS, G("TracerTarget"), S("TracerTarget"))

        c = addCard(visualPage, "Sword ESP + Hit FX", G("SwordESP"), S("SwordESP"), false)
        addCycle(c, "Color", PALETTE_ORDER, G("SwordColor"), S("SwordColor"))
        addSlider(c, "Fill Transparency (%)", 0, 100, State.SwordFill, S("SwordFill"))
        addToggle(c, "Hit Flash", State.HitFlash, S("HitFlash"))
        addToggle(c, "Hit Sound", State.SwordHitSound, S("SwordHitSound"))
        addCycle(c, "Sound", {"Slash", "Lunge", "Unsheath", "Custom"}, G("HitSoundPreset"), S("HitSoundPreset"))
        addTextBox(c, "Custom sound ID (Sound = Custom)", S("HitSoundId"))
        addSlider(c, "Volume", 1, 10, State.HitVolume, S("HitVolume"))
        addButton(c, "Play Test Sound", function() SwordFX.PlayHit() end)
        addToggle(c, "Hit Particles", State.HitParticles, S("HitParticles"))
        addCycle(c, "Particle Color", PALETTE_ORDER, G("HitParticleColor"), S("HitParticleColor"))
        addSlider(c, "Particle Amount", 4, 40, State.HitParticleAmount, S("HitParticleAmount"))

        c = addCard(visualPage, "Effects Range", nil, nil, false)
        addNote(c, "Used by Star Trail and Hat when Show On is Players, NPCs or Everyone.")
        addSlider(c, "Range (studs)", 20, 300, State.FxRange, S("FxRange"))

        c = addCard(visualPage, "Star Trail", G("StarEnabled"), S("StarEnabled"), false)
        addCycle(c, "Show On", SHOW_ON, G("StarShow"), S("StarShow"))
        addCycle(c, "Color", PALETTE_ORDER, G("StarColor"), S("StarColor"))
        addSlider(c, "Size", 1, 10, State.StarSize, S("StarSize"))
        addSlider(c, "Amount (per sec)", 2, 60, State.StarRate, S("StarRate"))
        addSlider(c, "Lifetime (x0.1s)", 3, 30, State.StarLife, S("StarLife"))
        addSlider(c, "Spread (deg)", 0, 180, State.StarSpread, S("StarSpread"))
        addSlider(c, "Float Up", 0, 10, State.StarFloat, S("StarFloat"))
        addSlider(c, "Transparency (%)", 0, 90, State.StarTransparency, S("StarTransparency"))
        addToggle(c, "Glow Halo", State.StarHalo, S("StarHalo"))
        addToggle(c, "Only While Moving", State.StarOnlyMoving, S("StarOnlyMoving"))
        addTextBox(c, "Custom star texture ID (optional)", S("StarTexture"))

        c = addCard(visualPage, "Hat", G("HatEnabled"), S("HatEnabled"), false)
        addCycle(c, "Show On", SHOW_ON, G("HatShow"), S("HatShow"))
        addCycle(c, "Style", HAT_STYLE_ORDER, G("HatStyle"), S("HatStyle"))
        addCycle(c, "Color", HAT_COLORS, G("HatColor"), S("HatColor"))
        addSlider(c, "Size (%)", 50, 200, State.HatScale, S("HatScale"))
        addSlider(c, "Height (x0.1 stud)", -10, 20, State.HatLift, S("HatLift"))
        addToggle(c, "ESP Glow", State.HatGlow, S("HatGlow"))
        addCycle(c, "Glow Color", PALETTE_ORDER, G("HatGlowColor"), S("HatGlowColor"))
        addToggle(c, "See Through Walls", State.HatThrough, S("HatThrough"))

        c = addCard(visualPage, "FPS / Ping", G("StatsEnabled"), function(v)
            State.StatsEnabled = v
            setStatsVisible(v)
        end, false)
        addNote(c, "Draggable box, stays visible when the menu is minimized.")

        c = addCard(visualPage, "Light", G("LightEnabled"), function(v)
            State.LightEnabled = v
            if not v then Light.RestoreAll() end
        end, false)
        addCycle(c, "Mode", {"Fullbright", "Bright"}, G("LightMode"), function(v)
            State.LightMode = v
            Light.RestoreAll()
        end)
        addSlider(c, "Brightness (Bright mode)", 0, 10, State.LightValue, S("LightValue"))

        c = addCard(visualPage, "Camera FOV", G("FOVEnabled"), setFOVEnabled, false)
        addSlider(c, "FOV", 30, 120, State.FOVValue, S("FOVValue"))
    end

    -- ═══ ITEMS ═══
    do
        local c = addCard(itemsPage, "Auto Attack", G("AtkEnabled"), S("AtkEnabled"), true)
        addNote(c, "Attacks the nearest target in range. Auto only uses items detected as damage dealers; pick an item below to force it.")
        addCycle(c, "Target", TARGETS, G("AtkTarget"), S("AtkTarget"))
        addSlider(c, "Range (studs)", 4, 60, State.AtkRange, S("AtkRange"))
        addSlider(c, "Speed (hits/sec)", 1, 20, State.AtkRate, S("AtkRate"))
        addToggle(c, "Face Target", State.AtkFace, S("AtkFace"))
        addToggle(c, "Wall Check", State.AtkWall, S("AtkWall"))
        addItemPicker(c, G("AtkItem"), S("AtkItem"), true)

        c = addCard(itemsPage, "Item Spam (equip / unequip)", G("SpamEnabled"), S("SpamEnabled"), true)
        addNote(c, "Pick an item, then it is equipped and unequipped over and over. Auto Attack takes priority while it has a target.")
        addSlider(c, "Speed (switches/sec)", 1, 30, State.SpamRate, S("SpamRate"))
        addToggle(c, "Use Item When Equipped", State.SpamUse, S("SpamUse"))
        addItemPicker(c, G("SpamItem"), S("SpamItem"), false)
    end

    -- ═══ MOVEMENT ═══
    do
        local c = addCard(movePage, "Speed", G("SpeedEnabled"), setSpeedEnabled, true)
        addSlider(c, "Walk Speed", 16, 200, State.SpeedValue, S("SpeedValue"))

        c = addCard(movePage, "Jump Power", G("JumpEnabled"), setJumpEnabled, false)
        addSlider(c, "Jump Value", 50, 300, State.JumpValue, S("JumpValue"))

        c = addCard(movePage, "Bhop", G("BhopEnabled"), S("BhopEnabled"), false)
        addCycle(c, "Mode", {"Auto", "Hold"}, G("BhopMode"), S("BhopMode"))
        addNote(c, "Auto hops while you're moving. Hold follows the touch jump button (or Space on PC).")
        addToggle(c, "Speed Gain Per Hop", State.BhopSpeedGain, S("BhopSpeedGain"))
        addSlider(c, "Gain Per Hop", 1, 10, State.BhopGainStep, S("BhopGainStep"))
        addSlider(c, "Max Bonus Speed", 5, 100, State.BhopMaxBoost, S("BhopMaxBoost"))
        addToggle(c, "Air Strafe Assist", State.BhopAir, S("BhopAir"))

        c = addCard(movePage, "Fly (Space up, LeftCtrl down)", G("FlyEnabled"), function(v) Fly.Set(v) end, false)
        addSlider(c, "Fly Speed", 10, 300, State.FlySpeed, S("FlySpeed"))

        c = addCard(movePage, "Follow / Orbit", G("TPFollowEnabled"), S("TPFollowEnabled"), false)
        addCycle(c, "Follow", {"All", "Players", "NPCs", "Name"}, G("FollowMode"), S("FollowMode"))
        addTextBox(c, "Player name (Follow = Name, partial ok)", S("NameLoopTarget"))
        addToggle(c, "Orbit (circle around target)", State.OrbitEnabled, S("OrbitEnabled"))
        addSlider(c, "Radius", 1, 30, State.TPFollowDist, S("TPFollowDist"))
        addSlider(c, "Orbit Speed (deg/s)", 30, 720, State.OrbitSpeed, S("OrbitSpeed"))
        addSlider(c, "Orbit Height", 0, 15, State.OrbitHeight, S("OrbitHeight"))
    end

    -- ═══ PROTECTION + DIAGNOSTICS ═══
    do
        local c = addCard(protectPage, "Core Protection", nil, nil, true)
        addToggle(c, "Anti AFK", State.AntiAFK, S("AntiAFK"))
        addToggle(c, "Anti Kick (needs hookmetamethod)", State.AntiKick, S("AntiKick"))
        addToggle(c, "Anti Desync (best effort)", State.AntiDesync, S("AntiDesync"))

        c = addCard(protectPage, "Stealth / Anti-Ban", G("StealthEnabled"), S("StealthEnabled"), true)
        addNote(c, "Reduces obvious automation signatures: exact-interval actions, instant teleports, a stream of notifications. No script can guarantee a game won't ban you.")
        addToggle(c, "Randomize Timing", State.StealthJitter, S("StealthJitter"))
        addToggle(c, "Smooth Teleports", State.StealthSmooth, S("StealthSmooth"))
        addToggle(c, "Silent Notifications", State.StealthSilent, S("StealthSilent"))

        c = addCard(protectPage, "Diagnostics", nil, nil, true)
        if #Errors == 0 then
            addNote(c, "All modules loaded cleanly.")
        else
            addNote(c, #Errors .. " module(s) failed to load and were disabled; everything else still works:")
            for _, e in ipairs(Errors) do
                addNote(c, "• " .. e)
            end
        end
        addButton(c, "Copy Error Log To Notification", function()
            Stealth.Notify("manex diagnostics", #Errors .. " error(s). Check the Diagnostics card.")
        end)
    end
end)

if uiBuilt then
    print("[manex] UI 0.43 loaded, " .. #Errors .. " module error(s)")
    pcall(function() StarterGui:SetCore("SendNotification", {Title = "manex", Text = "Loaded (" .. #Errors .. " warnings)", Duration = 3}) end)
else
    -- Absolute last resort: the menu itself failed. Show a plain red box with
    -- the reason so it's never a silent failure again.
    warn("[manex] UI FAILED TO BUILD: " .. tostring(Errors[#Errors]))
    local eg = Instance.new("ScreenGui")
    eg.Name = "manex_error"
    eg.ResetOnSpawn = false
    eg.IgnoreGuiInset = true
    mount(eg)
    local box = Instance.new("Frame")
    box.AnchorPoint = Vector2.new(0.5, 0.5)
    box.Position = UDim2.new(0.5, 0, 0.5, 0)
    box.Size = UDim2.new(0, 420, 0, 160)
    box.BackgroundColor3 = Color3.fromRGB(30, 10, 10)
    box.BorderSizePixel = 0
    box.Parent = eg
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", box)
    stroke.Color = Theme.Bad
    stroke.Thickness = 2
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -24, 1, -24)
    lbl.Position = UDim2.new(0, 12, 0, 12)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = Color3.fromRGB(255, 220, 220)
    lbl.TextWrapped = true
    lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham
    lbl.TextYAlignment = Enum.TextYAlignment.Top
    lbl.Text = "manex UI failed to build.\n\n" .. tostring(Errors[#Errors] or "unknown error")
    lbl.Parent = box
end

-- ============================================================================
-- VORTEX ELITE // v8.0 OMEGA - BLOX FRUITS FINAL INTEGRATED BUILD
-- ============================================================================

local Config = {
    HubTitle = "VORTEX ELITE",
    Version = "v8.0 // BF OMEGA",
    ToggleKey = Enum.KeyCode.RightShift,
    ScanRadius = 1500,
    CombatDistance = 12,
    CombatHeight = 7,
    MinHeight = 4,
    MaxHeight = 20,
    MinDistance = 6,
    MaxDistance = 25,
    TweenSpeed = 240,
    DefaultWalkSpeed = 16,
    DefaultJumpPower = 50,
    LoopDelay = 0.22,
    SkillCooldown = 1.4,
    Theme = {
        Bg = Color3.fromRGB(12, 14, 21),
        Panel = Color3.fromRGB(19, 23, 34),
        Card = Color3.fromRGB(28, 33, 48),
        Accent = Color3.fromRGB(45, 205, 245),
        Secondary = Color3.fromRGB(155, 105, 255),
        Success = Color3.fromRGB(45, 200, 130),
        Warning = Color3.fromRGB(245, 165, 45),
        Danger = Color3.fromRGB(235, 70, 95),
        Text = Color3.fromRGB(246, 249, 255),
        SubText = Color3.fromRGB(166, 178, 205),
        Muted = Color3.fromRGB(58, 66, 86),
        Border = Color3.fromRGB(55, 145, 195)
    }
}

-- 1. SERVICES & PLAYER
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local StatusLabel = nil
local ToastDispatch = nil

local function getUiParent()
    local ok, cg = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and cg then
        local testOk = pcall(function()
            return cg:FindFirstChild("Test")
        end)
        if testOk then
            return cg
        end
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local UiParent = getUiParent()

local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getRoot()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

-- 2. STATE & TELEMETRY
local WeaponModes = {"All", "Melee", "Sword", "Fruit"}

local State = {
    AutoMob = false,
    AutoChest = false,
    AutoFruit = false,
    AutoHaki = false,
    AutoSkills = false,
    NoClip = false,
    SpeedHack = false,
    JumpHack = false,
    ESP = false,
    WeaponModeIndex = 1,
    CombatHeight = Config.CombatHeight,
    CombatDistance = Config.CombatDistance,
    ActiveTween = nil,
    CurrentTarget = nil,
    LastSkillTime = 0,
    LastHakiTime = 0,
    StatusText = "Ready",
    Destroyed = false,
    Connections = {},
    ESPObjects = {}
}

local function getWeaponMode()
    return WeaponModes[State.WeaponModeIndex] or "All"
end

local function trackConn(conn)
    table.insert(State.Connections, conn)
    return conn
end

local function setStatus(msg, color)
    State.StatusText = msg
    if StatusLabel and StatusLabel.Parent then
        StatusLabel.Text = "⚡ STATUS: " .. string.upper(msg)
        StatusLabel.TextColor3 = color or Config.Theme.Accent
    end
end

local function notify(title, msg, color)
    if ToastDispatch and not State.Destroyed then
        pcall(ToastDispatch, title, msg, color)
    end
end

-- 3. WORLD & TARGET SCANNER
local function getPartOrPrimary(obj)
    if not obj or not obj.Parent then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        return obj.PrimaryPart
            or obj:FindFirstChild("HumanoidRootPart")
            or obj:FindFirstChildWhichIsA("BasePart")
    end
    return nil
end

local function isValidEnemy(model)
    if not model or not model.Parent or not model:IsA("Model") then return false end
    if model == LocalPlayer.Character then return false end
    if Players:GetPlayerFromCharacter(model) then return false end

    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not hum or not root or not root.Parent then return false end
    if hum.Health <= 0 then return false end
    return true
end

local function scanEnemies()
    local list = {}
    local enemiesFolder = workspace:FindFirstChild("Enemies")
    local root = getRoot()
    if not root then return list end

    local source = enemiesFolder and enemiesFolder:GetChildren() or workspace:GetDescendants()
    for _, obj in ipairs(source) do
        if isValidEnemy(obj) then
            local part = getPartOrPrimary(obj)
            if part then
                local dist = (part.Position - root.Position).Magnitude
                if dist <= Config.ScanRadius then
                    table.insert(list, {Model = obj, Part = part, Dist = dist})
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.Dist < b.Dist end)
    return list
end

local function scanChests()
    local list = {}
    local root = getRoot()
    if not root then return list end

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") or obj:IsA("Model") then
            local n = string.lower(obj.Name)
            if string.find(n, "chest") then
                local part = getPartOrPrimary(obj)
                if part and part.Transparency < 1 then
                    local dist = (part.Position - root.Position).Magnitude
                    if dist <= Config.ScanRadius then
                        table.insert(list, {Object = obj, Part = part, Dist = dist})
                    end
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.Dist < b.Dist end)
    return list
end

local function scanFruits()
    local list = {}
    local root = getRoot()
    if not root then return list end

    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("Tool") or (obj:IsA("Model") and string.find(string.lower(obj.Name), "fruit")) then
            local part = getPartOrPrimary(obj)
            if part then
                local dist = (part.Position - root.Position).Magnitude
                if dist <= Config.ScanRadius then
                    table.insert(list, {Object = obj, Part = part, Dist = dist})
                end
            end
        end
    end

    table.sort(list, function(a, b) return a.Dist < b.Dist end)
    return list
end

-- 4. MOVEMENT & TWEEN ENGINE
local function stopTween()
    if State.ActiveTween then
        pcall(function() State.ActiveTween:Cancel() end)
        State.ActiveTween = nil
    end
end

local function tweenToCFrame(targetCF)
    local root = getRoot()
    if not root or not targetCF or State.Destroyed then return end

    stopTween()
    local dist = (root.Position - targetCF.Position).Magnitude
    local duration = math.clamp(dist / Config.TweenSpeed, 0.04, 7)

    local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)
    local tween = TweenService:Create(root, info, {CFrame = targetCF})
    State.ActiveTween = tween
    tween:Play()
    return tween
end

local function hoverAboveTarget(targetPart)
    local root = getRoot()
    if not root or not targetPart or not targetPart.Parent then return end

    local hoverPos = targetPart.Position + Vector3.new(0, State.CombatHeight, State.CombatDistance)
    local lookCF = CFrame.lookAt(hoverPos, targetPart.Position)
    local dist = (root.Position - hoverPos).Magnitude

    if dist > 5 then
        tweenToCFrame(lookCF)
    else
        stopTween()
        root.CFrame = lookCF
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
end

-- 5. WEAPON, HAKI & SKILLS ENGINE
local function matchesWeaponCategory(tool, mode)
    if mode == "All" then return true end
    local n = string.lower(tool.Name)
    if mode == "Fruit" then
        return string.find(n, "fruit") or string.find(n, "nomi") or string.find(n, "magma") or string.find(n, "light") or string.find(n, "buddha") or string.find(n, "dough") or string.find(n, "ice") or string.find(n, "flame")
    elseif mode == "Sword" then
        return string.find(n, "sword") or string.find(n, "katana") or string.find(n, "blade") or string.find(n, "cutlass") or string.find(n, "trident") or string.find(n, "bisento") or string.find(n, "dagger")
    elseif mode == "Melee" then
        return not string.find(n, "fruit") and not string.find(n, "sword") and not string.find(n, "katana") and not string.find(n, "blade") and not string.find(n, "gun") and not string.find(n, "rifle") and not string.find(n, "pistol")
    end
    return true
end

local function equipWeaponByMode()
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if not char or not backpack then return nil end

    local mode = getWeaponMode()
    local equipped = char:FindFirstChildOfClass("Tool")
    if equipped and matchesWeaponCategory(equipped, mode) then
        return equipped
    end

    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") and matchesWeaponCategory(tool, mode) then
            tool.Parent = char
            return tool
        end
    end

    if equipped then return equipped end
    for _, tool in ipairs(backpack:GetChildren()) do
        if tool:IsA("Tool") then
            tool.Parent = char
            return tool
        end
    end

    return nil
end

local function sendKey(keyCode)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
        task.wait(0.03)
        VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
    end)
end

local function ensureBusoHaki()
    if not State.AutoHaki then return end
    local char = LocalPlayer.Character
    if not char then return end
    if char:FindFirstChild("HasBuso") then return end

    local now = os.clock()
    if now - State.LastHakiTime >= 2.5 then
        State.LastHakiTime = now
        sendKey(Enum.KeyCode.J)
    end
end

local function fireSkillsIfEnabled()
    if not State.AutoSkills then return end
    local now = os.clock()
    if now - State.LastSkillTime < Config.SkillCooldown then return end
    State.LastSkillTime = now

    local keys = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}
    for _, k in ipairs(keys) do
        if not State.AutoMob or State.Destroyed then break end
        sendKey(k)
        task.wait(0.08)
    end
end

local function triggerCombat()
    ensureBusoHaki()
    local tool = equipWeaponByMode()
    if tool then
        pcall(function() tool:Activate() end)
    end
    fireSkillsIfEnabled()
end

-- 6. ESP SYSTEM
local function clearESP()
    for _, item in ipairs(State.ESPObjects) do
        pcall(function() item:Destroy() end)
    end
    State.ESPObjects = {}
end

local function refreshESP()
    clearESP()
    if not State.ESP or State.Destroyed then return end

    for _, enemy in ipairs(scanEnemies()) do
        local gui = Instance.new("BillboardGui")
        gui.Name = "VortexESP"
        gui.Size = UDim2.new(0, 130, 0, 26)
        gui.StudsOffset = Vector3.new(0, 3.2, 0)
        gui.AlwaysOnTop = true
        gui.Adornee = enemy.Part

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 0.25
        lbl.BackgroundColor3 = Config.Theme.Panel
        lbl.TextColor3 = Config.Theme.Accent
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.Text = string.format("%s [%.0fm]", enemy.Model.Name, enemy.Dist)
        lbl.Parent = gui

        local uic = Instance.new("UICorner")
        uic.CornerRadius = UDim.new(0, 6)
        uic.Parent = lbl

        gui.Parent = UiParent
        table.insert(State.ESPObjects, gui)
    end
end

-- 7. CLEANUP & SERVER HELPERS
local function cleanupAll(uiGui)
    State.Destroyed = true
    State.AutoMob = false
    State.AutoChest = false
    State.AutoFruit = false
    State.AutoHaki = false
    State.AutoSkills = false
    State.NoClip = false
    State.SpeedHack = false
    State.JumpHack = false
    State.ESP = false
    State.CurrentTarget = nil

    stopTween()
    clearESP()

    for _, c in ipairs(State.Connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(State.Connections)

    pcall(function()
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = true
                end
            end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = Config.DefaultWalkSpeed
                hum.JumpPower = Config.DefaultJumpPower
            end
        end
    end)

    if uiGui and uiGui.Parent then
        pcall(function() uiGui:Destroy() end)
    end
end

local function rejoinServer(uiGui)
    if not game.PlaceId or game.PlaceId == 0 then
        setStatus("Cannot Rejoin: PlaceId is 0", Config.Theme.Warning)
        notify("Rejoin", "Invalid PlaceId (0) in local/studio session", Config.Theme.Warning)
        return
    end

    notify("Rejoin", "Reconnecting to server...", Config.Theme.Accent)
    cleanupAll(uiGui)
    task.wait(0.2)
    pcall(function()
        if game.JobId and game.JobId ~= "" then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
        else
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end
    end)
end

local function hopServer(uiGui)
    if not game.PlaceId or game.PlaceId == 0 then
        setStatus("Cannot Server Hop: PlaceId is 0", Config.Theme.Warning)
        notify("Server Hop", "Invalid PlaceId (0) in local/studio session", Config.Theme.Warning)
        return
    end

    notify("Server Hop", "Searching for another server...", Config.Theme.Secondary)
    cleanupAll(uiGui)
    task.wait(0.2)

    pcall(function()
        local ok, raw = pcall(function()
            local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=50", game.PlaceId)
            return game:HttpGet(url)
        end)

        if ok and type(raw) == "string" then
            local decodedOk, data = pcall(function()
                return HttpService:JSONDecode(raw)
            end)

            if decodedOk and data and type(data.data) == "table" then
                for _, srv in ipairs(data.data) do
                    if srv.id ~= game.JobId and tonumber(srv.playing) and tonumber(srv.maxPlayers) and srv.playing < srv.maxPlayers then
                        TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
                        return
                    end
                end
            end
        end

        TeleportService:Teleport(game.PlaceId, LocalPlayer)
    end)
end

-- 8. PLAYER STAT & NOCLIP LOOPS
trackConn(RunService.Stepped:Connect(function()
    if State.Destroyed then return end
    local char = LocalPlayer.Character
    if not char then return end

    if State.NoClip or State.AutoMob or State.AutoChest or State.AutoFruit then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        if State.SpeedHack then
            hum.WalkSpeed = Config.DefaultWalkSpeed * 2.5
        end
        if State.JumpHack then
            hum.JumpPower = Config.DefaultJumpPower * 2
        end
    end
end))

-- 9. MAIN AUTOMATION LOOP
task.spawn(function()
    while not State.Destroyed do
        task.wait(Config.LoopDelay)
        if State.Destroyed then break end

        local root = getRoot()
        if not root then continue end

        if State.AutoFruit then
            local fruits = scanFruits()
            if #fruits > 0 then
                setStatus("Fruit: " .. fruits[1].Object.Name .. " (" .. math.floor(fruits[1].Dist) .. "m)", Config.Theme.Success)
                hoverAboveTarget(fruits[1].Part)
                continue
            end
        end

        if State.AutoChest then
            local chests = scanChests()
            if #chests > 0 then
                setStatus("Chest (" .. math.floor(chests[1].Dist) .. "m)", Config.Theme.Warning)
                hoverAboveTarget(chests[1].Part)
                continue
            end
        end

        if State.AutoMob then
            local current = State.CurrentTarget
            if current and not isValidEnemy(current) then
                State.CurrentTarget = nil
                current = nil
            end

            local enemies = scanEnemies()
            local chosen = nil
            if current then
                for _, item in ipairs(enemies) do
                    if item.Model == current then
                        chosen = item
                        break
                    end
                end
            end
            if not chosen and #enemies > 0 then
                chosen = enemies[1]
                State.CurrentTarget = chosen.Model
            end

            if chosen then
                setStatus(string.format("%s [%s] (%.0fm)", chosen.Model.Name, getWeaponMode(), chosen.Dist), Config.Theme.Accent)
                hoverAboveTarget(chosen.Part)
                triggerCombat()
            else
                State.CurrentTarget = nil
                stopTween()
                setStatus("No enemies within " .. Config.ScanRadius .. "m", Config.Theme.SubText)
            end
        else
            State.CurrentTarget = nil
            if not State.AutoChest and not State.AutoFruit then
                stopTween()
                setStatus("Idle / Ready", Config.Theme.Accent)
            end
        end

        if State.ESP then
            refreshESP()
        end
    end
end)

-- 10. OMEGA MODERN UI
local function buildUI()
    local old = UiParent:FindFirstChild("VortexEliteBF_UI")
    if old then old:Destroy() end

    local T = Config.Theme
    local FULL_SIZE = UDim2.new(0, 560, 0, 360)
    local MINI_SIZE = UDim2.new(0, 560, 0, 48)
    local minimized = false

    local sg = Instance.new("ScreenGui")
    sg.Name = "VortexEliteBF_UI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = UiParent

    local main = Instance.new("Frame")
    main.Name = "MainWindow"
    main.Size = FULL_SIZE
    main.Position = UDim2.new(0.5, -280, 0.5, -180)
    main.BackgroundColor3 = T.Bg
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Active = true
    main.Draggable = true
    main.Parent = sg

    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
    local mainStroke = Instance.new("UIStroke", main)
    mainStroke.Color = T.Border
    mainStroke.Thickness = 1.4
    mainStroke.Transparency = 0.15

    local header = Instance.new("Frame")
    header.Name = "TopBar"
    header.Size = UDim2.new(1, 0, 0, 48)
    header.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    header.BorderSizePixel = 0
    header.ZIndex = 4
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 12)

    local grad = Instance.new("UIGradient", header)
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 56, 118)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(76, 36, 134)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 92, 118))
    })

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -110, 1, 0)
    title.Position = UDim2.new(0, 16, 0, 0)
    title.BackgroundTransparency = 1
    title.RichText = true
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.GothamBold
    title.TextSize = 14
    title.TextColor3 = T.Text
    title.Text = string.format("⚡ <b>%s</b>  <font color='#7EE8FA'>%s</font>", Config.HubTitle, Config.Version)
    title.ZIndex = 5
    title.Parent = header

    local minBtn = Instance.new("TextButton")
    minBtn.Size = UDim2.new(0, 30, 0, 28)
    minBtn.Position = UDim2.new(1, -76, 0.5, -14)
    minBtn.BackgroundColor3 = T.Panel
    minBtn.TextColor3 = T.Accent
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 14
    minBtn.Text = "—"
    minBtn.ZIndex = 5
    minBtn.Parent = header
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 7)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 28)
    closeBtn.Position = UDim2.new(1, -40, 0.5, -14)
    closeBtn.BackgroundColor3 = T.Danger
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 13
    closeBtn.Text = "✕"
    closeBtn.ZIndex = 5
    closeBtn.Parent = header
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 7)

    local body = Instance.new("Frame")
    body.Name = "Body"
    body.Size = UDim2.new(1, 0, 1, -48)
    body.Position = UDim2.new(0, 0, 0, 48)
    body.BackgroundTransparency = 1
    body.ClipsDescendants = true
    body.Parent = main

    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        body.Visible = not minimized
        minBtn.Text = minimized and "+" or "—"
        main.Size = minimized and MINI_SIZE or FULL_SIZE
    end)

    closeBtn.MouseButton1Click:Connect(function()
        cleanupAll(sg)
    end)

    StatusLabel = Instance.new("TextLabel")
    StatusLabel.Size = UDim2.new(1, -24, 0, 28)
    StatusLabel.Position = UDim2.new(0, 12, 0, 10)
    StatusLabel.BackgroundColor3 = T.Panel
    StatusLabel.Font = Enum.Font.GothamBold
    StatusLabel.TextSize = 11
    StatusLabel.TextColor3 = T.Accent
    StatusLabel.Text = "⚡ STATUS: READY"
    StatusLabel.Parent = body
    Instance.new("UICorner", StatusLabel).CornerRadius = UDim.new(0, 7)
    local sStroke = Instance.new("UIStroke", StatusLabel)
    sStroke.Color = T.Muted
    sStroke.Thickness = 1
    sStroke.Transparency = 0.35

    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 136, 1, -54)
    sidebar.Position = UDim2.new(0, 12, 0, 44)
    sidebar.BackgroundColor3 = T.Panel
    sidebar.BorderSizePixel = 0
    sidebar.Parent = body
    Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 9)

    local sideLayout = Instance.new("UIListLayout", sidebar)
    sideLayout.Padding = UDim.new(0, 6)
    sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    local sidePad = Instance.new("UIPadding", sidebar)
    sidePad.PaddingTop = UDim.new(0, 8)

    local host = Instance.new("Frame")
    host.Size = UDim2.new(1, -166, 1, -54)
    host.Position = UDim2.new(0, 154, 0, 44)
    host.BackgroundColor3 = T.Panel
    host.BorderSizePixel = 0
    host.ClipsDescendants = true
    host.Parent = body
    Instance.new("UICorner", host).CornerRadius = UDim.new(0, 9)

    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(1, -16, 0, 28)
    toast.Position = UDim2.new(0, 8, 1, -36)
    toast.BackgroundColor3 = T.Card
    toast.BorderSizePixel = 0
    toast.Visible = false
    toast.ZIndex = 8
    toast.Parent = host
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 7)
    local tStroke = Instance.new("UIStroke", toast)
    tStroke.Color = T.Accent
    tStroke.Thickness = 1

    local toastLbl = Instance.new("TextLabel")
    toastLbl.Size = UDim2.new(1, -12, 1, 0)
    toastLbl.Position = UDim2.new(0, 6, 0, 0)
    toastLbl.BackgroundTransparency = 1
    toastLbl.RichText = true
    toastLbl.Font = Enum.Font.GothamSemibold
    toastLbl.TextSize = 11
    toastLbl.TextColor3 = T.Text
    toastLbl.TextXAlignment = Enum.TextXAlignment.Left
    toastLbl.TextTruncate = Enum.TextTruncate.AtEnd
    toastLbl.ZIndex = 9
    toastLbl.Parent = toast

    local toastToken = 0
    ToastDispatch = function(titleTxt, msgTxt, col)
        toastToken += 1
        local curToken = toastToken
        tStroke.Color = col or T.Accent
        toastLbl.Text = string.format("<b>%s</b> • %s", titleTxt, msgTxt)
        toast.Visible = true
        task.delay(2.2, function()
            if curToken == toastToken and toast.Parent and not State.Destroyed then
                toast.Visible = false
            end
        end)
    end

    local pages = {}
    local tabs = {}

    local function openTab(name)
        for pName, page in pairs(pages) do
            local active = (pName == name)
            page.Visible = active
            local tEntry = tabs[pName]
            if tEntry then
                tEntry.Btn.BackgroundColor3 = active and tEntry.Color or T.Card
                tEntry.Btn.TextColor3 = active and T.Text or T.SubText
            end
        end
    end

    local function createTab(name, label, accentColor)
        local page = Instance.new("ScrollingFrame")
        page.Name = name .. "Tab"
        page.Size = UDim2.new(1, -12, 1, -46)
        page.Position = UDim2.new(0, 6, 0, 6)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 4
        page.ScrollBarImageColor3 = accentColor
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = false
        page.Parent = host

        local grid = Instance.new("UIGridLayout", page)
        grid.CellSize = UDim2.new(0.5, -5, 0, 38)
        grid.CellPadding = UDim2.new(0, 10, 0, 8)
        grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            page.CanvasSize = UDim2.new(0, 0, 0, grid.AbsoluteContentSize.Y + 14)
        end)

        pages[name] = page

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -12, 0, 34)
        btn.BackgroundColor3 = T.Card
        btn.TextColor3 = T.SubText
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 12
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.Text = label
        btn.Parent = sidebar
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
        local bPad = Instance.new("UIPadding", btn)
        bPad.PaddingLeft = UDim.new(0, 10)

        tabs[name] = {Btn = btn, Color = accentColor}
        btn.MouseButton1Click:Connect(function()
            openTab(name)
        end)

        return page
    end

    local function addToggle(parent, baseName, activeColor, getter, setter, extraCb)
        local btn = Instance.new("TextButton")
        btn.BackgroundColor3 = T.Card
        btn.TextColor3 = T.Text
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 11
        btn.TextWrapped = true
        btn.Parent = parent
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

        local bStroke = Instance.new("UIStroke", btn)
        bStroke.Color = T.Muted
        bStroke.Thickness = 1
        bStroke.Transparency = 0.45

        local function refresh()
            local active = getter()
            btn.Text = string.format("%s: %s", baseName, active and "ON" or "OFF")
            btn.BackgroundColor3 = active and Color3.fromRGB(24, 68, 54) or T.Card
            btn.TextColor3 = active and activeColor or T.Text
            bStroke.Color = active and activeColor or T.Muted
            bStroke.Transparency = active and 0.1 or 0.45
        end

        btn.MouseButton1Click:Connect(function()
            local nextVal = not getter()
            setter(nextVal)
            refresh()
            setStatus(baseName .. (nextVal and " Enabled" or " Disabled"), nextVal and activeColor or T.SubText)
            notify(baseName, nextVal and "Activated" or "Turned off", nextVal and activeColor or T.SubText)
            if extraCb then
                extraCb(nextVal)
            end
        end)

        refresh()
    end

    local function addAction(parent, label, color, cb)
        local btn = Instance.new("TextButton")
        btn.BackgroundColor3 = color
        btn.TextColor3 = T.Text
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextWrapped = true
        btn.Text = label
        btn.Parent = parent
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

        btn.MouseButton1Click:Connect(function()
            if cb then cb(btn) end
        end)
        return btn
    end

    local farmPage = createTab("Farm", "⚔️  Auto Farm", T.Success)
    local combatPage = createTab("Combat", "🔥  Combat", T.Danger)
    local movePage = createTab("Move", "⚡  Movement", T.Accent)
    local visPage = createTab("Vis", "👁️  Visuals", T.Secondary)
    local sysPage = createTab("Sys", "🛡️  System", T.Warning)

    -- Farm Tab
    addToggle(farmPage, "Auto Farm Mobs", T.Success, function() return State.AutoMob end, function(v) State.AutoMob = v end)
    addToggle(farmPage, "Auto Chests", T.Warning, function() return State.AutoChest end, function(v) State.AutoChest = v end)
    addToggle(farmPage, "Auto Fruits", T.Accent, function() return State.AutoFruit end, function(v) State.AutoFruit = v end)
    addAction(farmPage, "🔄 Scan Now", T.Secondary, function()
        local e = #scanEnemies()
        local c = #scanChests()
        local f = #scanFruits()
        setStatus(string.format("Found %d Mobs | %d Chests | %d Fruits", e, c, f), T.Accent)
        notify("World Scan", string.format("Mobs: %d, Chests: %d, Fruits: %d", e, c, f), T.Accent)
    end)

    -- Combat Tab
    addAction(combatPage, "🗡️ Weapon: " .. getWeaponMode(), T.Secondary, function(btn)
        State.WeaponModeIndex += 1
        if State.WeaponModeIndex > #WeaponModes then
            State.WeaponModeIndex = 1
        end
        local mode = getWeaponMode()
        btn.Text = "🗡️ Weapon: " .. mode
        setStatus("Weapon Mode: " .. mode, T.Secondary)
        notify("Weapon Mode", "Selected " .. mode, T.Secondary)
    end)
    addToggle(combatPage, "Buso Haki (J)", T.Accent, function() return State.AutoHaki end, function(v) State.AutoHaki = v end)
    addToggle(combatPage, "Auto Skills Z-V", T.Warning, function() return State.AutoSkills end, function(v) State.AutoSkills = v end)
    addAction(combatPage, "⬆️ Height +2 (" .. State.CombatHeight .. ")", T.Success, function(btn)
        State.CombatHeight += 2
        if State.CombatHeight > Config.MaxHeight then
            State.CombatHeight = Config.MinHeight
        end
        btn.Text = "⬆️ Height +2 (" .. State.CombatHeight .. ")"
        notify("Combat Height", "Set to " .. State.CombatHeight .. " studs", T.Success)
    end)
    addAction(combatPage, "📏 Dist +2 (" .. State.CombatDistance .. ")", T.Accent, function(btn)
        State.CombatDistance += 2
        if State.CombatDistance > Config.MaxDistance then
            State.CombatDistance = Config.MinDistance
        end
        btn.Text = "📏 Dist +2 (" .. State.CombatDistance .. ")"
        notify("Combat Distance", "Set to " .. State.CombatDistance .. " studs", T.Accent)
    end)

    -- Movement Tab
    addToggle(movePage, "NoClip", T.Accent, function() return State.NoClip end, function(v) State.NoClip = v end)
    addToggle(movePage, "Speed Boost", T.Success, function() return State.SpeedHack end, function(v)
        State.SpeedHack = v
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum and not v then
            hum.WalkSpeed = Config.DefaultWalkSpeed
        end
    end)
    addToggle(movePage, "Jump Boost", T.Warning, function() return State.JumpHack end, function(v)
        State.JumpHack = v
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum and not v then
            hum.JumpPower = Config.DefaultJumpPower
        end
    end)
    addAction(movePage, "🛑 Stop Tween", T.Danger, function()
        stopTween()
        setStatus("Movement Stopped", T.Warning)
        notify("Tween", "Stopped active movement", T.Warning)
    end)

    -- Visuals Tab
    addToggle(visPage, "Enemy ESP", T.Secondary, function() return State.ESP end, function(v) State.ESP = v end, function(v)
        if not v then clearESP() else refreshESP() end
    end)

    -- System Tab
    addAction(sysPage, "♻️ Reset Stats", T.Accent, function()
        State.SpeedHack = false
        State.JumpHack = false
        State.NoClip = false
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = Config.DefaultWalkSpeed
            hum.JumpPower = Config.DefaultJumpPower
        end
        setStatus("Stats Reset to Default", T.Success)
        notify("System", "WalkSpeed & JumpPower restored", T.Success)
    end)
    addAction(sysPage, "🔄 Rejoin Server", T.Accent, function()
        rejoinServer(sg)
    end)
    addAction(sysPage, "🌐 Server Hop", T.Secondary, function()
        hopServer(sg)
    end)

    openTab("Farm")

    trackConn(UserInputService.InputBegan:Connect(function(inp, gp)
        if not gp and inp.KeyCode == Config.ToggleKey and not State.Destroyed then
            main.Visible = not main.Visible
        end
    end))
end

buildUI()
setStatus("VORTEX ELITE BF OMEGA Loaded", Config.Theme.Success)

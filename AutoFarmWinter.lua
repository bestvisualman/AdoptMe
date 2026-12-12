-- Load Paw UI Library by Ali-lov3
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Ali-lov3/PawUiLib/refs/heads/main/source.lua"))()

-- ==== SETTINGS ====
local AF_Interior  = "MainMap!Winter26"
local AF_PileName  = "winter_2026_ice_skating_pile"
local AF_PilePos   = Vector3.new(-287.45, 27.43, -1624.72)

local function AF_GetRemotes()
    local net = game:GetService("ReplicatedStorage"):WaitForChild("adoptme_new_net")
    local event = net:WaitForChild("adoptme_legacy_shared.ContentPacks.Winter2026.Game.IceSkating.IceSkatingNet:7")
    local claim = net:WaitForChild("CurrencyPiles/Claim")
    return event, claim
end

local function AF_GetMarkerDir()
    local inter = workspace:FindFirstChild("InteriorsStreamed")
    if inter then
        local winter = inter:FindFirstChild("MainMap!Winter26")
        if winter then
            local inner = winter:FindFirstChild("MainMap!Winter26")
            if inner then
                local skating = inner:FindFirstChild("Winter2026IceSkating")
                if skating then
                    local gm = skating:FindFirstChild("GingerbreadMarkers")
                    if gm then return gm end
                end
            end
        end
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "GingerbreadMarkers" then return obj end
    end
    return nil
end

local function AF_GetHRP()
    local char = game:GetService("Players").LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function AF_IsGuid(s)
    return type(s) == "string" and s:match("^{%x+%-%x+%-%x+%-%x+%-%x+}$") ~= nil
end

local function AF_GetRigs()
    local rigs = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj.Name == "GingerbreadRig" then
            table.insert(rigs, obj)
        end
    end
    return rigs
end

local function AF_GetMarkers()
    local dir = AF_GetMarkerDir()
    if not dir then return {} end
    local list = {}
    for _, m in ipairs(dir:GetChildren()) do
        if AF_IsGuid(m.Name) then
            table.insert(list, m)
        end
    end
    return list
end

local AF = {
    Running = false,
    ThreadGen = 0,
    Round = 0,
    Fired = 0,
    Claims = 0,
    TPWait = 0.20,
    FireWait = 0.15,
    ClaimWait = 0.50,
    RoundWait = 3.0,
    ClearTimeout = 4.0,
    SpawnTimeout = 60.0,
    MaxCollectAttempts = 4,
    DoClaim = true,
    DoTP = true,
}

function AF.IsAlive(gen)
    return AF.Running and AF.ThreadGen == gen
end

function AF.WaitSpawn(gen, timeout)
    local elapsed = 0
    while elapsed < timeout and AF.IsAlive(gen) do
        if #AF_GetRigs() > 0 then return true end
        task.wait(0.5)
        elapsed = elapsed + 0.5
    end
    return #AF_GetRigs() > 0
end

function AF.WaitReduced(gen, initialCount, timeout)
    local elapsed = 0
    while elapsed < timeout and AF.IsAlive(gen) do
        local cur = #AF_GetRigs()
        if cur < initialCount then return cur end
        task.wait(0.25)
        elapsed = elapsed + 0.25
    end
    return #AF_GetRigs()
end

function AF.CollectAll(gen)
    local event, claim = AF_GetRemotes()
    local collected = 0

    for attempt = 1, AF.MaxCollectAttempts do
        if not AF.IsAlive(gen) then break end

        local rigs = AF_GetRigs()
        local startCount = #rigs
        if startCount == 0 then break end

        print(("[AF] Collect attempt #%d — rigs: %d"):format(attempt, startCount))
        local markers = AF_GetMarkers()

        for i, rig in ipairs(rigs) do
            if not AF.IsAlive(gen) then return collected, #AF_GetRigs() end
            local hrp = AF_GetHRP()
            if not hrp then return collected, #AF_GetRigs() end

            if AF.DoTP then
                local ok, pos = pcall(function() return rig:GetPivot().Position end)
                if ok and pos then
                    hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
                    task.wait(AF.TPWait)
                end
            end

            if not AF.IsAlive(gen) then return collected, #AF_GetRigs() end

            local targetMarker = nil
            local shortestDist = math.huge
            local rigPos = rig:GetPivot().Position

            for _, m in ipairs(markers) do
                if m.Parent then
                    local dist = (m.Position - rigPos).Magnitude
                    if dist < shortestDist then
                        shortestDist = dist
                        targetMarker = m
                    end
                end
            end

            if targetMarker then
                event:FireServer({ interior_name = AF_Interior, gingerbread_id = targetMarker.Name })
                AF.Fired = AF.Fired + 1
                collected = collected + 1
            end
            task.wait(AF.FireWait)

            if not AF.IsAlive(gen) then return collected, #AF_GetRigs() end
            if AF.DoClaim then
                task.spawn(function() pcall(function() claim:InvokeServer(AF_PileName) end) end)
                AF.Claims = AF.Claims + 1
                task.wait(AF.ClaimWait)
            end
        end

        local after = AF.WaitReduced(gen, startCount, AF.ClearTimeout)
        print(("[AF] After attempt #%d: %d -> %d"):format(attempt, startCount, after))

        if after == 0 then break end
        if after >= startCount then
            print("[AF] Rigs not being removed by server, breaking retry loop")
            break
        end
    end

    return collected, #AF_GetRigs()
end

function AF.Start()
    if AF.Running then return end
    AF.Running = true
    AF.ThreadGen = AF.ThreadGen + 1
    local gen = AF.ThreadGen

    local _, claim = AF_GetRemotes()
    local markerDir = AF_GetMarkerDir()
    if not markerDir then
        warn("[AF] GingerbreadMarkers not found")
        AF.Running = false
        return
    end

    print(("[AF] Started (generation %d)"):format(gen))

    task.spawn(function()
        while AF.IsAlive(gen) do
            AF.Round = AF.Round + 1
            print(("[AF] === Round #%d ==="):format(AF.Round))

            local before = #AF_GetRigs()
            if before == 0 then
                print("[AF] No gingerbread rigs found. Waiting for spawn...")
                AF.WaitSpawn(gen, AF.SpawnTimeout)
                before = #AF_GetRigs()
            end

            if before == 0 then
                print("[AF] Still no rigs, waiting...")
            else
                local collected, remaining = AF.CollectAll(gen)
                print(("[AF] Round #%d: collected=%d, remaining=%d"):format(AF.Round, collected, remaining))

                if not AF.IsAlive(gen) then return end

                if collected > 0 then
                    if AF.DoTP then
                        local hrp = AF_GetHRP()
                        if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
                        task.wait(0.3)
                    end
                    pcall(function() claim:InvokeServer(AF_PileName) end)
                    print("[AF] Final TP + Claim done. Waiting for respawn...")
                else
                    print("[AF] Nothing collected, skipping final claim.")
                end

                local cur = #AF_GetRigs()
                local deadline = os.clock() + AF.SpawnTimeout
                while AF.IsAlive(gen) and os.clock() < deadline do
                    local now = #AF_GetRigs()
                    if now == 0 then
                        print("[AF] All rigs gone. Waiting for new spawn...")
                        break
                    end
                    task.wait(0.5)
                end
            end

            local waited = 0
            while waited < AF.RoundWait and AF.IsAlive(gen) do
                task.wait(0.2)
                waited = waited + 0.2
            end
        end
    end)
end

function AF.Stop()
    if not AF.Running then return end
    AF.Running = false
    AF.ThreadGen = AF.ThreadGen + 1
    print("[AF] Stopped")
end

-- ==== UI CREATION (PAW) ====
local Window = Library:Window({
    Title = "Adopt Me Farm",
    Logo = "paw-print",
    ConfigFolder = "AdoptMeFarmPaw",
})

local Tab = Window:Tab({ Name = "Farm", Icon = "house" })
local MainSub = Tab:SubTab({ Name = "Ice Skating", Icon = "snowflake" })
local SpeedSub = Tab:SubTab({ Name = "Settings", Icon = "sliders-horizontal" })

local MainSection = MainSub:Section({ Name = "Controls", Icon = "toggle-left", Side = "Left" })

local autoToggle = MainSection:Toggle({
    Name = "Auto Farm",
    Default = false,
    Callback = function(state)
        if state then AF.Start() else AF.Stop() end
    end,
})

MainSection:Toggle({
    Name = "Claim after each",
    Default = true,
    Callback = function(state) AF.DoClaim = state end,
})

MainSection:Toggle({
    Name = "Teleport to markers",
    Default = true,
    Callback = function(state) AF.DoTP = state end,
})

MainSection:Separator()

MainSection:Button({
    Name = "Collect Once",
    Callback = function()
        if AF.Running then return end
        task.spawn(function()
            AF.Running = true
            AF.ThreadGen = AF.ThreadGen + 1
            local gen = AF.ThreadGen
            AF.CollectAll(gen)
            local _, claim = AF_GetRemotes()
            local hrp = AF_GetHRP()
            if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
            task.wait(0.3)
            pcall(function() claim:InvokeServer(AF_PileName) end)
            AF.Running = false
            print("[AF] Single round done")
        end)
    end,
})

MainSection:Button({
    Name = "Claim Now",
    Callback = function()
        local _, claim = AF_GetRemotes()
        local hrp = AF_GetHRP()
        if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
        task.wait(0.2)
        pcall(function() claim:InvokeServer(AF_PileName) end)
    end,
})

local SpeedSection = SpeedSub:Section({ Name = "Delays", Icon = "zap", Side = "Right" })

SpeedSection:Slider({
    Name = "TP Delay",
    Min = 5, Max = 100, Default = 20, Suffix = "ms",
    Callback = function(v) AF.TPWait = v / 100 end,
})

SpeedSection:Slider({
    Name = "Fire Delay",
    Min = 5, Max = 100, Default = 15, Suffix = "ms",
    Callback = function(v) AF.FireWait = v / 100 end,
})

SpeedSection:Slider({
    Name = "Claim Delay",
    Min = 10, Max = 200, Default = 50, Suffix = "ms",
    Callback = function(v) AF.ClaimWait = v / 100 end,
})

Window:CreateConfigSystem()
Window:CreateKeybindList()
Window:CreateSettingSystem()

-- ==== КНОПКА ОТКРЫТИЯ/ЗАКРЫТИЯ МЕНЮ ====
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")

-- Ждём, пока библиотека прогрузит UI
task.wait(1)

local toggleGui = Instance.new("ScreenGui")
toggleGui.Name = "AF_MenuToggle"
toggleGui.ResetOnSpawn = false
toggleGui.DisplayOrder = 99999
toggleGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local btn = Instance.new("TextButton")
btn.Name = "ToggleButton"
btn.Size = UDim2.new(0, 56, 0, 56)
btn.Position = UDim2.new(0, 16, 0, 16)
btn.BackgroundColor3 = Color3.fromRGB(60, 50, 64)
btn.BackgroundTransparency = 0.1
btn.BorderSizePixel = 0
btn.Text = "🐾"
btn.TextSize = 28
btn.TextColor3 = Color3.fromRGB(255, 205, 245)
btn.Font = Enum.Font.GothamBold
btn.Parent = toggleGui
btn.Active = true
btn.Draggable = true

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = btn

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(120, 98, 118)
stroke.Thickness = 2
stroke.Parent = btn

if UIS.TouchEnabled then
    btn.Size = UDim2.new(0, 64, 0, 64)
    btn.TextSize = 32
end

-- Функция поиска реального окна Paw
local function GetPawWindow()
    -- Ищем Paw в CoreGui, gethui и PlayerGui
    local parents = {game:GetService("CoreGui"), Players.LocalPlayer:WaitForChild("PlayerGui")}
    local ok, hui = pcall(function() return gethui() end)
    if ok and hui then table.insert(parents, hui) end

    for _, parent in ipairs(parents) do
        local paw = parent:FindFirstChild("Paw")
        if paw then
            -- В Paw библиотеке Root Window всегда назван "Paw" (или "Window")
            local win = paw:FindFirstChild("Paw") or paw:FindFirstChild("Window")
            if win then return win end
        end
    end
    return nil
end

btn.MouseButton1Click:Connect(function()
    local win = GetPawWindow()
    if win then
        win.Visible = not win.Visible
    else
        print("[AF] Could not find Paw Window! Check CoreGui.")
    end
end)

print("[AF] Toggle button created successfully")

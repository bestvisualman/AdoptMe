-- Load Sugar UI Library by Yomka
local SugarLibrary = loadstring(game:HttpGetAsync('https://raw.githubusercontent.com/Yomkav2/Sugar-UI/refs/heads/main/Source'))();

-- ==== AUTOFARM SETTINGS ====
local AF_Interior  = "MainMap!Winter26"
local AF_PileName  = "winter_2026_ice_skating_pile"
local AF_PilePos   = Vector3.new(-287.45, 27.43, -1624.72)

local function AF_GetRemotes()
    local net = game:GetService("ReplicatedStorage"):WaitForChild("adoptme_new_net")
    local event = net:WaitForChild(
        "adoptme_legacy_shared.ContentPacks.Winter2026.Game.IceSkating.IceSkatingNet:7"
    )
    local claim = net:WaitForChild("CurrencyPiles/Claim")
    return event, claim
end

local function AF_GetMarkerDir()
    local inter = workspace:WaitForChild("InteriorsStreamed", 10)
    if not inter then return nil end
    local winter = inter:WaitForChild("MainMap!Winter26", 10)
    if not winter then return nil end
    local inner = winter:WaitForChild("MainMap!Winter26", 10)
    if not inner then return nil end
    local skating = inner:WaitForChild("Winter2026IceSkating", 10)
    if not skating then return nil end
    return skating:WaitForChild("GingerbreadMarkers", 10)
end

local function AF_GetHRP()
    local char = game:GetService("Players").LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function AF_IsGuid(s)
    return type(s) == "string" and s:match("^{%x+%-%x+%-%x+%-%x+%-%x+}$") ~= nil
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
    DoClaim = true,
    DoTP = true,
}

function AF.IsAlive(gen)
    return AF.Running and AF.ThreadGen == gen
end

function AF.Start()
    if AF.Running then
        print("[AF] Already running")
        return
    end
    AF.Running = true
    AF.ThreadGen = AF.ThreadGen + 1
    local gen = AF.ThreadGen

    local event, claim = AF_GetRemotes()
    local markerDir = AF_GetMarkerDir()
    if not markerDir then
        warn("[AF] GingerbreadMarkers not found")
        AF.Running = false
        return
    end

    print(("[AF] Started (generation %d)"):format(gen))

    task.spawn(function()
        while AF.IsAlive(gen) do
            local markers = {}
            for _, m in ipairs(markerDir:GetChildren()) do
                if AF_IsGuid(m.Name) then table.insert(markers, m) end
            end

            if #markers == 0 then
                task.wait(0.5)
            else
                AF.Round = AF.Round + 1
                print(("[AF] Round #%d — markers: %d"):format(AF.Round, #markers))

                for i, m in ipairs(markers) do
                    if not AF.IsAlive(gen) then return end
                    local hrp = AF_GetHRP()
                    if not hrp then return end

                    if AF.DoTP then
                        hrp.CFrame = m.CFrame + Vector3.new(0, 3, 0)
                        task.wait(AF.TPWait)
                    end

                    if not AF.IsAlive(gen) then return end
                    event:FireServer({ interior_name = AF_Interior, gingerbread_id = m.Name })
                    AF.Fired = AF.Fired + 1
                    task.wait(AF.FireWait)

                    if not AF.IsAlive(gen) then return end
                    if AF.DoClaim then
                        task.spawn(function()
                            pcall(function() claim:InvokeServer(AF_PileName) end)
                        end)
                        AF.Claims = AF.Claims + 1
                        task.wait(AF.ClaimWait)
                    end
                end

                if AF.IsAlive(gen) and AF.DoTP then
                    local hrp = AF_GetHRP()
                    if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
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

-- ==== UI CREATION ====
local Windows = SugarLibrary.new({
    Title = "Adopt Me Farm",
    Description = "Winter26 Autofarm",
    Keybind = Enum.KeyCode.RightShift,
    Logo = 'http://www.roblox.com/asset/?id=75225673325066',
    ConfigFolder = "AdoptMeFarmConfigs"
})

local TabFrame = Windows:NewTab({
    Title = "Ice Skating",
    Description = "Winter26",
    Icon = "house"
})

local Section = TabFrame:NewSection({
    Title = "Main",
    Icon = "list",
    Position = "Left"
})

local SpeedSection = TabFrame:NewSection({
    Title = "Delays",
    Icon = "zap",
    Position = "Right"
})

local UtilSection = TabFrame:NewSection({
    Title = "Utilities",
    Icon = "settings",
    Position = "Right"
})

-- Main Toggle
local autoToggle = Section:NewToggle({
    Title = "Auto Farm",
    Name = "AutoFarmToggle",
    Default = false,
    Callback = function(state)
        if state then
            AF.Start()
        else
            AF.Stop()
        end
    end,
})

Section:NewToggle({
    Title = "Claim after each",
    Name = "DoClaim",
    Default = true,
    Callback = function(state)
        AF.DoClaim = state
    end,
})

Section:NewToggle({
    Title = "Teleport",
    Name = "DoTP",
    Default = true,
    Callback = function(state)
        AF.DoTP = state
    end,
})

Section:NewButton({
    Title = "Collect Once",
    Callback = function()
        task.spawn(function()
            local event, claim = AF_GetRemotes()
            local dir = AF_GetMarkerDir()
            if not dir then return end
            local markers = {}
            for _, m in ipairs(dir:GetChildren()) do
                if AF_IsGuid(m.Name) then table.insert(markers, m) end
            end
            for _, m in ipairs(markers) do
                local hrp = AF_GetHRP()
                if not hrp then break end
                hrp.CFrame = m.CFrame + Vector3.new(0, 3, 0)
                task.wait(0.2)
                event:FireServer({ interior_name = AF_Interior, gingerbread_id = m.Name })
                task.wait(0.15)
                task.spawn(function() pcall(function() claim:InvokeServer(AF_PileName) end) end)
                task.wait(0.3)
            end
            local hrp = AF_GetHRP()
            if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
            task.wait(0.5)
            pcall(function() claim:InvokeServer(AF_PileName) end)
        end)
    end,
})

Section:NewButton({
    Title = "Marker Info",
    Callback = function()
        local dir = AF_GetMarkerDir()
        if not dir then return end
        local n = 0
        for _, m in ipairs(dir:GetChildren()) do
            if AF_IsGuid(m.Name) then n = n + 1 end
        end
        print(("[AF] Markers: %d"):format(n))
    end,
})

-- Delays
SpeedSection:NewSlider({
    Title = "TP Delay",
    Name = "TPWait",
    Min = 5, Max = 100, Default = 20,
    Callback = function(v) AF.TPWait = v / 100 end,
})

SpeedSection:NewSlider({
    Title = "Fire Delay",
    Name = "FireWait",
    Min = 5, Max = 100, Default = 15,
    Callback = function(v) AF.FireWait = v / 100 end,
})

SpeedSection:NewSlider({
    Title = "Claim Delay",
    Name = "ClaimWait",
    Min = 10, Max = 200, Default = 50,
    Callback = function(v) AF.ClaimWait = v / 100 end,
})

SpeedSection:NewSlider({
    Title = "Round Delay",
    Name = "RoundWait",
    Min = 1, Max = 60, Default = 3,
    Callback = function(v) AF.RoundWait = v end,
})

-- Utilities
UtilSection:NewButton({
    Title = "TP to Pile",
    Callback = function()
        local hrp = AF_GetHRP()
        if hrp then hrp.CFrame = CFrame.new(AF_PilePos) end
    end,
})

UtilSection:NewButton({
    Title = "Claim Now",
    Callback = function()
        local _, claim = AF_GetRemotes()
        pcall(function() claim:InvokeServer(AF_PileName) end)
    end,
})

-- Emergency Stop by RightControl
game:GetService("UserInputService").InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.RightControl and AF.Running then
        AF.Stop()
        pcall(function() 
            if autoToggle and autoToggle.Set then 
                autoToggle.Set(false) 
            end 
        end)
    end
end)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer

local Settings = {
    Enabled = false,
    WalkSpeed = 700,
    NormalWalkSpeed = 16,
    StealInterval = 0.015,
    AntiAfk = true,
    ReturnToSpawn = true,
    WaitAtEgg = true,
    SnipeRadius = 16,
    ScanInterval = 0.08,
    BroadScanInterval = 1.0,
    ReturnScanInterval = 0.05,
    ReturnTimeout = 25,
    SpawnReachDistance = 8
}

local TargetRarities = {
    ["secret"] = 1,
    ["eternal"] = 2,
    ["divine"] = 3
}

local State = {
    Returning = false
}

local remoteKeywords = {
    "steal",
    "pickup",
    "pick",
    "claim",
    "collect",
    "egg",
    "grab",
    "interact",
    "touch",
    "activate",
    "receive",
    "loot",
    "take"
}

local remoteCache = {}
local lastSteal = 0
local treadmillDirection = 1
local lastTreadmillSwitch = 0
local lastBroadScan = 0
local cachedOwnPlot = nil
local cachedTreadmill = nil
local lastPlotCheck = 0

local function getGuiParent()
    local ok, result = pcall(function()
        return gethui()
    end)
    if ok and result then
        return result
    end
    return game:GetService("CoreGui")
end

local ScreenGui = Instance.new("ScreenGui")
local MainFrame = Instance.new("Frame")
local ToggleButton = Instance.new("TextButton")
local StatusLabel = Instance.new("TextLabel")
local RarityLabel = Instance.new("TextLabel")
local UICorner = Instance.new("UICorner")
local ToggleCorner = Instance.new("UICorner")
local StatusCorner = Instance.new("UICorner")
local RarityCorner = Instance.new("UICorner")

ScreenGui.Name = "SecretEternalDivinePlotSniper"
ScreenGui.Parent = getGuiParent()
ScreenGui.ResetOnSpawn = false

MainFrame.Parent = ScreenGui
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
MainFrame.BorderSizePixel = 0
MainFrame.Position = UDim2.new(0.5, -145, 0.5, -100)
MainFrame.Size = UDim2.new(0, 290, 0, 190)
MainFrame.Active = true
MainFrame.Draggable = true

UICorner.CornerRadius = UDim.new(0, 8)
UICorner.Parent = MainFrame

ToggleButton.Parent = MainFrame
ToggleButton.BackgroundColor3 = Color3.fromRGB(170, 35, 35)
ToggleButton.Position = UDim2.new(0.05, 0, 0.06, 0)
ToggleButton.Size = UDim2.new(0.9, 0, 0, 42)
ToggleButton.Font = Enum.Font.GothamBold
ToggleButton.Text = "ENABLE SNIPE"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 16.000
ToggleButton.BorderSizePixel = 0

ToggleCorner.CornerRadius = UDim.new(0, 6)
ToggleCorner.Parent = ToggleButton

RarityLabel.Parent = MainFrame
RarityLabel.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
RarityLabel.Position = UDim2.new(0.05, 0, 0.35, 0)
RarityLabel.Size = UDim2.new(0.9, 0, 0, 30)
RarityLabel.Font = Enum.Font.GothamMedium
RarityLabel.Text = "Locked: Secret, Eternal, Divine"
RarityLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
RarityLabel.TextSize = 13.000
RarityLabel.BorderSizePixel = 0

RarityCorner.CornerRadius = UDim.new(0, 4)
RarityCorner.Parent = RarityLabel

StatusLabel.Parent = MainFrame
StatusLabel.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
StatusLabel.Position = UDim2.new(0.05, 0, 0.56, 0)
StatusLabel.Size = UDim2.new(0.9, 0, 0, 58)
StatusLabel.Font = Enum.Font.GothamMedium
StatusLabel.Text = "Status: Idle"
StatusLabel.TextColor3 = Color3.fromRGB(210, 210, 210)
StatusLabel.TextSize = 13.000
StatusLabel.BorderSizePixel = 0
StatusLabel.TextWrapped = true

StatusCorner.CornerRadius = UDim.new(0, 4)
StatusCorner.Parent = StatusLabel

local function getCharacter()
    return Player.Character or Player.CharacterAdded:Wait()
end

local function getHumanoid()
    local character = getCharacter()
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function getRootPart()
    local character = getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function safeGetAttribute(obj, name)
    local ok, value = pcall(function()
        return obj:GetAttribute(name)
    end)
    if ok then
        return value
    end
    return nil
end

local function safeFindFirstChild(obj, name)
    local ok, child = pcall(function()
        return obj:FindFirstChild(name)
    end)
    if ok then
        return child
    end
    return nil
end

local function findFirstDescendantThatIsA(instance, className)
    if not instance then
        return nil
    end

    local ok, result = pcall(function()
        if instance:IsA(className) then
            return instance
        end

        for _, child in ipairs(instance:GetDescendants()) do
            if child:IsA(className) then
                return child
            end
        end

        return nil
    end)

    if ok then
        return result
    end

    return nil
end

local function getEggPrimary(obj)
    if not obj then
        return nil
    end

    if obj:IsA("Model") then
        if obj.PrimaryPart then
            return obj.PrimaryPart
        end
        return findFirstDescendantThatIsA(obj, "BasePart")
    end

    if obj:IsA("BasePart") then
        return obj
    end

    return nil
end

local function getRarityValue(obj)
    if not obj then
        return nil
    end

    local value = safeGetAttribute(obj, "Rarity")
    if value ~= nil then
        return value
    end

    value = safeGetAttribute(obj, "Tier")
    if value ~= nil then
        return value
    end

    value = safeGetAttribute(obj, "Type")
    if value ~= nil then
        return value
    end

    local child = safeFindFirstChild(obj, "Rarity") or safeFindFirstChild(obj, "Tier") or safeFindFirstChild(obj, "Type")
    if child then
        if child:IsA("ObjectValue") then
            if typeof(child.Value) == "Instance" then
                return child.Value.Name
            end
            return child.Value
        end

        if child:IsA("StringValue") or child:IsA("NumberValue") or child:IsA("BoolValue") or child:IsA("IntValue") then
            return child.Value
        end

        return child
    end

    return nil
end

local function normalize(text)
    return string.lower(string.gsub(tostring(text), "%s+", ""))
end

local function rarityScore(value)
    local key = normalize(value)

    if TargetRarities[key] then
        return TargetRarities[key]
    end

    if string.find(key, "divine", 1, true) then
        return 3
    end

    if string.find(key, "eternal", 1, true) then
        return 2
    end

    if string.find(key, "secret", 1, true) then
        return 1
    end

    return 0
end

local function looksLikePlot(instance)
    if not instance or instance == workspace then
        return false
    end

    if not (instance:IsA("Model") or instance:IsA("Folder")) then
        return false
    end

    local lower = normalize(instance.Name)

    if string.find(lower, "plot", 1, true) then
        return true
    end

    if string.find(lower, "base", 1, true) then
        return true
    end

    if string.find(lower, "house", 1, true) then
        return true
    end

    if string.find(lower, "spawn", 1, true) then
        return true
    end

    local parent = instance.Parent
    if parent then
        local parentLower = normalize(parent.Name)

        if string.find(parentLower, "plots", 1, true) then
            return true
        end

        if string.find(parentLower, "bases", 1, true) then
            return true
        end
    end

    if safeGetAttribute(instance, "PlotNumber") ~= nil then
        return true
    end

    if safeGetAttribute(instance, "Number") ~= nil then
        return true
    end

    if safeGetAttribute(instance, "Owner") ~= nil then
        return true
    end

    if safeFindFirstChild(instance, "PlotNumber") then
        return true
    end

    if safeFindFirstChild(instance, "Number") then
        return true
    end

    if safeFindFirstChild(instance, "Owner") then
        return true
    end

    if safeFindFirstChild(instance, "OwnerName") then
        return true
    end

    if safeFindFirstChild(instance, "Player") then
        return true
    end

    return false
end

local function getPlotFromInstance(instance)
    if not instance then
        return nil
    end

    if looksLikePlot(instance) then
        return instance
    end

    local ok, ancestors = pcall(function()
        return instance:GetAncestors()
    end)

    if not ok or not ancestors then
        return nil
    end

    for i = #ancestors, 1, -1 do
        if looksLikePlot(ancestors[i]) then
            return ancestors[i]
        end
    end

    return nil
end

local function raycastDownFromRoot()
    local rootPart = getRootPart()
    local character = rootPart and rootPart.Parent
    if not rootPart or not character then
        return nil
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}

    local ok, result = pcall(function()
        return workspace:Raycast(rootPart.Position, Vector3.new(0, -500, 0), params)
    end)

    if ok then
        return result
    end

    return nil
end

local function getPlotCandidates()
    local candidates = {}

    local function addCandidate(candidate)
        if candidate and (candidate:IsA("Model") or candidate:IsA("Folder")) then
            table.insert(candidates, candidate)
        end
    end

    local containers = {}

    local function addContainer(container)
        if container then
            table.insert(containers, container)
        end
    end

    addContainer(workspace:FindFirstChild("Plots"))
    addContainer(workspace:FindFirstChild("Plot"))
    addContainer(workspace:FindFirstChild("Bases"))
    addContainer(workspace:FindFirstChild("Base"))
    addContainer(workspace:FindFirstChild("Houses"))
    addContainer(workspace:FindFirstChild("Map"))
    addContainer(workspace:FindFirstChild("Game"))
    addContainer(workspace:FindFirstChild("Workspace"))
    addContainer(workspace:FindFirstChild("Spawned"))
    addContainer(workspace:FindFirstChild("Zones"))

    if #containers > 0 then
        for _, container in ipairs(containers) do
            if looksLikePlot(container) then
                addCandidate(container)
            end

            pcall(function()
                for _, child in ipairs(container:GetDescendants()) do
                    if looksLikePlot(child) then
                        addCandidate(child)
                    end
                end
            end)
        end
    else
        pcall(function()
            for _, child in ipairs(workspace:GetChildren()) do
                if looksLikePlot(child) then
                    addCandidate(child)
                end

                pcall(function()
                    for _, sub in ipairs(child:GetDescendants()) do
                        if looksLikePlot(sub) then
                            addCandidate(sub)
                        end
                    end
                end)
            end
        end)
    end

    return candidates
end

local function getNearestPlot(candidates)
    local rootPart = getRootPart()
    if not rootPart then
        return candidates[1]
    end

    local best = nil
    local bestDistance = math.huge

    for _, candidate in ipairs(candidates) do
        local primary = getEggPrimary(candidate)
        if primary then
            local distance = (rootPart.Position - primary.Position).Magnitude
            if distance < bestDistance then
                best = candidate
                bestDistance = distance
            end
        end
    end

    return best
end

local function getOwnPlot()
    local now = tick()

    if now - lastPlotCheck >= 0.25 then
        lastPlotCheck = now

        local result = raycastDownFromRoot()
        if result and result.Instance then
            local plot = getPlotFromInstance(result.Instance)
            if plot then
                cachedOwnPlot = plot
            end
        end
    end

    if cachedOwnPlot and cachedOwnPlot.Parent then
        return cachedOwnPlot
    end

    local candidates = getPlotCandidates()
    local nearest = getNearestPlot(candidates)
    if nearest then
        cachedOwnPlot = nearest
    end

    return cachedOwnPlot
end

local function keywordMatch(text)
    local cleaned = normalize(text)

    for _, word in ipairs(remoteKeywords) do
        if string.find(cleaned, word, 1, true) then
            return true
        end
    end

    return false
end

local function cacheRemotes()
    remoteCache = {}

    local function scan(container)
        if not container then
            return
        end

        pcall(function()
            for _, obj in ipairs(container:GetDescendants()) do
                if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                    local parentName = obj.Parent and obj.Parent.Name or ""
                    if keywordMatch(obj.Name) or keywordMatch(parentName) then
                        table.insert(remoteCache, obj)
                    end
                end
            end
        end)
    end

    pcall(scan, ReplicatedStorage)

    if #remoteCache == 0 then
        pcall(scan, workspace)
    end
end

local function fireRemotes(egg)
    if #remoteCache == 0 then
        cacheRemotes()
    end

    local primary = getEggPrimary(egg)

    for _, remote in ipairs(remoteCache) do
        pcall(function()
            if remote:IsA("RemoteEvent") then
                pcall(function()
                    remote:FireServer(egg)
                end)

                pcall(function()
                    remote:FireServer(egg.Name)
                end)

                if primary then
                    pcall(function()
                        remote:FireServer(primary.Name)
                    end)
                end

                pcall(function()
                    remote:FireServer()
                end)
            elseif remote:IsA("RemoteFunction") then
                pcall(function()
                    remote:InvokeServer(egg)
                end)

                pcall(function()
                    remote:InvokeServer(egg.Name)
                end)

                pcall(function()
                    remote:InvokeServer()
                end)
            end
        end)
    end
end

local function autoSteal(egg)
    if not egg then
        return
    end

    local rootPart = getRootPart()
    local primary = getEggPrimary(egg)

    if rootPart and primary and firetouchinterest then
        pcall(function()
            firetouchinterest(rootPart, primary, 0)
            firetouchinterest(rootPart, primary, 1)
        end)
    end

    local clickDetector = findFirstDescendantThatIsA(egg, "ClickDetector")
    if clickDetector and fireclickdetector then
        pcall(function()
            fireclickdetector(clickDetector)
        end)
    end

    local proximityPrompt = findFirstDescendantThatIsA(egg, "ProximityPrompt")
    if proximityPrompt and fireproximityprompt then
        pcall(function()
            fireproximityprompt(proximityPrompt)
        end)
    end

    fireRemotes(egg)
end

local function instantSteal(egg)
    local now = tick()
    if now - lastSteal >= Settings.StealInterval then
        lastSteal = now
        autoSteal(egg)
    end
end

local function findTargetEgg(broad)
    local bestTarget = nil
    local bestScore = -1
    local bestDistance = math.huge
    local rootPart = getRootPart()

    local containers = {}

    local function addContainer(container)
        if container then
            table.insert(containers, container)
        end
    end

    addContainer(workspace:FindFirstChild("Eggs"))
    addContainer(workspace:FindFirstChild("StealingZone"))
    addContainer(workspace:FindFirstChild("Spawns"))
    addContainer(workspace:FindFirstChild("EggSpawns"))
    addContainer(workspace:FindFirstChild("Zones"))
    addContainer(workspace:FindFirstChild("Map"))
    addContainer(workspace:FindFirstChild("Workspace"))
    addContainer(workspace:FindFirstChild("Active"))
    addContainer(workspace:FindFirstChild("Spawned"))
    addContainer(workspace:FindFirstChild("Crates"))
    addContainer(workspace:FindFirstChild("Pets"))
    addContainer(ReplicatedStorage:FindFirstChild("Eggs"))
    addContainer(ReplicatedStorage:FindFirstChild("Assets"))
    addContainer(ReplicatedStorage:FindFirstChild("Spawns"))

    if broad then
        addContainer(workspace)
        addContainer(ReplicatedStorage)
    end

    local function inspect(obj)
        local primary = getEggPrimary(obj)
        if not primary then
            return
        end

        local okDescendant, inWorkspace = pcall(function()
            return primary:IsDescendantOf(workspace)
        end)

        if not okDescendant or not inWorkspace then
            return
        end

        local value = getRarityValue(obj) or getRarityValue(primary)
        if not value then
            return
        end

        local score = rarityScore(value)
        if score <= 0 then
            return
        end

        local distance = 0
        if rootPart then
            distance = (rootPart.Position - primary.Position).Magnitude
        end

        if score > bestScore or (score == bestScore and distance < bestDistance) then
            bestTarget = obj
            bestScore = score
            bestDistance = distance
        end
    end

    for _, container in ipairs(containers) do
        pcall(function()
            for _, obj in ipairs(container:GetDescendants()) do
                inspect(obj)
            end
        end)
    end

    return bestTarget, bestDistance, bestScore
end

local function findTreadmillPart(plot)
    if cachedTreadmill and cachedTreadmill.Parent then
        return cachedTreadmill
    end

    local searchRoot = plot or getOwnPlot()
    if not searchRoot then
        return nil
    end

    local names = {
        "Treadmill",
        "Treadmills",
        "Conveyor",
        "Runner",
        "AFK",
        "WalkPad",
        "TreadmillPad",
        "Pad"
    }

    for _, name in ipairs(names) do
        local obj = safeFindFirstChild(searchRoot, name)
        if obj then
            local primary = getEggPrimary(obj)
            if primary then
                cachedTreadmill = primary
                return cachedTreadmill
            end
        end
    end

    local descendants
    pcall(function()
        descendants = searchRoot:GetDescendants()
    end)

    if descendants then
        for _, obj in ipairs(descendants) do
            local lower = normalize(obj.Name)
            if string.find(lower, "treadmill", 1, true) or string.find(lower, "conveyor", 1, true) or string.find(lower, "runner", 1, true) then
                local primary = getEggPrimary(obj)
                if primary then
                    cachedTreadmill = primary
                    return cachedTreadmill
                end
            end
        end
    end

    return nil
end

local function getTreadmillCFrame()
    local plot = getOwnPlot()
    local treadmill = findTreadmillPart(plot)
    if treadmill then
        return treadmill.CFrame
    end

    local primary = getEggPrimary(plot)
    if primary then
        return primary.CFrame
    end

    local rootPart = getRootPart()
    if rootPart then
        return rootPart.CFrame
    end

    return nil
end

local function treadmill()
    local humanoid = getHumanoid()
    local rootPart = getRootPart()
    if not humanoid or not rootPart then
        return
    end

    local baseCFrame = getTreadmillCFrame()
    if not baseCFrame then
        return
    end

    humanoid.WalkSpeed = Settings.NormalWalkSpeed

    if tick() - lastTreadmillSwitch >= 0.8 then
        treadmillDirection = treadmillDirection * -1
        lastTreadmillSwitch = tick()
    end

    local offset = baseCFrame.LookVector * (treadmillDirection * 5)
    humanoid:MoveTo(baseCFrame.Position + offset)
end

local function stopMovement()
    local humanoid = getHumanoid()
    if humanoid then
        humanoid:Move(Vector3.new(0, 0, 0), false)
        humanoid.WalkSpeed = Settings.NormalWalkSpeed
    end
end

local function getSpawnPosition()
    local spawnLocation = workspace:FindFirstChild("SpawnLocation") or workspace:FindFirstChildOfClass("SpawnLocation")
    if not spawnLocation then
        spawnLocation = workspace:FindFirstChild("Spawn") or workspace:FindFirstChild("Base")
    end

    if spawnLocation then
        if spawnLocation:IsA("Model") then
            local primary = spawnLocation.PrimaryPart or findFirstDescendantThatIsA(spawnLocation, "BasePart")
            if primary then
                return primary.Position
            end
        elseif spawnLocation:IsA("BasePart") then
            return spawnLocation.Position
        end
    end

    local plot = getOwnPlot()
    local treadmill = findTreadmillPart(plot)
    if treadmill then
        return treadmill.Position
    end

    local primary = getEggPrimary(plot)
    if primary then
        return primary.Position
    end

    return nil
end

local function engageTarget(target)
    local humanoid = getHumanoid()
    local rootPart = getRootPart()
    local primary = getEggPrimary(target)

    if not humanoid or not rootPart or not primary then
        return
    end

    local rarityText = tostring(getRarityValue(target) or getRarityValue(primary) or "Target")
    StatusLabel.Text = "Status: Sniping " .. rarityText

    humanoid.WalkSpeed = Settings.WalkSpeed
    humanoid:MoveTo(primary.Position)

    while Settings.Enabled and target.Parent do
        primary = getEggPrimary(target)
        rootPart = getRootPart()
        humanoid = getHumanoid()

        if not primary or not rootPart or not humanoid then
            break
        end

        local distance = (rootPart.Position - primary.Position).Magnitude
        humanoid.WalkSpeed = Settings.WalkSpeed
        humanoid:MoveTo(primary.Position)

        if distance <= Settings.SnipeRadius and Settings.WaitAtEgg then
            instantSteal(target)
        end

        task.wait(0.01)
    end

    humanoid = getHumanoid()
    if humanoid then
        humanoid.WalkSpeed = Settings.NormalWalkSpeed
    end
end

local function returnToSpawnInterruptible()
    if not Settings.ReturnToSpawn then
        return
    end

    State.Returning = true
    local spawnPosition = getSpawnPosition()
    local startTime = tick()

    while Settings.Enabled and State.Returning and tick() - startTime < Settings.ReturnTimeout do
        local target = findTargetEgg(false)

        if not target and tick() - lastBroadScan >= Settings.BroadScanInterval then
            lastBroadScan = tick()
            target = findTargetEgg(true)
        end

        if target and target.Parent then
            StatusLabel.Text = "Status: Egg still active, heading back to egg"
            engageTarget(target)
            spawnPosition = getSpawnPosition()
            startTime = tick()
        else
            local humanoid = getHumanoid()
            local rootPart = getRootPart()

            if not spawnPosition or not humanoid or not rootPart then
                break
            end

            local distanceToSpawn = (rootPart.Position - spawnPosition).Magnitude
            if distanceToSpawn <= Settings.SpawnReachDistance then
                break
            end

            humanoid.WalkSpeed = Settings.WalkSpeed
            humanoid:MoveTo(spawnPosition)
            StatusLabel.Text = "Status: Returning to spawn"
            task.wait(Settings.ReturnScanInterval)
        end
    end

    State.Returning = false
    stopMovement()
end

task.spawn(function()
    task.wait(2)
    cacheRemotes()

    while true do
        task.wait(5)
        if #remoteCache == 0 then
            cacheRemotes()
        end
    end
end)

task.spawn(function()
    while true do
        if Settings.Enabled then
            local target = findTargetEgg(false)

            if not target and tick() - lastBroadScan >= Settings.BroadScanInterval then
                lastBroadScan = tick()
                target = findTargetEgg(true)
            end

            if target then
                State.Returning = false
                engageTarget(target)
                returnToSpawnInterruptible()
            else
                StatusLabel.Text = "Status: Waiting for Secret, Eternal, Divine"
                treadmill()
            end
        else
            StatusLabel.Text = "Status: Idle"
            stopMovement()
        end

        task.wait(Settings.ScanInterval)
    end
end)

task.spawn(function()
    Player.Idled:Connect(function()
        if Settings.AntiAfk then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end
    end)
end)

ToggleButton.MouseButton1Click:Connect(function()
    Settings.Enabled = not Settings.Enabled

    if Settings.Enabled then
        ToggleButton.Text = "DISABLE SNIPE"
        ToggleButton.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
        StatusLabel.Text = "Status: Hunting Secret / Eternal / Divine"
    else
        ToggleButton.Text = "ENABLE SNIPE"
        ToggleButton.BackgroundColor3 = Color3.fromRGB(170, 35, 35)
        StatusLabel.Text = "Status: Idle"
    end
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then
        return
    end

    if input.KeyCode == Enum.KeyCode.RightShift then
        ScreenGui.Enabled = not ScreenGui.Enabled
    end
end)

game:BindToClose(function()
    pcall(function()
        ScreenGui:Destroy()
    end)
end)
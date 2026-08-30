local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local EggScanner = {}
EggScanner.__index = EggScanner

local allRarities = {"common", "uncommon", "rare", "epic", "legendary", "mythic", "cosmic", "secret", "eternal", "divine"}
local selectedRarities = {"secret", "eternal", "divine"}
local scanRadius = 5000
local isScanning = false
local foundEggs = {}
local currentTarget = nil

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Parent = game:GetService("CoreGui")
ScreenGui.Name = "EggScannerGUI"

local MainFrame = Instance.new("Frame")
MainFrame.Parent = ScreenGui
MainFrame.Size = UDim2.new(0, 350, 0, 500)
MainFrame.Position = UDim2.new(0.7, 0, 0.1, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true

local UICorner = Instance.new("UICorner")
UICorner.Parent = MainFrame
UICorner.CornerRadius = UDim.new(0, 12)

local Title = Instance.new("TextLabel")
Title.Parent = MainFrame
Title.Size = UDim2.new(1, 0, 0, 35)
Title.Position = UDim2.new(0, 0, 0, 10)
Title.BackgroundTransparency = 1
Title.Text = "Egg Scanner"
Title.TextColor3 = Color3.fromRGB(255, 200, 50)
Title.TextSize = 18
Title.Font = Enum.Font.GothamBold

local ToggleButton = Instance.new("TextButton")
ToggleButton.Parent = MainFrame
ToggleButton.Size = UDim2.new(0.8, 0, 0, 40)
ToggleButton.Position = UDim2.new(0.1, 0, 0, 55)
ToggleButton.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
ToggleButton.BorderSizePixel = 0
ToggleButton.Text = "Scanner: OFF"
ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleButton.TextSize = 16
ToggleButton.Font = Enum.Font.GothamBold

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.Parent = ToggleButton
ToggleCorner.CornerRadius = UDim.new(0, 8)

local SelectRarityButton = Instance.new("TextButton")
SelectRarityButton.Parent = MainFrame
SelectRarityButton.Size = UDim2.new(0.8, 0, 0, 40)
SelectRarityButton.Position = UDim2.new(0.1, 0, 0, 105)
SelectRarityButton.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
SelectRarityButton.BorderSizePixel = 0
SelectRarityButton.Text = "Select Rarity"
SelectRarityButton.TextColor3 = Color3.fromRGB(255, 255, 255)
SelectRarityButton.TextSize = 16
SelectRarityButton.Font = Enum.Font.GothamBold

local SelectRarityCorner = Instance.new("UICorner")
SelectRarityCorner.Parent = SelectRarityButton
SelectRarityCorner.CornerRadius = UDim.new(0, 8)

local RarityFrame = Instance.new("Frame")
RarityFrame.Parent = MainFrame
RarityFrame.Size = UDim2.new(0.9, 0, 0, 280)
RarityFrame.Position = UDim2.new(0.05, 0, 0, 155)
RarityFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
RarityFrame.BorderSizePixel = 0
RarityFrame.Visible = false

local RarityCorner = Instance.new("UICorner")
RarityCorner.Parent = RarityFrame
RarityCorner.CornerRadius = UDim.new(0, 8)

local RarityTitle = Instance.new("TextLabel")
RarityTitle.Parent = RarityFrame
RarityTitle.Size = UDim2.new(1, 0, 0, 25)
RarityTitle.Position = UDim2.new(0, 0, 0, 5)
RarityTitle.BackgroundTransparency = 1
RarityTitle.Text = "Click to toggle rarities"
RarityTitle.TextColor3 = Color3.fromRGB(200, 200, 200)
RarityTitle.TextSize = 13
RarityTitle.Font = Enum.Font.GothamBold

local ScrollingFrame = Instance.new("ScrollingFrame")
ScrollingFrame.Parent = RarityFrame
ScrollingFrame.Size = UDim2.new(0.9, 0, 0, 240)
ScrollingFrame.Position = UDim2.new(0.05, 0, 0, 35)
ScrollingFrame.BackgroundTransparency = 1
ScrollingFrame.BorderSizePixel = 0
ScrollingFrame.ScrollBarThickness = 6
ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)
ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, #allRarities * 25)

local rarityButtons = {}

local function updateRarityButtons()
    for rarity, button in pairs(rarityButtons) do
        local isSelected = false
        for _, selectedRarity in pairs(selectedRarities) do
            if selectedRarity == rarity then
                isSelected = true
                break
            end
        end

        if isSelected then
            button.BackgroundColor3 = Color3.fromRGB(0, 150, 0)
        else
            button.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
        end
    end
end

for i, rarity in pairs(allRarities) do
    local RarityButton = Instance.new("TextButton")
    RarityButton.Parent = ScrollingFrame
    RarityButton.Size = UDim2.new(0.9, 0, 0, 22)
    RarityButton.Position = UDim2.new(0.05, 0, 0, (i - 1) * 25)
    RarityButton.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
    RarityButton.BorderSizePixel = 0
    RarityButton.Text = rarity:sub(1, 1):upper() .. rarity:sub(2)
    RarityButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    RarityButton.TextSize = 12
    RarityButton.Font = Enum.Font.Gotham

    local RarityButtonCorner = Instance.new("UICorner")
    RarityButtonCorner.Parent = RarityButton
    RarityButtonCorner.CornerRadius = UDim.new(0, 5)

    RarityButton.MouseButton1Click:Connect(function()
        local isSelected = false
        local selectedIndex = nil
        for idx, selectedRarity in pairs(selectedRarities) do
            if selectedRarity == rarity then
                isSelected = true
                selectedIndex = idx
                break
            end
        end

        if isSelected and selectedIndex then
            table.remove(selectedRarities, selectedIndex)
        else
            table.insert(selectedRarities, rarity)
        end

        updateRarityButtons()
        updateStatusLabel()
    end)

    rarityButtons[rarity] = RarityButton
end

updateRarityButtons()

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Parent = MainFrame
StatusLabel.Size = UDim2.new(1, 0, 0, 25)
StatusLabel.Position = UDim2.new(0, 0, 0, 445)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "Selected: Secret, Eternal, Divine"
StatusLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
StatusLabel.TextSize = 12
StatusLabel.Font = Enum.Font.Gotham

local FoundLabel = Instance.new("TextLabel")
FoundLabel.Parent = MainFrame
FoundLabel.Size = UDim2.new(1, 0, 0, 25)
FoundLabel.Position = UDim2.new(0, 0, 0, 470)
FoundLabel.BackgroundTransparency = 1
FoundLabel.Text = "Found: 0"
FoundLabel.TextColor3 = Color3.fromRGB(255, 180, 100)
FoundLabel.TextSize = 12
FoundLabel.Font = Enum.Font.GothamBold

local function updateStatusLabel()
    local rarityNames = {}
    for _, rarity in pairs(selectedRarities) do
        table.insert(rarityNames, rarity:sub(1, 1):upper() .. rarity:sub(2))
    end
    StatusLabel.Text = "Selected: " .. table.concat(rarityNames, ", ")
end

local function updateFoundLabel()
    FoundLabel.Text = "Found: " .. #foundEggs
end

SelectRarityButton.MouseButton1Click:Connect(function()
    RarityFrame.Visible = not RarityFrame.Visible
end)

function EggScanner.new()
    local self = setmetatable({}, EggScanner)
    return self
end

function EggScanner:setRarities(rarities)
    selectedRarities = rarities
    updateRarityButtons()
    updateStatusLabel()
end

function EggScanner:getRarities()
    return selectedRarities
end

function EggScanner:setScanRadius(radius)
    scanRadius = radius
end

function EggScanner:getCharacter()
    return LocalPlayer.Character
end

function EggScanner:getRootPart()
    local character = self:getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

function EggScanner:getEggRarity(egg)
    local fullName = egg.Name:lower()
    local fullPath = egg:GetFullName():lower()
    local parentName = egg.Parent and egg.Parent.Name:lower() or ""
    local parentParentName = egg.Parent and egg.Parent.Parent and egg.Parent.Parent.Name:lower() or ""

    local searchStrings = {
        fullName,
        fullPath,
        parentName,
        parentParentName
    }

    for _, rarity in pairs(allRarities) do
        for _, searchString in pairs(searchStrings) do
            if searchString:find(rarity) then
                return rarity
            end
        end
    end

    local attributes = egg:GetAttributes()
    for attrName, attrValue in pairs(attributes) do
        if type(attrValue) == "string" then
            local lowerValue = attrValue:lower()
            local lowerAttrName = attrName:lower()
            for _, rarity in pairs(allRarities) do
                if lowerValue:find(rarity) or lowerAttrName:find(rarity) then
                    return rarity
                end
            end
        end
    end

    if egg:IsA("Model") then
        for _, child in pairs(egg:GetDescendants()) do
            if child:IsA("BasePart") or child:IsA("Model") then
                local childName = child.Name:lower()
                local childParentName = child.Parent and child.Parent.Name:lower() or ""
                for _, rarity in pairs(allRarities) do
                    if childName:find(rarity) or childParentName:find(rarity) then
                        return rarity
                    end
                end
            end
            if child:IsA("StringValue") or child:IsA("Configuration") then
                local childName = child.Name:lower()
                local childValue = tostring(child.Value or ""):lower()
                for _, rarity in pairs(allRarities) do
                    if childName:find(rarity) or childValue:find(rarity) then
                        return rarity
                    end
                end
            end
        end
    end

    return "unknown"
end

function EggScanner:isEgg(instance)
    if not instance then return false end

    local name = instance.Name:lower()
    local parentName = instance.Parent and instance.Parent.Name:lower() or ""

    if name:find("egg") or parentName:find("egg") then
        return true
    end

    if instance:IsA("BasePart") then
        if instance.Anchored == false and instance.CanCollide == true then
            for _, rarity in pairs(allRarities) do
                if name:find(rarity) then
                    return true
                end
            end
        end
    end

    if instance:IsA("Model") then
        local primaryPart = instance.PrimaryPart or instance:FindFirstChild("Handle") or instance:FindFirstChildOfClass("BasePart")
        if primaryPart then
            for _, rarity in pairs(allRarities) do
                if name:find(rarity) then
                    return true
                end
            end
        end
    end

    return false
end

function EggScanner:scanWorkspace()
    local eggs = {}
    local rootPart = self:getRootPart()
    local scanPosition = rootPart and rootPart.Position or Vector3.new(0, 0, 0)

    for _, instance in pairs(workspace:GetDescendants()) do
        if self:isEgg(instance) then
            local eggPart = nil

            if instance:IsA("BasePart") then
                eggPart = instance
            elseif instance:IsA("Model") then
                eggPart = instance.PrimaryPart or instance:FindFirstChild("Handle") or instance:FindFirstChildOfClass("BasePart")
            end

            if eggPart then
                local rarity = self:getEggRarity(instance)
                local isTargetRarity = false
                for _, targetRarity in pairs(selectedRarities) do
                    if rarity == targetRarity then
                        isTargetRarity = true
                        break
                    end
                end

                if isTargetRarity then
                    local distance = (eggPart.Position - scanPosition).Magnitude
                    if distance <= scanRadius then
                        table.insert(eggs, {
                            instance = instance,
                            part = eggPart,
                            rarity = rarity,
                            position = eggPart.Position,
                            distance = distance,
                            parent = instance.Parent,
                            name = instance.Name
                        })
                    end
                end
            end
        end
    end

    table.sort(eggs, function(a, b)
        return a.distance < b.distance
    end)

    foundEggs = eggs
    updateFoundLabel()
    return eggs
end

function EggScanner:startScanning(callback)
    if isScanning then return end
    isScanning = true

    ToggleButton.Text = "Scanner: ON"
    ToggleButton.BackgroundColor3 = Color3.fromRGB(0, 150, 0)

    task.spawn(function()
        while isScanning do
            local eggs = self:scanWorkspace()
            if callback then
                callback(eggs)
            end
            task.wait(0.5)
        end
    end)
end

function EggScanner:stopScanning()
    isScanning = false

    ToggleButton.Text = "Scanner: OFF"
    ToggleButton.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
end

function EggScanner:scanOnce()
    return self:scanWorkspace()
end

function EggScanner:getNearestEgg()
    local rootPart = self:getRootPart()
    if not rootPart then return nil end

    local nearestEgg = nil
    local nearestDistance = math.huge

    for _, egg in pairs(foundEggs) do
        if egg.part and egg.part.Parent then
            local distance = (egg.part.Position - rootPart.Position).Magnitude
            if distance < nearestDistance then
                nearestDistance = distance
                nearestEgg = egg
            end
        end
    end

    return nearestEgg
end

function EggScanner:getEggsByRarity(rarity)
    local matchingEggs = {}
    for _, egg in pairs(foundEggs) do
        if egg.rarity == rarity then
            table.insert(matchingEggs, egg)
        end
    end
    return matchingEggs
end

function EggScanner:getAllEggs()
    return foundEggs
end

function EggScanner:getCurrentTarget()
    return currentTarget
end

function EggScanner:setCurrentTarget(egg)
    currentTarget = egg
end

function EggScanner:clearCurrentTarget()
    currentTarget = nil
end

function EggScanner:isEggStillValid(egg)
    if not egg or not egg.part or not egg.part.Parent then return false end
    if not egg.instance or not egg.instance.Parent then return false end
    return true
end

function EggScanner:getTargetRaritiesList()
    return selectedRarities
end

ToggleButton.MouseButton1Click:Connect(function()
    local scanner = EggScanner.new()
    if isScanning then
        scanner:stopScanning()
    else
        scanner:startScanning(function(eggs)
            local rarityCounts = {}
            for _, egg in pairs(eggs) do
                rarityCounts[egg.rarity] = (rarityCounts[egg.rarity] or 0) + 1
            end
        end)
    end
end)

return EggScanner
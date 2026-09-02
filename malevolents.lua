-- Target Setup & Dependencies
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

-- Configuration Defaults
local tweenSpeed = 1000
local autoFarmActive = false
local isStealing = false
local selectedRarities = {
    ["Common"]    = true,
    ["Uncommon"]  = true,
    ["Rare"]      = true,
    ["Epic"]      = true,
    ["Legendary"] = true,
    ["Mythic"]    = true,
    ["Cosmic"]    = true,
    ["Secret"]    = true,
    ["Eternal"]   = true,
    ["Divine"]    = true
}

local rarityList = {
    "Common", "Uncommon", "Rare", "Epic", 
    "Legendary", "Mythic", "Cosmic", "Secret", "Eternal", "Divine"
}

-- Cleanup pre-existing UI
if CoreGui:FindFirstChild("StealEggGui") then
    CoreGui.StealEggGui:Destroy()
end

-- UI Construction
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "StealEggGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = CoreGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 320, 0, 460)
MainFrame.Position = UDim2.new(0.5, -160, 0.5, -230)
MainFrame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local UICorner = Instance.new("UICorner")
UICorner.CornerRadius = UDim.new(0, 8)
UICorner.Parent = MainFrame

-- Title Bar
local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -20, 0, 40)
TitleLabel.Position = UDim2.new(0, 10, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "Egg Stealer (Universal Fix)"
TitleLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
TitleLabel.TextSize = 15
TitleLabel.Font = Enum.Font.SourceSansBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = MainFrame

-- Speed Control Header
local SpeedLabel = Instance.new("TextLabel")
SpeedLabel.Size = UDim2.new(1, -20, 0, 20)
SpeedLabel.Position = UDim2.new(0, 10, 0, 45)
SpeedLabel.BackgroundTransparency = 1
SpeedLabel.Text = "Tween Speed: " .. tweenSpeed .. " studs/sec"
SpeedLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
SpeedLabel.TextSize = 13
SpeedLabel.Font = Enum.Font.SourceSans
SpeedLabel.TextXAlignment = Enum.TextXAlignment.Left
SpeedLabel.Parent = MainFrame

-- Speed Slider Frame
local SliderBG = Instance.new("Frame")
SliderBG.Size = UDim2.new(1, -20, 0, 10)
SliderBG.Position = UDim2.new(0, 10, 0, 70)
SliderBG.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
SliderBG.BorderSizePixel = 0
SliderBG.Parent = MainFrame

local SliderCorner = Instance.new("UICorner")
SliderCorner.CornerRadius = UDim.new(1, 0)
SliderCorner.Parent = SliderBG

local SliderFill = Instance.new("Frame")
local initialPercent = (tweenSpeed - 100) / (2000 - 100)
SliderFill.Size = UDim2.new(initialPercent, 0, 1, 0)
SliderFill.BackgroundColor3 = Color3.fromRGB(90, 120, 240)
SliderFill.BorderSizePixel = 0
SliderFill.Parent = SliderBG

local FillCorner = Instance.new("UICorner")
FillCorner.CornerRadius = UDim.new(1, 0)
FillCorner.Parent = SliderFill

local SliderBtn = Instance.new("TextButton")
SliderBtn.Size = UDim2.new(1, 0, 1, 0)
SliderBtn.BackgroundTransparency = 1
SliderBtn.Text = ""
SliderBtn.Parent = SliderBG

-- Slider Logic
local dragging = false
local function updateSlider(input)
    local pos = math.clamp((input.Position.X - SliderBG.AbsolutePosition.X) / SliderBG.AbsoluteSize.X, 0, 1)
    SliderFill.Size = UDim2.new(pos, 0, 1, 0)
    tweenSpeed = math.floor(100 + (pos * (2000 - 100)))
    SpeedLabel.Text = "Tween Speed: " .. tweenSpeed .. " studs/sec"
end

SliderBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        updateSlider(input)
    end
end)

SliderBtn.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

game:GetService("UserInputService").InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSlider(input)
    end
end)

-- Rarities Selection Label
local RarityHeader = Instance.new("TextLabel")
RarityHeader.Size = UDim2.new(1, -20, 0, 20)
RarityHeader.Position = UDim2.new(0, 10, 0, 95)
RarityHeader.BackgroundTransparency = 1
RarityHeader.Text = "Target Rarities:"
RarityHeader.TextColor3 = Color3.fromRGB(180, 180, 180)
RarityHeader.TextSize = 13
RarityHeader.Font = Enum.Font.SourceSans
RarityHeader.TextXAlignment = Enum.TextXAlignment.Left
RarityHeader.Parent = MainFrame

-- Scroll Container
local ScrollContainer = Instance.new("ScrollingFrame")
ScrollContainer.Size = UDim2.new(1, -20, 0, 210)
ScrollContainer.Position = UDim2.new(0, 10, 0, 120)
ScrollContainer.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
ScrollContainer.BorderSizePixel = 0
ScrollContainer.CanvasSize = UDim2.new(0, 0, 0, #rarityList * 32)
ScrollContainer.ScrollBarThickness = 4
ScrollContainer.Parent = MainFrame

local UIListLayout = Instance.new("UIListLayout")
UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
UIListLayout.Padding = UDim.new(0, 4)
UIListLayout.Parent = ScrollContainer

for idx, rarity in ipairs(rarityList) do
    local ToggleBtn = Instance.new("TextButton")
    ToggleBtn.Size = UDim2.new(1, -8, 0, 28)
    ToggleBtn.BackgroundColor3 = selectedRarities[rarity] and Color3.fromRGB(50, 160, 90) or Color3.fromRGB(45, 45, 52)
    ToggleBtn.Text = rarity
    ToggleBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
    ToggleBtn.TextSize = 13
    ToggleBtn.Font = Enum.Font.SourceSansBold
    ToggleBtn.Parent = ScrollContainer
    
    local BtnCorner = Instance.new("UICorner")
    BtnCorner.CornerRadius = UDim.new(0, 4)
    BtnCorner.Parent = ToggleBtn

    ToggleBtn.MouseButton1Click:Connect(function()
        selectedRarities[rarity] = not selectedRarities[rarity]
        ToggleBtn.BackgroundColor3 = selectedRarities[rarity] and Color3.fromRGB(50, 160, 90) or Color3.fromRGB(45, 45, 52)
    end)
end

-- AutoFarm Button
local AutoFarmBtn = Instance.new("TextButton")
AutoFarmBtn.Size = UDim2.new(1, -20, 0, 35)
AutoFarmBtn.Position = UDim2.new(0, 10, 0, 350)
AutoFarmBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
AutoFarmBtn.Text = "AUTO-FARM (EVENT): OFF"
AutoFarmBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AutoFarmBtn.TextSize = 14
AutoFarmBtn.Font = Enum.Font.SourceSansBold
AutoFarmBtn.Parent = MainFrame

local AutoFarmCorner = Instance.new("UICorner")
AutoFarmCorner.CornerRadius = UDim.new(0, 6)
AutoFarmCorner.Parent = AutoFarmBtn

-- Single Steal Button
local ActionBtn = Instance.new("TextButton")
ActionBtn.Size = UDim2.new(1, -20, 0, 30)
ActionBtn.Position = UDim2.new(0, 10, 0, 395)
ActionBtn.BackgroundColor3 = Color3.fromRGB(90, 120, 240)
ActionBtn.Text = "STEAL ONCE"
ActionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ActionBtn.TextSize = 13
ActionBtn.Font = Enum.Font.SourceSansBold
ActionBtn.Parent = MainFrame

local ActionCorner = Instance.new("UICorner")
ActionCorner.CornerRadius = UDim.new(0, 6)
ActionCorner.Parent = ActionBtn

--------------------------------------------------------------------------------
-- Universal Search & Flexible Movement Engine
--------------------------------------------------------------------------------
local function getRoot()
    local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    return character:WaitForChild("HumanoidRootPart")
end

local function highSpeedTravel(targetCFrame)
    local root = getRoot()
    local character = LocalPlayer.Character
    if not root or not character then return end

    local noclipConnection = RunService.Stepped:Connect(function()
        if character then
            for _, part in ipairs(character:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
    end)

    local totalDistance = (root.Position - targetCFrame.Position).Magnitude
    local maxSegment = 150
    local segments = math.ceil(totalDistance / maxSegment)
    
    local startPos = root.Position
    local endPos = targetCFrame.Position

    for i = 1, segments do
        if not root or not root.Parent then break end
        
        local alpha = i / segments
        local nextPos = startPos:Lerp(endPos, alpha)
        local stepCFrame = CFrame.new(nextPos, endPos)
        
        local segmentDistance = (root.Position - nextPos).Magnitude
        local duration = segmentDistance / math.max(tweenSpeed, 1)
        
        root.AssemblyLinearVelocity = Vector3.zero
        
        local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Linear)
        local tween = TweenService:Create(root, tweenInfo, {CFrame = stepCFrame})
        
        tween:Play()
        tween.Completed:Wait()
        task.wait(0.01)
    end

    noclipConnection:Disconnect()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = targetCFrame
    end
end

-- Matches rarity anywhere inside the object name or attributes
local function isTargetRarity(eggModel)
    local fullText = eggModel.Name:lower()
    
    for _, item in ipairs(eggModel:GetDescendants()) do
        if item:IsA("StringValue") or item:IsA("TextLabel") then
            fullText = fullText .. " " .. item.Value:lower() .. " " .. (item:IsA("TextLabel") and item.Text:lower() or "")
        end
    end
    
    for rarityName, enabled in pairs(selectedRarities) do
        if enabled and string.find(fullText, rarityName:lower()) then
            return true
        end
    end
    return false
end

local function stealEgg(eggModel)
    if isStealing or not eggModel then return end
    isStealing = true

    local root = getRoot()
    local startCFrame = root.CFrame
    local targetPart = eggModel.PrimaryPart or eggModel:FindFirstChildWhichIsA("BasePart", true)
    
    if targetPart then
        -- 1. Travel directly to the egg
        highSpeedTravel(targetPart.CFrame * CFrame.new(0, 2, 0))
        
        -- 2. Trigger Proximity Prompts or Click Detectors
        local prompt = eggModel:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt then
            prompt.HoldDuration = 0
            fireproximityprompt(prompt)
        end
        
        local clickDetector = eggModel:FindFirstChildWhichIsA("ClickDetector", true)
        if clickDetector then
            fireclickdetector(clickDetector)
        end
        
        -- 3. Stand for up to 5 seconds or leave as soon as the egg vanishes
        local startTime = tick()
        while (tick() - startTime) < 5 do
            if not eggModel or not eggModel.Parent then
                break
            end
            task.wait(0.1)
        end
        
        -- 4. Return to Start Position
        highSpeedTravel(startCFrame)
    end

    isStealing = false
end

-- Broad Search across Workspace for Eggs
local function getEggs()
    local found = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Model") and (string.find(obj.Name:lower(), "egg") or string.find(obj.Name:lower(), "nest")) then
            table.insert(found, obj)
        end
    end
    return found
end

local function manualScan()
    if isStealing then return end
    local eggs = getEggs()
    for _, egg in ipairs(eggs) do
        if isTargetRarity(egg) then
            stealEgg(egg)
            break
        end
    end
end

-- Continuous scanning thread when Auto-Farm is active
task.spawn(function()
    while true do
        task.wait(0.2)
        if autoFarmActive and not isStealing then
            manualScan()
        end
    end
end)

AutoFarmBtn.MouseButton1Click:Connect(function()
    autoFarmActive = not autoFarmActive
    if autoFarmActive then
        AutoFarmBtn.Text = "AUTO-FARM (EVENT): ON"
        AutoFarmBtn.BackgroundColor3 = Color3.fromRGB(50, 160, 90)
    else
        AutoFarmBtn.Text = "AUTO-FARM (EVENT): OFF"
        AutoFarmBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
    end
end)

ActionBtn.MouseButton1Click:Connect(function()
    manualScan()
end)


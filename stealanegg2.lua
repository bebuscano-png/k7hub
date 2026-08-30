--[[
    STEAL AN EGG — Auto Steal + Rarity Scanner
    Executor: Delta

    Features:
      - Auto-discovers eggs in workspace, detects rarity (Attribute -> Value -> Name)
      - Toggle button opens a panel: pick which rarities to target, see live list
      - Auto-steal loop: walks to nearest matching egg, grabs it
        (fires ProximityPrompt if present, falls back to touch-simulation),
        then walks back to base and repeats
      - Speed slider 16-3000 studs/sec, live-adjustable while running
      - Toggle button: ON = auto-steal running, OFF = fully stopped (walkspeed restored)

    Usage: paste into Delta while in-game, in your own base/area.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------

local EGG_NAME_PATTERNS = { "egg", "Egg", "EGG" }
local RARITY_KEYWORDS = {
    "Common", "Uncommon", "Rare", "Epic", "Legendary",
    "Mythic", "Cosmic", "Secret", "Eternal", "Divine"
}
local BASE_NAME_PATTERNS = { "Base", "Pen", "SafeZone", "Home" }

local DEFAULT_WALKSPEED = 16
local MAX_WALKSPEED = 3000
local GRAB_RANGE = 6          -- studs, how close counts as "reached the egg"
local BASE_RANGE = 8
local LOOP_WAIT = 0.15

----------------------------------------------------------------
-- STATE
----------------------------------------------------------------

local eggLog = {}          -- id -> {name, rarity, source, status, instance, firstSeen, lastSeen, pos}
local eggCounter = 0
local selectedRarities = {}   -- rarity string -> true/false, toggled in UI
local autoStealOn = false
local currentSpeed = DEFAULT_WALKSPEED
local basePos = nil            -- Vector3, auto-discovered or set on start
local stolenCount = 0

-- fast-path index: only active eggs whose rarity is currently selected.
-- rebuilt incrementally (not by scanning eggLog) whenever status/selection changes.
local activeTargets = {} -- id -> entry

local function nowStamp() return os.date("%H:%M:%S") end

local function getChar()
    return LocalPlayer.Character
end

local function getHRP()
    local c = getChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local c = getChar()
    return c and c:FindFirstChildOfClass("Humanoid")
end

----------------------------------------------------------------
-- DETECTION HELPERS
----------------------------------------------------------------

local function looksLikeEgg(inst)
    if not inst then return false end
    if not (inst:IsA("BasePart") or inst:IsA("Model") or inst:IsA("Folder")) then
        return false
    end
    local n = inst.Name
    for _, pat in ipairs(EGG_NAME_PATTERNS) do
        if string.find(n, pat) then return true end
    end
    return false
end

local function looksLikeBase(inst)
    if not inst then return false end
    local n = inst.Name
    for _, pat in ipairs(BASE_NAME_PATTERNS) do
        if string.find(n, pat) then return true end
    end
    return false
end

local function extractRarityFromString(s)
    if not s then return nil end
    for _, kw in ipairs(RARITY_KEYWORDS) do
        if string.find(s, kw) then return kw end
    end
    return nil
end

local function detectRarity(inst)
    local ok, attrs = pcall(function() return inst:GetAttributes() end)
    if ok and attrs then
        for key, val in pairs(attrs) do
            if string.find(string.lower(key), "rar") and type(val) == "string" then
                return val, "Attribute:" .. key
            end
        end
    end
    for _, child in ipairs(inst:GetChildren()) do
        local ok2, attrs2 = pcall(function() return child:GetAttributes() end)
        if ok2 and attrs2 then
            for key, val in pairs(attrs2) do
                if string.find(string.lower(key), "rar") and type(val) == "string" then
                    return val, "ChildAttribute:" .. child.Name .. "." .. key
                end
            end
        end
    end
    for _, child in ipairs(inst:GetDescendants()) do
        if (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue"))
            and string.find(string.lower(child.Name), "rar") then
            return tostring(child.Value), "ValueObject:" .. child.Name
        end
    end
    local direct = extractRarityFromString(inst.Name)
    if direct then return direct, "Name:" .. inst.Name end
    for _, child in ipairs(inst:GetDescendants()) do
        local hit = extractRarityFromString(child.Name)
        if hit then return hit, "DescendantName:" .. child.Name end
    end
    return "Unknown", "NoSourceFound"
end

local function getPivotPos(inst)
    if inst:IsA("BasePart") then return inst.Position end
    local ok, cf = pcall(function() return inst:GetPivot() end)
    if ok then return cf.Position end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("BasePart") then return d.Position end
    end
    return nil
end

----------------------------------------------------------------
-- LOGGING (scanner half)
----------------------------------------------------------------

local function logEgg(inst)
    if not looksLikeEgg(inst) then return end
    for _, entry in pairs(eggLog) do
        if entry.instance == inst then
            entry.status = "active"
            entry.lastSeen = nowStamp()
            if selectedRarities[entry.rarity] then
                activeTargets[entry.id] = entry
            end
            return
        end
    end
    local rarity, source = detectRarity(inst)
    eggCounter = eggCounter + 1
    local id = eggCounter
    local pos = getPivotPos(inst) -- cache once; static eggs don't move

    local entry = {
        id = id,
        name = inst.Name, rarity = rarity, source = source,
        status = "active", firstSeen = nowStamp(), lastSeen = nowStamp(),
        instance = inst, pos = pos,
    }
    eggLog[id] = entry

    if selectedRarities[rarity] == nil then
        selectedRarities[rarity] = false
    elseif selectedRarities[rarity] then
        activeTargets[id] = entry
    end

    inst.AncestryChanged:Connect(function(_, parent)
        if parent == nil and eggLog[id] then
            eggLog[id].status = "removed"
            eggLog[id].lastSeen = nowStamp()
            activeTargets[id] = nil
        end
    end)
end

local function scanExisting()
    for _, inst in ipairs(workspace:GetDescendants()) do
        logEgg(inst)
        if not basePos and looksLikeBase(inst) then
            local p = getPivotPos(inst)
            if p then basePos = p end
        end
    end
end

workspace.DescendantAdded:Connect(function(inst)
    logEgg(inst)
    if not basePos and looksLikeBase(inst) then
        local p = getPivotPos(inst)
        if p then basePos = p end
    end
end)

scanExisting()

----------------------------------------------------------------
-- MOVEMENT
----------------------------------------------------------------

local function setWalkspeed(v)
    currentSpeed = v
    local hum = getHumanoid()
    if hum then hum.WalkSpeed = v end
end

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    if autoStealOn then setWalkspeed(currentSpeed) end
end)

local function stepToward(targetPos, range)
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not hum then return false end

    local diff = targetPos - hrp.Position
    diff = Vector3.new(diff.X, 0, diff.Z)
    local dist = diff.Magnitude

    if dist <= range then
        hum:MoveTo(hrp.Position)
        return true
    end

    hum:MoveTo(targetPos)
    return false
end

----------------------------------------------------------------
-- GRAB LOGIC (try ProximityPrompt, fall back to touch simulation)
----------------------------------------------------------------

local function findPrompt(inst)
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            return d
        end
    end
    return nil
end

local function findTouchPart(inst)
    if inst:IsA("BasePart") then return inst end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("BasePart") then return d end
    end
    return nil
end

local function attemptGrab(inst)
    local prompt = findPrompt(inst)
    if prompt then
        local ok = pcall(function()
            if prompt.HoldDuration and prompt.HoldDuration > 0 then
                -- some executors need the hold simulated rather than instant-fired
                fireproximityprompt(prompt, prompt.HoldDuration)
            else
                fireproximityprompt(prompt)
            end
        end)
        if ok then return true end
    end

    local part = findTouchPart(inst)
    local hrp = getHRP()
    if part and hrp then
        local ok = pcall(function()
            firetouchinterest(hrp, part, 0)
            task.wait(0.05)
            firetouchinterest(hrp, part, 1)
        end)
        if ok then return true end
    end

    return false
end

----------------------------------------------------------------
-- MAIN AUTO-STEAL LOOP
----------------------------------------------------------------

local function findNearestTargetEgg()
    local hrp = getHRP()
    if not hrp then return nil end
    local hrpPos = hrp.Position

    local best, bestDistSq = nil, math.huge
    for id, entry in pairs(activeTargets) do
        local inst = entry.instance
        if inst and inst.Parent and entry.pos then
            local dx = entry.pos.X - hrpPos.X
            local dz = entry.pos.Z - hrpPos.Z
            local distSq = dx * dx + dz * dz
            if distSq < bestDistSq then
                best, bestDistSq = entry, distSq
            end
        else
            activeTargets[id] = nil
        end
    end
    return best
end

local STAND_RANGE = 5 -- studs, "standing on/near" threshold for instant-fire
local STAND_CHECK_HZ = 10 -- checks per second; 5-stud proximity doesn't need 60fps
local standCheckAccum = 0

local function checkStandingOnEgg()
    local hrp = getHRP()
    if not hrp then return end
    local hrpPos = hrp.Position

    -- only iterates the small active+selected index, not the whole log
    for id, entry in pairs(activeTargets) do
        local inst = entry.instance
        if inst and inst.Parent then
            local pos = entry.pos
            if pos then
                local dx = pos.X - hrpPos.X
                local dz = pos.Z - hrpPos.Z
                -- flat squared-distance check, no sqrt, no Vector3 subtraction/Magnitude
                if (dx * dx + dz * dz) <= (STAND_RANGE * STAND_RANGE) then
                    attemptGrab(inst)
                    entry.status = "removed"
                    entry.lastSeen = nowStamp()
                    stolenCount = stolenCount + 1
                    activeTargets[id] = nil
                end
            end
        else
            -- instance gone but AncestryChanged didn't fire for some reason; clean up
            activeTargets[id] = nil
        end
    end
end

-- throttled: runs ~10x/sec instead of every Heartbeat (60x/sec)
RunService.Heartbeat:Connect(function(dt)
    if not autoStealOn then return end
    standCheckAccum = standCheckAccum + dt
    if standCheckAccum >= (1 / STAND_CHECK_HZ) then
        standCheckAccum = 0
        checkStandingOnEgg()
    end
end)

task.spawn(function()
    while true do
        task.wait(LOOP_WAIT)
        if autoStealOn then
            local target = findNearestTargetEgg()
            if target then
                local pos = target.pos
                if pos then
                    local reached = stepToward(pos, GRAB_RANGE)
                    if reached then
                        attemptGrab(target.instance)
                        target.status = "removed"
                        target.lastSeen = nowStamp()
                        stolenCount = stolenCount + 1
                        activeTargets[target.id] = nil
                        -- no wait — loop immediately looks for the next egg;
                        -- base-return now runs in its own thread so it doesn't
                        -- block the next steal attempt
                        if basePos then
                            task.spawn(function()
                                local homeReached = false
                                local startTime = tick()
                                repeat
                                    task.wait(LOOP_WAIT)
                                    homeReached = stepToward(basePos, BASE_RANGE)
                                until homeReached or not autoStealOn or (tick() - startTime) > 15
                            end)
                        end
                    end
                end
            end
        end
    end
end)

----------------------------------------------------------------
-- UI
----------------------------------------------------------------

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "EggAutoSteal"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = game:GetService("CoreGui")

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 140, 0, 40)
ToggleBtn.Position = UDim2.new(0, 20, 0, 100)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 14
ToggleBtn.Text = "Egg Auto-Steal"
ToggleBtn.Active = true
ToggleBtn.Draggable = true
ToggleBtn.Parent = ScreenGui
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 8)

local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 300, 0, 460)
Panel.Position = UDim2.new(0, 20, 0, 145)
Panel.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
Panel.Visible = false
Panel.Parent = ScreenGui
Instance.new("UICorner", Panel).CornerRadius = UDim.new(0, 10)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 24)
Title.BackgroundTransparency = 1
Title.Text = "Steal An Egg — Auto Steal"
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.Parent = Panel

local RunBtn = Instance.new("TextButton")
RunBtn.Size = UDim2.new(1, -10, 0, 32)
RunBtn.Position = UDim2.new(0, 5, 0, 28)
RunBtn.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
RunBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
RunBtn.Font = Enum.Font.GothamBold
RunBtn.TextSize = 14
RunBtn.Text = "OFF (tap to start)"
RunBtn.Parent = Panel
Instance.new("UICorner", RunBtn).CornerRadius = UDim.new(0, 6)

RunBtn.MouseButton1Click:Connect(function()
    autoStealOn = not autoStealOn
    if autoStealOn then
        RunBtn.Text = "ON (tap to stop)"
        RunBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
        setWalkspeed(currentSpeed)
    else
        RunBtn.Text = "OFF (tap to start)"
        RunBtn.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
        setWalkspeed(DEFAULT_WALKSPEED)
    end
end)

local SpeedLabel = Instance.new("TextLabel")
SpeedLabel.Size = UDim2.new(1, -10, 0, 18)
SpeedLabel.Position = UDim2.new(0, 5, 0, 64)
SpeedLabel.BackgroundTransparency = 1
SpeedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
SpeedLabel.Font = Enum.Font.Gotham
SpeedLabel.TextSize = 12
SpeedLabel.TextXAlignment = Enum.TextXAlignment.Left
SpeedLabel.Text = "Speed: " .. currentSpeed .. " studs/s"
SpeedLabel.Parent = Panel

local SliderBar = Instance.new("Frame")
SliderBar.Size = UDim2.new(1, -10, 0, 14)
SliderBar.Position = UDim2.new(0, 5, 0, 84)
SliderBar.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
SliderBar.Parent = Panel
Instance.new("UICorner", SliderBar).CornerRadius = UDim.new(0, 6)

local SliderFill = Instance.new("Frame")
SliderFill.Size = UDim2.new((currentSpeed - 16) / (MAX_WALKSPEED - 16), 0, 1, 0)
SliderFill.BackgroundColor3 = Color3.fromRGB(90, 160, 255)
SliderFill.Parent = SliderBar
Instance.new("UICorner", SliderFill).CornerRadius = UDim.new(0, 6)

local SliderKnob = Instance.new("TextButton")
SliderKnob.Size = UDim2.new(0, 18, 0, 18)
SliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
SliderKnob.Position = UDim2.new(SliderFill.Size.X.Scale, 0, 0.5, 0)
SliderKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
SliderKnob.Text = ""
SliderKnob.Parent = SliderBar
Instance.new("UICorner", SliderKnob).CornerRadius = UDim.new(1, 0)

local draggingSlider = false
SliderKnob.MouseButton1Down:Connect(function() draggingSlider = true end)
game:GetService("UserInputService").InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = false
    end
end)

game:GetService("UserInputService").InputChanged:Connect(function(input)
    if not draggingSlider then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        local barPos = SliderBar.AbsolutePosition.X
        local barWidth = SliderBar.AbsoluteSize.X
        local mouseX = input.Position.X
        local scale = math.clamp((mouseX - barPos) / barWidth, 0, 1)

        SliderFill.Size = UDim2.new(scale, 0, 1, 0)
        SliderKnob.Position = UDim2.new(scale, 0, 0.5, 0)

        local newSpeed = math.floor(16 + scale * (MAX_WALKSPEED - 16))
        SpeedLabel.Text = "Speed: " .. newSpeed .. " studs/s"
        setWalkspeed(newSpeed)
    end
end)

local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -10, 1, -110)
ScrollFrame.Position = UDim2.new(0, 5, 0, 106)
ScrollFrame.BackgroundTransparency = 1
ScrollFrame.ScrollBarThickness = 6
ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollFrame.Parent = Panel

local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 4)
ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ListLayout.Parent = ScrollFrame

ToggleBtn.MouseButton1Click:Connect(function()
    Panel.Visible = not Panel.Visible
end)

----------------------------------------------------------------
-- RENDER LOOP: rarity toggle checkboxes + live egg list
----------------------------------------------------------------

local renderedRarities = {}

local function makeRarityRow(rarity, layoutOrder)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 24)
    row.BackgroundColor3 = selectedRarities[rarity]
        and Color3.fromRGB(60, 130, 90)
        or Color3.fromRGB(45, 45, 55)
    row.TextColor3 = Color3.fromRGB(255, 255, 255)
    row.Font = Enum.Font.Gotham
    row.TextSize = 12
    row.LayoutOrder = layoutOrder
    row.Parent = ScrollFrame
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local function refreshText()
        local count = 0
        for _, e in pairs(eggLog) do
            if e.rarity == rarity and e.status == "active" then count = count + 1 end
        end
        row.Text = string.format(
            "%s %s  (%d active)",
            selectedRarities[rarity] and "[x]" or "[ ]",
            rarity, count
        )
    end
    refreshText()

    row.MouseButton1Click:Connect(function()
        selectedRarities[rarity] = not selectedRarities[rarity]
        row.BackgroundColor3 = selectedRarities[rarity]
            and Color3.fromRGB(60, 130, 90)
            or Color3.fromRGB(45, 45, 55)
        refreshText()

        -- keep the fast-path index in sync with the toggle
        for id, e in pairs(eggLog) do
            if e.rarity == rarity then
                if selectedRarities[rarity] and e.status == "active" then
                    activeTargets[id] = e
                else
                    activeTargets[id] = nil
                end
            end
        end
    end)

    renderedRarities[rarity] = { row = row, refresh = refreshText }
end

local uiRenderAccum = 0
local UI_RENDER_HZ = 4 -- panel text doesn't need 60fps refresh

RunService.Heartbeat:Connect(function(dt)
    if not Panel.Visible then return end
    uiRenderAccum = uiRenderAccum + dt
    if uiRenderAccum < (1 / UI_RENDER_HZ) then return end
    uiRenderAccum = 0

    local order = {}
    for r, _ in pairs(selectedRarities) do table.insert(order, r) end
    table.sort(order)

    for i, rarity in ipairs(order) do
        if not renderedRarities[rarity] then
            makeRarityRow(rarity, i)
        else
            renderedRarities[rarity].row.LayoutOrder = i
            renderedRarities[rarity].refresh()
        end
    end
end)

print("[EggAutoSteal] loaded. Toggle button top-left. Base position: "
    .. (basePos and tostring(basePos) or "NOT FOUND — set manually if needed"))

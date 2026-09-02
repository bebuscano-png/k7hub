local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 100000

    for _, v in ipairs(Lighting:GetChildren()) do
        if v:IsA("PostEffect") or v:IsA("Sky") then
            v.Enabled = false
        end
    end
end)

local function optimize(obj)
    pcall(function()
        if obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        elseif obj:IsA("MeshPart") then
            obj.TextureID = ""
            obj.RenderFidelity = Enum.RenderFidelity.Performance
        elseif obj:IsA("SpecialMesh") then
            obj.TextureId = ""
        elseif obj:IsA("SurfaceAppearance") then
            obj:Destroy()
        elseif obj:IsA("ParticleEmitter")
            or obj:IsA("Trail")
            or obj:IsA("Beam") then
            obj.Enabled = false
        end
    end)
end

for _, obj in ipairs(Workspace:GetDescendants()) do
    optimize(obj)
end

Workspace.DescendantAdded:Connect(optimize)

local function optimizeCharacter(character)
    for _, obj in ipairs(character:GetDescendants()) do
        pcall(function()
            if obj:IsA("BasePart") then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
            end
        end)
    end
end

if player.Character then
    optimizeCharacter(player.Character)
end

player.CharacterAdded:Connect(optimizeCharacter)

pcall(function()
    local terrain = Workspace:FindFirstChildOfClass("Terrain")

    if terrain then
        terrain.WaterWaveSize = 0
        terrain.WaterWaveSpeed = 0
        terrain.WaterReflectance = 0
        terrain.WaterTransparency = 1
        terrain.Decoration = false
    end
end)

for _, sound in ipairs(Workspace:GetDescendants()) do
    pcall(function()
        if sound:IsA("Sound") and sound.RollOffMaxDistance > 50 then
            sound.RollOffMaxDistance = 50
        end
    end)
end

for _, otherPlayer in ipairs(Players:GetPlayers()) do
    if otherPlayer ~= player and otherPlayer.Character then
        pcall(function()
            local humanoid = otherPlayer.Character:FindFirstChildOfClass("Humanoid")
            if humanoid then
                humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
            end
        end)
    end
end

local function makeBlocky(model)
    for _, v in ipairs(model:GetDescendants()) do
        pcall(function()
            if v:IsA("BasePart") then
                v.Material = Enum.Material.SmoothPlastic
                v.Reflectance = 0
            elseif v:IsA("MeshPart") then
                v.TextureID = ""
                v.RenderFidelity = Enum.RenderFidelity.Performance
            elseif v:IsA("SpecialMesh") then
                v.TextureId = ""
            elseif v:IsA("Decal") or v:IsA("Texture") then
                v.Transparency = 1
            end
        end)
    end
end

for _, obj in ipairs(Workspace:GetDescendants()) do
    if obj:IsA("Model") and obj.Name:lower():find("pet") then
        makeBlocky(obj)
    end
end

Workspace.DescendantAdded:Connect(function(obj)
    if obj:IsA("Model") and obj.Name:lower():find("pet") then
        task.wait()
        makeBlocky(obj)
    end
end)

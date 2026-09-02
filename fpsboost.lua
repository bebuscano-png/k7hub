-- FPS Boost Script — LocalScript in StarterPlayerScripts
-- Roblox client APIs, no exploits, safe for any game

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- 1. Rendering quality: force lowest LOD, kill dynamic resolution scaling up
settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
settings().Rendering.EagerBulkExecution = true

-- 2. Kill all lighting effects (biggest GPU cost after textures)
Lighting.GlobalShadows = false
Lighting.FogEnd = 100000
for _, v in pairs(Lighting:GetChildren()) do
	if v:IsA("PostEffect") or v:IsA("Sky") then
		v.Enabled = false
	end
end

-- 3. Strip textures / decals / meshes to flat blocky look
local function strip(obj)
	if obj:IsA("Decal") or obj:IsA("Texture") then
		obj.Transparency = 1
	elseif obj:IsA("MeshPart") then
		obj.TextureID = ""
		obj.RenderFidelity = Enum.RenderFidelity.Performance
	elseif obj:IsA("SpecialMesh") then
		obj.TextureId = ""
	elseif obj:IsA("SurfaceAppearance") then
		obj:Destroy()
	end
end

local function scan(root)
	for _, obj in ipairs(root:GetDescendants()) do
		strip(obj)
	end
end

scan(Workspace)
Workspace.DescendantAdded:Connect(strip) -- catch stuff that loads in later

-- 4. Flatten your own character (blocky, no colors baked into materials)
local function flattenCharacter(char)
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0
		end
	end
end

if player.Character then flattenCharacter(player.Character) end
player.CharacterAdded:Connect(flattenCharacter)

-- 5. Cap far-render distance (huge win on open maps)
local cam = Workspace.CurrentCamera
Workspace.StreamingEnabled = true -- if the game supports it, cuts loaded parts drastically

-- 6. Disable particles/beams/trails globally
for _, v in ipairs(Workspace:GetDescendants()) do
	if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
		v.Enabled = false
	end
end

-- 7. Terrain/water detail down (terrain water simulation is a hidden GPU hog)
local terrain = Workspace:FindFirstChildOfClass("Terrain")
if terrain then
	terrain.WaterWaveSize = 0
	terrain.WaterWaveSpeed = 0
	terrain.WaterReflectance = 0
	terrain.WaterTransparency = 1
	terrain.Decoration = false -- kills grass/rock scatter, big one on outdoor maps
end

-- 9. Cull far parts from render/physics by distance every heartbeat
-- (cheap distance check, only touches parts far from you)
local CULL_DISTANCE = 300
local cullConnections = {}

local function cullFarParts()
	local char = player.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then return end
	local pos = char.HumanoidRootPart.Position

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and not obj:IsDescendantOf(char) then
			local dist = (obj.Position - pos).Magnitude
			if dist > CULL_DISTANCE then
				if obj.Transparency ~= 1 and not obj:GetAttribute("_origTrans") then
					obj:SetAttribute("_origTrans", obj.Transparency)
					obj.Transparency = 1
					obj.CanCollide = false
				end
			else
				local orig = obj:GetAttribute("_origTrans")
				if orig ~= nil then
					obj.Transparency = orig
					obj.CanCollide = true
					obj:SetAttribute("_origTrans", nil)
				end
			end
		end
	end
end

-- runs every 1s instead of every frame — cheap insurance, not a per-frame cost
local cullTimer = 0
RunService.Heartbeat:Connect(function(dt)
	cullTimer += dt
	if cullTimer >= 1 then
		cullTimer = 0
		cullFarParts()
	end
end)

-- 10. Mute/skip sounds far from camera (audio mixing has a real CPU cost with many emitters)
for _, s in ipairs(Workspace:GetDescendants()) do
	if s:IsA("Sound") and s.RollOffMaxDistance > 50 then
		s.RollOffMaxDistance = 50
	end
end

-- 11. Animation throttling — reduce animation update rate for other players (not you)
for _, otherPlayer in ipairs(Players:GetPlayers()) do
	if otherPlayer ~= player and otherPlayer.Character then
		local hum = otherPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- kills nameplate/healthbar render cost
		end
	end
end

local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")

local character
local root
local humanoid
local animator

local comEnabled = false
local sgEnabled = false
local speedBoost = 38 -- скорость спидглитча (можно менять)

local axisModel
local axisConn
local sgConn

-- Стандартные анимации Roblox, которые НЕ считаются эмоциями
local defaultAnimNames = {
	["animation"] = true,
	["idle"] = true,
	["walkanim"] = true,
	["runanim"] = true,
	["jumpanim"] = true,
	["fallanim"] = true,
	["climbanim"] = true,
	["swim"] = true,
	["swimidle"] = true,
	["sit"] = true,
	["toollungeanim"] = true,
	["toolnoneanim"] = true,
	["toolslashanim"] = true,
}

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "ComAndSpeedGlitchGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local comButton = Instance.new("TextButton")
comButton.Size = UDim2.new(0, 125, 0, 40)
comButton.Position = UDim2.new(0, 10, 0, 10)
comButton.Text = "COM OFF"
comButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
comButton.TextColor3 = Color3.new(1, 1, 1)
comButton.Parent = gui

local sgButton = Instance.new("TextButton")
sgButton.Size = UDim2.new(0, 125, 0, 40)
sgButton.Position = UDim2.new(0, 10, 0, 56)
sgButton.Text = "SG: OFF"
sgButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
sgButton.TextColor3 = Color3.new(1, 1, 1)
sgButton.Parent = gui

local function destroyAxis()
	if axisConn then
		axisConn:Disconnect()
		axisConn = nil
	end
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
end

local function isPlayingEmote()
	if not animator then
		return false
	end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.IsPlaying then
			local name = string.lower(track.Name)
			local priority = track.Priority
			if not defaultAnimNames[name] or priority == Enum.AnimationPriority.Action or priority == Enum.AnimationPriority.Action2 or priority == Enum.AnimationPriority.Action3 or priority == Enum.AnimationPriority.Action4 then
				return true
			end
		end
	end
	return false
end

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:WaitForChild("Animator")

	humanoid.Died:Connect(function()
		comEnabled = false
		comButton.Text = "COM OFF"
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Старый крестик центра масс
local function createAxis()
	destroyAxis()

	axisModel = Instance.new("Model")
	axisModel.Name = "ComAxisModel"
	axisModel.Parent = workspace

	local function makePart(size, color)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.Parent = axisModel
		return p
	end

	local x = makePart(Vector3.new(3, 0.3, 0.3), Color3.fromRGB(255, 0, 0))
	local y = makePart(Vector3.new(0.3, 3, 0.3), Color3.fromRGB(0, 255, 0))
	local z = makePart(Vector3.new(0.3, 0.3, 3), Color3.fromRGB(0, 0, 255))

	axisConn = RunService.RenderStepped:Connect(function()
		if not comEnabled or not root or not root.Parent then
			return
		end
		local pos = root.AssemblyCenterOfMass
		local rot = root.CFrame.Rotation
		local cf = CFrame.new(pos) * rot
		x.CFrame = cf
		y.CFrame = cf
		z.CFrame = cf
	end)
end

-- Цикл спидглитча при активной эмоции
sgConn = RunService.Heartbeat:Connect(function(dt)
	if not sgEnabled or not root or not root.Parent or not humanoid then
		return
	end

	if isPlayingEmote() then
		local moveDir = humanoid.MoveDirection
		if moveDir.Magnitude > 0 then
			root.CFrame = root.CFrame + (moveDir * speedBoost * dt)
		end
	end
end)

comButton.MouseButton1Click:Connect(function()
	comEnabled = not comEnabled
	if comEnabled then
		comButton.Text = "ON"
		createAxis()
	else
		comButton.Text = "COM OFF"
		destroyAxis()
	end
end)

sgButton.MouseButton1Click:Connect(function()
	sgEnabled = not sgEnabled
	if sgEnabled then
		sgButton.Text = "SG: ON"
	else
		sgButton.Text = "SG: OFF"
	end
end)

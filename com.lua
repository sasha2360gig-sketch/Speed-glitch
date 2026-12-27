local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")

local character
local root
local humanoid
local animator

local comEnabled = false
local macroEnabled = false
local desyncActive = false
local anchorCFrame = nil

local macroSpeed = 55 -- сила разгона макросом в прыжке

local axisModel
local axisConn
local macroConn
local toolConn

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
gui.Name = "ComMacroSgGui"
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
sgButton.Text = "MACRO SG: OFF"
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
			if not defaultAnimNames[name]
				or priority == Enum.AnimationPriority.Action
				or priority == Enum.AnimationPriority.Action2
				or priority == Enum.AnimationPriority.Action3
				or priority == Enum.AnimationPriority.Action4 then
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
	desyncActive = false
	anchorCFrame = nil

	if toolConn then
		toolConn:Disconnect()
		toolConn = nil
	end

	-- Отслеживаем момент, когда во время эмоции достаётся предмет (как табличка GG на скрине)
	toolConn = char.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and root and root.Parent then
			if isPlayingEmote() then
				desyncActive = true
				anchorCFrame = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
			end
		end
	end)

	-- Сброс фиксации, если убрали предмет
	char.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			desyncActive = false
			anchorCFrame = nil
		end
	end)

	humanoid.Died:Connect(function()
		comEnabled = false
		desyncActive = false
		anchorCFrame = nil
		comButton.Text = "COM OFF"
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

-- Оригинальный крестик центра масс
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

		-- Если эмоция закончилась — возвращаем крест к персонажу
		if desyncActive and not isPlayingEmote() then
			desyncActive = false
			anchorCFrame = nil
		end

		local cf
		if desyncActive and anchorCFrame then
			cf = anchorCFrame
		else
			local pos = root.AssemblyCenterOfMass
			local rot = root.CFrame.Rotation
			cf = CFrame.new(pos) * rot
		end

		x.CFrame = cf
		y.CFrame = cf
		z.CFrame = cf
	end)
end

-- Встроенный макрос разгона, когда поймал тайминг (эмоция + предмет) и прыгаешь
macroConn = RunService.Heartbeat:Connect(function(dt)
	if not macroEnabled or not root or not root.Parent or not humanoid then
		return
	end

	if desyncActive and isPlayingEmote() then
		local state = humanoid:GetState()
		local inAir = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		local moveDir = humanoid.MoveDirection

		if inAir and moveDir.Magnitude > 0 then
			local vel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(
				moveDir.X * macroSpeed,
				vel.Y,
				moveDir.Z * macroSpeed
			)
			root.CFrame = root.CFrame + (moveDir * (macroSpeed * 0.35) * dt)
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
	macroEnabled = not macroEnabled
	sgButton.Text = macroEnabled and "MACRO SG: ON" or "MACRO SG: OFF"
end)

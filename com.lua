local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character, root, humanoid, animator
local rootJoint, defaultRootC0
local comEnabled = true
local glitchFixEnabled = true

-- Настройки скорости и разблокировки от макроса
local BASE_GLITCH_SPEED = 24
local NORMAL_ACCEL = 0.85
local NORMAL_CAP = 76
local UNLOCKED_MAX_SPEED = 150
local MACRO_ACCEL = 2.4
local MACRO_DECAY = 0.95
local CROSS_FORWARD_OFFSET = 6
local EMOTE_HALF_POINT = 0.45

local axisModel, renderConn
local originalFriction = {}
local standardAnimIds = {}
local isDesynced = false
local currentSpeed = BASE_GLITCH_SPEED
local lastCamLook = Vector3.new(0, 0, -1)
local macroInputPulse = 0
local wasSliding = false

-- Интерфейс (через PlayerGui, как в вашем рабочем варианте)
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_V3_SpeedUnlocker"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local comButton = Instance.new("TextButton")
comButton.Size = UDim2.new(0, 210, 0, 36)
comButton.Position = UDim2.new(0, 10, 0, 10)
comButton.Text = "COM: ON"
comButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
comButton.TextColor3 = Color3.new(1, 1, 1)
comButton.Font = Enum.Font.SourceSansBold
comButton.TextSize = 15
comButton.Draggable = true
comButton.Active = true
comButton.Parent = gui

local glitchButton = Instance.new("TextButton")
glitchButton.Size = UDim2.new(0, 210, 0, 36)
glitchButton.Position = UDim2.new(0, 10, 0, 52)
glitchButton.Text = "SG [Z]: ON | SPD: 24"
glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
glitchButton.TextColor3 = Color3.new(1, 1, 1)
glitchButton.Font = Enum.Font.SourceSansBold
glitchButton.TextSize = 15
glitchButton.Draggable = true
glitchButton.Active = true
glitchButton.Parent = gui

local function cleanupAxis()
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
end

local function findRootJoint(char)
	local lowerTorso = char:FindFirstChild("LowerTorso")
	if lowerTorso and lowerTorso:FindFirstChild("Root") then
		return lowerTorso.Root
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:FindFirstChild("RootJoint") then
		return hrp.RootJoint
	end
	return nil
end

local function cacheStandardAnimations(char)
	table.clear(standardAnimIds)
	local animateScript = char:FindFirstChild("Animate")
	if not animateScript then return end

	for _, child in ipairs(animateScript:GetDescendants()) do
		if child:IsA("Animation") and child.AnimationId ~= "" then
			standardAnimIds[child.AnimationId] = true
		end
	end
end

local function getActiveBoughtEmoteTrack()
	if not animator then return nil end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.IsPlaying and track.Animation then
			local animId = track.Animation.AnimationId
			local animName = track.Name:lower()
			if animId ~= "" and not standardAnimIds[animId] then
				if not animName:find("tool") and not animName:find("knife") and not animName:find("gun") then
					return track
				end
			end
		end
	end
	return nil
end

local function hasEquippedTool()
	if not character then return false end
	for _, item in ipairs(character:GetChildren()) do
		if item:IsA("Tool") then
			return true
		end
	end
	return false
end

local function freezeWalkAnimations(freeze)
	if not animator then return end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local name = track.Name:lower()
		if name:find("walk") or name:find("run") then
			track:AdjustSpeed(freeze and 0 or 1)
		end
	end
end

local function setUnnaturalPhysics(state)
	if not character or not humanoid then return end
	humanoid.AutoRotate = true
	freezeWalkAnimations(state)

	if not state and rootJoint and defaultRootC0 then
		rootJoint.C0 = defaultRootC0
	end

	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			if state then
				if not originalFriction[part] then
					originalFriction[part] = part.CustomPhysicalProperties
				end
				part.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0, 0.3, 100, 100)
			else
				part.CustomPhysicalProperties = originalFriction[part]
			end
		end
	end
	if not state then
		table.clear(originalFriction)
	end
end

local function createAxis()
	cleanupAxis()
	axisModel = Instance.new("Model")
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

	renderConn = RunService.RenderStepped:Connect(function()
		if comEnabled and root and root.Parent then
			local pos = root.AssemblyCenterOfMass
			local rot = root.CFrame - root.Position
			local cf = CFrame.new(pos) * rot
			if isDesynced then
				cf = cf * CFrame.new(0, 0, -CROSS_FORWARD_OFFSET)
			end
			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:WaitForChild("Animator")
	table.clear(originalFriction)
	isDesynced = false
	currentSpeed = BASE_GLITCH_SPEED

	task.wait(0.2)
	rootJoint = findRootJoint(char)
	if rootJoint then
		defaultRootC0 = rootJoint.C0
	end
	cacheStandardAnimations(char)

	local cam = workspace.CurrentCamera
	if cam then
		lastCamLook = cam.CFrame.LookVector
	end

	if comEnabled then
		createAxis()
	end

	humanoid.Died:Connect(function()
		isDesynced = false
		currentSpeed = BASE_GLITCH_SPEED
		cleanupAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

local function toggleGlitch()
	glitchFixEnabled = not glitchFixEnabled
	if glitchFixEnabled then
		glitchButton.Text = "SG [Z]: ON | SPD: " .. math.floor(currentSpeed)
		glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
	else
		glitchButton.Text = "SG [Z]: OFF"
		glitchButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		setUnnaturalPhysics(false)
		isDesynced = false
		currentSpeed = BASE_GLITCH_SPEED
	end
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Z then
		toggleGlitch()
		return
	end

	if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D
		or input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
		or input.KeyCode == Enum.KeyCode.LeftControl
		or input.KeyCode == Enum.KeyCode.I or input.KeyCode == Enum.KeyCode.O
		or input.UserInputType == Enum.UserInputType.MouseButton4
		or input.UserInputType == Enum.UserInputType.MouseButton5 then
		macroInputPulse = math.min(macroInputPulse + 1.5, 6)
	end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		macroInputPulse = math.min(macroInputPulse + 2, 6)
	end
end)

RunService.Heartbeat:Connect(function()
	if not (root and root.Parent and humanoid and humanoid.Health > 0) then return end

	local emoteTrack = glitchFixEnabled and getActiveBoughtEmoteTrack() or nil
	local equipped = hasEquippedTool()

	if emoteTrack and equipped then
		local len = emoteTrack.Length
		local progress = (len > 0) and (emoteTrack.TimePosition / len) or 0.5
		if progress >= EMOTE_HALF_POINT then
			isDesynced = true
		end
	elseif not equipped then
		isDesynced = false
	end

	local cam = workspace.CurrentCamera
	local currentLook = cam and cam.CFrame.LookVector or root.CFrame.LookVector
	local dot = math.clamp(lastCamLook:Dot(currentLook), -1, 1)
	local angleDelta = math.acos(dot)
	lastCamLook = currentLook

	local macroDetected = (angleDelta > 0.08) or (macroInputPulse > 0)

	if glitchFixEnabled and (emoteTrack or isDesynced) then
		if not wasSliding then
			setUnnaturalPhysics(true)
			wasSliding = true
		end

		freezeWalkAnimations(true)

		if macroDetected then
			currentSpeed = math.min(currentSpeed + MACRO_ACCEL, UNLOCKED_MAX_SPEED)
			macroInputPulse = math.max(macroInputPulse - 0.6, 0)
		else
			if currentSpeed < NORMAL_CAP then
				currentSpeed = math.min(currentSpeed + NORMAL_ACCEL, NORMAL_CAP)
			elseif currentSpeed > NORMAL_CAP then
				currentSpeed = math.max(NORMAL_CAP, currentSpeed * MACRO_DECAY)
			end
		end

		if rootJoint and defaultRootC0 then
			local ratio = math.clamp((currentSpeed - BASE_GLITCH_SPEED) / (UNLOCKED_MAX_SPEED - BASE_GLITCH_SPEED), 0, 1)
			local tiltAngle = math.rad(28 * ratio)
			local wobble = math.sin(tick() * 32) * math.rad(5 * ratio)
			rootJoint.C0 = defaultRootC0 * CFrame.Angles(tiltAngle, wobble, -wobble)
		end

		local moveDir = humanoid.MoveDirection
		local currentVel = root.AssemblyLinearVelocity

		if moveDir.Magnitude > 0 then
			local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(flatDir.X * currentSpeed, currentVel.Y, flatDir.Z * currentSpeed)
		elseif currentSpeed > BASE_GLITCH_SPEED + 2 then
			local flatLook = Vector3.new(currentLook.X, 0, currentLook.Z).Unit
			root.AssemblyLinearVelocity = Vector3.new(flatLook.X * currentSpeed, currentVel.Y, flatLook.Z * currentSpeed)
		end

		if currentSpeed > NORMAL_CAP + 1 then
			glitchButton.Text = "SG [Z]: UNLOCKED | " .. math.floor(currentSpeed)
			glitchButton.BackgroundColor3 = Color3.fromRGB(160, 50, 30)
		else
			glitchButton.Text = "SG [Z]: ON | SPD: " .. math.floor(currentSpeed)
			glitchButton.BackgroundColor3 = Color3.fromRGB(30, 110, 50)
		end
	else
		if wasSliding then

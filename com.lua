local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local character
local root
local humanoid
local visEnabled = false
local sgEnabled = false
local isEmoting = false

local speedMultiplier = 42 -- скорость спидглитча в воздухе
local positionHistory = {}

local axisModel
local mainConn
local animConn

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "V3SpeedGlitchGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function makeButton(text, posY)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 125, 0, 38)
	btn.Position = UDim2.new(0, 10, 0, posY)
	btn.Text = text
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	return btn
end

local visButton = makeButton("POS: OFF", 10)
local sgButton = makeButton("SG EMOTE: OFF", 54)

local function destroyAxis()
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
	end
end

local function createAxis()
	destroyAxis()
	axisModel = Instance.new("Model")
	axisModel.Name = "ServerPosAxis"
	axisModel.Parent = workspace

	local function makePart(size, color)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Parent = axisModel
		return p
	end

	-- Красная, зелёная и синяя оси, как на скриншоте
	makePart(Vector3.new(3.2, 0.25, 0.25), Color3.fromRGB(255, 40, 40)).Name = "AxisX"
	makePart(Vector3.new(0.25, 3.2, 0.25), Color3.fromRGB(40, 255, 40)).Name = "AxisY"
	makePart(Vector3.new(0.25, 0.25, 3.2), Color3.fromRGB(40, 100, 255)).Name = "AxisZ"
end

local function getPingSeconds()
	local ok, pingMs = pcall(function()
		return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(pingMs) == "number" then
		return math.clamp(pingMs / 1000, 0.03, 0.6)
	end
	return 0.1
end

local function isEmoteTrack(track)
	local p = track.Priority
	return p == Enum.AnimationPriority.Action
		or p == Enum.AnimationPriority.Action2
		or p == Enum.AnimationPriority.Action3
		or p == Enum.AnimationPriority.Action4
end

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	isEmoting = false
	table.clear(positionHistory)

	if animConn then
		animConn:Disconnect()
		animConn = nil
	end

	local animator = humanoid:WaitForChild("Animator")
	animConn = animator.AnimationPlayed:Connect(function(track)
		if isEmoteTrack(track) then
			isEmoting = true
			track.Stopped:Once(function()
				isEmoting = false
			end)
		end
	end)

	humanoid.Died:Connect(function()
		visEnabled = false
		isEmoting = false
		visButton.Text = "POS: OFF"
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

mainConn = RunService.RenderStepped:Connect(function(dt)
	if not root or not root.Parent or not humanoid then
		return
	end

	local now = os.clock()

	-- 1. Логика визуализатора серверной позиции (крестовина на земле)
	if visEnabled and axisModel then
		local groundPos = root.Position - Vector3.new(0, 2.7, 0)
		local currentCF = CFrame.new(groundPos) * root.CFrame.Rotation
		table.insert(positionHistory, { time = now, cf = currentCF })

		local pingDelay = getPingSeconds()
		local targetCF = currentCF

		while #positionHistory > 1 and (now - positionHistory[1].time) > pingDelay do
			targetCF = positionHistory[1].cf
			table.remove(positionHistory, 1)
		end

		for _, part in ipairs(axisModel:GetChildren()) do
			if part:IsA("BasePart") then
				part.CFrame = targetCF
			end
		end
	end

	-- 2. Логика Speed Glitch при эмоции + прыжке (в воздухе)
	if sgEnabled and isEmoting then
		local state = humanoid:GetState()
		local inAir = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		local moveDir = humanoid.MoveDirection

		if inAir and moveDir.Magnitude > 0 then
			local currentVel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(
				moveDir.X * speedMultiplier,
				currentVel.Y,
				moveDir.Z * speedMultiplier
			)
		end
	end
end)

visButton.MouseButton1Click:Connect(function()
	visEnabled = not visEnabled
	if visEnabled then
		visButton.Text = "POS: ON"
		table.clear(positionHistory)
		createAxis()
	else
		visButton.Text = "POS: OFF"
		destroyAxis()
	end
end)

sgButton.MouseButton1Click:Connect(function()
	sgEnabled = not sgEnabled
	sgButton.Text = sgEnabled and "SG EMOTE: ON" or "SG EMOTE: OFF"
end)

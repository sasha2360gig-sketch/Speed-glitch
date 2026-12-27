local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

--==================== НАСТРОЙКИ ====================
local AXIS_LEN     = 3      -- длина оси
local AXIS_THICK   = 0.15   -- толщина оси

local DESYNC_ENABLED = true
local DESYNC_SPEED   = 55   -- скорость скольжения (studs/s)

-- имена анимаций-эмоций
local EMOTE_NAMES = {
	Moonwalk = true,
	Shuffle  = true,
	Floss    = true,
}

-- ID эмоций (частичное совпадение с AnimationId)
local EMOTE_IDS = {
	-- "13680125813",
}

-- true = любая анимация приоритета Action тоже считается эмоцией
local ANY_ACTION = true

--==================== СОСТОЯНИЕ ====================
local character, root, humanoid, animator
local diedConn, animConn

local enabled = false
local axisModel
local axisParts = {}

local desyncing = false
local emoteTrack
local desyncDir = Vector3.new(0, 0, -1)

--==================== GUI ====================
local gui = Instance.new("ScreenGui")
gui.Name = "ComAxisGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Name = "Toggle"
button.Size = UDim2.fromOffset(120, 40)
button.Position = UDim2.fromOffset(10, 10)
button.Text = "COM OFF"
button.TextColor3 = Color3.new(1, 1, 1)
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.Parent = gui

--==================== ОСИ ====================
local function destroyAxis()
	if axisModel then
		axisModel:Destroy()
		axisModel = nil
		axisParts = {}
	end
end

local function createAxis()
	destroyAxis()

	local model = Instance.new("Model")
	model.Name = "ComAxis"
	axisModel = model

	local function makePart(size, color)
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		table.insert(axisParts, p)
		return p
	end

	makePart(Vector3.new(AXIS_LEN, AXIS_THICK, AXIS_THICK), Color3.fromRGB(255, 0, 0))
	makePart(Vector3.new(AXIS_THICK, AXIS_LEN, AXIS_THICK), Color3.fromRGB(0, 255, 0))
	makePart(Vector3.new(AXIS_THICK, AXIS_THICK, AXIS_LEN), Color3.fromRGB(0, 0, 255))

	model.Parent = workspace
end

local function updateAxis()
	if not root or not root.Parent then return end

	local cf = CFrame.new(root.AssemblyCenterOfMass) * root.CFrame.Rotation
	for _, part in ipairs(axisParts) do
		part.CFrame = cf
	end
end

--==================== ДЕСИНК ====================
local stopDesync

local function isEmote(track)
	local anim = track and track.Animation
	if not anim then return false end

	if EMOTE_NAMES[anim.Name] then return true end

	local id = anim.AnimationId or ""
	for _, v in ipairs(EMOTE_IDS) do
		if string.find(id, tostring(v), 1, true) then return true end
	end

	if ANY_ACTION and track.Priority == Enum.AnimationPriority.Action then
		return true
	end

	return false
end

local function startDesync(track)
	if desyncing or not root or not humanoid then return end

	desyncing = true
	emoteTrack = track

	local v = root.AssemblyLinearVelocity
	local dir = Vector3.new(v.X, 0, v.Z)

	if dir.Magnitude < 1 then
		local look = root.CFrame.LookVector
		dir = Vector3.new(look.X, 0, look.Z)
	end
	if dir.Magnitude < 0.001 then
		dir = Vector3.new(0, 0, -1)
	end

	desyncDir = dir.Unit
	humanoid.PlatformStand = true

	track.Stopped:Connect(function()
		if emoteTrack == track then stopDesync() end
	end)
end

stopDesync = function()
	if not desyncing then return end

	desyncing = false
	emoteTrack = nil

	if humanoid and humanoid.Parent then
		humanoid.PlatformStand = false
	end
	if root and root.Parent then
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end
end

--==================== ПРИВЯЗКА К ПЕРСОНАЖУ ====================
local function bindCharacter(char)
	if diedConn then diedConn:Disconnect() diedConn = nil end
	if animConn then animConn:Disconnect() animConn = nil end

	stopDesync()

	character = char
	root = char:WaitForChild("HumanoidRootPart")
	humanoid = char:WaitForChild("Humanoid")
	animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then animator = humanoid:WaitForChild("Animator") end

	diedConn = humanoid.Died:Connect(function()
		stopDesync()
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
	end)

	animConn = animator.AnimationPlayed:Connect(function(track)
		if not DESYNC_ENABLED or desyncing then return end
		if isEmote(track) then
			startDesync(track)
		end
	end)
end

LocalPlayer.CharacterAdded:Connect(bindCharacter)
if LocalPlayer.Character then
	task.spawn(bindCharacter, LocalPlayer.Character)
end

--==================== ОДИН ОБЩИЙ ЦИКЛ ====================
RunService.RenderStepped:Connect(function(dt)
	if enabled and root and root.Parent then
		updateAxis()
	end

	if desyncing and root and root.Parent then
		root.CFrame = root.CFrame + desyncDir * DESYNC_SPEED * dt
		root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end
end)

--==================== КНОПКА ====================
button.MouseButton1Click:Connect(function()
	if not enabled then
		if not root or not root.Parent then
			return -- персонажа ещё нет
		end
		enabled = true
		button.Text = "ON"
		if not axisModel then createAxis() end
	else
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
	end
end)

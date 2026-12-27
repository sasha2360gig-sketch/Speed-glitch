local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local root = character:WaitForChild("HumanoidRootPart")
local camera = workspace.CurrentCamera

local boost = 10
local sensitivity = 0.05 -- чем меньше значение, тем плавнее ускорение
local minSwipe = 0.5 -- минимальный сдвиг пальца для срабатывания
local lastTouchPos = nil

local function addVelocity(dir)
	dir = Vector3.new(dir.X, 0, dir.Z)
	root.AssemblyLinearVelocity = root.AssemblyLinearVelocity + dir * boost
end

UserInputService.TouchMoved:Connect(function(input, gp)
	if gp then return end
	if not lastTouchPos then
		lastTouchPos = input.Position
		return
	end

	local deltaX = input.Position.X - lastTouchPos.X
	lastTouchPos = input.Position

	-- Игнорирование мелкого дрожания пальца
	if math.abs(deltaX) < minSwipe then return end

	-- Проверка, что персонаж находится в движении
	local moveDir = humanoid.MoveDirection
	if moveDir.Magnitude < 0.1 then return end

	-- Направление ускорения по горизонтали относительно камеры
	local dir = -camera.CFrame.RightVector * deltaX * sensitivity
	addVelocity(dir)
end)

UserInputService.TouchEnded:Connect(function()
	lastTouchPos = nil
end)

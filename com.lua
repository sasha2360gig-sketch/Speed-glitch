local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")

local character
local root
local enabled = false
local axisModel
local axisConn

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "ComAxisGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.new(0, 120, 0, 40)
button.Position = UDim2.new(0, 10, 0, 10)
button.Text = "COM OFF"
button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
button.TextColor3 = Color3.new(1, 1, 1)
button.Parent = gui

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

local function updateCharacter(char)
	character = char
	root = char:WaitForChild("HumanoidRootPart")
	local humanoid = char:WaitForChild("Humanoid")

	humanoid.Died:Connect(function()
		enabled = false
		button.Text = "COM OFF"
		destroyAxis()
	end)
end

player.CharacterAdded:Connect(updateCharacter)
if player.Character then
	updateCharacter(player.Character)
end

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
		if not enabled or not root or not root.Parent then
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

button.MouseButton1Click:Connect(function()
	enabled = not enabled
	if enabled then
		button.Text = "ON"
		createAxis()
	else
		button.Text = "COM OFF"
		destroyAxis()
	end
end)

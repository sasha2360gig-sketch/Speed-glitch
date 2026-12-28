local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")
local lp = Players.LocalPlayer

local hrp, hum, animCtrl
local showCross = false
local axisModel, renderLoop
local anchorWeight, weldLink
local desyncConnection
local lastToggle = 0
local macroWindow = 0.35
local stack = 0
local stackDecay = 0.5

local skipAnims = {
	animation = true, idle = true, walkanim = true, runanim = true,
	jumpanim = true, fallanim = true, climbanim = true, swim = true,
	swimidle = true, sit = true
}

-- GUI
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local btnCom = Instance.new("TextButton")
btnCom.Size = UDim2.new(0, 120, 0, 40)
btnCom.Position = UDim2.new(0, 10, 0, 10)
btnCom.Text = "COM OFF"
btnCom.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
btnCom.TextColor3 = Color3.new(1, 1, 1)
btnCom.Parent = gui

local function clearWeight()
	if weldLink then weldLink:Destroy() weldLink = nil end
	if anchorWeight then anchorWeight:Destroy() anchorWeight = nil end
end

local function clearCross()
	if renderLoop then renderLoop:Disconnect() renderLoop = nil end
	if axisModel then axisModel:Destroy() axisModel = nil end
end

local function hasTool()
	if not hrp or not hrp.Parent then return false end
	for _, obj in ipairs(hrp.Parent:GetChildren()) do
		if obj:IsA("Tool") then return true end
	end
	return false
end

local function checkEmote()
	if not animCtrl then return false end
	for _, tr in ipairs(animCtrl:GetPlayingAnimationTracks()) do
		if tr.IsPlaying then
			local n = tr.Name:lower()
			if n:find("moon") or not skipAnims[n] or tr.Priority.Value >= Enum.AnimationPriority.Action.Value then
				return true
			end
		end
	end
	return false
end

local function shiftCenterOfMass(worldPos)
	clearWeight()
	if not hrp or not hrp.Parent then return end

	local w = Instance.new("Part")
	w.Name = "ComAnchorPart"
	w.Size = Vector3.new(1, 1, 1)
	w.CFrame = CFrame.new(worldPos)
	w.Transparency = 1
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.Massless = false
	w.CustomPhysicalProperties = PhysicalProperties.new(100, 0, 0, 0, 0)
	w.Parent = hrp.Parent

	local link = Instance.new("WeldConstraint")
	link.Part0 = hrp
	link.Part1 = w
	link.Parent = w

	anchorWeight = w
	weldLink = link
end

local function registerToggle()
	local now = tick()
	if now - lastToggle <= macroWindow then
		stack = math.min(stack + 1, 10)
	end
	lastToggle = now
	if checkEmote() then
		shiftCenterOfMass(hrp.Position)
	end
end

local function startDesync()
	if desyncConnection then return end
	desyncConnection = RunSvc.Heartbeat:Connect(function(dt)
		if not hrp or not hum then return end
		stack = math.max(0, stack - stackDecay * dt)

		local inGlitch = checkEmote() and hasTool()
		if not inGlitch then
			clearWeight()
			hum.WalkSpeed = 16
			return
		end

		local targetSpeed = 60 + stack * 25
		hum.WalkSpeed = math.clamp(targetSpeed, 16, 400)
		if hrp.AssemblyLinearVelocity.Magnitude > 0 then
			hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity * (1 + 0.1 + stack * 0.05)
		end
	end)
end

local function stopDesync()
	if desyncConnection then
		desyncConnection:Disconnect()
		desyncConnection = nil
	end
	clearWeight()
	stack = 0
	if hum then hum.WalkSpeed = 16 end
end

local function createAxis()
	clearCross()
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

	renderLoop = RunSvc.RenderStepped:Connect(function()
		if showCross and hrp and hrp.Parent then
			local pos = hrp.AssemblyCenterOfMass
			local rot = hrp.CFrame - hrp.Position
			local cf = CFrame.new(pos) * rot
			x.CFrame = cf
			y.CFrame = cf
			z.CFrame = cf
		end
	end)
end

btnCom.MouseButton1Click:Connect(function()
	showCross = not showCross
	if showCross then
		btnCom.Text = "ON"
		if not axisModel then createAxis() end
	else
		btnCom.Text = "COM OFF"
		clearCross()
	end
end)

local function onSpawn(char)
	hrp = char:WaitForChild("HumanoidRootPart")
	hum = char:WaitForChild("Humanoid")
	animCtrl = hum:WaitForChild("Animator")
	clearWeight()
	stack = 0
	lastToggle = 0

	char.ChildAdded:Connect(function(obj)
		if obj:IsA("Tool") then registerToggle() end
	end)

	char.ChildRemoved:Connect(function(obj)
		if obj:IsA("Tool") then registerToggle() end
	end)

	hum.Died:Connect(function()
		stopDesync()
		if axisModel then
			clearCross()
			btnCom.Text = "COM OFF"
			showCross = false
		end
	end)
end

lp.CharacterAdded:Connect(onSpawn)
if lp.Character then onSpawn(lp.Character) end

startDesync()

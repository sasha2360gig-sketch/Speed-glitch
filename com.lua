local Players = game:GetService("Players")
local RunSvc = game:GetService("RunService")
local lp = Players.LocalPlayer

local hrp, hum, animCtrl
local anchorWeight, weldLink
local desyncConnection
local lastEquipTime = 0
local equipped = false
local timingWindow = 0.5 -- окно тайминга в секундах

local skipAnims = {
	animation = true, idle = true, walkanim = true, runanim = true,
	jumpanim = true, fallanim = true, climbanim = true, swim = true,
	swimidle = true, sit = true
}

local function clearWeight()
	if weldLink then weldLink:Destroy() weldLink = nil end
	if anchorWeight then anchorWeight:Destroy() anchorWeight = nil end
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

local function startDesync()
	if desyncConnection then return end
	desyncConnection = RunSvc.Heartbeat:Connect(function()
		if not hrp or not hum then return end
		if not (checkEmote() and hasTool()) then
			clearWeight()
			hum.WalkSpeed = 16
			return
		end
		hum.WalkSpeed = 200
		if hrp.AssemblyLinearVelocity.Magnitude > 0 then
			hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity * 1.2
		end
	end)
end

local function stopDesync()
	if desyncConnection then
		desyncConnection:Disconnect()
		desyncConnection = nil
	end
	clearWeight()
	if hum then hum.WalkSpeed = 16 end
end

local function onSpawn(char)
	hrp = char:WaitForChild("HumanoidRootPart")
	hum = char:WaitForChild("Humanoid")
	animCtrl = hum:WaitForChild("Animator")
	clearWeight()
	equipped = false
	lastEquipTime = 0

	char.ChildAdded:Connect(function(obj)
		if obj:IsA("Tool") then
			local now = tick()
			if now - lastEquipTime <= timingWindow and checkEmote() then
				shiftCenterOfMass(hrp.Position)
			end
			lastEquipTime = now
			equipped = true
		end
	end)

	char.ChildRemoved:Connect(function(obj)
		if obj:IsA("Tool") then
			local now = tick()
			if now - lastEquipTime <= timingWindow and checkEmote() then
				shiftCenterOfMass(hrp.Position)
			end
			lastEquipTime = now
			equipped = false
		end
	end)

	hum.Died:Connect(function()
		stopDesync()
	end)
end

lp.CharacterAdded:Connect(onSpawn)
if lp.Character then onSpawn(lp.Character) end

startDesync()

-- Sterownik chwytu miecza dla custom riga Mixamo (kości Bone).
-- Kość nie jest BasePart, więc zamiast WeldConstraint/Motor6D
-- ustawiamy CFrame Handle co klatkę = CFrame kości dłoni * offset chwytu.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- ================== USTAWIENIA ==================
local BONE_NAME = "mixamorig:RightHand"
-- Odległość środka miecza od dłoni wzdłuż ostrza.
-- Miecz ma ~3.8 studa długości, więc 1.5 stawia rękojeść (dół mesha) w dłoni.

local BLADE_LENGTH_OFFSET = 1.5
-- Kąt pochylenia ostrza do góry (0 = poziomo do przodu).
local BLADE_PITCH_DEG = 60
-- ================================================

local character = nil
local conn = nil
local currentBone = nil
local currentTool = nil
local currentHandle = nil
local gripOffset = nil

local function findBone(root)
	local b = root:FindFirstChild(BONE_NAME, true)
	if b and b:IsA("Bone") then
		return b
	end
	return nil
end

local function prepare(handle)
	handle.Anchored = true
	handle.CanCollide = false
	handle.Massless = true
	local grip = handle:FindFirstChild("RightGrip")
	if grip then
		grip:Destroy()
	end
end

local function getFacing()
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = (hum and hum.RootPart) or (character and character:FindFirstChild("HumanoidRootPart"))
	if root then
		local lv = root.CFrame.LookVector
		local flat = Vector3.new(lv.X, 0, lv.Z)
		if flat.Magnitude > 1e-3 then
			return flat.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

-- Offset chwytu liczony z aktualnej pozy: ostrze skierowane do przodu
-- (lekko w górę), rękojeść w kości dłoni, płasko ustawione poziomo.
local function computeGrip(bone)
	local boneCF = bone.TransformedWorldCFrame
	local up = Vector3.new(0, 1, 0)
	local facing = getFacing()
	local pitch = math.rad(BLADE_PITCH_DEG)

	local bladeDir = (facing * math.cos(pitch) + up * math.sin(pitch)).Unit
	local flatNormal = (up - bladeDir * up:Dot(bladeDir)).Unit
	local center = boneCF.Position + bladeDir * BLADE_LENGTH_OFFSET
	local desired = CFrame.fromMatrix(center, flatNormal, bladeDir)
	return boneCF:Inverse() * desired
end

local function stop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	currentBone = nil
	currentTool = nil
	currentHandle = nil
	gripOffset = nil
end

local function update()
	if not currentTool or not currentTool.Parent or currentTool.Parent ~= character then
		return false
	end
	if not currentBone or not currentBone.Parent then
		return false
	end
	if not currentHandle or not currentHandle.Parent or not gripOffset then
		return false
	end
	prepare(currentHandle)
	currentHandle.CFrame = currentBone.TransformedWorldCFrame * gripOffset
	return true
end

local function start(tool)
	stop()
	currentTool = tool
	currentHandle = tool:FindFirstChild("Handle")
	if not currentHandle then
		warn("[SwordGrip] Tool bez Handle: " .. tool:GetFullName())
		return
	end
	prepare(currentHandle)

	currentBone = findBone(character)
	if not currentBone then
		for _ = 1, 40 do
			task.wait(0.05)
			if not character then break end
			currentBone = findBone(character)
			if currentBone then break end
		end
	end

	if not currentBone then
		warn("[SwordGrip] Nie znaleziono kości '" .. BONE_NAME .. "'")
		return
	end

	gripOffset = computeGrip(currentBone)
	update()

	conn = RunService.RenderStepped:Connect(function()
		if not update() then
			stop()
		end
	end)
end

local function isGripTool(tool)
	if not tool:IsA("Tool") then return false end
	if tool:GetAttribute("GripBone") ~= nil then return true end
	return tool.Name == "Miecz"
end

local function onChildAdded(child)
	if isGripTool(child) then
		start(child)
	end
end

local function onChildRemoved(child)
	if child == currentTool then
		stop()
	end
end

local function bind(char)
	if character then
		stop()
	end
	character = char
	char.ChildAdded:Connect(onChildAdded)
	char.ChildRemoved:Connect(onChildRemoved)
	for _, c in ipairs(char:GetChildren()) do
		if isGripTool(c) then
			start(c)
		end
	end
end

if player.Character then
	bind(player.Character)
end
player.CharacterAdded:Connect(bind)

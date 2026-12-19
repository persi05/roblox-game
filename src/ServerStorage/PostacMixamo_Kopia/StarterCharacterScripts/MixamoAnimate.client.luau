-- Wyłącz domyślny skrypt Animate Roblox (inaczej gra własne animacje R15 zamiast Mixamo)
do
	local default = script.Parent:FindFirstChild("Animate")
	if default and default ~= script then
		default.Enabled = false
		default:Destroy()
	end
	local hum = script.Parent:WaitForChild("Humanoid")
	local anim = hum:WaitForChild("Animator")
	for _, t in ipairs(anim:GetPlayingAnimationTracks()) do t:Stop(0) end
end

local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local KFSP = game:GetService("KeyframeSequenceProvider")

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")
local animator = humanoid:WaitForChild("Animator")
local folder = RS:WaitForChild("Animations")

local CROUCH_KEY_1, CROUCH_KEY_2 = Enum.KeyCode.C, Enum.KeyCode.LeftControl
local CROUCH_SPEED = 8
local normalSpeed = humanoid.WalkSpeed

local function load(name, priority, looped)
	local kfs = folder:WaitForChild(name)
	local anim = Instance.new("Animation")
	anim.AnimationId = KFSP:RegisterKeyframeSequence(kfs)
	local track = animator:LoadAnimation(anim)
	track.Priority = priority
	track.Looped = looped
	return track
end

local walkTrack = load("Walk", Enum.AnimationPriority.Movement, true)
local jumpTrack = load("Jump", Enum.AnimationPriority.Action, false)
local crouchTrack = load("Crouch", Enum.AnimationPriority.Action2, false)

local crouching = false

local function setCrouch(on)
	if on == crouching then return end
	crouching = on
	if on then
		walkTrack:Stop(0.1)
		humanoid.WalkSpeed = CROUCH_SPEED
		-- "Crouch To Standing" odtwarzane od końca = wejście w kucanie
		if crouchTrack.IsPlaying then
			crouchTrack:AdjustSpeed(-1)
		else
			crouchTrack:Play(0.1, 1, -1)
			crouchTrack.TimePosition = crouchTrack.Length
		end
	else
		humanoid.WalkSpeed = normalSpeed
		-- normalnie do przodu = wstawanie
		if crouchTrack.IsPlaying then
			crouchTrack:AdjustSpeed(1)
		else
			crouchTrack:Play(0.1, 1, 1)
		end
	end
end

-- trzymanie pozy kucania na końcu cofania
RunService.Heartbeat:Connect(function()
	if crouching and crouchTrack.IsPlaying and crouchTrack.Speed < 0 and crouchTrack.TimePosition <= 0.03 then
		crouchTrack:AdjustSpeed(0)
	end
end)

humanoid.Running:Connect(function(speed)
	if speed > 0.5 and not crouching and humanoid.FloorMaterial ~= Enum.Material.Air then
		if not walkTrack.IsPlaying then walkTrack:Play(0.2) end
		walkTrack:AdjustSpeed(math.clamp(speed / 8, 0.4, 2.5))
	else
		walkTrack:Stop(0.2)
	end
end)

humanoid.StateChanged:Connect(function(_, new)
	if new == Enum.HumanoidStateType.Jumping then
		setCrouch(false)
		walkTrack:Stop(0.1)
		jumpTrack:Play(0.1)
	elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
		if jumpTrack.IsPlaying then jumpTrack:Stop(0.15) end
	end
end)

UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == CROUCH_KEY_1 or input.KeyCode == CROUCH_KEY_2 then
		setCrouch(not crouching)
	end
end)

-- Prawdziwe obniżanie postaci przy kucaniu (żeby nie kucała w powietrzu):
-- animacja obniża tylko kości, a HumanoidRootPart trzyma korpus wysoko nad podłogą.
-- Spłaszczamy HRP i zmniejszamy HipHeight, więc cała postać schodzi na ziemię.
-- Kolejność ma znaczenie, żeby HRP nigdy nie wszedł w podłogę (inaczej postać "wystrzeliwuje"):
--   kucanie:  najpierw HRP się spłaszcza, potem spada HipHeight
--   wstawanie: najpierw rośnie HipHeight, potem HRP się wydłuża
local hrp = character:WaitForChild("HumanoidRootPart")
local normalHip = humanoid.HipHeight
local normalSize = hrp.Size
local CROUCH_HRP_HEIGHT = 0.1
local CROUCH_MIN_HIP = 0.1 -- trochę ponad 0, inaczej Humanoid uznaje, że postać spada
local PHASE_TIME = 0.2
local sizeA, hipA = 0, 0 -- 0 = stoi, 1 = kuca

local function approach(v, target, step)
	if v < target then return math.min(target, v + step) end
	return math.max(target, v - step)
end

RunService.Heartbeat:Connect(function(dt)
	local step = dt / PHASE_TIME
	if crouching then
		sizeA = approach(sizeA, 1, step)
		if sizeA >= 1 then hipA = approach(hipA, 1, step) end
	else
		hipA = approach(hipA, 0, step)
		if hipA <= 0 then sizeA = approach(sizeA, 0, step) end
	end
	hrp.Size = Vector3.new(normalSize.X, normalSize.Y + (CROUCH_HRP_HEIGHT - normalSize.Y) * sizeA, normalSize.Z)
	humanoid.HipHeight = normalHip + (CROUCH_MIN_HIP - normalHip) * hipA
end)

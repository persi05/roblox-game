-- TrzymanieBroni
-- 1) Wyłącza animację "toolnone" (ręka wyciągnięta do przodu z bronią),
--    żeby ręka z mieczem wisiała swobodnie (kąt miecza ustawia Tool.Grip).
-- 2) Przy cofaniu (S) odtwarza animację chodu/biegu od tyłu, żeby nogi szły do tyłu.
-- Działa niezależnie od skryptu Animate (Roblox podmienia go przy spawnie).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TOOLNONE_ID = "507768375"
local player = Players.LocalPlayer

local function animIds(animate, name)
	local ids = {}
	local folder = animate and animate:FindFirstChild(name)
	if folder then
		for _, a in folder:GetChildren() do
			if a:IsA("Animation") and a.AnimationId ~= "" then
				ids[a.AnimationId:match("%d+") or a.AnimationId] = true
			end
		end
	end
	return ids
end

local function idOf(track)
	local anim = track.Animation
	return anim and (anim.AnimationId:match("%d+") or anim.AnimationId) or ""
end

local counter = 0

local function setup(character)
	counter += 1
	local hum = character:WaitForChild("Humanoid")
	local animator = hum:WaitForChild("Animator")
	local animate = character:WaitForChild("Animate", 5)

	local toolnoneIds = animIds(animate, "toolnone")
	toolnoneIds[TOOLNONE_ID] = true
	local moveIds = animIds(animate, "walk")
	for id in animIds(animate, "run") do moveIds[id] = true end

	local function check(track)
		if toolnoneIds[idOf(track)] then
			track:Stop(0.1)
		end
	end
	for _, t in animator:GetPlayingAnimationTracks() do check(t) end
	local conn = animator.AnimationPlayed:Connect(check)

	local stepName = "TrzymanieBroni_" .. counter
	RunService:BindToRenderStep(stepName, Enum.RenderPriority.Character.Value + 1, function()
		local root = hum.RootPart
		if not root then return end
		local back = hum.MoveDirection:Dot(root.CFrame.LookVector) < -0.1
		for _, t in animator:GetPlayingAnimationTracks() do
			if moveIds[idOf(t)] then
				local s = t.Speed
				if (back and s > 0) or (not back and s < 0) then
					t:AdjustSpeed(-s)
				end
			end
		end
	end)

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			conn:Disconnect()
			RunService:UnbindFromRenderStep(stepName)
		end
	end)
end

player.CharacterAdded:Connect(setup)
if player.Character then task.spawn(setup, player.Character) end

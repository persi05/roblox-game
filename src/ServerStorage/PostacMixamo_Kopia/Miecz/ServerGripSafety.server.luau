local Tool = script.Parent
local Handle = Tool:WaitForChild("Handle")

local function safe()
	Handle.Anchored = true
	Handle.CanCollide = false
	Handle.Massless = true
	local grip = Handle:FindFirstChild("RightGrip")
	if grip then grip:Destroy() end
end

Tool.Equipped:Connect(function()
	safe()
	for _ = 1, 10 do
		task.wait(0.05)
		safe()
	end
end)

Tool.Unequipped:Connect(function()
	safe()
end)

safe()

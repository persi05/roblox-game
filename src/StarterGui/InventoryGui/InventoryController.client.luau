local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")

local gui = script.Parent
local window = gui:WaitForChild("Window")
local scale = window:WaitForChild("UIScale")
local panels = { window:WaitForChild("Equipment"), window:WaitForChild("Backpack") }
local toggleAction = RS:WaitForChild("InventoryInput"):WaitForChild("ToggleInventory")

local HANDLES = { "DragTitle", "DragLeft", "DragRight", "DragTop", "DragBottom" }
local dragInput, dragStart, startPos = nil, nil, nil

-- nie pozwól wyciągnąć okna poza ekran
-- (liczone z Position/Size, bo AbsolutePosition odświeża się dopiero w następnej klatce)
local function clampToScreen()
	local screen = gui.AbsoluteSize
	local w, h = window.Size.X.Offset * scale.Scale, window.Size.Y.Offset * scale.Scale
	local a, p = window.AnchorPoint, window.Position
	local x = p.X.Scale * screen.X + p.X.Offset
	local y = p.Y.Scale * screen.Y + p.Y.Offset
	x = math.clamp(x, a.X * w, math.max(a.X * w, screen.X - (1 - a.X) * w))
	y = math.clamp(y, a.Y * h, math.max(a.Y * h, screen.Y - (1 - a.Y) * h))
	window.Position = UDim2.fromOffset(x, y)
end

-- zmniejsz okno, gdy nie mieści się na ekranie
local function fitToScreen()
	local screen = gui.AbsoluteSize
	scale.Scale = math.min(1, (screen.Y - 20) / window.Size.Y.Offset, (screen.X - 20) / window.Size.X.Offset)
end

local function onBegan(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	dragInput, dragStart, startPos = input, input.Position, window.Position
end

UIS.InputChanged:Connect(function(input)
	if not dragInput then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
		local d = input.Position - dragStart
		window.Position = startPos + UDim2.fromOffset(d.X, d.Y)
		clampToScreen() -- okno nie wyjedzie poza ekran nawet w trakcie przeciągania
	end
end)

UIS.InputEnded:Connect(function(input)
	if dragInput and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragInput = nil
		clampToScreen()
	end
end)

-- ustaw okno przy prawej krawędzi ekranu
local MARGIN = 10
local function placeRight()
	local w = window.Size.X.Offset * scale.Scale
	window.Position = UDim2.new(1, -(w * (1 - window.AnchorPoint.X)) - MARGIN, 0.5, 0)
	clampToScreen()
end

local function setOpen(open)
	local wasOpen = window.Visible
	window.Visible = open
	dragInput = nil
	if open then
		fitToScreen()
		if not wasOpen then
			placeRight() -- każde otwarcie: po prawej stronie
		else
			clampToScreen() -- już otwarte (np. zmiana rozmiaru ekranu): tylko pilnuj krawędzi
		end
	end
end

for _, panel in ipairs(panels) do
	for _, name in ipairs(HANDLES) do
		local handle = panel:FindFirstChild(name, true)
		if handle then
			handle.Active = true
			handle.InputBegan:Connect(onBegan)
		end
	end
	panel.TitleBar.Close.Activated:Connect(function()
		setOpen(false)
	end)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	if window.Visible then setOpen(true) end
end)

-- inne skrypty (np. skrzynia) mogą otworzyć / zamknąć okno
gui:WaitForChild("UstawOtwarte").Event:Connect(function(open)
	setOpen(open)
end)

-- E otwiera / zamyka całe okno (przy skrzyni E obsługuje skrzynia)
toggleAction.Pressed:Connect(function()
	if gui:GetAttribute("BlokadaE") then return end
	setOpen(not window.Visible)
end)

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local domyslneGui = script.Parent
-- aktywne okno (zmienia się przy otwieraniu: zwykła skrzynia / skrytka depozytowa itd.)
local gui = domyslneGui
local win = gui:WaitForChild("Window")
local scale = win:WaitForChild("UIScale")
local invGui = playerGui:WaitForChild("InventoryGui")
local invWindow = invGui:WaitForChild("Window")
local invOpen = invGui:WaitForChild("UstawOtwarte")

local MARGIN = 10
local currentChest = nil
local nearCount = 0
local lidState = {}

---------------------------------------------------------------- wieko
local function getLid(chest)
	local st = lidState[chest]
	if st and st.lid.Parent then return st end
	local lid = chest:FindFirstChild("Wieko")
	local body = chest:FindFirstChild("Korpus")
	if not (lid and body) then return nil end
	st = {
		lid = lid,
		closed = lid:GetPivot(),
		hinge = body.CFrame * CFrame.new(0, body.Size.Y / 2, body.Size.Z / 2),
		angle = Instance.new("NumberValue"),
	}
	st.angle.Changed:Connect(function(a)
		local rot = st.hinge * CFrame.Angles(math.rad(a), 0, 0) * st.hinge:Inverse()
		st.lid:PivotTo(rot * st.closed)
	end)
	lidState[chest] = st
	return st
end

local function animateLid(chest, open)
	local st = getLid(chest)
	if not st then return end
	TweenService:Create(st.angle, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = open and 100 or 0 }):Play()
end

---------------------------------------------------------------- okna
-- trzyma okno w całości na ekranie
-- (liczone z Position/Size, bo AbsolutePosition odświeża się dopiero w następnej klatce)
local function scaledSize(frame)
	local sc = frame:FindFirstChildOfClass("UIScale")
	local k = sc and sc.Scale or 1
	return frame.Size.X.Offset * k, frame.Size.Y.Offset * k
end

local function clampToScreen(frame, screenGui)
	local screen = screenGui.AbsoluteSize
	local w, h = scaledSize(frame)
	local a, p = frame.AnchorPoint, frame.Position
	local x = p.X.Scale * screen.X + p.X.Offset
	local y = p.Y.Scale * screen.Y + p.Y.Offset
	x = math.clamp(x, a.X * w, math.max(a.X * w, screen.X - (1 - a.X) * w))
	y = math.clamp(y, a.Y * h, math.max(a.Y * h, screen.Y - (1 - a.Y) * h))
	frame.Position = UDim2.fromOffset(x, y)
end

-- plecak + ekwipunek przy prawej krawędzi ekranu
local function placeInventoryRight()
	local w = scaledSize(invWindow)
	invWindow.Position = UDim2.new(1, -(w * (1 - invWindow.AnchorPoint.X)) - MARGIN, 0.5, 0)
	clampToScreen(invWindow, invGui)
end

-- skrzynia na środku (albo na lewo od plecaka, jeśli by na niego wchodziła)
local function placeChestCenter()
	local screen = gui.AbsoluteSize
	-- ta sama skala co plecak, żeby sloty miały ten sam rozmiar
	local invScale = invWindow:FindFirstChildOfClass("UIScale")
	local invW = scaledSize(invWindow)
	-- szerokie okno (np. skrytka) musi zmieścić się obok plecaka
	local wolnaSzer = screen.X - invW - 3 * MARGIN
	scale.Scale = math.min(invScale and invScale.Scale or 1, (screen.Y - 2 * MARGIN) / win.Size.Y.Offset,
		wolnaSzer / win.Size.X.Offset)
	local w = win.Size.X.Offset * scale.Scale
	local cx = screen.X / 2
	local invLeft = screen.X - MARGIN - invW
	if cx + w / 2 > invLeft - MARGIN then
		cx = invLeft - MARGIN - w / 2
	end
	-- wyśrodkuj w miejscu nad paskiem podręcznym
	local hbH = 0
	local hb = gui.Parent:FindFirstChild("HotbarGui")
	local hbBar = hb and hb:FindFirstChild("Bar")
	if hbBar then
		local hs = hbBar:FindFirstChildOfClass("UIScale")
		hbH = hbBar.Size.Y.Offset * (hs and hs.Scale or 1) + 4
	end
	win.Position = UDim2.new(0, cx, 0, (screen.Y - hbH) / 2)
	clampToScreen(win, gui)
end

---------------------------------------------------------------- przeciąganie okna skrzyni
local dragInput, dragStart, startPos
local function podlaczPrzeciaganie(okno)
	okno:WaitForChild("DragTitle").InputBegan:Connect(function(input)
		if okno ~= win then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragInput, dragStart, startPos = input, input.Position, win.Position
		end
	end)
end
UIS.InputChanged:Connect(function(input)
	if not dragInput then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
		local d = input.Position - dragStart
		win.Position = startPos + UDim2.fromOffset(d.X, d.Y)
		clampToScreen(win, gui)
	end
end)
UIS.InputEnded:Connect(function(input)
	if dragInput and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragInput = nil
	end
end)

---------------------------------------------------------------- przedmioty w skrzyni
local Inv = require(game:GetService("ReplicatedStorage"):WaitForChild("EkwipunekKlient"))
local itemLayer = win:WaitForChild("Przedmioty")
local chestGrid = win:WaitForChild("Grid")
local itemFont = win.TitleBar.Title.FontFace

-- przełącz aktywne okno na to, którego używa dana skrzynia
local function uzyjOkna(chest)
	local nazwa = chest:GetAttribute("OknoSkrzyni")
	local g = (typeof(nazwa) == "string" and playerGui:FindFirstChild(nazwa)) or domyslneGui
	if not g:FindFirstChild("Window") then g = domyslneGui end
	gui = g
	win = g.Window
	scale = win:FindFirstChildOfClass("UIScale")
	itemLayer = win:FindFirstChild("Przedmioty")
	chestGrid = win:FindFirstChild("Grid")
end
local RARITY_COLORS = {
	["Rzadki"] = Color3.fromRGB(90, 160, 255),
	["Epicki"] = Color3.fromRGB(190, 120, 255),
	["Legendarny"] = Color3.fromRGB(255, 170, 60),
	["Relikt"] = Color3.fromRGB(230, 50, 50),
	["Niestandardowy"] = Color3.fromRGB(70, 200, 90),
	["Teleport"] = Color3.fromRGB(120, 210, 255),
}
local itemConns = {}

local function slotAt(x, y)
	local cols = Inv.chestDims(currentChest)
	return chestGrid:FindFirstChild("Slot" .. ((y - 1) * cols + x))
end

local function clearItems()
	for _, c in ipairs(itemConns) do c:Disconnect() end
	table.clear(itemConns)
	itemLayer:ClearAllChildren()
end

local renderItems
local function makeItem(tool, x, y)
	local w, h = Inv.chestSize(tool)
	local a, b = slotAt(x, y), slotAt(x + w - 1, y + h - 1)
	if not (a and b) then return end
	local btn = Instance.new("ImageButton")
	btn.Name = tool.Name
	btn.AutoButtonColor = false
	btn.BackgroundColor3 = Color3.fromRGB(14, 18, 14)
	btn.BackgroundTransparency = 0.25
	btn.BorderSizePixel = 0
	btn.ScaleType = Enum.ScaleType.Fit
	btn.Image = tool.TextureId
	btn.ZIndex = 6
	btn.Position = a.Position
	btn.Size = UDim2.fromScale(b.Position.X.Scale + b.Size.X.Scale - a.Position.X.Scale, b.Position.Y.Scale + b.Size.Y.Scale - a.Position.Y.Scale)
	btn.Visible = tool ~= Inv.dragging
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 3) corner.Parent = btn
	local rc = RARITY_COLORS[tool:GetAttribute("Rzadkosc")]
	local st = Instance.new("UIStroke") st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border st.Thickness = 3
	st.Color = rc or Color3.fromRGB(120, 110, 80) st.Parent = btn
	if rc then
		btn.BackgroundColor3 = Color3.fromRGB(10, 12, 10):Lerp(rc, 0.15)
		btn.BackgroundTransparency = 0.15
	end
	local pad = Instance.new("UIPadding")
	for _, k in ipairs({ "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }) do pad[k] = UDim.new(0, 3) end
	pad.Parent = btn
	if tool.TextureId == "" then
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Size = UDim2.fromScale(1, 1)
		name.TextScaled = true
		name.FontFace = itemFont
		name.Text = tool.Name
		name.TextColor3 = Color3.fromRGB(240, 226, 180)
		name.ZIndex = 7
		name.Parent = btn
	end
	btn.InputBegan:Connect(function(io) Inv.beginPress(tool, io, nil) end)
	btn.Parent = itemLayer
end

renderItems = function()
	clearItems()
	local folder = currentChest and Inv.chestFolder(currentChest)
	if not folder then return end
	table.insert(itemConns, folder.ChildAdded:Connect(function() task.defer(renderItems) end))
	table.insert(itemConns, folder.ChildRemoved:Connect(function() task.defer(renderItems) end))
	for _, tool in ipairs(folder:GetChildren()) do
		if tool:IsA("Tool") then
			table.insert(itemConns, tool.AttributeChanged:Connect(function() task.defer(renderItems) end))
			local x, y = tool:GetAttribute("SkrzyniaX"), tool:GetAttribute("SkrzyniaY")
			if x and y then makeItem(tool, x, y) end
		end
	end
end
Inv.Changed:Connect(function()
	if currentChest then renderItems() end
end)

---------------------------------------------------------------- otwieranie / zamykanie
local function closeChest()
	if not currentChest then return end
	animateLid(currentChest, false)
	currentChest = nil
	Inv.openChest = nil
	dragInput = nil
	win.Visible = false
	clearItems()
end

-- czy plecak był już otwarty, zanim gracz otworzył skrzynię/sakiewkę (wtedy zamknięcie jej E zostawia plecak)
local plecakBylOtwarty = false

local function openChest(chest)
	if not currentChest then plecakBylOtwarty = invWindow.Visible end
	if currentChest and currentChest ~= chest then closeChest() end
	uzyjOkna(chest)
	currentChest = chest
	Inv.openChest = chest
	local title = win:FindFirstChild("TitleBar") and win.TitleBar:FindFirstChild("Title")
	if title then
		local name = chest:GetAttribute("NazwaOkna")
		title.Text = typeof(name) == "string" and name or "Skrzynia"
	end
	renderItems()
	invOpen:Fire(true)
	win.Visible = true
	animateLid(chest, true)
	task.defer(function()
		task.wait() -- poczekaj, aż plecak ustawi swoją skalę
		placeInventoryRight()
		placeChestCenter()
	end)
end

-- Podpowiedzi skrzyń obsługujemy przez ProximityPromptService: działa też przy streamingu,
-- gdy skrzynia (albo jej podpowiedź) wczyta się później lub zostanie wczytana ponownie.
local PPS = game:GetService("ProximityPromptService")
local shownPrompts = {}

local function chestOf(prompt)
	local obj = prompt.Parent
	while obj and obj ~= workspace do
		if CollectionService:HasTag(obj, "Skrzynia") then return obj end
		obj = obj.Parent
	end
	return nil
end

PPS.PromptShown:Connect(function(prompt)
	if not chestOf(prompt) then return end
	shownPrompts[prompt] = true
	nearCount += 1
	invGui:SetAttribute("BlokadaE", true)
end)

local function hidden(prompt)
	if not shownPrompts[prompt] then return end
	shownPrompts[prompt] = nil
	nearCount = math.max(0, nearCount - 1)
	if nearCount == 0 then invGui:SetAttribute("BlokadaE", false) end
	local chest = chestOf(prompt)
	if currentChest and (chest == nil or currentChest == chest) then closeChest() end
end
PPS.PromptHidden:Connect(hidden)

PPS.PromptTriggered:Connect(function(prompt)
	local chest = chestOf(prompt)
	if not chest then return end
	if currentChest == chest then
		closeChest()
		-- sakiewka: E zamyka tylko sakiewkę, plecak zostaje; skrzynia: plecak zamyka się, jeśli otworzył się razem z nią
		local sakiewka = chest:GetAttribute("NazwaOkna") == "Sakiewka"
		if not sakiewka and not plecakBylOtwarty then invOpen:Fire(false) end
	else
		openChest(chest)
	end
end)

-- podpowiedź usunięta (np. skrzynia wyszła ze streamingu) bez zdarzenia PromptHidden
workspace.DescendantRemoving:Connect(function(d)
	if d:IsA("ProximityPrompt") and shownPrompts[d] then hidden(d) end
end)

-- wszystkie okna skrzyń: przycisk X i przeciąganie
local podlaczoneOkna = {}
local function podlaczOkno(g)
	if podlaczoneOkna[g] or not g:IsA("ScreenGui") then return end
	local okno = g:FindFirstChild("Window")
	if not (okno and okno:FindFirstChild("Grid") and okno:FindFirstChild("Close")) then return end
	podlaczoneOkna[g] = true
	okno.Close.Activated:Connect(function() if okno == win then closeChest() end end)
	podlaczPrzeciaganie(okno)
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if okno.Visible then task.defer(clampToScreen, okno, g) end
	end)
end
podlaczOkno(domyslneGui)
for _, g in playerGui:GetChildren() do podlaczOkno(g) end
playerGui.ChildAdded:Connect(function(g) task.defer(podlaczOkno, g) end)

-- zamknięcie plecaka zamyka też skrzynię
invWindow:GetPropertyChangedSignal("Visible"):Connect(function()
	if not invWindow.Visible then closeChest() end
end)


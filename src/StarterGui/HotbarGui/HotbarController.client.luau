-- Pasek podręczny: 10 slotów. Stan trzyma moduł EkwipunekKlient.
-- Klawisze 1..9, 0 lub kliknięcie: wyciągnij / schowaj. Przeciągnięcie: przenieś (np. do plecaka).
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local gui = script.Parent
local bar = gui:WaitForChild("Bar")
local scale = bar:WaitForChild("UIScale")
local input = RS:WaitForChild("HotbarInput")
local Inv = require(RS:WaitForChild("EkwipunekKlient"))

-- wyłącz domyślny pasek Roblox (nachodziłby na ten)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then break end
		task.wait(0.25)
	end
end)

local SLOTS = Inv.HOTBAR
local DEFAULT_NAME_COLOR = Color3.fromRGB(240, 226, 180)
local RARITY_COLORS = {
	["Zwykly"] = DEFAULT_NAME_COLOR,
	["Rzadki"] = Color3.fromRGB(90, 160, 255),
	["Epicki"] = Color3.fromRGB(190, 120, 255),
	["Legendarny"] = Color3.fromRGB(255, 170, 60),
	["Relikt"] = Color3.fromRGB(230, 50, 50),
	["Niestandardowy"] = Color3.fromRGB(70, 200, 90),
	["Teleport"] = Color3.fromRGB(120, 210, 255),
}

local slotButtons = {}
for i = 1, SLOTS do slotButtons[i] = bar:WaitForChild("Slot" .. i) end

local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")

local function refresh()
	for i = 1, SLOTS do
		local tool = Inv.hotbar[i]
		local b = slotButtons[i]
		local icon, name, hl = b.ItemIcon, b.ItemName, b.Highlight
		if tool and Inv.owned(tool) and tool ~= Inv.dragging then
			if tool.TextureId ~= "" then
				icon.Image = tool.TextureId
				name.Text = ""
				local rot = tool:GetAttribute("IconRotation")
				local sc = tool:GetAttribute("IconScale")
				icon.Rotation = typeof(rot) == "number" and rot or 0
				local k = 0.75 * (typeof(sc) == "number" and sc or 1)
				icon.Size = UDim2.fromScale(k, k)
				icon.Position = UDim2.fromScale(0.5, 0.5)
			else
				icon.Image = ""
				name.Text = tool.Name
			end
			name.TextColor3 = RARITY_COLORS[tool:GetAttribute("Rzadkosc")] or DEFAULT_NAME_COLOR
			hl.Enabled = tool.Parent == character
			-- ramka w kolorze rzadkości
			local rc = RARITY_COLORS[tool:GetAttribute("Rzadkosc")]
			local frame = b:FindFirstChild("Ramka")
			if frame then
				frame.Visible = rc ~= nil and rc ~= DEFAULT_NAME_COLOR
				if rc then frame.UIStroke.Color = rc end
			end
		else
			icon.Image = ""
			name.Text = ""
			hl.Enabled = false
			local frame = b:FindFirstChild("Ramka")
			if frame then frame.Visible = false end
		end
	end
end

local function useSlot(i)
	local tool = Inv.hotbar[i]
	if not tool or not Inv.owned(tool) or humanoid.Health <= 0 then return end
	if Inv.weapon then return end -- broń w slocie ekwipunku zostaje w ręce, dopóki jej nie zdejmiesz
	if Inv.isEquipment(tool) then return end -- broni ani zbroi nie wyciąga się z paska
	if not tool.RequiresHandle then return end -- przedmiot bez modelu (np. kamień teleportacji): nie bierze się go do ręki
	if tool.Parent == character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

Inv.Changed:Connect(refresh)
character.ChildAdded:Connect(function() task.defer(refresh) end)
character.ChildRemoved:Connect(function() task.defer(refresh) end)

for i = 1, SLOTS do
	slotButtons[i].InputBegan:Connect(function(io)
		local tool = Inv.hotbar[i]
		if tool then
			Inv.beginPress(tool, io, function() useSlot(i) end)
		end
	end)
	local action = input:FindFirstChild("Slot" .. i)
	if action then action.Pressed:Connect(function() useSlot(i) end) end
end

-- zmniejsz pasek na wąskich ekranach
local function fit()
	local w = gui.AbsoluteSize.X
	scale.Scale = math.min(1, (w * 0.9) / bar.Size.X.Offset)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
refresh()

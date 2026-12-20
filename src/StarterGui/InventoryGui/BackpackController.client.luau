-- Rysuje przedmioty w siatce plecaka (6x9). Przedmiot może zajmować kilka kratek.
-- Przeciągnięcie przenosi go w inne miejsce plecaka albo na pasek podręczny.
local RS = game:GetService("ReplicatedStorage")
local Inv = require(RS:WaitForChild("EkwipunekKlient"))

local gui = script.Parent
local layer = gui:WaitForChild("Window"):WaitForChild("Backpack"):WaitForChild("Content"):WaitForChild("Przedmioty")
local font = gui.Window.Backpack.TitleBar.Title.FontFace

local RARITY_COLORS = {
	["Rzadki"] = Color3.fromRGB(90, 160, 255),
	["Epicki"] = Color3.fromRGB(190, 120, 255),
	["Legendarny"] = Color3.fromRGB(255, 170, 60),
	["Relikt"] = Color3.fromRGB(230, 50, 50),
	["Niestandardowy"] = Color3.fromRGB(70, 200, 90),
	["Teleport"] = Color3.fromRGB(120, 210, 255),
}
local BORDER = Color3.fromRGB(120, 110, 80)

local buttons = {} -- [Tool] = ImageButton

local function makeButton(tool)
	local b = Instance.new("ImageButton")
	b.Name = tool.Name
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.fromRGB(14, 18, 14)
	b.BackgroundTransparency = 0.25
	b.BorderSizePixel = 0
	b.ScaleType = Enum.ScaleType.Fit
	b.ZIndex = 6
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 3) corner.Parent = b
	local st = Instance.new("UIStroke") st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border st.Thickness = 3 st.Parent = b
	local pad = Instance.new("UIPadding")
	for _, k in ipairs({ "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }) do pad[k] = UDim.new(0, 3) end
	pad.Parent = b
	local name = Instance.new("TextLabel")
	name.Name = "ItemName"
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 1)
	name.TextScaled = true
	name.FontFace = font
	name.TextColor3 = Color3.fromRGB(240, 226, 180)
	name.ZIndex = 7
	name.Parent = b
	local tc = Instance.new("UITextSizeConstraint") tc.MaxTextSize = 14 tc.Parent = name
	b.InputBegan:Connect(function(io) Inv.beginPress(tool, io, nil) end)
	b.Parent = layer
	return b
end

local function refresh()
	for tool, b in pairs(buttons) do
		if not Inv.grid[tool] or not Inv.owned(tool) then
			b:Destroy()
			buttons[tool] = nil
		end
	end
	for tool, p in pairs(Inv.grid) do
		if Inv.owned(tool) then
			local b = buttons[tool] or makeButton(tool)
			buttons[tool] = b
			local w, h = Inv.size(tool)
			b.Position = UDim2.fromOffset((p.X - 1) * Inv.PITCH, (p.Y - 1) * Inv.PITCH)
			b.Size = UDim2.fromOffset(w * Inv.PITCH - (Inv.PITCH - Inv.CELL), h * Inv.PITCH - (Inv.PITCH - Inv.CELL))
			b.Image = tool.TextureId
			b.ItemName.Text = tool.TextureId == "" and tool.Name or ""
			local rc = RARITY_COLORS[tool:GetAttribute("Rzadkosc")]
			b.UIStroke.Color = rc or BORDER
			-- tło lekko w kolorze rzadkości
			b.BackgroundColor3 = rc and Color3.fromRGB(10, 12, 10):Lerp(rc, 0.15) or Color3.fromRGB(14, 18, 14)
			b.BackgroundTransparency = rc and 0.15 or 0.25
			b.Visible = tool ~= Inv.dragging
		end
	end
end

---------------------------------------------------------------- slot broni w ekwipunku
local weaponSlot = gui.Window:WaitForChild("Equipment"):WaitForChild("Content"):WaitForChild("Slot_Weapon")
local weaponIcon = weaponSlot:WaitForChild("ItemIcon")
local PLACEHOLDER = {
	Image = weaponIcon.Image,
	Size = weaponIcon.Size,
	Rotation = weaponIcon.Rotation,
	Color = weaponIcon.ImageColor3,
}
local weaponStroke = Instance.new("UIStroke")
weaponStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
weaponStroke.Thickness = 3
weaponStroke.Enabled = false
weaponStroke.Parent = weaponSlot

local function refreshWeapon()
	local tool = Inv.weapon
	if tool and Inv.owned(tool) and tool ~= Inv.dragging then
		if tool.TextureId ~= "" then
			weaponIcon.Image = tool.TextureId
			local rot = tool:GetAttribute("IconRotation")
			local sc = tool:GetAttribute("IconScale")
			weaponIcon.Rotation = typeof(rot) == "number" and rot or 0
			local k = 0.75 * (typeof(sc) == "number" and sc or 1)
			weaponIcon.Size = UDim2.fromScale(k, k)
		else
			weaponIcon.Image = PLACEHOLDER.Image
			weaponIcon.Size = PLACEHOLDER.Size
			weaponIcon.Rotation = 0
		end
		weaponIcon.ImageColor3 = Color3.new(1, 1, 1)
		weaponStroke.Color = RARITY_COLORS[tool:GetAttribute("Rzadkosc")] or BORDER
		weaponStroke.Enabled = true
	else
		weaponIcon.Image = PLACEHOLDER.Image
		weaponIcon.Size = PLACEHOLDER.Size
		weaponIcon.Rotation = PLACEHOLDER.Rotation
		weaponIcon.ImageColor3 = PLACEHOLDER.Color
		weaponStroke.Enabled = false
	end
end

weaponSlot.InputBegan:Connect(function(io)
	if Inv.weapon then Inv.beginPress(Inv.weapon, io, nil) end
end)

---------------------------------------------------------------- sloty zbroi (rękawice, hełm, ...)
local armorUi = {} -- [nazwa] = { slot, icon, placeholder, stroke }
for _, s in ipairs(gui.Window.Equipment.Content:GetChildren()) do
	if s:IsA("GuiObject") and s.Name:sub(1, 5) == "Slot_" and s.Name ~= "Slot_Weapon" then
		local name = s.Name:sub(6)
		local icon = s:FindFirstChild("ItemIcon")
		if icon then
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Thickness = 3
			stroke.Enabled = false
			stroke.Parent = s
			armorUi[name] = {
				slot = s, icon = icon, stroke = stroke,
				placeholder = { Image = icon.Image, Size = icon.Size, Color = icon.ImageColor3 },
			}
			s.InputBegan:Connect(function(io)
				local t = Inv.armor[name]
				if t then Inv.beginPress(t, io, nil) end
			end)
		end
	end
end

local function refreshArmor()
	for name, ui in pairs(armorUi) do
		local tool = Inv.armor[name]
		if tool and Inv.owned(tool) and tool ~= Inv.dragging then
			if tool.TextureId ~= "" then
				ui.icon.Image = tool.TextureId
				local sc = tool:GetAttribute("IconScale")
				local k = 0.8 * (typeof(sc) == "number" and sc or 1)
				ui.icon.Size = UDim2.fromScale(k, k)
			else
				-- przedmiot bez ikonki (np. testowy zwój): jasny placeholder + ramka rzadkości, żeby slot nie wyglądał na pusty
				ui.icon.Image = ui.placeholder.Image
				ui.icon.Size = ui.placeholder.Size
			end
			ui.icon.ImageColor3 = Color3.new(1, 1, 1)
			ui.stroke.Color = RARITY_COLORS[tool:GetAttribute("Rzadkosc")] or BORDER
			ui.stroke.Enabled = true
		else
			ui.icon.Image = ui.placeholder.Image
			ui.icon.Size = ui.placeholder.Size
			ui.icon.ImageColor3 = ui.placeholder.Color
			ui.stroke.Enabled = false
		end
	end
end

Inv.Changed:Connect(function()
	refresh()
	refreshWeapon()
	refreshArmor()
end)
refresh()
refreshWeapon()
refreshArmor()

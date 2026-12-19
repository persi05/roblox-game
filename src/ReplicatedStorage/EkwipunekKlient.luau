-- Stan ekwipunku po stronie gracza: pasek podręczny (10 slotów), siatka plecaka (6x9)
-- i przeciąganie przedmiotów między paskiem, plecakiem i otwartą skrzynią (też 6x9).
-- Przedmiot (Tool) może zajmować kilka kratek: atrybut RozmiarPlecak = Vector2(szer, wys).
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local M = {}
M.COLS, M.ROWS, M.HOTBAR = 6, 9, 10
M.CELL, M.PITCH = 43, 49        -- kratka plecaka (px przy skali 1)
M.hotbar = {}                   -- [slot] = Tool
M.grid = {}                     -- [Tool] = Vector2 (lewy górny róg, od 1)
M.dragging = nil                -- przeciągany Tool
M.openChest = nil               -- model otwartej skrzyni (ustawia ChestController)
M.pending = {}                  -- [Tool] = gdzie położyć po wyjęciu ze skrzyni
M.weapon = nil                  -- broń założona w slocie ekwipunku (trzymana cały czas w ręce)
M.armor = {}                    -- [nazwa slotu, np. "Gloves"] = założony przedmiot (nie trzymany w ręce)

local changed = Instance.new("BindableEvent")
M.Changed = changed.Event
local function fire() changed:Fire() end
M.fire = fire

local player = Players.LocalPlayer
local chestRemote = RS:WaitForChild("SkrzyniaAkcja")

---------------------------------------------------------------- przedmioty
function M.size(tool)
	local s = tool:GetAttribute("RozmiarPlecak")
	if typeof(s) == "Vector2" then
		return math.max(1, math.floor(s.X)), math.max(1, math.floor(s.Y))
	end
	return 1, 1
end

-- rozmiar w skrzyni / sakiewce: atrybut RozmiarSkrzynia (domyślnie jak w plecaku)
function M.chestSize(tool)
	local s = tool:GetAttribute("RozmiarSkrzynia")
	if typeof(s) == "Vector2" then
		return math.max(1, math.floor(s.X)), math.max(1, math.floor(s.Y))
	end
	return M.size(tool)
end

function M.owned(tool)
	if not tool or not tool.Parent then return false end
	local ch = player.Character
	local bp = player:FindFirstChildOfClass("Backpack")
	return tool.Parent == bp or (ch ~= nil and tool.Parent == ch)
end

local function detach(tool)
	for i = 1, M.HOTBAR do
		if M.hotbar[i] == tool then M.hotbar[i] = nil end
	end
	M.grid[tool] = nil
	if M.weapon == tool then M.weapon = nil end
	for k, t in pairs(M.armor) do
		if t == tool then M.armor[k] = nil end
	end
end

function M.isWeapon(tool)
	return tool ~= nil and tool:GetAttribute("TypPrzedmiotu") == "Bron"
end

-- slot zbroi przedmiotu (atrybut SlotEkwipunku, np. "Gloves" = slot Slot_Gloves)
function M.armorSlotOf(tool)
	local s = tool and tool:GetAttribute("SlotEkwipunku")
	return typeof(s) == "string" and s or nil
end

-- broń i zbroja to ekwipunek: nie trafia na pasek podręczny
function M.isEquipment(tool)
	return M.isWeapon(tool) or M.armorSlotOf(tool) ~= nil
end

local function humanoid()
	local ch = player.Character
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

function M.where(tool)
	if M.weapon == tool then return "bron" end
	for k, t in pairs(M.armor) do
		if t == tool then return "zbroja", k end
	end
	for i = 1, M.HOTBAR do
		if M.hotbar[i] == tool then return "hotbar", i end
	end
	if M.grid[tool] then return "plecak", M.grid[tool] end
	return nil
end

local function overlaps(x, y, w, h, ox, oy, ow, oh)
	return x < ox + ow and ox < x + w and y < oy + oh and oy < y + h
end

function M.canPlace(tool, x, y)
	local w, h = M.size(tool)
	if x < 1 or y < 1 or x + w - 1 > M.COLS or y + h - 1 > M.ROWS then return false end
	for other, p in pairs(M.grid) do
		if other ~= tool then
			local ow, oh = M.size(other)
			if overlaps(x, y, w, h, p.X, p.Y, ow, oh) then return false end
		end
	end
	return true
end

function M.findFree(tool)
	for y = 1, M.ROWS do
		for x = 1, M.COLS do
			if M.canPlace(tool, x, y) then return x, y end
		end
	end
	return nil
end

local function unequipIfHeld(tool)
	local ch = player.Character
	if ch and tool.Parent == ch then
		local hum = ch:FindFirstChildOfClass("Humanoid")
		if hum then hum:UnequipTools() end
	end
end

function M.placeGrid(tool, x, y)
	if not M.canPlace(tool, x, y) then return false end
	detach(tool)
	M.grid[tool] = Vector2.new(x, y)
	unequipIfHeld(tool)
	fire()
	return true
end

function M.placeHotbar(tool, slot)
	if slot < 1 or slot > M.HOTBAR then return false end
	if M.isEquipment(tool) then return false end -- broń i zbroja tylko w plecaku / slotach ekwipunku
	local other = M.hotbar[slot]
	if other == tool then return true end
	local kind, pos = M.where(tool)
	detach(tool)
	if other then
		M.hotbar[slot] = nil
		if kind == "hotbar" then
			M.hotbar[pos] = other
		else
			local px, py
			if kind == "plecak" and M.canPlace(other, pos.X, pos.Y) then
				px, py = pos.X, pos.Y
			else
				px, py = M.findFree(other)
			end
			if not px then
				M.hotbar[slot] = other
				if kind == "plecak" then M.grid[tool] = pos end
				return false
			end
			M.grid[other] = Vector2.new(px, py)
			unequipIfHeld(other)
		end
	end
	M.hotbar[slot] = tool
	if kind == "bron" then unequipIfHeld(tool) end
	fire()
	return true
end

-- załóż zbroję (np. rękawice) do jej slotu w ekwipunku
function M.equipArmor(tool, slot)
	if M.armorSlotOf(tool) ~= slot or not M.owned(tool) then return false end
	if M.armor[slot] == tool then return true end
	local kind, pos = M.where(tool)
	local old = M.armor[slot]
	detach(tool)
	if old then
		M.armor[slot] = nil
		if kind == "plecak" and M.canPlace(old, pos.X, pos.Y) then
			M.grid[old] = pos
		else
			local x, y = M.findFree(old)
			if not x then
				M.armor[slot] = old
				if kind == "plecak" then M.grid[tool] = pos end
				return false
			end
			M.grid[old] = Vector2.new(x, y)
		end
	end
	M.armor[slot] = tool
	unequipIfHeld(tool)
	fire()
	return true
end

-- załóż broń do slotu broni: postać trzyma ją cały czas, dopóki nie zostanie zdjęta
function M.equipWeapon(tool)
	if not M.isWeapon(tool) or not M.owned(tool) then return false end
	if M.weapon == tool then return true end
	local kind, pos = M.where(tool)
	local old = M.weapon
	detach(tool)
	if old then
		-- poprzednia broń idzie tam, skąd przyszła nowa (albo w wolne miejsce)
		M.weapon = nil
		if kind == "hotbar" and not M.hotbar[pos] then
			M.hotbar[pos] = old
		elseif kind == "plecak" and M.canPlace(old, pos.X, pos.Y) then
			M.grid[old] = pos
		else
			local x, y = M.findFree(old)
			if x then
				M.grid[old] = Vector2.new(x, y)
			else
				M.weapon = old
				if kind == "plecak" then M.grid[tool] = pos end
				return false
			end
		end
	end
	M.weapon = tool
	local hum = humanoid()
	if hum and hum.Health > 0 then hum:EquipTool(tool) end
	fire()
	return true
end

local function reservedSlot(i, except)
	local bp = player:FindFirstChildOfClass("Backpack")
	local ch = player.Character
	for _, c in ipairs({ bp, ch }) do
		if c then
			for _, t in ipairs(c:GetChildren()) do
				if t ~= except and t:IsA("Tool") and t:GetAttribute("HotbarSlot") == i then return true end
			end
		end
	end
	return false
end

function M.addNew(tool)
	if not tool:IsA("Tool") or M.where(tool) then return end
	-- wyjęty ze skrzyni: połóż tam, gdzie gracz go upuścił
	local p = M.pending[tool]
	M.pending[tool] = nil
	if p then
		if p.kind == "zbroja" and not M.armor[p.slot] and M.armorSlotOf(tool) == p.slot then
			M.armor[p.slot] = tool
			fire()
			return
		elseif p.kind == "bron" and not M.weapon then
			M.weapon = tool
			fire()
			task.defer(function()
				local hum = humanoid()
				if M.weapon == tool and hum and hum.Health > 0 then hum:EquipTool(tool) end
			end)
			return
		elseif p.kind == "hotbar" and not M.hotbar[p.slot] then
			M.hotbar[p.slot] = tool
			fire()
			return
		elseif p.kind == "plecak" and M.canPlace(tool, p.x, p.y) then
			M.grid[tool] = Vector2.new(p.x, p.y)
			fire()
			return
		end
	end
	if M.isEquipment(tool) then
		local gx, gy = M.findFree(tool)
		if gx then
			M.grid[tool] = Vector2.new(gx, gy)
			fire()
		end
		return
	end
	local want = tool:GetAttribute("HotbarSlot")
	if typeof(want) == "number" and want >= 1 and want <= M.HOTBAR and not M.hotbar[want] then
		M.hotbar[want] = tool
		fire()
		return
	end
	for i = 1, M.HOTBAR do
		if not M.hotbar[i] and not reservedSlot(i, tool) then
			M.hotbar[i] = tool
			fire()
			return
		end
	end
	local x, y = M.findFree(tool)
	if x then
		M.grid[tool] = Vector2.new(x, y)
		fire()
	end
end

function M.prune()
	local dirty = false
	for i = 1, M.HOTBAR do
		if M.hotbar[i] and not M.owned(M.hotbar[i]) then M.hotbar[i] = nil dirty = true end
	end
	for t in pairs(M.grid) do
		if not M.owned(t) then M.grid[t] = nil dirty = true end
	end
	if M.weapon and not M.owned(M.weapon) then M.weapon = nil dirty = true end
	for k, t in pairs(M.armor) do
		if not M.owned(t) then M.armor[k] = nil dirty = true end
	end
	if dirty then fire() end
end

local watched = {}
local function watch(container)
	if not container or watched[container] then return end
	watched[container] = true
	for _, t in ipairs(container:GetChildren()) do M.addNew(t) end
	container.ChildAdded:Connect(function(t) M.addNew(t) end)
	container.ChildRemoved:Connect(function() task.defer(M.prune) end)
	container.AncestryChanged:Connect(function(_, parent)
		if not parent then watched[container] = nil task.defer(M.prune) end
	end)
end
watch(player:FindFirstChildOfClass("Backpack"))
player.ChildAdded:Connect(function(c) if c:IsA("Backpack") then watch(c) end end)
local function keepWeapon(ch)
	-- broń w ręce tylko ze slotu broni: każda inna od razu wraca do plecaka
	ch.ChildAdded:Connect(function(t)
		if t:IsA("Tool") and M.isEquipment(t) and t ~= M.weapon then
			task.defer(function()
				local hum = ch:FindFirstChildOfClass("Humanoid")
				if t.Parent == ch and t ~= M.weapon and hum then hum:UnequipTools() end
			end)
		end
	end)
	ch.ChildRemoved:Connect(function(t)
		if t ~= M.weapon then return end
		task.defer(function()
			local hum = ch:FindFirstChildOfClass("Humanoid")
			if M.weapon == t and M.owned(t) and t.Parent ~= ch and hum and hum.Health > 0 then
				hum:EquipTool(t)
			end
		end)
	end)
end
if player.Character then watch(player.Character) keepWeapon(player.Character) end
player.CharacterAdded:Connect(function(ch) watch(ch) keepWeapon(ch) end)

---------------------------------------------------------------- skrzynie
-- wymiary siatki skrzyni: atrybuty KolumnySkrzyni / WierszeSkrzyni (domyślnie jak plecak 6x9)
function M.chestDims(chest)
	local c = chest and chest:GetAttribute("KolumnySkrzyni")
	local r = chest and chest:GetAttribute("WierszeSkrzyni")
	return (typeof(c) == "number" and c or M.COLS), (typeof(r) == "number" and r or M.ROWS)
end

-- id zawartości; skrytka "Osobista" ma osobną zawartość dla każdego gracza
function M.chestId(chest)
	if chest:GetAttribute("Osobista") then
		return "Skrytka_" .. game:GetService("Players").LocalPlayer.UserId
	end
	return chest:GetAttribute("SkrzyniaId")
end

function M.chestFolder(chest)
	if not chest then return nil end
	local root = RS:FindFirstChild("Skrzynie")
	local id = M.chestId(chest)
	return root and id and root:FindFirstChild(id) or nil
end

function M.inChest(tool)
	local root = RS:FindFirstChild("Skrzynie")
	return root ~= nil and tool.Parent ~= nil and tool.Parent.Parent == root
end

function M.chestCanPlace(chest, tool, x, y)
	local folder = M.chestFolder(chest)
	if not folder then return false end
	local w, h = M.chestSize(tool)
	local cols, rows = M.chestDims(chest)
	if x < 1 or y < 1 or x + w - 1 > cols or y + h - 1 > rows then return false end
	for _, other in ipairs(folder:GetChildren()) do
		if other ~= tool and other:IsA("Tool") then
			local ox, oy = other:GetAttribute("SkrzyniaX"), other:GetAttribute("SkrzyniaY")
			if ox and oy then
				local ow, oh = M.chestSize(other)
				if overlaps(x, y, w, h, ox, oy, ow, oh) then return false end
			end
		end
	end
	return true
end

---------------------------------------------------------------- przeciąganie
local function mouseAbs(input)
	if input and input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	local inset = GuiService:GetGuiInset()
	return UIS:GetMouseLocation() - Vector2.new(0, inset.Y)
end

local function inside(p, obj)
	if not obj then return false end
	local a, s = obj.AbsolutePosition, obj.AbsoluteSize
	return p.X >= a.X and p.Y >= a.Y and p.X <= a.X + s.X and p.Y <= a.Y + s.Y
end

local function visibleChain(obj)
	while obj and obj:IsA("GuiObject") do
		if not obj.Visible then return false end
		obj = obj.Parent
	end
	if obj and obj:IsA("LayerCollector") then return obj.Enabled end
	return true
end

local function pgui() return player:FindFirstChildOfClass("PlayerGui") end

local function hotbarSlots()
	local pg = pgui()
	local bar = pg and pg:FindFirstChild("HotbarGui") and pg.HotbarGui:FindFirstChild("Bar")
	if not bar then return {} end
	local t = {}
	for i = 1, M.HOTBAR do t[i] = bar:FindFirstChild("Slot" .. i) end
	return t
end

local function backpackGrid()
	local pg = pgui()
	local inv = pg and pg:FindFirstChild("InventoryGui")
	local g = inv and inv:FindFirstChild("Window") and inv.Window:FindFirstChild("Backpack")
	g = g and g:FindFirstChild("Content") and g.Content:FindFirstChild("Grid")
	if g and visibleChain(g) then return g end
	return nil
end
M.backpackGrid = backpackGrid

local function weaponSlot()
	local pg = pgui()
	local inv = pg and pg:FindFirstChild("InventoryGui")
	local eq = inv and inv:FindFirstChild("Window") and inv.Window:FindFirstChild("Equipment")
	local s = eq and eq:FindFirstChild("Content") and eq.Content:FindFirstChild("Slot_Weapon")
	if s and visibleChain(s) then return s end
	return nil
end
M.weaponSlot = weaponSlot

local function armorSlots()
	local pg = pgui()
	local inv = pg and pg:FindFirstChild("InventoryGui")
	local eq = inv and inv:FindFirstChild("Window") and inv.Window:FindFirstChild("Equipment")
	local c = eq and eq:FindFirstChild("Content")
	local t = {}
	if c and visibleChain(c) then
		for _, s in ipairs(c:GetChildren()) do
			if s:IsA("GuiObject") and s.Name:sub(1, 5) == "Slot_" and s.Name ~= "Slot_Weapon" then
				t[s.Name:sub(6)] = s
			end
		end
	end
	return t
end

local function chestGrid()
	if not M.openChest then return nil end
	local pg = pgui()
	local cg = pg and pg:FindFirstChild(M.openChest:GetAttribute("OknoSkrzyni") or "ChestGui")
	local g = cg and cg:FindFirstChild("Window") and cg.Window:FindFirstChild("Grid")
	if g and visibleChain(g) then return g end
	return nil
end

local dragGui, ghost, ghostText, preview
local function ensureDragGui()
	local pg = pgui()
	if dragGui and dragGui.Parent == pg then return end
	dragGui = Instance.new("ScreenGui")
	dragGui.Name = "PrzeciaganieGui"
	dragGui.IgnoreGuiInset = true
	dragGui.ResetOnSpawn = false
	dragGui.DisplayOrder = 50
	preview = Instance.new("Frame")
	preview.Name = "Podglad"
	preview.BorderSizePixel = 0
	preview.BackgroundTransparency = 0.6
	preview.Visible = false
	preview.Parent = dragGui
	local st = Instance.new("UIStroke") st.Thickness = 2 st.Parent = preview
	ghost = Instance.new("ImageLabel")
	ghost.Name = "Duch"
	ghost.BackgroundTransparency = 1
	ghost.ScaleType = Enum.ScaleType.Fit
	ghost.ImageTransparency = 0.15
	ghost.ZIndex = 2
	ghost.Visible = false
	ghost.Parent = dragGui
	ghostText = Instance.new("TextLabel")
	ghostText.BackgroundTransparency = 1
	ghostText.Size = UDim2.fromScale(1, 1)
	ghostText.TextScaled = true
	ghostText.TextColor3 = Color3.fromRGB(240, 226, 180)
	ghostText.Font = Enum.Font.Fantasy
	ghostText.Parent = ghost
	dragGui.Parent = pg
end

local function setAbs(obj, absPos, absSize)
	local o = dragGui.AbsolutePosition
	obj.Position = UDim2.fromOffset(absPos.X - o.X, absPos.Y - o.Y)
	obj.Size = UDim2.fromOffset(absSize.X, absSize.Y)
end

local function chestSlot(g, x, y, cols)
	return g:FindFirstChild("Slot" .. ((y - 1) * (cols or M.COLS) + x))
end

-- dokąd upuścić: { kind = "hotbar" | "plecak" | "skrzynia", ... , ok, pos, size } albo nil
local function resolveTarget(tool, p)
	local fromChest = M.inChest(tool)
	local w, h = M.size(tool)
	for i, s in pairs(hotbarSlots()) do
		if s and inside(p, s) and visibleChain(s) then
			local ok = not M.isEquipment(tool) and not (fromChest and M.hotbar[i] ~= nil)
			return { kind = "hotbar", slot = i, pos = s.AbsolutePosition, size = s.AbsoluteSize, ok = ok }
		end
	end
	local ws = weaponSlot()
	if ws and inside(p, ws) then
		local ok = M.isWeapon(tool) and not (fromChest and M.weapon ~= nil)
		return { kind = "bron", ok = ok, pos = ws.AbsolutePosition, size = ws.AbsoluteSize }
	end
	for slotName, s in pairs(armorSlots()) do
		if inside(p, s) then
			local ok = M.armorSlotOf(tool) == slotName and not (fromChest and M.armor[slotName] ~= nil)
			return { kind = "zbroja", slot = slotName, ok = ok, pos = s.AbsolutePosition, size = s.AbsoluteSize }
		end
	end
	local cg = chestGrid()
	if cg then
		local cols, rows = M.chestDims(M.openChest)
		local s1, s2, s7 = chestSlot(cg, 1, 1, cols), chestSlot(cg, 2, 1, cols), chestSlot(cg, 1, 2, cols)
		local pitchX = s2.AbsolutePosition.X - s1.AbsolutePosition.X
		local pitchY = s7.AbsolutePosition.Y - s1.AbsolutePosition.Y
		local a = s1.AbsolutePosition
		local last = chestSlot(cg, cols, rows, cols)
		local b = last.AbsolutePosition + last.AbsoluteSize
		if p.X >= a.X - pitchX and p.Y >= a.Y - pitchY and p.X <= b.X + pitchX and p.Y <= b.Y + pitchY then
			local w, h = M.chestSize(tool)
			local tl = p - Vector2.new(w * pitchX / 2, h * pitchY / 2) - a
			local x = math.floor(tl.X / pitchX + 0.5) + 1
			local y = math.floor(tl.Y / pitchY + 0.5) + 1
			local ok = M.chestCanPlace(M.openChest, tool, x, y)
			local gapX, gapY = pitchX - s1.AbsoluteSize.X, pitchY - s1.AbsoluteSize.Y
			return { kind = "skrzynia", x = x, y = y, ok = ok,
				pos = a + Vector2.new((x - 1) * pitchX, (y - 1) * pitchY),
				size = Vector2.new(w * pitchX - gapX, h * pitchY - gapY) }
		end
	end
	local g = backpackGrid()
	if g then
		local k = g.AbsoluteSize.X / (M.COLS * M.PITCH - (M.PITCH - M.CELL))
		local pitch, cell = M.PITCH * k, M.CELL * k
		local a = g.AbsolutePosition
		if p.X >= a.X - pitch and p.Y >= a.Y - pitch and p.X <= a.X + g.AbsoluteSize.X + pitch and p.Y <= a.Y + g.AbsoluteSize.Y + pitch then
			local tl = p - Vector2.new(w * pitch / 2, h * pitch / 2) - a
			local x = math.floor(tl.X / pitch + 0.5) + 1
			local y = math.floor(tl.Y / pitch + 0.5) + 1
			return { kind = "plecak", x = x, y = y, ok = M.canPlace(tool, x, y),
				pos = a + Vector2.new((x - 1) * pitch, (y - 1) * pitch),
				size = Vector2.new(w * pitch - (pitch - cell), h * pitch - (pitch - cell)) }
		end
	end
	return nil
end

local function ghostSize(tool)
	local w, h = M.size(tool)
	local g = backpackGrid()
	local pitch = 36
	if g then pitch = M.PITCH * g.AbsoluteSize.X / (M.COLS * M.PITCH - (M.PITCH - M.CELL)) end
	return Vector2.new(w * pitch, h * pitch)
end

local function applyDrop(tool, t)
	local fromChest = M.inChest(tool)
	if t.kind == "bron" then
		if fromChest then
			if not M.openChest then return end
			M.pending[tool] = { kind = "bron" }
			local ok = chestRemote:InvokeServer("Wyjmij", M.openChest, tool)
			if not ok then M.pending[tool] = nil end
		else
			M.equipWeapon(tool)
		end
		return
	end
	if t.kind == "zbroja" then
		if fromChest then
			if not M.openChest then return end
			M.pending[tool] = { kind = "zbroja", slot = t.slot }
			local ok = chestRemote:InvokeServer("Wyjmij", M.openChest, tool)
			if not ok then M.pending[tool] = nil end
		else
			M.equipArmor(tool, t.slot)
		end
		return
	end
	if t.kind == "skrzynia" then
		local chest = M.openChest
		if not chest then return end
		if M.weapon == tool then M.weapon = nil end
		for k, a in pairs(M.armor) do if a == tool then M.armor[k] = nil end end
		if fromChest then
			chestRemote:InvokeServer("Przesun", chest, tool, t.x, t.y)
		else
			unequipIfHeld(tool)
			chestRemote:InvokeServer("Wloz", chest, tool, t.x, t.y)
		end
	elseif fromChest then
		local chest = M.openChest
		if not chest then return end
		if t.kind == "hotbar" then
			M.pending[tool] = { kind = "hotbar", slot = t.slot }
		else
			M.pending[tool] = { kind = "plecak", x = t.x, y = t.y }
		end
		local ok = chestRemote:InvokeServer("Wyjmij", chest, tool)
		if not ok then M.pending[tool] = nil end
	elseif t.kind == "hotbar" then
		M.placeHotbar(tool, t.slot)
	else
		M.placeGrid(tool, t.x, t.y)
	end
end

local function startDrag(tool, input)
	ensureDragGui()
	M.dragging = tool
	ghost.Image = tool.TextureId
	ghostText.Text = tool.TextureId == "" and tool.Name or ""
	ghost.Visible = true
	fire()
	local gsize = ghostSize(tool)
	local function update()
		local p = mouseAbs(input)
		setAbs(ghost, p - gsize / 2, gsize)
		local t = resolveTarget(tool, p)
		if t then
			preview.Visible = true
			setAbs(preview, t.pos, t.size)
			local col = t.ok and Color3.fromRGB(90, 200, 90) or Color3.fromRGB(220, 60, 60)
			preview.BackgroundColor3 = col
			preview.UIStroke.Color = col
		else
			preview.Visible = false
		end
	end
	update()
	local conn = RunService.RenderStepped:Connect(update)
	return function()
		conn:Disconnect()
		local t = resolveTarget(tool, mouseAbs(input))
		ghost.Visible = false
		preview.Visible = false
		M.dragging = nil
		fire()
		if t and t.ok then applyDrop(tool, t) end
		fire()
	end
end

-- wciśnięcie na przedmiocie: klik (bez ruchu) albo przeciąganie (ruch > 6 px)
local pressActive = false
local lastDragEnd = 0
-- podwójne kliknięcie: przedmiot pasujący do slotu ekwipunku od razu się zakłada
local ostatnieKlikniecie = { tool = nil, czas = 0 }
local function szybkieZalozenie(tool)
	-- otwarta skrzynia / sakiewka / skrytka: podwójne kliknięcie przenosi przedmiot między nią a plecakiem
	if M.openChest and M.openChest.Parent then
		if M.inChest(tool) then
			local x, y = M.findFree(tool)
			if not x then return end
			M.pending[tool] = { kind = "plecak", x = x, y = y }
			local ok = chestRemote:InvokeServer("Wyjmij", M.openChest, tool)
			if not ok then M.pending[tool] = nil end
		else
			local cols, rows = M.chestDims(M.openChest)
			for y = 1, rows do
				for x = 1, cols do
					if M.chestCanPlace(M.openChest, tool, x, y) then
						applyDrop(tool, { kind = "skrzynia", x = x, y = y })
						return
					end
				end
			end
		end
		return
	end
	-- założony przedmiot: podwójne kliknięcie zdejmuje go do plecaka (jeśli jest miejsce)
	local zalozony = M.weapon == tool
	for _, t in pairs(M.armor) do if t == tool then zalozony = true end end
	if zalozony then
		local x, y = M.findFree(tool)
		if x then M.placeGrid(tool, x, y) end
		return
	end
	local fromChest = M.inChest(tool)
	if M.isWeapon(tool) then
		if M.weapon == tool or (fromChest and M.weapon ~= nil) then return end
		applyDrop(tool, { kind = "bron" })
	else
		local slot = M.armorSlotOf(tool)
		if not slot or M.armor[slot] == tool or (fromChest and M.armor[slot] ~= nil) then return end
		applyDrop(tool, { kind = "zbroja", slot = slot })
	end
end

function M.beginPress(tool, input, onClick)
	if not tool or M.dragging or pressActive then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	pressActive = true
	local start = mouseAbs(input)
	local finish = nil
	local moveConn, endConn
	moveConn = UIS.InputChanged:Connect(function(i)
		if finish or M.dragging then return end
		if i.UserInputType == Enum.UserInputType.MouseMovement or i == input then
			if (mouseAbs(input) - start).Magnitude > 6 then
				finish = startDrag(tool, input)
			end
		end
	end)
	endConn = UIS.InputEnded:Connect(function(i)
		if i == input or i.UserInputType == Enum.UserInputType.MouseButton1 then
			moveConn:Disconnect()
			endConn:Disconnect()
			pressActive = false
			if finish then
				finish()
				lastDragEnd = os.clock()
			elseif os.clock() - lastDragEnd > 0.3 then
				local teraz = os.clock()
				if input.UserInputType == Enum.UserInputType.MouseButton1
					and ostatnieKlikniecie.tool == tool and teraz - ostatnieKlikniecie.czas < 0.35 then
					ostatnieKlikniecie.tool = nil
					szybkieZalozenie(tool)
				else
					ostatnieKlikniecie.tool, ostatnieKlikniecie.czas = tool, teraz
					if onClick then onClick() end
				end
			end
		end
	end)
end

return M

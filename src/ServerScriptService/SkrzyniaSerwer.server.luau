-- Przechowywanie przedmiotów w skrzyniach (serwer).
-- Zawartość skrzyni: ReplicatedStorage.Skrzynie.<SkrzyniaId>, pozycja przedmiotu w atrybutach SkrzyniaX / SkrzyniaY.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")

local remote = RS:WaitForChild("SkrzyniaAkcja")
local root = RS:FindFirstChild("Skrzynie") or Instance.new("Folder")
root.Name = "Skrzynie"
root.Parent = RS

local COLS, ROWS = 6, 9
local EXTRA_REACH = 8 -- zapas ponad zasięg podpowiedzi E

local function size(tool)
	local s = tool:GetAttribute("RozmiarSkrzynia")
	if typeof(s) ~= "Vector2" then s = tool:GetAttribute("RozmiarPlecak") end
	if typeof(s) == "Vector2" then
		return math.max(1, math.floor(s.X)), math.max(1, math.floor(s.Y))
	end
	return 1, 1
end

-- wymiary siatki: atrybuty KolumnySkrzyni / WierszeSkrzyni (domyślnie 6x9)
local function dims(chest)
	local c, r = chest:GetAttribute("KolumnySkrzyni"), chest:GetAttribute("WierszeSkrzyni")
	return (typeof(c) == "number" and c or COLS), (typeof(r) == "number" and r or ROWS)
end

---------------------------------------------------------------- skrytka depozytowa (osobna dla gracza, zapisywana)
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local storeOk, store = pcall(function() return DataStoreService:GetDataStore("Skrytki_v1") end)
if not storeOk then store = nil end
local wczytane = {}   -- [userId] = true po udanym wczytaniu (bez tego nie zapisujemy, żeby nie skasować danych)
local doZapisu = {}   -- [userId] = true, gdy zawartość się zmieniła

local function idSkrytki(userId) return "Skrytka_" .. userId end

-- wzór przedmiotu po nazwie (StarterPack albo ServerStorage.Przedmioty)
local function wzorPrzedmiotu(nazwa)
	local sp = game:GetService("StarterPack"):FindFirstChild(nazwa)
	if sp and sp:IsA("Tool") then return sp end
	local lib = game:GetService("ServerStorage"):FindFirstChild("Przedmioty")
	local t = lib and lib:FindFirstChild(nazwa, true)
	if t and t:IsA("Tool") then return t end
	return nil
end

local function folderSkrytki(player)
	local id = idSkrytki(player.UserId)
	local f = root:FindFirstChild(id)
	if not f then
		f = Instance.new("Folder")
		f.Name = id
		f.Parent = root
		local function zmiana() doZapisu[player.UserId] = true end
		f.ChildAdded:Connect(function(t)
			zmiana()
			t.AttributeChanged:Connect(zmiana)
		end)
		f.ChildRemoved:Connect(zmiana)
	end
	return f
end

local function zapiszSkrytke(player)
	local uid = player.UserId
	if not store or not wczytane[uid] then return end
	local f = root:FindFirstChild(idSkrytki(uid))
	if not f then return end
	local dane = {}
	for _, t in ipairs(f:GetChildren()) do
		if t:IsA("Tool") then
			table.insert(dane, { n = t.Name, x = t:GetAttribute("SkrzyniaX"), y = t:GetAttribute("SkrzyniaY") })
		end
	end
	local ok, err = pcall(function() store:SetAsync("gracz_" .. uid, dane) end)
	if ok then doZapisu[uid] = nil else warn("Skrytka: zapis nieudany: " .. tostring(err)) end
end

local function wczytajSkrytke(player)
	local f = folderSkrytki(player)
	if not store then return end
	local ok, dane = pcall(function() return store:GetAsync("gracz_" .. player.UserId) end)
	if not ok then warn("Skrytka: wczytanie nieudane: " .. tostring(dane)) return end
	for _, d in ipairs(dane or {}) do
		local wzor = typeof(d) == "table" and wzorPrzedmiotu(d.n)
		if wzor then
			local t = wzor:Clone()
			t:SetAttribute("SkrzyniaX", d.x)
			t:SetAttribute("SkrzyniaY", d.y)
			t.Parent = f
		end
	end
	wczytane[player.UserId] = true
	doZapisu[player.UserId] = nil
end

Players.PlayerAdded:Connect(wczytajSkrytke)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(wczytajSkrytke, p) end
Players.PlayerRemoving:Connect(function(player)
	zapiszSkrytke(player)
	local f = root:FindFirstChild(idSkrytki(player.UserId))
	if f then f:Destroy() end
	wczytane[player.UserId] = nil
	doZapisu[player.UserId] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do zapiszSkrytke(p) end
end)
task.spawn(function()
	while true do
		task.wait(20)
		for _, p in ipairs(Players:GetPlayers()) do
			if doZapisu[p.UserId] then task.spawn(zapiszSkrytke, p) end
		end
	end
end)

local function folderFor(chest, player)
	if chest:GetAttribute("Osobista") then
		return player and folderSkrytki(player) or nil
	end
	local id = chest:GetAttribute("SkrzyniaId")
	if typeof(id) ~= "string" or id == "" then
		id = chest.Name .. "_" .. game:GetService("HttpService"):GenerateGUID(false):gsub("%W", "")
		chest:SetAttribute("SkrzyniaId", id)
	end
	local f = root:FindFirstChild(id)
	if not f then
		f = Instance.new("Folder")
		f.Name = id
		f.Parent = root
	end
	return f
end

local function canPlace(chest, folder, tool, x, y)
	local w, h = size(tool)
	local cols, rows = dims(chest)
	if x < 1 or y < 1 or x + w - 1 > cols or y + h - 1 > rows then return false end
	for _, other in ipairs(folder:GetChildren()) do
		if other ~= tool and other:IsA("Tool") then
			local ox, oy = other:GetAttribute("SkrzyniaX"), other:GetAttribute("SkrzyniaY")
			if ox and oy then
				local ow, oh = size(other)
				if x < ox + ow and ox < x + w and y < oy + oh and oy < y + h then return false end
			end
		end
	end
	return true
end

local function near(player, chest)
	local ch = player.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	local prompt = chest:FindFirstChildWhichIsA("ProximityPrompt", true)
	local pos = chest:GetPivot().Position
	if prompt and prompt.Parent:IsA("Attachment") then pos = prompt.Parent.WorldPosition
	elseif prompt and prompt.Parent:IsA("BasePart") then pos = prompt.Parent.Position end
	local reach = (prompt and prompt.MaxActivationDistance or 10) + EXTRA_REACH
	return (hrp.Position - pos).Magnitude <= reach
end

local function ownsTool(player, tool)
	return typeof(tool) == "Instance" and tool:IsA("Tool")
		and (tool.Parent == player:FindFirstChildOfClass("Backpack") or (player.Character ~= nil and tool.Parent == player.Character))
end

local function przygotuj(chest) if not chest:GetAttribute("Osobista") then folderFor(chest) end end
for _, chest in ipairs(CS:GetTagged("Skrzynia")) do przygotuj(chest) end
CS:GetInstanceAddedSignal("Skrzynia"):Connect(przygotuj)

remote.OnServerInvoke = function(player, action, chest, tool, x, y)
	if typeof(chest) ~= "Instance" or not CS:HasTag(chest, "Skrzynia") then return false end
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then return false end
	local wlasciciel = chest:GetAttribute("WlascicielId")
	if wlasciciel and wlasciciel ~= player.UserId then return false end -- łup tylko dla zabójcy
	if not near(player, chest) then return false end
	local folder = folderFor(chest, player)
	if not folder then return false end

	if action == "Wloz" or action == "Przesun" then
		if typeof(x) ~= "number" or typeof(y) ~= "number" then return false end
		x, y = math.floor(x), math.floor(y)
		if action == "Wloz" and not ownsTool(player, tool) then return false end
		if action == "Przesun" and tool.Parent ~= folder then return false end
		if not canPlace(chest, folder, tool, x, y) then return false end
		tool:SetAttribute("SkrzyniaX", x)
		tool:SetAttribute("SkrzyniaY", y)
		if tool.Parent ~= folder then tool.Parent = folder end
		return true
	elseif action == "Wyjmij" then
		if tool.Parent ~= folder then return false end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not backpack then return false end
		tool:SetAttribute("SkrzyniaX", nil)
		tool:SetAttribute("SkrzyniaY", nil)
		tool.Parent = backpack
		return true
	end
	return false
end

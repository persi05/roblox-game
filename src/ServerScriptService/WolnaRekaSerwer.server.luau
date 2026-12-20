-- Wolna ręka: przedmiot ze slotu pod mieczem (ikonka tarczy, SlotEkwipunku = "Shield", np. zwój)
-- widać w lewej ręce postaci. Ekwipunek (EkwipunekKlient) żyje po stronie gracza, więc klient
-- (WolnaRekaKlient) zgłasza tu, co leży w tym slocie. Serwer sprawdza, czy gracz ma ten przedmiot,
-- i dokleja do LeftHand jego kopię, samą w sobie bez działania (widzą ją wszyscy gracze).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local SLOT = "Shield"
local NAZWA_WIDOKU = "WolnaRekaWidok"

local ev = Instance.new("RemoteEvent")
ev.Name = "WolnaRekaZdarzenie"
ev.Parent = RS

local zalozone = {} -- [Player] = Tool
local pilnuj = {} -- [Player] = połączenie sprawdzające, czy przedmiot dalej należy do gracza
local ostatnio = {} -- [Player] = os.clock() ostatniego zgłoszenia

local function nalezy(player, tool)
	local bp = player:FindFirstChildOfClass("Backpack")
	local ch = player.Character
	return (bp ~= nil and tool:IsDescendantOf(bp)) or (ch ~= nil and tool:IsDescendantOf(ch))
end

local function zdejmijWidok(player)
	local ch = player.Character
	local w = ch and ch:FindFirstChild(NAZWA_WIDOKU)
	if w then w:Destroy() end
end

local function pokaz(player)
	zdejmijWidok(player)
	local tool = zalozone[player]
	local ch = player.Character
	local reka = ch and ch:FindFirstChild("LeftHand")
	if not (tool and reka and tool:FindFirstChild("Handle")) then return end
	-- kopia samego wyglądu: bez skryptów, kolizji, dotyku i masy
	local kopia = tool:Clone()
	local model = Instance.new("Model")
	model.Name = NAZWA_WIDOKU
	for _, c in kopia:GetChildren() do c.Parent = model end
	kopia:Destroy()
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("TouchTransmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
	local handle = model:FindFirstChild("Handle")
	local chwyt = reka:FindFirstChild("LeftGripAttachment")
	local weld = Instance.new("Weld")
	weld.Name = "ChwytLewa"
	weld.Part0 = reka
	weld.Part1 = handle
	weld.C0 = chwyt and chwyt.CFrame or CFrame.new(0, -reka.Size.Y / 2, 0)
	weld.C1 = tool.Grip
	weld.Parent = handle
	model.PrimaryPart = handle
	model.Parent = ch
end

local function ustaw(player, tool)
	if pilnuj[player] then pilnuj[player]:Disconnect() pilnuj[player] = nil end
	zalozone[player] = tool
	if tool then
		pilnuj[player] = tool.AncestryChanged:Connect(function()
			if not nalezy(player, tool) then ustaw(player, nil) end
		end)
	end
	pokaz(player)
end

local function zastosuj(player, tool)
	if tool == nil then ustaw(player, nil) return end
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then return end
	if tool:GetAttribute("SlotEkwipunku") ~= SLOT or not nalezy(player, tool) then return end
	ustaw(player, tool)
end

local czeka = {} -- [Player] = { tool } zgłoszenie odłożone przez limit częstotliwości
ev.OnServerEvent:Connect(function(player, tool)
	-- limit 10 zgłoszeń/s; nadmiarowe nie przepadają: ostatnie wykona się po odczekaniu
	local teraz = os.clock()
	local odstep = 0.1 - (teraz - (ostatnio[player] or 0))
	if odstep <= 0 then
		ostatnio[player] = teraz
		zastosuj(player, tool)
		return
	end
	local jestJuz = czeka[player] ~= nil
	czeka[player] = { tool }
	if jestJuz then return end
	task.delay(odstep, function()
		local z = czeka[player]
		czeka[player] = nil
		if z and player.Parent then
			ostatnio[player] = os.clock()
			zastosuj(player, z[1])
		end
	end)
end)

local function nowyGracz(player)
	player.CharacterAdded:Connect(function(ch)
		ch:WaitForChild("LeftHand", 10)
		pokaz(player)
	end)
end
Players.PlayerAdded:Connect(nowyGracz)
for _, player in Players:GetPlayers() do nowyGracz(player) end

Players.PlayerRemoving:Connect(function(player)
	if pilnuj[player] then pilnuj[player]:Disconnect() end
	pilnuj[player], zalozone[player], ostatnio[player], czeka[player] = nil, nil, nil, nil
end)

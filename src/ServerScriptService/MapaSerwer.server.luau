-- Znaczniki ważnych miejsc na mapie lokacji (MapaController).
-- Przez StreamingEnabled gracz nie ma u siebie dalekich obiektów, więc serwer zbiera ich pozycje
-- do ReplicatedStorage.ZnacznikiMapy: jeden Configuration na miejsce, atrybuty Typ, Nazwa, Pozycja.
-- Źródła (tylko obiekty w Workspace):
--   tag "Skrzynia"      -> Typ "Skrzynia" albo "Skrytka" (atrybut Osobista); sakiewki z łupem pomijamy
--   tag "Teleport"      -> Typ "Teleport", nazwa z napisu na BillboardGui teleportu
--   tag "ZnacznikMapy"  -> dowolne miejsce: atrybuty Typ i Nazwa na obiekcie (np. przyszli NPC, sklep)
-- Atrybut MapaNazwa na obiekcie nadpisuje nazwę, MapaUkryj = true chowa go z mapy.
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")

local folder = RS:FindFirstChild("ZnacznikiMapy") or Instance.new("Folder")
folder.Name = "ZnacznikiMapy"
folder.Parent = RS

local wpisy = {} -- [Instance] = Configuration
local licznik = 0

local function pozycja(obj)
	if obj:IsA("BasePart") then return obj.Position end
	if obj:IsA("Model") then return obj:GetPivot().Position end
	return nil
end

-- teleport to część "Strefa" w modelu teleportu: model jest właściwym obiektem
local function obiektTeleportu(obj)
	local model = obj:FindFirstAncestorOfClass("Model")
	return model or obj
end

local function napisBillboardu(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("TextLabel") and d:FindFirstAncestorOfClass("BillboardGui") and d.Text ~= "" then
			return (d.Text:gsub("^Teleport:%s*", ""))
		end
	end
	return nil
end

local function opis(obj, tag)
	if obj:GetAttribute("MapaUkryj") then return nil end
	local nazwa = obj:GetAttribute("MapaNazwa")
	if tag == "Skrzynia" then
		if obj:GetAttribute("NazwaOkna") == "Sakiewka" then return nil end -- łup (LupSerwer), znika sam
		local typ = obj:GetAttribute("Osobista") and "Skrytka" or "Skrzynia"
		return typ, nazwa or obj:GetAttribute("NazwaOkna") or typ
	elseif tag == "Teleport" then
		local model = obiektTeleportu(obj)
		return "Teleport", nazwa or model:GetAttribute("MapaNazwa") or napisBillboardu(model) or model.Name
	elseif tag == "ZnacznikMapy" then
		return obj:GetAttribute("Typ") or "Miejsce", nazwa or obj:GetAttribute("Nazwa") or obj.Name
	end
	return nil
end

local function usun(obj)
	local w = wpisy[obj]
	if w then
		w:Destroy()
		wpisy[obj] = nil
	end
end

local function dodaj(obj, tag)
	if not obj:IsDescendantOf(workspace) then return end
	local typ, nazwa = opis(obj, tag)
	local pos = pozycja(obj)
	if not typ or not pos then return end
	local w = wpisy[obj]
	if not w then
		licznik += 1
		w = Instance.new("Configuration")
		w.Name = typ .. "_" .. licznik
		wpisy[obj] = w
	end
	w:SetAttribute("Typ", typ)
	w:SetAttribute("Nazwa", nazwa)
	w:SetAttribute("Pozycja", pos)
	w.Parent = folder
end

for _, tag in ipairs({ "Skrzynia", "Teleport", "ZnacznikMapy" }) do
	for _, obj in ipairs(CS:GetTagged(tag)) do dodaj(obj, tag) end
	CS:GetInstanceAddedSignal(tag):Connect(function(obj) dodaj(obj, tag) end)
	CS:GetInstanceRemovedSignal(tag):Connect(usun)
end

-- obiekt wyjęty z Workspace albo zniszczony
workspace.DescendantRemoving:Connect(function(obj)
	if wpisy[obj] then usun(obj) end
end)

---------------------------------------------------------------- układ okna mapy gracza
-- Klient (MapaController) wysyła położenie i wielkość okna mapy przez RemoteEvent MapaUklad
-- ({ x, y, s } jako ułamki ekranu). Zapis w DataStore przy wyjściu, przy wejściu trafia
-- do atrybutu gracza "MapaUklad" (JSON).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local ukladEv = RS:FindFirstChild("MapaUklad") or Instance.new("RemoteEvent")
ukladEv.Name = "MapaUklad"
ukladEv.Parent = RS

local ukladStore = nil
do
	local ok, ds = pcall(function() return DataStoreService:GetDataStore("UstawieniaMapy_v1") end)
	if ok then ukladStore = ds end
end
local uklady, zmienione, ostatniUklad = {}, {}, {}

local function kluczUkladu(player) return "gracz_" .. player.UserId end

local function liczba(v, min, max)
	if type(v) == "number" and v == v then return math.clamp(v, min, max) end
	return nil
end

local function poprawny(dane)
	if type(dane) ~= "table" then return nil end
	local s = liczba(dane.s, 0.2, 1)
	if not s then return nil end
	return { x = liczba(dane.x, 0, 1), y = liczba(dane.y, 0, 1), s = s }
end

local function wczytajUklad(player)
	if not ukladStore then return end
	local ok, dane = pcall(function() return ukladStore:GetAsync(kluczUkladu(player)) end)
	dane = ok and poprawny(dane)
	if dane and player.Parent and not zmienione[player] then
		uklady[player] = dane
		player:SetAttribute("MapaUklad", HttpService:JSONEncode(dane))
	end
end

local function zapiszUklad(player)
	local dane = uklady[player]
	if not (ukladStore and dane and zmienione[player]) then return end
	local ok, err = pcall(function()
		ukladStore:UpdateAsync(kluczUkladu(player), function() return dane end)
	end)
	if ok then zmienione[player] = nil else warn("Mapa: nie zapisano układu okna (" .. tostring(err) .. ")") end
end

ukladEv.OnServerEvent:Connect(function(player, dane)
	local teraz = os.clock()
	if ostatniUklad[player] and teraz - ostatniUklad[player] < 0.2 then return end
	ostatniUklad[player] = teraz
	dane = poprawny(dane)
	if not dane then return end
	uklady[player] = dane
	zmienione[player] = true
end)

Players.PlayerAdded:Connect(wczytajUklad)
for _, p in Players:GetPlayers() do task.spawn(wczytajUklad, p) end
Players.PlayerRemoving:Connect(function(player)
	zapiszUklad(player)
	uklady[player], zmienione[player], ostatniUklad[player] = nil, nil, nil
end)
game:BindToClose(function()
	for _, p in Players:GetPlayers() do task.spawn(zapiszUklad, p) end
	task.wait(2)
end)

-- rzadkie odświeżanie pozycji (np. skrzynia przesunięta skryptem)
while true do
	task.wait(10)
	for obj, w in pairs(wpisy) do
		local pos = obj.Parent and pozycja(obj)
		if pos and pos ~= w:GetAttribute("Pozycja") then w:SetAttribute("Pozycja", pos) end
	end
end

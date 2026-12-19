-- Łup: po zabiciu potwora na ziemi zostaje sakiewka (wzór: ServerStorage.SakiewkaLup).
-- Otworzyć ją może tylko zabójca. Znika po CZAS_ZYCIA sekundach albo od razu, gdy ktoś wyjmie z niej ostatni przedmiot.
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local CZAS_ZYCIA = 60
local wzor = game.ServerStorage:WaitForChild("SakiewkaLup")
local skrzynie = RS:WaitForChild("Skrzynie", 30)

local folderSakiewek = workspace:FindFirstChild("Lup") or Instance.new("Folder")
folderSakiewek.Name = "Lup"
folderSakiewek.Parent = workspace

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

local function formatCzasu(s)
	s = math.max(0, math.ceil(s))
	return string.format("%02d:%02d", s // 60, s % 60)
end

local function licznik(adornee)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Licznik"
	bb.Size = UDim2.fromOffset(90, 26)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 80
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
	t.TextSize = 18
	t.TextColor3 = Color3.fromRGB(240, 212, 150)
	t.Text = formatCzasu(CZAS_ZYCIA - 1)
	local st = Instance.new("UIStroke")
	st.Thickness = 1.6
	st.Color = Color3.fromRGB(20, 12, 6)
	st.Parent = t
	t.Parent = bb
	return bb, t
end

local function upusc(model)
	local zabojca = model:GetAttribute("Zabojca")
	model:SetAttribute("Zabojca", nil)
	if not zabojca then return end
	local pozycja = (model.PrimaryPart and model.PrimaryPart.Position) or model:GetPivot().Position

	-- ziemia pod potworem (bez potworów, graczy i innych sakiewek)
	local pomin = { folderSakiewek }
	for _, w in CS:GetTagged("Wrog") do table.insert(pomin, w) end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(pomin, p.Character) end end
	rp.FilterDescendantsInstances = pomin
	local hit = workspace:Raycast(pozycja + Vector3.new(0, 10, 0), Vector3.new(0, -60, 0), rp)
	local ziemia = hit and hit.Position or pozycja

	local s = wzor:Clone()
	local id = "Lup_" .. HttpService:GenerateGUID(false):gsub("-", "")
	s.Name = "Sakiewka"
	s:SetAttribute("SkrzyniaId", id)
	s:SetAttribute("NazwaOkna", "Sakiewka")
	s:SetAttribute("WlascicielId", zabojca)
	local koniec = workspace:GetServerTimeNow() + CZAS_ZYCIA
	s:SetAttribute("KoniecCzas", koniec)
	for _, p in s:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = true p.CanCollide = false end
	end
	-- postaw na ziemi, losowy obrót
	local cf, rozmiar = s:GetBoundingBox()
	local przesuniecie = s:GetPivot().Position.Y - (cf.Position.Y - rozmiar.Y / 2)
	s:PivotTo(CFrame.new(ziemia + Vector3.new(0, przesuniecie, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	local baza = s.PrimaryPart or s:FindFirstChildWhichIsA("BasePart", true)
	local bb, tekst = licznik(baza)
	bb.Parent = s
	s.Parent = folderSakiewek

	local folder = skrzynie and skrzynie:WaitForChild(id, 5)
	local bylyPrzedmioty = false
	local zniszczona = false
	local function zniszcz()
		if zniszczona then return end
		zniszczona = true
		s:Destroy()
		if folder then
			-- przedmioty, które zostały w środku, przepadają
			task.delay(1, function() if folder.Parent then folder:Destroy() end end)
		end
	end
	if folder then
		folder.ChildAdded:Connect(function() bylyPrzedmioty = true end)
		folder.ChildRemoved:Connect(function()
			if bylyPrzedmioty and #folder:GetChildren() == 0 then zniszcz() end
		end)
	end
	task.spawn(function()
		while not zniszczona and s.Parent do
			local zostalo = koniec - workspace:GetServerTimeNow()
			if zostalo <= 0 then break end
			tekst.Text = formatCzasu(zostalo - 1)
			tekst.TextColor3 = zostalo <= 10 and Color3.fromRGB(235, 90, 70) or Color3.fromRGB(240, 212, 150)
			task.wait(math.min(1, zostalo))
		end
		zniszcz()
	end)
end

local function obserwuj(model)
	model:GetAttributeChangedSignal("Martwa"):Connect(function()
		if model:GetAttribute("Martwa") then upusc(model) end
	end)
end
for _, m in CS:GetTagged("Wrog") do obserwuj(m) end
CS:GetInstanceAddedSignal("Wrog"):Connect(obserwuj)

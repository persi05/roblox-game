-- Ustawienia walki, poziomów i wrogów (wspólne dla serwera i klienta)
local K = {}

---------------------------------------------------------------- poziomy
K.MAX_POZIOM = 60

-- ile doświadczenia potrzeba, żeby z poziomu lvl wejść na lvl+1
function K.xpNaPoziom(lvl)
	return math.floor(40 * lvl ^ 1.6)
end

function K.maxHP(lvl)
	return 100 + (lvl - 1) * 25
end

-- obrażenia "gołej" postaci (bez broni)
function K.obrazeniaPostaci(lvl)
	return 6 + (lvl - 1) * 2
end

-- obrażenia broni: atrybut "Obrazenia" na Toolu, a gdy go nie ma – według rzadkości
K.OBRAZENIA_RZADKOSC = {
	Zwykly = 4,
	Rzadki = 7,
	Epicki = 10,
	Relikt = 16,
}

---------------------------------------------------------------- atak gracza
-- kolejne ciosy serii (combo); po ostatnim wraca do pierwszego
-- zasieg = promień (studs), kat = szerokość wycinka przed postacią; gracz widzi go jako zielone pole
K.COMBO = {
	{ anim = "Cios1", mnoznik = 1.0, zasieg = 10, kat = 120, trafienie = 0.18, czas = 0.42 },
	{ anim = "Cios2", mnoznik = 1.1, zasieg = 10, kat = 120, trafienie = 0.18, czas = 0.42 },
	{ anim = "Cios3", mnoznik = 1.8, zasieg = 11, kat = 160, trafienie = 0.30, czas = 0.65 },
}
K.POLE_ATAKU_WIDOCZNE = true -- zielone pole ciosu pod postacią
K.COMBO_OKNO = 0.7        -- tyle sekund po ciosie można kontynuować serię
K.SPOWOLNIENIE_ATAK = 0.85 -- prędkość ruchu w trakcie ciosu (mnożnik); w biegu tniemy prawie bez zwalniania
K.KRYTYK_SZANSA = 0.12
K.KRYTYK_MNOZNIK = 1.75
K.ROZRZUT = 0.15          -- obrażenia losowo ±15%

---------------------------------------------------------------- unik
K.UNIK_DYSTANS = 20
K.UNIK_CZAS = 0.45        -- czas trwania przewrotu
K.UNIK_NIETYKALNOSC = 0.45 -- tyle sekund nie dostajesz obrażeń
K.UNIK_ODNOWIENIE = 1.4
K.UNIK_MAX_NACHYLENIE = 25 -- stopnie: na bardziej stromym podłożu przewrót się nie zaczyna / urywa
K.UNIK_MAX_STOPIEN = 1     -- o tyle studów podłoże przed postacią może być wyżej (wyżej = skała, stop)
K.UNIK_MAX_SPADEK = 2.5    -- o tyle może być niżej (niżej = krawędź, stop zamiast lotu)

---------------------------------------------------------------- wrogowie
-- domyślne statystyki dla modeli z tagiem (atrybuty na modelu je nadpisują)
K.WROGOWIE = {
	Osmiornica = {
		Nazwa = "Ośmiornica",
		MaxHP = 220,
		Obrazenia = 18,
		XP = 45,
		Odrodzenie = 30,
		Poziom = 2,
		StrefaZasieg = 12,  -- czerwone pole = wycinek koła przed potworem: promień od środka potwora
		StrefaKat = 100,    -- szerokość wycinka w stopniach (90 = ćwiartka, 180 = półkole)
		Uderzenie = 0.58,   -- po ilu sekundach od początku ataku spada cios (było 0.48, atak wydłużony o 20%)
	},
}

---------------------------------------------------------------- animacje
-- id po wgraniu na Roblox; puste = w Studio użyj lokalnej KeyframeSequence z folderu Animacje
K.ANIMACJE = {
	Cios1 = "rbxassetid://72002779467955",
	Cios2 = "rbxassetid://71789551146313",
	Cios3 = "rbxassetid://84355463100594",
	Unik = "rbxassetid://133454175395432",
	Przewrot = "rbxassetid://128547002991406",
	PrzewrotTyl = "rbxassetid://73693740548322",
	PrzewrotLewo = "rbxassetid://102901057206607",
	PrzewrotPrawo = "rbxassetid://111865413979285",
	-- te same ciosy tylko na górę ciała: grane w biegu, nogi dalej biegną
	Cios1G = "rbxassetid://77024448145104",
	Cios2G = "rbxassetid://132677480339932",
	Cios3G = "rbxassetid://130864411491971",
}
K.ANIM_SKOK = "rbxassetid://658409194"   -- Knight_Jump (Roblox)
K.ANIM_SPADANIE = "rbxassetid://657600338" -- Knight_Fall (Roblox)

return K

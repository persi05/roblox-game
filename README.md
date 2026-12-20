# roblox-game

Gra RPG akcji na Roblox z widokiem zza pleców postaci. Gracz chodzi po płaskowyżu, walczy mieczem z potworami (seria ciosów, uniki, krytyki), zdobywa doświadczenie i poziomy (do 60), zbiera łup z sakiewek po zabitych wrogach i przechowuje przedmioty w plecaku, skrzyniach i własnej skrytce depozytowej.

Gra powstaje w Roblox Studio w place'u **gdsag** (placeId `123733079400600`). To repo trzyma kod i animacje z tego place'a: historię zmian, opis działania i zasady pracy.

## Funkcje

- sterowanie względem postaci (W/S, A/D obrót), bieg pod Shiftem, kamera za plecami z rozglądaniem się prawym przyciskiem myszy,
- tryb walki (lewy Ctrl): seria ciosów mieczem pod LPM ze smugą za ostrzem, unik pod Q (tylko po płaskim), krytyki i rozrzut obrażeń,
- poziomy i doświadczenie zapisywane między sesjami,
- wrogowie z atakami obszarowymi (czerwone pole przed atakiem), w tym ośmiornica z animowanymi mackami,
- łup w sakiewkach, które może otworzyć tylko zabójca,
- ekwipunek: pasek podręczny (10 slotów), plecak 6×9 z przedmiotami na kilka kratek, slot broni i zbroi, slot wolnej ręki pod mieczem (np. zwój widoczny w lewej ręce),
- skrzynie i osobista skrytka depozytowa zapisywana między sesjami,
- mapa lokacji pod Tabem (znaczniki, zoom, okno do przesuwania i zmiany wielkości), oświetlenie zależne od mapy, teleporty,
- NPC Kowal przy spawnie (na razie bez mechaniki ulepszania).

## Sterowanie

| Klawisz | Akcja |
|---|---|
| W / S | idź do przodu / cofaj się |
| A / D | obrót (w trybie walki krok w bok) |
| Shift | bieg |
| PPM + mysz | rozglądanie się kamerą, 2× PPM wraca za plecy |
| lewy Ctrl | tryb walki |
| LPM | cios (seria) |
| Q | unik |
| 1–9, 0 | pasek podręczny |
| E | otwórz skrzynię / sakiewkę |
| Tab | mapa |

## Struktura repozytorium

| Katalog | Zawartość |
|---|---|
| `src/` | wszystkie skrypty z place'a, ułożone jak w drzewie gry (`src/<Serwis>/.../<Nazwa>`) |
| `animacje/` | animacje ciosów, przewrotów i uniku (KeyframeSequence `.rbxmx`) do importu w Animation Editorze |
| `docs/` | dokumentacja, opis systemów w [docs/architecture.md](docs/architecture.md) |
| `scripts/` | eksport skryptów ze Studio do `src/` |

Rodzaj skryptu widać po końcówce nazwy pliku:

| Końcówka | Typ w Roblox | Gdzie działa |
|---|---|---|
| `.server.luau` | Script | serwer |
| `.client.luau` | LocalScript | gracz |
| `.luau` | ModuleScript | tam, gdzie zostanie użyty (`require`) |

Mapa, modele, GUI i ustawienia gry są tylko w place'u w Roblox, nie w repo.

## Uruchomienie

1. Otwórz Roblox Studio i place **gdsag** (dostęp przez Team Create).
2. Żeby działał zapis postępu: **Game Settings → Security → Enable Studio Access to API Services**.
3. Wciśnij **Play** (F5).

## Praca nad grą

Zasady (gałęzie, commity po angielsku, Pull Requesty, dobre praktyki w Luau, eksport skryptów) są w [CONTRIBUTING.md](CONTRIBUTING.md).

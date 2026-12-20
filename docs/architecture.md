# Architektura gry

Opis systemów w place'u **gdsag** i tego, jak skrypty ze sobą rozmawiają. Ścieżki plików odnoszą się do `src/`.

## Zasada ogólna: serwer decyduje

Klient (LocalScript) odpowiada za sterowanie, kamerę, animacje i interfejs. Wszystko, co zmienia stan gry (obrażenia, doświadczenie, przedmioty w skrzyniach, łup), liczy i sprawdza serwer (Script w `ServerScriptService`). Klient tylko zgłasza zamiar, np. „zadaję cios nr 2”, a serwer sprawdza, czy to możliwe: odległość, czas od poprzedniego ciosu, okno combo.

Dzięki temu oszust nie może sobie dopisać obrażeń ani przedmiotów. Nowe systemy też powinny działać w ten sposób (patrz [CONTRIBUTING.md](../CONTRIBUTING.md)).

## Systemy

### Sterowanie i kamera (klient)

| Skrypt | Rola |
|---|---|
| `StarterPlayer/StarterPlayerScripts/SterowanieRuchem` | W/S ruch względem postaci, A/D obrót, lewy Ctrl przełącza tryb walki (atrybut `TrybWalki`) |
| `StarterPlayer/StarterPlayerScripts/KameraController` | kamera za plecami, PPM rozgląda się samą kamerą, kółko zmienia odległość |
| `StarterPlayer/StarterPlayerScripts/BieganieController` | bieg pod Shiftem |
| `StarterPlayer/StarterCharacterScripts/BlokadaRuchu` | wyłącza skok i wspinanie po stromych powierzchniach |
| `StarterPlayer/StarterPlayerScripts/TrzymanieBroni` | swobodna ręka z mieczem i animacja chodu do tyłu |

Uwaga: Roblox podmienia skrypt `StarterCharacter.Animate` przy spawnie, więc zmiany animacji robi się w osobnych LocalScriptach (jak `TrzymanieBroni`), a nie w `Animate`.

### Walka, poziomy, wrogowie

- `ReplicatedStorage/Walka/Konfig.luau`: wspólne ustawienia dla klienta i serwera, m.in. maks. poziom (60), krzywa doświadczenia, obrażenia według rzadkości broni, combo, krytyki, unik i statystyki wrogów. **Balans zmienia się tutaj.**
- `StarterPlayerScripts/WalkaKlient`: LPM to seria ciosów, Q to unik. Animacja i ruch startują od razu u gracza, a do serwera idzie zgłoszenie. Unik sprawdza promieniami, czy podłoże jest płaskie (`Konfig.UNIK_MAX_*`), i urywa się przed skałą albo krawędzią.
- `ServerScriptService/SmugaMiecza`: dokłada do każdego miecza Trail `SmugaCiosu` i włącza go na czas ciosu po `AtakZdarzenie`.
- `ServerScriptService/WalkaSerwer`: sprawdza ciosy, liczy obrażenia, krytyki i obronę, rozdaje doświadczenie i awanse. Obsługuje ataki wrogów: czerwone pole przed potworem, a po chwili obrażenia dla graczy w środku. Zapisuje postęp graczy.
- `StarterPlayerScripts/WalkaInterfejs`: paski HP, doświadczenia i poziomu, paski HP wrogów, liczby obrażeń, napisy (awans, unik, +XP).

Komunikacja przez `ReplicatedStorage.Walka`:

| Zdarzenie | Kierunek | Treść |
|---|---|---|
| `AtakZdarzenie` | klient → serwer | numer ciosu w serii |
| `UnikZdarzenie` | klient → serwer | prośba o unik |
| `EfektZdarzenie` | serwer → klient | efekty do pokazania (obrażenia, awans itd.) |

Wrogowie to modele z tagiem `Wrog`. Domyślne statystyki są w `Konfig.WROGOWIE`, a atrybuty na modelu je nadpisują.

### Ośmiornica

- `ServerScriptService/OsmiornicaAI`: wędruje, podchodzi do gracza i atakuje. Ustawia atrybut `Stan` (np. `"Atak"`), na który reaguje `WalkaSerwer`.
- `StarterPlayerScripts/OsmiornicaAnimacje`: animacja macek na kościach (Bone) z własnym skinningiem przez EditableMesh. Siatka jest liczona na procesorze, więc skrypt animuje rzadziej daleko, wcale poza ekranem i mieści się w budżecie 4 ms na klatkę.
- Ośmiornice stoją w `Workspace.Osmiornice` w trzech grupach (przy spawnie, na północnym zachodzie i na południowym wschodzie).

### Ekwipunek, pasek i skrzynie

- `ReplicatedStorage/EkwipunekKlient.luau`: moduł ze stanem ekwipunku u gracza: pasek podręczny (10 slotów), plecak 6×9, slot broni i zbroi, przeciąganie przedmiotów. Przedmiot (Tool) może zajmować kilka kratek (atrybut `RozmiarPlecak = Vector2`).
- `StarterGui/HotbarGui`, `StarterGui/InventoryGui`, `StarterGui/ChestGui`: rysują pasek, plecak i okno skrzyni na podstawie stanu z modułu.
- `ServerScriptService/SkrzyniaSerwer`: przechowuje zawartość skrzyń (modele z tagiem `Skrzynia`) w `ReplicatedStorage.Skrzynie`. Skrytka depozytowa jest osobna dla każdego gracza i zapisywana.
- Komunikacja: `ReplicatedStorage.SkrzyniaAkcja` (RemoteFunction) z akcjami `Wloz`, `Wyjmij`, `Przesun`. Serwer sprawdza odległość od skrzyni i wolne miejsce w siatce.

Wolna ręka: slot `Shield` pod mieczem (ikonka tarczy) przyjmuje przedmioty z atrybutem `SlotEkwipunku = "Shield"`, np. zwój. `StarterPlayerScripts/WolnaRekaKlient` zgłasza zawartość slotu przez `ReplicatedStorage.WolnaRekaZdarzenie`, a `ServerScriptService/WolnaRekaSerwer` sprawdza, czy gracz ma ten przedmiot, i przypina jego kopię (sam wygląd) do lewej dłoni, widoczną dla wszystkich.

Ważne: `EkwipunekKlient` zdejmuje z ręki każdy Tool, który nie jest w slocie broni. W testach broń zakłada się przez `require(EkwipunekKlient).equipWeapon(tool)`, a nie `Humanoid:EquipTool`.

Znane ograniczenie: zbroja jest zakładana tylko u klienta, więc dopóki serwer nie dostaje atrybutu `Zalozony`, obrona w `WalkaSerwer` wynosi 0.

### Łup

- `ServerScriptService/LupSerwer`: po zabiciu potwora zostawia na ziemi sakiewkę (wzór `ServerStorage.SakiewkaLup`). Otworzyć ją może tylko zabójca. Znika po czasie albo po wyjęciu ostatniego przedmiotu.
- `StarterPlayerScripts/LupKlient`: podpowiedź E przy sakiewce widzi tylko właściciel.

### Mapa, oświetlenie, teleporty

- `StarterGui/MapaGui/MapaController`: mapa pod Tabem z pozycją gracza, innymi graczami, żywymi potworami i ważnymi miejscami; zoom, przesuwanie, okno do przesunięcia i zmiany wielkości (2× klik w pasek = domyślnie). Dane lokacji są w `ReplicatedStorage.MapyLokacji`.
- `ServerScriptService/MapaSerwer`: zbiera miejsca (skrzynie, teleporty, obiekty z tagiem `ZnacznikMapy` i atrybutami `Typ`, `Nazwa`) do `ReplicatedStorage.ZnacznikiMapy` i zapisuje układ okna mapy gracza.
- `StarterPlayerScripts/OswietlenieMapy`: niebo, atmosfera i Lighting zależne od mapy (`ReplicatedStorage.Oswietlenie`).
- `ServerScriptService/TeleportSerwer`: strefy z tagiem `Teleport` i atrybutem `CelPozycja`.

## Zapis danych (DataStore)

| Magazyn | Skrypt | Co trzyma |
|---|---|---|
| `PostepGraczy_v1` | `WalkaSerwer` | poziom i doświadczenie (zapis co 2 minuty i przy wyjściu) |
| `Skrytki_v1` | `SkrzyniaSerwer` | zawartość skrytki depozytowej gracza |
| `UstawieniaMapy_v1` | `MapaSerwer` | położenie i wielkość okna mapy |

Postęp i skrytki zapisują dane gracza dopiero po udanym wczytaniu, żeby błąd odczytu nie skasował postępu. W Studio DataStore działa tylko po włączeniu **Game Settings → Security → Enable Studio Access to API Services**. Bez tego w Output pojawia się `StudioAccessToApisNotAllowed`, a postęp się nie wczytuje.

## Tagi (CollectionService)

| Tag | Na czym | Kto używa |
|---|---|---|
| `Wrog` | modele potworów | `WalkaSerwer`, `WalkaInterfejs`, `MapaController` |
| `Osmiornica` | model ośmiornicy | `OsmiornicaAI`, `OsmiornicaAnimacje` |
| `Skrzynia` | skrzynie i skrytki | `SkrzyniaSerwer`, `ChestController` |
| `Teleport` | strefy teleportu | `TeleportSerwer`, `MapaSerwer` |
| `ZnacznikMapy` | dowolne miejsce na mapie (np. NPC Kowal) | `MapaSerwer` |

Gra ma włączony StreamingEnabled: klient dostaje tagi, zanim dotrą części modelu, więc skrypty klienta czekają na `PrimaryPart`.

## Folder `ServerStorage/*_Kopia`

Kopie zapasowe postaci (Mixamo, R15) ze starszymi skryptami animacji. Gra ich nie używa, zostały do porównania.

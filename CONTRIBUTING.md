# Zasady pracy

Jak pracujemy nad grą i repo, żeby dwie osoby (i ich agenci AI) nie wchodziły sobie w drogę.

## Skąd jest prawda: place czy repo?

Gra żyje w place'u **gdsag** w Roblox Studio (Team Create, zapis w chmurze). Repo trzyma **kopię kodu** (`src/`) i animacji (`animacje/`), żeby była historia zmian, opis i możliwość cofnięcia się.

Kolejność przy każdej zmianie:

1. Zmieniasz skrypt w Studio i testujesz w playteście (Play).
2. Zapisujesz place (File → Save to Roblox).
3. Eksportujesz skrypty do repo ([niżej](#eksport-skryptów-ze-studio)) na swojej gałęzi, robisz commit i PR.

Repo jest na razie tylko do odczytu w stronę Studio: nie wklejamy kodu z repo z powrotem do Studio, bo można nadpisać zmiany kolegi. Jeśli kiedyś przejdziemy na [Rojo](https://rojo.space/) (synchronizacja plików z Studio), ta zasada się odwróci i repo stanie się źródłem prawdy.

## Gałęzie

`main` to zawsze działająca wersja. Nie commitujemy bezpośrednio do `main`: każda zmiana idzie na osobnej gałęzi i wchodzi przez Pull Request.

| Prefiks | Na co | Przykład |
|---|---|---|
| `feature/` | nowa funkcja | `feature/armor-defense` |
| `fix/` | poprawka błędu | `fix/chest-item-duplication` |
| `change/` | zmiana istniejącego działania lub balansu | `change/dodge-cooldown` |
| `chore/` | porządki, konfiguracja, narzędzia | `chore/export-script` |
| `docs/` | dokumentacja | `docs/combat-system` |

Nazwy gałęzi po angielsku, małymi literami, słowa oddzielone myślnikiem.

```bash
git switch main
git pull
git switch -c feature/armor-defense
```

## Commity

- **Po angielsku**, małymi literami, w trybie rozkazującym („add”, „fix”, „round”, nie „added”, „fixes”).
- Mówią **co się zmienia i po co**, tak żeby po samym `git log` było wiadomo, co się stało. Jedno zdanie, bez kropki na końcu.
- Jeden commit to jedna logiczna zmiana. Nie mieszamy poprawki walki z nowym GUI.

Dobre:

```
round the dodge cooldown up so a quick double tap of Q cannot skip it
save the deposit box only after it loaded so a failed read cannot wipe it
add armor defense from equipped items marked Zalozony on the server
```

Złe:

```
fix
zmiany
update scripts
WIP
```

## Pull Requesty

- Tytuł jak commit: po angielsku, co i po co.
- Opis według szablonu (`.github/pull_request_template.md`): co się zmienia i jak to sprawdzić w playteście.
- Przed scaleniem druga osoba przegląda zmianę, jeśli dotyczy jej systemu.
- Scalamy przez „Merge pull request” na GitHubie, potem usuwamy gałąź.

## Praca we dwóch w jednym place'u

- Zanim zmienisz skrypt, który nie jest twój, napisz o tym koledze. Kto czym się zajmuje, widać w [docs/architecture.md](docs/architecture.md).
- Agenci AI (Claude itp.) przed edycją czytają skrypt jeszcze raz, bo mógł się zmienić w międzyczasie. Robią małe, punktowe zmiany.
- Nie zmieniamy nazw obiektów, z których korzystają inne skrypty (RemoteEventy, foldery w ReplicatedStorage, tagi), bez uzgodnienia.

## Dobre praktyki w kodzie (Luau)

### Bezpieczeństwo: nie ufaj klientowi

- Serwer sprawdza **każdy** argument z `RemoteEvent` / `RemoteFunction`: typ (`typeof`), zakres, odległość gracza od obiektu, czas od ostatniej akcji (cooldown).
- Klient nigdy nie wysyła wyników („zadałem 50 obrażeń”, „mam ten przedmiot”), tylko zamiar („cios nr 2”, „wyjmij ten przedmiot ze skrzyni”).
- Rzeczy, których klient nie powinien widzieć (wzory łupu, wrogowie w zapasie), trzymamy w `ServerStorage`, nie w `ReplicatedStorage`.

### Dane graczy (DataStore)

- Wywołania DataStore zawsze w `pcall`. Zapisujemy dane gracza tylko wtedy, gdy wcześniej udało się je wczytać.
- Klucze oparte na `UserId` (np. `"gracz_" .. player.UserId`), nigdy na nazwie gracza.
- Zmiana formatu zapisu oznacza nowy magazyn z wersją (`PostepGraczy_v2`) i opis migracji w PR.
- Zapis przy `PlayerRemoving` i w `game:BindToClose`.

### Porządek

- Wspólne ustawienia (balans, stałe) w ModuleScriptach w `ReplicatedStorage`, jak `Walka/Konfig`, a nie porozrzucane po skryptach.
- Na początku każdego skryptu 1–3 linie komentarza: co robi i z czym współpracuje.
- Nazwy skryptów i obiektów spójne z resztą gry (po polsku, PascalCase: `WalkaSerwer`, `SkrzyniaAkcja`).
- Pętle `while` zawsze z `task.wait()`. Używamy `task.wait` / `task.spawn` / `task.delay` zamiast starych `wait` / `spawn` / `delay`.
- Przed użyciem nowego API sprawdzamy, czy nie jest przestarzałe (dokumentacja Roblox).

## Eksport skryptów ze Studio

Skrypty eksportuje się z otwartego place'a do `src/`:

1. W Studio (tryb Edit) uruchom `scripts/export-scripts.luau` w Command Barze albo przez agenta (`execute_luau`). Skrypt dzieli kod na paczki w `_G.__exportBatches`.
2. Każdą paczkę zapisz jako `export/batch<n>.json` (wynik `HttpService:JSONEncode(_G.__exportBatches[n])`).
3. `node scripts/write-scripts.js` czyści `src/` i zapisuje skrypty od nowa. Usunięte w Studio skrypty znikną też z repo.
4. `git status` / `git diff` pokaże, co się zmieniło. Commit robisz na swojej gałęzi.

Najprościej poprosić agenta: „wyeksportuj skrypty na nową gałąź i zrób PR”.

## Sekrety

Do repo nie trafiają klucze Open Cloud, tokeny, webhooki ani pliki `.env`. Klucze do API trzymamy w Studio (Secrets Store) albo lokalnie.

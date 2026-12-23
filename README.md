# Eldritch Survivors — fragment pokazowy 0.1

Survival roguelite w Dunwich, 1928. Ten etap to vertical slice: jeden badacz, jedna broń, trzy typy przeciwników, trzy minuty wyprawy.

## Uruchomienie

Kliknij dwukrotnie `start.bat`. Gra startuje na pełnym ekranie; wymaga karty z obsługą Vulkana.

Edycja projektu: otwórz `Godot_v4.8-stable_win64.exe`, zaimportuj `game/project.godot`.

## Sterowanie

| Akcja | Klawiatura | Gamepad |
|---|---|---|
| Ruch | WSAD / strzałki | lewa gałka / krzyżak |
| Unik (przewrót) | Spacja / Shift | A / RB |
| Pauza | Esc / P | Start |
| Menu | strzałki, Enter, Esc | krzyżak, A, B |

Rewolwer strzela sam do najbliższego celu. Po sześciu strzałach ładuje bęben.

## Co jest w tej wersji

- Inspektor Legrasse z animacją biegu, strzału, trafienia, uniku i śmierci.
- Rewolwer z ośmioma poziomami.
- Kultyści, zdziczałe psy (skok po krótkim czajeniu się), ghule (wypełzają spod ziemi, odporne na obrażenia fizyczne).
- Poczytalność: spada przy ghulach, po ranach i w kręgu kamieni; światło lamp ją przywraca. Im niższa, tym bardziej zmienia się obraz i dźwięk, pojawiają się zwidy, a kule zadają dodatkowe obrażenia psychiczne.
- Sześć typów obrażeń liczonych osobno przez odporności przeciwnika.
- Cztery artefakty po trzy poziomy, wybór jednego z trzech przedmiotów przy awansie.
- Fragment Dunwich: rozstaje, farma z polami, cmentarz, krąg kamieni, szopa Whateleyów, las.
- Menu, akta badacza, HUD, awans, pauza, raport; zapis profilu w `user://profil.json`.

Poza zakresem tej wersji: Silas Mercer, pozostałe bronie i artefakty, ewolucje, elity, Wilbur Whateley, Koszmar z Dunwich, Archiwum, mapa w pauzie.

## Struktura

- `game/` — projekt Godota: `main.gd` (ekrany i przepływ), `game.gd` (wyprawa), `world.gd` (okolica), `hud.gd`, `data.gd` (treść), shadery `*.gdshader`.
- `game/assets/` — zasoby używane przez grę.
- `assets/` — oryginalne pobrane paczki; gra ich nie czyta.

## Zasoby i licencje

| Zasób | Autor | Licencja |
|---|---|---|
| Business Man, Wolf, Zombie, Open Barn, Ultimate Nature | Quaternius | CC0 |
| Graveyard Kit 5.0 | Kenney | CC0 |
| EB Garamond, Courier Prime | autorzy krojów | SIL OFL (teksty licencji w `game/assets/fonts/`) |
| Dźwięki (strzały, przeładowanie, kroki, psy, bestie, wiatr, świerszcze, wrony, kartki, tło) | autorzy z opengameart.org | CC0 |
| Godot Engine 4.8 | Godot Engine contributors | MIT |

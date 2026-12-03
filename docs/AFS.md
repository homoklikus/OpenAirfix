# AFS — język skryptów misji

Źródła: 52 skrypty `.afs` (tekst, CP1252) oraz kompilator i tabela funkcji w `AfEngine.dll`
(analiza: `docs/BINARIES.md`). Skrypty są kompilowane przez silnik w czasie wczytywania misji;
ślad maszyny wirtualnej: `CALL static_func %s` / `CALL dynamic_func %s`.

## Budowa skryptu

```
#include "AlliedMission3_setup.afs"        // dane poziomu (położenia, nazwy) — plik *_setup.afs
object AlliedMission3
{
  inherit LevelData;                       // dziedziczenie po obiekcie z pliku setup
  trigger m_tKeyPickedUp;                  // pola: trigger, bool, int, float, string, coord3d
  bool    m_bPrimary;

  event SpawnFw { … }                      // procedura (wywoływana z innych zdarzeń/akcji)
  event SetupServer { … }                  // zdarzenia silnika: SetupClient, SetupServer, Spawned
  action aKidsDoorOpened( m_tKidsDoorOpen ) // współprogram uruchamiany, gdy wyrażenie triggerów stanie się prawdziwe
  {
    wait( 2 );                             // czekanie w sekundach
    while( !m_tWingManFree ) { wait( 2 ); }
  }
  action aKilled1( m_tTiger1Killed && m_tTiger2Killed && m_tKubel1Killed ) { … }
}
```

## Słownik leksera (z tabeli w `AfEngine.dll`)

| Grupa | Tokeny |
|---|---|
| Konstrukcje | `object` `inherit` `event` `action` `task` `timer` `trigger` `sync` `wait` `kill` `solitare` (sic) |
| Sterowanie | `if` `else` `while` `break` `continue` `return` |
| Typy | `int` `float` `bool` `string` `coord3d` (także konstruktor `coord3d(x, y, z)`) |
| Operatory | `not` `!`, `and` `AND` `&&`, `or` `OR` `||`, `== != >= <=`, `+ * <<` … |
| Literały | liczby całkowite i `[0-9]+.[0-9]+`, napisy `"…"` z `\" \t \r \n \\`, komentarze `//` i `/* */` |
| Stałe | `true` `false` `NULL`, `PI` = 3.1415927, `SQUAD_ALLYBASE` = 1990, `SQUAD_AXISBASE` = 1991, `TEAM_NEUTRAL` = 0, `TEAM_USAF` = 1, `TEAM_RAF` = 2, `TEAM_LW` = 3, `TEAM_ALLIES` = 1, `TEAM_AXIS` = 3 |

Pozostałe nazwy predefiniowane (`GetPredef`) to zmienne konsoli silnika (`NfConsole::GetStringVariable`).
Znaczenie `timer`, `kill`, `solitare`, `sync` — sekcja „Model wykonania”.

## Funkcje wbudowane (74)

Rejestracja: `AfFunctionCall::SetupAfFunctions` (strona klienta, 18) i `SetupAfServerFunctions` (serwer, 57;
`AddStartPos` w obu). Typy: `int` (też uchwyt aktora/uid), `float`, `string`, `vector` (= `coord3d`), `trigger`.
Tabela wygenerowana automatycznie z kodu maszynowego (`tools/research/afs_builtins.py`), zgodna z dekompilacją.
Walidacja: 6597 wywołań w 52 skryptach — wszystkie trafiają w tabelę (55 z 74 funkcji jest używanych);
nieużywane m.in. `CreateFX`, `TurnOnLight`, `TurnOffLight`, `TriggerHit`, `GetSpeedVector`, `Write`, `Log`.

### Skrypt i konsola

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 2 | void | `LoadScript` | string filename | client |
| 3 | void | `KillProcess` | int dummy | client |
| 4 | void | `Call` | string object, string event | client |
| 5 | void | `Log` | string output | client |
| 6 | void | `Write` | int x, int y, string output | client |
| 7 | void | `Message` | int local, string output, float time | client |
| 8 | void | `Console` | string command | client |
| 9 | string | `Variable` | string variable | client |
| 73 | void | `LoadLevel` | string filename | client |
| 74 | void | `LoadUserLevel` | string filename | client |
| 75 | void | `LoadType` | string typename | client |

### Tworzenie i stan aktorów

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 10 | void | `AddStartPos` | string room, vector pos, vector rot | client/server |
| 11 | int | `CreateActor` | string type, string name, string room, vector pos, vector rot | server |
| 12 | int | `CreateFX` | string type, string room, vector pos, vector force, float radius, float complexity, float lifetime | server |
| 13 | int | `CreatePickup` | string type, string room, vector pos | server |
| 14 | int | `HidePickup` | string type, string room | server |
| 15 | int | `SpawnPickup` | string type, string room, vector pos, float delay | server |
| 16 | int | `GetTeam` | int uid | server |
| 17 | int | `GetSquad` | int uid | server |
| 18 | void | `Restore` | string actor | server |
| 19 | void | `AddWeapon` | int uid, string weapon | server |
| 45 | void | `SetPickupType` | int uid, string type | server |
| 46 | void | `SetRank` | int uid, int rank | server — zdarzenie 156 → NfActor +0x94 (stopień; szyk, Etap 71) |
| 47 | void | `SetTeam` | int uid, int team | server |
| 48 | void | `SetSquad` | int uid, int squad | server |
| 49 | void | `SetTechLevel` | int uid, float level | server |
| 50 | void | `SetImportant` | int uid, int important | server |
| 64 | int | `IsOnGround` | int uid | client |
| 65 | float | `GetSpeed` | int uid | client |
| 66 | vector | `GetSpeedVector` | int uid | client |
| 67 | float | `GetHealth` | int uid | client |
| 68 | void | `SetHealth` | int uid, float health | client |
| 69 | void | `BoostHealth` | int uid, float health | client |
| 70 | int | `GetActorByName` | string actor | server |

### AI

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 20 | void | `AIDisablePath` | string nodeA, string nodeB | server |
| 21 | void | `AIEnablePath` | string nodeA, string nodeB | server |
| 22 | void | `AIActivate` | int uid | server |
| 23 | void | `AIDeactivate` | int uid | server |
| 24 | void | `AISetProperty` | int uid, int propertyid, int value | server |
| 25 | void | `AISetAggression` | int uid, int aggression | server |
| 26 | void | `AISetStayRoom` | int uid, int stayroom | server |
| 27 | void | `AISetPickupPrio` | int uid, int prio | server |
| 28 | void | `AISetAttackPrio` | int uid, int prio | server |
| 29 | void | `AISetTargetPos` | float priority, float activetime, float inactivetime, int discardinterrupted, int discardcompleted, int uid, vector pos, string name | server |
| 30 | void | `AISetTargetActor` | float priority, float activetime, float inactivetime, int discardinterrupted, int uid, int uidTarget | server |
| 31 | void | `AISetTargetSquad` | int uid, int squad | server |
| 32 | void | `AISetWimpy` | int uid, float health | server |
| 33 | void | `AIAddRoutePoint` | int uid, int index, vector pos | server |
| 34 | void | `AIInitRoute` | float priority, float activetime, float inactivetime, int discardinterrupted, int uid, int loop | server |
| 35 | void | `AIClearRoute` | int uid | server |
| 36 | void | `AIDropTasks` | int uid | server |

### Drzwi i światła

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 37 | void | `DoorSetOpen` | int uid | server |
| 38 | void | `DoorSetClosed` | int uid | server |
| 39 | void | `DoorOpen` | int uid | server |
| 40 | void | `DoorClose` | int uid | server |
| 41 | void | `DoorLock` | int uid, int green, int blue, int brown, int pink, int white, int yellow | server |
| 42 | void | `DoorUnlock` | int uid | server |
| 43 | void | `TurnOffLight` | int uid | server |
| 44 | void | `TurnOnLight` | int uid | server |

### Wyzwalacze

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 51 | void | `ResetTrigger` | trigger trigger | server |
| 52 | trigger | `TriggerSphere` | string target, string actor, float radius | server |
| 53 | trigger | `TriggerStaticSphere` | vector pos, string room, string actor, float radius | server |
| 54 | trigger | `TriggerRoom` | string room, string actor | server |
| 55 | trigger | `TriggerKilled` | string actor | server |
| 56 | trigger | `TriggerSquadKilled` | int squad, int team | server |
| 57 | trigger | `TriggerHit` | string actor | server |
| 58 | trigger | `TriggerWimpy` | string actor | server |
| 59 | trigger | `TriggerOpen` | string actor | server |
| 60 | trigger | `TriggerClosed` | string actor | server |
| 61 | trigger | `TriggerPickedup` | string pickup, string actor | server |
| 62 | trigger | `TriggerCleared` | vector pos, float radius | server |
| 63 | trigger | `TriggerIdle` | string actor | server |

### Misja

| id | zwraca | funkcja | parametry | strona |
|---|---|---|---|---|
| 71 | void | `MissionFail` | int dummy | server |
| 72 | void | `MissionSuccess` | int dummy | server |

## Semantyka funkcji (wykonanie)

Wszystkie 74 funkcje obsługuje jedna metoda `NfMission::Call(int id, const void* args)` (AfEngine 0x1002ec80,
`switch` po id z tabeli wyżej; `NfMission` dziedziczy `AfFunctionCall`). Większość funkcji **nie zmienia stanu
bezpośrednio, tylko wysyła zdarzenie silnika** do aktora o danym `uid` (`NfEvent::Process` lokalnie +
`SendToServerOnly` w grze sieciowej). Dla reimplementacji to gotowy kontrakt: funkcja AFS → zdarzenie → obsługa
w klasie aktora. Funkcje tworzące obiekty działają tylko po udanym `LoadLevel` (flaga `NfMission+0x3fc`). **[kod]**

Wartość zwracana przez `Call` to liczba 32-bitowych słów wyniku zapisanych w miejscu argumentów:
0 = brak, 1 = `int`/`float`/`trigger`/`string`, 3 = `vector` **[kod: liczba słów = rozmiar typu wyniku]**.

### Puste (nic nie robią) **[kod]**

`KillProcess` (3), `GetTeam` (16), `GetSquad` (17), `Restore` (18), `TurnOffLight` (43), `TurnOnLight` (44).
`GetTeam`/`GetSquad` nie zapisują wyniku mimo typu `int` — co dostaje skrypt (0 czy nietknięty argument),
trzeba sprawdzić w maszynie wirtualnej AFS.

### Skrypt, konsola, poziom

| Funkcja | Działanie |
|---|---|
| `LoadScript` | `NfMission::LoadScript(plik)`; w konsoli „Loading script … Ok/Error” |
| `Call(object, event)` | nowy proces `@CreatedBy:FID_CALL` dla obiektu skryptu i wywołanie jego zdarzenia |
| `Log` / `Write(x,y,s)` | wyjście konsoli / napis czcionką ekranową w (x, y) |
| `Message(local, text, time)` | tekst = wpis `local` z tabeli tekstów gry (`NfMain+0x610`, czyli `.loc`), a gdy go brak — `text`; `NfMission::AddMessage(tekst, 2, time)` — **to samo id co w dubbingu (`msg:<id>`)** |
| `Console(cmd)` / `Variable(name)` | `NfConsole::Execute` / `GetStringVariable` (zwraca kopię napisu) |
| `LoadLevel` / `LoadUserLevel` | `NfMission::LoadLevel(plik, user)`, ustawia flagę „poziom wczytany”, odświeża informacje serwera |
| `LoadType(name)` | wstępne wczytanie typu z bazy (`NfType` vtable+0x14) |
| `MissionFail` / `MissionSuccess` | ustawia flagę porażki/sukcesu; **wygrywa pierwsza** (druga jest ignorowana); wykonuje polecenie konsoli `pause` |

### Tworzenie obiektów (zdarzenia do nowej instancji)

| Funkcja | Zdarzenia (id) |
|---|---|
| `AddStartPos(room, pos, rot)` | dopisuje do tablicy startów misji: pozycja + macierz z `rot` (kolejność obrotów Y-X-Z albo Z-X-Y zależnie od flagi), pokój |
| `CreateActor(type, name, room, pos, rot)` | `CreatePublicInstance(type)` → 109 pozycja, 111 obrót (`CcAxisRot`), 114 id pokoju, 115 nazwa → zwraca uid |
| `CreateFX(type, room, pos, force, radius, complexity, lifetime)` | 109 pozycja, 122 siła, 114 pokój, 181/162/160 parametry, 165 start |
| `CreatePickup(type, room, pos)` | 109 pozycja, 114 pokój |
| `SpawnPickup(type, room, pos, delay)` | instancja `PuSpawn`: 109, 114, 175 = id typu znajdźki, 176 = opóźnienie; znajdźka od razu, ponownie `delay` s po zniknięciu (Etap 72) |
| `HidePickup(type, room)` | szuka w pokoju do 10 obiektów `IaBreakable` (węzeł `normal`, bez AI), **losuje jeden** i chowa w nim znajdźkę |

### Aktorzy i AI (zdarzenie do aktora `uid`)

| Funkcja | Zdarzenie | | Funkcja | Zdarzenie |
|---|---|---|---|---|
| `AIActivate` | 201 | | `AISetTargetSquad` | 207 |
| `AIDeactivate` | 202 | | `AISetProperty(id, value)` | 208 |
| `AISetStayRoom` | 203 (bool) | | `AISetWimpy(health)` | 209 (tylko lokalnie) |
| `AISetAggression` | 204 | | `AIAddRoutePoint(i, pos)` | 210 |
| `AISetPickupPrio` | 205 | | `AIClearRoute` | 211 |
| `AISetAttackPrio` | 206 | | `AIDropTasks` | 212 |
| `SetTeam` | 144 | | `SetSquad` | 154 |
| `SetRank` | 156 | | `SetTechLevel` | 218 |
| `SetHealth` | 132 | | `BoostHealth` | 133 |

- Zadania AI (`AfAItaskEvent…`): `AISetTargetActor` = 0x01100001, `AISetTargetPos` = 0x01100002,
  `AIInitRoute` = 0x01100003; pola: priorytet, czasy aktywny/nieaktywny (`_ftol`), flagi porzucania, pętla.
- `AIEnablePath`/`AIDisablePath(a, b)` → `AfAIrouter::EnableLink/DisableLink` bieżącej misji (graf ścieżek AI).
- `AddWeapon(uid, weapon)` → `AfVehicle::AddWeapon` (log „Added weapon %s to %s”); `SetPickupType` →
  `AfVehicle::SetPickupType`; `SetImportant` → `NfTypeInstance::SetImportant`.
- Odczyty (bez zdarzeń): `IsOnGround` (`AfVehicle::IsOnGround`), `GetSpeed` (długość wektora prędkości),
  `GetSpeedVector`, `GetHealth` (`NfActor::GetHealth`). `GetActorByName("")` zwraca **aktora gracza**
  (`NfPlayer::GetPrimaryActor`), inaczej szuka po nazwie.

### Drzwi **[kod]**

`DoorSetOpen` 187, `DoorSetClosed` 188, `DoorOpen` 189, `DoorClose` 190, `DoorLock` 192 + seria zdarzeń 193
(po jednym na każdy wymagany kolor klucza, indeksy 0–5 w kolejności green, blue, brown, pink, white, yellow), `DoorUnlock` 194.
Rozróżnienie *Set* (natychmiast) / bez *Set* (animacja) — **[kod, Etap 258]**: IaDoor 0xbb (ProcessEvent 0x1000fae8,
skok 0x1000fd90…) ustawia kąt `+0x414` od razu, zeruje flagi ruchu `+0x41a`/`+0x41b` i macierz węzła w tym samym
zdarzeniu; 0xbd / 0xbe uruchamiają ruch ±0.005 rad na krok (Etap 47).

Strzał pojazdu gracza w drzwi (`IaDoor::ProjectileCollision`, 0x1000f7b0…0x1000f8cf): bez wymaganego klucza —
komunikat 122+i (kolor i), z kluczem — zdarzenia 0xc2 (odblokowanie) i 0xbd (otwarcie). Pociski AI drzwi nie
otwierają. **[kod, Etap 53]**

### Wyzwalacze (`NfTrigger`, rodzaj = 3. argument konstruktora) **[kod]**

| Funkcja | Rodzaj | | Funkcja | Rodzaj |
|---|---|---|---|---|
| `TriggerPickedup` | 0 | | `TriggerOpen` | 8 |
| `TriggerStaticSphere` | 1 | | `TriggerClosed` | 9 |
| `TriggerSphere` | 2 | | `TriggerHit` | 10 |
| `TriggerRoom` | 4 | | `TriggerCleared` | 12 |
| `TriggerKilled` | 6 | | `TriggerIdle` | 13 |
| `TriggerSquadKilled` | 7 | | `TriggerWimpy` | 14 |

Wyzwalacz dostaje proces skryptu, który go utworzył, i trafia na listę wyzwalaczy misji.
`ResetTrigger` zeruje flagę „wyzwolony” (bajt `+0x18`), więc wyzwalacz może zadziałać ponownie.

## Model wykonania (maszyna wirtualna)

Źródła: interpreter `0x10069f10` (krok wątku), procesy `0x10069bc0`/`0x10069da0`, wysyłanie zdarzeń `0x10069cf0`,
kompilator `0x100612c0` (ręcznie pisany, emituje kod bajtowy; zrzut diagnostyczny `AfcDump.txt`).
**[kod]**, chyba że zaznaczono inaczej.

### Obiekty, procesy, wątki

- **Obiekt** (`object X { … }`) = definicja: zmienne, zdarzenia, akcje, timery, lista obiektów dziedziczonych
  (`inherit`; wyszukiwanie zdarzenia po nazwie idzie w głąb dziedziczenia, z przesunięciem zmiennych bazy).
- **Proces** = instancja obiektu (`AfDatabase::NewProcess(nazwa, obiekt, obsługa_funkcji)`): własne zmienne
  obiektu, flaga „żyje”, lista **wątków**. Przy tworzeniu procesu od razu startuje wątek dla każdego zdarzenia
  z flagą **autoexec** — to są `action` i `timer`.
- **Wątek** = wykonanie jednego zdarzenia: licznik oczekiwania (float, s), zmienne lokalne/argumenty, stos,
  licznik programu, wskaźnik na obsługę funkcji wbudowanych (`NfMission::Call`).

### Harmonogram

- Co odświeżenie misji: `AfDatabase::RefreshAll(dt)` → każdy proces → każdy wątek w kolejności utworzenia.
- Wątek z licznikiem `> dt` tylko zmniejsza licznik. W przeciwnym razie licznik = 0 i wątek wykonuje instrukcje
  **aż do** `wait` (ustawia licznik i oddaje sterowanie), końca zdarzenia (wątek usuwany) albo `kill`.
- Proces z wyzerowaną flagą „żyje” jest usuwany po przejściu swoich wątków.
- Wywołanie zdarzenia **z poziomu skryptu** (`Zdarzenie(args);` w tym samym obiekcie) tworzy nowy wątek i
  **od razu go wykonuje** do pierwszego `wait` — synchronicznie. `Call(obiekt, zdarzenie)` tworzy nowy proces obiektu
  i dopisuje wątek bez natychmiastowego wykonania. Zdarzeń z flagą autoexec nie da się wywołać po nazwie.
- Zdarzenia silnika (`SetupServer`, `SetupClient`, `Spawned`, …) są wywoływane po nazwie tą samą drogą.

### Konstrukcje języka → kod bajtowy

| Konstrukcja | Kompilacja |
|---|---|
| `wait(t)` | oblicz `t` (float) → op 67: czekaj `t` s |
| `action a(warunek) { … }` | wątek autoexec: `a = 0`; pętla: `wait(0.25)`, oblicz warunek, skok do pętli, jeśli fałsz; potem `a = 1` i ciało **raz**. Warunek **sprawdzany 4× na sekundę**. Brak warunku = błąd „Action error: No condition” |
| `timer t(czas) { … }` | wątek autoexec: `t = 0`; `wait(czas)`; `t = 1`; ciało raz. Brak czasu = „Timer error: No time specified” |
| `sync(warunek)` | pętla `wait(0.5)` + warunek, aż będzie prawdziwy (**co 0,5 s**). Wariant z drugim argumentem (Etap 257, **[kod 0x10064292…]**): `t = limit; L: jeśli t ≤ 0 → koniec; wait(0.5); t −= 0.5; jeśli !warunek → L` |
| `solitare { … }` | ukryta zmienna obiektu: jeśli ustawiona — **blok jest pomijany** (nie czeka!); inaczej ustaw, wykonaj, wyzeruj. Nie można zagnieżdżać; `return` wewnątrz zeruje flagę |
| `return` | (w `solitare` najpierw zeruje flagę) → op 68: koniec wątku |
| `kill` | op 70: zatrzymuje **cały proces** (wszystkie wątki obiektu) |
| koniec zdarzenia | op 69: koniec wątku |
| `if/else`, `while`, `break`, `continue` | skoki 17 (JNZ), 18 (JZ), 19 (JMP) |

Użycie w 52 skryptach gry: `action` w każdej misji, `sync` 39× (w większości z limitem, np. `sync( !m_tDHallEntered, 8.0 );`),
`timer`, `solitare`, `kill` (jako słowo kluczowe) i `task` — **nieużywane** (`kill` występuje tylko jako polecenie konsoli `Console("kill")`).

Nazwy akcji i timerów są zmiennymi `bool` obiektu („już zadziałało”) **[kod: zapis 0/1; użycie jako warunek — dane skryptów misji]**.
`task` jest w lekserze, ale ścieżki w kompilatorze nie znalazłem — prawdopodobnie nieużywane.

### Kod operacji (wybór)

| Op | Działanie | Op | Działanie |
|---|---|---|---|
| 1–4 | and, or, xor, not (int) | 27 | wstaw stałą |
| 5, 6 | == / != dla napisów | 28 | zdejmij |
| 17, 18, 19 | JNZ, JZ, JMP (adres = baza kodu + 4·n) | 29, 30 | odczyt/zapis zmiennej lokalnej |
| 20, 21 | +/- licznik referencji napisu | 31, 32 | odczyt/zapis zmiennej obiektu |
| 22–25 | zwolnienie/zajęcie napisu w zmiennej | 33, 34 | odczyt/zapis pola innego procesu |
| 26 | literał napisu (wbudowany w kod) | 35, 36 | wstaw bieżący proces / wątek |
| 37 | wywołaj zdarzenie procesu (synchronicznie) | 38, 39 | funkcja wbudowana (`Call`), wynik = n słów |
| 40–56 | arytmetyka int/float/coord3d (np. 54, 55 = wektor·skalar, /) | 57 | sklejanie napisów |
| 58, 59 | float→int (`_ftol`), int→float | 60–63 | napis↔int (`atoi`/`_itoa`), napis↔float (`atof`, `%.2f`) |
| 64, 65 | rozszerzenie skalara na coord3d | 66 | `GetPredef` — zmienna konsoli |
| 67 | **wait** | 68, 69 | koniec wątku |
| 70 | **kill** procesu | | |

Napisy są obiektami z licznikiem referencji (alokacja 12 B, zwalnianie przy 0).

## Odpalanie wyzwalaczy (`NfTrigger::Refresh` 0x10034590, `NfTrigger::Event` 0x10034a20) **[kod]**

Skrypt widzi tylko bajt stanu `+0x18`. Ustawiają go dwa mechanizmy:

- **Sprawdzane co odświeżenie (stan „poziomowy”: 1 w środku, 0 po wyjściu):**
  - `TriggerStaticSphere` (1): aktor w kuli (środek `+0x20`, promień `+0x30`), a jeśli podano pokój (`+0x2c`) — także w tym pokoju.
  - `TriggerSphere` (2): jak wyżej, ale środek i pokój co odświeżenie kopiowane z aktora-celu (nazwa `+0x48`), więc kula jedzie za nim.
  - `TriggerRoom` (4): aktor w pokoju o nazwie `+0x48` (nazwa zamieniana na id pokoju przy pierwszym sprawdzeniu).
- **Ustawiane zdarzeniem (stan „zatrzaskowy”, do `ResetTrigger`):**

| Rodzaj | Zdarzenie | Kto je wysyła | Warunek |
|---|---|---|---|
| `TriggerPickedup` (0) | 60/61 | `AfPickup::Update` | podnoszący = osoba, nazwa typu znajdźki = cel (`_stricmp`) |
| `TriggerKilled` (6) | 147 | `AfVehicle::Destroy` | zniszczony = osoba |
| `TriggerSquadKilled` (7) | 147 | jw. | w drużynie i eskadrze (`+0x38`/`+0x3c`) nie został żaden aktor poza właśnie zniszczonym (liczą się aktorzy aktywni w stercie czasu — także spadający wrak samolotu przed Destroy; Etap 260) |
| `TriggerOpen` / `TriggerClosed` (8/9) | 189/190 | drzwi (`AfInteractive`) | uid drzwi = osoba; 189 ustawia stan dla 8, 190 dla 9 (drugi rodzaj dostaje 0) |
| `TriggerHit` (10) | 143 | trafienie | trafiony = osoba |
| `TriggerCleared` (12) | 191 | zniszczenie przedmiotu `AfInteractive` (ze współrzędnymi) | punkt ściśle w kuli; licznik `+0x34` maleje, przy ≤ 0 → stan 1 („zniszcz N rzeczy w obszarze”). Licznik startowy liczy konstruktor (0x10034036…0x10034109): obiekty świata klasy CCF `INS3` `iabreakable` o środku ściśle w kuli **[kod, Etap 53]** |
| `TriggerIdle` (13) | 214 | `AfAI::Refresh` | aktor = osoba; stan = wartość zdarzenia (AI bezczynne / zajęte) |
| `TriggerWimpy` (14) | 213 | `AfAI::RegisterDamage` | aktor = osoba (zdrowie spadło pod próg `AISetWimpy`) |

- „Osoba” (`+0x40`) to nazwa aktora. Pusta oznacza **gracza**: dla rodzajów 1, 2 i 4 jego aktora pomocniczego,
  jeśli istnieje, a w pozostałych głównego. `"*"` oznacza „dowolny aktor”, dla rodzajów 1, 2 i 4.
  Uid jest zapamiętywany przy pierwszym dopasowaniu. Zdarzenia 107/108/146 gracza (wejście do pokoju i odrodzenie)
  zerują go dla rodzajów 1–4, więc po odrodzeniu wyzwalacz śledzi nowy samolot.
- Rodzaj 5 (wejście lub wyjście z pokoju przez zdarzenia 107/108) istnieje w silniku, ale nie ma go żadna funkcja AFS.
  Rodzaje 3 i 11 nie mają obsługi.

## Obsługa zdarzeń po stronie aktorów **[kod]**

`NfActor::ProcessEvent` (0x100263a0): 144 drużyna → `+0x8c` (kopiowana też do gracza-właściciela),
154 eskadra → `+0x90`, 156 stopień → `+0x94`. Nowy klient dostaje je po zdarzeniu 1 (synchronizacja).

`AfVehicle::ProcessEvent` (0x1001b6c0), wybrane:

| Id | Działanie |
|---|---|
| 125 obrażenia | tylko serwer, aktor żywy i nie nieśmiertelny: zdrowie `+0x98` −= obrażenia, rozesłanie 132; przy ≤ 0 śmierć (`NfActor::Kill`), eksplozja (227) z typu „na lądzie”/„w wodzie”; niektóre pojazdy (vtable+228) przy zdrowiu ≥ −30 tylko się zatrzymują |
| 126 naprawa | zdrowie += wartość |
| 127 paliwo | paliwo `+0x400` += wartość, maksymalnie `+0x3f8` |
| 132 `SetHealth` | zdrowie = wartość |
| 133 `BoostHealth` | zdrowie = wartość **i** zdrowie maksymalne `+0x3f4` = wartość |
| 201 `AIActivate` | flaga „steruje AI” `+0x208` = 1 (tylko gdy typ dopuszcza AI) |
| 202 `AIDeactivate` | zeruje sterowanie (`+0x444…+0x44c`) i flagę AI |
| 203–212 | AI tworzone leniwie (vtable+244), potem `AfAI::SetStayRoom`, `SetAggression`, `SetPickupPrio`, `SetAttackPrio`, `SetTargetSquad`, `SetProperty(id, v)`, `SetWimpy`, `AddRoutePos`, `ClearRoute`, `DropTasks` |
| 218 `SetTechLevel` | każda broń pojazdu dostaje poziom = min(wartość, max broni − 1) |

**Drzwi** (`AfInteractive`, metoda wirtualna nr 61, 0x1000bc30). Flagi stanu: `+0x3ec` otwarte,
`+0x3ed` zamknięte, `+0x3ee` otwieranie, `+0x3ef` zamykanie, `+0x3f0` zamek.

- 187 `DoorSetOpen` / 188 `DoorSetClosed`: kąt skrzydła ustawiany od razu na granicę otwarcia albo zamknięcia.
  Granica otwarcia = kąt początkowy + parametr z `IAOB` (`atof`, tekst „INS3”).
- 189 `DoorOpen` / 190 `DoorClose`: jeśli drzwi nie są już w tym stanie — dźwięk 8 lub 7 i ruch.
  Prędkość początkowa pochodzi z typu (`+0x88` otwieranie, `+0x8c` zamykanie) i co klatkę rośnie o `dt·prędkość`.
  Skrzydło obraca się wokół lokalnej osi Z o `+0x90 · krok`.
- Gdy typ ma `+0x94` ≠ 0, zamknięte drzwi same się otwierają po upływie tego czasu: serwer wysyła wtedy 189
  do siebie i do wyzwalaczy.
- 192 `DoorLock` działa tylko na drzwiach w spoczynku. 194 `DoorUnlock` zdejmuje zamek. Zdarzenie 193 (kolor klucza)
  obsługuje gracz przy próbie otwarcia (`NfPlayer`), nie same drzwi.

**Bazy** **[kod]**: silnik sam rejestruje dwa wewnętrzne typy pojazdów (AfEngine 0x10027034):
`GuAllyBase` (drużyna 1, eskadra `SQUAD_ALLYBASE` = 1990) i `GuAxisBase` (3, `SQUAD_AXISBASE` = 1991).
W poziomach odpowiadają im obiekty `ally_base.object`/`axis_base.object` (`TYPE toy`).
Dlatego `TriggerSquadKilled(SQUAD_ALLYBASE, TEAM_USAF)` w skryptach oznacza „baza zniszczona”. Gdy eskadra jest pusta,
pierwsze zniszczenie dowolnego pojazdu odpala ten wyzwalacz (`NfTrigger::Event`, przypadek 147).

Zachowanie samego AI (`AfAI::Refresh`, kolejka zadań `AfAItaskScheduler`) pozostaje do rozebrania.
Prototyp używa uproszczonego pilota.

## Konwersje typów i `+` na napisach (Etap 25)

- VM AfEngine (`sub_10069f10`) ma osobne operacje konwersji **[kod]**: 58 float→int (`_ftol`), 59 int→float,
  60 napis→int (`atoi`), 61 int→napis (`_itoa`), 62 napis→float (`atof`), 63 float→napis (`sprintf "%.2f"`),
  57 łączenie napisów (`strcpy` + `strcat`).
- **Napis + liczba daje liczbę**, nie napis **[pomiar w oryginale]**: `Log("OAFW " + i + " v=" + GetSpeed(u) + …)`
  wypisało `101.00`, `102.00`, … — każdy napis zamieniony na 0, całość zsumowana i sformatowana `%.2f`.
  Łączenie działa tylko dla napis + napis. Liczbę na napis zamienia się przez `"" + x`? — **nie**: to też daje
  liczbę; jedyna droga do napisu to przekazanie liczby tam, gdzie oczekiwany jest napis (np. `Log(x)`).
- Oryginał miesza przy tym bity int/float: `"" + IsOnGround(u)` (int) dawał czasem śmieci rzędu 1e30.
  Nasza VM tego nie odtwarza.
- `libs/oaafs` (od Etapu 25): napis + liczba → konwersja napisu do typu liczby (int albo float), suma.

## Własna implementacja (`libs/oaafs`, `tools/afsc`)

Kompilator i maszyna wirtualna AFS w C++20, napisane od zera na podstawie powyższych ustaleń (bez kodu oryginału).
Kod bajtowy jest własny (70 operacji, w tym jawne konwersje napis→liczba), nie kopia formatu z `AfEngine.dll`.

- **Kompilator** (`compile_file`/`compile_source`): lekser z `#include` (ścieżki bez rozróżniania wielkości liter,
  `#include "@nazwa"` z `CompileOptions::predefs`), parser zstępujący, generator z koercjami typów.
  Przedefiniowany obiekt zastępuje wcześniejszy (ostrzeżenie). Napis podany tam, gdzie oczekiwana liczba, jest
  zamieniany jak `atoi` z ostrzeżeniem — potrzebne dla błędu w `AxisMission8` (`DoorLock("door_garage", …)`).
- **Maszyna wirtualna** (`Vm`): obiekt → proces → wątki, `refresh(dt)` w kolejności utworzenia,
  `action` co 0,25 s, `sync` co 0,5 s, `timer`, `solitare` (pomijanie zajętego bloku), `kill` procesu,
  zdarzenia ze skryptu synchronicznie do pierwszego `wait`, `Call` jako nowy proces startujący w kolejnym odświeżeniu.
  Limit 1 mln instrukcji na przebieg wątku i głębokość wywołań 64 (ochrona przed zapętleniem).
- **Host** (`Host`): wszystkie funkcje wbudowane poza `Call` trafiają do aplikacji (`call`), wyzwalacze odpytywane
  przez `trigger_fired`. Tabela 74 funkcji generowana z `work/research/afs_builtins.json`.
- **`afsc`**: `afsc [-I kat] [-D nazwa=wartość] [--dump] [--run s] [--dt s] [--object nazwa]
  [--fire-all-at s] [--fire nazwa|rodzaj@s] [--quiet] plik.afs` — kompiluje, opcjonalnie zrzuca kod
  i uruchamia misję z atrapą hosta (UID aktorów, uchwyty wyzwalaczy, wynik misji; teksty CP1252 → UTF-8).

### Weryfikacja (2026-11-21)

- **52/52 skrypty kompilują się bez błędów:** 40 w `Game\Missions` (20 misji + 20 `_setup`),
  11 poziomów użytkownika `User\Save\Levels`, `Multiplayer.afs` z każdym z 11 poziomów
  (`-I User/Save/Levels -D userlevel=<plik>.afs`).
- **AlliedMission1, przebieg sterowany:** komunikaty 1100–1112, 1000–1002 z opóźnieniami odpytywania ~0,25 s;
  po `--fire 20@55 --fire TriggerStaticSphere@62` → `Message(1003)`, `give_medal medal_1b`, `MissionSuccess(1)`.
- **Wszystkie 20 misji kampanii z `--fire-all-at 20`:** 14 × `MissionSuccess`, 6 × `MissionFail`
  (AlliedMission6, 8, AxisMission3, 6, 8, 10 — odpalają się też wyzwalacze śmierci gracza), 0 błędów wykonania.

Przykład: `build/tools/afsc/afsc -I Game/Missions --run 80 --fire 20@55 --fire TriggerStaticSphere@62 Game/Missions/AlliedMission1.afs`
(uruchamiane w `work/extracted/Resource`).

## Otwarte

Stan po przeglądzie dokumentów (Etap 258):
- ~~Wynik `GetTeam`/`GetSquad` widziany przez skrypt~~ — bez znaczenia: żaden skrypt misji ani zapis poziomu
  użytkownika ich nie wywołuje [pomiar danych `work/extracted`].
- ~~Zachowanie AI i znaczenie id w `AISetProperty`~~ — AIR_AI.md (R13, Etapy 211–220; `AISetProperty` 0 = `+0x7c4`,
  1 = bronie dodatkowe).
- ~~Sojusze drużyn~~ — relacji nie ma: wybór celu porównuje numer drużyny (GetTeamId `+0x8c`), a `TEAM_RAF` w kampanii
  nie występuje (WEAPONS.md „Etap 71”, BINARIES.md pole `+0xe4`) [kod].
- ~~`task`, `sync(warunek, czas)`~~ — `task` nieużywane (wyżej); `sync` z limitem z kodu (Etap 257); `RefreshAll(dt)` —
  odświeżenie misji (sekcja „Wykonanie”).
- Porównanie przebiegu `oaafs` z oryginałem w grze (kolejność komunikatów, czasy) — pośrednio przez regresję misji
  i pomiary w Wine; pełnego zapisu kolejności komunikatów z oryginału nie wykonano.

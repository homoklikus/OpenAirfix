# Skrypty badawcze

Jednorazowe narzędzia do analizy plików wykonywalnych gry (`docs/BINARIES.md`). Nie są częścią budowania ani
zależnością uruchomieniową. Czytają oryginały tylko do odczytu.

| Skrypt | Wynik |
|---|---|
| `afs_builtins.py <AfEngine.dll> <wynik.json>` | tabela funkcji wbudowanych AFS z kodu `SetupAfFunctions`/`SetupAfServerFunctions` (wymaga `capstone`) |
| `aircraft_types.py <AirCraft.type> <katalog>` | parametry 17 samolotów z `typeCreate` + przeliczone statystyki GUI → `aircraft_types.json`/`.md` (wymaga `capstone`) |
| `angr_decompile.py <plik> <adres>` | pseudokod C jednej funkcji przez angr (gdy Ghidra nie utworzyła funkcji, np. metody osiągalne tylko z vtable); wymaga `pip install angr` — uruchamiane poza projektem |

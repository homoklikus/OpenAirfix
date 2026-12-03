class_name OaRand
extends RefCounted
# Etap 225 (R81): jeden ciąg MSVCRT rand() dla wszystkich losowań rozgrywki [kod].
# Dogfighter.exe woła raz srand(timeGetTime()) (0x41609e), a exe, AfEngine.dll, AfFX.type, AirCraft.type i pozostałe
# typy biorą rand() z tego samego MSVCRT.dll (importy rand / srand): x = x·214013 + 2531011, wynik (x >> 16) & 0x7fff.
# Port: stan trzyma OaAircraft (C++, też odbudowa ciągu +0x568), ziarno z zegara albo --seed (mission_game.gd).
# Kolejność wywołań różni się od oryginału (inne pętle, inne chwile), więc ciąg nie odtwarza gry liczba w liczbę
# [uproszczenie]; wspólne są zakres 0…32767, ziarno raz na uruchomienie i powtarzalność z --seed.
# Poza ciągiem zostają: menu (frontend, edytor domu), GUID serwera (UuidCreate w oryginale) i tło ekranu ładowania.

# rand(): 0…32767
static func rand() -> int:
	return OaAircraft.msvcrt_rand()

# rand()/32767 — postać „rand()·x/32767” z kodu (0…1 włącznie)
static func randf() -> float:
	return float(OaAircraft.msvcrt_rand()) / 32767.0

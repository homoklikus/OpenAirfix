#!/usr/bin/env python3
"""Dekompilacja jednej funkcji przez angr (badawczo, tylko odczyt).

Użycie: angr_decompile.py <plik PE> <adres hex>  > wynik.c
Przydatne dla metod wirtualnych, których Ghidra nie rozpoznała jako funkcji.
Wynik to przybliżony pseudokod — kod x87 bywa niejednoznaczny; każdy wniosek sprawdzać na asemblerze.
"""
import logging
import sys

import angr

logging.getLogger('angr').setLevel(logging.ERROR)
proj = angr.Project(sys.argv[1], auto_load_libs=False)
addr = int(sys.argv[2], 16)
cfg = proj.analyses.CFGFast(normalize=True, function_starts=[addr], data_references=True)
func = cfg.kb.functions.get(addr)
print(f'// {sys.argv[1]} @ {addr:#x}: {len(list(func.blocks))} bloków, {func.size} B')
dec = proj.analyses.Decompiler(func, cfg=cfg.model)
print(dec.codegen.text if dec.codegen else '// brak wyniku')

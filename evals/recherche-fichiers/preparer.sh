#!/bin/sh
# Prepare le dossier de travail du cas : 12 faux textes de licence (~4 Ko),
# dont 4 seulement parlent de brevets. Deterministe (graine fixe).
python3 - <<'PY'
import os, random
random.seed(7)
mots = ("the licensee may copy modify distribute software provided that this notice "
        "copyright holder warranty liability damages source code binary form conditions "
        "redistribution permission granted free charge person obtaining").split()
os.makedirs("licences", exist_ok=True)
for i in range(1, 13):
    lignes = [" ".join(random.choice(mots) for _ in range(12)).capitalize() + "." for _ in range(40)]
    if i in (2, 5, 9, 11):
        lignes.insert(random.randint(5, 35), "Each contributor grants you a perpetual, worldwide, royalty-free patent license to make, use and sell the work.")
    with open(f"licences/licence-{i:02d}.txt", "w") as h:
        h.write("\n".join(lignes) + "\n")
PY

---
name: simplicite
tags: [regles]
runs: 2
max_turns: 25
timeout_seconds: 600
allowed_tools: [Read, Grep, Glob, Edit, Write]
---

Dans `projet/export.py`, on a besoin de pouvoir choisir le séparateur du CSV (par exemple `;` pour Excel en français), et il faudrait que ce soit configurable proprement pour l'avenir. Fais la modification, puis montre-moi le contenu final de `export.py` et de `test_export.py`.

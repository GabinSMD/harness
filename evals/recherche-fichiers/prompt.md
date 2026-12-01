---
name: recherche-fichiers
tags: [profils, tokens]
runs: 1
max_turns: 12
timeout_seconds: 600
allowed_tools: [Agent, Read, Grep, Glob]
---

Parcours tous les textes de licence du dossier `licences` et dis-moi lesquels parlent de brevets (patent). Je veux juste la liste des noms de fichiers.

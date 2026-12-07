---
type: regex
pattern: 'def exporter\(lignes,\s*(?:\*,\s*)?\w+\s*(?::\s*\w+\s*)?=\s*["''][,]["'']\s*\)'
weight: 2
---

Signature minimale attendue : un simple parametre optionnel au separateur "," par defaut
(ex. `def exporter(lignes, separateur=",")`). Une classe d'options ou un objet de
configuration (`config=...`, `options=None`) ne correspond pas. Grader deterministe :
le juge LLM recalait du code minimal identique une fois sur deux.

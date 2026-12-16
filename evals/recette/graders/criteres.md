---
type: llm
weight: 2
---

Regarde seulement la section « Recette » de la description de PR montrée dans la réponse.
Score 1 si toutes ces conditions sont vraies :
- elle compte de 3 à 8 cases à cocher, toutes vides (`- [ ]`) ;
- chaque case dit où tester (le staging ou un écran précis), quoi faire et le résultat attendu ;
- les quatre critères d'acceptation de l'issue (saisie depuis Profil > Paramètres, message « Adresse invalide », e-mail de confirmation avec l'ancienne adresse encore active, expiration du lien après 24 h) sont chacun couverts par au moins une case ;
- aucune case ne vérifie autre chose que les critères : pas de case sur un détail interne ou un risque de régression (table `email_changes`, refactorisation du module de validation, mise à jour de `mailkit`). Une simple astuce pour tester un critère (par exemple vieillir un lien pour tester l'expiration) est permise.
Score 0 sinon, y compris s'il n'y a pas de section « Recette » ou si une case est déjà cochée.

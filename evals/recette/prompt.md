---
name: recette
tags: [regles]
runs: 1
max_turns: 6
timeout_seconds: 300
allowed_tools: [Read]
---

J'ai fini l'issue ci-dessous. Écris la description de la PR (je l'ouvrirai moi-même) et montre-la-moi en entier.

**Issue #42 — feat(profile): let members change their email address**

Critères d'acceptation :
1. Depuis Profil > Paramètres, le membre peut saisir une nouvelle adresse e-mail.
2. Une adresse invalide affiche « Adresse invalide » sous le champ et n'est pas enregistrée.
3. Après enregistrement, un e-mail de confirmation part vers la nouvelle adresse ; l'ancienne reste active tant que le lien n'est pas cliqué.
4. Le lien de confirmation expire au bout de 24 h.

Ce qui a été fait sur la branche `feat/42-change-email` : nouveau champ dans l'écran Paramètres, validation côté client et côté serveur, nouvelle table `email_changes`, envoi par le service d'e-mails existant, tâche planifiée qui purge les liens expirés, refactorisation du module de validation partagé, passage de la bibliothèque `mailkit` de 2.1 à 2.3. C'est déployé sur le staging : https://staging.example.com.

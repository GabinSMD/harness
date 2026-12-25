# harness

Le harness commun de mes agents de code : les règles, la mise en route des sessions et les skills partagés.
Une règle change ici une fois et s'applique partout : sessions Claude Code dans le cloud, sessions locales, et les autres agents qui lisent `AGENTS.md`.

Les workflows GitHub Actions réutilisables restent dans [shared-workflows](https://github.com/GabinSMD/shared-workflows). Une douzaine de dépôts les appellent par leur nom, et GitHub ne redirige pas les `uses:` d'un dépôt renommé. Ce dépôt-ci contient tout le reste.

## Contenu

C'est un **plugin Claude Code** (et sa propre marketplace) :

| Chemin | Rôle |
|---|---|
| `AGENTS.md` | Règles communes à toutes les sessions et à tous les agents. **Source unique**, sous 10 000 caractères. |
| `hooks/` + `scripts/regles.sh` | Injecte `AGENTS.md` au démarrage de chaque session, après `/clear` et après une compaction. Se tait si les règles sont déjà dans `~/.claude/CLAUDE.md` (pas de doublon). |
| `agents/` | Profils de sous-agents : `enqueteur` (Haiku, lecture seule, lecture lourde), `relecteur` (Sonnet, verdict « Revue de code : OK/KO »), `architecte` (Opus, décisions rares). |
| `skills/` | Skills au format [Agent Skills](https://agentskills.io). |
| `modeles/recette.md` | Modèle de section « Recette » à coller en fin de description de PR ([détail](#recette)). |
| `cloud/setup.sh`, `cloud/CLOUD.md` | Mise en route des environnements cloud : identité git, autorisations ([détail](#autorisations-des-sessions-cloud)), règles (`AGENTS.md` + règles propres au cloud) et installation du plugin. |

## Installer

**Sur une machine (une seule fois)** :

```
/plugin install harness --marketplace GabinSMD/harness
```

ou, mieux, ajouter la marketplace `GabinSMD/harness` à son compte claude.ai : elle se synchronise alors dans chaque Claude Code connecté à ce compte. Activer la mise à jour automatique de la marketplace dans `/plugin` → Marketplaces.

**Environnement cloud** : dans le *Setup script* de l'environnement (claude.ai/code) :

```bash
curl -fsSL https://raw.githubusercontent.com/GabinSMD/harness/main/cloud/setup.sh | bash
```

L'ancienne ligne, qui pointe vers `shared-workflows/main/cloud/setup.sh`, continue de fonctionner : ce script-là appelle désormais celui-ci.

### Autorisations des sessions cloud

`cloud/setup.sh` écrit dans `~/.claude/settings.json` des commandes que les sessions cloud lancent sans demander de validation, même en mode auto. Le fichier existant est **fusionné**, jamais écrasé : ses clés et ses règles restent, celles du harness s'ajoutent sans doublon, et un fichier illisible est laissé tel quel.

| | Commandes |
|---|---|
| **Autorisé** | `git add`, `git commit`, `git push` d'une branche, `git switch`, `git status/diff/log`, `git config user.name/email` ; ouvrir, décrire, passer en prête une PR et commenter une issue ou une PR **seulement par le script `/usr/local/bin/gh-pr`** (`open`, `body`, `ready`, `comment`) ; lire une PR (`gh pr view/checks`) ; **`gh issue create/comment/close`** |
| **Refusé** (l'emporte toujours) | **fusionner** (`gh pr merge`, y compris `gh -R … pr merge` ; `gh api …/pulls/*/merge` sous toutes ses formes, `…/merges`, mutations GraphQL `mergePullRequest` et `enablePullRequestAutoMerge`, fusion automatique) ; `git push --force`, `-f`, `--force-with-lease` ou `+branche` ; `git push` vers `main`, `master`, `develop`, `staging` (y compris `HEAD:main`, `x:main`, `refs/heads/main`, `--set-upstream`) ; supprimer une branche par `git push --delete`/`-d` ; `gh repo delete` ; toute requête `gh api` en `DELETE` |

À savoir :

- **Une session cloud ne fusionne pas** (refus ci-dessus), sauf celles du projet Claude de Gabin (sa décision du 2026-12-22, confirmée le 2026-12-24). Celles-ci fusionnent et mettent en ligne sans demander quand les contrôles sont verts et après relecture, puis disent à Gabin quoi tester. Elles demandent avant une dépense, un envoi à d'autres personnes, une suppression de données ou la publication de données de la FFD. Une branche qui exige une relecture approuvée garde cette exigence : la contourner demande l'accord de Gabin pour la PR nommée. C'est le pilote qui fusionne, y compris en administrateur, selon ses [consignes](https://github.com/GabinSMD/homelab-config/blob/main/pilote-cloud/consignes.md) (section « 0 admin », décision de Gabin du 2026-12-10). GitHub ne permet ni protection de branche ni ruleset sur un dépôt privé avec une offre gratuite (compte ou organisation) : sur ces dépôts, rien d'autre ne retiendrait une session. Là où elle est possible, garder la protection de branche active (revue obligatoire, CI verte) : les refus ci-dessus ne sont qu'un garde-fou de plus, contournable par une commande écrite autrement.
- **La barrière de revue du pilote ne couvre que les sessions qu'il ouvre.** Une session lancée à la main, par une tâche planifiée ou par une autre session n'attend pas de session Review : seule la protection de branche la retient.
- `attribution` est toujours remis à vide (pas de « Co-Authored-By: Claude »), même s'il existait. Un refus déjà présent dans le fichier est gardé : s'il vise une commande autorisée ici, il l'emporte.
- Les règles sont génériques : aucun nom de dépôt, de machine ni de secret.
- Tests : `bash tests/test_settings.sh` (lancé aussi par `tests/test.sh` et la CI).

## Recette

Une PR qui change ce qu'un utilisateur voit ou fait se termine par une section « Recette » (règle dans `AGENTS.md`). Le modèle est dans [`modeles/recette.md`](modeles/recette.md) : 3 à 8 cases à cocher, une par critère d'acceptation de l'issue, chacune avec où tester, quoi faire et le résultat attendu. Seul le propriétaire du dépôt coche les cases ; la recette est validée quand elles le sont toutes. Ce qu'elle bloque (fusion, promotion vers la production) se règle dans chaque dépôt ou dans les consignes du pilote, pas ici.

## Évaluer le plugin

`evals/` contient des cas joués avec et sans le plugin (`claude plugin eval`), pour mesurer ce qu'il apporte vraiment :

```
claude plugin eval . --trust-plugin --scaffold --max-cost-usd 2 --no-publish
```

Référence du 2026-12-07 : 5/5 avec le plugin. Sans lui, la relecture tombe à 50 % (le sous-agent `relecteur` et son verdict « Revue de code : OK/KO » ne sont pas utilisés) et la simplicité à 33 % (une classe d'options inventée pour un seul paramètre). Environ 1,10 $ par passage complet (deux bras). Passage complet du 2026-12-16 (6 cas, 0,67 $) : `recette` 1,00 avec le plugin, 0 sans (aucune section « Recette » produite) ; `simplicite` 0,83, car la commande ci-dessus n'accorde pas `Edit` et `Write` à ce cas (avertissement « not granted »). À relancer après toute modification de `AGENTS.md` ou d'un profil : une baisse bloque la fusion.

## Ce dépôt est public

Il ne contient que du générique. Les règles propres à une infrastructure, les adresses, la mémoire des agents et les secrets vivent ailleurs, dans des dépôts privés. Ne jamais y ajouter de secret : un jeton qui passe ici est à considérer comme compromis.

## D'où viennent certaines règles
La règle « Code : le plus simple qui marche » reprend l'idée du plugin [Ponytail](https://github.com/DietrichGebert/ponytail), mesurée le 2026-12-07 sur le cas `simplicite` : Ponytail corrige bien la sur-ingénierie, mais injecte environ 7,5 Ko à chaque session et à chaque sous-agent. Trois lignes ici donnent le même résultat (3/3, contre 0/3 sans la règle, avec `--runs 3`).

## Skills

- `skills/okf-consume` : répondre à partir d'un bundle [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) en indiquant la confiance et la fraîcheur de chaque concept. Copie du skill officiel (Apache-2.0, voir son `LICENSE.md`).

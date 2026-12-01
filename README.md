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
| `cloud/setup.sh`, `cloud/CLOUD.md` | Mise en route des environnements cloud : identité git, autorisations, règles (`AGENTS.md` + règles propres au cloud) et installation du plugin. |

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

## Évaluer le plugin

`evals/` contient des cas joués avec et sans le plugin (`claude plugin eval`), pour mesurer ce qu'il apporte vraiment :

```
claude plugin eval . --trust-plugin --scaffold --max-cost-usd 2 --no-publish
```

Référence du 2026-12-01 : 4/4 avec le plugin ; sans lui, la relecture tombe à 50 % (le sous-agent `relecteur` et son verdict « Revue de code : OK/KO » ne sont pas utilisés). Environ 0,60 $ par passage complet (deux bras). À relancer après toute modification de `AGENTS.md` ou d'un profil : une baisse bloque la fusion.

## Ce dépôt est public

Il ne contient que du générique. Les règles propres à une infrastructure, les adresses, la mémoire des agents et les secrets vivent ailleurs, dans des dépôts privés. Ne jamais y ajouter de secret : un jeton qui passe ici est à considérer comme compromis.

## Skills

- `skills/okf-consume` : répondre à partir d'un bundle [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) en indiquant la confiance et la fraîcheur de chaque concept. Copie du skill officiel (Apache-2.0, voir son `LICENSE.md`).

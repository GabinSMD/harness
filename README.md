# harness

Le harness commun de mes agents de code : les règles, la mise en route des sessions et les skills partagés.
Une règle change ici une fois et s'applique partout : sessions Claude Code dans le cloud, sessions locales, et les autres agents qui lisent `AGENTS.md`.

Les workflows GitHub Actions réutilisables restent dans [shared-workflows](https://github.com/GabinSMD/shared-workflows). Une douzaine de dépôts les appellent par leur nom, et GitHub ne redirige pas les `uses:` d'un dépôt renommé. Ce dépôt-ci contient tout le reste.

## Contenu

| Chemin | Rôle |
|---|---|
| `AGENTS.md` | Règles communes à tous les agents : branches et PR, identité des commits, git une commande à la fois, une session par tâche, passation. **Source unique.** |
| `cloud/setup.sh` | Script de mise en route des environnements cloud Claude Code : identité git, autorisations, et `AGENTS.md` installé comme `~/.claude/CLAUDE.md`. |
| `skills/` | Skills au format [Agent Skills](https://agentskills.io), utilisables par Claude Code et par tout agent compatible. |

## Mettre en route un environnement cloud

Dans le *Setup script* de l'environnement (claude.ai/code) :

```bash
curl -fsSL https://raw.githubusercontent.com/GabinSMD/harness/main/cloud/setup.sh | bash
```

L'ancienne ligne, qui pointe vers `shared-workflows/main/cloud/setup.sh`, continue de fonctionner : ce script-là appelle désormais celui-ci.

## Ce dépôt est public

Il ne contient que du générique. Les règles propres à une infrastructure, les adresses, la mémoire des agents et les secrets vivent ailleurs, dans des dépôts privés. Ne jamais y ajouter de secret : un jeton qui passe ici est à considérer comme compromis.

## Skills

- `skills/okf-consume` : répondre à partir d'un bundle [Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) en indiquant la confiance et la fraîcheur de chaque concept. Copie du skill officiel (Apache-2.0, voir son `LICENSE.md`).

#!/bin/bash
# Script de setup des environnements cloud Claude Code (claude.ai/code).
# Chaque environnement cloud l'appelle avec une seule ligne dans son Setup script :
#   curl -fsSL https://raw.githubusercontent.com/GabinSMD/harness/main/cloud/setup.sh | bash
# (l'ancienne URL shared-workflows/main/cloud/setup.sh redirige ici)
# Exécuté en root sur la VM Ubuntu avant le lancement de Claude Code.

# 1. Identité git : les commits sont à ton nom, pas « Claude »
git config --global user.name "Gabin SIMOND"
git config --global user.email "59763102+GabinSMD@users.noreply.github.com"
#    La plateforme pose aussi « Claude <noreply@anthropic.com> » dans le dépôt
#    cloné, et cette config locale l'emporte sur la globale. Les variables
#    d'environnement, elles, l'emportent sur toute config : on les exporte dans
#    les profils du shell, pour que le commit soit au bon nom même si la
#    session oublie de corriger la config du dépôt.
for profil in ~/.bashrc ~/.profile ~/.zshenv; do
  grep -q 'GIT_AUTHOR_NAME=' "$profil" 2>/dev/null || cat >> "$profil" <<'EOF'
export GIT_AUTHOR_NAME="Gabin SIMOND"
export GIT_AUTHOR_EMAIL="59763102+GabinSMD@users.noreply.github.com"
export GIT_COMMITTER_NAME="Gabin SIMOND"
export GIT_COMMITTER_EMAIL="59763102+GabinSMD@users.noreply.github.com"
EOF
done

# 2. Pas de ligne « Co-Authored-By: Claude » dans les commits et PR, et droit
#    de livrer sans demander : committer, pousser une branche de travail,
#    ouvrir une PR. Sans ces règles, une session lancée par une tâche planifiée
#    ou par une autre session s'arrête, correctif prêt, avant le commit
#    (constaté le 19/11/2026 sur ecole-saas #450).
#    `git config user.name/email` en fait partie : la plateforme pose
#    « Claude <noreply@anthropic.com> » dans le dépôt cloné, et la règle
#    « Identité des commits » ci-dessous demande de la corriger avant le
#    premier commit. Sans cette autorisation, la commande enchaînée
#    (config + add + commit) est refusée en bloc (ecole-saas #428, 23/11/2026).
#    Interdits quoi qu'il arrive : forcer un push, pousser sur une branche
#    longue, fusionner une PR. La vraie barrière reste la protection de
#    branche du dépôt : ces refus ne sont qu'un garde-fou de plus.
mkdir -p ~/.claude
cat > ~/.claude/settings.json <<'EOF'
{
  "attribution": { "commit": "", "pr": "" },
  "permissions": {
    "allow": [
      "Bash(git config user.name:*)",
      "Bash(git config user.email:*)",
      "Bash(git status:*)",
      "Bash(git diff:*)",
      "Bash(git log:*)",
      "Bash(git add:*)",
      "Bash(git commit:*)",
      "Bash(git switch:*)",
      "Bash(git push:*)",
      "Bash(gh pr create:*)",
      "Bash(gh pr edit:*)",
      "Bash(gh pr comment:*)",
      "Bash(gh pr view:*)",
      "Bash(gh pr checks:*)",
      "Bash(gh api -X PATCH repos/*/pulls/*:*)",
      "Bash(gh issue create:*)"
    ],
    "deny": [
      "Bash(git push --force:*)",
      "Bash(git push -f:*)",
      "Bash(git push --force-with-lease:*)",
      "Bash(git push origin main:*)",
      "Bash(git push origin master:*)",
      "Bash(git push origin develop:*)",
      "Bash(git push origin staging:*)",
      "Bash(git push -u origin main:*)",
      "Bash(git push -u origin develop:*)",
      "Bash(gh pr merge:*)"
    ]
  }
}
EOF

# 3. Instructions personnelles chargées dans toutes les sessions cloud
# Source unique : AGENTS.md du depot harness, le meme fichier que lisent les
# autres agents (penny, Hermes). Un echec de telechargement ne bloque pas le
# demarrage de la session : il le signale et garde la version precedente.
if curl -fsSL --retry 3 https://raw.githubusercontent.com/GabinSMD/harness/main/AGENTS.md -o ~/.claude/CLAUDE.md.tmp; then
  mv ~/.claude/CLAUDE.md.tmp ~/.claude/CLAUDE.md
else
  rm -f ~/.claude/CLAUDE.md.tmp
  echo "harness/setup.sh : AGENTS.md injoignable, regles personnelles non mises a jour" >&2
fi

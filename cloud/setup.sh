#!/bin/bash
# Script de setup des environnements cloud Claude Code (claude.ai/code).
# Chaque environnement cloud l'appelle avec une seule ligne dans son Setup script :
#   curl -fsSL https://raw.githubusercontent.com/GabinSMD/harness/main/cloud/setup.sh | bash
# (l'ancienne URL shared-workflows/main/cloud/setup.sh redirige ici)
# Exécuté en root sur la VM Ubuntu avant le lancement de Claude Code.

# Autorisations des sessions cloud, écrites dans ~/.claude/settings.json.
# Pas de ligne « Co-Authored-By: Claude » dans les commits et PR, et droit de
# livrer sans demander : committer, pousser une branche de travail, ouvrir,
# passer en prête une PR, commenter, créer et fermer une issue.
# Sans ces règles, une session en mode auto s'arrête sur des étapes de routine
# et attend une validation (constaté le 19/11/2026 sur ecole-saas #450 ; issue #4).
# `git config user.name/email` en fait partie : la plateforme pose
# « Claude <noreply@anthropic.com> » dans le dépôt cloné, et la règle
# « Identité des commits » demande de la corriger avant le premier commit
# (ecole-saas #428, 23/11/2026).
# Ouvrir, décrire et passer en prête une PR : `gh pr …` échoue dans le cloud
# (GraphQL indisponible, issue #9) et une règle `gh api` à joker peut viser
# n'importe quel endpoint (revue de #10). Seul le script /usr/local/bin/gh-pr
# (cloud/gh-pr, installé en root en section 2) est autorisé, une règle par
# sous-commande : open, body, ready, comment (issue #11). Il construit l'appel
# REST lui-même. Les règles `gh pr create/edit/comment/ready` directes sont
# retirées (issue #18) ; restent `gh pr view` et `gh pr checks`, en lecture, que
# gh-pr ne couvre pas.
# Refusés aussi, quel que soit l'ordre des arguments : écrire une revue
# (approbation), toucher aux refs git, à la protection de branche, transférer
# le dépôt, écrire un fichier par l'API (contents), lancer un workflow.
# Refusés quoi qu'il arrive : fusionner une PR (gh pr merge, API REST, fusion
# automatique), forcer un push, pousser sur une branche longue, supprimer un
# dépôt, toute requête `gh api` en DELETE. Un refus l'emporte sur une
# autorisation. Une session cloud ne fusionne jamais : c'est le pilote qui
# fusionne, selon ses consignes (issue #18). Un dépôt privé sur offre gratuite
# ne peut pas avoir de protection de branche, rien d'autre n'y retiendrait une
# session (issue #6). Là où elle existe, la protection de branche reste la vraie
# barrière : ces règles ne sont qu'un garde-fou de plus.
# Le fichier existant est fusionné, jamais écrasé : ses clés et ses règles sont
# gardées, celles du harness sont ajoutées sans doublon. S'il est illisible, il
# est laissé tel quel.
HARNESS_SETTINGS='{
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
      "Bash(gh pr view:*)",
      "Bash(gh pr checks:*)",
      "Bash(/usr/local/bin/gh-pr open:*)",
      "Bash(/usr/local/bin/gh-pr body:*)",
      "Bash(/usr/local/bin/gh-pr ready:*)",
      "Bash(/usr/local/bin/gh-pr comment:*)",
      "Bash(gh issue create:*)",
      "Bash(gh issue comment:*)",
      "Bash(gh issue close:*)"
    ],
    "deny": [
      "Bash(git push --force:*)",
      "Bash(git push -f:*)",
      "Bash(git push --force-with-lease:*)",
      "Bash(git push * --force*)",
      "Bash(git push * -f*)",
      "Bash(git push * --force-with-lease*)",
      "Bash(git push * +*)",
      "Bash(git push origin main:*)",
      "Bash(git push origin master:*)",
      "Bash(git push origin develop:*)",
      "Bash(git push origin staging:*)",
      "Bash(git push -u origin main:*)",
      "Bash(git push -u origin master:*)",
      "Bash(git push -u origin develop:*)",
      "Bash(git push * HEAD:main*)",
      "Bash(git push * HEAD:master*)",
      "Bash(git push * HEAD:develop*)",
      "Bash(git push * *:main*)",
      "Bash(git push * *:refs/heads/main*)",
      "Bash(git push --set-upstream origin main*)",
      "Bash(git push * *:master*)",
      "Bash(git push * *:refs/heads/master*)",
      "Bash(git push --set-upstream origin master*)",
      "Bash(git push * *:develop*)",
      "Bash(git push * *:refs/heads/develop*)",
      "Bash(git push --set-upstream origin develop*)",
      "Bash(git push * *:staging*)",
      "Bash(git push * *:refs/heads/staging*)",
      "Bash(git push --set-upstream origin staging*)",
      "Bash(git push -u origin staging*)",
      "Bash(git push --delete*)",
      "Bash(git push * --delete*)",
      "Bash(git push -d *)",
      "Bash(git push * -d *)",
      "Bash(gh pr merge:*)",
      "Bash(gh api repos/*/pulls/*/merge*)",
      "Bash(gh api * repos/*/pulls/*/merge*)",
      "Bash(gh api repos/*/pulls/*/ccr/auto_merge*)",
      "Bash(gh api * repos/*/pulls/*/ccr/auto_merge*)",
      "Bash(gh * pr merge*)",
      "Bash(gh api *pulls/*/merge*)",
      "Bash(gh api *repos/*/merges*)",
      "Bash(gh api *mergePullRequest*)",
      "Bash(gh api *enablePullRequestAutoMerge*)",
      "Bash(gh api -X POST *pulls/*/reviews*)",
      "Bash(gh api* -X*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* -X*)",
      "Bash(gh api* --method*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* --method*)",
      "Bash(gh api* -f*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* -f*)",
      "Bash(gh api* -F*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* -F*)",
      "Bash(gh api* --field*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* --field*)",
      "Bash(gh api* --raw-field*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* --raw-field*)",
      "Bash(gh api* --input*pulls/*/reviews*)",
      "Bash(gh api*pulls/*/reviews* --input*)",
      "Bash(gh api *git/refs*)",
      "Bash(gh api *branches/*/protection*)",
      "Bash(gh api */transfer*)",
      "Bash(gh api *actions/workflows/*/dispatches*)",
      "Bash(gh api* -X*/contents/*)",
      "Bash(gh api*/contents/* -X*)",
      "Bash(gh api* --method*/contents/*)",
      "Bash(gh api*/contents/* --method*)",
      "Bash(gh repo delete:*)",
      "Bash(gh api -X DELETE:*)",
      "Bash(gh api -XDELETE:*)",
      "Bash(gh api --method DELETE:*)",
      "Bash(gh api --method=DELETE:*)",
      "Bash(gh api *-X=DELETE*)",
      "Bash(gh api *-X=delete*)",
      "Bash(gh api * -X DELETE*)",
      "Bash(gh api * -XDELETE*)",
      "Bash(gh api * --method DELETE*)",
      "Bash(gh api * --method=DELETE*)",
      "Bash(gh api -X delete*)",
      "Bash(gh api -Xdelete*)",
      "Bash(gh api --method delete*)",
      "Bash(gh api --method=delete*)",
      "Bash(gh api * -X delete*)",
      "Bash(gh api * -Xdelete*)",
      "Bash(gh api * --method delete*)",
      "Bash(gh api * --method=delete*)"
    ]
  }
}'

ecrire_settings() {
  mkdir -p "$HOME/.claude"
  HARNESS_SETTINGS="$HARNESS_SETTINGS" python3 - "$HOME/.claude/settings.json" <<'PY'
import json, os, sys
chemin = sys.argv[1]
harness = json.loads(os.environ["HARNESS_SETTINGS"])
cible = {}
if os.path.exists(chemin) and os.path.getsize(chemin) > 0:
    try:
        with open(chemin) as f:
            cible = json.load(f)
        if not isinstance(cible, dict):
            raise ValueError("pas un objet JSON")
    except ValueError as e:
        sys.exit(f"harness/setup.sh : {chemin} illisible ({e}), laissé tel quel")
cible["attribution"] = harness["attribution"]
perms = cible.setdefault("permissions", {})
if not isinstance(perms, dict) or not all(isinstance(perms.get(c, []), list) for c in ("allow", "deny")):
    sys.exit(f"harness/setup.sh : {chemin} a des permissions mal formées, laissé tel quel")
for cle in ("allow", "deny"):
    regles = perms.setdefault(cle, [])
    regles += [r for r in harness["permissions"][cle] if r not in regles]
tmp = chemin + ".tmp"
with open(tmp, "w") as f:
    json.dump(cible, f, indent=2, ensure_ascii=False)
    f.write("\n")
os.replace(tmp, chemin)
PY
}

# Sourcé (tests) : on s'arrête ici, rien n'est exécuté. Lancé par `| bash` ou
# `bash setup.sh` : la suite s'exécute.
if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "$0" ]; then
  return 0
fi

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

# 2. Autorisations (voir ecrire_settings ci-dessus), et le script gh-pr qu'elles
#    autorisent. La session tourne en root et pourrait le reecrire : ce qui l'en
#    empeche, c'est qu'aucune regle n'autorise cette ecriture (le mode auto la
#    juge), pas les droits du fichier.
ecrire_settings || echo "harness/setup.sh : autorisations non ecrites" >&2
BASE=https://raw.githubusercontent.com/GabinSMD/harness/main
GHPR_TMP=$(mktemp)
if curl -fsSL --retry 3 "$BASE/cloud/gh-pr" -o "$GHPR_TMP"; then
  install -m 755 -o root -g root "$GHPR_TMP" /usr/local/bin/gh-pr \
    || echo "harness/setup.sh : gh-pr non installe" >&2
else
  echo "harness/setup.sh : gh-pr injoignable, non installe" >&2
fi
rm -f "$GHPR_TMP"

# 3. Instructions personnelles chargées dans toutes les sessions cloud
# Regles : AGENTS.md (communes a toutes les sessions) + cloud/CLOUD.md (propres
# au cloud), ecrites dans ~/.claude/CLAUDE.md. Toujours ecrites ici, meme si le
# plugin s'installe : c'est le chemin le plus sur pour une session cloud (le
# hook du plugin se tait alors, pas de doublon). Un echec de telechargement ne
# bloque pas le demarrage : il le signale et garde la version precedente.
if curl -fsSL --retry 3 "$BASE/AGENTS.md" -o ~/.claude/AGENTS.tmp \
   && curl -fsSL --retry 3 "$BASE/cloud/CLOUD.md" -o ~/.claude/CLOUD.tmp; then
  { cat ~/.claude/AGENTS.tmp; echo; cat ~/.claude/CLOUD.tmp; } > ~/.claude/CLAUDE.md
else
  echo "harness/setup.sh : regles injoignables, ~/.claude/CLAUDE.md non mis a jour" >&2
fi
rm -f ~/.claude/AGENTS.tmp ~/.claude/CLOUD.tmp

# 4. Plugin harness : profils d'agents (enqueteur, relecteur, architecte) et
#    skills partages. Apres l'ecriture de settings.json (section 2), que
#    l'installation complete. Echec = session sans profils, pas bloquante.
if command -v claude >/dev/null 2>&1; then
  claude plugin marketplace add GabinSMD/harness >/dev/null 2>&1 || true
  claude plugin install harness@harness >/dev/null 2>&1 \
    || echo "harness/setup.sh : plugin harness non installe" >&2
else
  echo "harness/setup.sh : claude absent, plugin harness non installe" >&2
fi

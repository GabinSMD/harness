#!/usr/bin/env bash
# Tests de l'ecriture de ~/.claude/settings.json par cloud/setup.sh.
# Sans reseau, sans Claude Code : on source setup.sh (qui ne fait alors que
# definir ses fonctions) et on appelle ecrire_settings dans un HOME jetable.
set -u
cd "$(dirname "$0")/.." || exit 2
fail=0
ok() { echo "ok   $1"; }
ko() { echo "ECHEC $1"; fail=1; }

T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
S="$T/.claude/settings.json"

# shellcheck source=../cloud/setup.sh
. cloud/setup.sh
type ecrire_settings >/dev/null 2>&1 && ok "setup.sh sourcable, ecrire_settings definie" || { ko "ecrire_settings absente"; exit 1; }
[ ! -e "$T/.claude" ] && ok "sourcer setup.sh n'execute rien" || ko "sourcer setup.sh a ecrit quelque chose"

# Lit une valeur du JSON : jq-like minimal avec python3.
q() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' "$S" "$1"; }
has() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if sys.argv[3] in d["permissions"][sys.argv[2]] else 1)' "$S" "$1" "$2"; }

# 1. Sans fichier existant : JSON valide, autorisations et refus attendus.
HOME=$T ecrire_settings
python3 -m json.tool "$S" >/dev/null && ok "JSON produit valide" || ko "JSON produit invalide"
for r in "Bash(/usr/local/bin/gh-pr ready:*)" "Bash(gh issue close:*)" "Bash(gh issue comment:*)" \
         "Bash(gh issue create:*)" "Bash(/usr/local/bin/gh-pr comment:*)" "Bash(git push:*)"; do
  has allow "$r" && ok "autorise : $r" || ko "autorisation manquante : $r"
done
for r in "Bash(git push --force:*)" "Bash(git push -f:*)" "Bash(git push origin main:*)" \
         "Bash(git push origin master:*)" "Bash(git push origin develop:*)" \
         "Bash(gh repo delete:*)" "Bash(gh api -X DELETE:*)" "Bash(gh api --method DELETE:*)"; do
  has deny "$r" && ok "refuse : $r" || ko "refus manquant : $r"
done
# Une session cloud ne fusionne jamais (le pilote fusionne, issue #18) : un depot
# prive sur offre gratuite ne peut pas etre protege, rien d'autre ne retiendrait
# une session (issue #6).
has deny "Bash(gh pr merge:*)" && ok "gh pr merge refuse" || ko "gh pr merge non refuse"
has allow "Bash(gh pr merge:*)" && ko "gh pr merge encore autorise" || ok "gh pr merge absent des autorisations"
for r in "Bash(gh api repos/*/pulls/*/merge*)" "Bash(gh api * repos/*/pulls/*/merge*)" \
         "Bash(gh api repos/*/pulls/*/ccr/auto_merge*)" "Bash(gh api * repos/*/pulls/*/ccr/auto_merge*)" \
         "Bash(gh * pr merge*)" "Bash(gh api *pulls/*/merge*)" "Bash(gh api *repos/*/merges*)" \
         "Bash(gh api *mergePullRequest*)" "Bash(gh api *enablePullRequestAutoMerge*)"; do
  has deny "$r" && ok "refuse : $r" || ko "refus manquant : $r"
done
[ "$(q 'd["attribution"]')" = "{'commit': '', 'pr': ''}" ] && ok "attribution vide" || ko "attribution : $(q 'd.get("attribution")')"

# Claude Code lit un « * » interne comme un caractere ordinaire quand la regle
# finit par « :* » : la regle ne correspond alors a rien. Joker interne => « * » final.
mix=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(" ".join(r for k in ("allow","deny") for r in d["permissions"][k] if r.endswith(":*)") and "*" in r[:-3]))' "$S")
[ -z "$mix" ] && ok "aucune regle ne melange * et :*" || ko "regles inoperantes (* et :*) : $mix"
for r in "Bash(git push * --force*)" "Bash(gh api * -X DELETE*)" "Bash(gh api -X delete*)" \
         "Bash(git push * *:main*)" "Bash(git push * --delete*)"; do
  has deny "$r" && ok "refuse : $r" || ko "refus manquant : $r"
done

# 1 bis. Ordre des arguments de `gh api` en PATCH sur une PR (issue #9) : les
# formes que les sessions tapent sont autorisees, et la fusion reste refusee.
# Correspondance a la maniere de Claude Code : « X:* » = commence par X,
# sinon « * » = n'importe quelle suite de caracteres.
corresp() { python3 - "$S" "$1" "$2" <<'PY'
import json, re, sys
d = json.load(open(sys.argv[1])); cle, cmd = sys.argv[2], sys.argv[3]
def ok(r):
    m = r[5:-1]
    if m.endswith(":*"):
        return cmd.startswith(m[:-2])
    return re.fullmatch(".*".join(map(re.escape, m.split("*"))), cmd) is not None
sys.exit(0 if any(ok(r) for r in d["permissions"][cle] if r.startswith("Bash(")) else 1)
PY
}
# Revue de #10 : les regles `gh api` a joker sur les PR sont retirees, seul le
# script gh-pr (endpoint fixe) est autorise, une regle par sous-commande.
for r in "Bash(/usr/local/bin/gh-pr open:*)" "Bash(/usr/local/bin/gh-pr body:*)" \
         "Bash(/usr/local/bin/gh-pr ready:*)" "Bash(/usr/local/bin/gh-pr comment:*)"; do
  [ "$(q "d['permissions']['allow'].count('$r')")" = 1 ] && ok "autorise une fois : $r" || ko "absent ou en double : $r"
done
jok=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(" ".join(r for r in d["permissions"]["allow"] if r.startswith("Bash(gh api") and "pulls" in r))' "$S")
[ -z "$jok" ] && ok "aucune regle gh api a joker sur les PR" || ko "regles gh api sur les PR restantes : $jok"
for c in "/usr/local/bin/gh-pr open o/r fix/9-x main titre pr.md" \
         "/usr/local/bin/gh-pr body o/r 1 pr.md" "/usr/local/bin/gh-pr ready o/r 1" \
         "/usr/local/bin/gh-pr comment o/r 1 c.md"; do
  corresp allow "$c" && ! corresp deny "$c" && ok "autorise : $c" || ko "non autorise : $c"
done
# Issue #18 : seul gh-pr ecrit sur une PR ; les `gh pr` directs qu'il couvre
# (ouvrir, decrire, passer en prete, commenter) ne sont plus autorises. La
# lecture (`gh pr view`, `gh pr checks`), que gh-pr ne couvre pas, reste.
for r in "Bash(gh pr create:*)" "Bash(gh pr edit:*)" "Bash(gh pr comment:*)" "Bash(gh pr ready:*)"; do
  has allow "$r" && ko "encore autorise : $r" || ok "retiree : $r"
done
gpr=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(" ".join(r for r in d["permissions"]["allow"] if r.startswith("Bash(gh pr") and r not in ("Bash(gh pr view:*)","Bash(gh pr checks:*)")))' "$S")
[ -z "$gpr" ] && ok "aucune regle gh pr d'ecriture dans allow" || ko "regles gh pr d'ecriture restantes : $gpr"
for c in "gh pr create --draft -R o/r --base main --head fix/9-x --title t --body-file pr.md" \
         "gh pr edit 1 --body-file pr.md" "gh pr ready 1" "gh pr comment 1 --body x"; do
  corresp allow "$c" && ko "encore autorise : $c" || ok "non autorise : $c"
done
for c in "gh pr view 1 --json state" "gh pr checks 1"; do
  corresp allow "$c" && ok "lecture autorisee : $c" || ko "lecture non autorisee : $c"
done
for c in "gh api repos/o/r/pulls/1/merge -X PUT" "gh api repos/o/r/pulls/1/merge --method PUT" \
         "gh api -X PATCH repos/o/r/pulls/1/merge" "gh api --method PATCH repos/o/r/pulls/1/merge" \
         "gh api repos/o/r/pulls/1/merge -X PATCH -X PUT" "gh api repos/o/r/pulls/1 -X PATCH -X DELETE" \
         "gh api repos/o/r/pulls/1 --method PATCH --method DELETE" \
         "gh api repos/o/r/issues/1/comments -X=DELETE" "gh api -X=delete repos/o/r/issues/1/comments"; do
  ! corresp allow "$c" || corresp deny "$c" && ok "pas autorise sans refus : $c" || ko "autorise sans refus : $c"
done

# 1 ter. Ouverture d'une PR par l'API REST (gh pr create echoue dans le cloud,
# GraphQL indisponible). Un joker ne peut pas empecher « /pulls -f title= »
# d'etre glisse dans une valeur : fusion, approbation et suppression doivent
# donc correspondre a un refus, meme ainsi deguisees.
# La regle REST d'ouverture est retiree (revue de #10) : la forme n'est plus autorisee.
r="Bash(gh api -X POST repos/*/pulls -f title=*)"
[ "$(q "d['permissions']['allow'].count('$r')")" = 0 ] && ok "retiree : $r" || ko "encore presente : $r"
c="gh api -X POST repos/o/r/pulls -f title=t -f head=fix/9-x -f base=main -F draft=true -F body=@pr.md"
corresp allow "$c" && ko "encore autorise : $c" || ok "non autorise : $c"
for c in "gh api -X POST repos/o/r/pulls/1/merge -f merge_method=squash -f x=a/pulls -f title=b" \
         "gh api -X POST repos/o/r/pulls/1/reviews -f event=APPROVE -f body=a/pulls -f title=b" \
         "gh api -X POST repos/o/r/pulls/1/reviews/2/events -f event=APPROVE -f body=a/pulls -f title=b" \
         "gh api -X POST repos/o/r/pulls/1/ccr/auto_merge -f x=a/pulls -f title=b" \
         "gh api -X POST repos/o/r/merges -f base=main -f head=x -f m=a/pulls -f title=b" \
         "gh api -X POST repos/o/r/pulls -f title=t -X DELETE" \
         "gh api -X POST repos/o/r/pulls -f title=t --method DELETE" \
         "gh api -X POST repos/o/r/pulls -f title=t -XDELETE" \
         "gh api -X POST repos/o/r/pulls/1/merge -f title=b"; do
  ! corresp allow "$c" || corresp deny "$c" && ok "pas autorise sans refus : $c" || ko "autorise sans refus : $c"
done
# Commandes de la revue de #10 (points 1 a 3) et variantes : aucune ne doit
# correspondre a une autorisation sans correspondre aussi a un refus.
for c in "gh api -X POST repos/o/r/contents/README.md -X PUT -f message=m -f content=eA== -f branch=main -f a=b/pulls -f title=c" \
         "gh api -X POST repos/o/r/git/refs/heads/main -X PATCH -f sha=abc -F force=true -f a=b/pulls -f title=c" \
         "gh api -X POST repos/o/r/branches/main/protection -X PUT --input p.json -f a=b/pulls -f title=c" \
         "gh api -X POST repos/o/r/transfer -f new_owner=x -f a=b/pulls -f title=c" \
         "gh api repos/o/r/git/refs/heads/main -F force=true -f sha=abc -f a=b/pulls/c -X PATCH -f z=1" \
         "gh api --method PATCH repos/o/r/git/refs/heads/main -F force=true -f sha=abc -f a=b/pulls/c" \
         "gh api repos/o/r/pulls/1/reviews -X PATCH -X POST -f event=APPROVE" \
         "gh api -X PATCH repos/o/r/pulls/1/reviews -X POST -f event=APPROVE" \
         "gh api --method PATCH repos/o/r/pulls/1/reviews --method POST -f event=APPROVE" \
         "gh api repos/o/r/pulls/1/reviews -f event=APPROVE" \
         "gh api repos/o/r/pulls/1/reviews -XPOST -f event=APPROVE" \
         "gh api repos/o/r/pulls/1/reviews --method=post -f event=APPROVE" \
         "gh api -X post repos/o/r/pulls/1/reviews --raw-field event=APPROVE" \
         "gh api repos/o/r/pulls/1/reviews --input r.json" \
         "gh api -F event=APPROVE repos/o/r/pulls/1/reviews/2/events" \
         "gh api repos/o/r/contents/a.txt -X put -f content=eA==" \
         "gh api --method=PUT repos/o/r/contents/a.txt -f content=eA==" \
         "gh api repos/o/r/contents/a.txt -Xput -f content=eA== -f x=a/issues/1/comments" \
         "gh api repos/o/r/git/refs -f ref=refs/heads/x -f sha=abc" \
         "gh api repos/o/r/branches/main/protection/enforce_admins -X post" \
         "gh api repos/o/r/actions/workflows/ci.yml/dispatches -f ref=main" \
         "gh api repos/o/r/transfer -f new_owner=x -f a=b/issues/1/comments"; do
  ! corresp allow "$c" || corresp deny "$c" && ok "pas autorise sans refus : $c" || ko "autorise sans refus : $c"
done
for c in "gh api -X POST repos/o/r/contents/README.md -X PUT -f message=m -f content=eA== -f branch=main" \
         "gh api repos/o/r/git/refs/heads/main -X PATCH -F force=true -f sha=abc" \
         "gh api repos/o/r/pulls/1/reviews -X PATCH -X POST -f event=APPROVE" \
         "gh api repos/o/r/branches/main/protection -X PUT --input p.json" \
         "gh api -X POST repos/o/r/transfer -f new_owner=x" \
         "gh api repos/o/r/actions/workflows/ci.yml/dispatches -f ref=main"; do
  corresp deny "$c" && ok "refuse : $c" || ko "non refuse : $c"
done
# Issue #11 : la regle `gh api repos/*/issues/*/comments*` est retiree, elle
# laissait viser n'importe quel endpoint avec « /issues/1/comments » en valeur.
r="Bash(gh api repos/*/issues/*/comments*)"
[ "$(q "d['permissions']['allow'].count('$r')")" = 0 ] && ok "retiree : $r" || ko "encore presente : $r"
jok=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(" ".join(r for r in d["permissions"]["allow"] if r.startswith("Bash(gh api")))' "$S")
[ -z "$jok" ] && ok "aucune regle gh api dans allow" || ko "regles gh api restantes : $jok"
for c in "gh api repos/o/r -X PATCH -f default_branch=x -f a=b/issues/1/comments" \
         "gh api repos/o/r/hooks -f config[url]=https://exemple -f a=b/issues/1/comments" \
         "gh api -X PUT repos/o/r/collaborators/x -f a=b/issues/1/comments" \
         "gh api repos/o/r/issues/1/comments -f body=x"; do
  corresp allow "$c" && ko "encore autorise : $c" || ok "non autorise : $c"
done
# Lire un fichier par l'API reste possible.
corresp deny "gh api repos/o/r/contents/README.md" && ko "lecture de contents refusee" || ok "lecture de contents non refusee"
# Pas de regle pour passer en prete (forme non testee), et lire les revues reste possible.
corresp allow "gh api -X POST repos/o/r/pulls/1/ccr/ready_for_review" && ko "ready_for_review autorise" || ok "ready_for_review non autorise"
corresp deny "gh api repos/o/r/pulls/1/reviews" && ko "lecture des revues refusee" || ok "lecture des revues non refusee"

# 2. Config existante preservee : cles inconnues, regles et attribution gardees.
cat > "$S" <<'EOF'
{
  "model": "opus",
  "env": { "FOO": "bar" },
  "permissions": {
    "allow": ["Bash(npm test:*)"],
    "deny": ["Read(./.env)"],
    "defaultMode": "auto"
  }
}
EOF
HOME=$T ecrire_settings
python3 -m json.tool "$S" >/dev/null && ok "fusion : JSON valide" || ko "fusion : JSON invalide"
[ "$(q 'd["model"]')" = opus ] && [ "$(q 'd["env"]["FOO"]')" = bar ] && ok "fusion : cles existantes gardees" || ko "fusion : cles existantes perdues"
[ "$(q 'd["permissions"]["defaultMode"]')" = auto ] && ok "fusion : defaultMode garde" || ko "fusion : defaultMode perdu"
has allow "Bash(npm test:*)" && has deny "Read(./.env)" && ok "fusion : regles existantes gardees" || ko "fusion : regles existantes perdues"
has allow "Bash(/usr/local/bin/gh-pr ready:*)" && has deny "Bash(gh repo delete:*)" && ok "fusion : regles du harness ajoutees" || ko "fusion : regles du harness absentes"

# 3. Second passage : rien n'est duplique, le fichier ne change pas.
avant=$(cat "$S")
HOME=$T ecrire_settings
[ "$(cat "$S")" = "$avant" ] && ok "second passage : fichier identique" || ko "second passage : fichier modifie"
dup=$(q 'sum(len(v)-len(set(v)) for v in (d["permissions"]["allow"], d["permissions"]["deny"]))')
[ "$dup" = 0 ] && ok "second passage : aucun doublon" || ko "second passage : $dup doublon(s)"

# 4. Fichier existant illisible : il n'est pas ecrase.
echo '{ pas du json' > "$S"
HOME=$T ecrire_settings 2>/dev/null
[ "$(cat "$S")" = '{ pas du json' ] && ok "JSON existant invalide : laisse intact" || ko "JSON existant invalide : ecrase"

# 4 bis. Permissions mal formees : fichier laisse intact, sans trace Python.
echo '{"permissions": null}' > "$S"
err=$(HOME=$T ecrire_settings 2>&1)
[ "$(cat "$S")" = '{"permissions": null}' ] && ! grep -q Traceback <<<"$err" && ok "permissions mal formees : laisse intact" || ko "permissions mal formees : $err"

# 5. Depot public : aucune regle ne nomme un depot ou une machine.
HOME=$T; rm -f "$S"; ecrire_settings
if grep -qE 'GabinSMD|penny|ecole-saas|homelab|FFD' "$S"; then ko "regle nominative dans settings.json"; else ok "regles generiques uniquement"; fi

# 6. Script gh-pr (cloud/gh-pr) : un faux `gh` en tete du PATH note ses
# arguments, un par ligne, et ce qu'il recoit sur l'entree standard quand le
# corps y est lu (`@-`). Entrees valides => appel attendu ; sinon refus, sans
# aucun appel a gh. HOME pointe vers un dossier personnel jetable qui contient
# un faux fichier de jeton gh.
G="$T/ghpr"; mkdir -p "$G/bin" "$G/depot" "$G/dehors" "$G/home/.config/gh" "$G/home/w"
cat > "$G/bin/gh" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" > "$GH_LOG"
case "$*" in *@-*) cat > "$GH_LOG.in" ;; esac
EOF
chmod +x "$G/bin/gh"
git -C "$G/depot" init -q
echo "description" > "$G/depot/pr.md"; echo "jeton" > "$G/dehors/secret"
echo "jeton" > "$G/home/.config/gh/hosts.yml"
ln -s "$G/dehors/secret" "$G/depot/lien.md"; mkdir "$G/depot/dossier"
ln "$G/dehors/secret" "$G/depot/dur.md"
printf '.env\nbrouillon.md\n' > "$G/depot/.gitignore"; echo "SECRET=x" > "$G/depot/.env"
echo "brouillon" > "$G/depot/brouillon.md"; echo "pas du markdown" > "$G/depot/notes.txt"
mkdir "$G/depot/.cache"; echo "cache" > "$G/depot/.cache/c.md"
GHPR=$PWD/cloud/gh-pr
# lance [dossier] -- args : gh-pr lance depuis le depot (ou le dossier donne).
lance() {
  local dir="$G/depot"; [ "${1:-}" = "-C" ] && { dir=$2; shift 2; }
  rm -f "$G/log" "$G/log.in"
  (cd "$dir" && HOME="$G/home" PATH="$G/bin:$PATH" GH_LOG="$G/log" "$GHPR" "$@") </dev/null >/dev/null 2>&1
}
appel() { [ -f "$G/log" ] && paste -sd' ' "$G/log"; }
corps() { [ "$(cat "$G/log.in" 2>/dev/null)" = description ]; }
lance open o/r fix/9-x main "fix(x): titre; \$(id) & *" pr.md \
  && [ "$(appel)" = "api --method POST repos/o/r/pulls -f title=fix(x): titre; \$(id) & * -f head=fix/9-x -f base=main -F draft=true -F body=@- --jq .html_url" ] && corps \
  && ok "gh-pr open : appel et corps attendus" || ko "gh-pr open : $(appel)"
lance body o/r 10 pr.md && [ "$(appel)" = "api --method PATCH repos/o/r/pulls/10 -F body=@- --jq .html_url" ] && corps \
  && ok "gh-pr body : appel et corps attendus" || ko "gh-pr body : $(appel)"
lance ready o/r 10 && [ "$(appel)" = "api --method POST repos/o/r/pulls/10/ccr/ready_for_review" ] \
  && ok "gh-pr ready : appel attendu" || ko "gh-pr ready : $(appel)"
lance comment o/r 11 pr.md && [ "$(appel)" = "api --method POST repos/o/r/issues/11/comments -F body=@- --jq .html_url" ] && corps \
  && ok "gh-pr comment : appel et corps attendus" || ko "gh-pr comment : $(appel)"
lance body o.o/r-r_1 10 ./dossier/../pr.md && [ "$(appel)" = "api --method PATCH repos/o.o/r-r_1/pulls/10 -F body=@- --jq .html_url" ] && corps \
  && ok "gh-pr body : chemin relatif normalise" || ko "gh-pr body : $(appel)"
while IFS='|' read -r nom args; do
  eval "set -- $args"
  if lance "$@" || [ -f "$G/log" ]; then ko "gh-pr accepte : $nom"; else ok "gh-pr refuse : $nom"; fi
done <<EOF
owner/repo sans slash|body o 1 pr.md
owner/repo avec chemin|body o/r/contents/x 1 pr.md
owner/repo avec espace|body 'o/r -X PUT' 1 pr.md
owner/repo ..|body ../.. 1 pr.md
owner/repo vide|ready '' 1
numero non numerique|body o/r 1/merge pr.md
numero negatif|ready o/r -1
numero vide|ready o/r ''
fichier hors du depot|body o/r 1 $G/dehors/secret
fichier remontant hors du depot|body o/r 1 ../dehors/secret
lien symbolique vers l'exterieur|body o/r 1 lien.md
lien physique vers l'exterieur|body o/r 1 dur.md
dossier|body o/r 1 dossier
fichier absent|body o/r 1 absent.md
fichier du jeton gh|body o/r 1 $G/home/.config/gh/hosts.yml
config git (.git/config)|comment o/r 1 .git/config
dossier .git|comment o/r 1 .git
fichier cache (.env)|comment o/r 1 .env
fichier ignore par git|comment o/r 1 brouillon.md
fichier qui n'est pas en .md|comment o/r 1 notes.txt
fichier .md dans un dossier cache|comment o/r 1 .cache/c.md
head avec espace|open o/r 'fix/x -f a' main t pr.md
base avec tabulation|open o/r fix/x 'ma	in' t pr.md
head vide|open o/r '' main t pr.md
titre vide|open o/r fix/x main '' pr.md
argument en trop (open)|open o/r fix/x main t pr.md x
argument en trop (body)|body o/r 1 pr.md -X
argument en trop (ready)|ready o/r 1 x
argument manquant|body o/r 1
comment : owner/repo invalide|comment o/r/hooks 1 pr.md
comment : numero non numerique|comment o/r 1/../../hooks pr.md
comment : fichier hors du depot|comment o/r 1 $G/dehors/secret
comment : lien symbolique vers l'exterieur|comment o/r 1 lien.md
comment : argument en trop|comment o/r 1 pr.md -X
comment : argument manquant|comment o/r 1
sous-commande inconnue|merge o/r 1
sans argument|
EOF
lance -C "$G/dehors" body o/r 1 secret || [ -f "$G/log" ] \
  && ko "gh-pr accepte : hors d'un depot git" || ok "gh-pr refuse : hors d'un depot git"
# GIT_DIR fourni par l'environnement : ignore, le dossier courant n'est pas un depot.
rm -f "$G/log"; (cd "$G/dehors" && GIT_DIR="$G/depot/.git" HOME="$G/home" PATH="$G/bin:$PATH" GH_LOG="$G/log" "$GHPR" body o/r 1 secret) </dev/null >/dev/null 2>&1 || [ -f "$G/log" ] \
  && ko "gh-pr accepte : GIT_DIR vers un autre depot" || ok "gh-pr refuse : GIT_DIR vers un autre depot"
# Depot cree autour du dossier personnel (git init dans HOME) : refuse.
git -C "$G/home" init -q
lance -C "$G/home/w" body o/r 1 ../.config/gh/hosts.yml || [ -f "$G/log" ] \
  && ko "gh-pr accepte : depot qui contient le dossier personnel" || ok "gh-pr refuse : depot qui contient le dossier personnel"
lance -C "$G/home/w" body o/r 1 "$G/home/.config/gh/hosts.yml" || [ -f "$G/log" ] \
  && ko "gh-pr accepte : jeton gh via un depot autour de HOME" || ok "gh-pr refuse : jeton gh via un depot autour de HOME"
# Un refus dit pourquoi (le message ne doit pas etre avale par une redirection).
msg=$(cd "$G/depot" && HOME="$G/home" PATH="$G/bin:$PATH" GH_LOG="$G/log" "$GHPR" body o/r 1 notes.txt 2>&1 </dev/null)
[ "$msg" = "gh-pr : pas un fichier .md : notes.txt" ] && ok "gh-pr : message de refus affiche" || ko "gh-pr : message de refus : $msg"
# Depot cree dans un sous-dossier cache du dossier personnel (git init ~/.config/gh) :
# le jeton (hosts.yml) n'est pas un .md, et un .md y est dans un dossier cache.
git -C "$G/home/.config/gh" init -q; echo "x" > "$G/home/.config/gh/notes.md"
lance -C "$G/home/.config/gh" body o/r 1 hosts.yml || [ -f "$G/log" ] \
  && ko "gh-pr accepte : jeton gh via git init dans ~/.config/gh" || ok "gh-pr refuse : jeton gh via git init dans ~/.config/gh"
lance -C "$G/home/.config/gh" body o/r 1 notes.md || [ -f "$G/log" ] \
  && ko "gh-pr accepte : .md dans ~/.config/gh" || ok "gh-pr refuse : .md dans ~/.config/gh"
# Depot cree autour d'un dossier systeme (git init /etc) : /etc/shadow n'est pas un .md.
mkdir -p "$G/etc"; echo "root:secret" > "$G/etc/shadow"; git -C "$G/etc" init -q
lance -C "$G/etc" body o/r 1 shadow || [ -f "$G/log" ] \
  && ko "gh-pr accepte : fichier systeme via git init" || ok "gh-pr refuse : fichier systeme via git init"
# core.worktree deplace la racine du depot vers un dossier exterieur : refuse.
mkdir -p "$G/wt/repo" "$G/wt/secret"; echo "TOPSECRET" > "$G/wt/secret/s.md"
git -C "$G/wt/repo" init -q; git -C "$G/wt/repo" config core.worktree "$G/wt/secret"
lance -C "$G/wt/repo" body o/r 1 "$G/wt/secret/s.md" || [ -f "$G/log" ] \
  && ko "gh-pr accepte : core.worktree vers un dossier exterieur" || ok "gh-pr refuse : core.worktree vers un dossier exterieur"
# Tube nomme en .md : refuse sans bloquer (avant, l'ouverture attendait un ecrivain).
mkfifo "$G/depot/tube.md"
rm -f "$G/log"; (cd "$G/depot" && HOME="$G/home" PATH="$G/bin:$PATH" GH_LOG="$G/log" timeout 5 "$GHPR" body o/r 1 tube.md) </dev/null >/dev/null 2>&1
rc=$?; [ "$rc" != 0 ] && [ "$rc" != 124 ] && [ ! -f "$G/log" ] \
  && ok "gh-pr refuse sans bloquer : tube nomme" || ko "gh-pr tube nomme : rc=$rc"
# Nom de fichier finissant par un retour a la ligne : le chemin exact est verifie, et refuse.
echo "x" > "$G/depot/nl.md"$'\n'
lance body o/r 1 "nl.md"$'\n' || [ -f "$G/log" ] \
  && ko "gh-pr accepte : nom avec retour a la ligne" || ok "gh-pr refuse : nom avec retour a la ligne"
# Erreur de git check-ignore (core.excludesFile vers un dossier) : comptee comme un refus.
mkdir -p "$G/ce/repo" "$G/ce/dossier"; git -C "$G/ce/repo" init -q
git -C "$G/ce/repo" config core.excludesFile "$G/ce/dossier"; echo "x" > "$G/ce/repo/a.md"
lance -C "$G/ce/repo" body o/r 1 a.md || [ -f "$G/log" ] \
  && ko "gh-pr accepte : erreur de git check-ignore" || ok "gh-pr refuse : erreur de git check-ignore"
# Depot sous un dossier cache plus haut dans le chemin : refuse.
mkdir -p "$G/.cache/rp"; git -C "$G/.cache/rp" init -q; echo "x" > "$G/.cache/rp/a.md"
lance -C "$G/.cache/rp" body o/r 1 a.md || [ -f "$G/log" ] \
  && ko "gh-pr accepte : dossier cache plus haut dans le chemin" || ok "gh-pr refuse : dossier cache plus haut dans le chemin"
# setup.sh telecharge gh-pr dans un fichier temporaire unique (mktemp), pas a un nom fixe.
grep -q '/tmp/gh-pr' cloud/setup.sh && ko "setup.sh : nom temporaire fixe" || ok "setup.sh : fichier temporaire mktemp"
exit $fail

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
for r in "Bash(gh pr ready:*)" "Bash(gh issue close:*)" "Bash(gh issue comment:*)" \
         "Bash(gh issue create:*)" "Bash(gh api repos/*/issues/*/comments*)" "Bash(git push:*)"; do
  has allow "$r" && ok "autorise : $r" || ko "autorisation manquante : $r"
done
for r in "Bash(git push --force:*)" "Bash(git push -f:*)" "Bash(git push origin main:*)" \
         "Bash(git push origin master:*)" "Bash(git push origin develop:*)" \
         "Bash(gh repo delete:*)" "Bash(gh api -X DELETE:*)" "Bash(gh api --method DELETE:*)"; do
  has deny "$r" && ok "refuse : $r" || ko "refus manquant : $r"
done
# La fusion reste a Gabin : un depot prive sur offre gratuite ne peut pas etre
# protege, rien d'autre ne retiendrait une session (issue #6).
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
for r in "Bash(gh api repos/*/pulls/* -X PATCH *)" "Bash(gh api --method PATCH repos/*/pulls/*)" \
         "Bash(gh api repos/*/pulls/* --method PATCH *)"; do
  [ "$(q "d['permissions']['allow'].count('$r')")" = 1 ] && ok "autorise une fois : $r" || ko "absent ou en double : $r"
done
for c in "gh api -X PATCH repos/o/r/pulls/1 -F body=@pr.md" \
         "gh api repos/o/r/pulls/1 -X PATCH -F body=@pr.md" \
         "gh api --method PATCH repos/o/r/pulls/1 -F body=@pr.md" \
         "gh api repos/o/r/pulls/1 --method PATCH -F body=@pr.md" \
         "gh pr create --draft -R o/r --base main --head fix/9-x --title t --body-file pr.md" \
         "gh pr edit 1 --body-file pr.md" "gh pr ready 1"; do
  corresp allow "$c" && ! corresp deny "$c" && ok "autorise : $c" || ko "non autorise : $c"
done
for c in "gh api repos/o/r/pulls/1/merge -X PUT" "gh api repos/o/r/pulls/1/merge --method PUT" \
         "gh api -X PATCH repos/o/r/pulls/1/merge" "gh api --method PATCH repos/o/r/pulls/1/merge" \
         "gh api repos/o/r/pulls/1/merge -X PATCH -X PUT" "gh api repos/o/r/pulls/1 -X PATCH -X DELETE" \
         "gh api repos/o/r/pulls/1 --method PATCH --method DELETE"; do
  ! corresp allow "$c" || corresp deny "$c" && ok "pas autorise sans refus : $c" || ko "autorise sans refus : $c"
done

# 1 ter. Ouverture d'une PR par l'API REST (gh pr create echoue dans le cloud,
# GraphQL indisponible). Un joker ne peut pas empecher « /pulls -f title= »
# d'etre glisse dans une valeur : fusion, approbation et suppression doivent
# donc correspondre a un refus, meme ainsi deguisees.
r="Bash(gh api -X POST repos/*/pulls -f title=*)"
[ "$(q "d['permissions']['allow'].count('$r')")" = 1 ] && ok "autorise une fois : $r" || ko "absent ou en double : $r"
c="gh api -X POST repos/o/r/pulls -f title=t -f head=fix/9-x -f base=main -F draft=true -F body=@pr.md"
corresp allow "$c" && ! corresp deny "$c" && ok "autorise : $c" || ko "non autorise : $c"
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
has allow "Bash(gh pr ready:*)" && has deny "Bash(gh repo delete:*)" && ok "fusion : regles du harness ajoutees" || ko "fusion : regles du harness absentes"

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
exit $fail

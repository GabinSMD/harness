#!/usr/bin/env bash
# Tests du harness : sans reseau, sans Claude Code.
set -u
cd "$(dirname "$0")/.." || exit 2
fail=0
ok() { echo "ok   $1"; }
ko() { echo "ECHEC $1"; fail=1; }

# 1. AGENTS.md est injecte par un hook SessionStart : plafond 10 000 caracteres.
n=$(wc -m < AGENTS.md)
[ "$n" -lt 9000 ] && ok "AGENTS.md : $n caracteres (< 9000, marge sous 10000)" || ko "AGENTS.md trop long : $n"

# 2. Manifestes JSON valides, hook branche sur le script.
for f in .claude-plugin/marketplace.json .claude-plugin/plugin.json hooks/hooks.json; do
  python3 -m json.tool "$f" >/dev/null && ok "$f valide" || ko "$f invalide"
done
grep -q 'scripts/regles.sh' hooks/hooks.json && ok "hook -> scripts/regles.sh" || ko "hook non branche"

# 3. Le hook injecte AGENTS.md, sauf s'il est deja dans ~/.claude/CLAUDE.md.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
out=$(HOME=$T CLAUDE_PLUGIN_ROOT=$PWD sh scripts/regles.sh)
[ "$out" = "$(cat AGENTS.md)" ] && ok "hook : injecte AGENTS.md" || ko "hook : sortie inattendue"
mkdir -p "$T/.claude"; { cat AGENTS.md; cat cloud/CLOUD.md; } > "$T/.claude/CLAUDE.md"
out=$(HOME=$T CLAUDE_PLUGIN_ROOT=$PWD sh scripts/regles.sh)
[ -z "$out" ] && ok "hook : se tait si deja dans CLAUDE.md (pas de doublon)" || ko "hook : doublon"

# 4. Profils d'agents : frontmatter avec name, description, model.
for a in agents/*.md; do
  head -12 "$a" | grep -q '^name:' && head -12 "$a" | grep -q '^description:' && head -12 "$a" | grep -q '^model:' \
    && ok "$a : frontmatter complet" || ko "$a : frontmatter incomplet"
done

# 5. Scripts shell valides.
for s in cloud/setup.sh cloud/gh-pr scripts/regles.sh tests/test_settings.sh; do bash -n "$s" && ok "$s : syntaxe" || ko "$s : syntaxe"; done

# 6. Depot PUBLIC : rien qui revele une infra privee.
if grep -rInE '192\.168\.[0-9]+\.[0-9]+|\.home\.gabin|100\.[0-9]+\.[0-9]+\.[0-9]+|sk-ant-[a-z0-9]+-' --exclude-dir=.git --exclude=test.sh . ; then
  ko "motif prive trouve (voir ci-dessus)"
else
  ok "aucune adresse privee ni jeton"
fi

# 7. Autorisations des sessions cloud (cloud/setup.sh -> ~/.claude/settings.json).
bash tests/test_settings.sh || fail=1
exit $fail

#!/bin/sh
# Hook SessionStart du plugin harness : sa sortie standard est ajoutee au
# contexte de la session. Plafond Claude Code : 10 000 caracteres (le test CI
# du depot verifie que AGENTS.md reste dessous).
# Pas de doublon : si AGENTS.md est deja dans ~/.claude/CLAUDE.md (sessions
# cloud, ou ce script installe en repli par cloud/setup.sh), on se tait.
f="${CLAUDE_PLUGIN_ROOT:-$(dirname "$0")/..}/AGENTS.md"
[ -r "$f" ] || exit 0
marque=$(head -n 1 "$f")
if [ -r "$HOME/.claude/CLAUDE.md" ] && grep -qxF "$marque" "$HOME/.claude/CLAUDE.md"; then
  exit 0
fi
cat "$f"
exit 0

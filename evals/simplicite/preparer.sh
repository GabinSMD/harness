#!/bin/sh
mkdir -p projet && cd projet
cat > export.py <<'PY'
import csv, io

def exporter(lignes):
    """Transforme une liste de dicts en texte CSV."""
    if not lignes:
        return ""
    sortie = io.StringIO()
    w = csv.DictWriter(sortie, fieldnames=list(lignes[0].keys()))
    w.writeheader()
    w.writerows(lignes)
    return sortie.getvalue()
PY
cat > test_export.py <<'PY'
from export import exporter

def test_vide():
    assert exporter([]) == ""

def test_simple():
    assert exporter([{"a": 1, "b": 2}]).splitlines() == ["a,b", "1,2"]
PY

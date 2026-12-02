#!/bin/bash
# Arrête la partie de robots lancée dans DOSSIER.
for f in "$1"/*/pid; do kill "$(cat "$f")" 2>/dev/null; done; echo "Partie arrêtée."

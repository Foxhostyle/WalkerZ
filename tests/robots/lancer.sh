#!/bin/bash
# Lance une partie de robots, sans fenêtre : un hôte et des invités, chacun piloté par fichiers.
#   tests/robots/lancer.sh DOSSIER NOM1 NOM2 ... [-- options du jeu, ex. --jour=3]
# DOSSIER recevra un sous-dossier par joueur (ses ordres, ses réponses, son journal).
# GODOT : chemin de l'exécutable Godot (par défaut : "godot").
set -e
D=$(realpath -m "$1"); shift
NOMS=(); EXTRA=()
while [ $# -gt 0 ]; do
  if [ "$1" = "--" ]; then shift; EXTRA=("$@"); break; fi
  NOMS+=("$1"); shift
done
G=${GODOT:-godot}; P=$(cd "$(dirname "$0")/../.." && pwd); PORT=${PORT:-25800}
mkdir -p "$D"; rm -f "$D"/*/cmd "$D"/*/out
premier=1
for n in "${NOMS[@]}"; do
  mkdir -p "$D/$n"
  if [ $premier = 1 ]; then
    "$G" --headless --path "$P" -- --host --new --name="$n" --save=user://robots-$PORT.sav --port=$PORT --robot="$D/$n" "${EXTRA[@]}" > "$D/$n/journal.txt" 2>&1 &
    echo $! > "$D/$n/pid"; premier=0; sleep 6
  else
    "$G" --headless --path "$P" -- --join=127.0.0.1 --name="$n" --port=$PORT --robot="$D/$n" > "$D/$n/journal.txt" 2>&1 &
    echo $! > "$D/$n/pid"; sleep 2
  fi
done
for n in "${NOMS[@]}"; do
  for i in $(seq 1 60); do [ -f "$D/$n/out" ] && break; sleep 0.5; done
  echo "== $n : $(cat "$D/$n/out" 2>/dev/null || echo 'pas de réponse')"
done

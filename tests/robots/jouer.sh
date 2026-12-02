#!/bin/bash
# Envoie un ordre au robot d'un joueur et affiche sa réponse.
#   tests/robots/jouer.sh DOSSIER NOM ordre...        ex. jouer.sh /tmp/partie Lea aller 0 -5
# Les ordres : « aide ». La réponse arrive quand le tour est fini (tous les joueurs ont joué).
D="$1/$2"; shift; shift
[ -d "$D" ] || { echo "Dossier inconnu : $D"; exit 1; }
rm -f "$D/out"
echo "$*" > "$D/cmd.tmp" && mv "$D/cmd.tmp" "$D/cmd"
for i in $(seq 1 ${ATTENTE:-1500}); do
  [ -f "$D/out" ] && { cat "$D/out"; exit 0; }
  kill -0 "$(cat "$D/pid" 2>/dev/null)" 2>/dev/null || { echo "Le jeu de ce joueur s'est arrêté. Fin de son journal :"; tail -5 "$D/journal.txt"; exit 1; }
  sleep 0.2
done
echo "(pas de réponse : les autres joueurs n'ont pas encore donné leur ordre)"

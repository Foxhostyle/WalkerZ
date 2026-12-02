#!/bin/bash
# Envoie un ordre au robot d'un joueur et affiche sa réponse.
#   tests/robots/jouer.sh DOSSIER NOM ordre...        ex. jouer.sh /tmp/partie Lea aller 0 -5
# Les ordres : « aide ». La réponse arrive quand l'ordre est fini ou interrompu.
# Chaque demande porte un jeton : une réponse arrivée en retard pour une autre demande est ignorée.
D="$1/$2"; shift; shift
[ -d "$D" ] || { echo "Dossier inconnu : $D"; exit 1; }
J="@$$-$RANDOM"
rm -f "$D/out"
echo "$J $*" > "$D/cmd.$$" && mv "$D/cmd.$$" "$D/cmd"
for i in $(seq 1 ${ATTENTE:-2400}); do
  if [ -f "$D/out" ]; then
    if [ "$(head -1 "$D/out")" = "$J" ]; then tail -n +2 "$D/out"; exit 0; fi
    rm -f "$D/out"
  fi
  kill -0 "$(cat "$D/pid" 2>/dev/null)" 2>/dev/null || { echo "Le jeu de ce joueur s'est arrêté. Fin de son journal :"; tail -5 "$D/journal.txt"; exit 1; }
  sleep 0.2
done
echo "(pas encore de réponse : l'ordre est toujours en cours, ou un autre joueur réfléchit. Relance « regarder » plus tard.)"

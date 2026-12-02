# Faire jouer des robots (IA ou scripts)

Une partie sans fenêtre, où chaque joueur est piloté par des ordres en texte.
Le jeu avance au tour par tour (12 s de jeu par tour) : personne ne meurt pendant qu'un autre réfléchit.

    GODOT=/chemin/vers/godot tests/robots/lancer.sh /tmp/partie Alice Bruno Chloe [-- --jour=5]
    tests/robots/jouer.sh /tmp/partie Alice aide
    tests/robots/jouer.sh /tmp/partie Alice regarder
    tests/robots/jouer.sh /tmp/partie Alice aller 0 -5 courir
    tests/robots/arreter.sh /tmp/partie

`regarder`, `sac` et `aide` répondent tout de suite. Les autres ordres occupent le tour :
la réponse arrive quand tous les joueurs ont donné le leur (ou après 150 s d'attente).
Le robot ne triche pas : il passe par les mêmes actions que le clavier d'un joueur.

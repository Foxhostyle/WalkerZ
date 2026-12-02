# Faire jouer des robots (IA ou scripts)

Une partie sans fenêtre, où chaque joueur est piloté par des ordres en texte.
Le jeu avance au tour par tour (12 s de jeu par tour) : personne ne meurt pendant qu'un autre réfléchit.

    GODOT=/chemin/vers/godot tests/robots/lancer.sh /tmp/partie Alice Bruno Chloe [-- --jour=5]
    tests/robots/jouer.sh /tmp/partie Alice aide
    tests/robots/jouer.sh /tmp/partie Alice regarder
    tests/robots/jouer.sh /tmp/partie Alice aller 0 -5 courir
    tests/robots/arreter.sh /tmp/partie

Le monde ne tourne que quand chaque joueur a un ordre en cours. Dès que l'un d'eux a fini le sien,
tout se fige jusqu'à ce qu'il en donne un autre : personne ne meurt pendant qu'un autre réfléchit,
et personne ne reste planté pendant que le monde tourne. Il faut donc un pilote par joueur.

- `regarder`, `sac`, `aide`, `dire`, `accroupir`, `debout` répondent tout de suite, monde figé.
- Un ordre s'arrête de lui-même si le joueur est blessé ou si un zombie se met à foncer sur lui.
- La réponse dit ce que le jeu a vraiment fait (ou refusé).
- Un joueur muet plus de 150 s pendant que les autres attendent : on joue 12 s sans lui.
- Option d'essai : `-- --equipe` donne une batte et un couteau à chaque nouveau survivant.

Le robot ne triche pas sur les actions : il passe par les mêmes gestes que le clavier d'un joueur.

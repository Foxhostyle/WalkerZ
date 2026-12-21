# Interface

Lus au lancement par `scripts/interface.gd`, sans passer par l'importation de l'éditeur
(le dossier porte un `.gdignore`). Sans ces fichiers, le jeu retombe sur la police de Godot et
sur les petits dessins de l'inventaire.

- `icones/<type>.png` : une image par objet, **fabriquée par le projet** à partir de la forme
  que le jeu montre. Les refaire après avoir changé un objet (une demi-minute, il faut une
  fenêtre) : `godot --path . --script res://modeles/sources/icones.gd` (ajouter `-- hache batte`
  pour n'en refaire que quelques-unes).
- `polices/Barlow-*.ttf` : police **Barlow**, de Jeremy Tribby, prise dans
  github.com/google/fonts (`ofl/barlow`). Licence **SIL Open Font License 1.1** (`polices/OFL.txt`) :
  usage libre, y compris commercial, mais ce n'est **pas du CC0** — il faut garder le fichier de
  licence avec la police et ne pas la revendre seule. À confirmer par l'utilisateur ; pour s'en
  passer, supprimer le dossier `polices/`.

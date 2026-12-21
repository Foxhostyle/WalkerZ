# Animations des personnages

`modeles/animations.bin` est fabriqué par `modeles/sources/animations.gd` à partir de deux
fichiers qui ne sont pas dans le dépôt (trop lourds) :

| Fichier | Page | Archive |
|---|---|---|
| `AnimationLibrary_Godot_Standard.glb` | opengameart.org/content/universal-animation-library | `universal_animation_librarystandard.zip` |
| `UAL2_Standard.glb` | opengameart.org/content/universal-animation-library-2 | `universal_animation_library_2standard.zip` |

Auteur : **Quaternius**. Licence : **CC0 1.0** (domaine public), d'après le `License.txt` de
chaque archive, relevé le 21 décembre 2026.

Refaire le fichier (quelques secondes) :

```bash
godot --headless --path . --script res://modeles/sources/animations.gd -- chemin/UAL1.glb chemin/UAL2.glb
```

L'outil reporte chaque clip (81, à 30 images par seconde) sur les 17 os de
`scripts/vitrine/perso_maillage.gd` : rotations, hauteur du bassin et place des chevilles.
`scripts/vitrine/clips.gd` les lit, `scripts/vitrine/personnage.gd` choisit lesquels jouer.
`--sans-clips` rend l'ancienne animation calculée, pour comparer.

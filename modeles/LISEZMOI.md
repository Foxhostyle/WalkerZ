# Modèles des objets

Les objets ci-dessous sont modélisés avec Blender plutôt que dessinés par le code. Chacun remplace le dessin de `scripts/decor_objets.gd` pour son type ; sans son fichier (ou avec l'option `--sans-modeles`), c'est le dessin qui sert.

## Règles

- **Même repère et même place que le dessin** : y vers le haut, posé sur y = 0, l'objet long debout, la poignée en bas, aux dimensions du dessin (un test unitaire compare les deux boîtes).
- **Les cinq matières du jeu** : chaque pièce porte le nom d'une matière (« mat », « lisse », « metal », « verre », « lueur ») ; la couleur est dans les sommets. Pas de texture : le jeu garde ses cinq matières communes.
- **Lus au lancement** par `decor_objets.gd` (`GLTFDocument`), sans passer par l'importation de l'éditeur : le dossier porte un `.gdignore`, Godot ne fabrique donc aucun fichier `.import` ici.
- **Un objet qu'on trouve partout reste léger** : un peu plus d'un millier de triangles au plus.

## Refaire un modèle

Blender n'a pas besoin d'être installé : son module Python suffit (`pip install bpy`, version 5.3, Python 3.13).

```bash
python modeles/sources/hache.py      # écrit modeles/hache.glb
```

`sources/atelier.py` contient les outils communs (boîte, solide de révolution, profil extrudé, tube, tranchant aminci, usure des couleurs, export).

## Provenance

| Modèle | Source | Triangles (dessin avant) | Fait le |
|---|---|---|---|
| `hache.glb` | `sources/hache.py` | 548 (104) | 19 décembre 2026 |
| `couteau.glb` | `sources/couteau.py` | 552 (100) | 19 décembre 2026 |
| `lampe.glb` | `sources/lampe.py` | 1 292 (214) | 19 décembre 2026 |
| `pistolet.glb` | `sources/pistolet.py` | 952 (308) | 19 décembre 2026 |
| `fusil.glb` | `sources/fusil.py` | 1 116 (336) | 19 décembre 2026 |
| `conserve.glb` | `sources/conserve.py` | 1 038 (144) | 19 décembre 2026 |

Tous sont des créations originales pour Walker Z, écrites en Python avec Blender 5.3.1 (module `bpy`). Aucun modèle, aucune texture ni aucun morceau ne vient d'ailleurs, et aucun n'a été produit par un générateur d'images ou de modèles.

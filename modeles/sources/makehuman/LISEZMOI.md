# Données MakeHuman (CC0)

Sous-ensemble des fichiers de MakeHuman dont `../makehuman.py` fabrique les personnages. Tous sont
publiés sous **CC0 1.0** (domaine public, texte dans `LICENCE-CC0.md`) : chaque fichier `.mhclo` et
`base.obj` le dit en tête (« explicitly released as CC0 in september 2020 »). Le code de MakeHuman
(GPL) n'est pas utilisé.

| Fichiers | Provenance |
|---|---|
| `base.obj` (corps hm08), `squelette.json` (`rig.game_engine.json`), `poids.json.gz` (`weights.game_engine.json`, compressé), `cibles/*.target.gz` (macrodetails, jeunes adultes) | dépôt `makehumancommunity/mpfb2`, commit `232321450cb8f1090efb30dd70465c6749dc94d6`, dossier `src/mpfb/data/` |
| `habits/<nom>/<nom>.mhclo` et `.obj` (vêtements, chaussures, cheveux) | pack « MakeHuman system assets » (`legacy-mh_system_CC0.zip`), dépôt `Makehuman-2/MH2_Asset_Repository_CCO`, version « CC0 » |
| `habits/<nom>/couleur.png` | l'image de couleur (diffuse) du même pack, réduite à 64 × 64 et floutée, les trous transparents remplis par la couleur voisine ; elle ne sert qu'à colorer les sommets |

Seule la couleur de l'image passe dans le jeu, recopiée dans les sommets : le jeu ne lit aucune texture.

# Animaux libres de droits

Six modèles publics, sous licence CC0 (domaine public, tout permis sans condition), servent de
base aux animaux du jeu : le chien et le chat, et la faune sauvage (chevreuil, lapin, rat,
corbeau). `../animaux_libres.py` les relit avec Blender et en fait `modeles/anim_<espèce>.glb`
(le corbeau en a deux : ailes repliées, `anim_corbeau.glb`, et ailes ouvertes, `anim_corbeau_vol.glb`).

| Fichier | Œuvre | Auteur | Adresse | Licence | Récupéré le |
|---|---|---|---|---|---|
| `chien_jack_russell.blend` | « Dog Low Poly (Rigged) » | crownjoshua | https://opengameart.org/content/dog-low-poly-rigged | CC0 | 20 décembre 2026 |
| `chevreuil_crownjoshua.blend` | « Deer Low Poly (rigged) » | crownjoshua | https://opengameart.org/content/deer-low-poly-rigged | CC0 | 20 décembre 2026 |
| `lapin_cdmir.blend` | « Rabbit » | cdmir | https://opengameart.org/content/rabbit-0 | CC0 | 20 décembre 2026 |
| `rat_djonvincent.blend` | « Creature: Rat » | djonvincent | https://opengameart.org/content/creature-rat | CC0 | 20 décembre 2026 |
| `corbeau_tehbucket.blend` | « Raven » | tehbucket | https://opengameart.org/content/raven-0 | CC0 | 20 décembre 2026 |
| `chat_quaternius.obj`, `.mtl` | chat de « Animated Animales Low Poly » (Animal Pack Vol. 2) | Quaternius | https://opengameart.org/content/animated-animales-low-poly | CC0 | 20 décembre 2026 |

Seule la forme et le nom des matières sont gardés. Le script remplace le squelette d'origine par
les sept os du jeu (corps, tête, quatre pattes, queue), redresse les pattes, met chaque animal à sa
taille, adoucit le maillage, calcule l'ombre des plis et peint le pelage en gris neutre (le jeu le
teint à la robe de chaque animal, plus clair dessous).

Le lapin, le rat et le corbeau ont été allégés avant d'être rangés ici : seuls le maillage de
l'animal et son squelette d'origine sont gardés (le reste de la scène, caméras, sols et variantes,
est retiré). Le squelette d'origine ne sert qu'à savoir quelle partie du maillage suit quel os
du jeu (le rat, dont la forme seule ne le dit pas, est lu par le nom de ses groupes de sommets).

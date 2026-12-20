# Animaux libres de droits

Deux modèles publics, sous licence CC0 (domaine public, tout permis sans condition), servent de
base au chien et au chat du jeu. `../animaux_libres.py` les relit avec Blender et en fait
`modeles/anim_chien.glb` et `modeles/anim_chat.glb`.

| Fichier | Œuvre | Auteur | Adresse | Licence | Récupéré le |
|---|---|---|---|---|---|
| `chien_jack_russell.blend` | « Dog Low Poly (Rigged) » | crownjoshua | https://opengameart.org/content/dog-low-poly-rigged | CC0 | 20 décembre 2026 |
| `chat_quaternius.obj`, `.mtl` | chat de « Animated Animales Low Poly » (Animal Pack Vol. 2) | Quaternius | https://opengameart.org/content/animated-animales-low-poly | CC0 | 20 décembre 2026 |

Seule la forme et le nom des matières sont gardés. Le script remplace le squelette d'origine par
les sept os du jeu (corps, tête, quatre pattes, queue), redresse les pattes, met chaque animal à sa
taille, adoucit le maillage, calcule l'ombre des plis et peint le pelage en gris neutre (le jeu le
teint à la robe de chaque animal, plus clair dessous).

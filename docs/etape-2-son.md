# Walker Z — étape 2 : le son

*Le jeu avait zéro son. Il en a maintenant pour le joueur, les zombies et le vent, avec une fenêtre pour choisir chaque son à l'oreille.*

## À faire en premier : choisir les sons

Je n'entends pas. J'ai trié les enregistrements par leur nom et leur durée, pas à l'écoute : certains choix par défaut sont sûrement mauvais. C'est pour ça que la fenêtre de réglage existe.

1. En jeu, **Échap**, puis **« Sons : choisir et régler chaque son… »**.
2. Pour chaque ligne : une liste de variantes, un curseur de volume, un bouton **Écouter**. Choisir une variante la fait entendre tout de suite.
3. **« Fermer et jouer »** : les réglages s'appliquent immédiatement et sont gardés d'une partie à l'autre.

Chaque son propose deux à quatre enregistrements, parfois une version « Fabriqué par le code », et toujours « Aucun son ».

## Ce qu'on entend

| Son | Quand |
|---|---|
| **Pas** (route, herbe et terre, plancher) | Un par foulée. Plus forts en courant, presque muets accroupi. Ceux des autres joueurs et des zombies viennent de là où ils sont. |
| **Souffle court** | Monte quand le souffle baisse. |
| **Cœur qui bat** | Quand on saigne ou que la santé est basse. |
| **Toux** | Quand on est malade ou fiévreux, de temps en temps. Tout le monde l'entend, et **les zombies aussi** (à 9 m). |
| **Cri de douleur, dernier cri** | Quand un joueur est touché, quand il meurt. |
| **Coup dans le vide, coup qui porte** | À chaque coup ; le second seulement si le zombie est touché. |
| **Ramasser, boire, manger et se soigner** | À l'endroit où ça se passe. |
| **Zombie** : râles, cri quand il repère quelqu'un, grognement quand il frappe, quand il encaisse, quand il meurt | Les râles sont plus rapprochés en chasse. |
| **Vent** | En continu ; plus faible à l'intérieur d'une maison. |

Les sons qui viennent d'un endroit sont situés dans l'espace (gauche, droite, distance). Un mur entre la source et toi les rend plus sourds et moins forts.

## La règle du bruit

Les pas suivent les mêmes seuils que l'ouïe des zombies : la course s'entend fort et ils l'entendent à 12 m, la marche s'entend moins et porte à 3,5 m, accroupi on ne s'entend presque pas et ils n'entendent rien.

## D'où viennent les sons

141 enregistrements, tous sous licence CC0 (domaine public), pris sur OpenGameArt. La licence de chaque lot a été relevée sur sa page ; la liste complète avec les auteurs est dans `sons/SOURCES.md`. Le tout pèse 2,5 Mo.

Huit sons ont aussi une version fabriquée par le code (pas, souffle, cœur, coups, vent).

## Vérifications

- Les sept scénarios de tests passent. Ils vérifient que les sons se déclenchent au bon moment (coups, zombie qui encaisse et meurt, pas en courant, boisson) et que toutes les variantes se chargent.
- La fenêtre des sons a été vue à l'écran. Je n'ai pas pu y cliquer.
- J'ai enregistré 25 secondes de jeu et mesuré le signal : le vent, les pas, le ramassage et le combat produisent bien du son. Le combat saturait ; j'ai baissé les sons les plus forts et ajouté un limiteur, sans pouvoir réécouter.

## Ce qui n'est pas fait

- **Aucun son n'a été écouté.** Volumes relatifs, qualité, cohérence entre eux : tout ça reste à juger à l'oreille.
- **L'intérieur** ne change que le volume du vent : pas de réverbération, pas d'ambiance propre aux pièces.
- **Pas de son de nuit** différent du jour.
- **Les portes et les vitres** n'ont pas de son : elles ne s'ouvrent et ne se cassent pas encore (étape 3). Des sons de porte CC0 sont déjà repérés.
- **Les zombies n'entendent que ce que les règles disent** (course, marche, coup, toux) : ramasser un objet ou manger ne les attire pas.
- **Kenney.nl** aurait fourni de bons pas par matière, mais le site refuse les téléchargements automatiques. Tu peux les récupérer à la main si ceux d'OpenGameArt ne te plaisent pas : un dossier d'enregistrements `.ogg` déposé dans `sons/<événement>/<nom de la variante>/` apparaît tout seul dans la fenêtre.

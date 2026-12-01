# Walker Z — la vitrine visuelle

*Une démonstration, pas une étape du jeu : le jeu lui-même n'a pas été touché.*

| Le prototype aujourd'hui | La vitrine |
|---|---|
| ![La rue du prototype](vitrine/avant-rue.jpg) | ![Le même sujet dans la vitrine](vitrine/ouverture.jpg) |

Même sujet des deux côtés : une maison, un bout de route, un zombie. À droite, tout est encore fabriqué par le code, sans aucun fichier d'image ni modèle importé.

## Pour la voir

1. Récupère la branche `ccr-c247a775-cvsfvd` du dépôt (ou télécharge-la en ZIP depuis GitHub).
2. Double-clique sur **`Vitrine.bat`**, à côté de `Jouer.bat`. Un écran noir « la vitrine se prépare » s'affiche quelques secondes, puis la visite démarre seule et tourne en boucle (75 secondes).
3. Si l'image saccade, appuie sur **F3** jusqu'à « qualité basse ».

Si le lancement échoue, la visite est filmée ici : [`vitrine/visite.mp4`](vitrine/visite.mp4).

| Touche | Effet |
|---|---|
| Tab | Passer en marche libre (ZQSD + souris, Maj pour presser le pas), puis revenir à la visite |
| F2 | Changer de lumière : crépuscule, jour gris, nuit |
| F3 | Changer de qualité : basse, moyenne, haute |
| F4 | Lampe torche (en marche libre) |
| 1 à 5 | Couper ou remettre un effet coûteux, pour comparer |
| F1 | Masquer les textes |
| Échap | Quitter |

## Ce que montre la visite

**Le crépuscule dans la brume**, l'image vedette. Le zombie n'est d'abord qu'une silhouette sur la route.

![Façade au crépuscule](vitrine/facade.jpg)

**La scène des personnages.** Le survivant sort de la maison, s'arrête en voyant le zombie, qui le charge, encaisse un coup de batte et tombe au second.

| | |
|---|---|
| ![Le survivant aperçoit le zombie](vitrine/rencontre.jpg) | ![Le coup de batte](vitrine/combat.jpg) |

**Le jour gris, après la pluie**, puis **la nuit à la lampe torche**.

| | |
|---|---|
| ![Jour gris](vitrine/jour.jpg) | ![Nuit](vitrine/nuit.jpg) |

## Avant / après, sur les mêmes sujets

| | Prototype | Vitrine |
|---|---|---|
| La maison | ![](vitrine/avant-maison.jpg) | ![](vitrine/facade.jpg) |
| Le zombie | ![](vitrine/avant-zombie.jpg) | ![](vitrine/zombie-jour.jpg) |

## Les animations

Les personnages ne jouent pas des boucles sur place : le pas avance avec la distance parcourue, et un pied posé reste fixe au sol jusqu'à ce qu'il décolle. Zombie et survivant se distinguent en silhouette noire à trente mètres.

![Les deux marches, de profil](vitrine/marches.jpg)
![Le coup de batte et le coup du zombie](vitrine/frappes.jpg)
![Silhouettes à trente mètres](vitrine/silhouettes.jpg)

## Ce qui est convaincant

- **La lumière et l'atmosphère.** C'est le gain le plus net : brume qui prend la lumière du soleil bas, fenêtre éclairée, route mouillée qui reflète le ciel. Les trois lumières donnent trois ambiances différentes au même lieu.
- **Le décor.** La maison (crépi tombé par plaques sur la pierre, toit moussu, gouttière décrochée, volets), les arbres nus, les poteaux et leurs fils, l'herbe jaunie, les pentes boisées qui se perdent dans la brume.
- **Les personnages à mi-distance, à contre-jour, dans la brume ou la nuit.** Les silhouettes se lisent, les pieds ne glissent pas, le zombie boite, le coup de batte a un élan et une fin.

## Ce qui ne l'est pas

- **Les personnages de près et en pleine lumière.** Corps lisses sans plis, mains en moufles, pas de visage. L'image du zombie en plein jour ci-dessus le montre : il reste un mannequin.
- **La course du survivant** est en dessous de sa marche, et **l'encaissement** du coup manque de violence. La chute est correcte de loin, raide de près.
- **Le ciel de nuit** reste plus sombre que les collines embrumées, ce qui découpe la crête à l'envers. Le défaut est visible sur l'image de nuit ci-dessus et dans la vidéo.
- **La camionnette** tient au second plan, pas en gros plan.
- **L'intérieur** est juste mais peu meublé.
- **Le soubassement de pierre** fait encore un peu « briques » de près.

## Ce que je n'ai pas pu juger

Je n'ai pas de carte graphique ici : chaque image a été calculée lentement, par logiciel. J'ai vu toutes les images de ce document, mais jamais la vitrine en mouvement à vitesse réelle. À regarder chez toi :

- **La fluidité**, dans les trois qualités. Le compteur d'images par seconde est en haut à droite.
- **Le scintillement** de l'herbe, des branches fines et de la brume quand la caméra bouge.
- **Les fuites de lumière** de la lampe à travers les murs (touche 1 pour comparer avec et sans lumière rebondie).
- **Les à-coups** au tout début de la visite et aux changements de lumière.
- **La marche libre** : je l'ai lancée et capturée, sans pouvoir la piloter. Les collisions (murs, clôture, meubles) n'ont pas été essayées à la main.

## Vérifications faites

- Les six scénarios de tests du jeu passent toujours, sans aucun échec. Aucun fichier du jeu n'a été modifié.
- La visite et la scène des personnages ont été rendues image par image à pas de temps fixe : ce que montre la vidéo est ce que joue la vitrine.

## Pour la décision 3 de l'étude (personnages en code ou modèles importés)

Les personnages faits en code suffisent pour tout ce qui se voit à plus de cinq mètres, dans la brume ou la nuit, et l'étude les sous-estimait sur ce point. Ils ne suffisent pas pour un zombie vu à un mètre cinquante en plein jour, ce qui arrive à chaque coup de batte dans le jeu. Ma recommandation : garder cette animation, et décider des corps sur une comparaison à courte distance.

Ce qui survivrait au branchement sur le vrai jeu : la démarche (pas lié à la distance, pieds plantés), les coups et la chute. Ce qui ne survivrait pas tel quel : ici le personnage se déplace lui-même vers un point, alors que dans le jeu c'est l'hôte qui impose la position du zombie à chaque instant. Cette adaptation n'est ni faite ni essayée.

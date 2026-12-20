# Walker Z — le jeu avec le rendu de la vitrine

*Le vrai jeu (`Jouer.bat`) porte maintenant le décor, la lumière et les personnages de la vitrine. Les règles n'ont pas changé.*

> **Depuis le 13 décembre 2026**, les règles ont beaucoup changé : voir [`simulation.md`](simulation.md). Ce document reste juste pour le décor du lotissement et les personnages ; la partie « Vérifications » et l'entrée « Au bord du terrain » des défauts connus sont dépassées.

| Avant | Maintenant |
|---|---|
| ![La rue du prototype](vitrine/avant-rue.jpg) | ![La rue du jeu](jeu/rue.jpg) |

**En vidéo** : [`jeu/partie.mp4`](jeu/partie.mp4), 46 secondes d'une partie jouée automatiquement (entrer dans la maison, prendre la batte, tuer le zombie, puis la rue de jour et de nuit). Elle a été calculée image par image : elle montre le rendu, pas la fluidité réelle.

## Ce qui a changé à l'écran

- **Lumière et atmosphère** : ciel, brume, soleil bas, trois lumières (crépuscule, jour gris, nuit).
- **Le quartier** : six maisons toutes un peu différentes (crépi, volets, fenêtres condamnées, gouttière qui pend), toits pentus, intérieurs avec plancher, table, étagère et lanterne.
- **La rue** : chaussée mouillée, deux épaves, poteaux et fils, herbe, feuilles mortes, grands arbres, pentes boisées au loin.
- **Les personnages** : les zombies et les autres joueurs ont un corps animé (marche, course, coup, encaissement, chute) à la place des boîtes et de la capsule.

| | |
|---|---|
| ![Les maisons](jeu/maisons.jpg) | ![Un intérieur](jeu/int.jpg) |
| ![Jour gris](jeu/jour.jpg) | ![Nuit](jeu/nuit.jpg) |
| ![Un zombie en jeu](jeu/perso-en-jeu-zombie.jpg) | ![Le zombie frappe](jeu/perso-en-jeu-coup.jpg) |

## Nouvelles touches

| Touche | Effet |
|---|---|
| F2 | Changer de lumière : crépuscule, jour gris, nuit |
| F3 | Qualité d'image : automatique, basse, moyenne, haute |
| F4 | Lampe torche (elle s'allume seule la nuit) |

## Les 60 images par seconde

La qualité est en **automatique** par défaut. Le jeu mesure le temps de calcul de chaque image : s'il dépasse le budget de 60 images par seconde pendant une seconde et demie, il baisse la qualité d'un cran, puis calcule moins de points si ça ne suffit pas. S'il a beaucoup de marge pendant huit secondes, il remonte.

Ce mécanisme n'a pas pu être essayé sur une vraie carte graphique : je n'en ai pas ici. Il a seulement tourné en rendu logiciel, où il descend bien au plus bas. À vérifier chez toi : que le jeu se stabilise à 60 sans faire le yoyo entre deux qualités.

## Ce qui change pour la partie

Presque rien, et c'est voulu : murs, portes, meubles, voitures et butin sont aux mêmes endroits, au centimètre.

- **Ajouté** : les poteaux le long de la route et les troncs des grands arbres sont des obstacles (les mêmes chez tous les joueurs). Les arbres sont hors de la zone où circulent les zombies.
- **Les fenêtres ne sont pas des ouvertures** : on voit à travers les vitres, mais ni les joueurs ni le regard des zombies ne passent. Un zombie ne te voit pas par la fenêtre.
- Lumière, qualité et lampe torche sont propres à chaque joueur : les autres ne voient pas ta lampe.

## Vérifications

- Les six scénarios de tests passent, sans aucun échec, avec le nouveau décor et les nouveaux personnages.
- Pieds des personnages : aucun glissement mesuré quand le jeu impose leur position, côté hôte comme côté client.

## Défauts connus

- De près, les personnages restent des mannequins : pas de visage, mains en moufles.
- La course du zombie est frénétique (quatre à cinq pas par seconde), et il fait une fente basse pendant deux dixièmes de seconde quand il démarre d'un coup.
- Un autre joueur sans arme garde les mains jointes comme s'il tenait une batte ; son coup de poing réutilise le geste de batte.
- Un joueur déjà mort quand on rejoint la partie rejoue sa chute.
- Les objets à ramasser et la main à l'écran sont encore des formes simples aux couleurs plates.
- Au bord du terrain (à 60 m du centre), on tombe toujours dans le vide comme avant, alors que le sol visible continue.
- Le corps d'un autre joueur n'a été vu que sur un banc d'essai, pas dans une vraie partie à deux à l'écran.

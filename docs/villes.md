# Les villes

*Premier jet du générateur de ville. Objectif final : quatre grandes villes sur la carte, des
villages plus petits en campagne.*

## Ce qu'il y a maintenant

Quatre des hameaux de la grande carte sont devenus des **villes** : à 2,2 km et à 3,5 km du
village de départ, de chaque côté. La carte porte 886 bâtiments (244 avant), dont 642 en ville.

![Plan d'une ville : rues, maisons (brun), commerces (jaune), zombies de départ (points rouges)](villes/plan.jpg)

Une ville, c'est :

- la **grande rue** : le hameau d'avant, avec ses maisons en retrait et leurs jardins ;
- des **rues parallèles** de part et d'autre (deux rangs de chaque côté quand la vallée est assez
  large), bordées des deux côtés de maisons mitoyennes, façade au ras du trottoir, la plupart à
  étage ;
- des **rues en travers** : deux qui ferment la ville à ses bouts, d'autres tous les 70 m entre les
  rangs de parallèles. Cela dessine des pâtés de maisons de 70 m sur 50 ;
- des **commerces** dispersés (boulangerie, café, pharmacie, épicerie), un toutes les dix à vingt
  maisons ;
- des passages entre les maisons vers les jardins du cœur des pâtés ;
- **un zombie tous les trente mètres de rue** à la création du monde : 164 pour les quatre villes
  (302 sur toute la carte).

![Une rue de ville](villes/rue.jpg)

Toutes les maisons se visitent et se fouillent comme celles du village : ce sont les mêmes.
Les parties déjà commencées gardent tout ce qu'elles avaient ; les villes y apparaissent, avec
leurs zombies, au premier chargement.

## Tenir 60 images par seconde

Mesuré avec le nouveau relevé `--test=mesure --ou=x,z` (le joueur est posé à cet endroit, on
laisse le monde se monter, on relève ce qui pèse sur une image).

**Le calcul du jeu.** Au centre d'une ville, 214 bâtiments sont montés autour du joueur et une
cinquantaine de zombies sont éveillés, contre 21 bâtiments et 13 zombies dans le bourg du village.

| Endroit | Bâtiments | Zombies éveillés | Temps de jeu par image (ici) |
|---|---|---|---|
| Bourg du village | 21 | 13 | 6,9 ms |
| Ville, avant optimisation | 214 | 52 | 28,4 ms |
| Ville, après | 214 | 51 | 7,8 ms |

(Ces temps sont ceux de cette machine d'essai, lente et sans carte graphique : ils se comparent
entre eux, pas à ton PC.)

Les bâtiments ne coûtent rien tant qu'ils ne font rien. Ce qui coûtait, c'étaient les zombies ;
trois choses ont changé, qui profitent aussi aux vagues :

- un zombie **sans proie et à plus de 40 m de tout joueur** ne réfléchit et ne bouge qu'un pas
  sur quatre (il rattrape la distance) ;
- un zombie **immobile n'envoie plus rien** sur le réseau : sa position n'est annoncée que
  lorsqu'elle change, plus un rappel deux fois par seconde (avant : soixante fois par seconde) ;
- le corps d'un personnage **loin ou hors du champ de la caméra** n'est recalculé qu'une image
  sur deux, quatre ou huit.

**L'affichage.** C'est le point à surveiller. Au cœur d'une ville la carte graphique a environ
deux fois plus à dessiner que dans le bourg du village :

| Endroit | Triangles par image | Appels d'affichage |
|---|---|---|
| Bourg du village | 5,3 millions | 536 |
| Ville, sur la grande rue | 10,8 millions | 940 |
| Ville, dans une rue parallèle | 11,6 millions | 886 |

Je ne peux pas dire d'ici si ton PC tient 60 images par seconde avec cette charge : il faut le
mesurer chez toi. Si ça ne tient pas, la suite logique est d'alléger ce qui est dessiné de loin
(maisons et personnages simplifiés à distance), pas de réduire la ville.

## Comment essayer

Suis la route vers l'est : la première ville est à 2,2 km (un quart d'heure à pied). Regarde le
compteur d'images dans la grande rue et dans une rue parallèle, de jour, avec des zombies autour.

Pour voir le plan d'un morceau de carte sans jouer :

```
godot --headless --path . -s outils/plan_carte.gd -- 2020 -200 2360 60 0.3 plan.png
```

## Ce qu'on dessine de loin

En centre-ville, la carte graphique recevait environ 11 millions de triangles par image, dont
7 pour les seuls bâtiments. Chaque maison est maintenant coupée en trois couches :

- les murs, le toit, les vitres : toujours dessinés ;
- l'intérieur (sols, plafonds, plâtre, meubles) : dessiné à moins de 70 m ;
- les détails de façade (huisseries, volets, gouttières, chevrons) : dessinés à moins de 110 m,
  sans ombre portée.

Le brouillard cache de toute façon ce qui est au-delà. Résultat au même endroit : 6,9 millions de
triangles au lieu de 11 (mesure `--test=mesure --ou=2190,-8`, détail par famille avec `--detail`).

## Limites de ce premier jet

- Ce sont des villes de maisons : pas encore d'immeubles, de place, d'église ni de mairie, pas de
  bâtiments particuliers (école, hôpital, commissariat, supermarché).
- La grande rue n'est reliée aux parallèles qu'aux deux bouts de la ville (on passe aussi à pied
  entre les maisons).
- Les villes restent petites (280 m sur 210 pour les plus grandes) parce que la vallée ne fait
  que 400 m de large : pour de vraies grandes villes, il faudra élargir la carte.
- Pas de voitures abandonnées ni de mobilier de rue dans les rues nouvelles.
- Vérifié par les tests automatiques et à l'image, pas en jouant sur une vraie carte graphique.

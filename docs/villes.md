# Les villes

*Premier jet du générateur de ville. Objectif final : quatre grandes villes sur la carte, des
villages plus petits en campagne.*

## Ce qu'il y a maintenant

La carte fait **8 km sur 1** (elle faisait 400 m de large). Elle porte 2 569 bâtiments, dont
près de 2 430 dans quatre **villes** : deux grandes (480 m sur 420, à 2,2 km du village de départ de
chaque côté) et deux moyennes (310 m sur 310, à 3,5 km).

![La carte entière : la route principale, les deux routes secondaires, les traverses, les quatre villes](villes/carte.jpg)

**Le réseau routier.** En plus de la route principale : une route secondaire au nord et une au
sud, qui serpentent à 300-380 m d'elle et la rejoignent aux deux bouts de la carte, et dix-huit
traverses qui relient les trois (dix en campagne, à l'écart des hameaux, et deux par ville, dans
le prolongement de ses rues du bout). On peut donc contourner une ville, ou y entrer par
n'importe quel côté.

![Plan d'une grande ville : rues, maisons (brun), commerces (jaune), zombies de départ (points rouges)](villes/plan.jpg)

Une ville, c'est :

- la **grande rue** (la route principale), bordée de commerces serrés et, au centre,
  d'**immeubles** de trois ou quatre niveaux ; les rues voisines du centre en ont aussi ;
- des **rues parallèles** de part et d'autre, tous les 52 m : quatre de chaque côté dans les
  grandes villes, trois dans les moyennes, bordées des deux côtés de maisons mitoyennes, façade au
  ras du trottoir ;
- des **rues en travers** tous les 70 m environ, qui vont d'un bord à l'autre de la ville **en
  croisant la grande rue** : on passe partout d'une rue à l'autre ;
- des **commerces** (boulangerie, café, pharmacie, épicerie) : un toutes les trois à six maisons
  sur la grande rue, un toutes les dix à vingt ailleurs ;
- au centre, sur la grande rue, **la place** : l'église au fond, la mairie d'un côté, l'école de
  l'autre ; dans les pâtés voisins, l'**hôpital** (bâti comme une grande pharmacie : on y trouve
  de quoi se soigner), le **supermarché** (une grande épicerie) et la **gendarmerie** ;
- des **voitures abandonnées** : plus de 300 dans les rues des quatre villes, garées le long du trottoir
  ou laissées en travers. On ne les traverse pas, les zombies les contournent ;
- des **réverbères** (éteints) tous les quarante mètres, un monument, une fontaine et des bancs
  sur la place ;
- des passages entre les maisons vers les jardins du cœur des pâtés ;
- **un zombie tous les trente mètres de rue** à la création du monde : 700 pour les quatre villes
  (838 sur toute la carte).

![La grande rue et ses immeubles ; à gauche, l'hôpital](villes/grande_rue.jpg)

![La place d'une ville : le monument, la mairie, le pignon de l'église à gauche](villes/place.jpg)

![Une rue en travers, vers la grande rue](villes/travers.jpg)

![Une rue de ville : réverbère, voiture abandonnée](villes/rue.jpg)

Toutes les maisons se visitent et se fouillent comme celles du village : ce sont les mêmes.
Les parties déjà commencées se rechargent : le village de départ et les trois premiers hameaux
gardent tout ce qu'elles y avaient. Plus loin, les villes ont été rebâties : ce qui y avait été
ouvert, fouillé ou posé par terre repart de zéro, et les rues nouvelles reçoivent leurs zombies.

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

Avec la grande carte, le compte était remonté à 9,9 millions au cœur d'une grande ville. Le détail
par famille a montré que les bâtiments n'en faisaient plus que 2,7 : le reste venait de la forêt
des versants (désormais à 500 m, invisible mais dessinée : 3,4 millions), des arbres de jardin de
toute la carte (un maillage chacun, plus d'un millier) et des ombres. Maintenant :

- la forêt des versants n'est plus dessinée au-delà de 450 m ;
- les arbres de jardin partagent huit modèles et sont posés par dalle, dessinés à moins de 260 m
  (ceux du village de départ gardent chacun leur forme) ;
- les murs d'une dalle et les épaves ne sont plus dessinés au-delà de 260 m.

Au cœur d'une grande ville : **5,5 à 6,4 millions de triangles** selon l'endroit (le plus chargé :
la grande rue, entre les immeubles), contre 5,3 dans le bourg du village de départ.

## Ce que la grande carte a demandé

- **Le lancement.** Avec un millier de zombies, leur donner un corps à tous au lancement prenait
  plus d'une minute. Ceux qui sont à plus de 300 m du village de départ (ou de là où les joueurs
  s'étaient arrêtés) dorment maintenant dès le départ, et se réveillent quand on approche.
  Le sol lointain n'est plus préparé d'avance (9 s de gagnées ici).
- **Les murs.** Tous les murs d'un bâtiment forment un seul corps physique au lieu d'un par pan :
  au cœur d'une grande ville, 535 bâtiments sont montés autour de l'hôte, soit 33 000 nœuds au
  lieu de 46 000.
- **Les zombies.** Ils prennent corps à 125 m d'un joueur et le perdent à 160 m (150 et 185
  avant) : le brouillard les cache de toute façon. Au-delà de 95 m, leur corps n'est recalculé
  qu'une image sur huit.
- **Le suivi des dalles.** La carte en compte 800 : à chaque passe, on ne regarde plus que celles
  d'alentour.

Les mesures de temps de cette machine virtuelle varient du simple au double d'un essai à l'autre :
elles ne permettent pas de dire si le cœur d'une grande ville tient 60 images par seconde sur une
vraie carte graphique. **C'est à vérifier en jouant**, compteur d'images affiché, au milieu d'une grande ville.

## Limites

- Les immeubles ne se visitent qu'au rez-de-chaussée, comme les maisons à étage.
- L'école, l'hôpital, le supermarché et la gendarmerie ont leur enseigne et leur taille, mais
  l'intérieur de la mairie, de la pharmacie ou de l'épicerie dont ils sont tirés.
- Le quadrillage est régulier, toutes les villes se ressemblent.
- Entre les routes, la campagne est une prairie nue : ni bois, ni haies, ni fermes.
- Les routes secondaires n'ont ni épaves ni poteaux.
- Vérifié par les tests automatiques et à l'image, pas en jouant sur une vraie carte graphique.

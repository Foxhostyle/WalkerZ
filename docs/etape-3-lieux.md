# Walker Z — étape 3 : les lieux qui se fouillent

*L'étape s'est faite en trois tranches : les portes et les fenêtres, le village à la française avec ses pièces et ses meubles, puis les objets.*

## Tranche 1 : portes et fenêtres (faite)

| | |
|---|---|
| ![Porte fermée, fenêtre condamnée, fenêtre vitrée](etape3/porte-fermee.jpg) | ![Fenêtre barricadée](etape3/planches.jpg) |

### Les portes

- **Un appui sur E** : on ouvre ou on ferme **doucement**, en une seconde et demie. Les zombies ne l'entendent qu'à 2 m.
- **Un second appui pendant qu'elle bouge** : on la pousse ou on la claque **d'un coup**. C'est immédiat, et ça s'entend à 10 m.
- **Une porte peut grincer** quand on la manœuvre doucement : ça s'entend alors à 7 m. Chaque porte a son caractère, fixé à la création du monde (certaines ne grincent presque jamais, d'autres souvent), et une porte forcée ou cognée par un zombie grince bien plus.
- Une porte fermée arrête le regard des zombies et leur passage.
- Certaines sont **verrouillées**. De l'intérieur, on les ouvre normalement. De l'extérieur, il faut les **forcer** : garder E enfoncé quatre secondes. C'est très bruyant (les zombies l'entendent à 14 m) et la porte en ressort abîmée.
- De l'intérieur, **F** verrouille et déverrouille. Le verrou n'arrête pas les zombies, il arrête les autres joueurs.
- **Un zombie ne sait pas ouvrir une porte.** En chasse, il cogne dessus : une porte intacte tient une douzaine de secondes face à un seul zombie, moins si elle a été forcée, moins encore s'ils sont plusieurs. Une porte défoncée ne se referme plus.

Autour du point de départ, trois maisons sont ouvertes (dont celle d'en face), deux sont fermées, une est verrouillée. Dans le reste du village, une porte sur trois est ouverte et une sur quatre est verrouillée.

### Les fenêtres

- Ce sont de **vraies ouvertures** : on voit à travers la vitre, et les zombies aussi. Se cacher dans une maison demande maintenant de rester hors de vue des fenêtres.
- **E** casse la vitre. Les zombies l'entendent à 18 m, c'est le bruit le plus fort du jeu. À mains nues, une fois sur deux on s'ouvre la main.
- Vitre cassée, **E** enjambe la fenêtre, dans les deux sens.
- **Les planches** : certaines fenêtres sont condamnées au départ. Garder E enfoncé trois secondes arrache une planche, qui va dans le sac (1,5 kg, trois cases). Avec une planche dans le sac, garder **F** enfoncé trois secondes la cloue sur une fenêtre. Une seule planche suffit à boucher la vue ; il en tient trois.
- Les zombies ne passent pas par les fenêtres.

### Les sons

Sept sons nouveaux, réglables dans Paramètres > Sons comme les autres : porte qui s'ouvre, qui se ferme, qui grince, porte forcée ou défoncée, zombie qui cogne, vitre brisée, planche clouée ou arrachée.

### Vérifications

- Huit scénarios de tests passent. Le huitième, nouveau, vérifie tout ce qui précède, jusqu'au zombie qui cogne, défonce la porte, entre et frappe.
- Deux images du jeu ont été regardées : portes fermées, vitres, planches.

### Ce qui n'est pas fait dans cette tranche

- **Les mondes sauvegardés avant cette version ne sont plus lisibles** : le jeu les met de côté et repart d'un monde neuf, comme convenu.
- **Je n'ai pas vu les portes pivoter ni un joueur enjamber** : l'animation du battant et le passage par la fenêtre sont vérifiés par les règles, pas à l'image.
- **Les zombies ne s'attaquent ni aux fenêtres ni aux planches.** Une maison aux portes fermées et aux fenêtres barricadées n'est donc menacée que par ses portes.
- **Enjamber ne vérifie pas ce qu'il y a derrière** : si un meuble est juste sous la fenêtre, on peut atterrir dedans.
- **Un zombie qui erre** (sans chasser) bute contre une porte fermée sans cogner.
- **Pas de planches à ramasser** ailleurs que sur les fenêtres condamnées.
- **Les volets** restent un décor.

## Tranche 2 : le village à la française (faite, première version)

| | |
|---|---|
| ![La Grande Rue](etape3/grande-rue.jpg) | ![La place et l'église](etape3/place.jpg) |

Le quadrillage de pavillons a laissé la place à un vrai bourg.

![Le café-tabac et la boulangerie, au crépuscule](etape3/cafe.jpg)

### Le plan

- **La sortie du bourg**, à l'ouest : les six pavillons d'origine, autour du point de départ. Rien n'y a changé.
- **La route** file vers l'est, tourne, et devient la **Grande Rue**.
- **Côté nord de la Grande Rue** : sept maisons mitoyennes à étage, façades au ras du trottoir, toutes de hauteur et de couleur différentes. Parmi elles, la **boulangerie** et le **café-tabac**.
- **La place de l'église**, en terre stabilisée : la fontaine (à sec), le monument aux morts, deux bancs, des platanes.
- **L'église**, en pierre, avec son clocher-porche et sa flèche d'ardoise, au fond de la place.
- **La mairie**, avec son drapeau, sur le côté ouest.
- **La pharmacie** (sa croix verte), **l'épicerie** et une maison, sur le côté est.
- **Une ruelle** part du coin de la place, tourne deux fois entre trois maisons posées de travers, et rejoint la route près des pavillons.

En tout 21 bâtiments, 13 zombies (un près du départ, douze dans le bourg), cinq épaves.

### Des pièces

- Les maisons du bourg ont **deux pièces** : la salle sur la rue, la cuisine derrière, séparées par une cloison et sa porte. Une porte de derrière donne sur l'arrière.
- Les commerces ont la **boutique** (vitrine et porte sur la rue) et la **réserve** derrière, avec une porte de service.
- La mairie a une salle et un bureau. L'église est une nef, avec une petite porte sur le côté.
- Les portes intérieures marchent comme les autres (doucement ou d'un coup), mais ne se verrouillent pas et cèdent plus vite.

### Des meubles à fouiller

Dans le bourg, **le butin ne se voit plus** : il est rangé. Viser un meuble et garder **E** enfoncé deux secondes le fouille ; ce qu'il contient apparaît dessus, ou par terre devant s'il est haut. Un meuble ne se fouille qu'une fois, et il peut être vide.

| Lieu | Meubles | On y trouve surtout |
|---|---|---|
| Maison | buffet, placard de cuisine, frigo | conserves, eau, allumettes, piles, parfois une planche |
| Boulangerie, épicerie | rayonnages, placard de réserve | conserves, eau |
| Café-tabac | comptoir, rayonnages, réserve | eau, allumettes |
| Pharmacie | rayonnages, réserve | bandages, désinfectant, antibiotiques, attelles |
| Mairie | deux armoires | piles, allumettes |
| Église | une armoire | allumettes, bandage, eau |

Le contenu est tiré une fois à la création du monde. Dans les pavillons du départ, le butin reste posé en vue, comme avant.

### Vérifications

- Les huit scénarios de tests passent. Ils vérifient en plus : qu'aucune porte ne donne dans un autre bâtiment, qu'aucun zombie n'apparaît dans un mur, que chaque pièce de chaque bâtiment est accessible à pied depuis la rue, et qu'un meuble de la pharmacie se fouille (le butin apparaît à portée de main, une seule fois). Ce dernier contrôle a trouvé et fait corriger des meubles qui bouchaient le passage.
- Quatre images du bourg ont été regardées.

### Ce qui n'est pas fait

- **L'étage ne se visite pas** : il n'y a pas d'escalier. Il fait la silhouette des maisons, c'est tout.
- **Toutes les maisons du bourg ont le même plan** (deux pièces), à la largeur près. Pas encore de chambre ni de salle de bain.
- **Les meubles ne s'ouvrent pas à l'image** : le butin apparaît, mais les portes du placard ne bougent pas.
- **Pas de jardins ni de murets** derrière les maisons, pas de lavoir, pas d'abribus, pas de panneau d'entrée de village.
- **Les vitraux de l'église** sont un décor : on ne voit pas à travers.
- **Les mondes sauvegardés avant cette version ne sont plus lisibles**, encore une fois.
- **Fluidité non mesurée** avec ce village.

## Tranche 3 : les objets (faite)

### La nourriture se périme

- **Le pain** se garde un jour et demi de jeu, **les fruits** deux jours et demi (un jour de jeu vaut une heure). Les conserves et les biscuits ne se périment pas.
- Dans le sac, un objet périmé est marqué **« avarié »**. Avarié, il nourrit moitié moins, et sept fois sur dix il rend malade.
- **L'intoxication** dure un quart d'heure : on vomit, on perd son eau cinq fois plus vite, le souffle est court, la santé baisse un peu.

### L'eau

- Boire une bouteille laisse une **bouteille vide**, qu'on garde.
- Les maisons du bourg ont un **évier**. Viser le robinet et appuyer sur E remplit une bouteille vide ; sans bouteille, on boit au jet.
- **L'eau du robinet n'est pas sûre** : trois fois sur dix, elle intoxique. Une **pastille de purification** rend potable une bouteille remplie au robinet.
- **Au bout de trois jours de jeu, les robinets ne coulent plus.**

L'eau n'est donc plus comptée à trois bouteilles : on peut tenir longtemps, à condition de trouver des bouteilles, des pastilles, et de s'y prendre avant que l'eau s'arrête.

### Les outils

| Outil | En main ou dans le sac | Effet |
|---|---|---|
| **Pied-de-biche** | en main | Force une porte en 1,5 s au lieu de 4, avec moins de bruit (8 m au lieu de 14) et moins de dégâts. Arrache une planche en 1 s au lieu de 3. C'est aussi l'arme la plus forte, mais lente et lourde (2 kg). |
| **Marteau** | dans le sac | Cloue une planche en 1,5 s au lieu de 3. Arme passable. |
| **Couteau de cuisine** | en main | Arme rapide, courte, qui ne repousse pas le zombie. |

### Où on trouve quoi

Tout ça est rangé dans les meubles du bourg : le pain à la boulangerie, les fruits dans les frigos et à l'épicerie, les pastilles à la pharmacie et à l'épicerie, le couteau dans les cuisines, le marteau et le pied-de-biche dans les réserves, les bouteilles vides au café et dans les cuisines. Les pavillons du départ n'ont pas changé.

### Un zombie mieux distrait

Au passage, un défaut de comportement a été corrigé : un zombie qui avait perdu de vue un joueur ignorait les bruits suivants et restait planté au dernier endroit où il l'avait vu. Maintenant, s'il ne voit ni n'entend plus sa proie, un bruit le fait venir.

### Vérifications

- Les huit scénarios passent. Le scénario « survie » vérifie en plus : pain avarié reconnu dans le sac et moitié moins nourrissant, intoxication, bouteille vide après avoir bu, remplissage au robinet, pastille, robinet à sec après trois jours, durées des gestes avec outils.

### Ce qui n'est pas fait

- **Pas de cuisson ni d'eau bouillie** : il faudra le feu, à l'étape 5.
- **Pas d'eau de pluie**, pas de puits : la fontaine de la place est à sec.
- **Les objets au sol ne montrent pas s'ils sont avariés** : on ne le voit qu'une fois dans le sac.
- **Les nouveaux objets ont des formes simples** et une icône générique dans le sac.
- **Les armes ne s'usent pas** : prévu à l'étape 4.
- **L'équilibrage** (durées de conservation, risques, trois jours d'eau) est une première estimation.

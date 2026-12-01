# Walker Z — le jeu avec le rendu de la vitrine

*Le vrai jeu (`Jouer.bat`) porte maintenant le décor, la lumière et les personnages de la vitrine. Les règles n'ont pas changé.*

| Avant | Maintenant |
|---|---|
| ![La rue du prototype](vitrine/avant-rue.jpg) | ![La rue du jeu](jeu/rue.jpg) |

**En vidéo** : [`jeu/partie.mp4`](jeu/partie.mp4), 46 secondes d'une partie jouée automatiquement (entrer dans la maison, prendre la batte, tuer le zombie, puis la rue de jour et de nuit). Elle a été calculée image par image : elle montre le rendu, pas la fluidité réelle.

## Ce qui a changé à l'écran

- **Lumière et atmosphère** : ciel, brume, soleil bas, trois lumières (crépuscule, jour gris, nuit).
- **Le quartier** : six maisons toutes un peu différentes (crépi, volets, fenêtres condamnées, gouttière qui pend), toits pentus, intérieurs avec plancher, table, étagère et lanterne.
- **La rue** : chaussée mouillée, deux épaves, poteaux et fils, herbe, feuilles mortes, grands arbres, pentes boisées au loin.
- **Les personnages** : les zombies et les autres joueurs ont un corps animé (marche, course, coup, encaissement, chute) à la place des boîtes et de la capsule.

## Les personnages, de plus près

Les zombies et les survivants ne sont plus des mannequins lisses. Chacun a un vrai visage (voir plus bas), des oreilles, des cheveux, des mains avec des doigts, et des vêtements qui ont une matière : trame du tissu, plis, usure, boue qui remonte par le bas des jambes, sang séché aux bords déchirés. Aucune image n'est utilisée : tout est calculé.

Chaque personnage est différent selon son numéro : taille, corpulence, teint, coiffure, vêtements (chemise, maillot, pull, veste), manche arrachée, pied nu, blessures. Les survivants portent une capuche, un bonnet ou rien. Toutes les teintes restent ternes ; le rouge ne sert qu'au sang.

| Les morts | Les vivants |
|---|---|
| ![Six zombies](jeu/perso-zombies.jpg) | ![Six survivants](jeu/perso-survivants.jpg) |

### Les visages

Chaque visage est sculpté finement (front, arcades, paupières, arête et ailes du nez, pommettes, lèvres, menton), puis dessiné au point près : yeux avec iris et pupille, cils, sourcils poil par poil, narines, lèvres, barbe naissante, rides du front et pli du nez à la bouche. Les traits changent d'une personne à l'autre : mâchoire, menton, nez, arcades, joues, lèvres, âge, barbe.

Les morts ont les orbites creusées et cernées, les yeux voilés, les joues rentrées, la bouche entrouverte sur les dents et des plaies sèches. La chevelure s'effiloche à sa lisière au lieu de finir en bord net.

![Visages de près : quatre morts, quatre vivants](jeu/perso-visages.jpg)

Les visages bougent :

- **Les morts** ne clignent pas et fixent. Leur mâchoire pend et remue au repos, s'ouvre davantage quand ils chassent, s'ouvre en grand quand le bras se lève et claque quand le coup tombe.
- **Les vivants** clignent des yeux, leur regard se déplace par à-coups, ils serrent les yeux quand ils encaissent un coup et ouvrent la bouche dans l'effort ou en courant.

![Mort au repos puis qui attaque ; vivant au repos puis qui encaisse](jeu/perso-visages-animes.jpg)

Pour comparer les apparences, lancer la scène `scenes/vitrine_perso.tscn` avec les options `-- --perso=zombie --vue=rang --rang=6` (ou `--perso=survivant` ; `--tour=180` pour les voir de dos, `--vue=portrait` pour les visages).

| | |
|---|---|
| ![Les maisons](jeu/maisons.jpg) | ![Un intérieur](jeu/int.jpg) |
| ![Jour gris](jeu/jour.jpg) | ![Nuit](jeu/nuit.jpg) |
| ![Un zombie en jeu](jeu/perso-en-jeu-zombie.jpg) | ![Le zombie frappe](jeu/perso-en-jeu-coup.jpg) |

## Choisir son personnage

Le menu a maintenant un volet « Ton personnage », avec un aperçu qui tourne. On y choisit :

- la couleur de la **veste**, du **pantalon** et du **sac**, parmi douze teintes ternes (pas de rouge : il reste réservé au sang) ;
- la **coiffe** : capuche, bonnet ou tête nue, et la couleur du bonnet ;
- la **silhouette** : 24 corps et visages différents.

Le choix est gardé d'une fois sur l'autre et envoyé à l'hôte à la connexion : c'est ainsi que les autres joueurs te voient. On ne se voit pas soi-même en jeu, d'où l'aperçu. La tenue ne se change pas en cours de partie.

| Dans le menu | Vue par un autre joueur |
|---|---|
| ![Le volet du menu](jeu/tenue-menu.jpg) | ![La même tenue en partie](jeu/tenue-en-jeu.jpg) |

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

- Les visages n'ont pas d'expression au-delà de la mâchoire, des paupières et du regard : pas de sourcils qui se froncent, pas de lèvres qui se retroussent.
- Dans le jeu, le zombie ne tourne pas encore les yeux vers sa proie, et les yeux d'un autre joueur regardent toujours droit devant.
- Les nouvelles matières des personnages n'ont été vues qu'en rendu logiciel : leur coût sur une vraie carte graphique n'est pas mesuré. Fabriquer un personnage prend environ 60 millièmes de seconde (mesuré ici), au moment où il apparaît : avec une dizaine de zombies, cela allonge le chargement de moins d'une seconde.
- La course du zombie est frénétique (quatre à cinq pas par seconde), et il fait une fente basse pendant deux dixièmes de seconde quand il démarre d'un coup.
- Un autre joueur sans arme garde les mains jointes comme s'il tenait une batte ; son coup de poing réutilise le geste de batte.
- Un joueur déjà mort quand on rejoint la partie rejoue sa chute.
- Les objets à ramasser et la main à l'écran sont encore des formes simples aux couleurs plates.
- Au bord du terrain (à 60 m du centre), on tombe toujours dans le vide comme avant, alors que le sol visible continue.
- Le test « mort et réapparition à deux joueurs » échoue de temps en temps sur « les 2 objets sont tombés au sol » (une fois sur cinq ici). C'était déjà le cas avant les nouveaux personnages.

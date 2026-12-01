# Walker Z — étape 4 : les zombies et le combat

*Inspiration : The Walking Dead. Un zombie ne meurt que par le cerveau. L'étape se fait en trois tranches ; la première est faite.*

## Tranche 1 : la règle du cerveau (faite)

![Un zombie au crâne enfoncé](etape4/crane.jpg)

### Viser

- **Le coup part là où on regarde.** Un petit point à peine visible au centre de l'écran montre où. C'est la seule aide affichée en permanence.
- Selon la hauteur visée, le coup touche **la tête**, **le corps** ou **les jambes**. Viser à côté de la tête, même à la bonne hauteur, c'est toucher le corps.

### Ce que fait un coup

| Où | Effet |
|---|---|
| **À la tête**, avec une arme contondante | Le crâne s'entame. Il faut deux coups de pied-de-biche, trois de batte ou de marteau, une douzaine de coups de poing. |
| **À la tête**, avec le couteau | La lame se plante : mort immédiate, sans un cri. Sauf si le zombie est en train de frapper : la lame ripe et ne fait qu'entailler. |
| **Au corps** | Aucun dégât au crâne. Le zombie recule, et finit par **tomber** (trois coups de batte environ). |
| **Aux jambes** | Comme au corps, mais il tombe plus vite. |
| **Sur un zombie à terre** | Tout coup compte pour la tête, et moitié plus fort. Il se relève au bout de trois secondes et demie. |

Les coups au corps ne tuent donc jamais. Deux façons de s'en sortir : viser juste, ou faire tomber puis achever.

### Les dégâts se voient

Le crâne passe par trois états : entamé, enfoncé, défoncé. Une plaie sombre s'élargit sur le dessus, le sang coule sur le visage, puis la tête s'affaisse. Tous les joueurs voient la même chose.

### Lents et vifs

- **Quatre zombies sur cinq sont lents** : 1,7 m/s en chasse. On les distance en marchant. Le danger vient du nombre, des portes, et des moments où l'on est occupé.
- **Un sur cinq est vif** : 4,2 m/s, plus rapide qu'un joueur qui marche. Celui qui est près du point de départ est de ceux-là.

### Vérifications

- Neuf scénarios de tests passent. Le neuvième, nouveau, vérifie : le corps n'entame pas le crâne, le zombie tombe en trois coups, un coup à terre compte moitié plus, la visée à la tête porte, la visée aux jambes ne porte pas, la lame plantée tue sans cri, les stades visibles suivent le crâne.
- Une image d'un zombie au crâne enfoncé a été regardée.

### Ce qui n'est pas fait dans cette tranche

- **Le geste du couteau à l'écran** est un simple coup droit devant ; je ne l'ai pas vu en mouvement.
- **Les autres joueurs** voient le geste de batte quel que soit l'outil.
- **Un zombie à terre ne rampe pas** : il attend de se relever.
- **Pas de jambe cassée** qui le ferait ramper pour de bon.
- **Les dégâts à la tête sont stylisés** : des formes sombres sur un mannequin, pas du réalisme.
- **L'équilibrage** (nombre de coups, vitesse des lents, temps à terre) est une première estimation.

## Tranche 2 : les zombies qui arrivent avec le temps (à faire)

- **Le casqué** : les coups à la tête glissent ; il faut le faire tomber et planter sous le casque. Il n'apparaît qu'après quelques jours.
- **Le claqueur** : presque aveugle, il entend tout et il court. Il ne se tue qu'au couteau, par derrière, accroupi et en silence.

## Tranche 3 : le coriace et les armes à feu (à faire)

Un zombie qu'aucune arme blanche ne tue. Les armes à feu : munitions comptées, bruit qui porte loin.

## Reste du plan pour cette étape

Armes qui s'usent ; groupes de zombies qui dérivent vers le bruit ; mort qui pèse (le corps se relève, retour en nouveau survivant).

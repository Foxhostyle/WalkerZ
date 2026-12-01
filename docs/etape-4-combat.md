# Walker Z — étape 4 : les zombies et le combat

*Inspiration : The Walking Dead. Un zombie ne meurt que par le cerveau. L'étape se fait en trois tranches ; les deux premières sont faites.*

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

## Tranche 2 : les zombies qui arrivent avec le temps (faite)

| Le casqué | Le claqueur |
|---|---|
| ![Un zombie casqué](etape4/casque.jpg) | ![Un claqueur](etape4/claqueur.jpg) |

### Les vagues

Le monde n'est plus figé. **Chaque nouveau jour de jeu** (une heure), une vague arrive par les routes et la ruelle : quatre zombies au bout du premier jour, un de plus à chaque jour suivant, tant qu'il y en a moins de 28 debout.

- **Dès le deuxième jour** : des claqueurs se mêlent aux vagues.
- **Dès le troisième jour** : des casqués.

Au départ, il n'y a que des rôdeurs et quelques vifs.

### Le casqué

- Lent comme un rôdeur, mais **les coups à la tête glissent** : ils n'enlèvent presque rien au crâne, et le métal sonne.
- **Le casque encaisse** : au troisième coup de batte (au deuxième de pied-de-biche), il saute. Tête nue, c'est un rôdeur ordinaire.
- **De face, le couteau ripe.** Mais si on le fait tomber (coups au corps ou aux jambes), la lame passe sous la visière et le tue d'un coup.

### Le claqueur

- **Aveugle.** Immobile, on peut se tenir à quelques mètres sans qu'il réagisse. Il ne vous sent qu'au contact.
- **Il entend deux fois et demie plus loin** qu'un autre zombie : la course à 30 m, la marche à près de 9 m, un coup à 25 m. Accroupi, on reste silencieux.
- **Il court** à 5 m/s : un joueur ne le distance qu'en courant, et pas longtemps.
- **Il frappe fort** : 35 au lieu de 20.
- **Ni les coups ni une lame de face n'y font rien**, et il ne tombe pas.
- **Une seule façon de le tuer** : le couteau, planté dans le crâne, **par derrière**. Donc accroupi, en silence, dans son dos.
- **On l'entend** : il claque sans arrêt, ce qui permet de le repérer avant de le voir. Le son a ses variantes dans la fenêtre des sons, comme celui du coup sur un casque.

### Pour essayer sans attendre trois heures

Double-clique sur **`Jouer-jour-3.bat`** : le monde hébergé démarre au troisième jour, et la vague du jour (avec des claqueurs et des casqués, selon le tirage) arrive tout de suite. Les robinets, eux, ne coulent déjà plus.

### Vérifications

- Les neuf scénarios passent. Le scénario « cerveau » vérifie en plus : la lame ripe sur le casque, la batte glisse, le casque saute au troisième coup, tête nue le coup porte plein, à terre la lame passe ; le claqueur ne remarque pas un joueur immobile à six mètres, ne craint ni la batte ni la lame de face, meurt d'une lame par derrière ; une vague arrive avec le jour.
- Deux images ont été regardées (ci-dessus).

### Ce qui n'est pas fait dans cette tranche

- **Le claqueur ressemble à un zombie avec une masse pâle sur la tête** : lisible, pas beau.
- **Je n'ai rien entendu** : le choix du claquement est à faire à l'oreille.
- **Le casque qui saute ne tombe pas au sol** : il disparaît.
- **Les vagues arrivent sans prévenir** et toujours par les mêmes cinq endroits.
- **L'équilibrage** (taille des vagues, proportion de claqueurs, ouïe) est une première estimation.

## Tranche 3 : le coriace et les armes à feu (à faire)

Un zombie qu'aucune arme blanche ne tue. Les armes à feu : munitions comptées, bruit qui porte loin.

## Reste du plan pour cette étape

Armes qui s'usent ; groupes de zombies qui dérivent vers le bruit ; mort qui pèse (le corps se relève, retour en nouveau survivant).

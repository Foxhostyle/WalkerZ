# Walker Z — étape 4 : les zombies et le combat

*Inspiration : The Walking Dead. Un zombie ne meurt que par le cerveau. L'étape s'est faite en trois tranches.*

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

## Tranche 3 : le fusil de chasse et le coriace (faite)

![Le coriace, fusil en main](etape4/coriace.jpg)

### Le fusil de chasse

L'arme à feu d'un village français : un fusil à deux coups.

- **Il n'y en a qu'un** dans le village, rangé dans le buffet de la dernière maison de la ruelle, avec une cartouche dedans.
- **Les cartouches** vont par deux. On en trouve parfois dans les buffets et dans les armoires de la mairie (il y en a toujours au moins une paire à la mairie). Clic droit dans le sac, « Recharger le fusil » : les deux canons sont pleins.
- **Le tir part là où on regarde**, comme les coups. La gerbe de plombs s'élargit avec la distance : de près, il faut viser ; de loin, elle touche plus large mais on vise moins bien la tête.
- **À la tête** : mort immédiate pour un rôdeur, un vif ou un claqueur. **Au corps** : le zombie est jeté à terre, sans mourir.
- **Le casque arrête la première décharge** (et saute) ; la seconde tue.
- **Le bruit** : les zombies l'entendent à 90 m, c'est-à-dire tout le village. Un coup de fusil règle un problème et en appelle dix.
- **Vide**, il fait un clic. Le sac montre ce qu'il reste dedans (« 1 / 2 »).

### Le coriace

- **Plus grand** que les autres, plus rapide qu'un rôdeur (2,6 m/s) mais on le distance en marchant.
- **Aucune arme blanche n'y fait rien** : ni les coups, ni la lame, et il ne tombe pas.
- **Deux décharges à la tête** le tuent. Au corps, elles ne font que le freiner un instant.
- Il frappe à 45 (un rôdeur : 20) et **défonce une porte en trois coups**.
- Il n'arrive qu'**à partir du cinquième jour**, et jamais plus de deux à la fois.

Sans fusil chargé, la seule réponse au coriace est de s'en aller.

Pour en croiser un sans attendre : **`Jouer-jour-5.bat`** fait démarrer le monde au cinquième jour. La vague du jour peut en contenir un, selon le tirage.

### Vérifications

- Les neuf scénarios passent. Le scénario « cerveau » vérifie en plus : une décharge à la tête tue à neuf mètres, un zombie à soixante mètres l'entend, au corps elle jette à terre, le fusil vide fait un clic sans tirer, la recharge consomme les cartouches ; le coriace n'est entamé par aucune arme blanche et tombe à la seconde décharge à la tête.
- Une image a été regardée (ci-dessus).

### Ce qui n'est pas fait dans cette tranche

- **Pas de visée à l'épaule** : on tire au jugé, avec le petit point au centre.
- **Le fusil est une simple barre sombre** à l'écran, sans flamme ni fumée au départ du coup.
- **Recharger est instantané.**
- **Un seul modèle d'arme à feu.** Pas de pistolet ni de carabine.
- **Le coriace ne se distingue que par sa taille** : même corps que les autres, en plus grand.
- **Je n'ai rien entendu** : la détonation est à choisir à l'oreille dans la fenêtre des sons.
- **L'équilibrage** (une seule arme, rareté des cartouches, portée du bruit) est une première estimation.

## Pour finir l'étape : usure, meutes, mort qui pèse (fait)

### Les armes s'usent

- Chaque coup **qui porte** use l'arme ; un coup dans le vide, non. Contre un casque, elle s'use trois fois plus vite.
- Une batte tient 45 coups, un couteau 35, un marteau 90, un pied-de-biche 150. Une arme trouvée a déjà servi : il lui reste entre la moitié et la totalité.
- Le sac le dit en mots : « usée », « abîmée », « près de casser ». Puis elle **casse entre tes mains**, en plein combat.
- Le fusil ne s'use pas.

### Les zombies font meute

- **Ils s'agglutinent** : un zombie qui erre rejoint deux fois sur trois le plus proche de ses semblables. Avec le temps, les isolés deviennent des groupes.
- **Ils s'ameutent** : quand l'un d'eux repère quelqu'un, son cri fait venir tous ceux qui sont à moins de 14 m.

Un zombie seul reste gérable ; se faire voir par un seul membre d'un groupe, c'est avoir le groupe sur le dos.

### La mort pèse

- Tes objets tombent là où tu meurs, comme avant.
- **Ton corps se relève en zombie**, au bout de 45 secondes (une douzaine si c'est la maladie des morsures qui t'a tué). C'est un vif, à l'endroit même où tes affaires sont tombées : les récupérer n'est pas gratuit.
- **Tu reviens en nouveau survivant** : par la route, à l'ouest du village, les mains vides, et plus au milieu du quartier.

### Vérifications

Les neuf scénarios passent. Ils vérifient en plus : un coup qui porte use la batte, elle casse au dernier ; un zombie qui repère le joueur ameute son voisin ; le corps d'un joueur mort se relève en zombie là où il est tombé ; la réapparition se fait par la route.

### Ce qui n'est pas fait

- **Le zombie qui se relève ne ressemble pas au joueur** : il n'a ni sa tenue ni son visage.
- **Le corps du joueur reste visible** tant qu'il n'a pas appuyé sur Entrée, même après que « son » zombie s'est relevé.
- **Les meutes ne se voient pas arriver de loin** autrement que par le nombre : pas de comportement de horde plus élaboré.
- **Pas de réparation** des armes.
- **Toujours pas de zombie qui rampe**, ni de jambe cassée.

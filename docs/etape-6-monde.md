# Walker Z — étape 6 : le grand monde

*L'étape se fait en quatre tranches : les dalles et le générateur ; les zombies sur la grande carte ; la sauvegarde et le réseau par proximité ; la carte de 8 km et la mesure à 60 images par seconde. Les quatre sont faites.*

## Tranche 1 : les dalles et le générateur (faite)

![Le hameau de l'ouest, vu de la route](etape6/hameau.jpg)

### La carte d'essai

- **La vallée fait maintenant 2 km de long** (elle en faisait 400 m), toujours 400 m de large entre ses pentes boisées.
- **Le village est au milieu**, inchangé : mêmes maisons, mêmes portes, même butin.
- **La route le traverse d'un bout à l'autre** et fait quelques virages. Avant, elle s'arrêtait net à la sortie du village.
- **Deux hameaux**, à 600 ou 700 m de part et d'autre : une trentaine de maisons en tout, une épicerie à l'ouest, un café à l'est. On y entre, on fouille les meubles, on cloue les fenêtres comme au village.
- **Quatre épaves de plus** sur la route.
- À pied, du village à un hameau : deux à trois minutes en courant.

### Le générateur

Les hameaux ne sont pas dessinés à la main. Le plan dit seulement : « un hameau le long de ce bout de route, avec tel commerce ». Le programme pose les maisons des deux côtés, façade vers la route, plus ou moins en retrait, avec des jardins entre elles et un arbre au fond d'un jardin sur deux. C'est ce qui permettra de faire des villes entières sans les dessiner maison par maison.

Le tirage est fixe : tous les joueurs voient les mêmes maisons aux mêmes endroits, à chaque partie.

### Les dalles

Le monde est découpé en carrés de 100 m. Rien n'est gardé en mémoire d'un bout à l'autre de la carte :

| Quoi | Fabriqué à moins de | Jeté au-delà de |
|---|---|---|
| Maisons, portes, fenêtres (ce qu'on voit) | 420 m | 500 m |
| Murs et meubles (ce qu'on ne traverse pas) | 130 m | 190 m |
| Sol détaillé (bords de route, terre battue) | 160 m | 230 m |
| Herbe haute | 170 m | 230 m |
| Herbe fine et feuilles mortes | 72 m | 104 m |

- **Il n'y a aucun écran de chargement.** Les maillages et les semis d'herbe se fabriquent dans des fils à part, pendant qu'on marche. La mise en scène de ce qui est prêt est limitée à deux millièmes de seconde par image.
- **De loin, le sol est grossier** (la route reste visible) ; il devient fin à l'approche.
- **L'herbe fine pousse maintenant partout**, pas seulement au village.
- **L'hôte monte les murs autour de chaque joueur**, pas seulement autour de lui : c'est lui qui juge les coups, les fouilles, les regards. Il garde aussi le village en permanence, parce que les zombies y vivent.
- **Les anciennes sauvegardes restent valables** : les hameaux et leur butin y sont ajoutés au chargement.

### Ce qui ne change pas encore

- **La vallée entre les lieux est nue** : de l'herbe, la route, des épaves. Les haies, les champs et les bois viendront avec la vraie carte.

### Vérifications

Onze scénarios automatiques passent, dont deux nouveaux (seul, puis en invité chez un hôte) :

- loin des joueurs, un hameau n'est pas monté ; à l'approche il se monte, et on ne tombe pas à travers le sol ;
- ses murs arrêtent le regard, chez le joueur **et** chez l'hôte : un invité ne peut pas fouiller un placard à travers un mur ;
- de l'intérieur, le placard se fouille et le butin apparaît ;
- on tient debout aux deux bouts de la route, à 1 km du village ;
- reparti, le hameau se démonte ; le village, lui, est toujours là.

Mesuré ici, caméra lancée en course sur la route, du village jusqu'au hameau de l'ouest : le chargement des dalles retient l'image **3,3 millièmes de seconde au pire** (une image à 60 par seconde en dure 16,7).

![La route vers le hameau, sous la pluie](etape6/route.jpg)

**Ce que je n'ai pas pu vérifier** : cette mesure est faite sans carte graphique. Elle dit ce que coûte le programme, pas ce que coûte l'envoi des maillages à ta carte. C'est à toi de me dire si ça accroche en marchant.

### Comment essayer

1. Lance une partie (une ancienne sauvegarde marche aussi).
2. Dans les paramètres, coche **« Afficher le nombre d'images par seconde »**. Le compteur donne maintenant aussi **l'image la plus lente des cinq dernières secondes** : c'est elle qui trahit un à-coup.
3. Sors du village par l'ouest (le côté d'où l'on arrive) et suis la route. Le premier hameau est à 600 m.
4. Dis-moi : le nombre d'images par seconde au village, sur la route, dans le hameau ; et si « la plus lente » dépasse 30 ms quand tu cours.


## Tranche 2 : les zombies sur la grande carte (faite)

### Ils sont partout

- **Neuf zombies dans la rue de chaque hameau**, dont un ou deux vifs, et **neuf isolés le long de la route**. Avec les treize du village, la carte en compte quarante au départ.
- **Une ancienne sauvegarde les reçoit aussi**, au premier chargement.

### Ils trouvent leur chemin partout

- Avant, les zombies ne savaient se déplacer que dans le village : la carte de leurs trajets était calculée une fois, au lancement.
- Maintenant elle est calculée **dalle par dalle, autour des joueurs, pendant la partie**, dans un fil à part. Les dalles se raccordent bord à bord : un zombie te suit d'un bout de la rue à l'autre, entre dans les maisons du hameau, cogne aux portes, comme au village.
- Les dalles les plus proches passent en premier. En marchant, tout est prêt bien avant d'arriver.

### Loin de tout le monde, ils n'ont plus de corps

Simuler quarante zombies est facile. En simuler des milliers, sur 8 km, ne l'est pas. La règle est donc posée dès maintenant :

- **À moins de 150 m d'un joueur**, un zombie a un corps : il voit, entend, marche, se cogne aux murs, comme avant.
- **Au-delà de 185 m de tous les joueurs**, il n'est plus qu'une fiche chez l'hôte : où il est, ce qu'il lui reste de crâne, où il va. Il ne coûte presque rien, et il n'est plus envoyé aux autres joueurs.
- **Sans corps, il vit quand même** : il change de place de temps en temps, et **il marche vers les grands bruits**. Un coup de fusil s'entend à 250 m : ceux du hameau voisin se mettent en route, au pas, en contournant les maisons. Ils arrivent quelques minutes plus tard.
- **Quand il reprend corps**, il poursuit ce qu'il faisait : s'il marchait vers un bruit, il continue d'y aller.
- Les cadavres suivent la même règle : on les retrouve où on les a laissés.

### Les vagues suivent les survivants

- Au village, rien ne change : la vague du jour arrive par les mêmes entrées.
- **Ailleurs, elle arrive par la route**, des deux côtés, à 200 ou 250 m, et marche vers l'endroit où se trouvait un des survivants.
- La limite (28 zombies debout) se compte maintenant **dans un rayon de 300 m**, et non plus sur toute la carte.

### Vérifications

Les onze scénarios passent. Le scénario du grand monde vérifie en plus, seul et en invité :

- loin de tous, les zombies du hameau n'ont pas de corps, ni chez l'hôte ni chez l'invité, et l'hôte garde leurs fiches ;
- sans corps, un zombie marche vers un grand bruit (3,9 m en 3 secondes) ;
- à l'approche, il reprend corps ; quand on repart, il le reperd ;
- un trajet de 130 m dans la rue du hameau traverse deux limites de dalles et arrive au but ;
- dans le hameau, un zombie attiré par un bruit trouve son chemin jusqu'au joueur.

**Ce que je n'ai pas vérifié en jouant** : une vraie poursuite dans un hameau avec portes et fenêtres, et l'arrivée d'une vague hors du village. Les règles sont les mêmes qu'au village, mais c'est à l'usage qu'on verra si le dosage est bon (neuf zombies par hameau, c'est peut-être trop pour un joueur seul).


## Tranche 3 : la sauvegarde et le réseau par proximité (faite)

Rien de visible en jeu ici : c'est ce qui permettra à la carte de grandir sans que la connexion, la sauvegarde ou la création d'un monde ne s'alourdissent avec elle.

### Chacun ne reçoit que ce qui l'entoure

- Avant, à la connexion, l'hôte envoyait **toute la carte** à l'invité : chaque objet posé, l'état de chaque porte et de chaque fenêtre, chaque zombie. Ensuite, tout ce qui se passait était envoyé à tout le monde, où qu'il soit.
- Maintenant, chaque joueur est **abonné aux dalles à moins de 250 m de lui**. En y entrant, il reçoit ce qu'elles contiennent (objets, portes, fenêtres, meubles déjà fouillés). Tant qu'il y reste, il reçoit ce qui s'y passe. Au-delà de 320 m, il les oublie ; il les réapprendra en revenant.
- **Les bruits, les portes qui s'ouvrent, les objets ramassés** ne partent plus que vers les joueurs abonnés à l'endroit.
- **Les zombies** : un joueur ne connaît que ceux qui sont à moins de 230 m de lui. Leurs déplacements (l'envoi le plus fréquent du jeu) ne partent plus que vers ceux qui les connaissent.
- Ce qui reste envoyé à tous : la liste des joueurs, leurs positions, et les messages (« Bruno a pris : bandage »).

### Le monde n'est créé qu'à l'approche

- Avant, créer un monde préparait d'un coup toutes les portes et tirait le butin de tous les meubles de la carte.
- Maintenant, **une dalle n'est créée qu'à la première approche d'un joueur** : l'état de ses portes et de ses fenêtres, le butin rangé dans ses meubles. Un hameau où personne n'est allé n'existe pas encore, ni chez l'hôte ni dans la sauvegarde.
- Créer un monde ne prend donc pas plus de temps sur une carte de 8 km que sur le village.

### Un fichier par dalle

- Avant, la sauvegarde était **un seul fichier**, réécrit en entier à chaque porte ouverte, à chaque meuble fouillé.
- Maintenant : un petit fichier principal (les joueurs, l'heure, les zombies), et **un fichier par dalle visitée**, dans un dossier à côté (`monde.sav.dalles`). Seules les dalles où quelque chose a changé sont réécrites. Fouiller un placard réécrit un fichier, pas la carte.
- **Les anciennes sauvegardes se chargent** et sont converties à la première sauvegarde.

### Vérifications

Les onze scénarios passent, dont ceux à deux joueurs (combat, sauvegarde relue par un invité, mort). Le scénario du grand monde vérifie en plus :

- loin du hameau, l'invité n'en a rien reçu, et l'hôte lui-même n'y a encore rien créé ;
- sur place, l'invité reçoit l'état des portes, peut fouiller, voit les zombies ;
- reparti, l'invité oublie le hameau ; l'hôte, lui, s'en souvient ;
- fouiller un placard ne réécrit qu'un fichier de dalle.

Vérifié aussi : une sauvegarde d'avant l'étape 6 et une de la tranche 2 se chargent et sont converties ; deux robots invités voient les zombies, les portes et les objets autour d'eux.

**Ce que je n'ai pas mesuré** : le débit réseau réel avant et après. Sur la carte actuelle (57 bâtiments, 40 zombies), le gain est modeste ; il est fait pour la carte de 8 km. Et je n'ai testé qu'en réseau local, sur une seule machine.

**Une limite connue** : chez l'hôte, les objets posés sur toute la carte gardent un petit corps invisible (pour pouvoir les viser), même loin de lui. Tant que les objets n'apparaissent qu'où les joueurs sont passés, ce n'est pas un souci ; à surveiller sur la grande carte.


## Tranche 4 : la carte de 8 km (faite)

La vallée fait maintenant **8 km de long** (4 km de chaque côté du village de départ), toujours
400 m de large. La route la traverse de bout en bout.

Ce qu'on y trouve, en plus du village et des deux hameaux d'avant :

- **huit hameaux et bourgs de plus**, quatre de chaque côté : deux hameaux de 180 m, un bourg de
  280 m, un dernier hameau près du bout de la carte. Chacun a un commerce (boulangerie, café,
  pharmacie ou épicerie). La carte porte 244 bâtiments au lieu de 57 ;
- des **épaves** sur la route entre eux ;
- **138 zombies** au départ au lieu de 40 : dans la rue de chaque hameau (un tous les vingt mètres),
  et des isolés le long de la route.

![Un bourg, à 2 km à l'est du village](etape6/bourg.jpg)

**Rien de tout cela ne pèse sur le jeu tant qu'on n'y est pas** : c'est le travail des trois
tranches précédentes. Les maisons ne sont montées qu'à 130 m d'un joueur, les zombies lointains
dorment, les portes et le butin d'un hameau ne sont créés qu'à la première approche.

### Les anciennes parties

Une partie commencée sur la carte de 2 km se charge telle quelle : le village, les deux hameaux
et tout ce que les joueurs y ont fait ne bougent pas. La campagne ajoutée reçoit ses zombies au
premier chargement.

### Mesures

- Sur ton PC, avant cette tranche : 17 ms au pire pour l'image la plus lente (60 images par
  seconde tenues).
- Ici (sans carte graphique, donc seulement le coût du jeu lui-même, pas l'affichage) : caméra
  lancée à 40 m/s sur la nouvelle route et à travers un nouveau hameau, le pire travail du décor
  dans une image reste à **2,9 ms**, comme sur la carte de 2 km.
- Le démarrage ne s'allonge pas : la recherche « à quelle distance est la route ? », appelée des
  centaines de milliers de fois, ne regarde plus que les tronçons voisins au lieu de toute la carte.

### Un défaut corrigé au passage

Si on quittait une nouvelle partie dans ses toutes premières secondes, les portes et fenêtres des
maisons de départ manquaient au rechargement. Les parties enregistrées sont maintenant toujours
complètes, et une partie abîmée de cette façon se répare seule au chargement.

### Comment essayer

Lance le jeu comme d'habitude et suis la route vers l'est ou l'ouest : le premier nouveau hameau
est à 1,4 km du village, le bourg à 2 km, le bout de la carte à 4 km. À pied c'est long : compte
un quart d'heure pour atteindre le bourg.

### Ce que je n'ai pas vérifié

- Les images par seconde réelles sur la grande carte : à mesurer chez toi, comme la dernière fois
  (village, route, nouveau bourg).
- Une traversée complète à pied par un vrai joueur, et le jeu à deux PC sur la grande carte.

### Ce qui manque encore pour l'objectif final

La carte a la bonne taille, mais pas encore ses **quatre grandes villes** : les bourgs sont des
rues bordées de maisons, pas des villes avec plusieurs rues, des immeubles et des quartiers. Et
la vallée reste une bande étroite avec une seule route. Ce sont les deux prochains chantiers du
monde : un générateur de ville (premier jet fait : voir `docs/villes.md`), puis un vrai réseau de routes.

## Tranche 5 : la carte de 1 km de large et le réseau routier (faite)

La vallée passe de 400 m à 1 km de large (800 dalles). Deux routes secondaires et dix-huit
traverses doublent la route principale ; les quatre villes deviennent de vrais quadrillages.
Le détail est dans [villes.md](villes.md).

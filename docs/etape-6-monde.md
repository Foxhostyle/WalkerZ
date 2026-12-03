# Walker Z — étape 6 : le grand monde

*L'étape se fait en quatre tranches : les dalles et le générateur ; les zombies sur la grande carte ; la sauvegarde et le réseau par proximité ; la carte de 8 km et la mesure à 60 images par seconde. La première est faite.*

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

- **Les zombies restent au village.** Ils ne savent pas encore trouver leur chemin dans les hameaux, et les vagues arrivent toujours par les mêmes entrées. C'est la tranche 2.
- **L'hôte envoie toujours tout à tout le monde.** C'est la tranche 3.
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

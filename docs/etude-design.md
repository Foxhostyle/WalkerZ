# Walker Z — Étude de design

*Rédigée le 1er décembre 2026. Aucune ligne de code du jeu n'a été modifiée pour cette étude.*

> **Mise à jour du 13 décembre 2026.** Une grande partie de cette étude est maintenant dans le jeu : voir [`simulation.md`](simulation.md). Du plan d'action, sont faits les chantiers 1 (son, fabriqué par le code), 3 (écran sans jauge), 4 (endurance, accroupissement), 8 à 12 (combat qui coûte, infection par symptômes, corps qui se relève, faim-soif-blessures, jour-nuit, météo, piles) et une première version du 15 (habitants). Les décisions 1, 2, 5 et 7 ont été prises dans le sens recommandé, à ta demande d'avancer sans attendre : la vallée, la maladie par l'eau, le corps qui se relève, l'écran épuré. Restent ouvertes : 3, 4, 6, 8, et les armes à feu.

## En bref

- **La direction proposée tient en une phrase :** un réalisme sobre, fait de lieux ordinaires, de lumière grise et de silence, où le bruit que l'on fait est le principal danger et où chaque objet pris manque à quelqu'un.
- **Le plus gros manque du prototype n'est pas visuel : c'est le son.** Le jeu est aujourd'hui entièrement muet, alors que les zombies réagissent déjà au bruit. Ajouter le son est le chantier qui rapporte le plus pour le moins d'effort.
- **Le rendu « à la Road to Vostok » est atteignable en partie.** La lumière, le brouillard, les matières et l'interface peuvent s'en approcher avec du code et des ressources gratuites. Les personnages et les animations resteront nettement en dessous : c'est la limite à accepter.
- **Huit décisions te reviennent**, listées à la fin avec ma recommandation pour chacune. La première à trancher est le cadre du jeu (trois propositions en partie 8).

## Ce que valent mes sources

Je préfère te dire ce qui est vérifié et ce qui ne l'est pas.

- **Vérifié sur le site officiel de Road to Vostok et dans une interview du développeur :** son approche générale, sa façon de travailler, ses mécaniques principales, ses influences. Ces points sont cités avec leur source.
- **Non trouvé :** aucune explication du développeur sur sa technique de rendu (lumière, matières, brouillard), sur son interface ou sur son travail du son. Deux pages qui en parlaient n'ont pas pu être lues. Sur ces sujets, ce que j'écris est **mon analyse du jeu**, pas une information confirmée.
- **The Walking Dead et The Last of Us :** j'en parle de mémoire, comme œuvres connues, sans recherche particulière.

---

## Le prototype aujourd'hui

Voici ce qui existe réellement dans le projet, pour que l'étude parte de là.

| Domaine | État actuel |
|---|---|
| Décor | Un terrain plat de 120 m, une route, deux voitures et des maisons, tous faits de blocs de couleur unie. Chaque maison : quatre murs beiges, une porte ouverte, une table, une étagère, une lampe. Pas de fenêtres, pas de pièces. |
| Lumière | Ciel bleu généré, soleil fixe, léger brouillard. Pas de cycle jour-nuit ni de météo. |
| Son | **Aucun.** Le jeu ne contient pas un seul son. |
| Déplacement | Marche à 3,5 m/s, course à 6 m/s sans limite d'endurance, saut. Pas d'accroupissement, pas de balancement de la vue. |
| Combat | Poings ou batte. Le coup part après un court délai ; un coup s'entend à 10 m. |
| Zombies | Corps en blocs. Ils errent lentement, voient à 20 m sur 150°, entendent la course à 12 m et la marche à 3,5 m, cherchent encore 6 secondes après avoir perdu leur cible. En chasse ils vont à 4,2 m/s : plus vite qu'un joueur qui marche, moins qu'un joueur qui court. |
| Inventaire | Grille de 7 × 5 cases, objets de tailles différentes que l'on peut pivoter, un emplacement « en main ». |
| Objets | Conserve, eau, bandage, piles, antibiotiques, allumettes, batte. Seuls le bandage et la batte ont un effet. |
| Interface | Viseur « + » permanent, barre de vie rouge avec un chiffre, liste des survivants, rappel des touches, voile rouge quand on est touché, écran « TU ES MORT ». |
| Mort | Les objets tombent au sol ; on réapparaît en appuyant sur Entrée, sans autre conséquence. |

Deux choses sont déjà dans le bon sens et méritent d'être gardées telles quelles : **l'inventaire en grille** et **les zombies qui perçoivent par la vue et par le bruit**. Presque tout le reste de cette étude s'appuie dessus.

---

## 1. Les piliers de design

Ce sont les cinq principes qui définissent Walker Z. Quand deux idées s'opposent, on garde celle qui sert le mieux ces piliers.

1. **Ce qui est pris est perdu.** Les ressources ne reviennent jamais. Chaque conserve mangée est une décision, et le monde s'appauvrit à mesure qu'on y vit.
2. **Le bruit se paie.** Courir, frapper, casser une vitre, tousser, parler : tout bruit attire. Le son est le système central du jeu, autant pour le joueur que pour les zombies.
3. **L'ordinaire avant l'horreur.** Des lieux que l'on reconnaît : un pavillon, une pharmacie, une école. La peur vient de voir le quotidien se défaire, pas de monstres spectaculaires.
4. **Les vivants comptent plus que les morts.** Les zombies sont un danger constant et prévisible. Les amis, puis les survivants rencontrés, sont ce qui rend chaque partie différente.
5. **Petit mais vrai.** Mieux vaut un quartier où chaque porte, chaque tiroir et chaque son comptent qu'une grande carte vide. On n'ajoute rien qui ne puisse être fait proprement avec nos moyens.

Exemple d'arbitrage : « faut-il des hordes de cent zombies ? » Non. Cela contredit le pilier 5 (trop lourd à faire tourner à six joueurs) et le pilier 2 (une horde rend le bruit sans importance). Dix zombies qui convergent parce que quelqu'un a couru sont plus effrayants.

---

## 2. Direction visuelle

### Ce que font les références

- Le développeur de Road to Vostok dit s'appuyer sur « le réalisme et de vrais lieux abandonnés », sans monstres ni surnaturel, avec des cartes inspirées d'endroits réels. Le jeu propose un cycle jour-nuit, une météo changeante, l'été et l'hiver. *(Source : interview Gamepressure, site officiel.)*
- **Mon analyse :** ce qui rend ce jeu crédible n'est pas la finesse des objets, souvent simples, mais la justesse de la lumière. Ciel couvert, couleurs peu saturées, ombres douces, brouillard qui efface le lointain. L'œil pardonne une forme simple si la lumière est juste.
- The Last of Us montre la nature qui reprend les lieux : herbes dans les fissures, lierre, eau stagnante. The Walking Dead filme des lieux banals (une ferme, une route, une prison) sans les embellir.

### Ce que je recommande

**Viser un « réalisme sobre à géométrie simple » :** des formes simples, mais une lumière et des matières réalistes. C'est le seul réalisme que le code peut produire seul.

- **Palette.** Peu de couleurs, toutes ternes : gris, beige sale, vert-de-gris, brun. Une seule couleur vive est autorisée, le rouge, réservée au sang et au danger. Tout ce qui est rouge doit vouloir dire quelque chose.
- **Lumière.** Ciel couvert par défaut plutôt que grand soleil bleu. Le ciel bleu actuel donne un air de jeu en construction ; un ciel gris donne tout de suite le ton et cache mieux la simplicité des formes.
- **Brouillard.** Plus dense qu'aujourd'hui, pour deux raisons : l'ambiance, et le fait qu'il masque le bord de la carte.
- **Heures et météo.** Un cycle jour-nuit lent, avec une nuit vraiment noire où la lampe torche et les piles (déjà dans le jeu) deviennent vitales. Trois météos suffisent : couvert, pluie, brume.
- **Niveau de détail.** Enrichir les maisons avant d'agrandir la carte : fenêtres, toit en pente, plusieurs pièces, portes qui s'ouvrent et se ferment, clôtures, haies.
- **Avant et après l'épidémie.** Les mêmes lieux, transformés par un seul réglage de « dégradation » allant de 0 à 1. À 0 : lampes allumées, pelouses tondues, voitures garées, lumière chaude. À 1 : plus d'électricité, herbes hautes, portes ouvertes, voitures en travers, déchets, lumière froide. Un seul curseur évite de construire le monde deux fois.

### Comment on le réalise

| Élément | Moyen | Remarque |
|---|---|---|
| Ciel couvert, couleurs ternes, contraste | Réglages de l'environnement de Godot, par le code | Rapide, effet immédiat |
| Brouillard qui réagit à la lumière | « Brouillard volumétrique » de Godot | Demande le mode de rendu « Forward+ », que le projet utilise déjà |
| Lumière qui rebondit sur les murs (intérieurs moins plats) | Technique « SDFGI » de Godot | C'est celle que la documentation de Godot conseille pour un décor construit par du code |
| Ombres douces dans les coins | Occlusion ambiante de Godot | Un réglage |
| Matières (crépi, bois, bitume, herbe, tôle) | Textures gratuites d'**ambientCG** et de **Poly Haven**, licence **CC0** | CC0 = usage libre, sans crédit obligatoire, y compris dans un dépôt public |
| Textures sur des blocs sans déformation | Projection « triplanaire », par le code | Indispensable puisque nos formes sont des blocs |
| Herbe, feuilles mortes, déchets | Milliers de petits éléments placés par le code | Peu coûteux pour l'ordinateur |
| Saleté, taches, sang | Autocollants projetés (« décalcomanies ») | Sert aussi au curseur de dégradation |
| Grain d'image léger, bords assombris | Petit programme d'effet visuel (shader) | Aide à unifier l'image |
| Arbres, quelques meubles et objets | Modèles CC0 de Poly Haven | Choix limité |

**Ce qui restera en dessous de la référence, honnêtement :** les voitures, les meubles détaillés et surtout les personnages. Les bibliothèques gratuites sûres (Quaternius, en CC0) proposent des modèles au style simplifié, pas réalistes. La partie 6 explique comment contourner ce problème.

---

## 3. Ambiance sonore

### Ce que font les références

- Je n'ai trouvé aucune déclaration du développeur de Road to Vostok sur le son. Un guide de joueurs recommande d'« écouter en permanence » parce que les pas et les tirs s'entendent de loin. **Mon analyse :** le jeu n'a presque pas de musique, et c'est ce vide qui rend chaque bruit inquiétant.
- The Last of Us fait du son une mécanique : on écoute pour savoir où sont les ennemis, et certains ennemis ne repèrent qu'au bruit. Sa musique est rare et très dépouillée.

### Ce que je recommande

Le prototype est muet alors que ses zombies entendent déjà. C'est l'incohérence la plus forte du jeu actuel : le joueur est puni pour un bruit qu'il ne peut pas entendre lui-même.

- **Règle d'or : ce que le zombie entend, le joueur l'entend.** Si courir s'entend à 12 m pour un zombie, le bruit de course doit être nettement plus fort que celui de la marche pour le joueur. Le son devient ainsi l'indicateur naturel du risque, sans jauge à l'écran.
- **Le silence comme base.** Pas de musique pendant le jeu. Seulement le vent, la pluie, des craquements, un chien au loin. Avant l'épidémie : circulation, voix, oiseaux. Après : ces sons disparaissent un à un. On *entend* le monde se vider.
- **Les bruits qui renseignent.** Pas différents selon le sol (gravier bruyant, herbe discrète, parquet qui grince). Portes, tiroirs, verre brisé. Respiration courte quand on est essoufflé, battements de cœur quand on est blessé.
- **Les zombies.** Pas de rugissements de monstre. Une respiration rauque, un râle, des pas traînants, que l'on situe à l'oreille à travers une cloison avant de voir quoi que ce soit.
- **La musique.** Réservée à de très rares moments : la mort d'un joueur, la découverte d'un lieu important. Quelques notes, jamais un thème entraînant.

### Comment on le réalise

- Godot sait placer un son dans l'espace (plus faible quand il est loin, à gauche ou à droite selon sa position). C'est du code simple.
- Étouffer un son quand un mur sépare la source du joueur : le jeu sait déjà vérifier si un mur se trouve entre deux points, pour la vue des zombies. La même vérification servira au son.
- Résonance différente dedans et dehors : réglage de Godot.
- **Sources des sons :** Freesound, en ne prenant **que les sons sous licence CC0**. Le site mélange plusieurs licences, dont une qui interdit tout usage commercial ; il faut donc filtrer son par son. Je déconseille la grande collection gratuite de Sonniss : sa licence interdit de redistribuer les fichiers, ce qui est très probablement incompatible avec ton dépôt GitHub public.

---

## 4. Interface

### Ce que font les références

- Un guide décrit Road to Vostok comme très dépouillé à l'écran, avec des indications optionnelles. Le développeur dit vouloir un système médical poussé, sans « bandage qui soigne tout seul », mais qui ne soit pas « une corvée de surveillance de chiffres ». *(Source : interview Gamepressure.)*
- **Mon analyse :** l'essentiel de l'information passe par l'inventaire et par le corps du personnage, pas par des jauges permanentes.

### Ce que je recommande

**Principe : l'écran de jeu est vide ; l'information est dans le monde, dans le corps et dans l'inventaire.**

| Aujourd'hui | Proposition |
|---|---|
| Viseur « + » permanent | Un point discret, visible seulement quand on regarde un objet que l'on peut prendre |
| Barre de vie et chiffre permanents | Retirés de l'écran de jeu. L'état est lisible dans l'inventaire et ressenti en jeu : bords de l'image qui s'assombrissent, couleurs qui s'éteignent, souffle court, cœur qui bat |
| Rappel des touches permanent | Affiché les premières minutes, puis seulement sur demande |
| Liste des survivants permanente | Visible seulement en ouvrant l'inventaire |
| Nom au-dessus de chaque joueur, à toute distance | Visible seulement de près. De loin, on ne sait pas qui est cette silhouette |
| Grand écran rouge « TU ES MORT » | Fondu au noir, silence, une phrase sobre |

- **Faim et soif (étape 3).** Pas de jauges. Des signes : ventre qui gargouille (un bruit, donc un risque), vue qui se trouble, endurance réduite. Le détail se lit dans l'inventaire, en mots : « Tu as faim », « Tu es déshydraté ».
- **Infection (étape 2).** Surtout pas de jauge. Des symptômes qui s'installent : frissons, vue trouble, et une **toux** que l'on ne contrôle pas et qui attire les zombies. Un thermomètre, objet rare, donne une mesure précise. Les autres joueurs voient et entendent les symptômes : on ne cache pas longtemps une morsure.
- **Inventaire.** La grille actuelle est la bonne base. À ajouter plus tard : une silhouette du corps où l'on voit les blessures et où l'on pose les soins au bon endroit.
- **Aspect.** Une seule police de caractères sobre, sous licence libre. Texte blanc cassé sur fond sombre, rouge terne réservé au danger.
- **Une option « aides à l'écran »** permettra de réafficher les indications pour qui les préfère.

### Comment on le réalise

Tout se fait par le code, sans ressource extérieure, sauf la police. C'est surtout un travail de retrait, donc rapide. Les effets sur l'image (assombrissement, perte de couleur) passent par le même petit programme d'effet visuel que le grain d'image de la partie 2.

---

## 5. Sensation de jeu

### Ce que font les références

- Road to Vostok se présente comme un jeu aux mécaniques de tir réalistes, « exigeant mais qui n'impose pas une façon de jouer ». **Mon analyse :** les gestes y prennent du temps, on ne peut pas tout faire à la fois, et cette lenteur donne du poids à chaque décision.
- The Last of Us rend le corps à corps laborieux et dangereux : chaque affrontement coûte quelque chose, même gagné.

### Ce que je recommande

- **Ralentir.** On marche aujourd'hui à 3,5 m/s, ce qui est un petit trot ; un humain marche à environ 1,4 m/s. Proposition : marche à 2,2 m/s, trot à 3,6, sprint à 5,5. Le quartier paraîtra plus grand sans rien construire.
- **Une endurance.** Le sprint est illimité aujourd'hui, ce qui permet de semer n'importe quel zombie pour toujours. Avec une endurance, fuir devient un pari : on distance le zombie, mais pas indéfiniment, et courir fait du bruit.
- **S'accroupir.** C'est le geste qui manque le plus : il rend la discrétion possible, donc donne un sens au système de bruit.
- **Du poids dans la vue.** Léger balancement en marchant, petite inertie au départ et à l'arrêt, affaissement à la réception d'un saut. Saut plus bas qu'aujourd'hui.
- **Un combat qui engage.** Un coup de batte coûte de l'endurance et ne s'annule pas une fois lancé. Quand il touche : courte secousse de la vue et bruit sourd. Frapper essoufflé est plus lent. Se battre contre deux zombies à la fois doit être une mauvaise idée.
- **Les portes.** Les ouvrir lentement ou d'un coup, les refermer derrière soi, les tenir fermées à deux. C'est l'objet le plus riche du genre et il se fait entièrement en code.
- **Le rythme.** Viser de longues plages calmes (fouiller, écouter, décider) coupées de moments de panique brefs. Le calme n'est pas du temps mort : c'est là que la rareté se fait sentir.

### Comment on le réalise

Tout est du code, dans les fichiers qui gèrent déjà le joueur et le zombie. Les vitesses sont de simples nombres à ajuster ; il faudra rééquilibrer ensemble la vitesse du joueur, son endurance et la vitesse de chasse du zombie, puis tester à plusieurs.

---

## 6. Zombies et survivants

### Ce que font les références

- The Walking Dead : des morts lents, individuellement faibles, mortels en nombre ou par inattention. La vraie menace, ce sont les autres groupes de vivants.
- The Last of Us : on reconnaît chaque type d'ennemi à son bruit et à sa façon de bouger avant même de le voir clairement.
- Road to Vostok, lui, n'a volontairement aucun monstre. Ses adversaires sont des humains.

### Ce que je recommande

**Les zombies de Walker Z**

- **Lents par défaut, dangereux par le nombre et la proximité.** Aujourd'hui un zombie en chasse va plus vite qu'un joueur qui marche. Je propose de garder cela pour une minorité (les contaminés récents, encore vifs) et de ralentir la majorité.
- **Reconnaissables de loin à leur silhouette et à leur démarche**, pas à leur visage : dos voûté, tête penchée, un bras qui pend, pas irrégulier, longues immobilités. C'est exactement ce que le code sait faire, puisque le zombie actuel est déjà animé par le code.
- **Des gens d'ici.** Des vêtements ordinaires, des silhouettes variées (tailles, corpulences). À l'étape 4, on reconnaîtra parmi eux les voisins croisés avant l'épidémie.
- **Un vocabulaire propre.** Les survivants de Walker Z ont leur propre mot pour les désigner, lié au cadre choisi en partie 8, et la maladie a ses propres règles.

**Les survivants (étape 5)**

- **Reconnaissables à ce qu'ils font, pas à une étiquette.** Ils marchent droit, s'arrêtent pour observer, se cachent, portent une lampe la nuit, parlent.
- **Une menace d'une autre nature.** Le zombie est prévisible et sans relâche ; l'humain est imprévisible : il négocie, ment, se souvient, se venge, ou aide. Un zombie se gère par le silence ; un survivant se gère par la parole et la confiance.
- **Le doute comme mécanique.** Au crépuscule, dans la brume, une silhouette immobile : un vivant qui guette ou un mort qui attend ? Combinée aux noms masqués à distance (partie 4), cette ambiguïté vaut aussi entre joueurs.

### Comment on le réalise, et la limite

- **Silhouettes et démarches :** par le code, en enrichissant le corps en blocs actuel (plus de segments, proportions variées, posture). Dans la pénombre et le brouillard, une bonne silhouette animée suffit étonnamment longtemps.
- **Sons :** voir partie 3.
- **Vrais modèles de personnages :** deux pistes, aucune parfaite.
  - *Quaternius* (licence CC0, vérifiée) propose des zombies et des survivants animés, mais dans un style simplifié qui jure avec un décor réaliste.
  - *Mixamo* propose des personnages et animations réalistes gratuits. **Je n'ai pas pu vérifier ses conditions d'utilisation** (la page n'a pas pu être lue), en particulier le droit de placer ses fichiers dans un dépôt public. À vérifier avant de s'en servir.
- **Ma recommandation :** pousser d'abord les silhouettes faites en code, et ne décider d'importer des modèles qu'en comparant des captures d'écran des deux solutions.

---

## 7. Coopération à six

### Ce que font les références

- Road to Vostok est volontairement un jeu solo : son développeur a écarté le multijoueur pour garder un projet maîtrisable, et n'envisage la coopération qu'après une version solo complète. *(Source : site officiel.)* **C'est donc le domaine où Walker Z ne peut pas s'appuyer sur sa référence**, et où il doit trouver sa propre identité.
- The Walking Dead est avant tout l'histoire d'un groupe : qui mange, qui monte la garde, qui a caché sa morsure, qui part.

### Ce que je recommande

La règle « rien ne réapparaît » fait déjà la moitié du travail : six bouches sur un stock fini. Il reste à ne pas gâcher cette tension avec des facilités.

- **Aucune laisse artificielle.** Rien n'oblige à rester groupés. Ce sont les circonstances qui poussent dans un sens ou dans l'autre.
- **Ce qui pousse à rester ensemble :** on porte peu chacun ; tenir une porte, porter un blessé ou monter la garde demandent quelqu'un d'autre ; deux personnes viennent à bout d'un zombie sans dommage, une seule rarement.
- **Ce qui pousse à se séparer :** six personnes font six fois plus de bruit ; fouiller trois maisons en même temps va trois fois plus vite ; la nourriture d'une maison ne nourrit pas six personnes.
- **Le partage reste matériel.** Pas de répartition automatique du butin. Celui qui ramasse possède. Donner, c'est poser l'objet ou le tendre. La générosité et l'égoïsme sont visibles de tous.
- **Peu d'information gratuite.** Pas de carte montrant les amis, pas de noms visibles de loin. Se retrouver demande de se donner rendez-vous. Pour la voix, votre logiciel habituel (Discord, par exemple) suffit au début ; une voix « de proximité » dans le jeu, qui porte et attire les zombies, serait l'idéal plus tard.
- **L'infection d'un ami est le cœur dramatique du jeu.** Le soigner coûte des antibiotiques qui ne reviendront pas ; attendre est un risque pour tous. C'est le dilemme central du genre, et la rareté le rend réel.
- **La mort doit peser.** Aujourd'hui on réapparaît d'une touche, sans conséquence. Proposition : le corps reste, garde ses objets, et se relève en zombie après un moment ; le joueur revient comme un nouveau survivant, arrivant au bord de la carte, les mains vides.

### Comment on le réalise

Tout est du code et s'appuie sur ce qui existe : le poids de l'inventaire, le système de bruit, la mort qui fait déjà tomber les objets. Seule la voix de proximité est un chantier technique à part, à ne pas engager avant l'étape 5.

---

## 8. Univers et ton

**Le ton commun aux trois propositions :** époque actuelle, pas de science-fiction, pas d'explication officielle. On apprend ce qui s'est passé par des restes : une radio locale, des affiches municipales, des mots laissés sur les portes. Jamais de longue scène racontée.

**Une maladie originale, commune aux trois :** elle ne se transmet pas seulement par morsure. Elle commence par **l'eau du robinet**. Cela sert directement le jeu :

- à l'étape 4, la propagation suit le réseau d'eau, quartier après quartier, ce qui la rend progressive et lisible ;
- à l'étape 3, la soif devient un vrai problème : l'eau en bouteille est sûre et finie, l'eau courante est un pari ;
- à l'étape 6, c'est une piste pour le remède.

La morsure, elle, contamine à coup sûr, mais avec un délai très variable, de quelques heures à plusieurs jours, ralenti par les antibiotiques sans être arrêté. D'où le doute permanent sur un ami mordu.

### Proposition A — La vallée *(ma recommandation)*

Une vallée de moyenne montagne, fictive, fin d'automne. Un bourg, des hameaux, une scierie, un petit hôpital. Une seule route et un tunnel pour en sortir ; le tunnel est fermé dès les premiers jours.

- **Pour :** l'isolement explique naturellement les limites de la carte. La brume de vallée et la forêt cachent le lointain. L'hiver qui approche ajoute une pression (froid, nuits longues). L'hôpital de l'étape 6 a sa place toute trouvée.
- **Contre :** la forêt et le relief demandent du travail sur le terrain et les arbres.

### Proposition B — La presqu'île

Une commune littorale fictive, reliée au continent par un pont que l'armée a fait sauter. Port de pêche, lotissements de vacances vides hors saison, marais.

- **Pour :** des limites évidentes (la mer). Brume, vent, marées. Les maisons de vacances fermées font de bons lieux à fouiller. Les bateaux donnent un but lointain.
- **Contre :** l'eau et les bateaux sont difficiles à bien représenter.

### Proposition C — Le lotissement

La périphérie d'une ville moyenne fictive : pavillons, zone commerciale, rocade, lycée. La ville elle-même est bouclée et inaccessible.

- **Pour :** c'est le plus proche du prototype actuel et le plus facile à construire. L'effet « c'est mon quartier » est très fort, surtout pour la vie normale de l'étape 4.
- **Contre :** des limites de carte plus difficiles à justifier, un paysage plus monotone, et le cadre le plus souvent vu dans ce genre.

---

## Plan d'action

Classé du meilleur rapport effet/effort au moins bon. « Tout de suite » veut dire : faisable sur le prototype actuel, sans attendre une nouvelle étape.

| # | Chantier | Effet | Effort | Quand |
|---|---|---|---|---|
| 1 | **Son de base** : pas selon le sol, coups, respiration, sons des zombies, ambiance, sons étouffés par les murs | Très fort | Moyen | Tout de suite (complète l'étape 2) |
| 2 | **Lumière et atmosphère** : ciel couvert, brouillard, lumière rebondie, ombres douces, couleurs ternes | Très fort | Faible | Tout de suite |
| 3 | **Écran épuré** : retrait du viseur, de la barre de vie et des rappels permanents ; état ressenti par l'image et le son | Fort | Faible | Tout de suite |
| 4 | **Poids du déplacement** : vitesses réduites, endurance, accroupissement, balancement de la vue | Fort | Faible à moyen | Tout de suite |
| 5 | **Matières réalistes** : textures CC0 sur le sol, les murs, la route | Fort | Moyen | Tout de suite |
| 6 | **Maisons crédibles** : fenêtres, toits, plusieurs pièces, portes qui s'ouvrent et se ferment | Fort | Moyen à élevé | Tout de suite, peut s'étaler |
| 7 | **Silhouettes et démarches des zombies**, majorité de zombies lents | Fort | Moyen | Avec la fin de l'étape 2 |
| 8 | **Combat qui engage** : coût en endurance, coup qui ne s'annule pas, secousse à l'impact | Moyen | Faible | Avec la fin de l'étape 2 |
| 9 | **Infection par symptômes** (toux, frissons, vue trouble) | Fort | Moyen | Étape 2 |
| 10 | **Mort qui pèse** : le corps se relève, retour en nouveau survivant | Fort | Moyen | Étape 2 ou 3 |
| 11 | **Faim, soif, blessures sans jauges** ; eau du robinet risquée | Fort | Moyen | Étape 3 |
| 12 | **Jour-nuit et météo** ; lampe torche et piles | Fort | Moyen | Étape 3 |
| 13 | **Curseur de dégradation** du monde (avant / après) | Très fort | Élevé | Étape 4 |
| 14 | **Végétation** : herbe, feuilles, arbres | Moyen | Moyen | Étape 4 |
| 15 | **Survivants reconnaissables à leur comportement** | Très fort | Élevé | Étape 5 |
| 16 | **Voix de proximité** qui attire les zombies | Fort | Élevé | Étape 5, pas avant |

**Par où commencer :** les chantiers 1 à 4. Ils changent complètement l'impression laissée par le jeu, ne demandent presque aucune ressource extérieure et ne remettent rien en cause dans ce qui est déjà construit.

---

## Décisions qui te reviennent

| # | Décision | Ma recommandation |
|---|---|---|
| 1 | **Le cadre** : vallée, presqu'île ou lotissement | **La vallée** : elle justifie les limites de la carte et sert toutes les étapes à venir |
| 2 | **La maladie qui commence par l'eau** : on la garde ? | **Oui** : elle relie la soif, la propagation et le remède |
| 3 | **Personnages** : silhouettes faites en code, ou modèles importés | **En code d'abord**, puis comparaison sur captures d'écran avant d'importer quoi que ce soit |
| 4 | **Dépôt GitHub public ou privé** | **Le garder public et n'y mettre que des ressources CC0.** S'il te faut un jour des ressources dont la licence interdit la redistribution, il faudra le passer en privé |
| 5 | **La mort** : réapparition simple, ou corps qui se relève et retour en nouveau survivant | **La seconde** : sans conséquence, la rareté ne fait pas peur |
| 6 | **Vitesse des zombies** : majorité lente avec quelques rapides, ou tous rapides comme aujourd'hui | **Majorité lente** : plus cohérent avec le ton, et le danger vient du nombre et du bruit |
| 7 | **Écran épuré** : par défaut pour tous, ou au choix | **Par défaut**, avec une option pour réafficher les aides |
| 8 | **Se blesser entre joueurs** : possible ou non | **Non pour l'instant**, à rouvrir à l'étape 5 quand les survivants arrivent |

Une question reste ouverte et je n'ai pas de recommandation ferme : **les armes à feu**. Elles sont au cœur de Road to Vostok, mais elles demandent beaucoup de travail (modèles, animations, sons) et changent l'équilibre du jeu. Si elles existent un jour, elles devraient être très rares et très bruyantes.

---

## Sources

**Road to Vostok**
- [Site officiel](https://roadtovostok.com) et sa page [« Game »](https://roadtovostok.com/game) : moteur, développeur seul à plein temps depuis juin 2022, choix du solo, cycle jour-nuit, météo, saisons, mort définitive selon les zones.
- [Interview du développeur, Gamepressure, novembre 2022](https://www.gamepressure.com/newsroom/is-road-to-vostok-finnish-stalker-indeed-we-ask-the-developer/z24c74) : réalisme et lieux réels, absence de monstres, influences, système médical, abris, absence d'histoire principale.
- [Article de 80.lv, janvier 2024](https://80.lv/articles/this-upcoming-survival-shooter-game-switches-from-unity-to-godot) : passage à Godot en trois mois et 615 heures.
- [Présentation d'Antti Leinonen, université Aalto](https://gamesnow.aalto.fi/antti-leinonen-2024/) : parcours du développeur.
- Non lus (pages inaccessibles) : un fil de discussion Polycount sur les matières du jeu et un article de PC Gamer.

**Ressources gratuites et leurs licences**
- [Poly Haven](https://polyhaven.com/license) : CC0, vérifié.
- [ambientCG](https://docs.ambientcg.com/license/) : CC0, vérifié.
- [Quaternius](https://quaternius.com/) : CC0 sur les pages consultées, dont le [kit zombie](https://quaternius.com/packs/zombieapocalypsekit.html).
- [Freesound](https://freesound.org/help/faq/) : licences variables selon le son ; ne prendre que le CC0.
- [Sonniss, licence de la collection GDC](https://sonniss.com/gdc-bundle-license/) : redistribution des fichiers interdite.
- Mixamo et Kenney : licences **non vérifiées** lors de cette étude.

**Godot**
- [Brouillard volumétrique](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html)
- [Éclairage global](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/introduction_to_global_illumination.html)

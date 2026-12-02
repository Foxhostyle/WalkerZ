# Rapport de test — David — Walker Z, partie « jour 5 » (zombies évolués)

Partie jouée de 14 h 00 à 22 h 29 (heure du jeu), environ 150 ordres payants (plus les `regarder`/`sac`), en coop avec Emma.
Bilan : **8 morts, 1 zombie tué** (un rôdeur, au fusil, en pleine tête). Je n'ai pu vérifier en jeu qu'une petite partie des règles des zombies évolués : la partie est si létale, et les armes si loin, que les situations de test (un claqueur isolé + un couteau en main, un casqué + une batte, etc.) ne se sont jamais présentées. C'est en soi le résultat principal. Ce que je n'ai pas pu jouer, je l'ai lu dans le code et je le signale comme tel (« LU, non joué »).

Légende : **[OBS]** = observé en jeu ; **[CODE]** = lu dans le code après coup ; **[HYP]** = supposition.

---

## 1. BUGS

### 1.A Bugs du jeu

**J1 — On réapparaît déjà mordu.** [OBS + CODE]
- Ordre : `revenir` (15 h 57), juste après ma mort dans le pavillon 2, deux zombies encore en « FRAPPE » sur mon corps.
- Réponse : `Tu reviens, les mains vides.` / `État : … Morsure, torse : saigne beaucoup, sale.` / `message : Il t'a mordu : torse. Ça saigne beaucoup.` — alors que je suis en (-52, -1), à 60 m de tout zombie.
- Attendu : un survivant neuf, indemne.
- Cause probable : `server.gd:1054-1061` (`respawn`) remet les PV et le corps à neuf mais la position connue du serveur (`Net.states`) est encore celle du cadavre ; un zombie en plein armement termine son coup (`zombie.gd:289-296`, `_strike` ne vérifie que « cible vivante » et la distance) et blesse le nouveau personnage. Vu 1 fois sur 7 réapparitions.

**J2 — On fouille un meuble et on ramasse à travers un mur.** [OBS + CODE]
- Maison 6, porte intérieure 64 **fermée**, moi dans la pièce du fond en (98.3, 17.4) : `fouiller 121` (buffet de la pièce de devant, en (97.5, 16.3)) → `Fait.` + `Il n'y a rien.` et le meuble passe « déjà fouillé ».
- Maison 20 : `fouiller 401` depuis la pièce du fond → `Fait.` ; puis `prendre 29` (le fusil, sorti côté pièce de devant) → `Pris.` sans que ma position change (86.0, -56.3).
- Attendu : « Tu n'arrives pas jusque-là » (c'est ce que j'ai eu, correctement, pour `fouiller 382` maison 19 et `fouiller 322` mairie, quand le trajet passait par la porte fermée).
- Cause : le serveur ne teste que la distance, sans ligne de vue : `server.gd:821` (fouille, 3,5 m) et `server.gd:288` (ramassage, 4 m).

**J3 — La voix ne fait aucun bruit.** [OBS + CODE]
- `dire HE HO PAR ICI …` à 25 m d'une horde de 9 (dont le claqueur) : aucune ligne « zombie alerte », personne ne bouge. Emma a crié au tour 5 (« HEEEE LES ZOMBIES PAR ICI ») sans effet propre non plus.
- Attendu : dans un jeu où le claqueur « réagit très fort au son », parler/crier devrait porter (et parler bas devrait exister).
- Cause : `robot.gd:240-243` / `_dire` n'appelle jamais `_noise`. Par ailleurs les messages sont reçus à n'importe quelle distance (entendu Emma à 100 m+), comme une radio.

**J4 — Le claqueur meurt d'un coup de fusil en pleine tête.** [CODE, LU non joué]
- `zombie.gd:313-323` : pour une arme à feu à la tête, seul le casqué (casque en place) et le coriace sont traités à part ; le claqueur tombe dans le `else: hp = 0`. Contredit la règle voulue « tuable seulement au couteau par derrière ». (Au corps, le fusil ne lui fait rien : `zombie.gd:327-332`, conforme.)

**J5 — « En discrétion » n'est pas exigé pour poignarder un claqueur.** [CODE, LU non joué]
- `zombie.gd:339-343` : il suffit d'un coup à la tête, arme à pointe, et d'être dans son dos (produit scalaire < -0,3). Rien ne vérifie qu'il n'est pas alerté, ni qu'on est accroupi. Un claqueur qui poursuit Emma peut être poignardé par David qui arrive en courant derrière lui.

**J6 — Le couteau tue d'un coup, de face, tout zombie ordinaire qui n'est pas en train de frapper.** [CODE, LU non joué]
- `zombie.gd:363-365` : `plante = pointe and (mode != "attack" or à terre)` → PV = 0. Un rôdeur ou un vif qui vous poursuit meurt d'un seul coup de couteau de face, alors que la batte demande 3 coups à la tête (34 × 3). Le couteau (0,2 kg, délai 0,5 s) est donc de loin la meilleure arme contre tout sauf casqué/claqueur/coriace. Probablement pas voulu (le commentaire d'autotest parle d'un zombie « à terre »).

**J7 — Le corps d'un joueur mort se relève en « vif », annoncé à tout le monde.** [OBS + CODE]
- 6 fois : `message : Le corps de David se relève.` reçu à 50-130 m du corps, 18 à 22 min de jeu après la mort (`rise_delay := 45 s`, `server.gd:50`, `server.gd:83-88`).
- Problèmes : (a) annonce globale, omnisciente ; (b) le mort se relève en **vif** (`spawn_zombie("vif", …)`), le type le plus rapide : chaque mort de joueur renforce la horde avec son meilleur élément (ids 21, 23, 24, 25, 26, 27, 28 dans ma partie = nos 7 premiers cadavres ; les hordes sont passées de ~6 à 9-10) ; (c) il se relève même si le crâne est détruit, et même tué par simples entailles (pas de morsure) ; (d) le cadavre du joueur n'apparaît pas dans `regarder` (seuls ses objets) : impossible de « s'occuper du corps » avant qu'il se relève.

**J8 — Les zombies ignorent le cadavre.** [OBS] Dès la mort, tous repassent en « erre » / « immobile » en 1 tour et s'éloignent. Pas de dévoration, donc pas de diversion possible pour l'autre joueur.

**J9 — « Bloqué, quelque chose barre le passage » en sortant par une porte qu'on vient d'ouvrir.** [OBS]
- `ouvrir 202` puis `aller 90 -48 accroupi` depuis l'intérieur de la maison 20 → `Tu es bloqué, quelque chose barre le passage.` à (88.7, -58.0), juste dehors. [HYP] le battant ouvert vers l'extérieur ou le calcul de trajet. Contourné par `aller 91 -60`.

**J10 — Deux survivants au même endroit.** [OBS] `SURVIVANT Emma à 0 m en (79.0, -41.4)` alors que je suis en (79.0, -41.4) : pas de collision entre joueurs.

**J11 — Vitesse de marche de 3,5 m/s.** [OBS + CODE] `aller 30 34` → 42 m parcourus en un tour de 12 s. `player.gd:9` : `WALK_SPEED := 3.5` (12,6 km/h : c'est un footing), sprint 6,0, accroupi 1,0. Conséquence : un rôdeur (1,7 m/s) est « distancé en marchant » très largement, et le vif (4,2) n'est dangereux que parce que la marche est déjà une course.

### 1.B Bugs / limites de l'interface robot

**R1 — On se relève dès qu'un ordre « accroupi » se termine (grave).** [OBS + CODE]
- `aller 25 -11 accroupi` → `Tu es arrivé.` puis, dans la même réponse, 9 × `zombie alerte` à 12-25 m. Même chose de nuit : `aller 88 -13 accroupi` → 10 zombies alertés à 5-14 m ; `aller 155 -10 accroupi` → 6 alertés. Emma a rapporté la même chose (« 7 zombies alertés alors que j'étais accroupie à 10 m »).
- Cause : `_marcher` et `_terminer` appellent `_relacher()` (`robot.gd:201-203`) qui relâche « accroupir ». Arrivé au but, le personnage se **redresse** et reste debout jusqu'à la fin du tour de l'autre joueur : portée de vue des zombies 20 m (9 m la nuit) au lieu de 12 m (5,4 m). Il n'existe aucun ordre « rester accroupi » ni « s'accroupir sur place ». Toute approche furtive (donc tout le gameplay claqueur/poignardage) est impossible au robot.

**R2 — Le monde continue de tourner quand on a fini son ordre avant l'autre joueur.** [OBS + CODE]
- Un tour ne s'arrête que quand **tous** ont fini (`robot.gd:139-149`). `dire`, `ouvrir`, `prendre`, un `aller` court finissent en 0-3 s ; on reste alors planté, debout, sans pouvoir rien ordonner, jusqu'à 12 s.
- Exemples mortels : `dire ATTENTION 5 zombies…` (zombies à 13 m) puis `aller 48 -72 courir` → `Tu es mort.` à la position de départ exacte (39.6, -45.9) : je suis mort pendant la fin du tour du `dire`, l'ordre de course n'a jamais été exécuté. Idem `aller 0 8 courir` (mort en (-6.0, -2.4), sans avoir bougé) et `attendre 6` (j'ai attendu bien plus de 6 s).
- Effet visible : deux `regarder` consécutifs « gratuits et immédiats » donnent des positions de zombies différentes (ex. ZOMBIE 13 à 4,7 m puis 3,8 m).
- Proposition : `dire` gratuit comme `regarder` ; un ordre fini tôt enchaîne sur un comportement par défaut déclaré (rester accroupi / reculer / continuer à frapper), ou bien le tour s'arrête au premier fini.

**R3 — `frapper` quasi inopérant en mêlée.** [OBS]
- Batte : `frapper tete` contre une horde → 1 seul `coup porte` en un tour (ZOMBIE 24 « crâne entamé »), mort ensuite.
- Couteau : `frapper tete` avec 10 zombies à 4-8 m → **aucun** `coup porte`, mort.
- Fusil : `frapper tete 14` à 1,4 m → 1 tir, zombie tué, puis 2 × `arme vide` : le robot continue d'appuyer sur la détente vide au lieu de s'arrêter/reculer.
- [CODE] `robot.gd:355-384` : le robot avance jusqu'à `portée - 0,35 m` (1,15 m pour le couteau) alors que le zombie lance son coup à 1,5 m et touche jusqu'à 2,0 m (`zombie.gd:29-30`) : on est toujours frappé avant de frapper. Pas de recul pendant l'armement (0,45 s), pas de changement de cible, pas d'option « un seul coup puis reculer ». La réponse ne dit jamais « ton coup a touché / raté / glissé sur le casque » : il faut le déduire de `bruit : coup porte`.

**R4 — `regarder` ne distingue pas le « vif » ; il nomme le claqueur en toutes lettres.** [OBS + CODE]
- Affichés : `casqué`, `tête couverte d'excroissances (claqueur)`, `énorme` (coriace, `robot.gd:623`, jamais vu). Le vif n'a aucun trait (`robot.gd:617-626`) : impossible de savoir qu'un zombie court à 4,2 m/s avant qu'il ne le fasse.
- Les bruits donnent le type et la position au mètre près à 45 m, à travers les murs : `bruit : claqueur à 44 m, vers (-43, 5)`, `bruit : porte force à 34 m, vers (12, -6)`. Réaliste pour le cliquetis d'un claqueur ; pas pour la position exacte ni pour « zombie repos » (un râle au repos) à 45 m sous la pluie.
- Le casque se voit à 9 m de nuit, OK ; mais je n'ai jamais vu « casqué » de jour à 40 m faute d'en avoir croisé — non testé.

**R5 — `TE POURSUIT ou poursuit quelqu'un`** : ambigu en coop ; on ne sait pas si c'est soi ou l'autre. [OBS]

**R6 — Bruits fantômes après `revenir`.** [OBS] La première réponse après réapparition liste les bruits entendus par le cadavre avec leurs distances d'alors : en (-52, -1), `bruit : zombie repos à 3 m, vers (-4, -4)`, `bruit : claqueur à 4 m, vers (26, -15)`.

**R7 — `revenir` absent de `aide`.** [OBS] On ne l'apprend qu'une fois mort. De même `État : TU ES MORT ; souffle bon` et `sac` → `Tu tiens à peine debout.` pour un mort.

**R7 bis — Un mort ne peut pas parler.** [OBS] `dire …` étant mort → `Tu es mort. Ordre possible : revenir`. Logique en fiction, mais en coop on ne peut prévenir l'autre qu'après avoir réapparu (et le message arrive alors de l'autre bout de la carte).

**R8 — Réponses d'un autre ordre.** [OBS, non reproduit] `forcer 1` → `Ordre inconnu ou incomplet : « prendre ».` puis `regarder` → `Ordre inconnu ou incomplet : « 6 ».` (14 h 11-14 h 12). Relancé, `forcer 1` → `Fait.` Je n'ai pas trouvé la cause ; [HYP] un ordre écrit dans mon dossier par erreur depuis l'autre joueur, ou un fichier `cmd` relu.

**R9 — Les meubles ne sont listés qu'une fois dans le bâtiment, et les bâtiments à moins de ~30-45 m.** [OBS] Depuis le point de départ on ne voit que 6 pavillons ; rien n'indique qu'un bourg existe 100 m à l'est. Les pavillons n'ont aucun meuble à fouiller. Emma et moi avons cru la carte limitée aux pavillons pendant 30 ordres ; j'ai dû lire `layout.gd` pour apprendre l'existence du bourg, du fusil (maison 20) et des cartouches (mairie).

**R10 — Durée des tours.** [OBS] Annoncé 12 s ; l'horloge avance de 1 à 10 min de jeu par ordre selon l'ordre de l'autre joueur (un `attendre 30` d'Emma m'immobilise 30 s). `jouer.sh` rend la main après 300 s : avec un coéquipier lent, plusieurs de mes lots d'ordres ont dépassé 10 min réelles.

---

## 2. MÉCANIQUES PAS ASSEZ POUSSÉES (par importance)

**1. La létalité rend les règles des évolués inatteignables.** [OBS] 8 morts en ~150 ordres, 7 par une horde de 5 à 10. Chaque mort = retour à (-52, -1) mains vides, à 150 m du bourg. Causes cumulées [CODE] : agglutination (`HERD 35 m`, 2 chances sur 3 de rejoindre un voisin, `zombie.gd:272-282`) + cri de ralliement (`RALLY 14 m`, `zombie.gd:216-221`) qui transmet la **position exacte** du joueur à tout le groupe + 28 zombies au jour 5 + nos propres cadavres relevés en vifs. Je n'ai jamais vu un zombie seul après 15 h. 100 PV, 20 par coup, un coup toutes les 1,1 s par zombie : face à 4 zombies on meurt en moins de 2 s, sans possibilité de se dégager.
   - Propositions : ralliement = « bruit à tel endroit » et non cible partagée ; groupes de 2-4 au lieu de 9-10 ; traînards isolés garantis ; un mort ne se relève que s'il a été mordu, en rôdeur ; être saisi/bousculé plutôt que 5 coups secs ; un point de réapparition qui n'est pas à 8 m d'une porte d'arrivée des vagues (`ARRIVEES[0] = (-44, 0)`, spawn joueur (-52, -1)).

**2. Les armes sont trop rares et trop loin pour un scénario « jour 5 ».** [OBS + CODE] 6 pavillons fouillés à deux = 1 batte, 0 couteau. Couteau : 1 chance sur 7 par tirage dans un placard de cuisine (`layout.gd:411`) ; j'en ai trouvé 1 en 3 cuisines. Fusil : un seul, 1 cartouche dedans ; cartouches garanties : 2 (mairie ; j'en ai trouvé 2 × 2 dans les deux armoires). Un coriace demande 2 décharges à la tête (300 PV, 150 par tir), il peut y en avoir 2 : munitions garanties (3) < besoin (4), et il n'existe **aucune** autre façon de le tuer. Pas de hache, pied-de-biche en arme, tournevis, fourche, etc. (le marteau existe, 34 à la tête). En démarrant au jour 5, donner un couteau au départ ou en placer un dans chaque pavillon.

**3. Furtivité incomplète.** [CODE + OBS]
   - Accroupi = totalement inaudible (`vitesse > 1.0` requis, accroupi = 1,0 pile, `zombie.gd:194`), même à 1 m d'un claqueur ; immobile = indétectable par un claqueur sauf à 0,9 m. Trop binaire : pas de bruit selon la surface (gravier, verre cassé, parquet), pas de respiration essoufflée, pas d'odeur/sang (je saignais « beaucoup » sans que ça attire).
   - Le claqueur n'entend la marche qu'à 8,75 m (5,25 m sous la pluie) : pour un monstre « très réactif au son » c'est moins que la vue d'un rôdeur (20 m). En revanche il reçoit la position exacte par ralliement d'un rôdeur voyant : c'est comme ça qu'il m'a tué au tour 12 (16 m en ~4 s, 5,0 m/s, 35 de dégâts).
   - La pluie réduit l'ouïe des zombies (×0,6) mais pas la mienne ni la vue de personne.
   - La nuit : je vois à 9 m, eux aussi (20 × 0,45) : aucun avantage pour le joueur immobile dans le noir, et la lampe se voit à 32 m (Emma est morte en 1 tour lampe allumée, porte verrouillée défoncée en ~12 s).

**4. Identification des types.** Le vif n'a aucun signe ; le coriace est « énorme » (bien) ; le claqueur est donné par son nom. Pour une simulation : décrire ce qu'on voit (« maigre, agité, tourne la tête par à-coups » ; « casque kaki, treillis » ; « tête fendue en corolle, avance en claquant ») sans le mot du bestiaire, et ne donner le détail qu'à portée raisonnable (casque à 40 m oui, crâne « entamé » à 25 m non).

**5. Combat trop abstrait.** Pas de saisie, pas de poussée, pas de porte qu'on tient fermée, pas de coup au travers d'une fenêtre ou par-dessus une barricade [non testé, aucun ordre robot ne le permet]. Une porte « verrouillée » cède en ~12 s à un seul zombie (10 par coup/1,1 s), 3 coups pour un coriace : aucun abri ne tient contre une horde de 9 — nous avons perdu 3 abris ainsi (pavillon 5, pavillon 2, maison 19). Emma a verrouillé la porte 190 : je suis mort coincé contre elle (il faut `verrouiller` + `ouvrir` = 2 tours pour sortir ; la réponse a mis tout un tour à me dire « bloqué par la porte 190 »).

**6. Blessures sans conséquence visible avant la mort.** [OBS] Avec « Morsure, jambe droite : saigne beaucoup » + « Entaille, torse », l'état reste « souffle bon » et je meurs au 5e coup quel qu'il soit. Je n'ai pas vécu assez longtemps pour tester infection, hémorragie, bandage. Une morsure devrait être le vrai danger (infection → on se relève), les entailles non.

**7. Coups de feu.** [OBS] 1 tir à (83, -41) → `zombie alerte` à 37-41 m sur la place ; [CODE] `GUN_NOISE := 90 m`. Correct dans l'esprit. Mais [CODE] la gerbe ne touche qu'un zombie par tir (`server.gd:963-989`) et le fusil au corps « jette à terre » un rôdeur sans le blesser : pour un calibre 12 à 2 m c'est faible ; inversement une tête à 12 m est quasi garantie par le robot.

**8. Casqué.** [CODE, LU non joué] Batte : le casque encaisse 100, soit 3 coups (34) avant de sauter, usure d'arme ×3 (la batte a 45 de solidité, « usée » à 22-45 à la trouvaille : elle peut casser sur un seul casque). Couteau : seulement s'il est à terre. Fusil : fait sauter le casque + 50. Cohérent avec la règle. Manque : frapper la nuque/le visage de côté, retirer le casque d'un zombie à terre, récupérer le casque pour soi.

**9. Divers.** Pas de corps à corps à mains nues utile ? [OBS] `frapper tete 22` mains nues : aucun retour, mort dans le tour. Les objets sortis d'un meuble tombent par terre au lieu d'être listés. Les lits sont dans la pièce de devant avec le buffet. On voit des zombies à 25-29 m depuis l'intérieur d'une maison (par les fenêtres [HYP]) mais pas son coéquipier à 4 m dans la pièce voisine.

---

## 3. CE QUI MARCHE BIEN

- Le bruit attire vraiment : `casser 24` → 6 `zombie alerte` à 15-17 m dans le même tour, toute la rue converge ; portes « grince / ouvre / cogne / force » distinctes et lisibles ; le tir ameute à 40 m.
- La vue des zombies : à 20 m de dos/profil, non repéré debout en marchant (18 h 27) ; repéré dès qu'un seul me fait face.
- Les zombies défoncent les portes et entrent (`porte cogne` × 4-6 puis `porte force`, état « DÉFONCÉE » persistant).
- Le fusil : 1 décharge à la tête à bout portant = 1 rôdeur mort, `cadavre de zombie` listé, compteur de coups (`fusil (1 coup(s))`).
- Le claqueur est effrayant et reconnaissable à l'oreille de loin ; la horde qui dérive lentement dans le village crée de la tension.
- Trajets automatiques fiables (contournement des murs, « bloqué par la porte N, fermée »), sac lâché à la mort et récupérable par l'autre (`jeter fruits` → `Emma a pris : Fruits`), usure des armes affichée, nuit à 21 h avec portée annoncée.
- `fouiller` respecte la porte fermée quand le trajet l'exige (382, 322).

---

## 4. JOURNAL

| Heure | Événement |
|---|---|
| 14 h 00-14 h 34 | Pavillons 1, 0, 3 fouillés : conserves, bandages, piles, allumettes, attelle, eau. Aucune arme, aucun meuble. Emma : batte au pavillon 4. |
| 14 h 36-14 h 40 | **Mort 1** en (-20, 0) : repéré à 17 m par le rôdeur 20, claqueur 19 rallié, 16 m en ~4-6 s, 2 blessures affichées puis mort. |
| 15 h 01 | « Le corps de David se relève » (21 min après). |
| 15 h 04-15 h 06 | **Mort 2** en (-6, -2) : 5 zombies (0, 12, 19, 20, 21), mort pendant la fin d'un tour sans avoir pu courir. |
| 15 h 53-15 h 56 | Vitre 24 cassée → rue alertée ; **mort 3** dans le pavillon 2, porte 21 défoncée ; `frapper tete 22` mains nues sans effet. |
| 15 h 57 | Réapparition déjà mordu (bug J1). |
| 16 h 16-16 h 18 | **Mort 4** en (40, -46) : 5 zombies sur la ruelle, alertés à ~20 m (je marchais). |
| 16 h 25-17 h 22 | Contournement par le sud, maison 20 : fusil (1 coup) pris à travers la cloison. |
| 17 h 42-17 h 58 | Maison 19 avec Emma ; porte de derrière défoncée, Emma tuée ; coincé contre la porte 190 verrouillée ; **1 tir en tête à 1,4 m = rôdeur 14 tué** ; **mort 5**. |
| 18 h 20-18 h 36 | Batte récupérée au pavillon 5 ; horde de 9 alertée en bloc à 12-25 m à l'arrêt de mon déplacement accroupi ; **1 coup de batte** (crâne entamé du 24) ; **mort 6**. |
| 19 h 05-20 h 47 | Par le nord : maison 6 → **couteau** ; mairie → **2 × 2 cartouches**. |
| 21 h 19-21 h 20 | Nuit ; 10 zombies alertés à 5-14 m ; **0 coup de couteau** ; **mort 7** en (88, -13). |
| 22 h 22-22 h 29 | Reconnaissance de nuit à l'est : groupe de 6 (4, 8, 15, 16, 17, 18) dont **2 casqués (15, 16)** vus à ~1 m… en mourant. **Mort 8**. |

**Types rencontrés (23 zombies vus sur ~28)**
- Rôdeurs/vifs (non distinguables) : 20 vus. Vus me repérer à 17-20 m debout de jour, 9 m debout de nuit. 1 tué (fusil tête). 1 touché à la batte (1 coup → « crâne entamé », pas mort).
- Claqueur : 1 (n° 19). Entendu jusqu'à 45 m. M'a tué 1 fois (mort 1), présent dans 3 autres morts. Jamais pu l'approcher armé d'un couteau.
- Casqué : 2 (n° 15, 16), vus seulement à l'instant de ma mort 8. Aucun coup porté.
- Coriace (« énorme ») : **0 dans cette partie** (10 % par zombie de la vague du jour 5, 8 zombies tirés : `server.gd:642-660`). Règle non testable ici.

**Par arme (en jeu)**
- Mains nues : 1 tentative, aucun effet constaté.
- Batte : 1 tentative, 1 coup porté en un tour, zombie non tué.
- Couteau : 1 tentative, 0 coup porté.
- Fusil : 1 tir, 1 mort ; puis clics à vide.

**Règles du concepteur : état de la vérification**
| Règle | En jeu | Dans le code |
|---|---|---|
| Mort seulement par le cerveau | conforme sur le peu vu (1 tir tête = mort) | conforme (corps = déséquilibre, `zombie.gd:370-379`) |
| Vif = rapide | non identifiable dans `regarder` | 4,2 m/s ; les morts relevés sont des vifs |
| Casqué : faire sauter le casque ou contourner | non testé | conforme (`zombie.gd:350-361`) |
| Claqueur : aveugle, ouïe, couteau par derrière en discrétion | aveugle/ouïe plausibles ; mise à mort non testée | « par derrière » oui, « en discrétion » non exigé (J5) ; meurt aussi au fusil en tête (J4) ; batte/coup de face sans effet (conforme) |
| Coriace : arme à feu obligatoire | aucun coriace dans la partie | conforme (`zombie.gd:335-338`), 2 décharges à la tête ; munitions garanties insuffisantes pour 2 coriaces |

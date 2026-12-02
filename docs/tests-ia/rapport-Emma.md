# Rapport de test — Walker Z, partie « jour 5 » — Emma (infiltration / soutien)

Environ 90 ordres payants joués (plus les `regarder` / `sac` / `dire`), de 14 h 00 à 19 h 01 en jeu, avec David.
Bilan : Emma morte 3 fois, David 6 fois, aucune nuit tenue (la partie s'est arrêtée à 19 h, avant la nuit).
Le journal brut de mes ordres et réponses est dans
`/tmp/claude-0/-home-user-WalkerZ/a9a1a05f-b4ac-5ef2-862f-07dde4d88247/scratchpad/emma-log.txt`.

Convention : **[observé]** = vu en jeu ; **[code]** = confirmé en lisant le code après coup ; **[supposé]** = hypothèse.

---

## 1. BUGS

### A. Bugs du jeu

**A1. Le verrou d'une porte ne sert à rien contre les zombies.**
- Ordres : `fermer 51`, `verrouiller 51` (pavillon 5), puis plus tard `attendre 12`.
- Réponse : `bruit : porte cogne à 5 m` … `bruit : porte force à 5 m` puis `Emma est mort.` dans le même tour ; `ouverture 51 : porte DÉFONCÉE`.
- Attendu : qu'une porte verrouillée tienne nettement plus longtemps qu'une porte simplement poussée.
- [code] `server.gd:846-861` (`opening_hit`) ne regarde jamais `verrou` ; `zombie.gd:165-174` cogne toute porte fermée. Les zombies n'ouvrant de toute façon aucune porte, le verrou n'a d'effet que contre les joueurs… et il a coincé David (voir A6).
- [code] Une porte a 100 PV, chaque zombie enlève 10 toutes les 1,1 s (`zombie.gd:34-35`) : 11 s face à un seul, **2 à 3 s face à 5**. [observé] deux fois : porte verrouillée tombée en moins d'un tour.

**A2. On ne peut pas barricader une porte, et rien ne le dit.**
- Ordre : `barricader 192` (porte de derrière, maison 19, planche dans le sac).
- Réponse : `Fait.` — la porte n'affiche aucune planche ; à ma mort la planche (objet 35) est retombée de mon sac.
- Attendu : soit une planche clouée, soit un refus explicite.
- [code] `server.gd:698-731` : pour une porte, `barricader` tombe dans `_: return` sans message. (Le « Fait. » mensonger est côté robot, voir B2.)

**A3. Barricader ne demande ni marteau ni clous.**
- Ordres : `arracher 40` puis `barricader 42`, mains occupées par une batte, sans marteau. Réponse : `Fait.`, `fenêtre, vitre cassée, 1 planche(s)`.
- [code] `server.gd:744-757` : seule une planche est exigée. Le marteau trouvé en maison 20 n'a donc aucun usage de construction.

**A4. La lampe torche est un phare de 32 m en plein jour, quelle que soit la direction du faisceau, même accroupi, même à l'intérieur.**
- Ordres : `lampe on` (15 h 40, de jour, dans le pavillon 5, porte verrouillée, zombies à 8-15 m dehors), puis `attendre 12`.
- Réponse : 5 × `zombie alerte` (8 à 15 m), porte forcée, morte dans le tour.
- [code] `zombie.gd:208-209` : `if torch: sight = TORCH_SIGHT` (32 m) remplace la portée normale (20 m), annule le malus accroupi (×0,6) et le malus de nuit, de jour comme de nuit.
- [supposé] C'est bien la lampe qui m'a trahie : j'étais debout depuis 3 tours à la même place sans être vue, l'alerte est tombée juste après l'allumage. Je ne peux pas l'isoler formellement (j'étais debout, donc visible à 20 m par une fenêtre).
- Attendu : de jour, une lampe ne devrait rien changer ; de nuit, elle devrait dépendre de l'orientation du faisceau et des murs.

**A5. Chaque mort de joueur ajoute un zombie « vif » au village, sans plafond.**
- [observé] `Le corps de David se relève.` / `Le corps de Emma se relève.` 8 fois dans la partie, environ 15 minutes de jeu après chaque mort. La horde des pavillons est passée de 2 zombies visibles à 9.
- [code] `server.gd:83-88` : `spawn_zombie("vif", …)` après `rise_delay` = 45 s, toujours de genre « vif » (4,2 m/s), et `spawn_zombie` (`server.gd:621`) ne vérifie pas `MAX_ZOMBIES` (28), contrairement aux vagues (`server.gd:647`).
- Conséquence : spirale de la mort. Plus on meurt, plus le point de réapparition (toujours le même) et le chemin vers son sac sont gardés. C'est cohérent comme idée, mais sans limite et sans lien avec la cause de la mort.

**A6. Un coéquipier se fait piéger par la porte que l'autre a verrouillée.**
- J'ai fait `verrouiller 190` ; quand la horde est entrée par derrière, David est mort contre la 190 (son message : « coincé contre la porte 190 que tu avais verrouillée »).
- [code] `server.gd:716-720` : déverrouiller est une action à part, et `basculer` sur une porte verrouillée depuis l'intérieur… passe (`server.gd:710` ne bloque que de l'extérieur). [supposé] David a donc perdu son tour autrement (ordre `ouvrir` trop lent, 1,5 s + zombies au contact) ; je n'ai pas pu vérifier de son côté. À recouper avec son rapport.

**A7. Deux joueurs occupent exactement le même point.**
- Après `fouiller 381` au même tour que David : `SURVIVANT David à 0 m en (79.0, -41.4)`, moi en `(79.0, -41.4)`.
- Attendu : une collision entre survivants (les zombies, eux, bloquent les joueurs : `zombie.gd:100`).

**A8. Alerte « en bloc » : un zombie qui vous voit donne votre position exacte à tous ceux à 14 m, claqueur aveugle compris.**
- [observé] `aller 14.8 -10.4 accroupi` : 7 × `zombie alerte` au même instant (de 10 à 24 m), morte en un tour.
- [code] `zombie.gd:218-221` : `other.hear(pos_du_joueur, 1000.0)` — rayon 1000, donc sans atténuation de pluie ni de distance, et c'est la position du joueur (pas celle du cri) qui est transmise.
- Discutable plutôt que bug pur, mais c'est ce qui rend toute horde de plus de 3 impossible à approcher.

### B. Bugs / limites de l'interface robot

**B1. Les gestes automatiques cassent l'accroupi.** `prendre`, `fermer`, `ouvrir`, `verrouiller`, `fouiller`, `arracher`… font marcher debout jusqu'à la cible. [code] `robot.gd:482` : `_marcher(moi, ou, delta, "")`. Pour une joueuse furtive c'est le défaut le plus coûteux : `fermer 192` m'a fait traverser debout une pièce porte ouverte, 5 zombies alertés à 20-26 m. Il faudrait garder l'allure du dernier `aller`, ou accepter `prendre 25 accroupi`.

**B2. « Fait. » est répondu même quand le serveur a refusé.** [code] `robot.gd:522-523`. Cas vus : `barricader 192` (porte), `robinet 404` (« Fait. » puis message « Plus une goutte »), `utiliser fruits` (« Fait. » puis « Tu n'as pas faim »). Le vrai résultat n'arrive que dans une ligne `message :`, parfois au tour suivant.

**B3. Un tour ne s'interrompt jamais.** Pendant `attendre 12` ou `aller …`, on se fait repérer, la porte tombe, on est mordu 4 fois et on meurt sans pouvoir réagir. Mes 3 morts tiennent chacune dans un seul tour. [code] `robot.gd:208-285` : aucune sortie anticipée sur dégât ou alerte. Un humain au clavier aurait fui ; le robot non. À corriger en priorité si l'on veut évaluer la survie par ce canal : terminer le tour dès `zombie alerte` proche ou premier coup reçu.

**B4. Tour joué sans moi, compte rendu perdu.** Après plus de 150 s de réflexion, mon tour a été joué d'office (`robot.gd:120-126`). Ordre suivant : `sac` → `EN MAIN : rien / SAC : vide / Morsure… Tu tiens à peine debout.` alors que le dernier compte rendu me disait indemne avec un marteau. Je n'ai appris ma mort qu'à l'ordre d'après. `jouer.sh` supprime `out` avant chaque ordre, donc le rapport du tour forcé disparaît ; et `sac` n'affiche pas « TU ES MORT ».

**B5. `aller abc def` → marche vers (0, 0).** Réponse : `Tu n'es pas encore arrivé : il reste 10 m.` (j'ai parcouru 42 m). [code] `robot.gd:244` : `float("abc")` vaut 0. De même `aller 99999 99999` est accepté (`il reste 141393 m`) et `attendre -5` → `Tu as attendu 1 s.`

**B6. Bruits périmés après `revenir`.** Réponse de `revenir` en (-52, 0) : `bruit : zombie repos à 2 m, vers (14, -5)`, `claqueur à 3 m, vers (17, -6)` — distances mesurées depuis mon cadavre. Le journal de bruits n'est pas vidé à la réapparition.

**B7. Ouïe surhumaine du robot.** `bruit : zombie repos à 44 m` à travers les murs, sous la pluie, porte fermée. [code] `robot.gd:528-537` : tout son à moins de 45 m est listé, sans mur ni pluie. Résultat : jusqu'à 55 lignes de bruit par tour, illisibles, et un radar à zombies gratuit.

**B8. `regarder` ne dit pas si une porte est verrouillée** (`porte fermée` dans les deux cas, [code] `robot.gd:~652`), ni l'heure du coucher du soleil, ni la faim / soif / fatigue tant qu'elles ne posent pas problème (`Tu te sens bien.`).

**B9. Coéquipier invisible à 2 m.** Maison 20, David a pris le fusil à 2 m de moi (`bruit : objet à 2 m` / `David a pris : Fusil de chasse`) sans que la ligne `SURVIVANT David` apparaisse, sur trois `regarder` de suite. [supposé] rayon de visée bloqué par un meuble (`robot.gd:636`). À l'inverse, au-delà de ~58 m (45 × 1,3) on ne sait plus rien de lui.

**B10. `dire` est muet pour les zombies et gratuit.** [code] `robot.gd:236-239, 288-290` : simple message entre robots, aucun `_noise`. J'ai cru pendant une heure que ma voix attirait la horde (coïncidences), ce qui montre surtout qu'on ne peut pas distinguer ce qui nous a trahi. Voir section 2.

**B11. Cosmétique.** `SAC (0.8 kg) : vide` quand seul l'objet en main pèse ; `EN MAIN : marteau (usée)` (accord) ; un mort garde `souffle bon` et voit encore `TE POURSUIT ou poursuit quelqu'un` ; l'horloge d'un mort reste figée à l'heure du décès.

---

## 2. MÉCANIQUES PAS ASSEZ POUSSÉES (par importance)

**1. La coopération n'existe presque pas en tant que mécanique.**
- Pas de soin sur l'autre. [code] `server.gd:339-401` : `use_item` ne soigne que son propre corps ; aucun `request_` dans `net.gd` ne vise un autre joueur. Je n'ai donc jamais pu « bander David ». Proposition : `utiliser bandage sur David`, plus long que sur soi, et des gestes impossibles seul (attelle, plaie dans le dos).
- Pas d'échange direct : il faut `jeter` puis `prendre` (2 tours, deux bruits `objet`). [observé] David a jeté des fruits, je les ai pris : ça marche, mais c'est tout. Proposition : `donner TYPE NOM` à moins de 2 m.
- Pas de réveil volontaire du coéquipier : seul un bruit réveille ([code] `server.gd:508-512`). Proposition : `reveiller NOM`, silencieux.
- Pas d'état « à terre » : on passe de vivant à mort en 3-5 coups (20 PV par rôdeur, 35 par claqueur, `zombie.gd:14,33`), l'autre ne peut ni relever ni tirer hors de portée. Proposition : état inconscient / hémorragie de 30-60 s, sauvetage possible.
- Aucun repère pour se retrouver : pas de nom de rue, pas de carte, `regarder` ne liste les bâtiments qu'à 26 m et le coéquipier qu'à ~58 m. On s'est donné rendez-vous par coordonnées brutes. Proposition : repères nommés (mairie, église, « maison aux volets bleus »), direction et distance approximative du coéquipier quand on l'entend, marques posables.
- Tout le monde réapparaît au même point (-52, 0), mains vides, sans délai. La mort n'a de coût que le sac, et le corps devient un zombie de plus (A5).
- La voix ne compte pas (B10). Une simulation réaliste devrait faire de la parole le dilemme central de la coop : chuchoter (3 m), parler (10 m), crier (30 m+), entendu par les zombies comme par l'autre joueur, et inaudible pour le coéquipier trop loin (aujourd'hui `dire` porte à l'infini).

**2. Se barricader ne tient pas, donc « tenir une nuit dans une base » n'est pas jouable.**
- Porte : 11 s face à un zombie, 2-3 s face à cinq (A1). Verrou sans effet. Pas de planche sur une porte (A2), pas de meuble à pousser.
- Fenêtres : [code] `zombie.gd:165-174` ne s'attaque qu'aux portes. [supposé] une fenêtre, même vitre cassée, n'est jamais franchie ni brisée par un zombie ; les planches aux fenêtres seraient alors décoratives. Je n'ai pas eu de zombie devant ma fenêtre cassée (42) pour le vérifier.
- Propositions : PV de porte plus élevés et dégâts de horde plafonnés (2-3 zombies peuvent cogner à la fois, pas 8) ; verrou = bonus de PV ; planches et meubles sur les portes ; zombies qui brisent les vitres et arrachent les planches ; marteau + clous obligatoires, bruit de clouage à chaque planche ; pouvoir retenir la porte à deux.

**3. Perception des zombies : binaire et incompréhensible pour le joueur.**
- Accroupie, de jour, à découvert, face à un zombie à 13,6 m : rien. À 12 m : repérée, et 7 zombies le savent aussitôt. [code] seuil dur `SIGHT_RANGE × 0,6` (`zombie.gd:204`), aucune montée progressive de soupçon, puis ralliement instantané (A8).
- Debout, je suis passée à 27-31 m devant 6 zombies « te fait face » sans réaction (portée 20 m). Trop facile à distance, trop brutal de près.
- Mémoire de 6 s seulement (`zombie.gd:28`) : [observé] les 2 zombies à ma porte se sont mis « au repos » en un tour, puis sont restés plantés devant sans s'éloigner.
- Bruits : [observé] vitre cassée (`casser 42`) avec un zombie à ~25 m : aucun effet. [code] rayon 18 m × 0,6 sous la pluie = 10,8 m. Marcher s'entend à 3,5 m (2,1 m sous la pluie). Le bruit compte donc très peu ; c'est la vue qui tue.
- Propositions : jauge de soupçon (le zombie se tourne, s'approche, puis charge), phase « il cherche » de 30-60 s autour du dernier endroit connu, ralliement qui se propage au son (et pas par téléportation de la position), obscurité / pluie / abri qui modulent vraiment, et un retour au joueur (« il tourne la tête vers toi »).

**4. Pas de milieu entre « invisible » et « mort ».** Aucune de mes trois morts ne m'a laissé une décision. Les blessures détaillées (morsure torse, entaille jambe, « sale ») sont riches, mais je n'ai jamais vécu assez longtemps pour bander, désinfecter ou prendre des antibiotiques : tout le système médical est resté inutilisé en 5 heures de jeu. Propositions : coups moins rapprochés, possibilité de se dégager / repousser, blessure qui ralentit avant de tuer.

**5. La lampe** (A4) : inutilisable telle quelle, de jour comme de nuit.

**6. Trop de zombies au jour 5 pour deux joueurs nus.** Départ sans arme, sans nourriture, 6 pavillons ne contenant que du médical, de l'eau, une batte ; l'unique fusil a une cartouche. La horde de 5-9 occupe la rue entre le point de départ et le bourg. Résultat : 9 morts en 5 heures de jeu. Proposition : un équipement de départ cohérent avec « jour 5 » (un couteau, une ration), ou un point de réapparition à l'abri et variable.

**7. Divers manques.**
- `enjamber` une fenêtre à vitre cassée : aucune coupure, aucun bruit perceptible ([observé] `enjamber 42` → `Fait.` ; [code] bruit 5 m sans son). Casser une vitre à la batte : sans risque.
- Robinet à sec au jour 5 ([code] `WATER_DAYS = 3`) : cohérent, mais aucune autre source visible que la pluie.
- `dormir` refusé tant qu'on n'a pas sommeil (`Tu n'as pas sommeil.`, [code] seuil 75) : impossible de tester « dormir pendant une attaque » ou le réveil en 5 heures de jeu ; aucune indication de son niveau de fatigue.
- Objets fouillés qui apparaissent au centre du meuble ; deux joueurs sur le même meuble : le second n'a rien et pas de message.
- Les zombies ne s'intéressent ni aux cadavres ni aux sacs tombés.

---

## 3. CE QUI MARCHE BIEN

- Les conflits au même tour sont gérés proprement : `ouvrir 190` en même temps que David → `Elle est déjà ouverte.` ; objet déjà pris → `Il n'y a pas d'objet 9999 (quelqu'un l'a peut-être pris).` ; fouille simultanée sans doublon.
- Le sac qui reste au sol à l'endroit de la mort, récupérable par l'autre (David a repris ma batte), et le corps qui se relève, annoncé à tous : bonne idée de fond.
- Les messages partagés (`David a pris : Bandage`, `David a tué un zombie.`, `David est mort.`) donnent une vraie conscience de l'autre.
- Le claqueur aveugle ignore bien la vue ; les portes qui grincent parfois ; le tir de fusil qui alerte à 40 m (`zombie alerte à 43 m` juste après `tir`) ; la pluie qui réduit l'ouïe.
- Blessures localisées et lisibles (`Morsure, torse : saigne beaucoup, sale.`).
- Marcher distance les rôdeurs, l'accroupi à 1 m/s est réellement silencieux : les contournements larges par le sud ont fonctionné trois fois.
- Les ordres absurdes ne plantent jamais le jeu (`xyzzy`, `ouvrir` sans ID, `utiliser licorne`, `frapper tete` sans zombie).

---

## 4. JOURNAL BREF

- **14 h 00** Départ en (0, 0) avec David. Je prends le pavillon 4 accroupie : batte, lampe, piles, eau, antibiotiques, désinfectant. Je ferme et verrouille la 41, arrache une planche, casse la vitre 42 (personne ne vient), la barricade, l'arrache, enjambe.
- **14 h 30** Pavillon 5 : attelle, antibiotiques, eau, désinfectant. Je ferme la 51. David meurt (claqueur) à l'ouest ; son corps se relève à 14 h 59.
- **14 h 49 – 15 h 36** Deux zombies cognent à ma porte puis se calment. Je verrouille, je me tapis ; la horde (dont le claqueur) tourne autour sans me trouver pendant 6 tours. David meurt une 2e fois.
- **15 h 40** `lampe on` pour tester : 5 zombies alertés, porte verrouillée défoncée, **morte (1)** dans le tour.
- **15 h 55** Réapparition en (-52, 0) avec David (mort 3 fois). Marche par le sud vers le bourg. David meurt (4) devant moi dans la ruelle.
- **16 h 25** Je tente de récupérer mon sac au pavillon 5, accroupie : repérée à ~12 m, 7 zombies, **morte (2)**.
- **16 h 34 – 17 h 20** Grand détour par le sud (z = -75), accroupie devant la horde de la ruelle sans être vue. Je rejoins David dans la maison 20 : il prend le fusil, je prends le marteau. Robinet à sec. Il me jette des fruits, je les ramasse (seul échange réussi).
- **17 h 40** Maison 19 ensemble : même porte, même meuble, même tour. Je verrouille la 190, ferme la 192 (debout, malgré moi) : 5 zombies alertés. `barricader 192` → « Fait. » sans effet. Mon tour est joué sans moi, la porte de derrière cède, **morte (3)** ; David tue un zombie au fusil puis meurt (5) contre la porte que j'avais verrouillée.
- **17 h 58** Réapparition. Série d'ordres absurdes. David reprend ma batte au pavillon 5, attire la horde de 9, place un coup, meurt (6).
- **18 h 39 – 19 h 01** Je m'enferme dans le pavillon 1, `dormir` → « Tu n'as pas sommeil. ». J'attends, la horde ne me trouve pas. Fin de ma session, avant la nuit.

Non testé faute d'y survivre ou d'en avoir l'occasion : nuit complète, feu, soin (sur soi), sommeil et réveil, `ouvrir … fort`, `forcer`, `fuir`, `frapper`, zombies casqués / coriaces / vifs d'origine (je n'ai identifié que des rôdeurs et le claqueur 19).

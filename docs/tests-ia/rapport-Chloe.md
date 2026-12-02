# Rapport de test — Chloe (fouilleuse-bâtisseuse)

Partie jouée de 14 h 00 (jour 1) à 07 h 58 (jour 2), environ 110 ordres « à tour » (135 ordres en comptant `dire` et les ordres refusés). 2 morts. Journal brut complet : `/tmp/claude-0/-home-user-WalkerZ/a9a1a05f-b4ac-5ef2-862f-07dde4d88247/scratchpad/chloe.log`.

Non testé, faute d'occasion : pied-de-biche (jamais trouvé), forcer une porte réellement verrouillée (voir B9), pharmacie, épicerie, mairie, église, maisons de la ruelle (la place était tenue par 7 à 10 zombies et je suis morte au café), surcharge au-delà de 8 kg (maximum atteint : 8,4 kg), tenue d'une barricade face aux zombies (aucun zombie n'a attaqué une fenêtre planchée devant moi).

---

## 1. BUGS

### A. Bugs du jeu (confirmés dans le code)

**A1. On fouille un meuble à travers une cloison / une porte intérieure fermée.**
- Ordre : `fouiller 123` (frigo en (102.4, 17.2), pièce du fond de la maison 6), moi dans la pièce de devant, porte intérieure 64 fermée.
- Réponse : `Fait.`, je suis en (101.7, 16.0) « pièce de devant », `bruit : objet à 2 m`. Le butin (2 fruits) apparaît en (102.3–102.6, 16.6), côté pièce de devant ; la porte 64 est toujours « fermée ».
- Reproduit à la boulangerie : `fouiller 142` (rayon en (104.0, 17.1), côté boutique) depuis la pièce du fond en (104.7, 18.5), porte 73 fermée → `Fait.`, un pain sort en (104.0, 17.6), de mon côté.
- Attendu : refus (« bloqué par la porte »), comme pour `fouiller 122` qui, lui, a bien répondu « Tu es bloqué par la porte 64, fermée ».
- Cause : `scripts/server.gd:821` — `search()` ne vérifie qu'une distance horizontale ≤ `OPENING_RANGE` (3,5 m, `server.gd:20`), sans test de mur ni de pièce. Le butin est ensuite posé « du côté où se tient celui qui fouille » (`server.gd:826`), donc il traverse la cloison. Le robot aggrave : il vise un point à 0,7 m « devant » le meuble selon le côté où il se trouve déjà (`robot.gd:467-468`).

**A2. Verrouiller une porte ne la rend pas plus solide ; une porte tient environ 12 s.**
- Observé : pavillon 2, `fermer 21` puis `verrouiller 21` (« Porte verrouillée. »). Un seul zombie (le cadavre relevé de Bruno) cogne, puis `bruit : porte force` : il est dedans environ 2 tours après le premier coup. Même chose au café (porte 91 fermée non verrouillée : 5 « porte cogne » puis « porte force » dans le même tour, je meurs dans ce tour) et à la maison 8 d'Alice (porte 80 verrouillée, 6 coups puis « porte force », Alice morte).
- Attendu : une porte verrouillée devrait tenir nettement plus longtemps qu'une porte simplement poussée, et bien plus de 12 s face à un zombie seul.
- Code : `scripts/zombie.gd:34-35` (10 dégâts toutes les 1,1 s), `layout.gd:242` (`PORTE_PV := 100`), `server.gd:847-861` (`opening_hit` ignore `verrou`). C'est voulu d'après le commentaire, mais cela rend le verrou et toute « base » inutiles (voir section 2).

**A3. On ne peut pas barricader une porte.**
- Ordre : `barricader 71` (porte de la boulangerie), 3 planches + marteau en main.
- Réponse : `Fait.` — aucune planche consommée, aucun bruit, porte inchangée.
- Attendu : clouer la planche en travers, ou un refus explicite.
- Code : `server.gd:697-730` — la branche `porte` ne connaît que basculer / verrouiller / forcer ; tout le reste tombe dans `_: return`. Le « Fait. » trompeur vient du robot (B1).

**A4. Fuseau de sons après la réapparition : distances calculées depuis le lieu de la mort.**
- Ordre : `revenir` (mort en (9.6, 7.7)).
- Réponse : `tu es en (-52.0, 2.4)` puis `bruit : zombie alerte à 2 m, vers (11, 7)`. Deuxième mort (café, (121, 14)) : après `revenir`, `bruit : porte cogne à 6 m, vers (116, 12)`, `mort à 9 m, vers (112, 13)` alors que je suis à 170 m.
- Attendu : rien (hors de portée, > 45 m). Je classe en « jeu ou interface » : je n'ai pas tranché si c'est la position du joueur qui tarde à être remise ou seulement le journal du robot (`robot.gd:528-536` calcule `d` avec la position courante du personnage).

**A5. Point de réapparition hors de la zone praticable.**
- Observé : `revenir` me pose en (-52.0, 2.4). `aller -60 0`, `aller -95 0 courir`, `aller -99 0`, `aller -120 0 courir` répondent tous « Tu ne peux pas aller plus près : tu es à N m du but (un mur, un meuble ?) » et me **ramènent vers l'est** en (-47.6, 0.4). `aller -52 -30` → arrêt en (-47.7, -29.6).
- Attendu : pouvoir marcher jusqu'à ±100 (ou ±200, `TERRAIN := 200.0`, `layout.gd:24`), ou un message « tu sors du village ».
- Cause : la navigation s'arrête à `ZONE` = x ∈ [-48, 174], z ∈ [-78, 44] (`layout.gd:25`). Au nord, `aller -40 105 courir` s'arrête en (-40.2, 43.4). Le repli « hors du village : tout droit » de `robot.gd:307` ne se déclenche pas (le trajet n'est jamais vide, il est rabattu au bord). Pour un robot, la carte fait donc 222 × 122 m et non ±100 ; le message parle de « mur/meuble » alors qu'il n'y en a pas.

**A6. Textes non accordés.** « Chloe est mort. », « Alice est mort. », « Le corps de Alice se relève. » (attendu : morte / d'Alice). Le bruit d'un coup porté sur un zombie s'appelle « coup porte », qu'on prend pour un coup dans une porte (`zombie.gd:508-546`, son `coup_porte`).

### B. Bugs / limites de l'interface robot

**B1. « Fait. » renvoyé quand le serveur a refusé l'action.** Le robot termine par « Fait. » sans vérifier le résultat (`robot.gd:523`). Cas observés :
- `casser 63` sur une fenêtre à 3 planches → `Fait.`, pas de bruit de verre, vitre toujours « intacte » (refus silencieux `server.gd:735`).
- `verrouiller 72` depuis l'extérieur, porte ouverte puis fermée → `Fait.` deux fois, aucun message (refus silencieux `server.gd:717`).
- `forcer 72` sur une porte non verrouillée → `Fait.` (refus `server.gd:721`).
- `barricader 71` (A3), `fouiller 121` une seconde fois → `Fait.` (attendu : « déjà fouillé »).
- `ouvrir 82` sur porte verrouillée → `Fait.` + message « C'est verrouillé. » (contradictoire).

**B2. « Pris. » alors que l'autre joueur a eu l'objet.** Test concerté avec Alice : j'ai posé un pain (objet 57), nous avons fait toutes deux `prendre 57` au même tour. Ma réponse : `Pris.` ; journal : « Alice a pris : Pain » ; mon sac : 3 pains au lieu de 4 (aucun doublon, le serveur est correct). Cause : `robot.gd:452-453` — si l'objet a disparu après l'envoi de la demande, le robot conclut « Pris. ».

**B3. `frapper tete 0` m'a emmenée à 29 m.** Après la mort du zombie 0 en (12, 4), le tour a continué : je finis en (38.2, -9.0), à 13 m du zombie 12. Cause : `robot.gd:359-360` — cible morte → nouvelle cible = zombie le plus proche dans 45 m, et le robot avance vers lui. Attendu : fin du tour quand la cible désignée meurt.

**B4. Le tour dure aussi longtemps que l'ordre le plus long des trois.** Quand Alice a enchaîné des `attendre 300`, mes `forcer 72`, `ouvrir 72`, `ouvrir 82` ont chacun coûté 2 h de jeu (17 h 14 → 19 h 16 → 21 h 15 → 23 h 56 → 03 h 57). J'ai passé la nuit dehors sans pouvoir agir : « Tu as froid », puis « Transi, les doigts gourds ». De même, un simple `prendre 69` a duré 8 min de jeu pendant lesquelles les zombies ont défoncé la porte et m'ont tuée sans que je puisse réagir. Il faudrait interrompre le tour d'un joueur dès qu'un danger apparaît (zombie en chasse à moins de N m, porte qui cogne, blessure).

**B5. `regarder` voit à travers les murs et ignore la nuit pour le décor.** Depuis la pièce de devant de la maison 6, portes fermées, je lis les meubles de la pièce du fond et les portes intérieures et arrière des bâtiments voisins (boulangerie 73, maison 8 : 82, 84). De nuit (« tu ne vois qu'à 9 m »), les ouvertures à 14 m restent listées. À l'inverse, les bâtiments ne sont listés que de près : depuis (40, 0), (70, 0) ou (-40, 43), `regarder` ne renvoie aucun bâtiment, rien n'indique où est le bourg (je l'ai trouvé en lisant `layout.gd`).

**B6. L'état « verrouillée » n'apparaît pas dans `regarder`** (toujours « porte fermée »), ni le nombre de coups encaissés par une porte.

**B7. Durée du feu figée.** `feu 62 … encore 883 s` à 04 h 29 et toujours 883 s à 06 h 26. `robot.gd:681` lit `Net.fires[id]["reste"]`, qui n'est mis à jour côté client qu'à l'allumage ou quand on le nourrit (`net.gd:468`) ; le serveur décompte seul (`server.gd:79`).

**B8. Un ordre interrompu bloque les ordres gratuits.** Après l'arrêt forcé d'un `barricader` en cours (délai de 600 s atteint côté outil), `regarder` a mis plus de 2 min à répondre.

**B9. `forcer` ne donne aucun retour exploitable.** `forcer 82` deux fois sur la porte verrouillée d'Alice : `Fait.` sans bruit « porte force », porte toujours fermée ; elle s'est ouverte au tour suivant avec « porte ouvre » (Alice l'a ouverte). Supposition : Alice avait déjà déverrouillé, donc refus silencieux. D'après le code (`server.gd:720-728`), forcer réussit toujours en 4 s à mains nues (1,5 s au pied-de-biche) : je n'ai pas pu le vérifier en jeu.

**B10. Divers.** Mort, `sac` affiche « Tu tiens à peine debout » et sac vide. `dormir 165` m'a endormie sans changer ma position affichée (4,5 m du lit). `aide` ne mentionne pas `revenir` ni la façon d'allumer un feu (`utiliser allumettes` avec une planche dans le sac).

---

## 2. MÉCANIQUES PAS ASSEZ POUSSÉES (par importance)

1. **Aucune base ne tient.** Observé trois fois : une porte fermée ou verrouillée cède en un tour face à un zombie. Les fenêtres se planchent (3 max), les portes non. Propositions : verrou = points de porte × 2 ou 3 ; planches et meubles poussés contre les portes ; porte qui se dégrade par paliers visibles (« fendue », « gonds arrachés ») ; réparation au marteau ; zombies qui s'attaquent aussi aux fenêtres planchées, pour que barricader ait un enjeu mesurable.
2. **Barricader est gratuit et instantané.** Observé : `barricader 20` sans marteau ni clous → planche posée en un tour. Le code ne demande ni marteau ni clous (`server.gd:744-757`), le marteau divise juste 3 s par 2 (`items.gd:143-147`). `arracher` à mains nues : 3 s, sans blessure ni échec. Propositions : marteau + clous obligatoires (objet « clous » consommable), arrachage à mains nues lent/bruyant/risqué, pied-de-biche pour faire vite, planche abîmée une fois sur deux.
3. **Combat au corps à corps injouable à mains nues, sans gradation.** Tour 2 : 2 entailles en un tour ; Bruno mort en 6 min de jeu ; moi morte en un tour avec 4 plaies qui saignent. Ensuite chaque mort crée un zombie de plus (« Le corps de X se relève » : vu une dizaine de fois), ce qui fait grossir la horde là où les joueurs réapparaissent. Propositions : repousser/esquiver, délai de relève plus long, cadavre qu'on peut neutraliser, réapparition qui ne nourrit pas la horde.
4. **Pavillons vides de meubles.** Les 6 pavillons du départ n'ont que des objets posés au sol (pavillon 2 : désinfectant, piles, conserve, allumettes), aucun meuble, lit ni robinet. Les maisons 6 et 8 du bourg ont exactement le même plan et les mêmes meubles (table, buffet, placard, frigo, évier, lit aux mêmes positions relatives). Proposition : varier les plans, meubler les pavillons.
5. **Fouille trop simple.** Un meuble = un ordre de 2 s (`robot.gd:469`), tout le contenu sort d'un coup par terre, sans bruit notable (3 m), sans clé, sans tiroir coincé. Propositions : durée selon le meuble, fouille interrompue si on bouge, contenu visible seulement à l'ouverture, meubles fermés à clé à forcer.
6. **Butin : cohérence correcte mais maigre et étrange par endroits.** Boulangerie : 4 pains + marteau, conserve, piles dans le placard. Café : 2 eaux + 1 bouteille vide, deux meubles sur quatre sans rien que j'aie vu. Maison 6 : cartouches et bandage dans le buffet, 2 fruits frais dans un frigo sans courant, pain, allumettes, biscuits au placard. Propositions : nourriture du frigo avariée, alcool/tabac/briquets au café, farine/sacs à la boulangerie, outils dans des garages.
7. **Soins : un flacon de désinfectant = une plaie.** `utiliser desinfectant` nettoie la jambe droite et le flacon disparaît, avec 2 plaies ouvertes. Proposition : plusieurs doses par flacon, choix de la plaie.
8. **Besoins vitaux déconnectés de l'horloge.** En 16 h de jeu (14 h → 06 h), aucune faim ni soif signalée, alors que le sommeil arrive (« Tu tombes de sommeil » à 04 h 29). Code : la soif se vide en 9000 s réelles au repos (`corps.gd:17`), soit 60 h de jeu, la faim en 160 h de jeu (`corps.gd:18`), le sommeil en 16 h de jeu (`corps.gd:22`). À l'inverse, 263 s de lit (1 h 45 de jeu) m'ont fait passer de « tombes de sommeil » à « Tu te sens bien » (`NUIT_AU_LIT := 300`, `corps.gd:23`). Proposition : tout caler sur l'heure de jeu (soif en 6–8 h, faim en 24 h, nuit de 6–8 h).
9. **Vitres et fenêtres sans danger.** `casser 22` à mains nues puis `enjamber 63` : aucune coupure sur mes essais (le code prévoit 1 chance sur 2 de s'ouvrir la main en cassant à mains nues, `server.gd:739`, rien à l'enjambement, `server.gd:773-777`). Propositions : éclats restants sur le cadre (coupure aux jambes sauf si on dégage avec un outil ou un tissu), enjambement lent et bruyant.
10. **Feu sans risque.** `utiliser allumettes` allume un feu au sol au milieu de la pièce d'une maison (une planche consommée, 600 s, +283 s par planche), sans fumée, sans propagation, sans avoir besoin d'un foyer. Proposition : cheminée/poêle ou récipient obligatoire à l'intérieur, risque d'incendie, lueur visible par les fenêtres non planchées.
11. **Sac.** 5 planches de 1,5 kg tiennent dans le sac (7,5 kg) ; rien ne se passe sous 8 kg (`player.gd:18`), effet maximal −30 % de vitesse à 30 kg (`player.gd:336`). Je n'ai pas dépassé 8,4 kg, je n'ai senti aucun effet. Proposition : objets longs portés à la main, seuil plus bas, bruit en marchant chargé.
12. **Pas de collision entre survivants.** Alice et moi affichées « à 0 m » pendant plusieurs tours ; nous avons arraché chacune une planche de la fenêtre 83 dans le même tour sans gêne.
13. **Don d'objet.** Seule voie : `jeter` puis `prendre` par l'autre (fonctionne : bandage donné à Alice). Un ordre `donner TYPE NOM` manque.

---

## 3. CE QUI MARCHE BIEN

- Les ordres à ID se déplacent tout seuls jusqu'à la cible (`ouvrir 21` depuis 10 m) et le refus par porte fermée est clair (« Tu es bloqué par la porte 64, fermée »).
- ID inexistants bien gérés : `prendre 999`, `fouiller 999`, `ouvrir 999` → messages nets, sans coût de tour.
- Les planches bouchent réellement la vue : vitrine 70 planchée → « Aucun zombie en vue » alors que 6 zombies étaient visibles juste avant.
- Le journal des bruits (type, distance, position) permet de suivre une horde ou un combat à distance ; la porte qui grince ou non selon l'ouverture douce/forte se constate.
- Blessures localisées (entaille/morsure, membre, « sale », « saigne beaucoup »), froid nocturne progressif (« Tu as froid » → « Transi, les doigts gourds » → « Tu grelottes »), feu qui réchauffe.
- Verrou seulement de l'intérieur, ouverture d'une porte verrouillée depuis l'intérieur, maximum de 3 planches, planche arrachée qui va dans le sac : cohérent.
- Conflit sur un objet bien arbitré côté serveur (un seul des deux joueurs l'obtient).

---

## 4. JOURNAL BREF

- **14 h 00–14 h 31, pavillon 2.** `ouvrir 21` → un zombie m'entaille aussitôt. `frapper tete 0` : zombie tué avec Bruno (qui meurt), je me retrouve à 29 m (B3). Retour, porte fermée et verrouillée. Butin au sol : désinfectant, piles, conserve, allumettes. Arraché une planche de la fenêtre 20 puis reclouée sans marteau ; `casser 22` à mains nues sans coupure ; planche de la 23 clouée sur la 22. Le zombie-Bruno force la porte verrouillée : **morte à 14 h 31** (5 plaies).
- **14 h 32–15 h 10, exploration.** Réapparition en (-52, 2.4). Bords de zone : ouest -47.6, nord 43.4. Trajet (0, 40) → (40, 40) → (40, 0) → (70, 0) → (100, 9) : aucun bâtiment listé avant le bourg. 7 zombies sur la place (120, -10).
- **15 h 14–16 h 23, maison 6.** Buffet : cartouches, bandage. Frigo (à travers la cloison) : 2 fruits. Placard : pain, allumettes, biscuits. Robinet : « Tu n'as pas soif ». Portes 60 et 62 verrouillées. Fenêtre 63 : 3 planches arrachées (3 tours), vitre cassée, enjambée sans blessure. Bandage donné à Alice.
- **16 h 24–17 h 14, boulangerie.** Placard : marteau, conserve, piles. Rayons : 3 pains (dont un à travers la cloison). Vitrine 70 planchée (3 planches, 3 tours). Sac maximal : 8,4 kg.
- **17 h 14–04 h 04, dehors.** Tests de porte par l'extérieur ; 11 h de jeu perdues en 4 ordres à cause des `attendre 300` d'Alice (B4) ; froid.
- **04 h 08–06 h 35, maison 8 (base d'Alice).** Feu allumé (planche de la fenêtre 83 + allumettes). Test `prendre` simultané (B2). Dormi 263 s dans le lit 165. Cartouches laissées pour Bruno.
- **06 h 37–07 h 13, café.** Butin : 2 bouteilles d'eau, 1 bouteille vide. Les zombies de la place forcent la porte 91 : **morte à 07 h 13** (2 morsures, 2 entailles), Alice et Bruno tués dans le même tour à la maison 8.
- **07 h 24–07 h 58, pavillon 3.** 5 planches arrachées (fenêtres 30 et 33), sac 7,5 kg ; 2 planches reclouées sur la fenêtre 32. Tests d'ID inexistants. Dernier ordre interrompu par le délai de l'outil.

Chiffres relevés : un tour ≈ 2 à 5 min de jeu quand les trois jouent vite, jusqu'à 2 h quand un joueur attend 300 s ; planche 1,5 kg ; feu 600 s + 283 s par planche ; vue de nuit 9 m ; bruits entendus jusqu'à 45 m ; porte défoncée après 5–6 lignes « porte cogne » au journal (qui fusionne les lignes identiques consécutives ; le code donne 10 coups) ; identifiants de zombies vus jusqu'à 26.

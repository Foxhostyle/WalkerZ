# Rapport de test — Bruno (le combattant)

Partie jouée de 14 h 00 (jour 1) à 07 h 24 (jour 2), environ 105 ordres payants. **12 morts**, 2 zombies tués (1 à la batte, 1 au fusil). Je n'ai pas pu tester en jeu : pied-de-biche, marteau, usure/casse d'une arme, coup de couteau (j'ai eu deux fois un couteau en main, mort avant de porter un coup), barricades, coup à travers une fenêtre. Pour ces points je cite le code et je le signale comme « lu, non observé ».

La raison principale de ce bilan est expliquée en 1.B-1 (tours de 300 s imposés par les autres) et en 2.1 (spirale de morts).

---

## 1. BUGS

### A. Bugs du jeu

**A1. Recharger un fusil à moitié plein gaspille une cartouche.**
- Ordre : `utiliser cartouches` avec `EN MAIN : fusil (1 coup(s))` et « Deux cartouches » dans le sac.
- Réponse : `Fait.` puis `EN MAIN : fusil (2 coup(s))`, sac sans cartouches.
- Attendu : 1 cartouche chargée, 1 restante (ou refus). L'objet « Deux cartouches » disparaît en entier alors qu'une seule a servi.
- Code : `scripts/server.gd:380-382` (`other["etat"] = coups ; inv.erase(it)`). Aggravé par le fait que le fusil est trouvé avec 1 coup dedans (`server.gd:835`) : le cas arrive à tous les coups.

**A2. Les zombies se superposent entièrement (aucune collision entre eux).**
- Observé 3 fois avec `regarder` : `ZOMBIE 1 … en (83.2, -41.2)`, `ZOMBIE 9 … en (83.2, -41.2)`, `ZOMBIE 11 … en (83.2, -41.2)`, `ZOMBIE 10 (83.1, -41.3)`, `ZOMBIE 12 (83.1, -41.4)` : cinq zombies dans la même embrasure de porte, tous « FRAPPE ». Idem porte du pavillon 2 : cinq zombies en (11.7, 5.6 à 6.2).
- Conséquence : une porte ne fait pas goulot d'étranglement. Cinq zombies frappent ensemble à travers 90 cm : 5 x 20 = 100 PV, mort en un seul instant, sans avoir pu donner un coup (`frapper tete` avec le couteau : 0 coup porté, 3 plaies, mort).
- Attendu : un seul (deux au plus) passe et frappe à la fois dans une porte.
- Code : `scripts/zombie.gd:100-101` (`collision_mask = 1`, décor seulement).

**A3. Le coup mortel ne laisse aucune plaie ni message.**
- Chaque mort : le journal liste 3 ou 4 « Il t'a entaillé/mordu » puis `Bruno est mort.` sans dire ce qui a tué.
- Code : `server.gd:999-1001` (retour avant `coup_de_zombie`). Mineur, mais on ne sait jamais de quoi on meurt.

**A4. Un mort ressuscité en zombie est toujours un « vif », et chaque mort en ajoute un.**
- Observé : après chaque mort, ~18 min de jeu plus tard, `Le corps de Bruno se relève.` ; ces zombies (13 à 25) me suivaient à 10 m alors que je courais (40 m par tour).
- Code : `server.gd:87` (`spawn_zombie("vif", …)`), vitesse 4,2 m/s (`zombie.gd:7`).
- C'est peut-être voulu, mais combiné au reste c'est une boucle qui s'emballe (voir 2.1). Je le classe « défaut de conception » plus que bug.

**A5. Une porte fermée/verrouillée ne tient presque rien.**
- Observé : Chloe enfermée au pavillon 2 (`porte 21 verrouillée`) ; un seul zombie cogne, deux tours plus tard `ouverture 21 : porte DÉFONCÉE` et Chloe est morte.
- Code : `zombie.gd:34-35` : 10 dégâts toutes les 1,1 s sur 100 : ~11 s pour un zombie, ~3 s pour quatre. Le commentaire dit lui-même « une douzaine de secondes ». Verrouiller n'apporte rien de mesurable.

**A6. Fermer une porte alors qu'un zombie est dans l'embrasure répond « Fait. ».**
- Ordre : `fermer 51` (zombie à 2 m, sur le seuil). Réponse : `Fait.` + bruit `porte grince` ; dans le même tour mordu deux fois, puis `ZOMBIE 16 à 0.5 m` à l'intérieur. Je n'ai pas pu voir si la porte s'est réellement fermée à travers lui ou s'il était déjà dedans. À vérifier.

### B. Bugs / limites de l'interface robot

**B1. (Bloquant) Le tour dure aussi longtemps que l'ordre le plus long de n'importe quel joueur.**
- Quand Alice ou Chloe font `dormir` ou `attendre 300`, le monde tourne 300 s pour tout le monde ; mon ordre (12 s, ou 1 s pour `prendre`) se termine et mon personnage reste **figé, sans défense, le reste du tour**.
- Observé : `prendre 25` puis `equiper batte` avec zombies à 1,3-1,8 m : mort pendant l'ordre ; `aller 6.5 6.5 accroupi` sans aucun zombie en vue : `Tu es mort`, horloge passée de ~17 h 15 à 18 h 20 ; puis des tours de 2 h de jeu (23 h 58 → 01 h 58, 04 h 29 → 06 h 28).
- Code : `robot.gd:133-149` (`elif tous_finis` : le tour ne s'arrête que quand tous ont fini) et `robot.gd:221-225` (attendre/dormir jusqu'à 300 s).
- Attendu : tour plafonné à 12 s pour tous (le dormeur continue au tour suivant), ou au minimum un joueur inactif qui se défend/fuit.

**B2. `attendre S` n'est pas interrompu quand on est attaqué.**
- Ordre : `attendre 60`. Réponse : `Tu es mort.` ; journal : `Le corps de Chloe se relève` à 2 m puis 4 entailles. Attendu : l'attente s'arrête au premier zombie qui approche ou au premier coup reçu.

**B3. Un ordre court laisse le personnage inerte le reste du tour.** `prendre`, `equiper`, `ouvrir`, `fermer`, `verrouiller` prennent ~1 s puis 11 s d'immobilité. Entrer dans une maison et fermer derrière soi demande 2 tours (24 s) : impossible avec un poursuivant à moins de 40 m. Il manque des ordres composés (« entrer et fermer », « prendre et équiper ») ou une réaction par défaut.

**B4. `frapper` ne dit rien de ce qui s'est passé.** Réponse `Fin du tour de combat.` ou `Aucun zombie à portée.` Aucun décompte de coups, zone touchée, chute du zombie (l'événement « fall/rise » n'apparaît pas), état du crâne. J'ai dû compter les lignes `bruit : coup porte`. Mes propres coups dans le vide ne sont pas journalisés (`player.gd:211`, son local sans position).

**B5. `frapper jambes 13` répond « Aucun zombie à portée. » alors que le zombie vient d'être tué** (journal du même tour : 4 `coup porte`, `zombie mort`). Code : `robot.gd:360-364` (cible morte → cherche un autre zombie → aucun → ce message). Attendu : « Tu l'as tué ».

**B6. `frapper … ID` avec une cible masquée par un autre zombie : aucun coup.** `frapper tete 10` : zombie 22 à 1,4 m, zombie 10 à 2,6 m derrière lui ; 0 coup porté en tout le tour, 5 coups reçus, mort sur place. Le robot pousse « avancer » vers la cible (`robot.gd:381-384`) sans jamais frapper celui qui le bloque.

**B7. `frapper` choisit lui-même la zone quand le zombie est à terre** (`robot.gd:374`, et `server.gd:915-916` force « tete »). `frapper jambes` finit donc en coups à la tête : impossible de tester « continuer à frapper les jambes d'un zombie à terre ».

**B8. Impossible de tirer ou frapper sans cible.** `frapper tete` sans zombie : `Aucun zombie à portée.` et rien ne se passe (pas de coup de feu en l'air, pas de coup dans une porte, pas de bruit volontaire). Le robot ne tire qu'à moins de 12 m (`robot.gd:378-379`) alors que le fusil porte à 40 m.

**B9. `aide` ne mentionne pas `revenir`** (on ne l'apprend qu'une fois mort).

**B10. `equiper planche` répond `Tu tiens : rien.`** sans dire que ce n'est pas une arme. Idem `fouiller` sur un meuble vide : `Fait.` sans « vide ».

**B11. `regarder`/`sac` n'affichent pas** : l'usure des armes blanches (seul le fusil montre ses coups, `robot.gd:552`), l'état verrouillé d'une porte (`porte fermée` après `verrouiller`), les corps de joueurs morts (invisibles, alors que leur sac au sol est listé), les PV.

**B12. Bruits périmés après réapparition.** Juste après `revenir` en (-52, -1) : `bruit : zombie repos à 40 m, vers (45, -18)` (en réalité à ~97 m). Le journal garde les distances calculées avant la mort. De même `SURVIVANT Alice à 8 m en (4.9, -10.2)` alors que j'étais en (24, -4).

**B13. `aller` répond parfois `Tu es bloqué, quelque chose barre le passage.` en étant arrivé** (`aller 83 -53.2` → position suivante (83.1, -53.3)).

**B14. Indication de mission fausse** : rien en x=0..60, z=-40..-80 (ni bâtiment ni zombie). Le bourg est en x=75..150.

---

## 2. MÉCANIQUES PAS ASSEZ POUSSÉES (par importance)

**2.1 La mort est une spirale sans sortie.** Observé : on revient les mains vides à 50-140 m de tout, son sac est sous une meute, et son ancien corps devient un zombie rapide. 12 morts = 12 zombies vifs de plus (plus ceux d'Alice et Chloe). Dès la 3e mort, les pavillons étaient tenus par 5-6 zombies collés à la porte où gisait la batte. Propositions : le mort se relève en rôdeur lent (ou avec les blessures qu'on lui a faites) ; on peut « achever » un corps avant qu'il se relève (aujourd'hui le corps n'est qu'une minuterie, `server.gd:83-88`, on ne peut pas le frapper) ; réapparition avec un minimum (un couteau, un bandage) ou loin d'une zone déjà nettoyée ; plafond de zombies issus de joueurs.

**2.2 Le combat au corps à corps est un échange de PV, pas une simulation.** Lu dans le code, cohérent avec ce que j'ai subi : le zombie fait 20 PV par coup quelle que soit la zone (`zombie.gd:33`), toutes les ~1,5 s ; 5 coups = mort, donc ~8 s de contact avec un seul zombie. Il n'y a ni saisie, ni esquive, ni repoussée à mains nues (recul 0), ni protection (vêtements épais, bras levé). Une « entaille au bras » coûte autant qu'une morsure au torse. À mains nues il faut 13 coups à la tête (8 par coup sur 100) : on meurt avant, sauf chance (Chloe a réussi une fois). Propositions : dégâts selon la zone touchée, pousser/repousser un zombie (touche dédiée), saisie par le zombie dont on se dégage, morsure rare mais grave et griffure fréquente mais légère, le joueur blessé à la jambe boite vraiment.

**2.3 Jambes et corps du zombie : aucun dégât durable.** La règle voulue dit « abîment, font tomber, ralentissent ». Dans le code, corps/jambes n'alimentent qu'une jauge d'équilibre qui se vide seule (`zombie.gd:124, 372`) ; le zombie tombe 3,5 s puis se relève intact, aussi rapide. Pas de jambe cassée, pas de zombie rampant, pas de bras arraché. Observé : batte aux jambes = 2 coups pour le faire tomber, puis il est achevé en 2 coups à la tête au sol (4 coups au total, zombie neuf). Propositions : dégâts cumulés par membre (jambe brisée → rampe, lent, ne se relève plus ; bras brisé → frappe moins), le fusil dans les jambes sectionne.

**2.4 Achever un zombie à terre est trop facile et automatique.** À terre, tout coup compte « tête » avec +50 % (`server.gd:915`, `zombie.gd:364`). Viser les jambes puis achever est strictement meilleur que viser la tête debout (batte : 4 coups sûrs contre 3 coups en prenant des coups). Proposition : à terre il faut encore viser, et le zombie agrippe les chevilles.

**2.5 Portes et fenêtres trop fragiles et sans effet tactique.** Porte : ~11 s pour un zombie (2.A5). Vitre cassée et `enjamber` : aucune coupure observée (j'ai cassé la vitre 201 fusil en main et enjambé sans blessure ni message). Propositions : porte qui tient plusieurs minutes, davantage verrouillée/barricadée ; meuble à pousser devant ; bruit des coups qui attire d'autres zombies ; coupures en enjambant du verre.

**2.6 Zombies : perception et meute.** Observé : accroupi de jour, repéré à 2,5 m dans le dos (constante `CLOSE_RANGE`) et à ~10-15 m de face ; ouvrir doucement une porte en vue de 5 zombies à 15 m les a tous lancés sur moi ; une fois lancés ils ne lâchent jamais en terrain découvert, le souffle du joueur s'épuise (« souffle coupé » après ~70 m) et pas le leur. Les zombies vont par paquets de 4-6 qui restent groupés. Positif pour l'ambiance, mais il manque : perte de piste réaliste (odorat/ouïe plutôt que vue parfaite à 20 m), zombies qui trébuchent, se gênent, se dispersent ; moyen de faire diversion (jeter un objet, bruit volontaire).

**2.7 Fusil.** Observé : 2 tirs sur un vif en approche à ~12 m puis ~7 m : le 1er sans effet, le 2e tue (`coup porte`, `zombie mort`). Aussitôt 9 zombies sur moi, dont certains venus de 30 m (`zombie alerte à 30 m`). Le bruit fonctionne (rayon 90 m dans le code). Manques : recharge instantanée (pas de temps de rechargement observé, `Fait.` en un ordre), cartouches par paire indivisible (A1), aucun recul/temps de visée, tir sans cible impossible par le robot, une seule arme à feu et 4 cartouches dans tout le village (réaliste, mais alors chaque cartouche doit compter : cf. A1).

**2.8 Couteau.** Lu dans le code : planté à la tête il tue d'un coup sauf si le zombie est en train de frapper, auquel cas il ne fait que 20 (`zombie.gd:362-364`) ; aucun bonus « par derrière » pour un rôdeur ordinaire (le dos ne compte que pour le claqueur, `zombie.gd:340-343`). Un coup de face sur un zombie qui marche vers vous tue donc aussi bien qu'un coup furtif. Proposition : de face il faut d'abord le repousser/saisir ; par derrière ou au sol, mort sûre ; risque que la lame reste coincée.

**2.9 Usure.** Lu dans le code : batte 45 coups, couteau 35, marteau 90, pied-de-biche 150 (`items.gd`). Non observé (jamais survécu assez). L'usure n'est pas visible par le joueur robot (B11).

**2.10 Blessures.** Observé : chaque plaie est « saigne, sale » ; je n'ai jamais vécu assez pour voir infection ou hémorragie. Ce système semble riche (corps.gd) mais le combat tue par PV bien avant qu'il n'entre en jeu : en 12 morts, aucune par saignement ou morsure. Proposition : moins de PV perdus par coup, plus de conséquences différées (c'est l'esprit Walking Dead : la morsure condamne, elle ne tue pas en 8 s).

**2.11 Endurance.** Observé : 40-52 m de sprint : « souffle bon » ; 70 m : « souffle coupé », puis ~35 m par tour. Se battre essoufflé : délai de coup x1,6 (code `player.gd:290`), non mesurable en jeu. Correct mais simple ; pas d'effet de la charge observé (sac < 8 kg).

**2.12 Nuit.** Observé : `Il fait nuit : tu ne vois qu'à 9 m`, « Tu as froid » puis « Tu grelottes ». Bien. Mais les zombies m'ont trouvé de nuit sans que je les voie arriver (5 zombies « FRAPPE » à 0,7 m au réveil du tour) : impossible de juger si c'est B1 ou leur perception.

---

## 3. CE QUI MARCHE BIEN

- La règle « seul le cerveau tue » est bien codée : corps/jambes ne tuent pas, font tomber ; crâne à stades (`crâne entamé`, `crâne enfoncé` visibles dans `regarder`).
- Le corps d'un joueur mort se relève et l'annonce ; son sac tombe autour de lui et reste récupérable (objets retrouvés avec les mêmes ID).
- Le bruit attire réellement : coup de feu (tout le quartier), vitre, porte ; les zombies s'alertent entre eux et cognent aux portes jusqu'à les défoncer.
- Le trajet `aller` contourne murs et passe par les portes ouvertes ; `prendre`/`fouiller` vont seuls jusqu'à l'objet.
- Le journal de bruits (type, distance, direction) est une bonne idée pour jouer « à l'oreille ».
- Fouille : objets cohérents avec la pièce (couteau dans le placard de cuisine, fusil dans le buffet).
- `fuir`, `accroupi`, nuit, froid : présents et lisibles.

---

## 4. JOURNAL BREF

| Heure | Fait | Résultat |
|---|---|---|
| 14 h 00 | `frapper tete` mains nues sur zombie 0 | Mort n°1 en un tour : 2 entailles + 2 morsures. Zombie laissé « crâne enfoncé », Chloe l'achève à mains nues. |
| 14 h 10-14 h 30 | Retour, pavillon 3 puis 4 : batte (objet 25) | `arracher 30` donne une planche (non équipable). |
| 14 h 33 | `frapper jambes 13` à la batte (ex-Bruno, vif) | **Tué en 4 coups portés** (2 jambes → chute, 2 tête au sol), 0 dégât reçu. |
| 14 h 35-14 h 52 | `attendre 60` près du corps de Chloe | Elle se relève à 2 m : mort n°2 (4 entailles), batte perdue. |
| 15 h 07 | `frapper jambes 14` mains nues | 15 coups portés, zombie seulement « crâne entamé » ; reçu 6 coups : mort n°3. |
| 15 h 23 | Retour à la batte, `prendre` puis `equiper` | Mort n°4 pendant ces deux tours (2 zombies). |
| 15 h 37 | Pavillon 5, `fermer 51` puis `verrouiller` | Zombie déjà sur le seuil : mort n°5. |
| 15 h 57 | Pavillon 2, `frapper tete 17` mains nues, 5 zombies superposés | 0 coup porté, mort n°6. |
| 16 h 18-16 h 28 | Maison 19 : couteau. `ouvrir 190` | 5 zombies superposés derrière ; `frapper tete` : 0 coup, mort n°7. |
| 16 h 40-17 h 10 | Fuite devant 2 vifs puis 4 vifs sur ~250 m ; arrivée Grande Rue | 10 zombies à mes trousses ; `frapper corps 19` : 2 coups portés, mort n°8. |
| 18 h 20 | `aller … accroupi`, aucun zombie en vue | Mort n°9 pendant un tour long (B1). |
| 01 h 58 | Idem de nuit | Mort n°10 (5 zombies). |
| 04 h 14-04 h 29 | Maison 20 de nuit : fusil (1 coup), cartouches, couteau | Recharge : cartouche gaspillée (A1). |
| 06 h 28 | `casser 201`, `enjamber 201` | Aucun zombie attiré à ce moment, aucune coupure. |
| 06 h 53 | `frapper tete 19` au fusil, 6 zombies en approche | Tir 1 sans effet, **tir 2 tue le zombie 19**, puis `arme vide` x3 ; mort n°11. |
| 07 h 24 | `frapper tete 10` mains nues contre 2 vifs | 0 coup porté (B6), 5 reçus, mort n°12. |

Chiffres observés :
- Batte, jambes puis tête au sol : 4 coups portés pour tuer un zombie neuf.
- Mains nues, jambes puis tête : 15 coups portés, zombie encore debout (crâne ≤ 67/100).
- Fusil : 1 tir tête mortel sur 2 tirés, à ~7 m.
- Dégâts reçus : mort après 4 à 6 coups de zombie (un seul zombie : ~8 s) ; avec 5 zombies superposés : mort en moins de 2 s.
- Zombie mort-vivant d'un joueur : se relève ~18 min de jeu (45 s) après la mort, court à peu près à la vitesse d'un joueur essoufflé.
- Porte verrouillée : défoncée par un zombie en moins de 2 tours.

Chiffres lus dans le code, non observés : marteau 3 coups tête, pied-de-biche 2, couteau 1 (planté) ou 5 (si le zombie frappe), poings 13 ; chute après 55 points d'équilibre (batte jambes 42,5 par coup, poings 10,2) ; 3,5 s à terre.

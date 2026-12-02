# Rapport de test — Alice, « la survivante prudente »

Partie à trois (Alice, Bruno, Chloe), de 14 h 00 à 07 h 58 le lendemain (une nuit complète passée), environ 145 ordres occupant un tour. 5 morts pour Alice.

**À lire d'abord — limites de ce test.**
- Plusieurs mécaniques demandées n'ont **pas pu être observées en jeu** : soif et faim (jamais signalées en 16 h de jeu), infection de plaie, fièvre, antibiotiques, attelle sur vraie fracture, froid, effet de la pluie, lampe dans le noir, piles, nourriture avariée, pastilles, bouillir de l'eau du robinet, poids du sac au-delà de 8 kg, course jusqu'à épuisement, chute. Raisons : rythme très lent des besoins, et je suis morte à chaque fois avant de pouvoir suivre une plaie. Pour ces points, ce que j'écris vient de la **lecture du code** et c'est indiqué comme tel.
- **Incident de ma part** : mon premier script d'aide (`j.sh` dans le scratchpad partagé) a été écrasé par une autre session de test. Cinq ou six de mes ordres (`prendre`, `5`, `4`, `6`…) sont partis vers le joueur **David de la partie `partie5`**, qui a donc perdu quelques tours. J'ai ensuite utilisé un fichier à nom unique.
- Deux fois, j'ai interrompu un `jouer.sh` en cours, ce qui a décalé les réponses d'un ordre (voir bug I-7). J'ai resynchronisé à la main.

---

## 1. BUGS

### A. Bugs du jeu

**J-1. On peut « dormir dans un lit » sans y être (confirmé par le code, effet observé indirectement).**
- Ordre : `dormir 165` depuis (111.3, 19.1), le lit étant en (109.8, 17.9). Réponse : `Tu ne dors plus (102 s de sommeil). Tu te réveilles reposé.` Ma position n'a pas changé. Chloe, annoncée « dans le lit 165 », apparaissait `endormi` en (114.3, 19.2), à 4,7 m du lit.
- Attendu : aller au lit, ou refus si trop loin.
- Code : `server.gd:495-506` (`set_asleep`) fait `_beds[peer] = lit_id >= 0` sans vérifier que le lit existe ni la distance. N'importe quel identifiant ≥ 0 donne la récupération « lit » (2 fois plus rapide). Le robot ne marche pas non plus vers le lit (`robot.gd:272-275`).

**J-2. Barricader ne demande ni marteau ni clous.**
- Ordre : `barricader 81`, mains nues, une planche dans le sac. Réponse : `Fait.`, la fenêtre passe à `1 planche(s)`.
- Attendu : impossible sans outil. Code : `server.gd:744-756` ne teste que la planche ; le marteau ne fait que raccourcir le geste (`items.gd:150-156`).

**J-3. Casser une vitre barricadée échoue sans rien dire.**
- Ordre : `casser 83` (vitre intacte, 2 puis 1 planche), deux fois. Réponse : `Fait.`, aucun message, vitre toujours intacte.
- Attendu : un message du type « les planches gênent ». Code : `server.gd:737-738`, `return` muet.

**J-4. Mourir remet le corps à neuf et ne coûte presque rien.**
- Observé : après `revenir`, « Tu te sens bien », sac vide, réapparition en (-52, -1.2). Bruno est mort plus de 10 fois.
- Code : `server.gd:1054-1059` (`corps = Corps.neuf()`). Faim, soif, fatigue, infection disparaissent. Pour une simulation, la mort est un raccourci de soin.

**J-5. Chaque mort de joueur ajoute un zombie, vite.**
- Observé : « Le corps de X se relève » 4 à 18 minutes de jeu après chaque mort. Les ex-joueurs (zombies 13 à 25) ont formé une horde de 5-6 qui a rendu les pavillons puis ma rue impraticables.
- Code : `server.gd:50` (`rise_delay := 45.0` s réelles), `server.gd:1047` : le corps se relève quelle que soit la cause de la mort, morsure ou non.
- C'est sans doute voulu, mais combiné à J-4 la partie s'emballe : plus on meurt, plus on meurt.

**J-6. La mort arrive par les points de vie, pas par les blessures ; cause jamais annoncée.**
- Observé : 4 morts sur 5 en un seul tour, avec 4-5 plaies fraîches. Exemple : `attendre 30` dans la maison 8 → porte 80 défoncée, 4 entailles, `Alice est mort.`
- Code : `zombie.gd:33` (20 points par coup), `zombie.gd:31-32` (un coup toutes les ~1,5 s), `server.gd:22` (100 points). Cinq coups tuent ; à trois zombies, c'est 3 secondes. Les entailles (2 de sang par minute) n'ont aucun rôle dans ces morts. `server.gd:1005` : `_kill` est appelé sans cause, d'où « est mort. » tout court.

**J-7. Messages d'état absurdes une fois mort.**
- Après la mort, `regarder` donne `État : TU ES MORT ; souffle bon ; …` et `sac` donne `Tu tiens à peine debout.`

**J-8. On peut manger et boire au robinet alors que rien ne signale faim ou soif — et l'inverse.**
- `utiliser pain` à 17 h 11 et 04 h 04 : `Tu n'as pas faim.` À 06 h 27 : `Tu manges.`, alors que l'état disait toujours « Tu te sens bien ». Même chose pour `robinet 164` à 04 h 09 (`Tu bois au robinet.`).
- Code : refus au-dessus de 92 (`corps.gd:267, 272`), premier message à 50 (`corps.gd:175, 178`). Entre 92 et 50, aucun ressenti. Pas vraiment un bug, mais le joueur n'a aucun retour pendant des heures.

**J-9. Le commentaire du code contredit les constantes.**
- `corps.gd:14-15` : « boire devient pressant en quelques heures de jeu ». Or `SOIF_VIDE := 9000.0` s réelles (`corps.gd:17`) = 60 heures de jeu, et « Tu as soif » n'arrive qu'à mi-réserve, soit ~30 heures de jeu au repos. Observé : aucune soif signalée en 16 h de jeu.

### B. Bugs et limites de l'interface robot

**I-1. Un ordre long d'un joueur fige les autres (grave en coop).**
- `attendre 300` ou `dormir` font durer le tour 300 s pour tout le monde. Bruno : « je reste figé sans défense (mort 9 fois, souvent comme ça) ». Mon `dormir` par terre a duré 244 s.
- Code : `robot.gd:148`, le tour ne finit que quand tous ont fini ; un robot dont l'ordre est terminé ne fait plus rien.

**I-2. Un ordre n'est jamais interrompu par une attaque.**
- `enjamber 44`, `frapper tete 18`, `attendre 30`, `prendre 18` : morte pendant le tour à chaque fois, sans pouvoir réagir. `attendre` et `prendre` devraient s'arrêter au premier coup reçu ou au premier zombie qui charge. C'est la cause directe de mes 5 morts et la raison pour laquelle je n'ai pu suivre aucune plaie.

**I-3. `Fait.` même quand rien ne s'est fait.**
- `ouvrir 1` → `Fait.` + message `C'est verrouillé.` ; `utiliser bandage` sans plaie → `Fait.` + `Tu n'as aucune plaie à bander.` ; `casser 83` → `Fait.` sans effet ; `fouiller 120` (une table) → `Fait.` sans rien. Code : `robot.gd:427`, `robot.gd:523`.

**I-4. `fouiller` ne dit pas ce qu'on a trouvé.**
- `fouiller 162` → `Fait.` Il faut un `regarder` pour voir 3 objets apparus au sol. Les meubles vides, eux, disent `Il n'y a rien.`

**I-5. `lampe on` sans lampe : réponse fausse et message répété 11 fois.**
- Réponse : `Lampe éteinte.` puis 11 × `Tu n'as pas de lampe qui marche.` Code : `robot.gd:264-267` rappelle `request_torch` à chaque image pendant 0,5 s.

**I-6. `aller abc def` est accepté et envoie en (0, 0).**
- Je suis partie de (-52, -1) vers le centre du village et me suis fait tuer. Attendu : « position invalide ». Code : `float(mots[1])` sans contrôle, branche `aller` de `robot.gd` (~l. 238-240).

**I-7. Réponses décalées d'un ordre si un client s'arrête avant la réponse.**
- Après l'arrêt d'un `jouer.sh`, `revenir` a reçu la réponse de l'ordre précédent, `danser` celle de `revenir`, etc. Il n'y a pas d'identifiant de requête ; `jouer.sh` lit le premier `out` venu.

**I-8. Le journal des bruits est illisible.**
- Jusqu'à 365 lignes `bruit : zombie repos` pour un seul tour. À regrouper (« zombie repos ×365 »). Un coup sur un zombie s'affiche `coup porte`, ce qui prête à confusion.

**I-9. Le robot voit à travers les murs.**
- `feu 28 … à 24.0 m` affiché depuis l'intérieur d'un autre bâtiment ; objets et meubles listés pièce fermée.

**I-10. `sac` cache l'essentiel.**
- Pas de niveau de piles (sauf sous 20 %), pas de nombre d'allumettes restantes, pas de distinction bouteille pleine/entamée. Les points de vie ne se lisent qu'à « Tu tiens à peine debout ».

**I-11. L'horloge avance de façon irrégulière.**
- Un tour vaut de 0 à 14 minutes de jeu selon les ordres des autres (14 h 17 pendant quatre ordres de suite, puis +14 min pour un `fouiller`).

**I-12. Mort, les ordres répondent sans rien expliquer.** `casser 55`, `enjamber 55`, `dormir 999` → `Tu es mort. Ordre possible : revenir`. Correct, mais chaque ordre attend quand même le tour.

---

## 2. MÉCANIQUES PAS ASSEZ POUSSÉES (par importance)

1. **Le corps ne compte pas à l'échelle d'une session.** Observé : 16 h de jeu sans soif ni faim, une nuit sans fatigue ressentie. Code : soif signalée après ~30 h de jeu, faim après ~80 h, fatigue après ~11 h. Les zombies tuent en 3 à 8 s. *Proposition* : soif en 6-8 h de jeu, faim en 12-18 h, ressentis intermédiaires (« bouche sèche », « petit creux ») dès 75 %.
2. **Le combat écrase tout le système de blessures.** 20 points par coup, aucune parade, aucun effet de zone. *Proposition* : dégâts directs faibles ; la mort vient du sang perdu, du choc, de l'infection. Une morsure à la jambe fait boiter, au bras fait lâcher l'arme. Laisser le temps de fuir et de se soigner.
3. **Sommeil trop court et trop facile.** Observé : 102 s au lit ou 244 s par terre → « reposé », aucune différence ressentie, aucun inconfort par terre. Code : une nuit complète = 300 s, soit 2 h de jeu pour 16 h d'éveil (`corps.gd:22-23`). *Proposition* : 6-8 h de jeu, sommeil par terre moins réparateur et qui refroidit, réveil par bruit avec message (`damage_player` réveille sans rien dire, `server.gd:999-1001`).
4. **Le froid ne menace jamais à l'abri.** Observé : nuit entière en intérieur, sous la pluie dehors, sans feu pendant 7 h : rien. Code : nuit 3 °C + 6 °C d'abri = 9 °C, au-dessus du seuil de 8 °C (`server.gd:425-437`, `corps.gd:67`). Fenêtre cassée ou porte défoncée ne changent rien. Pas de vêtements mouillés. *Proposition* : abri percé = moins d'isolation, être trempé persiste après la pluie, saisons.
5. **Feu sans danger ni contrainte.** Observé : feu allumé au milieu d'une pièce avec une allumette et une planche, 600 s, +300 s par planche. Pas de fumée, pas d'incendie, pas de lumière qui attire. Faire bouillir ne demande aucun récipient (code : `server.gd:479-481`, la bouteille devient « eau » d'un coup). *Proposition* : casserole, durée d'ébullition, risque d'incendie en intérieur, lueur visible la nuit.
6. **Eau trop binaire.** Observé : `Tu n'as pas soif` → impossible de trop boire ; une bouteille se boit en entier. Code : robinet 30 % d'intoxication par gorgée, qu'on boive au jet ou en bouteille (`items.gd:27`, `server.gd:567`) ; eau courante 3 jours ; intoxication fixe de 900 s. J'ai bu une fois au robinet sans tomber malade. *Proposition* : gorgées, risque qui croît avec l'âge du monde, eau de pluie moins risquée que l'eau stagnante.
7. **Vitres et fenêtres trop gentilles.** Observé : `casser` à mains nues = entaille 2 fois sur 3 (code : 50 %, `server.gd:740-743`), mais `enjamber` une fenêtre cassée ne coupe jamais (2 essais), aucune chute. *Proposition* : risque de coupure en enjambant sauf si on dégage les éclats ou pose un tissu.
8. **Portes peu solides, verrou inutile contre une horde.** Observé : porte 80 verrouillée défoncée après 5 ou 6 coups en quelques secondes. Code : 100 points, 10 par coup, par zombie (`zombie.gd:34-35`). Le verrou n'ajoute rien, on ne peut pas barricader une porte. *Proposition* : caler ou barricader une porte, meubles à pousser.
9. **Marche trop rapide.** Observé : 42 m en un tour de 12 s en marchant, 70 m en courant, souffle « court » revenu « bon » au tour suivant. Code : marche 3,5 m/s (12,6 km/h), course 6 m/s, 18 s de sprint (`player.gd:9-13`). *Proposition* : marche 1,4-1,8 m/s, récupération du souffle plus lente, pire avec faim, soif ou blessure.
10. **Poids du sac sans effet réaliste.** Code : aucun effet sous 8 kg, plafond à 30 kg, pas de limite (`player.gd:18-19, 327`). Mon sac n'a jamais dépassé 3,9 kg. Une planche pèse 1,5 kg.
11. **Soins instantanés et sans dosage.** Code : un bandage = une plaie, désinfectant consommé par plaie, antibiotiques = une prise qui guérit en 1200 s (`corps.gd:276-309`). Pas de bandage à changer, pas de douleur, pas de garrot pour une morsure qui « saigne beaucoup ».
12. **Nuit peu contraignante.** Observé : vue à 9 m la nuit (22 m avec lampe d'après `robot.gd:581`) ; à l'intérieur sans lumière, on fouille et on lit les meubles comme en plein jour.
13. **Butin posé par terre dans les pavillons.** Les 6 pavillons n'ont aucun meuble, ni lit, ni robinet ; les objets sont au sol. Le bourg (x ≈ 100) a des meubles. Rien n'indique au départ où est le bourg.
14. **Nourriture.** Code : pain périmé en 1,5 jour, fruits 2,5 ; avarié = 70 % d'intoxication et demi-valeur. Pas de cuisson ni d'ouvre-boîte. Non observé en jeu.

---

## 3. CE QUI MARCHE BIEN

- Les messages de soin sans objet sont clairs et l'objet n'est pas consommé : `Tu n'as aucune plaie à bander`, `Tu n'as rien de cassé`, `Tu n'as pas de lampe à recharger`, `Il te faut une planche à brûler`.
- La chaîne allumettes + planche arrachée → feu → `feu ID nourrir` fonctionne et se comprend.
- Le bruit a des conséquences réelles : vitre cassée puis coups de fusil de Bruno ont attiré la horde.
- Les plaies sont décrites par zone, saignement et propreté (« Entaille, bras droit : saigne, sale »).
- Verrouiller, déverrouiller, ouvrir à un coéquipier, poser un objet pour l'autre : tout a marché du premier coup.
- Accroupi (1 m/s), j'ai pu passer à 10 m d'un zombie de profil sans être vue.
- Le tour par tour figé permet bien de réfléchir sans mourir entre deux ordres.

---

## 4. JOURNAL BREF

- **14 h 00** — Départ en (-1.5, 0). Bruno meurt au premier tour à mains nues. Pavillon 1 : bandage, conserve, piles, allumettes. `arracher 13` → planche (sac 0,7 → 2,2 kg). `utiliser allumettes` → « Le feu prend », 598 s.
- **14 h 30** — Pavillon 0 verrouillé : `casser 2` mains nues (pas de coupure), `enjamber 2` (rien). Attelle, conserve, allumettes, bandage.
- **15 h 13** — Pavillon 4 : eau, lampe, désinfectant, piles (sac 3,4 kg). `lampe on` → allumée.
- **15 h 26** — `casser 44` → « Tu t'es ouvert la main sur le verre ». `enjamber 44` → 2 zombies, 2 morsures + 2 entailles, **morte (1)**.
- **15 h 49** — Retour accroupie vers mon sac ; mon ancien corps (zombie 18) est dessus. `frapper tete 18` mains nues → 3 zombies, **morte (2)**.
- **16 h 06** — Poursuivie par 5 zombies, course de 70 m en un tour jusqu'au bourg. Maison 6 avec Chloe : `robinet 124` ×3 → « Tu n'as pas soif ».
- **16 h 30-17 h 06** — Maison 8 : portes verrouillées, frigo et placard → couteau, eau, conserve, pain, biscuits.
- **17 h 11-03 h 55** — Cinq `attendre 300` et un `dormir 165` (102 s). Aucun besoin signalé. Nuit annoncée à 21 h 14, pluie à 03 h 55.
- **04 h 09** — `robinet 164` → « Tu bois au robinet », pas de maladie ensuite. Chloe allume le feu 62 ; `feu 62 nourrir` : 588 → 882 s. `feu 62 bouillir` avec bouteille propre → « Tu n'as pas d'eau du robinet à faire bouillir ».
- **04 h 29-06 h 07** — `dormir` par terre : 244 s, « reposé ». Jour revenu.
- **06 h 27** — `utiliser pain` → « Tu manges ».
- **06 h 49** — `casser 81` mains nues → entaille bras droit. `barricader 81` sans marteau → 1 planche. Entaille laissée sans soin : « saigne, sale » inchangé pendant ~35 min de jeu.
- **07 h 24** — Tirs de Bruno, porte 80 défoncée pendant `attendre 30`, 4 entailles, **morte (3)**.
- **07 h 44** — Retour au premier sac : `prendre 24` réussi, `prendre 18` → 6 zombies, **morte (4)**.
- **07 h 56** — `aller abc def` m'envoie en (0, 0) ; 2 entailles puis **morte (5)** pendant `fuir`. Les deux autres joueurs ne répondaient plus (tours de 90 à 150 s réelles). Fin.

# Tests poussés : cinq IA ont joué ensemble

Cinq IA ont joué à Walker Z comme des joueurs, en texte, par l'interface `tests/robots/`.
Chacune avait un angle et a rendu un rapport. Les cinq rapports complets sont dans `docs/tests-ia/`.

| Partie | Joueur | Angle | Durée en jeu | Morts |
|---|---|---|---|---|
| Jour 1, à trois | Alice | corps, besoins, nuit, sommeil | 14 h → 8 h le lendemain | 5 |
| | Bruno | combat | idem | 12 |
| | Chloe | lieux, portes, fouille, barricades | idem | 2 |
| Jour 5, à deux | David | zombies évolués | 14 h → 22 h 30 | 8 |
| | Emma | infiltration, coop | 14 h → 19 h | 3 |

Environ 600 ordres joués en tout. Le jeu n'a jamais planté.

## Ce que valent ces tests

- Les IA jouent en texte : elles ne jugent ni l'image, ni le son, ni la pression du temps réel.
- **Mon interface de pilotage a tué beaucoup de joueurs à la place du jeu** (voir plus bas).
  Le nombre de morts ne dit donc pas à lui seul que le jeu est trop dur.
- Une partie des constats vient de la lecture du code et non du jeu : les rapports le marquent à chaque fois.
  J'ai revérifié dans le code les points marqués ✔ ci-dessous.
- Jamais testés en jeu, faute d'y survivre : coriace (aucun dans la partie), casqué, claqueur au couteau,
  infection, fièvre, antibiotiques, nourriture avariée, pied-de-biche, usure des armes.

## Bugs du jeu

Classés par gravité. Entre parenthèses : qui l'a vu.

1. ✔ **Le verrou ne sert à rien contre les zombies, et une porte tient 11 secondes.**
   100 points, 10 par coup, un coup toutes les 1,1 s et par zombie : 2 à 3 s face à cinq. (tous)
2. ✔ **Chaque joueur mort se relève en zombie rapide (« vif »), sans plafond.**
   Après 45 s, quelle que soit la cause de la mort. Plus on meurt, plus la horde grossit là où l'on revient. (tous)
3. **Les zombies se superposent.** Cinq zombies au même point dans une embrasure de porte, qui frappent tous :
   une porte ne fait pas goulot. (Bruno)
4. **On fouille un meuble et on ramasse un objet à travers une cloison.**
   Le serveur ne vérifie que la distance. (Chloe, David)
5. **On ne peut pas barricader une porte, et rien ne le dit.** (Emma, Chloe)
6. **Barricader ne demande ni marteau ni clous.** Le marteau ne fait qu'accélérer le geste. (Alice, Emma, Chloe)
7. ✔ **La lampe allumée se voit à 32 m, même en plein jour, même accroupi.** (Emma)
8. ✔ **Recharger un fusil à moitié plein mange les deux cartouches** pour n'en charger qu'une.
   Or le fusil se trouve toujours avec un coup dedans. (Bruno)
9. ✔ **« Dormir dans un lit » marche sans être près du lit** : n'importe quel numéro de lit donne le bon sommeil. (Alice, Chloe)
10. **On peut réapparaître déjà mordu** : un zombie qui finissait son coup sur le cadavre blesse le nouveau personnage. (David, vu une fois)
11. ✔ **Le claqueur meurt d'un coup de fusil à la tête**, contre la règle « couteau par derrière seulement ». (David, lu dans le code)
12. ✔ **Le couteau tue d'un coup, de face, tout zombie ordinaire qui n'est pas en train de frapper.**
    Il devient la meilleure arme du jeu. Et pour le claqueur, « par derrière » suffit, la discrétion n'est pas exigée. (David, Bruno, lu dans le code)
13. **Pas de collision entre survivants** : deux joueurs au même point. (Emma, David, Chloe)
14. **La voix ne fait aucun bruit pour les zombies** et porte à l'infini. (Emma, David)
15. **Zone jouable plus petite que le terrain**, et point de réapparition à 8 m d'une arrivée de vague. (Chloe, David)
16. Détails : « Alice est mort », cause de la mort jamais dite, casser une vitre planchée échoue sans message,
    un mort « tient à peine debout », durée du feu figée à l'affichage.

## Mécaniques pas assez poussées

### 1. Le combat écrase tout le reste
Un zombie enlève 20 points sur 100 par coup, toutes les 1,5 s environ, quelle que soit la zone touchée.
Un seul zombie tue en 8 s, quatre en 2 s. Résultat : en 30 morts, **aucune** par hémorragie, infection ou fièvre.
Tout le système de blessures, de soins et de maladie n'a jamais eu le temps de servir.

Propositions des testeurs : coups directs moins lourds, la mort venant du sang perdu et de l'infection ;
morsure rare et grave, griffure fréquente et légère ; pouvoir repousser un zombie, se dégager d'une saisie ;
jambe blessée qui fait boiter.

### 2. Le corps ne compte pas à l'échelle d'une soirée
✔ La soif ne se signale qu'après une trentaine d'heures de jeu, la faim après environ quatre-vingts.
En 16 h de jeu, personne n'a eu faim ni soif. À l'inverse, 100 à 250 s de sommeil suffisent à être reposé,
et dormir par terre vaut un lit. Une nuit entière à l'abri sans feu ne donne jamais froid (9 °C dedans, seuil à 8).

Propositions : soif en 6 à 8 h de jeu, faim en 12 à 18 h, sensations intermédiaires (« bouche sèche ») ;
sommeil de 6 à 8 h de jeu ; abri percé (vitre cassée, porte défoncée) qui isole moins ; vêtements mouillés.

### 3. Aucune base ne tient
Porte trop fragile, verrou sans effet, pas de planche ni de meuble contre une porte.
Les zombies ne s'attaquent qu'aux portes : les planches aux fenêtres ne sont jamais mises à l'épreuve.

Propositions : porte bien plus solide, verrou qui compte, nombre de zombies qui cognent à la fois limité,
planches et meubles sur les portes, marteau et clous obligatoires et bruyants,
zombies qui brisent les vitres et arrachent les planches, tenir une porte à deux.

### 4. Les zombies : tout ou rien
Invisible à 13 m, repéré à 12 m, et aussitôt tout le groupe connaît la position exacte du joueur
(le cri de ralliement transmet la position du joueur, pas celle du cri). Ils vont par paquets de 5 à 10,
jamais seuls. Mémoire de 6 s : ils abandonnent très vite. Accroupi, on est totalement inaudible.
C'est la vue qui tue, pas le bruit.

Propositions : soupçon progressif puis recherche de 30 à 60 s ; ralliement « il y a du bruit par là » ;
groupes de 2 à 4 et traînards isolés ; diversion (jeter un objet) ; zombies qui se gênent dans les passages.

### 5. La mort est une spirale, et un raccourci
On revient mains vides, toujours au même point, loin de tout, le sac sous la horde, et l'ancien corps
devient un zombie rapide. En même temps la mort remet le corps à neuf : faim, soif, infection effacées.

Propositions : ne se relever que si on a été mordu, et en rôdeur lent ; pouvoir achever un corps avant qu'il se relève ;
plafond ; point de retour variable et à l'abri ; un état « à terre » où le coéquipier peut encore sauver.

### 6. La coopération n'a presque pas de mécanique
Pas de soin sur l'autre, pas de don direct (poser puis ramasser), pas de réveil volontaire,
pas de repère pour se retrouver (ni carte, ni nom de rue), la voix sans portée ni bruit.

### 7. Jambes et corps du zombie : aucun dégât durable
Les coups au corps et aux jambes ne remplissent qu'une jauge d'équilibre : le zombie tombe 3,5 s et se relève intact.
Pas de jambe cassée, pas de zombie qui rampe. Et à terre, tout coup compte « tête » avec un bonus :
faucher puis achever est toujours le meilleur choix (batte : 4 coups, sans risque).

### 8. Divers
- ✔ Marche à 3,5 m/s (12,6 km/h, un footing) : on distance un rôdeur en marchant.
- Enjamber une vitre cassée ne coupe jamais.
- Fouille : 2 s par meuble, tout tombe par terre d'un coup, sans bruit.
- Feu : s'allume au milieu d'une pièce, sans fumée, sans risque, sans lueur qui attire ; bouillir sans récipient.
- Un flacon de désinfectant ne sert que pour une plaie.
- Poids du sac : aucun effet sous 8 kg, jamais atteint en pratique.
- Les six pavillons de départ n'ont ni meuble, ni lit, ni robinet ; rien n'indique que le bourg existe à 100 m.
- Armes trop rares pour une partie lancée au jour 5 : un seul fusil, moins de cartouches garanties qu'il n'en faut pour deux coriaces.
- Les zombies ne s'intéressent pas aux cadavres.
- On reconnaît mal les types : le « vif » n'a aucun signe distinctif.

## Ce qui marche bien

- La règle « seul le cerveau tue » tient, avec les stades visibles du crâne.
- Le bruit a de vraies conséquences : vitre, porte claquée, coup de feu qui ameute tout le quartier.
- Portes qui grincent, cognent, cèdent ; planches qui bouchent réellement la vue.
- Blessures localisées et lisibles ; froid dehors la nuit ; chaîne allumettes + planche → feu.
- Deux joueurs sur le même objet, la même porte, le même meuble au même tour : arbitré proprement, sans doublon.
- Le sac qui reste au sol à la mort et que l'autre peut reprendre.
- Les ordres absurdes n'ont jamais fait planter le jeu.

## Les défauts de mon interface de pilotage

À corriger avant une deuxième série de tests, sinon les mêmes angles morts reviendront.

1. **Le tour dure aussi longtemps que l'ordre le plus long.** Quand une IA dort ou attend 300 s,
   les autres restent figées sans défense pendant tout ce temps. Cause directe de nombreuses morts.
2. **Un ordre n'est jamais interrompu** par une attaque ou une alerte.
3. **Le personnage se relève dès qu'un déplacement accroupi se termine**, et les gestes automatiques se font debout :
   toute approche furtive (donc le claqueur au couteau) était impossible.
4. **« Fait. » même quand le jeu a refusé l'action.**
5. `frapper` trop maladroit en mêlée (avance dans la portée du zombie, ne recule jamais, ne dit pas si le coup a touché).
6. Le robot « entend » tout à 45 m à travers les murs et « voit » les meubles derrière les cloisons.
7. `aller abc def` part vers (0, 0) ; réponses décalées si un ordre est interrompu ; `revenir` absent de l'aide.

Incident pendant le test : Alice a envoyé par erreur cinq ou six ordres au joueur David de l'autre partie.

## Ce qui a été corrigé depuis

### Dans le jeu

| Avant | Maintenant |
|---|---|
| Le verrou ne changeait rien, une porte tenait 11 s | Verrouillée, une porte encaisse trois fois mieux ; au plus deux zombies y cognent vraiment à la fois |
| Impossible de barricader une porte | Jusqu'à trois planches sur une porte fermée : elles encaissent avant elle, et il faut les arracher pour l'ouvrir. Dedans, marteau en main, la touche F cloue au lieu de verrouiller |
| Barricader sans outil | Il faut une planche **et** un marteau (portes et fenêtres) |
| Chaque mort se relevait en zombie rapide après 45 s, sans limite | Il se relève après deux minutes et demie (une heure de jeu), en rôdeur lent, et jamais au-delà du plafond de zombies du village |
| Cinq zombies au même point | Ils se repoussent : deux zombies ne tiennent plus au même endroit |
| Un zombie qui te voit donnait ta position exacte à tout le groupe | Son cri attire les autres vers **lui** ; à eux de te voir ensuite |
| Fouiller et ramasser à travers une cloison | Refusé : « Tu n'arrives pas jusque-là. » |
| Lampe visible à 32 m même en plein jour | Seulement la nuit |
| Recharger mangeait deux cartouches pour une | On ne glisse que ce qui manque, le reste demeure dans le sac |
| « Dormir dans un lit » sans être près du lit | Il faut être au lit pour le sommeil de lit |
| On pouvait réapparaître déjà mordu | Corrigé |
| Enjamber une vitre cassée sans risque | Une fois sur trois, on s'entaille la jambe sur les éclats |
| Aucune soif en 16 h de jeu | « Bouche sèche » vers 8 h de jeu au repos, « soif » vers 16 h ; « petit creux » vers 20 h, « faim » vers 40 h — plus vite en courant |
| Un coup de zombie : 20 points | 15 : sept coups au lieu de cinq, le temps de rompre |
| Une vague arrivait à 8 m du point de retour des joueurs | Déplacée au nord-ouest |
| « Alice est mort. », « Le corps de Alice » | « Alice n'a pas survécu. », « Le corps d'Alice » ; casser une vitre planchée dit pourquoi ça échoue |

### Laissé tel quel, exprès

- **Le couteau qui tue d'un coup de face** et **le claqueur qui meurt d'un coup de fusil à la tête** : c'est ce qu'on avait décidé à l'étape 4. À rediscuter si tu veux durcir.
- **La durée du sommeil** (quelques minutes réelles pour une nuit) : dormir six heures de jeu, c'est vingt minutes d'écran noir à plusieurs.
- **La vitesse de marche**, les collisions entre joueurs, la voix : choix de confort de jeu.
- Soins sur un coéquipier, don direct, état « à terre », jambes cassées des zombies, zombies qui attaquent les fenêtres : ce sont de vraies nouvelles mécaniques, pas des corrections. À planifier.

### Dans l'interface de pilotage

Le monde ne tourne plus quand un joueur est sans ordre ; un ordre s'interrompt si on est blessé ou chargé ;
la posture accroupie tient ; les réponses disent ce que le jeu a vraiment fait ; `frapper` compte les coups,
recule quand le zombie arme et rompt quand on encaisse trop ; l'ouïe du robot est ramenée à des distances plausibles ;
chaque demande porte un jeton pour qu'une réponse en retard ne soit pas prise pour une autre.

## Deuxième passage : deux IA ont vérifié les corrections

Partie lancée au jour 3, chaque survivant avec une batte et un couteau. Rapports : `docs/tests-ia/verif-Fanny.md` et `verif-Gael.md`.

| Point | Résultat en jeu |
|---|---|
| Combat | 12 zombies tués pour 2 morts (Gael), contre 2 tués pour 12 morts au premier passage |
| Mort au 7ᵉ coup de zombie | Confirmé deux fois |
| Rompre et se soigner | Possible face à deux zombies ; pas face à trois ou plus |
| Zombies superposés | Plus jamais : 0,6 à 1 m d'écart dans tous les groupes observés |
| Casqué | Le casque saute au 3ᵉ coup de batte ; le couteau de face ripe |
| Recharge du fusil | Une seule cartouche consommée, l'autre reste dans le sac |
| Barricader une porte | Refus sans marteau ; avec, la porte ne s'ouvre plus tant qu'on n'a pas arraché la planche |
| Fouille à travers une cloison | Refusée dans deux maisons, mais encore possible sur un buffet collé au mur : corrigé ensuite, revérifié à la main |
| Corps qui se relève | Environ une heure de jeu après la mort |
| Soif | « Bouche sèche » après un peu plus de 8 h de jeu au repos |
| Coupure en enjambant | Jamais vue par Fanny en 11 passages ; revérifiée à la main ensuite : 5 coupures en 14 passages, hôte et invité |

Pas vérifié en jeu, même au deuxième passage : le claqueur (aucun croisé), le coriace, la tenue d'une porte
verrouillée sous un assaut prolongé (les zombies sont repartis avant), la lampe (aucune trouvée),
les planches sur une porte **à l'image** (je ne les ai pas regardées en capture).

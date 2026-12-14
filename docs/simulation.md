# Walker Z — la simulation d'épidémie

*État du jeu au 13 décembre 2026. Ce document dit ce que le jeu simule, comment on y joue, ce qui a été vérifié et ce qui ne l'a pas été. La dernière partie contient les recettes : ne pas la lire si tu veux les découvrir en jouant.*

| | |
|---|---|
| ![La fiche de personnage](simulation/fiche.jpg) | ![Le sac et l'établi](simulation/inventaire.jpg) |
| ![Des voisins, chez eux](simulation/habitant.jpg) | ![La rue, le soir de l'annonce](simulation/panique.jpg) |
| ![Une rue de Saint-Aurèle](simulation/ville.jpg) | ![Une maison à plusieurs pièces](simulation/ville_interieur.jpg) |
| ![Sarcy](simulation/ville_sarcy.jpg) | ![Une pharmacie](simulation/ville_pharmacie.jpg) |
| ![Le sous-bois](simulation/foret-sous-bois.jpg) | ![La rivière](simulation/foret-riviere.jpg) |

*Images calculées sans carte graphique, en rendu logiciel.*

## Le déroulé d'une partie

| Moment | Ce qui se passe |
|---|---|
| **Jour 1, 7 h** | Une journée ordinaire au lotissement des Tilleuls. Les habitants sortent, l'épicerie vend (on paie avec l'argent du métier), l'eau et le courant marchent. Une partie des habitants est déjà malade sans le savoir : c'est dans l'eau du robinet. |
| **Jour 1, dans la journée** | La radio parle de fièvres, puis d'agressions à l'hôpital. |
| **Jour 1, 18 h** | La sirène, puis l'annonce. Les magasins ne vendent plus : on se sert. Les gens fuient par la route, se barricadent ou pillent. Les malades meurent dans la soirée et la nuit, et se relèvent. |
| **Jour 2, midi** | Le bombardement, une heure et demie : maisons et magasins tombent en ruine, ce qu'ils contenaient est en grande partie perdu. Plus d'eau, plus de courant. |
| **Ensuite** | La survie. Le carnet du Dr Aubrac (une photocopie traîne au lotissement et à l'hôpital) dit quoi réunir : des échantillons à l'hôpital de Sarcy, un réactif à l'usine de Brémont, une centrifugeuse à la caserne de Valdor, ses notes à l'université de Saint-Aurèle. Tout se rassemble à la station des eaux, à l'est des Tilleuls : il faut de l'essence pour le générateur, fabriquer le remède, le verser dans la cuve. Après ça, plus aucun mort ne se relève. |

Une heure de jeu dure deux minutes ; une journée, quarante-huit. Dormir fait passer le temps douze fois plus vite, à condition que tous les joueurs dorment.

La vallée fait un peu plus de deux kilomètres de long et 240 mètres de large, le long d'une seule route : Sarcy, Brémont, les Tilleuls, la station, Saint-Aurèle, Valdor. Une carte routière traîne dans la maison de départ.

**Les villes.** Chacune a sa grand-rue, ses rues arrière et transversales, ses trottoirs, ses jardins clos, ses voitures garées et ses épaves en travers. Sarcy vit autour de l'hôpital (pharmacie, école), Brémont autour de l'usine (maisons ouvrières, entrepôts, quincaillerie), Saint-Aurèle autour de l'université (immeubles bas, supérette), Valdor autour de la caserne (mairie, police, station-service). Vingt genres de bâtiments, chacun avec son butin logique ; les maisons ont plusieurs pièces et ce qu'on y trouve dépend de la pièce. 146 bâtiments et environ 340 habitants en tout.

**La forêt et la rivière.** Entre les lieux, la forêt : chênes, hêtres, bouleaux, châtaigniers, épicéas, pins, rochers et souches. Les troncs arrêtent, le couvert cache (les morts y voient moitié moins loin), il y fait plus sombre et les pas dans les feuilles s'entendent davantage. Deux sentiers la traversent. Au sud coule la rivière, qu'on passe à pied, plus vite aux gués : on y boit et on y remplit ses bouteilles, à ses risques tant que l'eau n'a pas bouilli. On y ramasse du bois mort, des mûres, des noisettes, des châtaignes, du plantain et deux champignons dont un rend malade ; un livre du jeu dit lequel. Tout repousse en un à quatre jours.

## Ce que le jeu simule

- **Le corps.** Faim, soif, fatigue, température (air, pluie, vêtements, abri, feu), saignement, morsure qui s'infecte ou non, intoxication (eau douteuse, viande crue, nourriture avariée), rhume. Rien n'est chiffré à l'écran : le jeu dit « Tu as soif », « Tu grelottes », « La plaie est chaude et te lance ». Un thermomètre, ou le trait Secouriste, donne des mots plus précis.
- **La morsure.** Elle ne condamne pas à coup sûr. Désinfecter tôt réduit beaucoup le risque. Si l'infection prend, les antibiotiques la ralentissent sans la guérir ; seul le remède guérit. Un joueur qui meurt laisse un corps qui se relève.
- **L'eau.** Le robinet contamine tant qu'il coule. L'eau de pluie et de rivière se boit bouillie.
- **Le bruit et la vue.** Courir, frapper, scier, clouer, tousser, un chien qui aboie : tout s'entend de plus ou moins loin. La nuit et dans le brouillard les morts voient moins loin, mais une lampe allumée se voit de très loin. S'accroupir rend discret.
- **Les portes.** On les ferme, les morts les enfoncent, des planches clouées les font tenir plus longtemps.
- **Les habitants.** Chacun a une maison, un état de santé et un comportement. Ils ne prennent corps que près des joueurs ; le reste est calculé comme des données, pour que toute la vallée vive.
- **Les animaux.** Un chien ou un chat choisi à la création. Il a faim (croquettes, viande), il a peur des morts qu'il sent avant toi, il fait du bruit quand il a peur ou faim, et il part s'il n'est pas nourri.
- **Les objets.** Nourriture qui se gâte, quantités (gorgées, parts, allumettes), armes qui s'usent et cassent, pile de lampe qui se vide, torche qui se consume.
- **Ce qu'on porte.** On ne range que dans ce qu'on a sur soi : les deux poches du pantalon, celles de la veste, les compartiments d'un sac. Sans sac, il reste deux mains et ses poches. Cinq modèles de sacs traînent dans la vallée (banane, sac d'écolier, sac de sport, sac de randonnée, sac militaire à la caserne), chacun avec ses compartiments. Les objets longs (batte, hache, planche, lance) se tiennent en main, se glissent sous les sangles d'un grand sac, ou, pour les plus courts, dans un sac de sport. Un sac posé garde ce qu'il contient : un autre peut le reprendre tel quel. Retirer sa veste emporte ce qu'elle a dans les poches. À la mort, le sac tombe plein.
- **Le poids.** Chaque objet pèse son poids, une bouteille s'allège à mesure qu'on la boit. Ce qu'on porte ralentit et coupe le souffle peu à peu, sans jamais bloquer net ; un bon sac à dos soulage, ce qu'on tient à bout de bras pèse davantage. Le jeu le dit en mots (« Ton sac te scie les épaules »), l'infobulle d'un objet aussi (« léger », « lourd »).
- **La météo.** Clair, couvert, pluie, brouillard : elle change la température, la visibilité, le bruit des pas et remplit les collecteurs.

## Le personnage

Dans le menu, **Personnage** ouvre la fiche : un métier (objets et argent de départ, un savoir-faire), des traits qui coûtent des points, des défauts qui en rendent (quatre au plus), un animal. Tout a un effet en jeu.

## Fabriquer

`Tab` ouvre l'inventaire (mains, vêtements, poches, sacs) et l'établi. Chaque joueur trouve son sac d'écolier par terre chez lui, avec dedans ce que son métier lui donne et qui ne tient pas dans ses poches : il s'enfile en le ramassant. Clic droit sur un objet : « Poser sur l'établi ». Quand ce qui est posé permet quelque chose, on fait le geste à la souris dans le cadre, bouton gauche enfoncé :

| Geste | Mouvement |
|---|---|
| Tourner | des cercles |
| Frotter | des va-et-vient |
| Frapper | des coups secs et courts |
| Tailler | de longs traits |

Le jeu ne dit jamais quelle recette existe ni quel geste faire. Tout est faisable dès la première minute si on sait quoi poser et quoi faire ; les livres trouvés dans les maisons l'expliquent avec des mots de tous les jours. Certaines choses se font près d'un feu, d'une porte, à l'abri, ou avec du courant.

## Touches

| Touche | Effet |
|---|---|
| ZQSD / flèches | Marcher |
| Maj | Courir (le souffle s'épuise) |
| Espace | Sauter |
| Ctrl | S'accroupir |
| Clic gauche | Frapper |
| E | Agir : ramasser, ouvrir, dormir, boire au robinet, parler |
| F | L'autre action : remplir une bouteille, dire à son animal de rester |
| Tab | Poches, sacs et établi (glisser d'une poche à l'autre, R : pivoter, clic droit : actions) |
| F4 | Lampe (il faut l'avoir en main, avec une pile) |
| F2, F3 | Lumière forcée, qualité d'image |

## Ce qui a été vérifié, et comment

Sans écran, sur la machine du cloud :

- **Tests unitaires** (`tests/unit.gd`, plus de 140 000 vérifications) : horloge, calendrier de l'épidémie, traits, corps, gestes, recettes, objets, poches et sacs, poids, reprise d'une ancienne sauvegarde, plan du monde, chemins, population.
- **Douze scénarios joués à la place du joueur** (`tests/lancer-tests.sh`) : objets et inventaire à poches (sac posé puis repris avec son contenu), fabrication par gestes, partie à deux et retour après relance, demandes d'un joueur qui a rejoint (porte, robinet, lit), combat, mort et corps qui se relève, poursuite à travers une porte, corps (soif, robinet, sommeil, morsure, visée), animal, journée complète de la vie normale au bombardement, remède de bout en bout.

Le douzième scénario se passe en forêt : troncs qui arrêtent, cueillette, champignon qui rend malade, bouteille remplie à la rivière, mort qui ne voit pas un joueur immobile sous les arbres.

Avec écran, en rendu logiciel : des images fixes de la maison, des rues des quatre villes, d'intérieurs, de la forêt, de la rivière, de l'inventaire et de la fiche de personnage.

## Ce qui n'a pas été vérifié

- **La fluidité avec le nouveau décor** : les villes ajoutent environ 1,1 million de triangles et la forêt 132 000 arbres et plantes. Jamais essayé sur une carte graphique.
- **La forêt et la cueillette vues par un joueur qui a rejoint** la partie.
- **Aucune partie n'a été jouée à la main.** Le dosage (vitesse de la faim, nombre de zombies, durée des trajets, prix) est réglé au jugé.
- **Le son** : trente-cinq sons fabriqués par le code se jouent sans erreur, mais personne ne les a entendus.
- **La fluidité** avec soixante-dix personnages à l'écran et un monde de deux kilomètres.
- **Les gestes à la vraie souris** : le reconnaisseur est testé avec des trajectoires calculées, pas avec une main.
- **Une partie à plusieurs à l'écran** : seulement deux joueurs sans fenêtre.
- **Le lanceur de tests Windows** (`tests\lancer-tests.ps1`) a été réécrit sans pouvoir être lancé.

## Défauts connus

- Les sauvegardes d'avant le 14 décembre 2026 ne sont plus compatibles (les bâtiments des villes ont changé de numéro).
- Immeubles : seul le rez-de-chaussée se visite. Les lampadaires n'éclairent pas.
- La nuit en forêt est presque noire ; de près, les fougères sont des étoiles plates.
- Pour boire à la rivière il faut viser l'eau de près, donc regarder vers le bas depuis la berge.
- Une arme ramassée la main droite prise part en poche ou en main gauche, où elle ne frappe pas.
- Les ruines sont des tas sommaires.
- Les habitants n'ont ni voix ni conversation : ils disent une phrase quand on leur parle.
- On ne peut pas grimper, nager, ni conduire : tout le voyage se fait à pied.
- Les autres joueurs ne voient pas ta lampe, ni ton sac sur ton dos.
- Les capacités des sacs et le seuil d'encombrement sont réglés au jugé ; rien n'oblige à tenir un objet lourd à deux mains.

## Recettes (ne pas lire pour garder la découverte)

| Résultat | Sur l'établi | Outil | Geste | Condition |
|---|---|---|---|---|
| Conserve ouverte | conserve | ouvre-boîte | tourner | |
| Conserve ouverte | conserve | couteau | frapper | risque de coupure, bruit |
| Conserve ouverte | conserve | rien | frotter longtemps | bruit |
| Lance | bâton | lame | tailler | |
| Lance à lame | bâton, couteau | corde ou ruban adhésif | tourner | |
| Batte cloutée | batte, 6 clous | marteau | frapper | bruit |
| Bandes | tissu | lame (ou à la main, plus long) | tailler | |
| Tissu | pull | lame | tailler | |
| Bâtons | planche | scie (frotter) ou lame (tailler) | | |
| Torche | bâton, tissu, alcool | | tourner | |
| Feu | 2 planches, ou 2 bâtons, ou planche + livre | allumettes ou briquet | frotter | à l'abri |
| Eau sûre | casserole d'eau | | tourner | près d'un feu |
| Viande cuite, riz cuit | viande ; riz + casserole d'eau | | tourner | près d'un feu |
| Collecteur de pluie | bâche, seau | corde ou ruban adhésif | tourner | |
| Porte barricadée | planche, 3 clous | marteau | frapper | près d'une porte, bruit |
| Alarme | 2 boîtes vides | corde ou ruban adhésif | tourner | |
| Lampe rechargée | lampe, piles | | tourner | |
| Remède | échantillon, réactif | notes, centrifugeuse | tourner longtemps | à la station, générateur en marche |

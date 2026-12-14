# Walker Z — la simulation d'épidémie

*État du jeu au 14 décembre 2026. Ce document dit ce que le jeu simule, comment on y joue, ce qui a été vérifié et ce qui ne l'a pas été. La dernière partie contient les recettes : ne pas la lire si tu veux les découvrir en jouant.*

| | |
|---|---|
| ![La fiche de personnage](simulation/fiche.jpg) | ![Le sac et l'établi](simulation/inventaire.jpg) |
| ![Des voisins, chez eux](simulation/habitant.jpg) | ![La rue, le soir de l'annonce](simulation/panique.jpg) |
| ![Une rue de Saint-Aurèle](simulation/ville.jpg) | ![Une maison à plusieurs pièces](simulation/ville_interieur.jpg) |
| ![Sarcy](simulation/ville_sarcy.jpg) | ![Une pharmacie](simulation/ville_pharmacie.jpg) |
| ![Le sous-bois](simulation/foret-sous-bois.jpg) | ![La rivière](simulation/foret-riviere.jpg) |
| ![Un placard ouvert](simulation/fouille.jpg) | ![Le panneau de santé](simulation/sante.jpg) |
| ![Un groupe de morts](simulation/horde.jpg) | ![Une fenêtre brisée, une autre barricadée](simulation/fenetre.jpg) |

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

- **Le corps.** Faim, soif, fatigue, température (air, pluie, vêtements, abri, feu), blessures, intoxication (eau douteuse, viande crue, nourriture avariée), rhume. Rien n'est chiffré à l'écran : le jeu dit « Tu as soif », « Tu grelottes », « La plaie est chaude et te lance ». Un thermomètre, ou le trait Secouriste, donne des mots plus précis.
- **La morsure.** Elle ne condamne pas à coup sûr. Désinfecter tôt réduit beaucoup le risque. Si l'infection prend, les antibiotiques la ralentissent sans la guérir ; seul le remède guérit. Un joueur qui meurt laisse un corps qui se relève.
- **Les blessures.** Onze parties du corps (tête, cou, torse, bras, mains, jambes, pieds) et dix genres de blessure : égratignure, griffure, coupure, lacération, morsure, éclat de verre, brûlure, contusion, entorse, fracture. Chacune saigne, fait mal et guérit à son rythme, d'un jour pour une égratignure à dix pour une fracture. Une jambe blessée fait boiter et empêche de courir ; un bras blessé affaiblit les coups, allonge les gestes de fabrication et réduit ce qu'on porte ; la douleur fatigue et gâche le sommeil.
- **Les soins.** Nettoyer (désinfectant, alcool, à défaut de l'eau propre), panser (bandage, bandes de tissu, plantain), recoudre une plaie profonde au fil, poser une attelle sur une fracture ou une entorse, prendre un antidouleur. Un pansement se salit en moins d'un jour : il faut le changer, et faire bouillir les bandes sales avant de les reposer. Une plaie sale s'infecte, donne de la fièvre et peut tuer ; les antibiotiques guérissent cette infection-là, pas celle des morts. On soigne mieux un autre que soi-même. Tout se lit et se fait dans l'onglet Santé de l'inventaire, sur une silhouette, en mots.
- **Les vêtements protègent.** Blouson de cuir, gants, jean épais, bottes, casque, et un peu la veste, le pull et le bonnet : un coup arrêté ne laisse qu'un bleu, et le vêtement s'abîme.
- **L'eau.** Le robinet contamine tant qu'il coule. L'eau de pluie et de rivière se boit bouillie.
- **Le bruit et la vue.** Courir, frapper, scier, clouer, tousser, un chien qui aboie : tout s'entend de plus ou moins loin. La nuit et dans le brouillard les morts voient moins loin, mais une lampe allumée se voit de très loin. S'accroupir rend discret.
- **Les morts.** Ils ne se ressemblent pas : la plupart traînent, quelques-uns sont vifs les premières heures, d'autres rampent ; plus ou moins solides, plus ou moins sourds. Ils se dégradent en quatre jours (plus lents, sens émoussés, plus fragiles). Un coup à la tête vaut presque deux coups au torse ; les coups aux jambes finissent par le faire ramper ; abattu autrement qu'à la tête, il peut n'être que sonné et se relever. Les corps restent au sol.
- **Les groupes.** Un mort qui s'excite entraîne ses voisins. Sans proie, ils se resserrent et dérivent le long de la route. Un grand bruit (explosion, générateur, vitre, cri, chien) les déplace de loin, même là où aucun joueur ne regarde. Un mort qui a perdu sa proie va là où il l'a vue en dernier, puis cherche. À plusieurs, ils enfoncent une porte plus vite.
- **Les portes.** On les ferme, les morts les enfoncent, des planches clouées les font tenir plus longtemps.
- **Les fenêtres.** 539 vraies fenêtres, les mêmes chez tous. On voit à travers, les morts aussi. On les ouvre de l'intérieur, on les brise (ça s'entend à trente mètres), on les enjambe lentement ; passer sans dégager le verre entaille le plus souvent. Les morts cognent à la vitre derrière laquelle ils ont vu quelqu'un, la brisent et passent. On les barricade comme une porte, jusqu'à trois planches, qui bouchent aussi la vue. Un rideau se tire.
- **Les meubles.** Le butin est rangé là où il serait : nourriture au placard et au frigo, linge dans l'armoire, petits objets dans le chevet, outils à l'atelier ; un peu reste à vue. Fouiller prend du temps (le contenu se découvre objet par objet, plus lentement dans le noir) et fait du bruit. On peut y ranger ses affaires. Il faut rester devant : en s'éloignant, le meuble se referme. Les pillards se servent aussi dans les meubles, et une bombe détruit l'essentiel de ce qu'ils contiennent. En magasin, avant l'annonce, ce qui est en rayon se paie.
- **Le froid.** Tant qu'il y a du courant, le frigo garde la nourriture six fois plus longtemps et le congélateur quarante fois. Sans courant, porte fermée, elle s'y gâte un peu plus vite qu'à l'air.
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
| Clic gauche | Frapper (viser haut touche la tête ; un mort à terre se frappe en visant vers le bas) |
| E | Agir : ramasser, ouvrir, fouiller un meuble, ouvrir une fenêtre ou en dégager le verre, dormir, boire au robinet, parler |
| F | L'autre action : remplir une bouteille, dire à son animal de rester, enjamber une fenêtre ouverte ou brisée, tirer le rideau |
| Tab | Poches, sacs, établi et onglet Santé (glisser d'une poche à l'autre ou un soin sur une partie du corps, R : pivoter, clic droit : actions) |
| F4 | Lampe (il faut l'avoir en main, avec une pile) |
| F2, F3 | Lumière forcée, qualité d'image |

## Ce qui a été vérifié, et comment

Sans écran, sur la machine du cloud :

- **Tests unitaires** (`tests/unit.gd`, plus de 156 000 vérifications) : horloge, calendrier de l'épidémie, traits, corps, blessures et soins, gestes, recettes, objets, poches et sacs, poids, meubles et froid, reprise d'une ancienne sauvegarde, plan du monde, fenêtres, chemins, population, variétés de morts.
- **Douze scénarios joués à la place du joueur** (`tests/lancer-tests.sh`) : objets et inventaire à poches (sac posé puis repris avec son contenu), fabrication par gestes, partie à deux et retour après relance, demandes d'un joueur qui a rejoint (porte, robinet, lit), combat, mort et corps qui se relève, poursuite à travers une porte, corps (soif, robinet, sommeil, morsure, visée), animal, journée complète de la vie normale au bombardement, remède de bout en bout.

Le douzième scénario se passe en forêt : troncs qui arrêtent, cueillette, champignon qui rend malade, bouteille remplie à la rivière, mort qui ne voit pas un joueur immobile sous les arbres.

Dix étapes de plus depuis le 14 décembre : fouiller un placard et un frigo (révélation progressive, courant coupé, épicerie, pillards, bombe), seul puis à deux, et après relance de l'hôte ; se faire mordre au bras par un vrai mort, nettoyer, panser, changer le pansement, fabriquer et poser une attelle, boiter ; un joueur infirmier qui en soigne un autre ; un groupe attiré par un bruit, le dernier endroit connu, tête contre corps, un rampant ; ouvrir, briser, enjamber et barricader une fenêtre, un mort qui entre par là, l'état des fenêtres gardé après relance et reçu par un joueur qui rejoint.

La série entière (tests unitaires et vingt-deux étapes) est passée sans échec le 14 décembre 2026, une fois. Les scénarios de combat se jouent en temps réel : pendant le travail, sur une machine chargée, « mort » et « blessures » ont chacun échoué une fois puis repassé seuls.

Avec écran, en rendu logiciel : des images fixes de la maison, des rues des quatre villes, d'intérieurs, de la forêt, de la rivière, de l'inventaire et de la fiche de personnage.

## Ce qui n'a pas été vérifié

- **La fluidité avec le nouveau décor** : les villes ajoutent environ 1,1 million de triangles et la forêt 132 000 arbres et plantes. Jamais essayé sur une carte graphique.
- **La forêt et la cueillette vues par un joueur qui a rejoint** la partie.
- **Aucune partie n'a été jouée à la main.** Le dosage (vitesse de la faim, nombre de zombies, durée des trajets, prix) est réglé au jugé.
- **Le son** : trente-cinq sons fabriqués par le code se jouent sans erreur, mais personne ne les a entendus.
- **La fluidité** avec soixante-dix personnages à l'écran et un monde de deux kilomètres.
- **Les gestes à la vraie souris** : le reconnaisseur est testé avec des trajectoires calculées, pas avec une main.
- **Une partie à plusieurs à l'écran** : seulement deux joueurs sans fenêtre.
- **La fouille, le panneau de santé, la boiterie, le coup à la tête à la souris, le verre des fenêtres** : vérifiés par scénarios et images fixes, jamais ressentis en jouant. La fiche de personnage avec le trait Fouineur n'a pas été recapturée.
- **Une horde qui enfonce une porte en direct**, et la dérive d'un groupe sur plusieurs jours : seules les règles sont testées.
- **Le lanceur de tests Windows** (`tests\lancer-tests.ps1`) a été réécrit sans pouvoir être lancé.

## Défauts connus

- Les sauvegardes d'avant le 14 décembre 2026 ne sont plus compatibles (les bâtiments des villes ont changé de numéro).
- Un meuble fouillé reste une boîte fermée à l'image : ni porte qui s'ouvre, ni animation. L'évier, le lit et la table ne contiennent rien ; les immeubles n'ont pas de frigo. Pendant la fouille, l'établi n'est pas disponible.
- La silhouette du panneau de santé est faite de formes simples ; l'objet qu'on glisse masque en partie la partie visée.
- Près d'une porte fermée, la barricade va à la porte et non à la fenêtre. On ne retire ses planches qu'à coups. Pas de volets.
- De loin, un mort peut préférer une porte fermée à une fenêtre brisée. Le rampant se lit mal à l'image.
- 4 maisons sur 108 n'ont aucune fenêtre ; entrepôts et usine non plus.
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
| Fenêtre barricadée | planche, 3 clous | marteau | frapper | près d'une fenêtre, sans porte fermée à portée ; trois planches au plus |
| Attelle | 2 bâtons, bandes (ou un lien) | | tourner | |
| Bandes propres | bandes sales, casserole d'eau | | tourner | près d'un feu |
| Alarme | 2 boîtes vides | corde ou ruban adhésif | tourner | |
| Lampe rechargée | lampe, piles | | tourner | |
| Remède | échantillon, réactif | notes, centrifugeuse | tourner longtemps | à la station, générateur en marche |

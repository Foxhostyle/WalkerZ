# Walker Z — étape 1 : le corps du survivant

*Première étape du plan de développement. On ne joue plus une caméra : on joue quelqu'un qui s'essouffle, a soif, saigne et tombe malade.*

## Ce qui est nouveau en jeu

| Mécanique | Ce qui se passe |
|---|---|
| **Souffle** | Courir vide le souffle en une vingtaine de secondes ; à bout, on ne peut plus courir tant qu'on n'a pas récupéré. Frapper et sauter en coûtent aussi. Essoufflé, on frappe moins souvent. |
| **S'accroupir** (C ou Ctrl) | On avance lentement et sans bruit. Les zombies voient un joueur accroupi de moins loin, et une épave suffit à le cacher. |
| **Poids du sac** | Jusqu'à 8 kg, rien. Au-delà, on ralentit et on s'essouffle plus vite. |
| **Soif et faim** | La soif devient pressante en deux heures et demie de jeu, la faim en près de sept heures. L'effort et la fièvre font boire davantage. À sec, on meurt en vingt minutes. |
| **Plaies** | Un coup de zombie laisse une morsure ou une entaille, à un endroit précis. Une entaille finit par cesser de saigner ; une morsure, non. Bras blessé : on frappe moins vite. Jambe blessée : on marche moins vite. |
| **Sang** | Perdre du sang affaiblit, puis brouille la vue, puis tue. Il se refait lentement si on ne saigne plus et qu'on a bu et mangé. |
| **Infection d'une plaie** | Une plaie pas nettoyée s'infecte au bout de dix à vingt-cinq minutes : fièvre, puis la santé baisse. |
| **Maladie des morsures** | Un coup de zombie sur trois environ est une morsure, et six morsures sur dix la transmettent. Toux, frissons, vue trouble, mort en une heure. Des antibiotiques pris dans la première demi-heure la guérissent ; plus tard, ils ne font que la retarder. |
| **Chutes** | Au-delà de la hauteur d'un étage, on se blesse ; plus haut, une jambe casse. |
| **Soins par étapes** | Nettoyer (désinfectant), bander (bandage), immobiliser (attelle), antibiotiques. Un objet qui ne servirait à rien n'est pas consommé. |

Deux objets nouveaux à trouver dans les maisons : le **désinfectant** et l'**attelle**. La conserve se mange, l'eau se boit (clic droit dans le sac).

## Plus de jauges

La barre de santé et le viseur ont disparu de l'écran (F1 les réaffiche). L'état du corps se lit autrement :

- **Dans l'image** : les bords s'assombrissent quand le souffle manque, un rouge bat sur les bords quand on saigne, les couleurs s'éteignent quand le sang manque, l'image flotte avec la fièvre.
- **Dans des phrases** : « Tu as soif. », « Il t'a mordu : bras gauche. Ça saigne beaucoup. »
- **Dans le sac** (Tab) : la rubrique « Comment tu te sens » liste ce qu'on ressent et l'état de chaque plaie, sans chiffres, avec le poids du sac.

## Ce que ça change pour une partie

- Un combat gagné n'est plus gratuit : on en sort avec des plaies à soigner, et parfois malade.
- Les antibiotiques deviennent l'objet le plus précieux du jeu.
- L'eau en bouteille est comptée : il n'y a que trois bouteilles dans le quartier. Tant qu'il n'y a pas d'autre source d'eau (étape 3 et 5), une longue partie finit par la soif. C'est voulu pour l'instant, à régler quand les lieux se fouilleront.

## Vérifications

- Sept scénarios de tests passent sans échec. Le septième, nouveau, vérifie tout ce tableau avec le temps du corps accéléré : souffle, accroupi, soif, boire, plaie, sang perdu, nettoyage, bandage, attelle, antibiotiques, guérison, chute, mort de soif.
- Un défaut ancien a été trouvé et corrigé au passage : un zombie pouvait pousser le corps d'un joueur mort.

## Ce qui n'est pas fait

- **Fatigue et sommeil, froid** : annoncés dans l'étape 1 du plan, reportés à l'étape 5. Sans cycle jour-nuit ni météo, ils n'auraient aucun sens.
- **Le corps accroupi des autres joueurs** ne se voit pas : ils restent debout à l'écran, même si les zombies les traitent bien comme accroupis.
- **Les chutes** n'arrivent pas encore en jeu : le quartier est plat. La règle est prête pour les étages.
- **Aucun son** : le souffle court, la toux et le cœur qui bat sont l'affaire de l'étape 2.
- **L'équilibrage** est une première estimation. Les durées sont regroupées en tête de `scripts/corps.gd` pour être réglées après quelques parties.
- **Je n'ai pas joué** : les règles sont vérifiées par les tests, la sensation en jeu ne l'est pas.

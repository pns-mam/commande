![PNS](http://caillau.perso.math.cnrs.fr/logo-pns.png)
## MAM5-INUM - Commande optimale
# **TP 4 - Let’s go**

```
    a   b   c   d   e
5   +---W---+---+---+
    |   |   |   |   |
4   +---B---W---+---+
    |   |   |   |   |
3   B---B---W---W---+
    |   |   |   |   |
2   +---+---B---+---+
    |   |   |   |   |
1   +---+---+---+---+
```

*Une position sur un damier 5×5 (`B` : Noir, `W` : Blanc, `+` : intersection vide).*

*Apprentissage par renforcement pour le jeu de go sur de petits damiers (n×n).*

On apprend à jouer au go sur de petits damiers, avec trois types d'agents qui s'utilisent de la même façon : une table de valeurs *Q* sur le damier 3×3 (exercice 1), un réseau de neurones pour *Q* sur le damier 5×5 (exercice 2), puis une version légère d'AlphaZero, avec recherche arborescente (exercice 3, bonus). Dans tous les cas, on compare deux façons d'apprendre : contre un adversaire aléatoire (`:random`), ou en jouant contre soi-même (`:self`).

## Organisation

Un cadre commun, `tp4/go.jl`, est fourni et complet (à lire, pas à modifier) : règles du go pour un damier n×n quelconque, boucle d'apprentissage, évaluation, mode texte pour jouer, courbes. Les trois agents sont dans le dossier `tp4/`, avec les lignes à compléter (repérées par le mot `TBC`, *to be completed*) :

- `qtable.jl` : table de valeurs *Q* (exercice 1) ;
- `nnq.jl` : réseau de neurones pour *Q* (exercice 2) ;
- `halpha0l.jl` : politique, valeur et recherche arborescente (exercice 3, bonus) ;
- l'environnement Julia est décrit par `tp4/Project.toml` (paquets `Plots` et `Flux`).

Première installation (quelques minutes, de l'ordre de 3 Go de paquets) :

```
julia --project=tp4 -e 'using Pkg; Pkg.instantiate()'
```

Lancement d'un agent depuis la racine du dépôt, éventuellement avec la taille n du damier (défaut : 3 pour `qtable.jl`, 5 pour les autres) :

```
julia --project=tp4 tp4/nnq.jl 5
```

Le programme entraîne l'agent dans les deux modes, affiche en temps réel l'avancement et le pourcentage de victoires contre un joueur aléatoire, compare les deux agents, enregistre les courbes d'apprentissage, puis propose une partie. Avant de compléter les lignes `TBC`, les fichiers s'exécutent, mais n'apprennent rien.

### Utiliser un agent : l'interface commune

Les trois agents s'appellent de la même façon. Pour garder la main (jouer, tracer, inspecter), on les utilise depuis une session Julia (`julia --project=tp4`) :

```julia
include("tp4/nnq.jl")                 # charge go.jl puis définit l'agent NNQ
g = Go(5)                                    # le jeu : damier 5×5 (n quelconque)
L = NNQ(g)                                   # un agent : QTable(g), NNQ(g) ou HAlpha0L(g)
ks, black, white = train!(L, g; mode = :self, N = 30_000, K = 500, M = 300)
                                             # mode :random ou :self ; évaluation tous les K épisodes (M parties par couleur)
play_interactive(g, L)                       # jouer contre L (vous êtes Blanc ; human = :black pour jouer Noir)
```

Pour comparer deux agents, ou un agent à un joueur de référence :

```julia
duel(g, policy(L1, g), policy(L2, g), 1000, MersenneTwister(1), true)   # (victoires, nuls, défaites) de L1 jouant Noir
policy(RandomPlayer(), g)                    # le joueur aléatoire ; Optimal(g) : le joueur parfait (n = 3 seulement)
```

La fonction `experiment(g, () -> NNQ(g); N = ..., K = ..., M = ...)` fait ce que fait le programme : entraînement dans les deux modes, comparaison, courbes (`plot_learning(g, results)`), partie.

Un agent est un sous-type de `Learner` qui définit `greedy(L, g, s, rng)` (son meilleur coup dans l'état `s`) et, pour un agent de type Q-learning, `observe!(L, g, s, a, r, done, s2, sgn)` (apprendre d'une transition) ; l'exercice 3 définit sa propre boucle `episode!`.

## Origine du go et vocabulaire

Le go est né en Chine il y a plus de 2 000 ans ; selon la légende, l'empereur Yao l'aurait conçu pour son fils. Il atteint la Corée vers le Ve siècle et le Japon au VIIe, et ne se répand en Occident qu'à la fin du XIXe siècle [9]. Les mots que l'on emploie sont le plus souvent japonais, d'origine chinoise :

- **go** : abréviation du japonais *igo* (囲碁), lui-même issu du chinois 围棋 (*wéiqí*), « jeu de plateau d'encerclement » ; en coréen, *baduk* (바둑) [10] ;
- **ko** : 劫 (*kō* en japonais, *jié* en chinois), du sanskrit *kalpa*, un éon, une durée immense ; en go, la position qui permettrait de prendre et reprendre indéfiniment les mêmes pierres [11]. En chinois, 劫 signifie aussi « menacer, piller », et « catastrophe » ;
- **komi** : 込み (*komi*), « inclus, ajouté » en japonais ; 贴目 (*tiēmù*) en chinois, 덤 (*deom*) en coréen : les points ajoutés au score de Blanc [2].

## Les règles du go sur un damier n×n

Le go se joue sur un damier (*goban*) de n×n intersections, par deux joueurs, Noir (`B`, *black*) et Blanc (`W`, *white*). Noir commence ; les joueurs jouent ensuite à tour de rôle, en posant une pierre de leur couleur sur une intersection vide, ou en passant. Dans les figures de ce sujet, comme dans le programme, les pierres sont posées sur les intersections de la grille : `+` est une intersection vide, les colonnes sont notées `a`, `b`, … et les lignes `1`, `2`, … (la ligne 1 en bas).

**Chaînes et libertés.** Deux pierres de même couleur sont connectées si elles occupent des intersections voisines (haut, bas, gauche, droite). Une *chaîne* est un ensemble maximal de pierres connectées. Ses *libertés* sont les intersections vides voisines d'une de ses pierres. Ci-dessous, la chaîne noire `b3`–`c3` a 5 libertés : `b2`, `c2`, `a3`, `d3` et `b4` (`c4` est occupée par une pierre blanche : ce n'est pas une liberté).

```
    a   b   c   d   e
5   +---+---+---+---+
    |   |   |   |   |
4   +---+---W---+---+
    |   |   |   |   |
3   +---B---B---+---+
    |   |   |   |   |
2   +---+---+---+---+
    |   |   |   |   |
1   +---+---+---+---+
```

**Capture.** Quand un joueur pose une pierre, toutes les chaînes adverses qui n'ont plus aucune liberté sont retirées du damier. Ci-dessous, la pierre blanche `c3` n'a plus qu'une liberté, `c2` : Noir y joue et la capture (à gauche, avant ; à droite, après).

```
    a   b   c   d   e          a   b   c   d   e
5   +---+---+---+---+      5   +---+---+---+---+
    |   |   |   |   |          |   |   |   |   |
4   +---+---B---+---+      4   +---+---B---+---+
    |   |   |   |   |          |   |   |   |   |
3   +---B---W---B---+      3   +---B---+---B---+
    |   |   |   |   |          |   |   |   |   |
2   +---+---+---+---+      2   +---+---B---+---+
    |   |   |   |   |          |   |   |   |   |
1   +---+---+---+---+      1   +---+---+---+---+
```

**Suicide.** Un coup qui laisserait sa propre chaîne sans liberté (après les captures éventuelles) est interdit. Ci-dessous, Noir ne peut pas jouer en `a1` : sa pierre n'aurait aucune liberté et ne capturerait rien (les deux pierres blanches `a2` et `b1` ont chacune des libertés).

```
    a   b   c   d   e
5   +---+---+---+---+
    |   |   |   |   |
4   +---+---+---+---+
    |   |   |   |   |
3   +---+---+---+---+
    |   |   |   |   |
2   W---+---+---+---+
    |   |   |   |   |
1   +---W---+---+---+
```

**Ko.** Il est interdit de rendre au damier une position qu'il a déjà eue (règle du *superko positionnel*). Cela évite les cycles de prises et reprises sans fin. Ci-dessous, en haut à gauche, la pierre blanche `b3` n'a plus qu'une liberté, `c3` ; Noir y joue et la capture (en haut à droite). Sa pierre `c3` n'a alors plus qu'une liberté, `b3` : si Blanc pouvait reprendre aussitôt en `b3` (en bas), on retomberait sur la position de départ, et ainsi de suite. C'est interdit : Blanc doit d'abord jouer ailleurs.

```
    a   b   c   d   e          a   b   c   d   e
5   +---+---+---+---+      5   +---+---+---+---+
    |   |   |   |   |          |   |   |   |   |
4   +---B---W---+---+      4   +---B---W---+---+
    |   |   |   |   |          |   |   |   |   |
3   B---W---+---W---+      3   B---+---B---W---+
    |   |   |   |   |          |   |   |   |   |
2   +---B---W---+---+      2   +---B---W---+---+
    |   |   |   |   |          |   |   |   |   |
1   +---+---+---+---+      1   +---+---+---+---+

    a   b   c   d   e
5   +---+---+---+---+
    |   |   |   |   |
4   +---B---W---+---+
    |   |   |   |   |
3   B---W---+---W---+
    |   |   |   |   |
2   +---B---W---+---+
    |   |   |   |   |
1   +---+---+---+---+
```

**Fin de partie.** La partie s'arrête après deux passes consécutives.

**Score.** Dans le *comptage par aire* (règles chinoises, règles de Tromp–Taylor), le score d'un joueur est le nombre de ses pierres sur le damier, plus le nombre d'intersections vides qui ne touchent que ses pierres. Le gagnant est celui dont le score est le plus grand. (Dans le *comptage par territoire* des règles japonaises, on compte les intersections vides entourées et les prisonniers ; les résultats sont presque toujours les mêmes.) Ci-dessous, Noir a 6 pierres et la colonne `a` (5 intersections qui ne touchent que des pierres noires) : 11 points. Blanc a 5 pierres et la colonne `e` : 10 points. Les intersections vides de la colonne `c` touchent les deux couleurs : elles ne comptent pour personne. Noir gagne 11 à 10.

```
    a   b   c   d   e
5   +---B---+---W---+
    |   |   |   |   |
4   +---B---+---W---+
    |   |   |   |   |
3   +---B---B---W---+
    |   |   |   |   |
2   +---B---+---W---+
    |   |   |   |   |
1   +---B---+---W---+
```

**Komi.** Jouer en premier est un avantage. Pour le compenser, on ajoute au score de Blanc un nombre de points fixé avant la partie, le *komi* : 6,5 points en règles japonaises et coréennes, 7,5 en règles chinoises, sur un damier 19×19. On choisit une valeur non entière pour qu'il n'y ait pas de partie nulle. Avec un komi de 7,5 points, Blanc aurait 10 + 7,5 = 17,5 points dans la position ci-dessus, et gagnerait.

(Voir les références [1] et [2] en fin de sujet.)

### Simplifications pour n = 3 et n = 5

Le code des exercices joue au go avec les règles ci-dessus, aux simplifications suivantes près.

1. **Pas de komi.** Le score est (aire de Noir) − (aire de Blanc). Il y a victoire de Noir si ce score est positif, de Blanc s'il est négatif, partie nulle s'il est nul. Sur de petits damiers, l'avantage du premier joueur est très grand (voir l'exercice 1 et la référence [3] pour n = 5).
2. **Pas de superko, mais un nombre maximal de coups** : la partie s'arrête au bout de T coups, avec T = 20 pour n = 3 et T = 50 pour n = 5. Le nombre de coups déjà joués fait partie de l'état, ce qui garde le jeu markovien et supprime les cycles.
3. **Récompense** : +1 pour une victoire, −1 pour une défaite, 0 pour une partie nulle, reçue à la fin de la partie seulement ; 0 à tous les autres coups, et pas d'actualisation (γ = 1).
4. **État vu par le joueur qui doit jouer** : ses pierres valent +1, celles de l'adversaire −1. Un même objet (une table, un réseau) sert donc pour les deux couleurs. L'état est le triplet (damier, « le dernier coup était une passe », nombre de coups joués).
5. **Adversaire aléatoire** : il joue uniformément parmi ses coups légaux, et ne passe que s'il n'a aucun autre coup.
6. **Pas d'abandon.**

## Q-learning, politique gloutonne et AlphaGo

La fonction Q(s, a) estime le résultat (+1, 0 ou −1) que l'on peut espérer en jouant le coup a dans l'état s, puis en jouant au mieux. Elle permet de calculer une politique : la *politique gloutonne* (*greedy policy*) associée à Q est celle qui, dans chaque état s, joue un coup légal de valeur maximale,

$$ \pi_Q(s) \in \operatorname{arg\,max}_{a\ \text{légal en}\ s} Q(s,a). $$

Dans `qtable.jl`, les ex æquo sont départagés au hasard. C'est la politique que l'on évalue (contre un joueur aléatoire, contre le joueur parfait) et avec laquelle la machine joue. Pendant l'apprentissage, on utilise la politique *ε-gloutonne* : avec la probabilité ε, on joue un coup légal au hasard (exploration), sinon le coup glouton ; ε décroît au cours de l'apprentissage.

Le Q-learning [4] n'est pas utilisé tel quel par AlphaGo [6], ni par AlphaGo Zero et AlphaZero [7, 8], mais il appartient à la même famille de méthodes d'apprentissage par renforcement : une fonction Q permet de calculer une politique (la politique gloutonne ci-dessus), et l'on retrouve dans ces programmes le self-play et l'approximation par réseaux de neurones. L'exercice 2 reprend les idées du DQN [5] (réseau de neurones pour Q, tampon de rejeu, réseau cible). AlphaGo, lui, n'apprend pas de fonction Q : il combine un *réseau de politique* (appris d'abord sur des parties d'experts, puis amélioré par apprentissage par renforcement en jouant contre lui-même), un *réseau de valeur* qui évalue les positions, et une recherche arborescente de Monte-Carlo (MCTS) qui les utilise. AlphaGo Zero et AlphaZero apprennent uniquement par self-play, sans partie humaine, avec un seul réseau (politique et valeur) qui guide la recherche. Le mode `:self` de ce TP en est la version minimale : la même idée de self-play, mais sans recherche, avec une fonction Q à la place de la politique et de la valeur, et sur un damier minuscule.

## Exercice 1

Damier 3×3, table de valeurs. Le fichier `tp4/qtable.jl` définit l'agent `QTable` : un dictionnaire dont les clés sont les couples (état, action), une action étant une intersection (numérotée de 1 à 9) ou le passe (10). Une valeur jamais mise à jour est nulle. Le cadre `go.jl` fournit aussi la *solution exacte* du jeu par recherche négamax : `Optimal(g)`, avec `V(O, g, s)` et `action_value(O, g, s, a)`.

### 1.1

Avec `g = Go(3)` et `O = Optimal(g)`, lancer `V(O, g, start(g))` et `[action_value(O, g, start(g), a) for a in legal(g, start(g))]`. Que signifient ces valeurs ? Qui gagne avec un jeu parfait ? Quels sont les premiers coups gagnants ?

### 1.2

Compléter les deux lignes marquées `TBC` de la fonction `observe!`, qui met à jour la table à partir d'une transition (s, a) → s2 : `r` est la récompense (0, sauf à la fin de la partie, où c'est le résultat pour le joueur qui vient de jouer), `done` indique que la partie est terminée, `sgn` vaut +1 en mode `:random` (l'état s2 est vu par l'agent) et −1 en mode `:self` (l'état s2 est vu par l'adversaire), `maxq(L, g, s2)` est le maximum de `Q(s2, ·)` sur les coups légaux de `s2`, et `L.α` est le pas d'apprentissage.

```julia
function observe!(L::QTable, g, s, a, r, done, s2, sgn)
    y = q(L, s, a)                  # TBC : cible de Q-learning (r, done, sgn, maxq(L, g, s2))
    L.Q[(s, a)] = q(L, s, a)        # TBC : rapprocher Q(s,a) de y, avec le pas L.α
end
```

Justifier en particulier le rôle de `sgn`, et l'absence de terme dans la cible quand la partie est terminée.

### 1.3

Lancer l'apprentissage : `julia --project=tp4 tp4/qtable.jl`. Les paramètres sont en fin de fichier : `N` épisodes par mode, une évaluation tous les `K` épisodes sur `M` parties par couleur. Pendant l'apprentissage, le programme affiche en temps réel l'avancement et le pourcentage de victoires de la politique gloutonne contre un joueur aléatoire, comme Noir et comme Blanc :

```
[random] episode 10000/1000000  (1 %): win rate vs random, as Black 85.9 %, as White 44.0 %   (0 s)
```

À la fin, il affiche des statistiques contre le joueur parfait (parties gagnées, test exhaustif `perfect`) et enregistre `tp4/qtable-3.png`. Pour retracer les courbes : `plot_learning(g, results)`.

### 1.4

Comparer les deux modes d'apprentissage :

- à partir de quel épisode l'agent bat-il le joueur aléatoire dans toutes les parties comme Noir ?
- pourquoi la table apprise contre l'adversaire aléatoire joue-t-elle mal comme Blanc ?
- que valent les taux de victoire contre le joueur parfait ? Le test `perfect` est-il vrai ?

### 1.5

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (table apprise par self-play), `r` (table apprise contre l'aléatoire), `o` (joueur parfait) ou `n` (non), puis choisir sa couleur. Depuis une session Julia, avec `players` renvoyé par `experiment`, ou avec les agents entraînés par `train!` :

```julia
play_interactive(g, L)                           # contre l'agent L (vous êtes Blanc)
play_interactive(g, Optimal(g))                  # contre le joueur parfait
play_interactive(g, Optimal(g); human = :black)  # vous jouez Noir
```

Les intersections se notent `a1` à `c3` (colonnes a–c, lignes 1–3, la ligne 3 en haut) ; `p` (ou `pass`) pour passer, `q` pour quitter. Les pierres sont sur les intersections de la grille : `B` pour Noir, `W` pour Blanc, `+` pour une intersection vide (`B` en gras rouge et `W` en gras vert, si le terminal gère les couleurs).

### 1.6

Battre le joueur parfait. Avec quelle couleur est-ce possible ? Quels coups faut-il jouer ?

## Exercice 2

Damier 5×5, réseau de neurones. Sur 5×5, il y a environ 3^25 ≈ 8,5·10^11 configurations du damier : une table n'est plus envisageable. L'agent `NNQ` (`tp4/nnq.jl`) approche la fonction Q(s, ·) par un réseau de neurones (*Flux*) qui prend en entrée quatre plans 5×5 (pierres du joueur qui joue, pierres de l'adversaire, « le dernier coup était une passe », numéro du coup divisé par T) et donne en sortie 26 valeurs : une par intersection, plus une pour passer.

On utilise le Q-learning avec approximation de fonction (*deep Q-network*, DQN) :

- les transitions (s, a, r, s′) sont stockées dans un tampon de rejeu (*replay buffer*), dans lequel on tire des lots au hasard ;
- on entraîne le réseau Q<sub>θ</sub> par descente de gradient (Adam, perte de Huber) pour que Q<sub>θ</sub>(s, a) approche la cible de Q-learning y ;
- la cible y est calculée avec un réseau figé Q<sub>θ⁻</sub> (le *réseau cible*), mis à jour progressivement : θ⁻ ← (1 − τ) θ⁻ + τ θ ;
- le taux d'apprentissage décroît au cours de l'apprentissage.

### 2.1

Compléter les trois lignes marquées `TBC` de `tp4/nnq.jl` :

```julia
# réseau : 4n² entrées (4 plans n×n aplatis), npass(g) = n²+1 sorties
make_model(g::Go) = Chain(Flux.flatten, Dense(4g.n^2 => npass(g)))   # TBC : ajouter des couches cachées

# un pas de gradient sur un lot de B transitions tirées au hasard (dans learn!)
    d = Float32.(L.done[ids]); r = L.r[ids]; sgn = L.sgn[ids]
    qmax = vec(maximum(L.target(X2) .- 1f9 .* (1 .- M2); dims = 1))   # max sur les coups légaux de s′
    y = r                                       # TBC : cible de Q-learning (d, sgn, qmax)
    loss, grads = Flux.withgradient(L.model) do m
        qsa = vec(sum(m(X); dims = 1))          # TBC : Q_θ(s, a) pour l'action jouée seulement (utiliser A)
        Flux.Losses.huber_loss(qsa, y)
    end
```

Quelques indications : `d` vaut 1 si la partie est terminée après la transition, `sgn` vaut +1 en mode `:random` et −1 en mode `:self`, `A` est la matrice des actions jouées en codage « one-hot » (une colonne par transition). Une couche dense s'écrit `Dense(m => k, relu)`. Justifier le terme `1f9 .* (1 .- M2)`.

### 2.2

Lancer l'apprentissage : `julia --project=tp4 tp4/nnq.jl 5`. Les paramètres `N`, `Nε`, `K` et `M` sont en fin de fichier (comme pour le 3×3) ; le constructeur `NNQ(g; lr, lr_end, τ, B, ...)` accepte aussi `lr`, `lr_end` (taux d'apprentissage au début et à la fin), `τ` (vitesse du réseau cible) et `B` (taille des lots). Le programme affiche en temps réel l'avancement, le pourcentage de victoires contre un joueur aléatoire (comme Noir et comme Blanc) et le temps écoulé :

```
[random] episode 5000/30000  (17 %): win rate vs random, as Black 95.3 %, as White 97.0 %   (40 s)
```

À la fin, il affiche un duel entre l'agent appris par self-play et celui appris contre l'aléatoire (victoires/nuls/défaites sur 1000 parties) et enregistre `tp4/nnq-5.png`.

### 2.3

Comparer les deux modes : vitesse d'apprentissage, régularité des courbes (le mode `:self` s'effondre au début, pourquoi ?), niveau final, résultat du duel. Que se passe-t-il si l'on supprime la décroissance du taux d'apprentissage (`lr_end = lr`) ? Et si le réseau cible est recopié à chaque pas (`τ = 1`) ?

### 2.4

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (agent appris par self-play), `r` (agent appris contre l'aléatoire) ou `n` (non), puis choisir sa couleur. Depuis une session Julia :

```julia
play_interactive(g, L)                  # contre l'agent L, entraîné avec train!
play_interactive(g, L; human = :black)  # vous jouez Noir
```

Les intersections se notent `a1` à `e5` (colonnes a–e, lignes 1–5, la ligne 5 en haut) ; `p` pour passer, `q` pour quitter. Contrairement au 3×3, aucun joueur parfait n'est fourni pour 5×5 : le jeu est résolu (référence [3]), mais ce calcul est bien plus lourd que la recherche exhaustive du 3×3.

### 2.5

Jouer plusieurs parties contre chacun des deux agents, comme Noir et comme Blanc. Lequel est le plus difficile à battre ? Comparer avec le résultat du duel affiché à la fin de l'apprentissage.

## Exercice 3 (bonus)

L'agent `HAlpha0L` (`tp4/halpha0l.jl`, « home-made AlphaZero light ») n'apprend pas de fonction Q. Un réseau à deux têtes f<sub>θ</sub>(s) = (p, v) donne une *politique* p(s, ·) (probabilités a priori des coups) et une *valeur* v(s) ∈ [−1, 1] (résultat espéré pour le joueur qui doit jouer). Une recherche arborescente de Monte-Carlo (MCTS) les utilise pour choisir chaque coup : depuis la position s, on fait `nsim` simulations. Une simulation descend dans l'arbre en choisissant, dans chaque nœud, le coup qui maximise le score PUCT

$$ \frac{W(s,a)}{N(s,a)} + c \, p(s,a) \, \frac{\sqrt{\sum_b N(s,b)}}{1 + N(s,a)}, $$

où N(s, a) est le nombre de passages par (s, a) et W(s, a) la somme des valeurs obtenues (le premier terme vaut 0 si N(s, a) = 0), jusqu'à une position nouvelle, évaluée par le réseau (pas de partie jouée au hasard) ; la valeur obtenue remonte le long du chemin. Le coup joué est tiré selon les nombres de visites N(s, ·).

L'apprentissage imite la recherche et le résultat de la partie : à la fin de chaque partie, chaque position s rencontrée est stockée avec π(s, ·) = N(s, ·)/ΣN (nombres de visites à la racine) et z = résultat de la partie pour le joueur qui doit jouer dans s ; le réseau minimise l'entropie croisée entre p(s, ·) et π, plus (v(s) − z)², sur des lots tirés au hasard. Les deux modes sont les mêmes que pour les autres agents (`:self` : le réseau joue les deux couleurs, comme AlphaZero ; `:random` : l'agent joue Noir contre un adversaire aléatoire).

### 3.1

Compléter les trois lignes marquées `TBC` de `tp4/halpha0l.jl` : le choix du coup par le score PUCT dans `simulate!`, la valeur remontée (dans `simulate!`, qui renvoie la valeur de la position pour le joueur qui doit y jouer), et le signe de z dans `episode!` :

```julia
    a = node.A[1]            # TBC : le coup légal qui maximise le score PUCT (node.P, node.N, node.W, c, Ntot)
    s1, done, r = step(g, s, a)
    v = done ? Float32(r) : simulate!(net, g, tree, s1, c)   # TBC : valeur du coup a pour le joueur qui joue dans s
    ...
        z = result           # TBC : en mode :self, le joueur qui doit jouer alterne d'une position à l'autre
```

Justifier chacun des signes.

### 3.2

Lancer l'apprentissage, d'abord sur 3×3 (`julia --project=tp4 tp4/halpha0l.jl 3`) puis sur 5×5. Relever le nombre de parties nécessaires et la durée par rapport à `QTable` (3×3) et à `NNQ` (5×5). Pour `HAlpha0L`, l'évaluation joue avec la recherche : elle coûte plus cher, d'où un `M` plus petit.

### 3.3

Comparer `HAlpha0L` et `NNQ` sur 5×5 en duel, avec `duel(g, policy(H, g; ε = 0.1), policy(A, g; ε = 0.1), 300, rng, true)` (puis comme Blanc). Quel est l'effet du nombre de simulations de jeu `H.nplay` (essayer 40 et 200), sans réentraîner ? Même question avec `HAlpha0L(g; sym = false)` : à chaque tirage d'un lot, `sym = true` applique à chaque exemple une des 8 symétries du damier, ce qui multiplie les données d'apprentissage. Quelles sont les limites de la comparaison « victoires contre l'aléatoire » ?

## Références

1. Règles du go : [Rules of Go (Wikipédia)](https://en.wikipedia.org/wiki/Rules_of_Go). Les règles de base y sont celles de Tromp et Taylor, avec comptage par aire, comme ci-dessus (voir aussi [tromp.github.io/go.html](https://tromp.github.io/go.html)).
2. Komi : [Komi (Wikipédia)](https://en.wikipedia.org/wiki/Komi_(Go)).
3. Résolution du cas 5×5 : E. C. D. van der Werf, H. J. van den Herik, J. W. H. M. Uiterwijk, *Solving Go on small boards*, ICGA Journal 26(2), 92–107, 2003, [doi:10.3233/ICG-2003-26205](https://doi.org/10.3233/ICG-2003-26205). Le programme MIGOS y résout tous les damiers carrés vides jusqu'à 5×5. Pour le résultat (victoire de Noir avec tout le damier sur 5×5), voir E. C. D. van der Werf, M. H. M. Winands, [*Solving Go for rectangular boards*](https://project.dke.maastrichtuniversity.nl/games/files/articles/SolvingGoICGA2009.pdf), ICGA Journal, 2009. Ces résultats portent sur des règles légèrement différentes des nôtres (superko, pas de limite de coups).
4. Q-learning : C. J. C. H. Watkins, P. Dayan, *Q-learning*, Machine Learning 8(3–4), 279–292, 1992, [doi:10.1007/BF00992698](https://doi.org/10.1007/BF00992698). On y démontre que le Q-learning converge vers les valeurs optimales des actions, à condition que toutes les actions soient essayées dans tous les états et que les valeurs soient représentées par une table.
5. Q-learning avec un réseau de neurones (DQN) : V. Mnih et al., *Human-level control through deep reinforcement learning*, Nature 518, 529–533, 2015, [doi:10.1038/nature14236](https://doi.org/10.1038/nature14236).
6. AlphaGo : D. Silver et al., *Mastering the game of Go with deep neural networks and tree search*, Nature 529, 484–489, 2016, [doi:10.1038/nature16961](https://doi.org/10.1038/nature16961).
7. AlphaGo Zero : D. Silver et al., *Mastering the game of Go without human knowledge*, Nature 550, 354–359, 2017, [doi:10.1038/nature24270](https://doi.org/10.1038/nature24270).
8. AlphaZero : D. Silver et al., *A general reinforcement learning algorithm that masters chess, shogi, and Go through self-play*, Science 362(6419), 1140–1144, 2018, [doi:10.1126/science.aar6404](https://doi.org/10.1126/science.aar6404).
9. Histoire du go : [History of Go (Wikipédia)](https://en.wikipedia.org/wiki/History_of_Go).
10. Noms du jeu : [Weiqi (Wikipédia)](https://en.wikipedia.org/wiki/Weiqi), section « Names of the game ».
11. Ko : [劫 (Jisho)](https://jisho.org/word/%E5%8A%AB) (sens japonais : kalpa et ko) ; [劫 (Wiktionnaire anglais)](https://en.wiktionary.org/wiki/%E5%8A%AB) (sens chinois).


![PNS](http://caillau.perso.math.cnrs.fr/logo-pns.png)
## MAM5-INUM - Commande optimale
# **TP 4 - Let’s go (solution)**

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

*Apprentissage par renforcement pour le jeu de go sur de petits damiers ($n\times n$).*

On apprend à jouer au go (du japonais *igo*, 囲碁, lui-même issu du chinois 围棋, *wéiqí*, « jeu de plateau d'encerclement » ; en coréen, *baduk*, 바둑 [10]) sur de petits damiers, avec trois types d'agents qui s'utilisent de la même façon : une table de valeurs $Q$ sur le damier 3×3 (exercice 1), un réseau de neurones pour $Q$ sur le damier 5×5 (exercice 2), puis une version légère d'AlphaZero, avec recherche arborescente (exercice 3, bonus). Dans tous les cas, on compare deux façons d'apprendre : contre un adversaire aléatoire (`:random`), ou en jouant contre soi-même (`:self`). En mars 2016, à Séoul, le programme AlphaGo de DeepMind a battu l'un des meilleurs joueurs du monde, Lee Sedol, par 4 parties à 1 [12].

## Organisation

Un cadre commun, `tp4/go.jl`, est fourni et complet (à lire, pas à modifier) : règles du go pour un damier $n\times n$ quelconque, boucle d'apprentissage, évaluation, mode texte pour jouer, courbes. Les trois agents sont dans le dossier `tp4/`, avec les lignes à compléter (repérées par le mot `TBC`, *to be completed*) :

- `qtable.jl` : table de valeurs $Q$ (exercice 1) ;
- `nnq.jl` : réseau de neurones pour $Q$ (exercice 2) ;
- `halpha0l.jl` : politique, valeur et recherche arborescente (exercice 3, bonus) ;
- l'environnement Julia est décrit par `tp4/Project.toml` (paquets `Plots` et `Flux`).

Première installation (quelques minutes, de l'ordre de 3 Go de paquets) :

```
julia --project=tp4 -e 'using Pkg; Pkg.instantiate()'
```

Lancement d'un agent depuis la racine du dépôt, éventuellement avec la taille $n$ du damier (défaut : 3 pour `qtable.jl`, 5 pour les autres) :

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

## Origine du go

Le go est né en Chine il y a plus de 2 000 ans ; selon la légende, l'empereur Yao l'aurait conçu pour son fils. Il atteint la Corée vers le Ve siècle et le Japon au VIIe, et ne se répand en Occident qu'à la fin du XIXe siècle [9].

## Les règles du go sur un damier $n\times n$

Le go se joue sur un damier (*goban*) de $n\times n$ intersections, par deux joueurs, Noir (`B`, *black*) et Blanc (`W`, *white*). Noir commence ; les joueurs jouent ensuite à tour de rôle, en posant une pierre de leur couleur sur une intersection vide, ou en passant. Dans les figures de ce sujet, comme dans le programme, les pierres sont posées sur les intersections de la grille : `+` est une intersection vide, les colonnes sont notées `a`, `b`, … et les lignes `1`, `2`, … (la ligne 1 en bas).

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

**Fin de partie.** Un joueur peut toujours passer son tour (c'est le coup `p`), par exemple quand il estime n'avoir plus rien d'utile à jouer. La partie s'arrête quand les deux joueurs passent l'un après l'autre : Noir passe, puis Blanc passe aussitôt. Si l'un passe et que l'autre joue, la partie continue.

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

**Ko et komi.** Deux notions du go ne servent pas dans ce TP. La règle du *ko* (劫, *kō* en japonais, du sanskrit *kalpa*, un éon, une durée immense [11]) interdit de rendre au damier une position qu'il a déjà eue, ce qui évite les cycles de prises et reprises sans fin. Le *komi* (込み, « inclus, ajouté » en japonais ; 贴目, *tiēmù*, en chinois ; 덤, *deom*, en coréen [2]) est un nombre de points, fixé avant la partie et non entier, que l'on ajoute au score de Blanc pour compenser l'avantage de jouer en premier (6,5 ou 7,5 points sur un damier 19×19).

(Voir les références [1] et [2] en fin de sujet.)

### Simplifications pour n = 3 et n = 5

Le code des exercices joue au go avec les règles ci-dessus, aux simplifications suivantes près.

1. **Pas de komi.** Le score est (aire de Noir) − (aire de Blanc). Il y a victoire de Noir si ce score est positif, de Blanc s'il est négatif, partie nulle s'il est nul. Sur de petits damiers, l'avantage du premier joueur est très grand (voir l'exercice 1 et la référence [3] pour $n = 5$).
2. **Pas de règle de ko, mais un nombre maximal de coups** : la partie s'arrête au bout de $T$ coups, avec $T = 20$ pour $n = 3$ et $T = 50$ pour $n = 5$. Le nombre de coups déjà joués fait partie de l'état, ce qui garde le jeu markovien et supprime les cycles.
3. **Récompense** : +1 pour une victoire, −1 pour une défaite, 0 pour une partie nulle, reçue à la fin de la partie seulement ; 0 à tous les autres coups, et pas d'actualisation ($\gamma = 1$).
4. **État vu par le joueur qui doit jouer** : ses pierres valent +1, celles de l'adversaire −1. Un même objet (une table, un réseau) sert donc pour les deux couleurs. L'état est le triplet (damier, « le dernier coup était une passe », nombre de coups joués).
5. **Adversaire aléatoire** : il joue uniformément parmi ses coups légaux, et ne passe que s'il n'a aucun autre coup.
6. **Pas d'abandon.**

## Q-learning, politique gloutonne et AlphaZero

La fonction $Q(s,a)$ estime le résultat (+1, 0 ou −1) que l'on peut espérer en jouant le coup $a$ dans l'état $s$, puis en jouant au mieux. Elle permet de calculer une politique : la *politique gloutonne* (*greedy policy*) associée à $Q$ est celle qui, dans chaque état $s$, joue un coup légal de valeur maximale,

$$ \pi_Q(s) \in \operatorname{arg\,max}_{a\ \text{légal en}\ s} Q(s,a). $$

Dans `qtable.jl`, les ex æquo sont départagés au hasard. C'est la politique que l'on évalue (contre un joueur aléatoire, contre le joueur parfait) et avec laquelle la machine joue. Pendant l'apprentissage, on utilise la politique *$\varepsilon$-gloutonne* : avec la probabilité $\varepsilon$, on joue un coup légal au hasard (exploration), sinon le coup glouton ; $\varepsilon$ décroît au cours de l'apprentissage.

Le Q-learning [4] n'est pas utilisé tel quel par AlphaZero [8], ni par ses prédécesseurs AlphaGo [6] et AlphaGo Zero [7], mais il appartient à la même famille de méthodes d'apprentissage par renforcement : une fonction $Q$ permet de calculer une politique (la politique gloutonne ci-dessus), et l'on retrouve dans ces programmes le self-play et l'approximation par réseaux de neurones. L'exercice 2 reprend les idées du DQN [5] (réseau de neurones pour $Q$, tampon de rejeu, réseau cible). AlphaZero, lui, n'apprend pas de fonction $Q$ : un seul réseau à deux têtes, une *politique* (probabilités a priori des coups) et une *valeur* (résultat espéré de la partie), guide une recherche arborescente de Monte-Carlo (MCTS), et l'apprentissage se fait uniquement par self-play, sans partie humaine. (AlphaGo [6] avait deux réseaux, appris d'abord sur des parties d'experts, puis améliorés par renforcement ; AlphaGo Zero [7] est la version à un seul réseau, sans partie humaine, dont AlphaZero est la généralisation à d'autres jeux.) Le mode `:self` de ce TP en est la version minimale pour l'exercice 2 : la même idée de self-play, mais sans recherche, avec une fonction $Q$ à la place de la politique et de la valeur, et sur un damier minuscule. L'exercice 3 reprend le schéma d'AlphaZero.

## Exercice 1

Damier 3×3, table de valeurs. Le fichier `tp4/qtable.jl` définit l'agent `QTable` : un dictionnaire dont les clés sont les couples (état, action), une action étant une intersection (numérotée de 1 à 9) ou le coup « passer » (10). Une valeur jamais mise à jour est nulle. Le cadre `go.jl` fournit aussi la *solution exacte* du jeu par recherche négamax : `Optimal(g)`, avec `V(O, g, s)` et `action_value(O, g, s, a)`.

### 1.1

Avec `g = Go(3)` et `O = Optimal(g)`, lancer `V(O, g, start(g))` et `[action_value(O, g, start(g), a) for a in legal(g, start(g))]`. Que signifient ces valeurs ? Qui gagne avec un jeu parfait ? Quels sont les premiers coups gagnants ?

**Réponse.** `V(O, g, start(g))` vaut `1` : la valeur du jeu pour le joueur qui joue (Noir), avec un jeu parfait des deux côtés. **Noir gagne.** `action_value(O, g, start(g), a)` est la valeur de la partie si Noir joue `a` puis que les deux joueurs jouent parfaitement :

| coup | a1 | b1 | c1 | a2 | b2 | c2 | a3 | b3 | c3 | passer |
|---|---|---|---|---|---|---|---|---|---|---|
| valeur | −1 | +1 | −1 | +1 | +1 | +1 | −1 | +1 | −1 | −1 |

Les coups gagnants sont donc le centre (`b2`) et les quatre milieux de côté (`b1`, `a2`, `c2`, `b3`) ; les quatre coins et le coup « passer » perdent.

### 1.2

Compléter la ligne marquée `TBC` de la fonction `observe!`, qui met à jour la table à partir d'une transition $(s,a) \to s_2$ : `r` est la récompense (0, sauf à la fin de la partie, où c'est le résultat pour le joueur qui vient de jouer), `done` indique que la partie est terminée, `sgn` vaut +1 en mode `:random` (l'état $s_2$ est vu par l'agent) et −1 en mode `:self` (l'état $s_2$ est vu par l'adversaire), `maxq(L, g, s2)` est le maximum de $Q(s_2,\cdot)$ sur les coups légaux de $s_2$, et `L.α` est le pas d'apprentissage. La cible de Q-learning `y` est fournie ; il reste à rapprocher $Q(s,a)$ de `y` avec le pas `L.α`.

```julia
function observe!(L::QTable, g, s, a, r, done, s2, sgn)
    y = r + (done ? 0.0 : sgn * maxq(L, g, s2))
    L.Q[(s, a)] = q(L, s, a)        # TBC : rapprocher Q(s,a) de y, avec le pas L.α
end
```

Justifier la cible `y`, en particulier le rôle de `sgn` et l'absence de terme quand la partie est terminée.

**Réponse.**

```julia
L.Q[(s, a)] = q(L, s, a) + L.α * (y - q(L, s, a))
```

C'est la mise à jour de Q-learning : $Q(s,a) \leftarrow Q(s,a) + \alpha\,(y - Q(s,a))$, avec la cible fournie `y = r + (done ? 0.0 : sgn * maxq(L, g, s2))`. Pour la justifier :

Si la partie est terminée après le coup, il n'y a pas d'état suivant : la cible est la récompense $r$. Sinon $r = 0$, $\gamma = 1$, et la cible est la valeur de l'état suivant pour le joueur qui vient de jouer.

- En mode `:random`, l'état $s_2$ (après la réponse aléatoire) est de nouveau vu par l'agent : c'est lui qui joue et qui maximise sa valeur, donc la valeur de $s_2$ est `+maxq(L, g, s2)` (`sgn = +1`).
- En mode `:self`, l'état $s_2$ est vu par l'**adversaire**, qui joue avec la même table. Le jeu est à somme nulle et l'état est toujours vu par le joueur qui doit jouer : ce que l'adversaire gagne, l'agent le perd, donc la valeur de $s_2$ pour l'agent est `-maxq(L, g, s2)` (`sgn = −1`). C'est la forme négamax de l'équation de Bellman.

### 1.3

Lancer l'apprentissage : `julia --project=tp4 tp4/qtable.jl`. Les paramètres sont en fin de fichier : `N` épisodes par mode, une évaluation tous les `K` épisodes sur `M` parties par couleur. Pendant l'apprentissage, le programme affiche en temps réel l'avancement et le pourcentage de victoires de la politique gloutonne contre un joueur aléatoire, comme Noir et comme Blanc :

```
[random] episode 10000/1000000  (1 %): win rate vs random, as Black 85.9 %, as White 44.0 %   (0 s)
```

À la fin, il affiche des statistiques contre le joueur parfait (parties gagnées, test exhaustif `perfect`) et enregistre `tp4/qtable-3.png`. Pour retracer les courbes : `plot_learning(g, results)`.

**Réponse.** Pas de question. Les courbes obtenues (1 000 000 d'épisodes par mode) sont dans `tp4/qtable-3.png` :

![Apprentissage 3×3, table](qtable-3.png)

### 1.4

Comparer les deux modes d'apprentissage :

- à partir de quel épisode l'agent bat-il le joueur aléatoire dans toutes les parties comme Noir ?
- pourquoi la table apprise contre l'adversaire aléatoire joue-t-elle mal comme Blanc ?
- que valent les taux de victoire contre le joueur parfait ? Le test `perfect` est-il vrai ?

**Réponse.**

- Comme Noir contre l'aléatoire, l'agent entraîné par self-play dépasse 99 % de victoires dès environ 90 000 épisodes (et n'en redescend plus) ; celui entraîné contre l'aléatoire met environ 150 000 épisodes pour dépasser 99 %, et environ 380 000 pour dépasser 99,9 %.
- Dans le mode `:random`, l'agent est toujours Noir : la table ne contient que des états où c'est à Noir de jouer (le nombre de coups joués, dans l'état, est pair). Les états rencontrés par Blanc (nombre de coups impair) ne sont jamais visités : la table n'a aucune clé de ce type (vérifié : 0 clé de parité impaire en mode `:random`, contre environ la moitié des clés en self-play), les valeurs sont à 0 et le coup glouton y est arbitraire. D'où environ 45 % de victoires comme Blanc contre un Noir aléatoire, contre environ 97,5 % pour la table de self-play.
- Contre le joueur parfait : comme Noir, la table de self-play gagne 1000 parties sur 1000 et sa politique gloutonne est parfaite (`perfect` est vrai, test exhaustif sur tous les états accessibles) ; la table entraînée contre l'aléatoire gagne 920 parties (3 nuls, 77 défaites) et `perfect` est faux. Comme Blanc, personne ne peut gagner contre le joueur parfait puisque Noir gagne (0 victoire sur 1000 parties pour les deux tables).
- En duel (10 % de coups aléatoires, 1000 parties), la table de self-play comme Noir bat la table apprise contre l'aléatoire 977–8–15, et comme Blanc perd 225–60–715 : l'avantage du premier joueur domine le duel, la comparaison avec le joueur parfait est plus parlante.

### 1.5

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (table apprise par self-play), `r` (table apprise contre l'aléatoire), `o` (joueur parfait) ou `n` (non), puis choisir sa couleur. Depuis une session Julia, avec `players` renvoyé par `experiment`, ou avec les agents entraînés par `train!` :

```julia
play_interactive(g, L)                           # contre l'agent L (vous êtes Blanc)
play_interactive(g, Optimal(g))                  # contre le joueur parfait
play_interactive(g, Optimal(g); human = :black)  # vous jouez Noir
```

Les intersections se notent `a1` à `c3` (colonnes a–c, lignes 1–3, la ligne 3 en haut) ; `p` (ou `pass`) pour passer, `q` pour quitter. Les pierres sont sur les intersections de la grille : `B` pour Noir, `W` pour Blanc, `+` pour une intersection vide (`B` en gras rouge et `W` en gras vert, si le terminal gère les couleurs).

**Réponse.** Pas de question (exercice pratique). Contre `Optimal(g)`, Blanc ne peut pas gagner (voir 1.6).

### 1.6

Battre le joueur parfait. Avec quelle couleur est-ce possible ? Quels coups faut-il jouer ?

**Réponse.** Avec **Noir** seulement, puisque la valeur du jeu est +1 : on ne peut pas battre le joueur parfait en jouant Blanc. En jouant Noir (`human = :black`), il faut ouvrir par un des coups gagnants (`b2`, `b1`, `a2`, `c2` ou `b3`, jamais un coin ni le passe), puis, après chaque réponse, choisir un coup `a` tel que `action_value(O, g, s, a) = 1`, c'est-à-dire un coup de valeur maximale donné par la solution exacte. Jouer un coin à l'ouverture perd (valeur −1) contre le joueur parfait.

## Exercice 2

Damier 5×5, réseau de neurones. Sur 5×5, il y a environ $3^{25} \approx 8{,}5\cdot 10^{11}$ configurations du damier : une table n'est plus envisageable. L'agent `NNQ` (`tp4/nnq.jl`) approche la fonction $Q(s,\cdot)$ par un réseau de neurones (*Flux*) qui prend en entrée quatre plans 5×5 (pierres du joueur qui joue, pierres de l'adversaire, « le dernier coup était une passe », numéro du coup divisé par $T$) et donne en sortie 26 valeurs : une par intersection, plus une pour passer.

On utilise le Q-learning avec approximation de fonction (*deep Q-network*, DQN) :

- les transitions $(s,a,r,s')$ sont stockées dans un tampon de rejeu (*replay buffer*), dans lequel on tire des lots au hasard ;
- on entraîne le réseau $Q_\theta$ par descente de gradient (Adam, perte de Huber) pour que $Q_\theta(s,a)$ approche la cible de Q-learning $y$ ;
- la cible $y$ est calculée avec un réseau figé $Q_{\theta^-}$ (le *réseau cible*), mis à jour progressivement : $\theta^- \leftarrow (1-\tau)\,\theta^- + \tau\,\theta$ ;
- le taux d'apprentissage décroît au cours de l'apprentissage.

### 2.1

Le réseau est fourni : deux couches cachées de 128 neurones (`relu`), une couche de sortie linéaire à `npass(g)` $= n^2+1$ valeurs. Compléter la ligne marquée `TBC` de `tp4/nnq.jl`, la cible de Q-learning, dans le pas de gradient (fonction `learn!`) sur un lot de $B$ transitions tirées au hasard :

```julia
    d = Float32.(L.done[ids]); r = L.r[ids]; sgn = L.sgn[ids]
    qmax = vec(maximum(L.target(X2) .- 1f9 .* (1 .- M2); dims = 1))   # max sur les coups légaux de s′
    y = r                                       # TBC : cible de Q-learning (d, sgn, qmax)
    loss, grads = Flux.withgradient(L.model) do m
        qsa = vec(sum(m(X) .* A; dims = 1))     # Q_θ(s, a) pour l'action jouée seulement
        Flux.Losses.huber_loss(qsa, y)
    end
```

Quelques indications : `d` vaut 1 si la partie est terminée après la transition, `sgn` vaut +1 en mode `:random` et −1 en mode `:self`, `A` est la matrice des actions jouées en codage « one-hot » (une colonne par transition), de sorte que `qsa` ne garde que $Q_\theta(s,a)$ pour l'action jouée. Justifier le terme `1f9 .* (1 .- M2)`.

**Réponse.**

```julia
    y = r .+ (1 .- d) .* sgn .* qmax
```

- La cible est `y = r` si la partie est terminée (`d = 1`), sinon `y = r + sgn * qmax` : `sgn = +1` en mode `:random` (l'état suivant est vu par l'agent, comme à la question 1.2) et `sgn = −1` en mode `:self` (l'état suivant est vu par l'adversaire, forme négamax).
- Pour mémoire, les deux autres lignes sont fournies : le réseau a deux couches cachées de 128 neurones (`relu`) et une couche de sortie linéaire, car $Q$ vaut dans $[-1, 1]$ et il n'y a pas de raison de la borner ; dans `m(X) .* A`, `A` est la matrice des actions jouées en codage « one-hot », donc la somme sur chaque colonne ne garde que $Q_\theta(s,a)$ pour l'action jouée, et les autres sorties n'interviennent pas dans la perte.
- Le terme `1f9 .* (1 .- M2)` retire un très grand nombre de $Q(s',a)$ pour les coups illégaux dans $s'$ (`M2` vaut 1 sur les coups légaux), pour que le maximum ne soit pris que sur les coups légaux : un coup illégal n'est jamais joué, sa valeur ne doit pas servir de cible.

### 2.2

Lancer l'apprentissage : `julia --project=tp4 tp4/nnq.jl 5`. Les paramètres `N`, `Nε`, `K` et `M` sont en fin de fichier (comme pour le 3×3) ; le constructeur `NNQ(g; lr, lr_end, τ, B, ...)` accepte aussi `lr`, `lr_end` (taux d'apprentissage au début et à la fin), `τ` (vitesse du réseau cible) et `B` (taille des lots). Le programme affiche en temps réel l'avancement, le pourcentage de victoires contre un joueur aléatoire (comme Noir et comme Blanc) et le temps écoulé :

```
[random] episode 5000/30000  (17 %): win rate vs random, as Black 95.3 %, as White 97.0 %   (40 s)
```

À la fin, il affiche un duel entre l'agent appris par self-play et celui appris contre l'aléatoire (victoires/nuls/défaites sur 1000 parties) et enregistre `tp4/nnq-5.png`.

**Réponse.** Pas de question. Les courbes obtenues (30 000 épisodes par mode) sont dans `tp4/nnq-5.png` :

![Apprentissage 5×5, réseau Q](nnq-5.png)

Le coût est d'environ 4 à 5 minutes par mode sur un PC ordinaire.

### 2.3

Comparer les deux modes : vitesse d'apprentissage, régularité des courbes (le mode `:self` s'effondre au début, pourquoi ?), niveau final, résultat du duel. Que se passe-t-il si l'on supprime la décroissance du taux d'apprentissage (`lr_end = lr`) ? Et si le réseau cible est recopié à chaque pas (`τ = 1`) ?

**Réponse.** Résultats (mises au point sur 4 graines, victoires contre l'aléatoire, mesurées sur 300 parties par couleur) :

- *Vitesse* : l'apprentissage contre l'aléatoire atteint 90 % de victoires dans les deux couleurs dès 2 000 à 2 500 épisodes ; le self-play met 5 000 à 6 000 épisodes pour dépasser 90 % une première fois et 9 000 à 28 000 pour s'y maintenir.
- *Régularité* : le self-play est instable. Il s'effondre à 10–30 % au début, tant que $\varepsilon$ est grand, puis connaît des creux passagers. Test : on remplace l'adversaire « le réseau lui-même » par une copie figée du réseau, rafraîchie tous les 2 000 épisodes (l'agent joue Noir ou Blanc avec probabilité 1/2 ; 3 graines, 30 000 épisodes). L'effondrement du début est atténué (minimum de 36 à 40 % de victoires contre l'aléatoire en jouant le plus mal des deux couleurs, contre 9 à 13 % en self-play) et les 90 % sont atteints plus tôt (4 000 épisodes contre 5 000 à 6 000). Mais la suite est moins bonne : davantage de creux sous 90 % et un niveau final plus faible (environ 88 à 93 % contre environ 96 à 97 % en self-play). Un adversaire qui change à chaque épisode explique donc en partie l'effondrement initial, pas l'ensemble de l'instabilité ; en fin d'apprentissage, le self-play est même plus régulier et plus fort que cette variante.
- *Niveau final* : les deux modes finissent vers 98 % contre l'aléatoire. Dans le duel final, l'agent de self-play bat celui entraîné contre l'aléatoire dans les deux couleurs, dans toutes les graines (environ 50 à 85 % de victoires, 14 à 40 % de défaites ; 751–3–246 et 761–40–199 dans la dernière exécution) : il est donc meilleur en duel, bien qu'il apprenne moins vite et moins régulièrement.
- *Sans décroissance du taux d'apprentissage* (`lr_end = lr`, une exécution en self-play, 30 000 épisodes) : 4 creux sous 90 % après l'épisode 15 000 (contre 1 avec la décroissance) et 91,7 % de victoires en moyenne sur les 10 dernières évaluations (contre 96,6 %). *Avec un réseau cible recopié à chaque pas* (`τ = 1`, une exécution) : l'apprentissage se dégrade, 36 % de victoires à la fin. Ce sont des exécutions uniques : elles indiquent l'effet, pas son ampleur.

### 2.4

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (agent appris par self-play), `r` (agent appris contre l'aléatoire) ou `n` (non), puis choisir sa couleur. Depuis une session Julia :

```julia
play_interactive(g, L)                  # contre l'agent L, entraîné avec train!
play_interactive(g, L; human = :black)  # vous jouez Noir
```

Les intersections se notent `a1` à `e5` (colonnes a–e, lignes 1–5, la ligne 5 en haut) ; `p` pour passer, `q` pour quitter. Contrairement au 3×3, aucun joueur parfait n'est fourni pour 5×5 : le jeu est résolu (référence [3]), mais ce calcul est bien plus lourd que la recherche exhaustive du 3×3.

**Réponse.** Pas de question (exercice pratique). Aucun joueur parfait n'est fourni pour 5×5 : le jeu est résolu [3], mais pas par une recherche aussi simple que celle du 3×3.

### 2.5

Jouer plusieurs parties contre chacun des deux agents, comme Noir et comme Blanc. Lequel est le plus difficile à battre ? Comparer avec le résultat du duel affiché à la fin de l'apprentissage.

**Réponse.** À faire par l'étudiant. Le duel affiché à la fin donne l'ordre attendu : l'agent appris par self-play est le plus difficile à battre, dans les deux couleurs ; l'agent appris contre l'aléatoire est plus facile, surtout comme Blanc.

## Exercice 3 (bonus)

L'agent `HAlpha0L` (`tp4/halpha0l.jl`, « home-made AlphaZero light ») n'apprend pas de fonction Q. Un réseau à deux têtes $f_\theta(s) = (p, v)$ donne une *politique* $p(s,\cdot)$ (probabilités a priori des coups) et une *valeur* $v(s) \in [-1, 1]$ (résultat espéré pour le joueur qui doit jouer). Une recherche arborescente de Monte-Carlo (MCTS) les utilise pour choisir chaque coup : depuis la position $s$, on fait `nsim` simulations. Une simulation descend dans l'arbre en choisissant, dans chaque nœud, le coup qui maximise le score PUCT

$$ \frac{W(s,a)}{N(s,a)} + c \, p(s,a) \, \frac{\sqrt{\sum_b N(s,b)}}{1 + N(s,a)}, $$

où $N(s,a)$ est le nombre de passages par $(s,a)$ et $W(s,a)$ la somme des valeurs obtenues (le premier terme vaut 0 si $N(s,a) = 0$), jusqu'à une position nouvelle, évaluée par le réseau (pas de partie jouée au hasard) ; la valeur obtenue remonte le long du chemin. Le coup joué est tiré selon les nombres de visites $N(s,\cdot)$.

L'apprentissage imite la recherche et le résultat de la partie : à la fin de chaque partie, chaque position $s$ rencontrée est stockée avec $\pi(s,\cdot) = N(s,\cdot)/\sum_b N(s,b)$ (nombres de visites à la racine) et $z$ = résultat de la partie pour le joueur qui doit jouer dans $s$ ; le réseau minimise l'entropie croisée entre $p(s,\cdot)$ et $\pi$, plus $(v(s) - z)^2$, sur des lots tirés au hasard. Les deux modes sont les mêmes que pour les autres agents (`:self` : le réseau joue les deux couleurs, comme AlphaZero ; `:random` : l'agent joue Noir contre un adversaire aléatoire).

### 3.1

Compléter les trois lignes marquées `TBC` de `tp4/halpha0l.jl` : le choix du coup par le score PUCT dans `simulate!`, la valeur remontée (dans `simulate!`, qui renvoie la valeur de la position pour le joueur qui doit y jouer), et le signe de $z$ dans `episode!` :

```julia
    a = node.A[1]            # TBC : le coup légal qui maximise le score PUCT (node.P, node.N, node.W, c, Ntot)
    s1, done, r = step(g, s, a)
    v = done ? Float32(r) : simulate!(net, g, tree, s1, c)   # TBC : valeur du coup a pour le joueur qui joue dans s
    ...
        z = result           # TBC : en mode :self, le joueur qui doit jouer alterne d'une position à l'autre
```

Justifier chacun des signes.

**Réponse.**

```julia
    score(a) = (node.N[a] > 0 ? node.W[a] / node.N[a] : 0f0) + c * node.P[a] * sqrt(Ntot) / (1 + node.N[a])
    a = node.A[argmax(score.(node.A))]
    s1, done, r = step(g, s, a)
    v = done ? Float32(r) : -simulate!(net, g, tree, s1, c)

        z = mode == :self ? result * (-1)^(length(hist) - i) : result
```

- Score : le premier terme est la valeur moyenne du coup obtenue jusqu'ici (exploitation), le second est d'autant plus grand que le coup est jugé bon a priori par le réseau et peu visité (exploration).
- Remontée : `simulate!` renvoie la valeur de la position pour le joueur qui doit y jouer. Après le coup $a$, l'état $s_1$ est vu par l'adversaire : la valeur de $s_1$ pour nous est l'opposée de celle que renvoie `simulate!(…, s1, …)` (jeu à somme nulle). Si la partie est terminée, `r` est déjà le résultat pour celui qui vient de jouer. Les valeurs `W[a]` d'un nœud sont ainsi toutes du point de vue du joueur qui joue dans ce nœud.
- $z$ : `result` est le résultat pour le joueur qui a joué le dernier coup, c'est-à-dire celui qui joue dans la dernière position de la partie. Les joueurs alternent d'une position à l'autre : pour la position numéro $i$ sur $L$, $z = \text{result}\cdot (-1)^{L-i}$. En mode `:random`, toutes les positions stockées sont celles de l'agent, donc $z = \text{result}$ (résultat de l'agent).

### 3.2

Lancer l'apprentissage, d'abord sur 3×3 (`julia --project=tp4 tp4/halpha0l.jl 3`) puis sur 5×5. Relever le nombre de parties nécessaires et la durée par rapport à `QTable` (3×3) et à `NNQ` (5×5). Pour `HAlpha0L`, l'évaluation joue avec la recherche : elle coûte plus cher, d'où un `M` plus petit.

**Réponse.** Sur 3×3, 1 000 parties par mode (environ 10 à 20 secondes) suffisent à gagner environ 100 % des parties contre l'aléatoire comme Noir et 99 % comme Blanc. L'agent appris par self-play est parfait : il gagne 1000 parties sur 1000 comme Noir contre le joueur parfait (`perfect` est vrai) ; celui appris contre l'aléatoire ne l'est pas (696 victoires sur 1000 comme Noir contre le joueur parfait, `perfect` faux). Sur 5×5, 2 000 parties par mode (environ 65 secondes) donnent 92 à 98 % de victoires contre l'aléatoire (mesures sur 50 parties par couleur, donc bruitées). À comparer : la table 3×3 demande 1 000 000 d'épisodes (environ 13 secondes, car chaque épisode est très bon marché), et `NNQ` sur 5×5 demande 30 000 épisodes (environ 4 minutes). L'agent apprend avec bien moins de parties parce que la recherche produit, pour chaque position, une cible bien meilleure qu'un coup joué au hasard avec ε ; le coût est dans chaque coup (nsim évaluations du réseau).

Courbes obtenues, 3×3 (1 000 parties par mode) puis 5×5 (2 000 parties par mode) :

![Apprentissage 3×3, HAlpha0L](halpha0l-3.png)

![Apprentissage 5×5, HAlpha0L](halpha0l-5.png)

### 3.3

Comparer `HAlpha0L` et `NNQ` sur 5×5 en duel, avec `duel(g, policy(H, g; ε = 0.1), policy(A, g; ε = 0.1), 300, rng, true)` (puis comme Blanc). Quel est l'effet du nombre de simulations de jeu `H.nplay` (essayer 40 et 200), sans réentraîner ? Même question avec `HAlpha0L(g; sym = false)` : à chaque tirage d'un lot, `sym = true` applique à chaque exemple une des 8 symétries du damier : l'identité, les rotations d'angle $\pi/2$ et $3\pi/2$, la symétrie centrale (rotation d'angle $\pi$) et les 4 symétries axiales (par rapport aux deux médianes et aux deux diagonales). Ces 8 transformations forment le groupe diédral $D_4$ du carré, d'ordre 8, engendré par une rotation d'angle $\pi/2$ et une symétrie axiale. Elles conservent les règles du go : la position transformée a la même valeur, et la politique se transforme par la même permutation des intersections. Cela multiplie les données d'apprentissage. Quelles sont les limites de la comparaison « victoires contre l'aléatoire » ?

**Réponse.** Résultats pour quatre graines (300 parties par couleur, 10 % de coups aléatoires ; `HAlpha0L` avec `sym = true` entraîné 2 000 parties en self-play contre `NNQ` entraîné 30 000 épisodes en self-play, avec la même graine ; victoires–nuls–défaites de `HAlpha0L`) :

| graine | `nplay` | comme Noir | comme Blanc |
|---|---|---|---|
| 1 | 40 | 255–10–35 | 211–20–69 |
| 1 | 200 | 258–9–33 | 235–10–55 |
| 2 | 40 | 221–11–68 | 219–14–67 |
| 2 | 200 | 233–16–51 | 255–4–41 |
| 3 | 40 | 226–9–65 | 192–12–96 |
| 3 | 200 | 243–7–50 | 99–6–195 |
| 4 | 40 | 240–14–46 | 121–8–171 |
| 4 | 200 | 248–12–40 | 160–11–129 |

En moyenne sur les quatre graines, `HAlpha0L` gagne 78 % des parties comme Noir et 61 % comme Blanc avec 40 simulations, 82 % et 62 % avec 200. Il fait donc au moins aussi bien que `NNQ`, avec 15 fois moins de parties d'apprentissage et environ quatre fois moins de temps (une minute contre quatre), mais avec un coût plus élevé à chaque coup (`nplay` évaluations du réseau). La variance entre graines est importante : `HAlpha0L` perd dans 2 cas sur 16 (graine, `nplay`, couleur), comme Blanc (graine 4 avec 40 simulations, graine 3 avec 200), et passer de 40 à 200 simulations n'améliore pas régulièrement le résultat : l'effet de `nplay` est du même ordre que l'écart entre graines. Il faut donc plusieurs graines avant de conclure. L'effet de `sym` n'a pas été remesuré sur plusieurs graines. Une mesure antérieure, sur une seule graine et 300 parties, confrontait directement les deux versions de `HAlpha0L` (même entraînement de 2 000 parties) : la version avec symétries gagnait 258–5–37 comme Noir et 173–10–117 comme Blanc avec 40 simulations, 261–9–30 et 220–9–71 avec 200 ; c'est un ordre de grandeur, pas une preuve. Contre l'aléatoire, un réseau non entraîné avec quelques dizaines de simulations gagne déjà souvent (de l'ordre de 75 à 95 % en quelques dizaines de parties), et tous les agents plafonnent vers 98 % : ce n'est pas un test discriminant, il faut comparer les agents entre eux (ou à un joueur de référence, comme `Optimal` sur 3×3).

## Références

1. Règles du go : [Rules of Go (Wikipédia)](https://en.wikipedia.org/wiki/Rules_of_Go). Les règles de base y sont celles de Tromp et Taylor, avec comptage par aire, comme ci-dessus (voir aussi [tromp.github.io/go.html](https://tromp.github.io/go.html)).
2. Komi : [Komi (Wikipédia)](https://en.wikipedia.org/wiki/Komi_(Go)).
3. Résolution du cas 5×5 : E. C. D. van der Werf, H. J. van den Herik, J. W. H. M. Uiterwijk, *Solving Go on small boards*, ICGA Journal 26(2), 92–107, 2003, [doi:10.3233/ICG-2003-26205](https://doi.org/10.3233/ICG-2003-26205). Le programme MIGOS y résout tous les damiers carrés vides jusqu'à 5×5. Pour le résultat (victoire de Noir avec tout le damier sur 5×5), voir E. C. D. van der Werf, M. H. M. Winands, [*Solving Go for rectangular boards*](https://project.dke.maastrichtuniversity.nl/games/files/articles/SolvingGoICGA2009.pdf), ICGA Journal, 2009. Ces résultats portent sur des règles légèrement différentes des nôtres (superko, pas de limite de coups).
4. Q-learning : C. J. C. H. Watkins, P. Dayan, *Q-learning*, Machine Learning 8(3–4), 279–292, 1992, [doi:10.1007/BF00992698](https://doi.org/10.1007/BF00992698). On y démontre que le Q-learning converge vers les valeurs optimales des actions, à condition que toutes les actions soient essayées dans tous les états et que les valeurs soient représentées par une table.
5. Q-learning avec un réseau de neurones (DQN) : V. Mnih et al., *Human-level control through deep reinforcement learning*, Nature 518, 529–533, 2015, [doi:10.1038/nature14236](https://doi.org/10.1038/nature14236).
6. AlphaGo : D. Silver et al., *Mastering the game of Go with deep neural networks and tree search*, Nature 529, 484–489, 2016, [doi:10.1038/nature16961](https://doi.org/10.1038/nature16961).
7. AlphaGo Zero : D. Silver et al., *Mastering the game of Go without human knowledge*, Nature 550, 354–359, 2017, [doi:10.1038/nature24270](https://doi.org/10.1038/nature24270).
8. AlphaZero : D. Silver et al., *A general reinforcement learning algorithm that masters chess, shogi, and Go through self-play*, Science 362(6419), 1140–1144, 2018, [doi:10.1126/science.aar6404](https://doi.org/10.1126/science.aar6404).
9. Histoire du go : [History of Go (Wikipédia)](https://en.wikipedia.org/wiki/History_of_Go).
10. Noms du jeu : [Weiqi (Wikipédia)](https://en.wikipedia.org/wiki/Weiqi), section « Names of the game ».
11. Ko : [劫 (Jisho)](https://jisho.org/word/%E5%8A%AB) (sens japonais : kalpa et ko) ; [劫 (Wiktionnaire anglais)](https://en.wiktionary.org/wiki/%E5%8A%AB) (sens chinois).
12. Match AlphaGo – Lee Sedol (Séoul, 9–15 mars 2016, victoire d'AlphaGo 4 à 1) : [AlphaGo's ultimate challenge (Google DeepMind)](https://blog.google/technology/ai/alphagos-ultimate-challenge/).


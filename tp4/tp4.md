![PNS](http://caillau.perso.math.cnrs.fr/logo-pns.png)
## MAM5-INUM - Commande optimale
# **TP 4 - Let’s go**

*Q-learning pour le jeu de go sur de petits damiers (3×3 et 5×5).*

On apprend à jouer au go sur de petits damiers par *Q-learning* : avec une table de valeurs sur le damier 3×3 (exercice 1), puis avec un réseau de neurones sur le damier 5×5 (exercice 2). Dans les deux cas, on compare deux façons d'apprendre : contre un adversaire aléatoire (`:random`), ou en jouant contre soi-même (`:self`).

## Organisation

Les fichiers à compléter sont dans le dossier `tp4/` :

- `go3.jl` : damier 3×3, Q-table (exercice 1) ;
- `go5nn.jl` : damier 5×5, réseau de neurones (exercice 2) ;
- l'environnement Julia est décrit par `tp4/Project.toml` (paquets `Plots` et `Flux`).

Première installation (quelques minutes, de l'ordre de 3 Go de paquets) :

```
julia --project=tp4 -e 'using Pkg; Pkg.instantiate()'
```

Lancement d'un fichier (depuis la racine du dépôt) :

```
julia --project=tp4 tp4/go3.jl
```

Pour garder la main après l'apprentissage (jouer, tracer, inspecter les résultats), ajouter l'option `-i` : `julia --project=tp4 -i tp4/go3.jl`. Les variables `Qs` (ou `models` pour le 5×5) et `results` sont alors disponibles dans la session.

Dans le code, les lignes à compléter sont repérées par le mot `TBC` (*to be completed*) ; avant de les compléter, les fichiers s'exécutent, mais n'apprennent rien.

## Les règles du go sur un damier n×n

Le go se joue sur un damier (*goban*) de n×n intersections, par deux joueurs, Noir et Blanc. Noir commence ; les joueurs jouent ensuite à tour de rôle, en posant une pierre de leur couleur sur une intersection vide, ou en passant.

- **Chaînes et libertés.** Deux pierres de même couleur sont connectées si elles occupent des intersections voisines (haut, bas, gauche, droite). Une *chaîne* est un ensemble maximal de pierres connectées. Ses *libertés* sont les intersections vides voisines d'une de ses pierres.
- **Capture.** Quand un joueur pose une pierre, toutes les chaînes adverses qui n'ont plus aucune liberté sont retirées du damier.
- **Suicide.** Un coup qui laisserait sa propre chaîne sans liberté (après les captures éventuelles) est interdit.
- **Ko.** Il est interdit de rendre au damier une position qu'il a déjà eue (règle du *superko positionnel*). Cela évite les cycles de prises et reprises sans fin.
- **Fin de partie.** La partie s'arrête après deux passes consécutives.
- **Score.** Dans le *comptage par aire* (règles chinoises, règles de Tromp–Taylor), le score d'un joueur est le nombre de ses pierres sur le damier, plus le nombre d'intersections vides qui ne touchent que ses pierres. Le gagnant est celui dont le score est le plus grand. (Dans le *comptage par territoire* des règles japonaises, on compte les intersections vides entourées et les prisonniers ; les résultats sont presque toujours les mêmes.)
- **Komi.** Jouer en premier est un avantage. Pour le compenser, on ajoute au score de Blanc un nombre de points fixé avant la partie, le *komi* : 6,5 points en règles japonaises et coréennes, 7,5 en règles chinoises, sur un damier 19×19. On choisit une valeur non entière pour qu'il n'y ait pas de partie nulle.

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

Dans `go3.jl`, les ex æquo sont départagés au hasard. C'est la politique que l'on évalue (contre un joueur aléatoire, contre le joueur parfait) et avec laquelle la machine joue. Pendant l'apprentissage, on utilise la politique *ε-gloutonne* : avec la probabilité ε, on joue un coup légal au hasard (exploration), sinon le coup glouton ; ε décroît au cours de l'apprentissage.

Le Q-learning [4] n'est pas utilisé tel quel par AlphaGo [6], ni par AlphaGo Zero et AlphaZero [7, 8], mais il appartient à la même famille de méthodes d'apprentissage par renforcement : une fonction Q permet de calculer une politique (la politique gloutonne ci-dessus), et l'on retrouve dans ces programmes le self-play et l'approximation par réseaux de neurones. L'exercice 2 reprend les idées du DQN [5] (réseau de neurones pour Q, tampon de rejeu, réseau cible). AlphaGo, lui, n'apprend pas de fonction Q : il combine un *réseau de politique* (appris d'abord sur des parties d'experts, puis amélioré par apprentissage par renforcement en jouant contre lui-même), un *réseau de valeur* qui évalue les positions, et une recherche arborescente de Monte-Carlo (MCTS) qui les utilise. AlphaGo Zero et AlphaZero apprennent uniquement par self-play, sans partie humaine, avec un seul réseau (politique et valeur) qui guide la recherche. Le mode `:self` de ce TP en est la version minimale : la même idée de self-play, mais sans recherche, avec une fonction Q à la place de la politique et de la valeur, et sur un damier minuscule.

## Exercice 1

Damier 3×3, Q-table. Le fichier `tp4/go3.jl` contient les règles (état, `step`, `legal`), une *solution exacte* du jeu par recherche négamax (`V`, `action_value`, `optimal_move`) et l'apprentissage. La Q-table est un dictionnaire dont les clés sont les couples (état, action) ; une action est une intersection (numérotée de 1 à 9) ou `0` pour passer.

### 1.1

Lancer `V(START)` et `[action_value(START, a) for a in legal(START)]` (par exemple avec `julia -i`). Que signifient ces valeurs ? Qui gagne avec un jeu parfait ? Quels sont les premiers coups gagnants ?

### 1.2

Compléter les trois lignes marquées `TBC`. Dans chacune, on met à jour `Q[(s, a)]` par la règle du Q-learning, avec le pas `α` ; la fonction `maxq(Q, s)` donne le maximum de `Q(s, ·)` sur les coups légaux de `s`.

```julia
# partie terminée après le coup a, de résultat r (vu du joueur qui vient de jouer)
terminal!(Q, s, a, r, α) = (Q[(s, a)] = q(Q, s, a))     # TBC

# l'agent (Noir) contre un adversaire aléatoire
function episode_random!(Q, α, ε, rng)
    s = START
    while true
        a = choose(Q, s, ε, rng)
        s1, done, r = step(s, a)
        if done
            terminal!(Q, s, a, r, α); return
        end
        s2, done, r2 = step(s1, random_move(s1, rng))   # réponse aléatoire
        if done
            terminal!(Q, s, a, -r2, α); return
        end
        Q[(s, a)] = q(Q, s, a)                  # TBC : s2 est vu par l'agent
        s = s2
    end
end

# l'agent contre lui-même (même table pour les deux couleurs)
function episode_self!(Q, α, ε, rng)
    s = START
    while true
        a = choose(Q, s, ε, rng)
        s1, done, r = step(s, a)
        if done
            terminal!(Q, s, a, r, α); return
        end
        Q[(s, a)] = q(Q, s, a)                  # TBC : s1 est vu par l'ADVERSAIRE
        s = s1
    end
end
```

Justifier en particulier pourquoi les deux mises à jour non terminales ne sont pas les mêmes.

### 1.3

Lancer l'apprentissage : `julia --project=tp4 tp4/go3.jl`. Les paramètres sont en tête de la partie `main` du fichier : `N` épisodes par mode, une évaluation tous les `K` épisodes sur `M` parties par couleur, et `MODES = (:random, :self)` pour choisir le mode d'apprentissage (`:random`, `:self`, ou les deux). Pendant l'apprentissage, le programme affiche en temps réel l'avancement et le pourcentage de victoires de la politique gloutonne contre un joueur aléatoire, comme Noir et comme Blanc :

```
[random] episode 10000/1000000  (1 %): win rate vs random, as Black 85.9 %, as White 44.0 %
```

À la fin, il affiche des statistiques (taille de la table, victoires contre le joueur parfait, test exhaustif `perfect(Q)`) et enregistre `go3.png`. Pour retracer les courbes d'apprentissage : `plot_learning(results)`.

### 1.4

Comparer les deux modes d'apprentissage :

- à partir de quel épisode l'agent bat-il le joueur aléatoire dans toutes les parties comme Noir ?
- pourquoi la table apprise contre l'adversaire aléatoire joue-t-elle mal comme Blanc ?
- que valent les taux de victoire contre le joueur parfait ? Le test `perfect(Q)` est-il vrai ?

### 1.5

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (table apprise par self-play), `r` (table apprise contre l'aléatoire), `o` (joueur parfait) ou `n` (non), puis choisir sa couleur. On peut aussi, après un lancement avec `-i`, appeler à la main la fonction `play_interactive`. Les intersections se notent `a1` à `c3` (colonnes a–c, lignes 1–3, la ligne 3 en haut) ; `p` (ou `pass`) pour passer, `q` pour quitter. Par défaut, vous jouez Blanc (en second) ; `human = :black` pour jouer Noir.

```julia
play_interactive(Qs[:self])                     # contre la table apprise par self-play
play_interactive(Qs[:random])                   # contre la table apprise contre l'aléatoire
play_interactive(:optimal)                      # contre le joueur parfait (vous êtes Blanc)
play_interactive(:optimal; human = :black)      # contre le joueur parfait (vous êtes Noir)
```

### 1.6

Battre le joueur parfait. Avec quelle couleur est-ce possible ? Quels coups faut-il jouer ?

## Exercice 2

Damier 5×5, réseau de neurones. Sur 5×5, il y a environ 3^25 ≈ 8,5·10^11 configurations du damier : une table n'est plus envisageable. La fonction Q(s, ·) est approchée par un réseau de neurones (*Flux*) qui prend en entrée quatre plans 5×5 (pierres du joueur qui joue, pierres de l'adversaire, « le dernier coup était une passe », numéro du coup divisé par T) et donne en sortie 26 valeurs : une par intersection, plus une pour passer.

On utilise le Q-learning avec approximation de fonction (*deep Q-network*, DQN) :

- les transitions (s, a, r, s′) sont stockées dans un tampon de rejeu (*replay buffer*), dans lequel on tire des lots au hasard ;
- on entraîne le réseau Q<sub>θ</sub> par descente de gradient (Adam, perte de Huber) pour que Q<sub>θ</sub>(s, a) approche la cible de Q-learning y ;
- la cible y est calculée avec un réseau figé Q<sub>θ⁻</sub> (le *réseau cible*), mis à jour progressivement : θ⁻ ← (1 − τ) θ⁻ + τ θ ;
- le taux d'apprentissage décroît au cours de l'apprentissage.

### 2.1

Compléter les trois lignes marquées `TBC` de `tp4/go5nn.jl` :

```julia
# réseau : 100 entrées (4 plans 5×5 aplatis), NA = 26 sorties
make_model() = Chain(Flux.flatten, Dense(4n * n => NA))     # TBC : ajouter des couches cachées

# un pas de gradient sur un lot de B transitions tirées au hasard
function learn!(model, target, opt, R::Replay, sgn, B, rng)
    ids = rand(rng, 1:R.len, B)
    X = features(R.s[ids]); X2 = features(R.s2[ids])
    A = zeros(Float32, NA, B); M2 = zeros(Float32, NA, B)
    for (j, i) in enumerate(ids)
        A[R.a[i], j] = 1; M2[:, j] .= R.m2[i]     # A : actions jouées (one-hot), M2 : coups légaux dans s′
    end
    d = Float32.(R.done[ids]); r = R.r[ids]
    qmax = vec(maximum(target(X2) .- 1f9 .* (1 .- M2); dims = 1))   # max sur les coups légaux de s′
    y = r                                       # TBC : cible de Q-learning (d, sgn, qmax)
    loss, grads = Flux.withgradient(model) do m
        qsa = vec(sum(m(X); dims = 1))          # TBC : Q_θ(s, a) pour l'action jouée seulement
        Flux.Losses.huber_loss(qsa, y)
    end
    Flux.update!(opt, model, grads[1])
    return loss
end
```

Quelques indications : `d` vaut 1 si la partie est terminée après la transition, `sgn` vaut +1 en mode `:random` et −1 en mode `:self`. Une couche dense s'écrit `Dense(m => k, relu)`, et le produit terme à terme `m(X) .* A` ne garde, dans chaque colonne, que la sortie de l'action jouée. Justifier le terme `1f9 .* (1 .- M2)`.

### 2.2

Lancer l'apprentissage : `julia --project=tp4 tp4/go5nn.jl`. Les paramètres `N`, `Nε`, `K`, `M` et `MODES` sont en tête de la partie `main` (comme pour le 3×3) ; `train` accepte aussi les options `lr`, `lr_end` (taux d'apprentissage au début et à la fin), `τ` (vitesse du réseau cible), `B` (taille des lots). Le programme affiche en temps réel l'avancement, le pourcentage de victoires contre un joueur aléatoire (comme Noir et comme Blanc) et le temps écoulé :

```
[random] episode 5000/30000  (17 %): win rate vs random, as Black 95.3 %, as White 97.0 %   (40 s)
```

À la fin, il affiche un duel entre le réseau appris par self-play et celui appris contre l'aléatoire (victoires/nuls/défaites sur 1000 parties) et enregistre `go5nn.png` ; `plot_learning(results)` retrace les courbes.

### 2.3

Comparer les deux modes : vitesse d'apprentissage, régularité des courbes (le mode `:self` s'effondre au début, pourquoi ?), niveau final, résultat du duel. Que se passe-t-il si l'on fixe `lr_end = lr` et `τ = 0` (pas de décroissance, copie du réseau cible tous les `C` pas) ?

### 2.4

Jouer contre la machine. À la fin de l'apprentissage, si le programme est lancé depuis un terminal, il propose une partie : taper `s` (réseau appris par self-play), `r` (réseau appris contre l'aléatoire) ou `n` (non), puis choisir sa couleur. On peut aussi, avec `julia --project=tp4 -i tp4/go5nn.jl`, appeler `play_interactive` à la main :

```julia
play_interactive(models[:self])                 # contre le réseau appris par self-play
play_interactive(models[:random])               # contre le réseau appris contre l'aléatoire
play_interactive(models[:self]; human = :black) # vous jouez Noir
```

Les intersections se notent `a1` à `e5` (colonnes a–e, lignes 1–5, la ligne 5 en haut) ; `p` pour passer, `q` pour quitter. Contrairement au 3×3, aucun joueur parfait n'est fourni pour 5×5 : le jeu est résolu (référence [3]), mais ce calcul est bien plus lourd que la recherche exhaustive du 3×3.

### 2.5

Jouer plusieurs parties contre chacun des deux réseaux, comme Noir et comme Blanc. Lequel est le plus difficile à battre ? Comparer avec le résultat du duel affiché à la fin de l'apprentissage.

## Références

1. Règles du go : [Rules of Go (Wikipédia)](https://en.wikipedia.org/wiki/Rules_of_Go). Les règles de base y sont celles de Tromp et Taylor, avec comptage par aire, comme ci-dessus (voir aussi [tromp.github.io/go.html](https://tromp.github.io/go.html)).
2. Komi : [Komi (Wikipédia)](https://en.wikipedia.org/wiki/Komi_(Go)).
3. Résolution du cas 5×5 : E. C. D. van der Werf, H. J. van den Herik, J. W. H. M. Uiterwijk, *Solving Go on small boards*, ICGA Journal 26(2), 92–107, 2003, [doi:10.3233/ICG-2003-26205](https://doi.org/10.3233/ICG-2003-26205). Le programme MIGOS y résout tous les damiers carrés vides jusqu'à 5×5. Pour le résultat (victoire de Noir avec tout le damier sur 5×5), voir E. C. D. van der Werf, M. H. M. Winands, [*Solving Go for rectangular boards*](https://project.dke.maastrichtuniversity.nl/games/files/articles/SolvingGoICGA2009.pdf), ICGA Journal, 2009. Ces résultats portent sur des règles légèrement différentes des nôtres (superko, pas de limite de coups).
4. Q-learning : C. J. C. H. Watkins, P. Dayan, *Q-learning*, Machine Learning 8(3–4), 279–292, 1992, [doi:10.1007/BF00992698](https://doi.org/10.1007/BF00992698). On y démontre que le Q-learning converge vers les valeurs optimales des actions, à condition que toutes les actions soient essayées dans tous les états et que les valeurs soient représentées par une table.
5. Q-learning avec un réseau de neurones (DQN) : V. Mnih et al., *Human-level control through deep reinforcement learning*, Nature 518, 529–533, 2015, [doi:10.1038/nature14236](https://doi.org/10.1038/nature14236).
6. AlphaGo : D. Silver et al., *Mastering the game of Go with deep neural networks and tree search*, Nature 529, 484–489, 2016, [doi:10.1038/nature16961](https://doi.org/10.1038/nature16961).
7. AlphaGo Zero : D. Silver et al., *Mastering the game of Go without human knowledge*, Nature 550, 354–359, 2017, [doi:10.1038/nature24270](https://doi.org/10.1038/nature24270).
8. AlphaZero : D. Silver et al., *A general reinforcement learning algorithm that masters chess, shogi, and Go through self-play*, Science 362(6419), 1140–1144, 2018, [doi:10.1126/science.aar6404](https://doi.org/10.1126/science.aar6404).

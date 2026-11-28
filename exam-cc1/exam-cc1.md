![PNS](https://raw.githubusercontent.com/pns-mam/mi1/master/logo-pns.png)

## MAM5 / M2 INUM

# **Commande optimale**

# **2026-27**

# **Exam CC no. 1 : corrigé**

**Durée 2H00. Pas de documents autorisés. Tous les exercices sont indépendants. Le barème prévisionnel est indiqué pour chaque exercice.**

## Exercice 1 (6 points)

On considère le problème à temps final $t_f > 0$ fixé

$$ \int_0^{t_f} (x_1^2(t)+2u_1^2(t)+u_2^2(t))\,\mathrm{d}t \to \min $$

pour la dynamique

$$ \dot{x}_1(t) = x_2(t)+u_1(t),\quad
   \dot{x}_2(t) = -x_1(t)+u_2(t),\quad t \in [0,t_f], $$

où $x(t)$ et $u(t)$ sont dans $\mathbf{R}^2$, où $x(0)=x_0$ est fixé, et où la condition terminale est

$$ x_1(t_f) - x_2(t_f) = 1. $$

### 1.1

Donner le hamiltonien du problème, en fonction de l'état $x$, du contrôle $u$, de l'adjoint $p$ et du scalaire $p^0$.

**Réponse.** $H(x,p,u) = p^0(x_1^2+2u_1^2+u_2^2)+p_1(x_2+u_1)+p_2(-x_1+u_2)$

### 1.2

Supposer, par l'absurde que $p^0 = 0$, et montrer qu'alors $p$ doit être identiquement nul. Conclure.

**Réponse.** Si $p^0 = 0$, le hamiltonien $H = p_1(x_2+u_1)+p_2(-x_1+u_2)$ est affine en $u$ et doit être maximisé *sans contrainte* sur $u \in \mathbf{R}^2$, ce qui impose $p_1 = p_2 = 0$ presque partout (donc partout, par continuité de $p$). Le couple $(p,p^0)$ serait alors nul, ce qui est impossible. On a donc $p^0 \neq 0$ (cas normal) et, comme $p^0 \leq 0$, on peut normaliser $p^0 = -1/2$.

### 1.3

On pose $p^0 =-1/2$ pour la suite. Déterminer le système adjoint.

**Réponse.** $\dot{p}_1 = -\dfrac{\partial H}{\partial x_1} = x_1 + p_2$, $\quad \dot{p}_2 = -\dfrac{\partial H}{\partial x_2} = -p_1$

### 1.4

Écrire les conditions de transversalité.

**Réponse.** L'état initial et le temps final sont fixés, donc aucune condition sur $p(0)$. La condition terminale s'écrit $g(x(t_f)) = 0$ avec $g(x) = x_1 - x_2 - 1$, d'où $p(t_f) = \lambda\,(1,-1)$ avec $\lambda \in \mathbf{R}$, soit $p_1(t_f) + p_2(t_f) = 0$.

### 1.5

Déterminer le contrôle en fonction de l'état et de l'état adjoint à l'aide de la condition de maximisation.

**Réponse.** $H$ est strictement concave en $u$ (car $p^0 < 0$), et $\dfrac{\partial H}{\partial u_1} = -2u_1 + p_1 = 0$, $\dfrac{\partial H}{\partial u_2} = -u_2 + p_2 = 0$, d'où $u(t) = (p_1(t)/2,\,p_2(t))$.

## Exercice 2 (10 points)

On considère le problème de navigation en temps minimal 

$$ \dot{x}(t)=w+\cos\theta(t),\quad
   \dot{y}(t)=\sin\theta(t),\quad
   \dot{\theta}(t)=u(t),\quad t \in [0,t_f], $$
   
où le vecteur position $(x(t),y(t))$ appartient à $\mathbf{R}^2$, l'argument de la
vitesse $\theta(t)$ à $\mathbf{R}$, et où $w \in \mathbf{R}$ est une constante fixée.
On ajoute la contrainte $|u(t)| \leq 1$ ainsi que des conditions aux limites

$$(x(0),y(0),\theta(0)) = (x_0,y_0,\theta_0),\quad
   (x(t_f),y(t_f),\theta(t_f)) = (x_f,y_f,\theta_f). $$
   
### 2.1

Montrer que si $|w| \geq 1$, le problème n'admet pas nécessairement
de solution.

**Réponse.** Prenons par exemple $w=1$, $x_0=0$ et $x_f=-1$ : comme $\dot{x}(t) = 1 + \cos\theta(t) \geq 0$, on ne pourra pas atteindre $x_f$ et l'ensemble des contraintes est vide.

### 2.2

On suppose désormais $w \in [0,1[$, et on note $p=(p_x,p_y,p_\theta)$ l'état adjoint. Écrire le hamiltonien du problème en fonction de l'état, du contrôle, de $p$ et de $p^0$.

**Réponse.** $H = p^0 + p_x(w + \cos\theta) + p_y\sin\theta + p_\theta u$

### 2.3

Écrire le système différentiel vérifié par l'état adjoint et montrer que $p_x$ et $p_y$ sont constants.

**Réponse.**

$$ \dot{p}_x(t) = 0,\quad \dot{p}_y(t) = 0,\quad \dot{p}_\theta(t) = p_x(t)\sin\theta(t) - p_y(t)\cos\theta(t), $$

d'où la constance de $p_x$ et $p_y$.

### 2.4

Appliquer la condition de maximisation pour déterminer les contrôles optimaux.

**Réponse.** On a presque partout $u(t) = \text{sgn}(p_\theta(t))$ si $p_\theta(t) \neq 0$.

### 2.5

En déduire que, le long d'une extrémale optimale, on a

$$ 0 = p^0 + p_x w + p_x\cos\theta(t) + p_y\sin\theta(t) + |p_\theta(t)|,\quad t \in [0,t_f]. $$ 

**Réponse.** Comme on est en temps minimal avec temps final libre, $H=0$ le long d'une extrémale et, par maximisation, $p_\theta(t)u(t) = |p_\theta(t)|$.

### 2.6

On suppose désormais $(p_x,p_y) \neq (0,0)$ et on pose $(p_x,p_y)=(\cos\psi,\sin\psi)$. Montrer que

$$ |p_\theta(t)|-\gamma =-\cos(\theta(t)-\psi),\quad \dot{p}_\theta(t) = \sin(\theta(t)-\psi), $$

où $\gamma$ est une constante que l'on précisera.

**Réponse.** Avec $(p_x,p_y)=(\cos\psi,\sin\psi)$, on a $p_x\cos\theta + p_y\sin\theta = \cos(\theta-\psi)$ et $p_x\sin\theta - p_y\cos\theta = \sin(\theta-\psi)$. Le résultat découle de 2.3 et 2.5 avec $\gamma = -p^0 - p_x w = -p^0 - w\cos\psi$.

### 2.7

En déduire que $(p_\theta(t),\dot{p}_\theta(t))$ appartient à un
ensemble que l'on dessinera pour $\gamma > 1$.

**Réponse.** On a $(|p_\theta|-\gamma)^2 + \dot{p}_\theta^2 = 1$. Il s'agit de la réunion de deux cercles (éventuellement
tronqués selon la position des centres) de rayon $1$ et de centres $\pm \gamma$ (le cercle de centre $+\gamma$ pour $p_\theta \geq 0$, celui de centre $-\gamma$ pour $p_\theta \leq 0$).
Quand $\gamma > 1$, les deux cercles sont disjoints, chacun dans un demi-plan.

![Fig1](2cercles.png)

### 2.8

Dans le cas $\gamma > 1$, montrer que le contrôle est constant, égal à $\pm 1$.

**Réponse.** Les deux cercles étant disjoints, et $(p_\theta,\dot{p}_\theta)$
étant continu (au vu de l'équation différentielle vérifiée par
$p_\theta$), on est soit sur le cercle dans $p_\theta < 0$ (auquel cas $u = -1$), soit sur
le cercle dans $p_\theta > 0$ (auquel cas $u = 1$).

### 2.9

Dans le cas où le contrôle est constant égal à $+1$, donner
l'expression de $x(t)$, $y(t)$ et $\theta(t)$.

**Réponse.** $\theta(t) = \theta_0 + t$, $x(t) = x_0 + wt + \sin\theta(t) - \sin\theta_0$,
$y(t) = y_0 - \cos\theta(t) + \cos\theta_0$

## Exercice 3 (4 points)

On considère la portion de code suivant, extrait de l'application d'une méthode directe au problème de navigation de l'exercice 2. Les inconnues sont les matrices `x`, `y`, `θ` de taille $3 \times P$ et les vecteurs `τ` et `u` de taille $3$ ; `w`, `x0`, `y0`, `θ0`, `xf`, `yf`, `θf` et `Δt` sont des données.

```julia
# Objective
@objective(sys, Min, τ[1]+τ[2]+τ[3])

# Constraints 
@constraints(sys, begin
    x[1, 1] == x0
    y[1, 1] == y0
    θ[1, 1] == θ0
    x[2, 1] == x[1, P]
    y[2, 1] == y[1, P]
    θ[2, 1] == θ[1, P]
    x[3, 1] == x[2, P]
    y[3, 1] == y[2, P]
    θ[3, 1] == θ[2, P]
    x[3, P] == xf
    y[3, P] == yf
    θ[3, P] == θf
    end)

# Dynamics: Crank-Nicolson scheme
for j in 1 : P-1
    @NLconstraints(sys, begin
        # x' = w + cos(theta)
        x[1, j+1] == x[1, j] + 0.5 * τ[1]*Δt * ( w + cos(θ[1, j]) + w + cos(θ[1, j+1]) )
        x[2, j+1] == x[2, j] + 0.5 * τ[2]*Δt * ( w + cos(θ[2, j]) + w + cos(θ[2, j+1]) )
        x[3, j+1] == x[3, j] + 0.5 * τ[3]*Δt * ( w + cos(θ[3, j]) + w + cos(θ[3, j+1]) )
        # y' = sin(theta) 
        y[1, j+1] == y[1, j] + 0.5 * τ[1]*Δt * ( sin(θ[1, j]) + sin(θ[1, j+1]) )
        y[2, j+1] == y[2, j] + 0.5 * τ[2]*Δt * ( sin(θ[2, j]) + sin(θ[2, j+1]) )
        y[3, j+1] == y[3, j] + 0.5 * τ[3]*Δt * ( sin(θ[3, j]) + sin(θ[3, j+1]) )
        # theta' = u
        θ[1, j+1] == θ[1, j] +       τ[1]*Δt * u[1]
        θ[2, j+1] == θ[2, j] +       τ[2]*Δt * u[2]
        θ[3, j+1] == θ[3, j] +       τ[3]*Δt * u[3]
    end)
end
```

### 3.1

Que représentent les variables `τ[i]` ? Expliquer l'expression de la fonction coût, puis donner, en fonction de `τ[i]`, `Δt` et `P`, le pas de temps effectivement utilisé par le schéma sur l'arc $i$.

**Réponse.** `τ[i]` est la durée de l'arc $i$ : chaque arc est ramené au temps normalisé $[0,1]$, discrétisé en $P$ points, soit $P-1$ pas de longueur `Δt = 1/(P-1)`. Le temps final est la somme des durées des trois arcs, d'où le coût `τ[1]+τ[2]+τ[3]` (problème en temps minimal). Le pas de temps réel sur l'arc $i$ est `τ[i]*Δt = τ[i]/(P-1)`.

### 3.2

Pourquoi le contrôle `u[i]` ne dépend-il que de l'arc $i$ et non du point de discrétisation `j` ? Quelle propriété des solutions du problème de l'exercice 2 justifie ce choix ? En déduire pourquoi, sur les équations en `θ`, le schéma de Crank-Nicolson s'écrit sans le facteur $0.5$ ni la somme de deux termes.

**Réponse.** D'après l'exercice 2, le contrôle optimal est bang-bang, $u = \text{sgn}(p_\theta)$ (constant égal à $\pm 1$ si $\gamma > 1$, cf. 2.8), avec des commutations en nombre fini : sur chaque arc entre deux commutations, il est constant, d'où `u[i]` indépendant de `j`. Les jonctions entre arcs sont les instants de commutation. Comme $u$ est constant sur l'arc, la formule de Crank-Nicolson donne $0.5\,\tau\Delta t\,(u+u) = \tau\Delta t\,u$, d'où l'écriture sans le facteur $0.5$ ni la somme : le schéma est exact pour $\theta' = u$.

### 3.3

Compter les inconnues scalaires et les contraintes d'égalité du problème d'optimisation (en fonction de `P`). Combien reste-t-il de degrés de liberté ?

**Réponse.** Inconnues : `x`, `y`, `θ` comptent $3P$ scalaires chacune, `τ` et `u` en comptent $3$ chacune, soit $9P+6$ inconnues. Contraintes d'égalité : $3$ conditions initiales, $2\times 3 = 6$ conditions de jonction, $3$ conditions finales, soit $12$, et $3\times 3\times(P-1) = 9P-9$ équations de dynamique, soit $9P+3$ contraintes au total. Il reste $(9P+6)-(9P+3) = 3$ degrés de liberté, sur lesquels on minimise `τ[1]+τ[2]+τ[3]` (avec les bornes sur `u`).

### 3.4

Comment modifier ce code si l'angle final $\theta_f$ n'est plus imposé (les autres conditions aux limites restant inchangées) ? Quelle condition de transversalité sur $p_\theta$ cela traduit-il pour le problème continu ?

**Réponse.** On supprime la ligne `θ[3, P] == θf` (et `θf` n'est plus une donnée) ; il reste alors $4$ degrés de liberté. Pour le problème continu, la composante $\theta$ de l'état final étant libre, la transversalité donne $p_\theta(t_f) = 0$.

# Exercise 3 (bonus) — halpha0l: a home-made, light AlphaZero, on the n×n board (n = 5 by default)
#
# No Q-function here. A network with two heads, f_θ(s) = (p, v), gives
#   * a policy p(s,·): prior probabilities of the moves,
#   * a value v(s) ∈ [−1, 1]: expected result for the player to move,
# and a Monte-Carlo tree search (MCTS) uses them to choose the moves. For each move, `nsim`
# simulations are run from the current position s. A simulation walks down the tree choosing,
# in each node, the action maximising the PUCT score (average value of the action so far, plus
# an exploration bonus proportional to the prior p(s,a) and to sqrt(Σ_b N(s,b)) / (1 + N(s,a))),
# until it reaches a new position, which is evaluated by the network (no random playout); the
# value found is then backed up along the path, taking care of whose point of view it is.
# The move played is drawn from the visit counts N(s,·).
#
# Learning: the network is trained to imitate the search and the final result. After each game,
# every position s met is stored with π(s,·) = N(s,·)/ΣN (visit counts at the root) and
# z = result of the game for the player to move in s; the network minimises
#       cross-entropy(p(s,·), π) + (v(s) − z)²   on random minibatches.
# Two training modes, as for the Q-learners:
#   * :self   — the agent plays both colours, with the same network (AlphaZero),
#   * :random — the agent (Black) plays against a random White; only its positions are stored.
# Exploration: noise at the root of the search (Dirichlet(1)), moves drawn from N(s,·) during the
# first `tmoves` plies and then chosen greedily. (The ε of `train!` is not used.)
#
# STUDENT VERSION: the selection, the backup and the sign of z are left to complete (TBC).
#
# Run with:  julia --project=tp4 tp4/halpha0l.jl [n]        (n = 5 by default)
#   (add -i before the script name to keep the session: variables g, results, players)
# Use it from a session:
#     include("tp4/halpha0l.jl"); g = Go(5); L = HAlpha0L(g)
#     train!(L, g; mode = :self, N = 2_000, M = 50)
#     play_interactive(g, L)

isdefined(Main, :Go) || include(joinpath(@__DIR__, "go.jl"))
using Flux

# ---- network with two heads: policy logits (n²+1 values) and value in [−1, 1]
struct PV
    body::Any; pol::Any; val::Any
end
Flux.@layer PV
(m::PV)(x) = (h = m.body(x); (m.pol(h), vec(m.val(h))))

function make_net(g::Go)
    body = Chain(Flux.flatten, Dense(4g.n^2 => 128, relu), Dense(128 => 128, relu))
    return PV(body, Dense(128 => npass(g)), Dense(128 => 1, tanh))
end

# Prior probabilities (illegal moves removed) and value of a position
function evaluate(net, g, s)
    logits, v = net(features(g, [s]))
    p = softmax(ifelse.(legalmask(g, s), vec(logits), -Inf32))
    return p, v[1]
end

# ---- Monte-Carlo tree search
mutable struct Node
    A::Vector{Int}                 # legal actions
    P::Vector{Float32}             # priors
    N::Vector{Int}                 # visit counts
    W::Vector{Float32}             # total value of each action, for the player to move in the node
end

# One simulation from s; returns the value of s for the player to move in s
function simulate!(net, g, tree, s, c)
    node = get(tree, s, nothing)
    if node === nothing                                   # new position: expand and evaluate
        p, v = evaluate(net, g, s)
        tree[s] = Node(legal(g, s), p, zeros(Int, npass(g)), zeros(Float32, npass(g)))
        return v
    end
    Ntot = max(1, sum(node.N[node.A]))          # (node.N, node.W: visit counts and total values of the actions)
    a = node.A[1]                                 # TBC: the legal action maximising the PUCT score (node.P, c, Ntot)
    s1, done, r = step(g, s, a)
    v = done ? Float32(r) : simulate!(net, g, tree, s1, c)   # TBC: value of the action a for the player to move in s
    node.N[a] += 1; node.W[a] += v
    return v
end

# Visit counts of the actions at the root s after nsim simulations
function search(net, g, s, nsim, c, rng; noise = 0.0)
    tree = Dict{typeof(s),Node}()
    simulate!(net, g, tree, s, c)                         # expands the root
    root = tree[s]
    if noise > 0
        e = -log.(rand(rng, length(root.A)))             # Dirichlet(1) noise on the priors
        root.P[root.A] .= (1 - noise) .* root.P[root.A] .+ noise .* e ./ sum(e)
    end
    for _ in 1:nsim
        simulate!(net, g, tree, s, c)
    end
    return root.N
end

# ---- the learner
mutable struct HAlpha0L{S} <: Learner
    net::Any; opt::Any
    nsim::Int; nplay::Int; c::Float64; noise::Float64; tmoves::Int      # search parameters
    cap::Int; len::Int; pos::Int; s::Vector{S}; π::Vector{Vector{Float32}}; z::Vector{Float32}   # buffer
    lr::Float64; lr_end::Float64; B::Int; G::Int; warm::Int
    sym::Bool                                                           # use the 8 symmetries of the board
end
function HAlpha0L(g::Go{N}; nsim = 40, nplay = 40, c = 1.5, noise = 0.25, tmoves = 6, cap = 50_000,
                  lr = 2e-3, lr_end = 1e-4, B = 64, G = 10, warm = 500, sym = true) where {N}
    net = make_net(g); s0 = start(g)
    HAlpha0L{State{N}}(net, Flux.setup(Flux.Adam(lr), net), nsim, nplay, c, noise, tmoves,
        cap, 0, 0, fill(s0, cap), [zeros(Float32, N + 1) for _ in 1:cap], zeros(Float32, cap), lr, lr_end, B, G, warm, sym)
end

schedule!(L::HAlpha0L, k, N) = Flux.adjust!(L.opt, L.lr * (L.lr_end / L.lr)^((k - 1) / (N - 1)))

# The move played in the games against the opponent (or a human): the most visited one
function greedy(L::HAlpha0L, g, s, rng)
    n = search(L.net, g, s, L.nplay, L.c, rng)
    A = legal(g, s); v = n[A]
    return rand(rng, A[v .== maximum(v)])
end

function store!(L::HAlpha0L, s, π, z)
    L.pos = L.pos % L.cap + 1; L.len = min(L.len + 1, L.cap); i = L.pos
    L.s[i] = s; L.π[i] = π; L.z[i] = z
end

# The 8 symmetries of the square board, as permutations of the points: new point i = old point perm[i]
function symmetries(n)
    pts = [(r, c) for r in 1:n for c in 1:n]; idx(r, c) = n * (r - 1) + c
    maps = [(r, c) -> (r, c), (r, c) -> (c, n + 1 - r), (r, c) -> (n + 1 - r, n + 1 - c), (r, c) -> (n + 1 - c, r),
            (r, c) -> (r, n + 1 - c), (r, c) -> (n + 1 - r, c), (r, c) -> (c, r), (r, c) -> (n + 1 - c, n + 1 - r)]
    return [[idx(f(r, c)...) for (r, c) in pts] for f in maps]
end
transform(perm, s::State) = (typeof(s[1])(s[1][perm]), s[2], s[3])           # the rules are invariant: same game
transform(perm, π::Vector{Float32}) = vcat(π[perm], π[end])                  # (the pass keeps its place)

# One gradient step on a random minibatch (each example under a random symmetry)
function learn!(L::HAlpha0L, g, rng)
    ids = rand(rng, 1:L.len, L.B)
    S = L.s[ids]; P = L.π[ids]
    if L.sym
        perms = symmetries(g.n); ps = [perms[rand(rng, 1:8)] for _ in ids]
        S = [transform(p, s) for (p, s) in zip(ps, S)]; P = [transform(p, π) for (p, π) in zip(ps, P)]
    end
    X = features(g, S); Π = reduce(hcat, P); z = L.z[ids]
    loss, grads = Flux.withgradient(L.net) do m
        logits, v = m(X)
        Flux.logitcrossentropy(logits, Π) + Flux.mse(v, z)
    end
    Flux.update!(L.opt, L.net, grads[1])
    return loss
end

# Index drawn with the probabilities p (summing to 1)
function draw(rng, p)
    u = rand(rng); c = 0.0
    for (i, x) in enumerate(p)
        c += x; u ≤ c && return i
    end
    return length(p)
end

# One training episode: play with the search, then store (s, π, z) for the positions of the agent
function episode!(L::HAlpha0L, g::Go, mode, ε, rng)
    s = start(g); hist = Tuple{typeof(s),Vector{Float32}}[]
    result = 0                                            # result for the agent's side at the end
    while true
        N = search(L.net, g, s, L.nsim, L.c, rng; noise = L.noise)
        A = legal(g, s); π = zeros(Float32, npass(g)); π[A] .= N[A] ./ max(1, sum(N[A]))
        push!(hist, (s, π))
        a = s[3] < L.tmoves ? A[draw(rng, π[A])] : A[argmax(N[A])]
        s1, done, r = step(g, s, a)
        if done
            result = r; break
        end
        if mode == :random                                # random reply
            s2, done2, r2 = step(g, s1, random_move(g, s1, rng))
            if done2
                result = -r2; break
            end
            s = s2
        else
            s = s1
        end
    end
    # z for the position i: the result of the player to move in it. In :self the player alternates
    # (the last position was played by the player who got `result`).
    for (i, (s, π)) in enumerate(hist)
        z = result                                        # TBC: in :self the player to move alternates
        store!(L, s, π, Float32(z))
    end
    if L.len ≥ L.warm
        for _ in 1:L.G
            learn!(L, g, rng)
        end
    end
end

# ---- main ----
# Parameters: N games per mode, evaluation every K games on M games per colour (the evaluation
# plays with the search, so it is slower than for the Q-learners: M is smaller).
if abspath(PROGRAM_FILE) == @__FILE__
    n = isempty(ARGS) ? 5 : parse(Int, ARGS[1])
    g = Go(n)
    N, K, M = n ≤ 3 ? (1_000, 100, 100) : (2_000, 100, 50)
    results, players = experiment(g, () -> HAlpha0L(g); N, K, M, png = joinpath(@__DIR__, "halpha0l-$n.png"), title = "(halpha0l)")
end

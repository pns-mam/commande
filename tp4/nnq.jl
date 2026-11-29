# Exercise 2 — Q-learning with a neural network (DQN), on the n×n board (n = 5 by default)
#
# With 3^(n²) boards a table is out of reach for n = 5: Q(s,·) is approximated by a small
# neural network with one output per point plus one for "pass". The input has four n×n planes
# (own stones, opponent stones, "last move was a pass", ply/T), see `features`.
#
# Q-learning with function approximation (DQN): transitions (s, a, r, s2) are stored in a
# replay buffer; the network Q_θ is trained by gradient descent (Adam, Huber loss) so that
# Q_θ(s,a) approaches the Q-learning target y, computed with a frozen copy Q_θ⁻ of the network
# ("target network") that follows the network gradually, Q_θ⁻ ← (1−τ) Q_θ⁻ + τ Q_θ after each
# gradient step. sgn = +1 in mode :random (s2 is seen by the agent), −1 in mode :self (s2 is
# seen by the opponent).
# Actions are ε-greedy, with ε decreasing linearly from 1 to εmin = 0.05. The learning rate
# decays geometrically from lr to lr_end over the training (stabilises the learning, above
# all in self-play).
#
# STUDENT VERSION: the network and the learning step are left to complete (lines marked TBC).
#
# Run with:  julia --project=tp4 tp4/nnq.jl [n]        (n = 5 by default)
#   (add -i before the script name to keep the session: variables g, results, players)
# Use it from a session:
#     include("tp4/nnq.jl"); g = Go(5); L = NNQ(g)
#     train!(L, g; mode = :self, N = 30_000)
#     play_interactive(g, L)

isdefined(Main, :Go) || include(joinpath(@__DIR__, "go.jl"))
using Flux

# (A convolutional network is the natural choice for Go, but on a CPU it is about 10 times
# slower than a small fully connected one at this board size.)
make_model(g::Go) = Chain(Flux.flatten, Dense(4g.n^2 => npass(g)))     # TBC: add hidden layers

mutable struct NNQ{S} <: Learner
    model::Any; target::Any; opt::Any
    # replay buffer
    cap::Int; len::Int; pos::Int
    s::Vector{S}; a::Vector{Int}; r::Vector{Float32}; done::Vector{Bool}; sgn::Vector{Float32}
    s2::Vector{S}; m2::Vector{Vector{Bool}}
    # hyperparameters
    lr::Float64; lr_end::Float64; τ::Float32; B::Int; U::Int; warm::Int
    steps::Int
end
function NNQ(g::Go{N}; lr = 3e-4, lr_end = 1e-5, τ = 2f-3, B = 64, U = 4, warm = 2000, cap = 100_000) where {N}
    model = make_model(g); s0 = start(g)
    NNQ{State{N}}(model, deepcopy(model), Flux.setup(Flux.Adam(lr), model), cap, 0, 0,
        fill(s0, cap), zeros(Int, cap), zeros(Float32, cap), fill(false, cap), zeros(Float32, cap),
        fill(s0, cap), [fill(false, N + 1) for _ in 1:cap], lr, lr_end, τ, B, U, warm, 0)
end

εmin(L::NNQ) = 0.05
schedule!(L::NNQ, k, N) = Flux.adjust!(L.opt, L.lr * (L.lr_end / L.lr)^((k - 1) / (N - 1)))   # geometric decay

qvalues(L::NNQ, g, s) = vec(L.model(features(g, [s])))
greedy(L::NNQ, g, s, rng) = argmax(ifelse.(legalmask(g, s), qvalues(L, g, s), -Inf32))

# One gradient step on a random minibatch of the replay buffer
function learn!(L::NNQ, g, rng)
    NA = npass(g); B = L.B
    ids = rand(rng, 1:L.len, B)
    X = features(g, L.s[ids]); X2 = features(g, L.s2[ids])
    A = zeros(Float32, NA, B); M2 = zeros(Float32, NA, B)
    for (j, i) in enumerate(ids)
        A[L.a[i], j] = 1; M2[:, j] .= L.m2[i]          # A: actions played (one-hot), M2: legal moves in s2
    end
    d = Float32.(L.done[ids]); r = L.r[ids]; sgn = L.sgn[ids]
    qmax = vec(maximum(L.target(X2) .- 1f9 .* (1 .- M2); dims = 1))   # max over the legal moves of s2
    y = r                                       # TBC: Q-learning target (d, sgn, qmax)
    loss, grads = Flux.withgradient(L.model) do m
        qsa = vec(sum(m(X); dims = 1))              # TBC: Q_θ(s,a) for the action played only (use A)
        Flux.Losses.huber_loss(qsa, y)
    end
    Flux.update!(L.opt, L.model, grads[1])
    return loss
end

function observe!(L::NNQ, g, s, a, r, done, s2, sgn)
    L.pos = L.pos % L.cap + 1; L.len = min(L.len + 1, L.cap); i = L.pos
    L.s[i] = s; L.a[i] = a; L.r[i] = r; L.done[i] = done; L.sgn[i] = sgn
    L.s2[i] = done ? s : s2; L.m2[i] = done ? fill(false, npass(g)) : legalmask(g, s2)
    L.steps += 1
    if L.steps % L.U == 0 && L.len ≥ L.warm
        learn!(L, g, Random.default_rng())
        foreach(Flux.Functors.fleaves(L.target), Flux.Functors.fleaves(L.model)) do t, w   # gradual target update
            t isa AbstractArray && (t .= (1 - L.τ) .* t .+ L.τ .* w)
        end
    end
end

# ---- main ----
# Parameters: N episodes per mode (ε decreases linearly over the first Nε), evaluation every
# K episodes on M games per colour.
if abspath(PROGRAM_FILE) == @__FILE__
    n = isempty(ARGS) ? 5 : parse(Int, ARGS[1])
    g = Go(n)
    N, Nε, K, M = n ≤ 3 ? (20_000, 7_000, 1_000, 300) : (30_000, 10_000, 500, 300)
    results, players = experiment(g, () -> NNQ(g); N, Nε, K, M, png = joinpath(@__DIR__, "nnq-$n.png"), title = "(neural Q)")
end

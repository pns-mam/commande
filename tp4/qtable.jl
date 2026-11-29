# Exercise 1 — Q-learning with a table, on the n×n board (n = 3 by default)
#
# The Q-table is a dictionary indexed by (state, action); an entry that has never been
# updated is 0. Q-learning moves Q(s,a) towards a target y built from the reward r (0 except
# when the game ends: r = result for the player who moved), γ = 1, and the best Q-value
# available in the next state s2. s2 is seen either by the same agent (mode :random, sgn = +1)
# or by the opponent (mode :self, sgn = −1): be careful about whose point of view each
# Q-value is expressed in.
#
# STUDENT VERSION: the Q-learning update is left to complete (lines marked TBC).
#
# Run with:  julia --project=tp4 tp4/qtable.jl [n]       (n = 3 by default)
#   (add -i before the script name to keep the session: variables g, results, players)
# Use it from a session:
#     include("tp4/qtable.jl"); g = Go(3); L = QTable(g)
#     train!(L, g; mode = :self, N = 200_000)
#     play_interactive(g, L)

isdefined(Main, :Go) || include(joinpath(@__DIR__, "go.jl"))

struct QTable{S} <: Learner
    Q::Dict{Tuple{S,Int},Float64}
    α::Float64                                  # learning rate
end
QTable(g::Go{N}; α = 0.2) where {N} = QTable{State{N}}(Dict{Tuple{State{N},Int},Float64}(), α)

q(L::QTable, s, a) = get(L.Q, (s, a), 0.0)
maxq(L::QTable, g, s) = maximum(q(L, s, a) for a in legal(g, s))

function greedy(L::QTable, g, s, rng)
    A = legal(g, s); v = [q(L, s, a) for a in A]
    return rand(rng, A[v .== maximum(v)])       # random tie-break
end
function candidates(L::QTable, g, s, rng)
    A = legal(g, s); v = [q(L, s, a) for a in A]
    return A[v .== maximum(v)]
end

# One Q-learning update from the transition (s, a) → s2.
function observe!(L::QTable, g, s, a, r, done, s2, sgn)
    y = q(L, s, a)                              # TBC: Q-learning target (r, done, sgn, maxq(L, g, s2))
    L.Q[(s, a)] = q(L, s, a)                    # TBC: move Q(s,a) towards y with the learning rate L.α
end

# ---- main ----
# Parameters: N episodes per mode (ε decreases linearly to 0 over the first Nε), evaluation
# every K episodes on M games per colour.
if abspath(PROGRAM_FILE) == @__FILE__
    n = isempty(ARGS) ? 3 : parse(Int, ARGS[1])
    g = Go(n)
    N, Nε, K, M = n == 3 ? (1_000_000, 300_000, 10_000, 1000) : (2_000_000, 800_000, 20_000, 300)
    results, players = experiment(g, () -> QTable(g); N, Nε, K, M, png = joinpath(@__DIR__, "qtable-$n.png"), title = "(Q-table)")
end

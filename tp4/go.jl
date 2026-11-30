# Go on a small n×n board: rules, a common framework for learning agents, text mode, plots
#
# Rules: captures, no suicide, area scoring (Tromp–Taylor, no komi); the game ends after
# two consecutive passes or after T plies (the ply counter is part of the state, which
# keeps the game Markov and removes the need for a superko rule). Reward: +1 win, −1 loss,
# 0 draw, given when the game ends.
#
# A state s = (board, last move was a pass, plies played) is seen from the player to move:
# own stones are +1, the opponent's −1, so one agent serves both colours.
# Actions: 1…n² play on that point (point (r,c) ↦ n(r−1)+c), n²+1 = pass.
#
# ------------------------------------------------------------------ learners
# Any learning agent is a subtype of `Learner`, trained and used through the same functions:
#
#     g  = Go(5)                           # the game (any n; T = max. number of plies)
#     L  = NNQ(g)                          # or QTable(g), or HAlpha0L(g)
#     train!(L, g; mode = :self, N = 30_000)      # mode: :random (agent = Black against a random
#                                                 # White) or :self (agent plays both colours)
#     play_interactive(g, L)               # text mode, you play White (human = :black: Black)
#
# and it has to define
#     greedy(L, g, s, rng)                 # best legal action in s (used to evaluate and to play)
# plus, for a Q-learner, the hook
#     observe!(L, g, s, a, r, done, s2, sgn)    # learn from one transition (see `episode!`)
# or, for any other learning scheme, its own `episode!(L, g, mode, ε, rng)`.
# Optional hooks: `prepare!(L, N)`, `schedule!(L, k, N)`, `choose`, `εmin`.

using Random, Statistics, Plots

# ------------------------------------------------------------------ the game

struct Go{N}
    n::Int
    T::Int                                  # maximal number of plies
    nbr::Vector{Vector{Int}}                # neighbours of each point
    cache::Bool                             # memoise moves (only worthwhile for small n)
    placed::Dict{NTuple{N,Int8},Vector{Union{Nothing,NTuple{N,Int8}}}}
    legals::Dict{NTuple{N,Int8},Vector{Int}}
end

function Go(n::Int; T = n ≤ 3 ? 20 : n == 5 ? 50 : 4n^2, cache = n ≤ 3)
    nbr = [[n * (r2 - 1) + c2 for (r2, c2) in ((r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1))
            if 1 ≤ r2 ≤ n && 1 ≤ c2 ≤ n] for r in 1:n for c in 1:n]
    N = n^2
    return Go{N}(n, T, nbr, cache, Dict{NTuple{N,Int8},Vector{Union{Nothing,NTuple{N,Int8}}}}(),
        Dict{NTuple{N,Int8},Vector{Int}}())
end

const State{N} = Tuple{NTuple{N,Int8},Bool,Int}

npoints(g::Go) = g.n^2
npass(g::Go) = g.n^2 + 1                    # the pass action
start(g::Go{N}) where {N} = (ntuple(_ -> Int8(0), N), false, 0)::State{N}
flip(b::NTuple{N,Int8}) where {N} = ntuple(k -> -b[k], N)

# Stones of the group containing point i, and whether it has a liberty
function group(g::Go, v, i)
    col = v[i]; grp = [i]; stack = [i]; lib = false
    while !isempty(stack)
        j = pop!(stack)
        for k in g.nbr[j]
            if v[k] == 0
                lib = true
            elseif v[k] == col && k ∉ grp
                push!(grp, k); push!(stack, k)
            end
        end
    end
    return grp, lib
end

# Board after playing an own stone on the empty point i (opponent groups without liberty
# are captured), or nothing if the move is suicide
function place(g::Go{N}, b::NTuple{N,Int8}, i::Int) where {N}
    v = collect(b); v[i] = 1
    for k in g.nbr[i]
        if v[k] == -1
            grp, lib = group(g, v, k)
            lib || foreach(j -> v[j] = 0, grp)
        end
    end
    _, lib = group(g, v, i)
    return lib ? NTuple{N,Int8}(v) : nothing
end

# Area score (Tromp–Taylor) from the point of view of the player with stones +1
function area(g::Go{N}, b::NTuple{N,Int8}) where {N}
    s = 0; seen = falses(N)
    for i in 1:N
        if b[i] != 0
            s += b[i]
        elseif !seen[i]
            stack = [i]; seen[i] = true; size = 1; mine = false; his = false
            while !isempty(stack)
                j = pop!(stack)
                for k in g.nbr[j]
                    if b[k] == 0
                        seen[k] || (seen[k] = true; push!(stack, k); size += 1)
                    elseif b[k] == 1
                        mine = true
                    else
                        his = true
                    end
                end
            end
            mine && !his && (s += size)
            his && !mine && (s -= size)
        end
    end
    return s
end

# Legal actions in s, as a list (pass last, always legal)
function legal(g::Go{N}, s::State{N}) where {N}
    b = s[1]
    g.cache && haskey(g.legals, b) && return g.legals[b]
    A = Int[i for i in 1:N if b[i] == 0 && place(g, b, i) !== nothing]
    push!(A, N + 1)
    g.cache && (g.legals[b] = A)
    return A
end

function legalmask(g::Go{N}, s::State{N}) where {N}
    m = fill(false, N + 1); m[legal(g, s)] .= true
    return m
end

# One move. Returns (next state seen by the next player, game over?, result), where the
# result (+1/0/−1) is from the point of view of the player who has just moved.
function step(g::Go{N}, s::State{N}, a::Int) where {N}
    b, passed, t = s
    t1 = t + 1
    nb = a == N + 1 ? b : place(g, b, a)::NTuple{N,Int8}
    if t1 ≥ g.T || (a == N + 1 && passed)
        return nothing, true, sign(area(g, nb))
    end
    return (flip(nb), a == N + 1, t1)::State{N}, false, 0
end

# The random player never passes unless it has no other legal move
function random_move(g::Go, s, rng)
    A = legal(g, s)
    return length(A) > 1 ? rand(rng, @view A[1:end-1]) : A[1]
end

# ------------------------------------------------------------------ players, learners

abstract type Player end
abstract type Learner <: Player end

struct RandomPlayer <: Player end
greedy(::RandomPlayer, g, s, rng) = random_move(g, s, rng)

# Exact solution by negamax (only feasible for n ≤ 3)
struct Optimal{N} <: Player
    VAL::Dict{State{N},Int}
end
Optimal(g::Go{N}) where {N} = (g.n ≤ 3 || error("the exact solution is only feasible for n ≤ 3");
    Optimal{N}(Dict{State{N},Int}()))

action_value(O::Optimal, g, s, a) = (r = step(g, s, a); r[2] ? r[3] : -V(O, g, r[1]))
function V(O::Optimal, g, s)                 # value of the game for the player to move
    haskey(O.VAL, s) && return O.VAL[s]
    best = -2
    for a in legal(g, s)
        best = max(best, action_value(O, g, s, a))
        best == 1 && break
    end
    return O.VAL[s] = best
end
function greedy(O::Optimal, g, s, rng)       # uniformly among the value-preserving moves
    A = legal(g, s); v = [action_value(O, g, s, a) for a in A]
    return rand(rng, A[v .== maximum(v)])
end

# ε-greedy action
choose(L::Learner, g, s, ε, rng) = rand(rng) < ε ? rand(rng, legal(g, s)) : greedy(L, g, s, rng)

# Hooks, to be specialised by the learners
prepare!(L::Learner, N) = nothing            # called once before training
schedule!(L::Learner, k, N) = nothing        # called before episode k of N
εmin(L::Learner) = 0.0                       # final exploration rate
function observe! end                        # Q-learners: observe!(L, g, s, a, r, done, s2, sgn)

# One training episode of a Q-learner. mode = :random: the agent is Black and plays against a
# random White; s2 is the state after the random reply (seen by the agent, sgn = +1).
# mode = :self: the agent plays both colours; s2 is seen by the opponent (sgn = −1).
# When the game ends after a, done = true, s2 = nothing and r is the result for the mover.
function episode!(L::Learner, g::Go, mode, ε, rng)
    s = start(g)
    while true
        a = choose(L, g, s, ε, rng)
        s1, done, r = step(g, s, a)
        if done
            observe!(L, g, s, a, r, true, nothing, 0); return
        end
        if mode == :self
            observe!(L, g, s, a, 0.0, false, s1, -1); s = s1
        else
            s2, done, r2 = step(g, s1, random_move(g, s1, rng))
            if done
                observe!(L, g, s, a, -r2, true, nothing, 0); return
            end
            observe!(L, g, s, a, 0.0, false, s2, +1); s = s2
        end
    end
end

# Input planes of a batch of states, for the neural networks: n×n×4×batch (own stones, opponent
# stones, "last move was a pass", ply/T)
function features(g::Go, S::AbstractVector)
    n = g.n; X = zeros(Float32, n, n, 4, length(S))
    for (j, (b, passed, t)) in enumerate(S)
        for i in 1:n^2
            r, c = (i - 1) ÷ n + 1, (i - 1) % n + 1
            b[i] == 1 && (X[r, c, 1, j] = 1)
            b[i] == -1 && (X[r, c, 2, j] = 1)
        end
        passed && (X[:, :, 3, j] .= 1)
        X[:, :, 4, j] .= t / g.T
    end
    return X
end

# ------------------------------------------------------------------ games, evaluation

policy(P::Player, g; ε = 0.0) =              # (s, rng) ↦ action; ε > 0: some random moves
    (s, rng) -> rand(rng) < ε ? rand(rng, legal(g, s)) : greedy(P, g, s, rng)

function playgame(g, pb, pw, rng)            # result seen from Black's side (+1/0/−1)
    s = start(g); black = true
    while true
        a = black ? pb(s, rng) : pw(s, rng)
        s1, done, r = step(g, s, a)
        done && return black ? r : -r
        s = s1; black = !black
    end
end

# (wins, draws, losses) of policy pa against pb over M games, pa playing Black or White
function duel(g, pa, pb, M, rng, a_black)
    w = d = l = 0
    for _ in 1:M
        r = a_black ? playgame(g, pa, pb, rng) : -playgame(g, pb, pa, rng)
        r > 0 ? (w += 1) : r < 0 ? (l += 1) : (d += 1)
    end
    return (w, d, l)
end
winrate(g, pa, pb, M, rng, a_black) = duel(g, pa, pb, M, rng, a_black)[1] / M

# The moves the greedy policy may play in s (all tied maximisers if it has several)
candidates(P::Player, g, s, rng) = [greedy(P, g, s, rng)]

# Does Black's greedy policy (every move among the tied maximisers) preserve the exact value
# of the position against EVERY White strategy? (n = 3 only; needs the exact solution.)
function perfect(g, L::Player, O::Optimal)
    seen = Set{typeof(start(g))}()
    rng = MersenneTwister(0)
    function ok(s)
        s in seen && return true
        push!(seen, s)
        for a in candidates(L, g, s, rng)
            action_value(O, g, s, a) == V(O, g, s) || return false
            s1, done, _ = step(g, s, a)
            done && continue
            for a2 in legal(g, s1)
                s2, done2, _ = step(g, s1, a2)
                done2 || ok(s2) || return false
            end
        end
        return true
    end
    return V(O, g, start(g)) == 1 && ok(start(g))
end

# ------------------------------------------------------------------ training

# Trains L for N episodes in the given mode (:random or :self) and, every K episodes, measures
# the win rate of the greedy agent against a random player (M games per colour), printing it
# together with the progress. ε decreases linearly from 1 to εmin over the first Nε episodes.
# Returns (episodes, win rate as Black, win rate as White).
function train!(L::Learner, g::Go; mode, N, Nε = N ÷ 3, K = max(1, N ÷ 100), M = 300, seed = 1,
                verbose = true, εmin = εmin(L), tag = mode)
    Random.seed!(seed); rng = MersenneTwister(seed)
    prepare!(L, N)
    ks, black, white = Int[], Float64[], Float64[]
    rp = policy(RandomPlayer(), g); lp = policy(L, g)
    t0 = time()
    for k in 1:N
        ε = max(εmin, 1 - (k - 1) * (1 - εmin) / Nε)
        schedule!(L, k, N)
        episode!(L, g, mode, ε, rng)
        if k % K == 0
            push!(ks, k); push!(black, winrate(g, lp, rp, M, rng, true))
            push!(white, winrate(g, lp, rp, M, rng, false))
            if verbose
                println("[", tag, "] episode ", k, "/", N, "  (", round(Int, 100k / N), " %): win rate vs random, as Black ",
                    round(100black[end]; digits = 1), " %, as White ", round(100white[end]; digits = 1), " %   (",
                    round(Int, time() - t0), " s)")
                flush(stdout)
            end
        end
    end
    return ks, black, white
end

# ------------------------------------------------------------------ plots

# Learning curves: results[mode] = (ks, black, white) as returned by train!
# (win rate against a random player, as Black on top and as White at the bottom).
function plot_learning(g::Go, results; title = "")
    n = g.n
    p1 = plot(title = "$(n)×$(n) Go $title: greedy agent as Black vs random White", ylabel = "win rate (%)",
        legend = :bottomright, formatter = :plain, titlefontsize = 9)
    p2 = plot(title = "$(n)×$(n) Go $title: greedy agent as White vs random Black", xlabel = "episode",
        ylabel = "win rate (%)", legend = :bottomright, formatter = :plain, titlefontsize = 9)
    for (mode, lab) in ((:random, "trained against random"), (:self, "trained by self-play"))
        haskey(results, mode) || continue
        ks, black, white = results[mode]
        plot!(p1, ks, 100black; lw = 2, label = lab)
        plot!(p2, ks, 100white; lw = 2, label = lab)
    end
    return plot(p1, p2; layout = (2, 1), size = (700, 700))
end

# ------------------------------------------------------------------ text mode

# Intersections are named a1…, columns a, b, … and rows 1, 2, … (the last row at the top); a
# move is an intersection ("b2") or "pass" ("p"); "q" quits. By default the human plays
# White (second); use human = :black to play first.

sq(g::Go, k) = string('a' + (k - 1) % g.n, (k - 1) ÷ g.n + 1)
name(g::Go, a) = a == npass(g) ? "pass" : sq(g, a)

# Black (B) and White (W) are shown in bold, in red and green when the terminal supports colours
# (`color = false` for plain text; the standard 8 colours are readable on light and dark backgrounds).
function show_board(io::IO, g::Go, b; color = get(io, :color, false))
    n = g.n
    sym(x) = x == 0 ? "+" : x == 1 ? (color ? "\e[1;31mB\e[0m" : "B") : (color ? "\e[1;32mW\e[0m" : "W")
    println(io, "    ", join(('a' + c - 1 for c in 1:n), "   "))
    for r in n:-1:1
        println(io, r, "   ", join((sym(b[n * (r - 1) + c]) for c in 1:n), "---"))
        r > 1 && println(io, "    ", join(("|" for c in 1:n), "   "))
    end
end

function parse_move(g::Go, str)
    str = lowercase(strip(str)); n = g.n
    str in ("p", "pass") && return npass(g)
    m = match(Regex("^([a-$(Char('a' + n - 1))])([1-$n])\$"), str)
    return m === nothing ? nothing : n * (parse(Int, m[2]) - 1) + (m[1][1] - 'a' + 1)
end

function play_interactive(g::Go, P::Player; human = :white, input::IO = stdin, io::IO = stdout,
                          rng = Random.default_rng())
    n = g.n; s = start(g); black_to_move = true
    println(io, "$(n)×$(n) Go — you play ", human == :black ? "Black (B, first)" : "White (W, second)",
        ", the machine plays ", human == :black ? "White (W)." : "Black (B).")
    while true
        absb(b) = black_to_move ? b : flip(b)           # board with absolute colours
        println(io); show_board(io, g, absb(s[1]))
        A = legal(g, s)
        if (human == :black) == black_to_move           # human's turn
            local a
            while true
                print(io, "Your move (", join(name.(Ref(g), A), ", "), "): ")
                eof(input) && return nothing            # end of input (Ctrl-D); waits for a line on a terminal
                line = readline(input)
                input === stdin || println(io, line)    # echo scripted input
                strip(line) == "q" && return nothing
                a = parse_move(g, line)
                a in A && break
                println(io, "Illegal move, try again.")
            end
        else
            a = greedy(P, g, s, rng)
            println(io, "Machine ", a == npass(g) ? "passes." : "plays " * sq(g, a) * ".")
        end
        nb = a == npass(g) ? s[1] : place(g, s[1], a)   # board after the move (mover's colours)
        s1, done, _ = step(g, s, a)
        if done
            fb = black_to_move ? nb : flip(nb)
            println(io); show_board(io, g, fb)
            sc = area(g, fb)                            # Black's area − White's area
            println(io, "Game over (", a == npass(g) && s[2] ? "two passes" : "$(g.T) plies",
                "). Area score, Black − White: ", sc, ".")
            println(io, sc > 0 ? "Black wins." : sc < 0 ? "White wins." : "Draw.")
            return sign(sc)
        end
        s = s1; black_to_move = !black_to_move
    end
end

# Offer a game against the trained players (only when run from a terminal):
# players = Dict(:self => …, :random => …, :optimal => …).
function offer_play(g::Go, players; input::IO = stdin)
    input === stdin && !(stdin isa Base.TTY) && return
    keys_ = Dict("s" => :self, "r" => :random, "o" => :optimal)
    opts = join(("$(k == :self ? "self-play" : k == :random ? "against-random" : "perfect player") ($c)"
                 for (c, k) in sort(collect(keys_)) if haskey(players, k)), ", ")
    while true
        print("\nPlay against the machine? ", opts, ", no (n): ")
        ans = lowercase(strip(readline(input)))
        haskey(keys_, ans) && haskey(players, keys_[ans]) || return
        print("Your colour: white (w, second) or black (b, first)? [w] ")
        col = lowercase(strip(readline(input)))
        play_interactive(g, players[keys_[ans]]; human = startswith(col, "b") ? :black : :white, input)
    end
end

# ------------------------------------------------------------------ whole experiment

# Trains a fresh learner (makeL()) in each mode, compares them head to head (and, for n = 3,
# against the exact solution), saves the learning curves and offers a game.
# Returns (results, players): results[mode] = (ks, black, white), players[mode] = trained learner.
function experiment(g::Go, makeL; modes = (:random, :self), png = nothing, title = "", params...)
    results = Dict(); players = Dict{Symbol,Player}()
    for mode in modes
        println("\n== training ", mode == :random ? "against a random player" : "by self-play", " ==")
        L = makeL()
        results[mode] = train!(L, g; mode, params...)
        players[mode] = L
    end
    if g.n ≤ 3
        O = Optimal(g); players[:optimal] = O
        println("\nAgainst the exact solution (Black wins with perfect play), 1000 games:")
        for mode in modes
            L = players[mode]; po = policy(O, g); pl = policy(L, g)
            println("  ", mode, ": wins/draws/losses as Black vs optimal White ", duel(g, pl, po, 1000, MersenneTwister(5), true),
                ";  as White vs optimal Black ", duel(g, pl, po, 1000, MersenneTwister(6), false))
            println("  ", mode, ": greedy policy perfect (exhaustive check): ", perfect(g, L, O))
        end
    end
    if haskey(players, :self) && haskey(players, :random)
        println("\nHead-to-head (greedy agents, 10 % random moves for variety, 1000 games; wins/draws/losses of the self-play agent):")
        rng = MersenneTwister(7)
        pr, ps = policy(players[:random], g; ε = 0.1), policy(players[:self], g; ε = 0.1)
        println("  self-play as Black vs random-trained as White: ", duel(g, ps, pr, 1000, rng, true))
        println("  self-play as White vs random-trained as Black: ", duel(g, ps, pr, 1000, rng, false))
    end
    plt = plot_learning(g, results; title)
    png === nothing || savefig(plt, png)
    offer_play(g, players)
    return results, players
end

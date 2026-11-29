# 3×3 Go — tabular Q-learning: training against a random player vs. self-play
#
# Go on a 3×3 board (https://en.wikipedia.org/wiki/Go_(game)): Black moves first, players
# alternate placing a stone on an empty point or passing. A group with no liberty is
# captured; a move that leaves one's own group without liberty is forbidden (no suicide).
# The game ends after two consecutive passes, or after T plies (this cuts ko cycles and
# keeps the game Markov: the ply counter is part of the state). Scoring is by area
# (Tromp–Taylor: stones + surrounded empty points), no komi. Reward: +1 win, −1 loss,
# 0 draw (a draw is possible with a neutral point).
#
# The state is seen from the player to move: own stones = +1, opponent stones = −1, so
# one Q-table serves both colours.
#
# Q-learning (https://en.wikipedia.org/wiki/Q-learning), two training modes:
#  * :random — the agent plays Black against a uniformly random player (which never
#    passes unless it has no other legal move). After the agent's move a and the random
#    reply, with next state s′ (agent to move), Q(s,a) is moved towards a target built
#    from the reward r and the best Q-value available in s′.
#  * :self — the agent plays both colours (same table). The next state s′ is seen by
#    the opponent: be careful about whose point of view each Q-value is expressed in.
# with r = outcome when the game ends after a (or after the random reply), 0 otherwise,
# and γ = 1. Actions are chosen ε-greedily, with ε decreasing linearly to 0.
#
# STUDENT VERSION: the Q-learning updates are left to complete (lines marked TBC).
#
# Run with:  julia --project=tp4 tp4/go3.jl
#
# The exact value of every position is computed by negamax search (V, action_value),
# which gives the ground truth: perfect(Q) checks, exhaustively, that Black's greedy
# policy keeps the winning value against EVERY White strategy.

using Random, Plots

const n = 3
const NN = n * n
const T = 20                              # maximal number of plies
const Board = NTuple{NN,Int8}             # point (r, c) ↦ n(r−1)+c
const State = Tuple{Board,Bool,Int8}      # (board, last move was a pass, plies played)

const START = (ntuple(_ -> Int8(0), NN), false, Int8(0))

const NBR = [[n * (r2 - 1) + c2 for (r2, c2) in ((r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1))
              if 1 ≤ r2 ≤ n && 1 ≤ c2 ≤ n] for r in 1:n for c in 1:n]

flip(b::Board) = ntuple(k -> -b[k], NN)

# Stones of the group containing point i, and whether it has a liberty
function group(v, i)
    col = v[i]; g = [i]; stack = [i]; lib = false
    while !isempty(stack)
        j = pop!(stack)
        for k in NBR[j]
            if v[k] == 0
                lib = true
            elseif v[k] == col && k ∉ g
                push!(g, k); push!(stack, k)
            end
        end
    end
    return g, lib
end

# Board after playing an own stone on the empty point i (opponent groups without liberty
# are captured), or nothing if the move is suicide
const PLACE = Dict{Tuple{Board,Int},Union{Board,Nothing}}()
function place(b::Board, i::Int)
    key = (b, i)
    haskey(PLACE, key) && return PLACE[key]
    v = collect(b); v[i] = 1
    for k in NBR[i]
        if v[k] == -1
            g, lib = group(v, k)
            lib || foreach(j -> v[j] = 0, g)
        end
    end
    _, lib = group(v, i)
    res = lib ? Board(ntuple(k -> v[k], NN)) : nothing
    PLACE[key] = res
    return res
end

# Area score (Tromp–Taylor) from the point of view of the player with stones +1
function area(b::Board)
    s = 0; seen = falses(NN)
    for i in 1:NN
        if b[i] != 0
            s += b[i]
        elseif !seen[i]
            stack = [i]; seen[i] = true; size = 1; mine = false; his = false
            while !isempty(stack)
                j = pop!(stack)
                for k in NBR[j]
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

# Legal actions: 0 = pass, 1…9 = play on that point
const LEGAL = Dict{Board,Vector{Int}}()
function legal(s::State)
    b = s[1]
    get!(LEGAL, b) do
        A = [0]
        for i in 1:NN
            b[i] == 0 && place(b, i) !== nothing && push!(A, i)
        end
        A
    end
end

# One move. Returns (next state seen by the next player, game over?, result), where the
# result (+1/0/−1) is from the point of view of the player who has just moved.
function step(s::State, a::Int)
    b, passed, t = s
    t1 = t + Int8(1)
    nb = a == 0 ? b : place(b, a)::Board
    if t1 ≥ T || (a == 0 && passed)
        return nothing, true, sign(area(nb))
    end
    return (flip(nb), a == 0, t1), false, 0
end

# ---------------------------------------------------------------- exact solution

const VAL = Dict{State,Int}()
action_value(s::State, a::Int) = (r = step(s, a); r[2] ? r[3] : -V(r[1]))
function V(s::State)                      # game value for the player to move (negamax)
    haskey(VAL, s) && return VAL[s]
    best = -2
    for a in legal(s)
        best = max(best, action_value(s, a))
        best == 1 && break
    end
    return VAL[s] = best
end

function optimal_move(s::State, rng)      # uniformly among the value-preserving moves
    A = legal(s); v = [action_value(s, a) for a in A]
    return rand(rng, A[v .== maximum(v)])
end

# ---------------------------------------------------------------- Q-learning

const QTable = Dict{Tuple{State,Int},Float64}
q(Q, s, a) = get(Q, (s, a), 0.0)
maxq(Q, s) = maximum(q(Q, s, a) for a in legal(s))

function greedy(Q, s::State, rng)
    A = legal(s); v = [q(Q, s, a) for a in A]
    return rand(rng, A[v .== maximum(v)])  # random tie-break
end

choose(Q, s, ε, rng) = rand(rng) < ε ? rand(rng, legal(s)) : greedy(Q, s, rng)

function random_move(s::State, rng)       # never passes unless forced
    A = legal(s)
    return length(A) > 1 ? rand(rng, @view A[2:end]) : 0
end

terminal!(Q, s, a, r, α) = (Q[(s, a)] = q(Q, s, a))     # TBC: Q-learning update when the game ends after a (no next state, target = r)

# One game of the agent (Black) against a random White, with learning
function episode_random!(Q, α, ε, rng)
    s = START
    while true
        a = choose(Q, s, ε, rng)
        s1, done, r = step(s, a)
        if done
            terminal!(Q, s, a, r, α); return
        end
        s2, done, r2 = step(s1, random_move(s1, rng))
        if done
            terminal!(Q, s, a, -r2, α); return
        end
        Q[(s, a)] = q(Q, s, a)                  # TBC: Q-learning update, next state s2 (agent to move), reward 0; useful: maxq(Q, s2)
        s = s2
    end
end

# One game of the agent against itself (same table for both colours), with learning
function episode_self!(Q, α, ε, rng)
    s = START
    while true
        a = choose(Q, s, ε, rng)
        s1, done, r = step(s, a)
        if done
            terminal!(Q, s, a, r, α); return
        end
        Q[(s, a)] = q(Q, s, a)                  # TBC: Q-learning update, next state s1 is seen by the OPPONENT, reward 0; useful: maxq(Q, s1)
        s = s1
    end
end

# ---------------------------------------------------------------- evaluation

# One game, no learning: the agent (greedy w.r.t. Q) plays first (Black) or second (White)
# against the opponent policy opp(s, rng). Returns +1/0/−1 from the agent's side.
function game(Q, rng, agent_first, opp)
    s = START; agent_turn = agent_first
    while true
        a = agent_turn ? greedy(Q, s, rng) : opp(s, rng)
        s1, done, r = step(s, a)
        done && return agent_turn ? r : -r
        s = s1; agent_turn = !agent_turn
    end
end

winrate(Q, M, rng, agent_first, opp = random_move) =
    count(_ -> game(Q, rng, agent_first, opp) > 0, 1:M) / M

# Head-to-head: tables Qa and Qb (both greedy, random tie-breaks) play M games, Qa first
# (Black) or second (White). Returns (wins, draws, losses) of Qa.
function duel(Qa, Qb, M, rng, a_first)
    w = d = l = 0
    for _ in 1:M
        s = START; a_turn = a_first; res = 0
        while true
            a = a_turn ? greedy(Qa, s, rng) : greedy(Qb, s, rng)
            s1, done, r = step(s, a)
            if done
                res = a_turn ? r : -r; break
            end
            s = s1; a_turn = !a_turn
        end
        res > 0 ? (w += 1) : res < 0 ? (l += 1) : (d += 1)
    end
    return (w, d, l)
end

# Does Black's greedy policy (every move among the tied maximisers) preserve the exact
# value of the position against EVERY White strategy?
function perfect(Q)
    seen = Set{State}()
    function ok(s)
        s in seen && return true
        push!(seen, s)
        A = legal(s); v = [q(Q, s, a) for a in A]
        for a in A[v .== maximum(v)]
            action_value(s, a) == V(s) || return false
            s1, done, _ = step(s, a)
            done && continue
            for a2 in legal(s1)
                s2, done2, _ = step(s1, a2)
                done2 || ok(s2) || return false
            end
        end
        return true
    end
    return V(START) == 1 && ok(START)
end

# ---------------------------------------------------------------- interactive play

# Text mode: the machine (greedy w.r.t. Q) plays against a human. Intersections are named a1…c3
# (columns a–c, rows 1–3, row 3 at the top); a move is an intersection ("b2") or "pass" ("p");
# "q" quits. By default the human plays White (second); use human = :black to play first.
# The machine plays greedily w.r.t. a learned table Q, or perfectly if Q = :optimal (exact
# minimax solution: as Black it always wins; as White it can only be beaten by a perfect human).

sq(k) = string('a' + (k - 1) % n, (k - 1) ÷ n + 1)
name(a) = a == 0 ? "pass" : sq(a)

function show_board(io::IO, b::Board)       # b: absolute colours, Black = +1
    sym = Dict(1 => 'B', -1 => 'W', 0 => '+')
    println(io, "    ", join(('a' + c - 1 for c in 1:n), "   "))      # stones sit on the intersections
    for r in n:-1:1
        println(io, r, "   ", join((sym[b[n * (r - 1) + c]] for c in 1:n), "---"))
        r > 1 && println(io, "    ", join(("|" for c in 1:n), "   "))
    end
end

function parse_move(str)
    str = lowercase(strip(str))
    str in ("p", "pass") && return 0
    m = match(r"^([a-c])([1-3])$", str)
    return m === nothing ? nothing : n * (parse(Int, m[2]) - 1) + (m[1][1] - 'a' + 1)
end

function play_interactive(Q; human = :white, input::IO = stdin, io::IO = stdout,
                          rng = Random.default_rng())
    s = START; black_to_move = true
    println(io, "3×3 Go — you play ", human == :black ? "Black (B, first)" : "White (W, second)",
        ", the machine plays ", human == :black ? "White (W)." : "Black (B).")
    while true
        _, _, t = s
        absb(b) = black_to_move ? b : flip(b)           # board with absolute colours
        println(io); show_board(io, absb(s[1]))
        legal_a = legal(s)
        if (human == :black) == black_to_move           # human's turn
            local a
            while true
                print(io, "Your move (", join(name.(legal_a), ", "), "): ")
                line = readline(input)
                input === stdin || println(io, line)    # echo scripted input
                (eof(input) && isempty(line) || strip(line) == "q") && return nothing
                a = parse_move(line)
                a in legal_a && break
                println(io, "Illegal move, try again.")
            end
        else
            a = Q === :optimal ? optimal_move(s, rng) : greedy(Q, s, rng)
            println(io, "Machine ", a == 0 ? "passes." : "plays " * sq(a) * ".")
        end
        nb = a == 0 ? s[1] : place(s[1], a)::Board      # board after the move (mover's colours)
        s1, done, _ = step(s, a)
        if done
            fb = black_to_move ? nb : flip(nb)
            println(io); show_board(io, fb)
            sc = area(fb)                               # Black's area − White's area
            println(io, "Game over (", a == 0 ? "two passes" : "$T plies",
                "). Area score, Black − White: ", sc, ".")
            println(io, sc > 0 ? "Black wins." : sc < 0 ? "White wins." : "Draw.")
            return sign(sc)
        end
        s = s1; black_to_move = !black_to_move
    end
end

# Offer a game against the trained tables (only when the script is run from a terminal):
# s = table learned by self-play, r = table learned against random, o = perfect player.
function offer_play(Qs; input::IO = stdin)
    input === stdin && !(stdin isa Base.TTY) && return
    names = Dict("s" => :self, "r" => :random, "o" => :optimal)
    while true
        print("\nPlay against the machine? self-play (s), against-random (r), perfect player (o), no (n): ")
        ans = lowercase(strip(readline(input)))
        haskey(names, ans) || return
        key = names[ans]
        key == :optimal || haskey(Qs, key) || (println("This table was not trained (see MODES)."); continue)
        print("Your colour: white (w, second) or black (b, first)? [w] ")
        col = lowercase(strip(readline(input)))
        play_interactive(key == :optimal ? :optimal : Qs[key]; human = startswith(col, "b") ? :black : :white, input)
    end
end

# ---------------------------------------------------------------- training

function train(mode; N, Nε, ε0 = 1.0, α = 0.2, K, M, seed = 1, verbose = true)
    rng = MersenneTwister(seed)
    Q = QTable()
    ks, black, white = Int[], Float64[], Float64[]
    for k in 1:N
        ε = ε0 * max(0.0, 1 - (k - 1) / Nε)                # linear decay, then 0
        mode == :random ? episode_random!(Q, α, ε, rng) : episode_self!(Q, α, ε, rng)
        if k % K == 0
            push!(ks, k)
            push!(black, winrate(Q, M, rng, true))
            push!(white, winrate(Q, M, rng, false))
            if verbose                                          # progress, flushed at once
                println("[", mode, "] episode ", k, "/", N, "  (", round(Int, 100k / N), " %): win rate vs random, as Black ",
                    round(100black[end]; digits = 1), " %, as White ", round(100white[end]; digits = 1), " %")
                flush(stdout)
            end
        end
    end
    return Q, ks, black, white
end

# ---------------------------------------------------------------- plots

# Learning curves: results[mode] = (ks, black, white) as built in the main part below
# (win rate against a random player, as Black on top and as White at the bottom).
function plot_learning(results)
    p1 = plot(title = "3×3 Go: greedy agent as Black vs random White", ylabel = "win rate (%)",
        legend = :bottomright, formatter = :plain)
    p2 = plot(title = "3×3 Go: greedy agent as White vs random Black", xlabel = "episode",
        ylabel = "win rate (%)", legend = :bottomright, formatter = :plain)
    for (mode, lab) in ((:random, "trained against random"), (:self, "trained by self-play"))
        haskey(results, mode) || continue
        ks, black, white = results[mode]
        plot!(p1, ks, 100black; lw = 2, label = lab)
        plot!(p2, ks, 100white; lw = 2, label = lab)
    end
    return plot(p1, p2; layout = (2, 1), size = (700, 700))
end

# ---- main ----
# Parameters: N episodes per mode (ε decreases linearly to 0 over the first Nε), evaluation
# every K episodes on M games per colour. MODES: :random, :self, or both.
N, Nε, K, M = 1_000_000, 500_000, 10_000, 1000
MODES = (:random, :self)

println("Exact value of the start position (+1: Black wins): ", V(START))
println("First move 0 (pass), 1…9: exact values = ", [action_value(START, a) for a in legal(START)])
results = Dict(); Qs = Dict()
for mode in MODES
    println("\n== training ", mode == :random ? "against a random player" : "by self-play", " ==")
    Q, ks, black, white = train(mode; N, Nε, K, M)
    Qs[mode] = Q
    i★ = something(findlast(<(1.0), black), 0) + 1
    println("Q-table size (state, action pairs):        ", length(Q))
    println("Black wins all eval games vs random from:  ", i★ ≤ length(ks) ? ks[i★] : "never")
    println("White win rate vs random at the end:       ", 100 * white[end], " %")
    println("Black win rate vs optimal White at the end:", 100 * winrate(Q, 1000, MersenneTwister(5), true, optimal_move), " %")
    println("Black's greedy policy perfect (exhaustive): ", perfect(Q))
    println("First move 0 (pass), 1…9: Q = ", round.([q(Q, START, a) for a in legal(START)]; digits = 2))
    results[mode] = (ks, black, white)
end

if haskey(Qs, :self) && haskey(Qs, :random)
    println("\nHead-to-head, self-play table vs table trained against random (1000 games each, wins/draws/losses of the self-play table):")
    println("  self-play as Black: ", duel(Qs[:self], Qs[:random], 1000, MersenneTwister(11), true))
    println("  self-play as White: ", duel(Qs[:self], Qs[:random], 1000, MersenneTwister(12), false))
end

plt = plot_learning(results)
savefig(plt, joinpath(@__DIR__, "go3.png"))
offer_play(Qs)
plt

# Play against the machine (you are White; human = :black to play first):
#     play_interactive(Qs[:self])        # table learned by self-play
#     play_interactive(:optimal)         # perfect player

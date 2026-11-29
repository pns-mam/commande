# 5×5 Go — Q-learning with a neural-network Q-function (DQN)
#
# Same game as go3.jl on a 5×5 board: captures, no suicide, area scoring (Tromp–Taylor,
# no komi), end after two consecutive passes or after T plies (the ply counter is an
# input of the network, so the game stays Markov). Reward +1 win, −1 loss, 0 draw.
# With 3^25 ≈ 10^12 boards, a table is out of reach: Q(s,·) is approximated by a small
# neural network, one output per point plus one for "pass".
#
# The state is seen from the player to move (own stones, opponent stones, "last move was
# a pass", ply/T: four 5×5 input planes), so one network serves both colours.
#
# Q-learning with function approximation (DQN): transitions (s, a, r, s′) are stored in a
# replay buffer; the network Q_θ is trained by gradient descent (Adam, Huber loss) so that
# Q_θ(s,a) matches the Q-learning target y, computed from r and the best legal Q-value in
# s′ given by Q_θ⁻, a frozen copy ("target network") of Q_θ.
# Two training modes, as in go3.jl:
#  * :random — the agent plays Black against a uniformly random White (which never passes
#    unless forced); s′ is the state after the random reply (agent to move).
#  * :self — the agent plays both colours with the same network; s′ is seen by the
#    opponent: be careful about the sign (the variable sgn below).
# Actions are ε-greedy, with ε decreasing linearly from 1 to ε_min (kept > 0).
# Run with:  julia --project=tp4 tp4/go5nn.jl
#
# STUDENT VERSION: the network and the Q-learning target are left to complete (lines marked TBC).
# Stabilisation (needed above all in self-play, which otherwise collapses and recovers
# repeatedly): the learning rate decays geometrically from lr to lr_end over the training,
# and the target network follows the network gradually, Q_θ⁻ ← (1−τ) Q_θ⁻ + τ Q_θ after
# each gradient step (τ = 0 gives the hard copy every C steps instead).

using Random, Statistics, Plots, Flux

const n = 5
const NN = n * n
const NA = NN + 1                         # actions 1…NN: play on that point; NA: pass
const T = 50                              # maximal number of plies
const Board = NTuple{NN,Int8}             # point (r, c) ↦ n(r−1)+c
const State = Tuple{Board,Bool,Int}       # (board, last move was a pass, plies played)

const START = (ntuple(_ -> Int8(0), NN), false, 0)

const NBR = [[n * (r2 - 1) + c2 for (r2, c2) in ((r - 1, c), (r + 1, c), (r, c - 1), (r, c + 1))
              if 1 ≤ r2 ≤ n && 1 ≤ c2 ≤ n] for r in 1:n for c in 1:n]
const ROW = [(i - 1) ÷ n + 1 for i in 1:NN]
const COL = [(i - 1) % n + 1 for i in 1:NN]

flip(b::Board) = ntuple(k -> -b[k], NN)

# ---------------------------------------------------------------- rules (as in go3.jl)

function group(v, i)                      # stones of the group of i, has it a liberty?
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

function place(b::Board, i::Int)          # own stone on empty point i; nothing if suicide
    v = collect(b); v[i] = 1
    for k in NBR[i]
        if v[k] == -1
            g, lib = group(v, k)
            lib || foreach(j -> v[j] = 0, g)
        end
    end
    _, lib = group(v, i)
    return lib ? Board(ntuple(k -> v[k], NN)) : nothing
end

function area(b::Board)                   # Tromp–Taylor score for the player with stones +1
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

function legalmask(b::Board)              # legal actions (pass is always legal)
    m = fill(false, NA); m[NA] = true
    for i in 1:NN
        b[i] == 0 && place(b, i) !== nothing && (m[i] = true)
    end
    return m
end

# One move: (next state seen by the next player, game over?, result for the mover)
function step(s::State, a::Int)
    b, passed, t = s
    t1 = t + 1
    nb = a == NA ? b : place(b, a)::Board
    if t1 ≥ T || (a == NA && passed)
        return nothing, true, sign(area(nb))
    end
    return (flip(nb), a == NA, t1), false, 0
end

random_move(m, rng) = (A = findall(@view m[1:NN]); isempty(A) ? NA : rand(rng, A))

# ---------------------------------------------------------------- neural network

function features(S::AbstractVector{State})        # 5×5×4×batch input
    X = zeros(Float32, n, n, 4, length(S))
    for (j, (b, passed, t)) in enumerate(S)
        for i in 1:NN
            b[i] == 1 && (X[ROW[i], COL[i], 1, j] = 1)
            b[i] == -1 && (X[ROW[i], COL[i], 2, j] = 1)
        end
        passed && (X[:, :, 3, j] .= 1)
        X[:, :, 4, j] .= t / T
    end
    return X
end

# (A convolutional network is the natural choice for Go, but on a CPU it is about 10 times
# slower than this small fully connected one at this board size.)
make_model() = Chain(Flux.flatten, Dense(4n * n => NA))     # TBC: add hidden layers (e.g. two Dense(… => 128, relu)); the output has one Q-value per action

qvalues(model, s::State) = vec(model(features([s])))
greedy(model, s::State, m) = argmax(ifelse.(m, qvalues(model, s), -Inf32))

# ---------------------------------------------------------------- replay buffer

mutable struct Replay
    cap::Int; len::Int; pos::Int
    s::Vector{State}; a::Vector{Int}; r::Vector{Float32}; done::Vector{Bool}
    s2::Vector{State}; m2::Vector{Vector{Bool}}
end
Replay(cap) = Replay(cap, 0, 0, fill(START, cap), zeros(Int, cap), zeros(Float32, cap),
    fill(false, cap), fill(START, cap), [fill(false, NA) for _ in 1:cap])

function store!(R::Replay, s, a, r, done, s2, m2)
    R.pos = R.pos % R.cap + 1; R.len = min(R.len + 1, R.cap)
    R.s[R.pos] = s; R.a[R.pos] = a; R.r[R.pos] = r; R.done[R.pos] = done
    R.s2[R.pos] = s2; R.m2[R.pos] = m2
end

# One gradient step on a random minibatch
function learn!(model, target, opt, R::Replay, sgn, B, rng)
    ids = rand(rng, 1:R.len, B)
    X = features(R.s[ids]); X2 = features(R.s2[ids])
    A = zeros(Float32, NA, B); M2 = zeros(Float32, NA, B)
    for (j, i) in enumerate(ids)
        A[R.a[i], j] = 1; M2[:, j] .= R.m2[i]
    end
    d = Float32.(R.done[ids]); r = R.r[ids]
    qmax = vec(maximum(target(X2) .- 1f9 .* (1 .- M2); dims = 1))
    y = r                                       # TBC: Q-learning target; use d (1 if the game is over), sgn (+1 :random, −1 :self) and qmax
    loss, grads = Flux.withgradient(model) do m
        qsa = vec(sum(m(X); dims = 1))          # TBC: keep only the output of the action played (A: one-hot matrix of the actions, NA×B)
        Flux.Losses.huber_loss(qsa, y)
    end
    Flux.update!(opt, model, grads[1])
    return loss
end

# ---------------------------------------------------------------- evaluation

randpol(s, rng) = random_move(legalmask(s[1]), rng)
function netpol(model; ε = 0.0)           # greedy policy (ε > 0: some random moves)
    return (s, rng) -> begin
        m = legalmask(s[1])
        rand(rng) < ε ? rand(rng, findall(m)) : greedy(model, s, m)
    end
end

function playgame(pb, pw, rng)            # result seen from Black's side (+1/0/−1)
    s = START; black = true
    while true
        a = black ? pb(s, rng) : pw(s, rng)
        s1, done, r = step(s, a)
        done && return black ? r : -r
        s = s1; black = !black
    end
end

# Fraction of games won by policy pa against pb, pa playing Black (a_black) or White
winrate(pa, pb, M, rng, a_black) =
    count(_ -> (a_black ? playgame(pa, pb, rng) : -playgame(pb, pa, rng)) > 0, 1:M) / M

# ---------------------------------------------------------------- interactive play

# Text mode, as in go3.jl: the machine (greedy w.r.t. the network) plays against a human.
# Intersections are named a1…e5 (columns a–e, rows 1–5, row 5 at the top); a move is an intersection
# ("c3") or "pass" ("p"); "q" quits. By default the human plays White (second);
# use human = :black to play first.

sq(k) = string('a' + (k - 1) % n, (k - 1) ÷ n + 1)
name(a) = a == NA ? "pass" : sq(a)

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
    str in ("p", "pass") && return NA
    m = match(Regex("^([a-$(Char('a' + n - 1))])([1-$n])\$"), str)
    return m === nothing ? nothing : n * (parse(Int, m[2]) - 1) + (m[1][1] - 'a' + 1)
end

function play_interactive(model; human = :white, input::IO = stdin, io::IO = stdout,
                          rng = Random.default_rng())
    s = START; black_to_move = true
    println(io, "5×5 Go — you play ", human == :black ? "Black (B, first)" : "White (W, second)",
        ", the machine plays ", human == :black ? "White (W)." : "Black (B).")
    while true
        absb(b) = black_to_move ? b : flip(b)           # board with absolute colours
        println(io); show_board(io, absb(s[1]))
        m = legalmask(s[1])
        if (human == :black) == black_to_move           # human's turn
            local a
            while true
                print(io, "Your move (", join(name.(findall(m)), ", "), "): ")
                line = readline(input)
                input === stdin || println(io, line)    # echo scripted input
                (eof(input) && isempty(line) || strip(line) == "q") && return nothing
                a = parse_move(line)
                a !== nothing && m[a] && break
                println(io, "Illegal move, try again.")
            end
        else
            a = greedy(model, s, m)
            println(io, "Machine ", a == NA ? "passes." : "plays " * sq(a) * ".")
        end
        nb = a == NA ? s[1] : place(s[1], a)::Board     # board after the move (mover's colours)
        s1, done, _ = step(s, a)
        if done
            fb = black_to_move ? nb : flip(nb)
            println(io); show_board(io, fb)
            sc = area(fb)                               # Black's area − White's area
            println(io, "Game over (", a == NA && s[2] ? "two passes" : "$T plies",
                "). Area score, Black − White: ", sc, ".")
            println(io, sc > 0 ? "Black wins." : sc < 0 ? "White wins." : "Draw.")
            return sign(sc)
        end
        s = s1; black_to_move = !black_to_move
    end
end

# Offer a game against the trained networks (only when the script is run from a terminal):
# s = network learned by self-play, r = network learned against random, anything else = no.
function offer_play(models; input::IO = stdin)
    input === stdin && !(stdin isa Base.TTY) && return
    names = Dict("s" => :self, "r" => :random)
    while true
        print("\nPlay against a trained network? self-play (s), against-random (r), no (n): ")
        ans = lowercase(strip(readline(input)))
        haskey(names, ans) || return
        haskey(models, names[ans]) || (println("This network was not trained (see MODES)."); continue)
        print("Your colour: white (w, second) or black (b, first)? [w] ")
        col = lowercase(strip(readline(input)))
        play_interactive(models[names[ans]]; human = startswith(col, "b") ? :black : :white, input)
    end
end

# ---------------------------------------------------------------- training

function train(mode; N, Nε, εmin = 0.05, γ = 1.0f0, B = 64, U = 4, C = 500, warm = 2000,
               lr = 3e-4, lr_end = 1e-5, τ = 2f-3, cap = 100_000, K, M, seed = 1, verbose = true)
    Random.seed!(seed); rng = MersenneTwister(seed)
    model = make_model(); target = deepcopy(model)
    opt = Flux.setup(Flux.Adam(lr), model)
    R = Replay(cap); sgn = mode == :random ? 1f0 : -1f0
    ks, black, white = Int[], Float64[], Float64[]
    steps = 0; gsteps = 0; t0 = time()
    for k in 1:N
        ε = max(εmin, 1 - (k - 1) * (1 - εmin) / Nε)
        Flux.adjust!(opt, lr * (lr_end / lr)^((k - 1) / (N - 1)))    # geometric lr decay
        s = START; m = legalmask(s[1])
        while true
            a = rand(rng) < ε ? rand(rng, findall(m)) : greedy(model, s, m)
            s1, done, r = step(s, a)
            if done
                store!(R, s, a, Float32(r), true, START, m); break
            end
            m1 = legalmask(s1[1])
            if mode == :self
                store!(R, s, a, 0f0, false, s1, m1); s, m = s1, m1
            else
                s2, done2, r2 = step(s1, random_move(m1, rng))
                if done2
                    store!(R, s, a, Float32(-r2), true, START, m); break
                end
                m2 = legalmask(s2[1])
                store!(R, s, a, 0f0, false, s2, m2); s, m = s2, m2
            end
            steps += 1
            if steps % U == 0 && R.len ≥ warm
                learn!(model, target, opt, R, sgn, B, rng); gsteps += 1
                if τ > 0                                  # gradual (Polyak) target update
                    foreach(Flux.Functors.fleaves(target), Flux.Functors.fleaves(model)) do t, w
                        t isa AbstractArray && (t .= (1 - τ) .* t .+ τ .* w)
                    end
                elseif gsteps % C == 0
                    target = deepcopy(model)
                end
            end
        end
        if k % K == 0
            pol = netpol(model)
            push!(ks, k); push!(black, winrate(pol, randpol, M, rng, true))
            push!(white, winrate(pol, randpol, M, rng, false))
            if verbose                                          # progress, flushed at once
                println("[", mode, "] episode ", k, "/", N, "  (", round(Int, 100k / N), " %): win rate vs random, as Black ",
                    round(100black[end]; digits = 1), " %, as White ", round(100white[end]; digits = 1), " %   (",
                    round(Int, time() - t0), " s)")
                flush(stdout)
            end
        end
    end
    return model, ks, black, white
end

# Head-to-head: (wins, draws, losses) of policy pa against pb over M games
function duel(pa, pb, M, rng, a_black)
    w = d = l = 0
    for _ in 1:M
        r = a_black ? playgame(pa, pb, rng) : -playgame(pb, pa, rng)
        r > 0 ? (w += 1) : r < 0 ? (l += 1) : (d += 1)
    end
    return (w, d, l)
end

# ---------------------------------------------------------------- plots

# Learning curves: results[mode] = (ks, black, white) as built in the main part below
# (win rate against a random player, as Black on top and as White at the bottom).
function plot_learning(results)
    p1 = plot(title = "5×5 Go: greedy network as Black vs random White", ylabel = "win rate (%)",
        legend = :bottomright, formatter = :plain)
    p2 = plot(title = "5×5 Go: greedy network as White vs random Black", xlabel = "episode",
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
# Parameters: N episodes per mode (ε decreases linearly over the first Nε), evaluation every
# K episodes on M games per colour. MODES: :random, :self, or both.
N, Nε, K, M = 30_000, 10_000, 500, 300
MODES = (:random, :self)

results = Dict(); models = Dict()
for mode in MODES
    println("\n== training ", mode == :random ? "against a random player" : "by self-play", " ==")
    models[mode], ks, black, white = train(mode; N, Nε, K, M)
    results[mode] = (ks, black, white)
end

if haskey(models, :self) && haskey(models, :random)
    println("\nHead-to-head (greedy networks, 10 % random moves for variety, 1000 games each; wins/draws/losses of the self-play net):")
    rng = MersenneTwister(7)
    pr, ps = netpol(models[:random]; ε = 0.1), netpol(models[:self]; ε = 0.1)
    println("  self-play net as Black vs random-trained net as White: ", duel(ps, pr, 1000, rng, true))
    println("  self-play net as White vs random-trained net as Black: ", duel(ps, pr, 1000, rng, false))
end

plt = plot_learning(results)
savefig(plt, joinpath(@__DIR__, "go5nn.png"))
offer_play(models)
plt

# Play against the network trained by self-play (you are White; human = :black to play first):
#     play_interactive(models[:self])

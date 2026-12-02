# Run from the repository root: Rscript tests/test_triads.R
source("R/analysis.R")
source("R/triads.R")

assert_true <- function(ok, message) if (!isTRUE(ok)) stop(message)
assert_equal <- function(x, y, message) {
  assert_true(isTRUE(all.equal(unname(x), unname(y), check.attributes = FALSE)), message)
}
players <- data.frame(player_id = LETTERS[1:4], handle = LETTERS[1:4],
                      country = NA_character_, region = NA_character_, stringsAsFactors = FALSE)
make_matches <- function(winner, loser) {
  data.frame(match_id = paste0("m", seq_along(winner)), game_edition = "FC24",
    player1_id = winner, player2_id = loser, winner_id = winner, loser_id = loser,
    decision = "score", stringsAsFactors = FALSE)
}
stats_for <- function(x) analysis_triads_statistics(analysis_graphs(x, players)$win)
get_stat <- function(result, statistic) result$summary[result$summary$statistic == statistic, , drop = FALSE]

# One transitive tournament has one 030T triad and its only directed two-path
# is closed. Reversing all arcs is also transitive (loser -> winner convention).
transitive <- make_matches(c("B", "C", "C"), c("A", "B", "A"))
transitive_stats <- stats_for(transitive)
assert_equal(transitive_stats[c("triad_030T", "triad_030C", "directed_two_paths",
                               "closed_directed_two_paths", "directed_transitivity")],
             c(1, 0, 1, 1, 1), "Transitive triangle or directed closure is incorrect.")

# A directed three-cycle has three two-paths and none closes transitively;
# undirected clustering would incorrectly call this maximally transitive.
cycle <- make_matches(c("B", "C", "A"), c("A", "B", "C"))
cycle_stats <- stats_for(cycle)
assert_equal(cycle_stats[c("triad_030T", "triad_030C", "directed_two_paths",
                          "closed_directed_two_paths", "directed_transitivity")],
             c(0, 1, 3, 0, 0), "A cycle was mistaken for a transitive triangle.")

# All reciprocal arcs produce six distinct directed two-paths, all closed.
# Two-player backtracks i -> j -> i must never inflate the denominator.
mutual <- make_matches(c("A", "B", "A", "C", "B", "C"), c("B", "A", "C", "A", "C", "B"))
mutual_stats <- stats_for(mutual)
assert_equal(mutual_stats[c("triad_300", "directed_two_paths", "closed_directed_two_paths",
                           "directed_transitivity")], c(1, 6, 6, 1),
             "Reciprocal triangles or distinct-vertex path counting are incorrect.")

# Under independent fair outcomes for the three tournament fixtures, exactly
# two of eight possible orientations are cycles. This checks the simulation
# distribution against an analytically known null, not another implementation.
set.seed(934)
before <- .Random.seed
result <- analysis_triads("FC24", transitive, players, seed = 418L)
assert_true(identical(before, .Random.seed), "Triads changed the caller's random state.")
assert_true(nrow(result$simulations) == 1000L, "Default must execute 1,000 simulations.")
cycle_null <- get_stat(result, "triad_030C")
assert_true(abs(cycle_null$null_mean - .25) < .06, "Fair triangle null must yield about 25% cycles.")
assert_true(all(rowSums(result$simulations[paste0("triad_", analysis_triads_types())]) == 1),
            "Each simulated three-player graph must have exactly one triad.")
assert_true(all(result$simulations$win_edges == 3) && all(result$simulations$reciprocal_pairs == 0),
            "One fixture per pair must preserve three nonreciprocal win arcs.")
assert_true(identical(result, analysis_triads("FC24", transitive, players, seed = 418L)),
            "A seeded run is not reproducible.")
assert_true(identical(result, analysis_triads("FC24", transitive[3:1, ], players, seed = 418L)),
            "Input row order changed a seeded run.")
swapped <- transitive
swapped$player1_id <- transitive$player2_id
swapped$player2_id <- transitive$player1_id
assert_true(identical(result, analysis_triads("FC24", swapped, players, seed = 418L)),
            "Swapping participant columns changed a seeded run.")

# Repeated meetings must have separate coins. With two meetings of A/B,
# reciprocal outcomes occur half the time, even though their played pair is
# unique. C appears only in a draw and remains a win-graph isolate.
repeated <- make_matches(c("A", "B", "B"), c("B", "A", "C"))
repeated$decision[3] <- "draw"
repeated$winner_id[3] <- repeated$loser_id[3] <- NA_character_
repeat_result <- analysis_triads("FC24", repeated, players, replicates = 300L, seed = 120L)
assert_true(abs(mean(repeat_result$simulations$reciprocal_pairs) - .5) < .12,
            "Repeated fixtures were not randomized independently.")
assert_true(all(repeat_result$simulations$win_edges %in% c(1, 2)),
            "Draw generated a win arc or repeated wins were not aggregated.")
assert_true(all(repeat_result$summary$nodes == 3 & repeat_result$summary$fixtures == 3 &
                repeat_result$summary$decisive_fixtures == 2 & repeat_result$summary$draw_fixtures == 1),
            "Draw-only participants or fixture counts were lost.")
assert_equal(get_stat(repeat_result, "triad_102")$observed, 1,
             "Reciprocal results and a draw-only player must form triad 102.")
for (i in 1:30) {
  randomized <- analysis_triads_randomize_outcomes(repeated)
  assert_true(identical(randomized$player1_id, repeated$player1_id) &&
                identical(randomized$player2_id, repeated$player2_id) &&
                identical(randomized$match_id, repeated$match_id) &&
                identical(randomized[3, ], repeated[3, ]),
              "Randomization changed opponents, fixture identity or a draw.")
  graphs <- analysis_graphs(randomized, players)
  assert_equal(sum(igraph::E(graphs$win)$weight), 2, "Null graph lost a decisive fixture.")
  assert_equal(sort(igraph::E(graphs$played)$weight), c(1, 2), "Played multiplicities changed.")
}

# Undefined directed closure and zero-variance nulls stay explicit. Zero
# variance gives no z-score, while empirical p-values remain valid (one when
# the observed count equals every simulation).
constant <- get_stat(repeat_result, "triad_030C")
assert_true(constant$status == "zero_null_variance" && is.na(constant$z_score) &&
              constant$p_two_sided == 1, "A constant null needs an explicit status and no z-score.")
closure <- get_stat(repeat_result, "directed_transitivity")
assert_true(closure$status == "no_observed_directed_two_paths" && is.na(closure$observed) &&
              is.na(closure$p_two_sided), "Undefined closure was represented as zero.")
star <- make_matches(c("A", "A"), c("B", "C"))
star_result <- analysis_triads("FC24", star, players, replicates = 100L, seed = 11L)
star_closure <- get_stat(star_result, "directed_transitivity")
assert_true(star_closure$null_finite_replicates > 0 && star_closure$null_undefined_replicates > 0,
            "Undefined null closure replicates were not reported.")
assert_true(all(is.finite(result$summary$p_two_sided)) && all(result$summary$p_two_sided > 0 &
              result$summary$p_two_sided <= 1), "Empirical p-values must use the +1 correction.")

small <- analysis_triads("FC24", make_matches("A", "B"), players, replicates = 5L)
assert_true(all(small$summary$status == "fewer_than_three_players") &&
              all(is.na(small$summary$p_two_sided)), "Tiny graphs need explicit unavailable inference.")
empty <- analysis_triads("FC24", transitive[FALSE, ], players, replicates = 5L)
assert_true(all(empty$summary$nodes == 0) && all(empty$summary$player_triples == 0),
            "Empty input should retain a typed, explicit result.")
assert_true(inherits(try(analysis_triads("FC25", transitive, players), silent = TRUE), "try-error"),
            "A mismatched edition scope must be rejected.")
bad <- repeated
bad$winner_id[3] <- "A"
assert_true(inherits(try(analysis_triads("FC24", bad, players), silent = TRUE), "try-error"),
            "Draws with an outcome must be rejected.")
assert_true(inherits(try(analysis_triads("FC24", transitive[c(1, 1), ], players), silent = TRUE), "try-error"),
            "Duplicate fixture IDs must be rejected.")

# Do not introduce .Random.seed for a caller that had none.
rm(".Random.seed", envir = .GlobalEnv)
invisible(analysis_triads("FC24", transitive, players, replicates = 5L))
assert_true(!exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE),
            "A previously absent caller RNG state was not restored.")

cat("Triad tests passed: known directed triads/closure, exact-null expectation, fixture multiplicities, draws, inference statuses and RNG.\n")

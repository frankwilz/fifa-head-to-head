# Run from the repository root: Rscript tests/test_bridges.R
source("R/analysis.R")
source("R/bridges.R")

assert_true <- function(ok, message) if (!isTRUE(ok)) stop(message)
players <- data.frame(player_id = LETTERS[1:8], handle = paste0("Player", LETTERS[1:8]),
                      country = NA_character_, region = NA_character_, stringsAsFactors = FALSE)
make_matches <- function(p1, p2, winner = p1, edition = "FC24", event = "cup") {
  data.frame(match_id = paste0("m", seq_along(p1)), date = "2024-07-13", game_edition = edition,
    tournament_id = event, player1_id = p1, player2_id = p2, winner_id = winner,
    loser_id = ifelse(winner == p1, p2, p1), platform = "PS5", tier = "major",
    source_url = "https://example.invalid/test-fixture", stringsAsFactors = FALSE)
}
row_of <- function(result, id) result$players[result$players$player_id == id, ]

# Path A-B-C-D-E. C lies on 4 of the (5-1)(5-2)/2 = 6 pairs excluding it.
path <- bridges_betweenness("FC24", analysis_graphs(make_matches(c("A","B","C","D"), c("B","C","D","E")), players)$played)
assert_true(row_of(path, "C")$betweenness == 4 && isTRUE(all.equal(row_of(path, "C")$betweenness_normalized, 4 / 6)),
            "Path centre betweenness is wrong.")
assert_true(row_of(path, "B")$betweenness == 3 && row_of(path, "A")$betweenness == 0, "Path betweenness is wrong.")
assert_true(identical(path$players$player_id, c("C", "B", "D", "A", "E")), "Rows should be ordered by rank, then player_id.")
assert_true(identical(path$players$betweenness_rank, c(1, 2.5, 2.5, 4.5, 4.5)), "Ties should share average ranks.")
assert_true(identical(path$players$articulation_point, c(TRUE, TRUE, TRUE, FALSE, FALSE)), "Path articulation points are wrong.")
# Removing C leaves pieces {A,B} and {D,E}: 2 players lose the larger remaining piece.
assert_true(row_of(path, "C")$players_separated == 2L && row_of(path, "B")$players_separated == 1L, "players_separated is wrong.")
assert_true(path$summary$status == "computed" && path$summary$top_player_ids == "C", "Path summary is wrong.")

# Fixture counts are connection strength, not distance: repeated meetings must
# not change shortest paths. Square A-B-C-D with six A-B meetings keeps symmetry.
square <- make_matches(c("A","B","C","D", rep("A", 5)), c("B","C","D","A", rep("B", 5)))
sq <- bridges_betweenness("FC24", analysis_graphs(square, players)$played)
assert_true(all(sq$players$betweenness == 0.5), "Edge weights must not be used as path lengths.")
assert_true(!any(sq$players$articulation_point) && sq$summary$top_player_ids == "A;B;C;D", "Cycle has no articulation point; ties listed.")

# Disconnected scope: star around A plus a separate pair G-H. Normalisation uses
# all 7 players, so the hub scores 6 / 15 rather than 1.
star <- make_matches(c("A","A","A","A","G"), c("B","C","D","E","H"))
st <- bridges_betweenness("FC24", analysis_graphs(star, players)$played)
assert_true(row_of(st, "A")$betweenness == 6 && isTRUE(all.equal(row_of(st, "A")$betweenness_normalized, 6 / 15)),
            "Disconnected normalisation is wrong.")
assert_true(st$summary$components == 2L && st$summary$giant_component_nodes == 5L && row_of(st, "G")$component_nodes == 2L,
            "Component sizes are wrong.")

# Degenerate scopes return explicit statuses instead of failing.
assert_true(bridges_betweenness("x", analysis_graphs(make_matches("A", "B"), players)$played)$summary$status == "too_few_players",
            "Two-player scope status is wrong.")
triangle <- bridges_betweenness("x", analysis_graphs(make_matches(c("A","A","B"), c("B","C","C")), players)$played)
assert_true(triangle$summary$status == "no_intermediary_paths" && is.na(triangle$summary$top_player_ids), "Complete-graph status is wrong.")
lonely <- igraph::make_empty_graph(3, directed = FALSE); igraph::V(lonely)$name <- c("X", "Y", "Z")
assert_true(bridges_betweenness("x", lonely)$summary$status == "no_played_edges", "Edgeless status is wrong.")
empty <- bridges_betweenness("x", igraph::make_empty_graph(0, directed = FALSE))
assert_true(empty$summary$status == "no_players" && nrow(empty$players) == 0L, "Empty graph status is wrong.")
win <- analysis_graphs(make_matches(c("A","B"), c("B","C")), players)$win
assert_true(inherits(try(bridges_betweenness("x", win), silent = TRUE), "try-error"), "Directed graphs should be rejected.")

# ---- Cross-region aggregation ----
# Participant regions arrive keyed by (match_id, player_id), as exported by
# R/competitive_metadata.R. `region_of` maps player -> region for every fixture.
participants_for <- function(fx, region_of, scheme = "test_scheme") {
  p <- data.frame(match_id = rep(fx$match_id, each = 2L),
                  player_id = as.vector(t(as.matrix(fx[c("player1_id", "player2_id")]))), stringsAsFactors = FALSE)
  p$competitive_region <- unname(region_of[p$player_id])
  p$region_scheme <- ifelse(is.na(p$competitive_region), NA_character_, scheme)
  p
}
fx <- make_matches(c("A","A","B","C","A","A","E"), c("C","D","C","D","B","D","A"),
                   winner = c("A","D","B","C","A","A","E"))
fx$decision <- NA_character_
fx <- rbind(fx, transform(make_matches("B", "D"), match_id = "draw", winner_id = NA, loser_id = NA, decision = "draw"))
region_of <- c(A = "EU", B = "EU", C = "NA", D = "NA", E = NA)
cr <- bridges_cross_region("FC24", fx, bridges_participant_regions(participants_for(fx, region_of)), min_decisive = 3L)
# Cross-region: A-C (EU win), A-D (NA win), B-C (EU win), A-D (EU win), B-D draw.
# Same region: C-D, A-B. Unknown: E-A (E has no region).
assert_true(with(cr$coverage, fixtures == 8L && both_regions_known == 7L && same_region == 2L && cross_region == 5L &&
  cross_region_decisive == 4L && cross_region_draws == 1L && region_unknown_excluded == 1L && scheme_mismatch_excluded == 0L &&
  participants_with_region == 15L && region_scheme == "test_scheme" && status == "computed"),
  "Cross-region coverage counts are wrong.")
assert_true(with(cr$pairs, region_a == "EU" && region_b == "NA" && fixtures == 5L && draws == 1L && decisive == 4L &&
  wins_a == 3L && wins_b == 1L && win_rate_a == .75), "Region-pair aggregation is wrong.")
eu <- cr$records[cr$records$region == "EU", ]; na <- cr$records[cr$records$region == "NA", ]
assert_true(eu$wins == 3L && eu$losses == 1L && eu$win_rate == .75 && na$win_rate == .25, "Per-region records are wrong.")

# Regions are event-time: they are read per fixture, so the same player can
# carry different regions in different matches.
two <- make_matches(c("A", "A"), c("C", "C"))
moved <- participants_for(two, c(A = "EU", C = "NA"))
moved$competitive_region[moved$match_id == "m2" & moved$player_id == "A"] <- "NA"
mv <- bridges_cross_region("x", two, bridges_participant_regions(moved))$coverage
assert_true(mv$cross_region == 1L && mv$same_region == 1L, "Regions must be matched by fixture.")

# Regions coded under different schemes are not comparable. Comparability is
# decided per fixture: C's fixtures (A-C, B-C, C-D) are excluded, the rest stay.
mixed <- participants_for(fx, region_of)
mixed$region_scheme[mixed$player_id == "C"] <- "other_scheme"
mx <- bridges_cross_region("x", fx, bridges_participant_regions(mixed), min_decisive = 3L)
assert_true(with(mx$coverage, scheme_mismatch_excluded == 3L && same_region == 1L && cross_region == 3L &&
            cross_region_decisive == 2L && status == "insufficient_decisive_fixtures" &&
            same_region + cross_region + scheme_mismatch_excluded + region_unknown_excluded == fixtures &&
            region_scheme == "other_scheme|test_scheme"), "Mismatched-scheme fixtures must be excluded one by one.")
assert_true(nrow(mx$pairs) == 1L && mx$pairs$region_scheme == "test_scheme" && mx$pairs$decisive == 2L &&
            mx$pairs$wins_a == 1L && all(mx$records$region_scheme == "test_scheme"), "Comparable fixtures must still be aggregated.")
# When no fixture has two regions under one scheme, the scope says so.
split_scheme <- participants_for(fx, region_of)
split_scheme$region_scheme[split_scheme$player_id %in% c("C", "D")] <- "other_scheme"
split_scheme$region_scheme[split_scheme$player_id %in% c("B")] <- "third_scheme"
sp <- bridges_cross_region("x", fx[fx$match_id != "m4", ], bridges_participant_regions(split_scheme))
assert_true(sp$coverage$status == "mixed_region_schemes" && nrow(sp$pairs) == 0L, "All-mismatched status is wrong.")

# A scope spanning two schemes (like `combined`) is stratified: identical labels
# under different schemes are never pooled, and decisive fixtures are not summed
# across schemes to reach the minimum.
strat <- participants_for(fx, region_of)
strat$region_scheme[!is.na(strat$competitive_region) & !strat$match_id %in% c("m1", "m2", "m3", "m4")] <- "s2"
strat$region_scheme[!is.na(strat$competitive_region) & strat$match_id %in% c("m1", "m2", "m3", "m4")] <- "s1"
st <- bridges_cross_region("combined", fx, bridges_participant_regions(strat), min_decisive = 3L)
# s1: A-C (EU), A-D (NA), B-C (EU) cross; C-D same. s2: A-D (EU) and B-D draw cross; A-B same.
assert_true(with(st$coverage, same_region == 2L && cross_region == 5L && cross_region_decisive == 4L &&
            scheme_mismatch_excluded == 0L && region_scheme == "s1|s2" && status == "computed"), "Stratified coverage is wrong.")
p1 <- st$pairs[st$pairs$region_scheme == "s1", ]; p2 <- st$pairs[st$pairs$region_scheme == "s2", ]
assert_true(nrow(st$pairs) == 2L && p1$decisive == 3L && p1$wins_a == 2L && abs(p1$win_rate_a - 2 / 3) < 1e-12 &&
            p2$fixtures == 2L && p2$draws == 1L && p2$decisive == 1L && is.na(p2$win_rate_a) &&
            p2$status == "insufficient_decisive_fixtures", "Pairs must be kept separate by scheme.")
assert_true(nrow(st$records) == 4L && all(st$records$status[st$records$region_scheme == "s2"] == "insufficient_decisive_fixtures"),
            "Per-region records must be kept separate by scheme.")
pooled <- bridges_cross_region("combined", fx, bridges_participant_regions(strat), min_decisive = 4L)
assert_true(pooled$coverage$cross_region_decisive == 4L && pooled$coverage$status == "insufficient_decisive_fixtures" &&
            !any(pooled$records$status == "computed"), "Decisive fixtures must not be pooled across schemes.")

# Below the minimum, rates are withheld with a status.
few <- bridges_cross_region("x", fx, bridges_participant_regions(participants_for(fx, region_of)), min_decisive = 5L)
assert_true(few$coverage$status == "insufficient_decisive_fixtures" && is.na(few$pairs$win_rate_a) &&
            few$pairs$status == "insufficient_decisive_fixtures", "Insufficient-data status is wrong.")
# One shared region: regions are known but nothing is cross-region.
same <- bridges_cross_region("x", fx, bridges_participant_regions(participants_for(fx, c(A = "EU", B = "EU", C = "EU", D = "EU", E = "EU"))))
assert_true(same$coverage$status == "no_decisive_cross_region_fixtures" && same$coverage$same_region == 8L, "Single-region status is wrong.")
# No regions at all: explicit unavailable status, every fixture counted as unknown.
none <- bridges_cross_region("x", fx, NULL)
assert_true(none$coverage$status == "unavailable_no_sourced_regions" && none$coverage$region_unknown_excluded == 8L &&
            nrow(none$pairs) == 0L, "Unavailable status is wrong.")
blank <- bridges_cross_region("x", fx, bridges_participant_regions(participants_for(fx, c(A = NA, B = NA, C = NA, D = NA, E = NA))))
assert_true(blank$coverage$status == "unavailable_no_sourced_regions" && is.na(blank$coverage$region_scheme), "All-unknown status is wrong.")
# The participant table must have one row per fixture participant.
dup <- participants_for(fx, region_of)
assert_true(inherits(try(bridges_participant_regions(rbind(dup, dup[1, ])), silent = TRUE), "try-error"), "Duplicates should fail.")
assert_true(inherits(try(bridges_participant_regions(dup[, c("match_id", "player_id")]), silent = TRUE), "try-error"), "Missing columns should fail.")

# Wrapper covers every analysed scope and the figure renders.
a <- analyze_networks(rbind(make_matches(c("A","B","C","D"), c("B","C","D","E")),
                            make_matches(c("F","G"), c("G","H"), edition = "FC25")), players, cutoff = as.Date("2025-01-01"))
b <- bridge_analysis(a, rbind(make_matches(c("A","B","C","D"), c("B","C","D","E")), make_matches(c("F","G"), c("G","H"), edition = "FC25")))
assert_true(identical(b$summary$scope, c("combined", "FC24", "FC25")) && all(b$coverage$status == "unavailable_no_sourced_regions"),
            "Wrapper scopes are wrong.")
assert_true(inherits(try(bridge_analysis(a, make_matches("A", "B")), silent = TRUE), "try-error"),
            "Mismatched fixtures should be rejected.")
dir <- tempfile("bridges-fig-")
write_bridge_figure(a, b, dir)
assert_true(file.exists(file.path(dir, "bridge-players.png")), "Bridge figure was not written.")
unlink(dir, recursive = TRUE)

cat("Bridge tests passed: known-graph betweenness, path convention, normalisation, statuses, region aggregation.\n")

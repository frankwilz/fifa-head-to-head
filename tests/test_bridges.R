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
regions <- data.frame(player_id = c("A","B","C","D","A"), tournament_id = c("cup","cup","cup","cup","later"),
  region = c("EU","EU","NA","NA","NA"), source_url = "https://example.invalid/region", stringsAsFactors = FALSE)
fx <- make_matches(c("A","A","B","C","A","A","E"), c("C","D","C","D","B","D","A"),
                   winner = c("A","D","B","C","A","A","E"))
fx$decision <- NA_character_
fx <- rbind(fx, transform(make_matches("B", "D"), match_id = "draw", winner_id = NA, loser_id = NA, decision = "draw"))
cr <- bridges_cross_region("FC24", fx, bridges_validate_regions(regions), min_decisive = 3L)
# Cross-region: A-C (EU win), A-D (NA win), B-C (EU win), A-D (EU win), B-D draw.
# Same region: C-D, A-B. Unknown: E-A (E has no region).
assert_true(with(cr$coverage, fixtures == 8L && both_regions_known == 7L && same_region == 2L && cross_region == 5L &&
  cross_region_decisive == 4L && cross_region_draws == 1L && region_unknown_excluded == 1L && status == "computed"),
  "Cross-region coverage counts are wrong.")
assert_true(with(cr$pairs, region_a == "EU" && region_b == "NA" && fixtures == 5L && draws == 1L && decisive == 4L &&
  wins_a == 3L && wins_b == 1L && win_rate_a == .75), "Region-pair aggregation is wrong.")
eu <- cr$records[cr$records$region == "EU", ]; na <- cr$records[cr$records$region == "NA", ]
assert_true(eu$wins == 3L && eu$losses == 1L && eu$win_rate == .75 && na$win_rate == .25, "Per-region records are wrong.")

# Regions are event-time: A is EU at "cup" but NA at "later", so A vs C at "later" is same-region.
later <- make_matches("A", "C", event = "later")
regions_later <- rbind(regions, data.frame(player_id = "C", tournament_id = "later", region = "NA",
                                           source_url = "https://example.invalid/region"))
assert_true(bridges_cross_region("x", later, bridges_validate_regions(regions_later))$coverage$same_region == 1L,
            "Regions must be matched by event.")

# Below the minimum, rates are withheld with a status.
few <- bridges_cross_region("x", fx, bridges_validate_regions(regions), min_decisive = 5L)
assert_true(few$coverage$status == "insufficient_decisive_fixtures" && is.na(few$pairs$win_rate_a) &&
            few$pairs$status == "insufficient_decisive_fixtures", "Insufficient-data status is wrong.")
# No region table: explicit unavailable status, every fixture counted as unknown.
none <- bridges_cross_region("x", fx, NULL)
assert_true(none$coverage$status == "unavailable_no_sourced_regions" && none$coverage$region_unknown_excluded == 8L &&
            nrow(none$pairs) == 0L, "Unavailable status is wrong.")
# Validation: duplicate player/event rows and unsourced regions are rejected.
assert_true(inherits(try(bridges_validate_regions(rbind(regions, regions[1, ])), silent = TRUE), "try-error"), "Duplicates should fail.")
bad <- regions; bad$source_url[1] <- ""
assert_true(inherits(try(bridges_validate_regions(bad), silent = TRUE), "try-error"), "Unsourced regions should fail.")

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

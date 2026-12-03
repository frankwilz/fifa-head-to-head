# Run from the repository root: Rscript tests/test_communities.R
source("R/analysis.R")
source("R/communities.R")
source("R/final_analysis.R")  # analysis_scope_seed() for per-scope seeds

assert_true <- function(ok, message) if (!isTRUE(ok)) stop(message)
players <- data.frame(player_id = LETTERS[1:6], handle = paste0("Player", LETTERS[1:6]),
                      country = NA_character_, region = NA_character_, stringsAsFactors = FALSE)
make_matches <- function(p1, p2) {
  data.frame(match_id = paste0("m", seq_along(p1)), date = "2024-07-13", game_edition = "FC24",
    tournament_id = "test", player1_id = p1, player2_id = p2, winner_id = p1, loser_id = p2,
    platform = "PS5", tier = "major", source_url = "https://example.invalid/test-fixture",
    stringsAsFactors = FALSE)
}

# Two triangles (A-B-C and D-E-F) joined by one C-D fixture: two communities.
two_groups <- make_matches(c("A", "A", "B", "D", "D", "E", "C"), c("B", "C", "C", "E", "F", "F", "D"))
played <- analysis_graphs(two_groups, players)$played
result <- analysis_communities("FC24", played)
m <- result$membership
group <- setNames(m$community, m$player_id)
assert_true(length(unique(group[c("A", "B", "C")])) == 1L, "A, B and C should share a community.")
assert_true(length(unique(group[c("D", "E", "F")])) == 1L, "D, E and F should share a community.")
assert_true(group[["A"]] != group[["D"]], "The two triangles should be separate communities.")
assert_true(result$summary$communities == 2L && result$summary$largest_community == 3L, "Summary counts are wrong.")
assert_true(identical(m$community_size, c(3L, 3L, 3L, 3L, 3L, 3L)), "Community sizes are wrong.")
# Equal sizes: the community containing the smallest player_id (A) is labelled 1.
assert_true(group[["A"]] == 1L, "Labels should be ordered by size, then smallest player_id.")
expected_q <- igraph::modularity(played, m$community, weights = igraph::E(played)$weight)
assert_true(isTRUE(all.equal(result$summary$modularity, expected_q)) && expected_q > 0.3,
            "Modularity should match igraph and show clear structure.")

# Reproducible, and the caller's random stream is left untouched.
set.seed(1); before <- runif(1); set.seed(1)
again <- analysis_communities("FC24", played)
assert_true(identical(runif(1), before), "Community detection must restore the caller's RNG state.")
assert_true(identical(again, result), "Repeated runs should give identical results.")

# Repeated fixtures carry weight: many B-D meetings pull B and D together.
heavy <- make_matches(c("A", "A", "B", "D", "D", "E", "C", rep("B", 6)),
                      c("B", "C", "C", "E", "F", "F", "D", rep("D", 6)))
weighted <- analysis_communities("FC24", analysis_graphs(heavy, players)$played)$membership
assert_true(with(weighted, community[player_id == "B"] == community[player_id == "D"]),
            "Fixture weights should influence community assignment.")

# The directed win network is rejected rather than silently analysed.
win <- analysis_graphs(two_groups, players)$win
assert_true(inherits(try(analysis_communities("FC24", win), silent = TRUE), "try-error"),
            "Directed graphs should be rejected.")

# A graph with players but no fixtures has no structure to report.
lonely <- igraph::make_empty_graph(3, directed = FALSE)
igraph::V(lonely)$name <- c("X", "Y", "Z")
empty <- analysis_communities("none", lonely)
assert_true(empty$summary$communities == 3L && is.na(empty$summary$modularity), "Edgeless graph handling is wrong.")

# ---- Nominal assortativity over fixtures ----
# Matches igraph's coefficient when every edge is one fixture and labels are fixed per player.
ring <- igraph::make_ring(8); igraph::V(ring)$name <- letters[1:8]
types <- c(1, 1, 2, 2, 1, 2, 2, 1)
ends <- igraph::as_edgelist(ring, names = FALSE)
mix <- community_nominal_mixing(types[ends[, 1]], types[ends[, 2]])
assert_true(isTRUE(all.equal(mix$r, igraph::assortativity_nominal(ring, types, directed = FALSE))),
            "Nominal assortativity should match igraph on a simple graph.")
# Hand cases: all within-group (r = 1) and an even bipartite split (r = -1).
assert_true(community_nominal_mixing(c("x", "y"), c("x", "y"))$r == 1, "All same-label fixtures give r = 1.")
bip <- community_nominal_mixing(c("x", "x"), c("y", "y"))
assert_true(bip$r == -1 && bip$within == 0 && bip$expected == .5, "An even bipartite split gives r = -1.")
assert_true(is.na(community_nominal_mixing(c("x", "x"), c("x", "x"))$r), "One category leaves r undefined.")

# Rows: unknown labels and scheme mismatches are excluded and counted; each
# scheme gets its own row; thresholds give statuses rather than numbers.
fx <- make_matches(c("A", "A", "B", "C", "D", "E"), c("B", "C", "C", "D", "E", "F"))
v1 <- c("x", "x", "x", "y", NA, "y"); v2 <- c("x", "y", "y", "y", "y", "y")
s1 <- ifelse(is.na(v1), NA, "s"); s2 <- c("s", "s", "s", "s", "s", "other")
rows <- community_assortativity_rows("t", "region", fx, v1, v2, s1, s2, "fixture", min_fixtures = 4L)
r_s <- rows[rows$scheme == "s", ]
assert_true(nrow(rows) == 2L && r_s$comparable_fixtures == 4L && r_s$unknown_excluded == 1L &&
            r_s$scheme_mismatch_excluded == 1L && r_s$within_fixtures == 2L && r_s$status == "computed" &&
            is.na(r_s$p_upper) && r_s$permutations == 0L, "Event-time rows: exclusions, counts or p-value are wrong.")
assert_true(rows$status[rows$scheme == "other"] == "no_comparable_fixtures", "A scheme with no comparable fixture needs a status.")
few <- community_assortativity_rows("t", "region", fx, v1, v2, s1, s2, "fixture", min_fixtures = 5L)
assert_true(all(few$status != "computed") && all(is.na(few$assortativity)), "Below the minimum, r must be withheld.")
none <- community_assortativity_rows("t", "region", fx, rep(NA, 6), rep(NA, 6), rep(NA, 6), rep(NA, 6), "fixture")
assert_true(nrow(none) == 1L && none$status == "unavailable_no_known_attribute", "No labels needs an unavailable status.")
# Player-level labels get a seeded permutation test that restores the caller's RNG.
labels <- c(A = "x", B = "x", C = "y", D = "y", E = "y", F = "x")
pl <- function() community_assortativity_rows("t", "country", fx, unname(labels[fx$player1_id]), unname(labels[fx$player2_id]),
  rep("c", 6), rep("c", 6), "player", player_labels = labels, min_fixtures = 3L, permutations = 199L, seed = 5L)
set.seed(3); before <- runif(1); set.seed(3)
first <- pl()
assert_true(identical(runif(1), before), "The permutation test must restore the caller's RNG state.")
assert_true(identical(first, pl()) && first$permutations == 199L && first$p_upper > 0 && first$p_upper <= 1,
            "The permutation test should be reproducible with a valid p-value.")

# ---- Degree-preserving null for modularity ----
# Four 5-cliques in a ring are far more modular than their rewirings.
cliques <- igraph::make_full_graph(5)
ringed <- igraph::disjoint_union(cliques, cliques, cliques, cliques)
ringed <- igraph::add_edges(ringed, c(5, 6, 10, 11, 15, 16, 20, 1))
igraph::V(ringed)$name <- sprintf("p%02d", 1:20); igraph::E(ringed)$weight <- 1
found <- analysis_communities("ring", ringed)
null <- community_null_modularity(ringed, found$summary$modularity, replicates = 49L, seed = 9L)
assert_true(null$status == "computed" && null$replicates == 49L && null$p_upper == 1 / 50 &&
            null$q975 < found$summary$modularity, "Clustered graphs should beat every rewiring.")
assert_true(identical(null, community_null_modularity(ringed, found$summary$modularity, replicates = 49L, seed = 9L)),
            "The rewiring null must be reproducible.")
assert_true(community_null_modularity(lonely, NA_real_)$status == "no_played_edges" &&
            community_null_modularity(igraph::make_empty_graph(0, directed = FALSE), NA_real_)$status == "empty_scope" &&
            community_null_modularity(analysis_graphs(make_matches("A", "B"), players)$played, 0)$status == "too_small_for_rewiring",
            "Small scopes need explicit null statuses.")

# ---- Community-attribute agreement ----
comm <- rep(1:2, each = 6)
aligned <- community_attribute_comparison("t", "platform", comm, rep(c("PS", "XB"), each = 6), rep("p", 12),
                                          min_players = 10L, permutations = 199L, seed = 2L)
assert_true(aligned$adjusted_rand == 1 && aligned$nmi == 1 && aligned$p_upper < .05 && aligned$status == "computed",
            "Perfect alignment should give ARI = NMI = 1 and a small p-value.")
assert_true(community_attribute_comparison("t", "x", comm, rep("PS", 12), rep("p", 12))$status == "single_category" &&
            community_attribute_comparison("t", "x", comm, c(rep("PS", 4), rep(NA, 8)), c(rep("p", 4), rep(NA, 8)))$status == "insufficient_players" &&
            community_attribute_comparison("t", "x", rep(1L, 12), rep(c("a", "b"), 6), rep("p", 12))$status == "single_community",
            "Comparison statuses are wrong.")
two_schemes <- community_attribute_comparison("t", "region", comm, rep(c("EU", "NA"), 6), rep(c("s1", "s2"), each = 6), min_players = 3L)
assert_true(identical(two_schemes$scheme, c("s1", "s2")) && all(two_schemes$players_with_attribute == 6L),
            "Each region scheme must be compared separately.")

# ---- Wrapper over analysed scopes ----
cohort <- rbind(two_groups, transform(make_matches(c("A", "B"), c("B", "C")), match_id = c("e1", "e2"), game_edition = "FC25"))
cohort$tournament_id[cohort$game_edition == "FC24" & cohort$player1_id %in% c("D", "E")] <- "other_cup"
players$country <- c("GB", "GB", "GB", "DE", "DE", NA)
a <- analyze_networks(cohort, players, cutoff = as.Date("2025-01-01"))
participants <- data.frame(match_id = rep(cohort$match_id, each = 2L),
  player_id = as.vector(t(as.matrix(cohort[c("player1_id", "player2_id")]))), stringsAsFactors = FALSE)
participants$competitive_region <- ifelse(participants$player_id %in% c("A", "B"), "EU", NA)
participants$region_scheme <- ifelse(is.na(participants$competitive_region), NA, "s")
x <- community_analysis(a, cohort, participants, NULL, base_seed = 1L, replicates = 20L, permutations = 49L,
                        min_fixtures = 3L, min_players = 3L)
assert_true(identical(x$summary$scope, c("combined", "FC24", "FC25")) &&
            identical(x$summary$fixtures, c(9L, 7L, 2L)) && nrow(x$membership) == sum(a$metrics$nodes),
            "Wrapper must cover every analysed scope.")
fc24 <- x$membership[x$membership$scope == "FC24", ]
assert_true(length(unique(fc24$community[fc24$player_id %in% c("A", "B", "C")])) == 1L &&
            all(is.na(fc24$platform)) && identical(fc24$country[fc24$player_id == "D"], "DE"),
            "Membership must carry communities and only sourced attributes.")
p24 <- x$profiles[x$profiles$scope == "FC24", ]
assert_true(sum(p24$internal_fixtures) + sum(p24$boundary_fixtures) / 2 == 7 &&
            p24$dominant_event[p24$community == group[["A"]]] == "test", "Community profiles are wrong.")
assert_true(all(c("country", "competitive_region") %in% x$assortativity$attribute) &&
            !any(x$assortativity$attribute == "platform") && all(x$settings$null_replicates == 20L),
            "Assortativity must cover country and region only.")
cr <- x$assortativity[x$assortativity$scope == "combined" & x$assortativity$attribute == "country", ]
assert_true(cr$comparable_fixtures == 7L && cr$unknown_excluded == 2L, "Country rows must count unknown countries.")
av <- communities_availability(x)
assert_true(identical(av$feature, c("RQ2_communities", "RQ2_attribute_assortativity", "RQ2_region_comparisons")), "Availability rows are wrong.")
assert_true(inherits(try(community_analysis(a, cohort[-1, ], participants), silent = TRUE), "try-error"),
            "Fixtures that do not match the analysed network should fail.")
out <- tempfile("communities-fig-"); write_community_figure(a, x, out)
assert_true(file.exists(file.path(out, "communities.png")), "The community figure should render.")

source("R/report.R")
notes <- community_notes(x)
assert_true(any(grepl("^## RQ2", notes)) && !any(grepl("(NA)", notes, fixed = TRUE)), "RQ2 notes should render without placeholders.")
no_region <- community_analysis(a, cohort, NULL, NULL, base_seed = 1L, replicates = 5L, permutations = 9L)
assert_true(any(grepl("no fixture has two sourced regions", community_notes(no_region), fixed = TRUE)),
            "Notes must say when no region data exists.")

cat("Community tests passed: two-group recovery, labels, modularity, reproducibility, weights, edge cases, assortativity, rewiring null, attribute agreement, wrapper.\n")

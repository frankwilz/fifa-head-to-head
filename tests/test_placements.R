# Run from the repository root: Rscript tests/test_placements.R
source("R/analysis.R"); source("R/placements.R")

players <- data.frame(player_id = c(LETTERS[1:8], "X"), handle = paste0("Player", c(LETTERS[1:8], "X")),
                      country = NA_character_, region = NA_character_, stringsAsFactors = FALSE)
url <- "https://example.invalid/placements"
cutoff <- as.Date("2026-11-06")
fixture <- function(event, winners, losers, edition = "FC24") {
  data.frame(match_id = paste0(event, "_", seq_along(winners)), date = "2024-07-13", game_edition = edition,
    tournament_id = event, player1_id = winners, player2_id = losers, winner_id = winners,
    loser_id = losers, platform = "PS5", tier = "world",
    source_url = "https://example.invalid/test-fixture", stringsAsFactors = FALSE)
}
place <- function(event, player, best, worst, basis = "elimination_round") {
  data.frame(player_id = player, tournament_id = event, placement_best = as.character(best),
    placement_worst = as.character(worst), placement_label = "test", placement_basis = basis,
    source_url = url, evidence_date = "2026-12-01", notes = NA_character_, stringsAsFactors = FALSE)
}
reasons <- function(v, severity = "error") v$issues$reason[v$issues$severity == severity]
row_for <- function(b, event, player) b$comparison[b$comparison$tournament_id == event & b$comparison$player_id %in% player, ]
corr <- function(b, event, which = "all") b$correlations[b$correlations$scope == event &
  b$correlations$comparison == placement_comparisons[[which]], ]

# Four-player knockout: A beats B and C; C beats D. X dominates a second event
# with A, B and C, and a third event has no placement records at all.
cup <- fixture("cup", c("A", "C", "A"), c("B", "D", "C"))
league <- fixture("league", c("X", "X", "X"), c("A", "B", "C"), edition = "FC25")
open <- fixture("open", "B", "D", edition = "FC25")
matches <- rbind(cup, league, open)
cup_places <- rbind(place("cup", "A", 1, 1, "stated_placement"), place("cup", "C", 2, 2, "stated_placement"),
                    place("cup", c("B", "D"), 3, 4), place("cup", "E", 5, 8))
placements <- rbind(cup_places, place("league", "X", 1, 1, "stated_placement"),
                    place("league", "B", NA, NA, NA))
v <- validate_placements(placements, matches, players)
stopifnot(!length(reasons(v)), reasons(v, "warning") == "participation recorded; placement not reported")
b <- placement_benchmark(matches, players, v$placements, cutoff)

# Joins stay within the event: A's cup title never attaches to the league row,
# a placed player without observed matches is reported, not dropped.
stopifnot(row_for(b, "league", "A")$match_status == "no_placement_record",
          is.na(row_for(b, "league", "A")$placement_value),
          row_for(b, "cup", "A")$match_status == "matched",
          row_for(b, "cup", "E")$match_status == "placed_not_in_event_network",
          is.na(row_for(b, "cup", "E")$pagerank), is.na(row_for(b, "cup", "E")$pagerank_rank_matched),
          row_for(b, "league", "B")$match_status == "placement_unknown",
          is.na(row_for(b, "league", "B")$placement_value),
          !"X" %in% b$comparison$player_id[b$comparison$tournament_id == "cup"])
cov <- b$coverage[b$coverage$tournament_id == "cup", ]
stopifnot(cov$event_nodes == 4, cov$event_matches == 3, cov$placement_rows == 5, cov$matched_all == 4,
          cov$matched_stated == 2, cov$placed_not_in_event_network == 1, cov$no_placement_record == 0)

# No pooling: event PageRank equals a fresh analysis of that event alone, even
# though X dominates the league and A also plays there.
alone <- analyze_networks(cup, players, NULL, cutoff)$rankings
alone <- alone[alone$scope == "combined", ]
cup_rows <- b$comparison[b$comparison$tournament_id == "cup" & !is.na(b$comparison$pagerank), ]
stopifnot(isTRUE(all.equal(cup_rows$pagerank, alone$pagerank[match(cup_rows$player_id, alone$player_id)])))

# Ties and ranges: a shared range gets its midpoint, which equals the average
# rank of the places it covers.
stopifnot(placement_value(5, 8) == mean(5:8), row_for(b, "cup", "B")$placement_value == 3.5,
          row_for(b, "cup", "D")$placement_value == 3.5,
          row_for(b, "cup", "B")$placement_rank_matched == row_for(b, "cup", "D")$placement_rank_matched)
quarter <- rbind(place("cup", c("A", "B", "C", "D"), 5, 8))
q <- validate_placements(quarter, matches, players)
stopifnot(!length(reasons(q)), all(q$placements$placement_value == 6.5))

# Rank direction: the champion has the top event PageRank and placement 1, so
# agreement must be positive; reversing the finishes must make it negative.
stopifnot(corr(b, "cup")$status == "computed", corr(b, "cup")$n_complete == 4, corr(b, "cup")$spearman_rho > 0)
reversed <- rbind(place("cup", "D", 1, 1, "stated_placement"), place("cup", "B", 2, 2, "stated_placement"),
                  place("cup", c("A", "C"), 3, 4))
rb <- placement_benchmark(cup, players, validate_placements(reversed, cup, players)$placements, cutoff)
stopifnot(corr(rb, "cup")$spearman_rho < 0)

# Basis split: only two cup rows are stated, so that comparison cannot compute.
stopifnot(corr(b, "cup", "stated")$n_complete == 2,
          corr(b, "cup", "stated")$status == "insufficient_complete_pairs")

# Missing data: one matched league player is insufficient; an event with no rows
# gets an explicit status; identical finishes are a constant variable.
stopifnot(corr(b, "league")$status == "insufficient_complete_pairs", corr(b, "league")$n_complete == 1,
          is.na(corr(b, "league")$spearman_rho), corr(b, "open")$status == "no_placement_records",
          corr(b, "open", "stated")$status == "no_placement_records",
          all(row_for(b, "open", c("B", "D"))$match_status == "no_placement_record"))
group <- fixture("group", c("F", "G", "H"), c("G", "H", "F"))
flat <- validate_placements(place("group", c("F", "G", "H"), 2, 4), group, players)
stopifnot(corr(placement_benchmark(group, players, flat$placements, cutoff), "group")$status == "constant_variable")

# Validation errors: identity joins, range bookkeeping and provenance.
bad <- function(rows, reason, known = unique(matches$tournament_id)) {
  v <- validate_placements(rows, matches, players, known)
  if (!reason %in% reasons(v)) stop("Expected placement error: ", reason)
}
bad(place("cup", "Z", 1, 1), "unknown player_id")
bad(place("nowhere", "A", 1, 1), "unknown tournament_id")
bad(rbind(place("cup", "A", 1, 1), place("cup", "A", 2, 2)), "duplicate player placement for one event")
bad(place("cup", c("A", "B", "C", "D", "E"), 5, 8), "more players than places in a placement range")
bad(rbind(place("cup", c("A", "B"), 3, 4), place("cup", "C", 4, 6)), "overlapping placement ranges within one event")
bad(place("cup", "A", 4, 2), "placement_best is after placement_worst")
bad(place("cup", "A", 2, NA), "placement range needs both bounds or neither")
bad(place("cup", "A", 0, 1.5), "placement bounds must be positive integers")
bad(place("cup", "A", 1, 1, "guess"), "placement_basis must be stated_placement or elimination_round")
no_url <- place("cup", "A", 1, 1); no_url$source_url <- "http://example.invalid/x"
bad(no_url, "placements need HTTPS source URL")
no_date <- place("cup", "A", 1, 1); no_date$evidence_date <- "2026-13-01"
bad(no_date, "evidence_date must be a valid ISO date")
# A reviewed event whose matches all fall after the cutoff is excluded, not an error.
late <- validate_placements(place("future", "A", 1, 1), matches, players, c(unique(matches$tournament_id), "future"))
stopifnot(!length(reasons(late)), reasons(late, "excluded") == "event has no eligible matches at the cutoff",
          nrow(late$placements) == 0)

cat("Placement benchmark tests passed.\n")

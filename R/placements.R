# RQ1 tournament-placement benchmark (issue #21).
#
# Each event is compared only with its own network: PageRank is recomputed from
# that event's matches, never taken from the pooled or edition graph.
#
# Placements are sourced ranges [placement_best, placement_worst]. An exact
# finish has equal bounds. A tied group (for example four quarterfinal losers,
# 5-8) shares the range midpoint; when the group fills its range this equals
# mean(5:8) = 6.5, the same value rank(ties.method = "average") assigns, so the
# convention matches the rest of the project. No exact places are invented.
#
# Rank direction: placement 1 is best and PageRank is higher-is-better, so the
# correlation is computed between the PageRank tie score and -placement_value.
# A positive rho means agreement, as for pagerank_vs_wins/pagerank_vs_earnings.

placement_columns <- c("player_id", "tournament_id", "placement_best", "placement_worst",
                       "placement_label", "placement_basis", "source_url", "evidence_date", "notes")
placement_bases <- c("stated_placement", "elimination_round")
placement_comparisons <- c(all = "pagerank_vs_placement_all_bases",
                           stated = "pagerank_vs_placement_stated_only")

placement_value <- function(best, worst) (best + worst) / 2

placement_empty_comparison <- function() {
  data.frame(tournament_id = character(), game_edition = character(), tier = character(),
    player_id = character(), handle = character(), match_status = character(),
    pagerank = numeric(), pagerank_rank_event = numeric(), wins = numeric(),
    losses = numeric(), matches_played = numeric(), placement_best = numeric(),
    placement_worst = numeric(), placement_value = numeric(), placement_label = character(),
    placement_basis = character(), pagerank_rank_matched = numeric(),
    placement_rank_matched = numeric(), placement_source_url = character(),
    stringsAsFactors = FALSE)
}

placement_empty_coverage <- function() {
  data.frame(tournament_id = character(), game_edition = character(), tier = character(),
    event_nodes = integer(), event_matches = integer(), placement_rows = integer(),
    matched_all = integer(), matched_stated = integer(), no_placement_record = integer(),
    placed_not_in_event_network = integer(), placement_unknown = integer(),
    stringsAsFactors = FALSE)
}

# Returns eligible placement rows (with numeric bounds and placement_value) and
# an issues table shaped like validate_inputs(). `matches` must already be the
# cutoff-eligible matches; `known_tournaments` lists every reviewed event ID
# (raw matches plus tournaments.csv) so a known event with no eligible matches is
# excluded rather than treated as a typo.
validate_placements <- function(placements, matches, players,
                                known_tournaments = unique(matches$tournament_id)) {
  missing <- setdiff(placement_columns, names(placements))
  if (length(missing)) stop("Placements table is missing columns: ", paste(missing, collapse = ", "))
  issues <- data.frame(table = character(), row = integer(), id = character(),
                       severity = character(), reason = character(), stringsAsFactors = FALSE)
  blank <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  ids <- paste0(placements$tournament_id, ":", placements$player_id)
  add <- function(rows, severity, reason) {
    if (length(rows)) issues <<- rbind(issues, data.frame(table = "placements", row = rows,
      id = ids[rows], severity = severity, reason = reason, stringsAsFactors = FALSE))
  }
  https <- function(x) !blank(x) & grepl("^https://[^/?#[:space:]]+([/?#][^[:space:]]*)?$", x)
  add(which(blank(placements$player_id) | blank(placements$tournament_id)), "error", "missing player_id or tournament_id")
  add(which(!blank(placements$player_id) & !placements$player_id %in% players$player_id), "error", "unknown player_id")
  known_event <- placements$tournament_id %in% known_tournaments
  eligible_event <- placements$tournament_id %in% matches$tournament_id
  add(which(!blank(placements$tournament_id) & !known_event & !eligible_event), "error", "unknown tournament_id")
  add(which(known_event & !eligible_event), "excluded", "event has no eligible matches at the cutoff")
  number <- function(x) suppressWarnings(as.numeric(as.character(x)))
  best <- number(placements$placement_best); worst <- number(placements$placement_worst)
  unknown <- blank(placements$placement_best) & blank(placements$placement_worst)
  one_sided <- xor(blank(placements$placement_best), blank(placements$placement_worst))
  integer_ok <- function(v, raw) blank(raw) | (is.finite(v) & v >= 1 & v == floor(v))
  bad_bound <- !integer_ok(best, placements$placement_best) | !integer_ok(worst, placements$placement_worst)
  add(which(one_sided), "error", "placement range needs both bounds or neither")
  add(which(bad_bound), "error", "placement bounds must be positive integers")
  reversed <- !unknown & !one_sided & !bad_bound & best > worst
  add(which(reversed), "error", "placement_best is after placement_worst")
  basis_ok <- placements$placement_basis %in% placement_bases | (unknown & blank(placements$placement_basis))
  add(which(!basis_ok), "error", "placement_basis must be stated_placement or elimination_round")
  add(which(!https(placements$source_url)), "error", "placements need HTTPS source URL")
  dates <- suppressWarnings(as.Date(as.character(placements$evidence_date), format = "%Y-%m-%d"))
  add(which(is.na(dates) | format(dates, "%Y-%m-%d") != placements$evidence_date), "error", "evidence_date must be a valid ISO date")
  key <- paste(placements$player_id, placements$tournament_id, sep = "\r")
  add(which(duplicated(key) | duplicated(key, fromLast = TRUE)), "error", "duplicate player placement for one event")
  add(which(unknown), "warning", "participation recorded; placement not reported")
  # A shared range cannot hold more players than places, and two different
  # ranges in one event cannot overlap; either signals a transcription error.
  usable <- which(!unknown & !one_sided & !bad_bound & !reversed)
  for (event in unique(placements$tournament_id[usable])) {
    rows <- usable[placements$tournament_id[usable] == event]
    span <- paste(best[rows], worst[rows])
    for (s in unique(span)) {
      at <- rows[span == s]
      if (length(at) > worst[at[1]] - best[at[1]] + 1) add(at, "error", "more players than places in a placement range")
    }
    ranges <- unique(data.frame(b = best[rows], w = worst[rows]))
    if (nrow(ranges) > 1L) for (i in seq_len(nrow(ranges) - 1L)) for (j in seq(i + 1L, nrow(ranges))) {
      if (ranges$b[i] <= ranges$w[j] && ranges$b[j] <= ranges$w[i]) {
        at <- rows[(best[rows] == ranges$b[i] & worst[rows] == ranges$w[i]) |
                   (best[rows] == ranges$b[j] & worst[rows] == ranges$w[j])]
        add(at, "error", "overlapping placement ranges within one event")
      }
    }
  }
  issues <- issues[!duplicated(issues[, c("row", "reason")]), , drop = FALSE]
  keep <- eligible_event
  out <- placements[keep, , drop = FALSE]
  out$placement_best <- best[keep]; out$placement_worst <- worst[keep]
  out$placement_value <- placement_value(out$placement_best, out$placement_worst)
  rownames(out) <- NULL; rownames(issues) <- NULL
  list(placements = out, issues = issues)
}

placement_correlation <- function(event, comparison, rows) {
  analysis_spearman(event, comparison, analysis_pagerank_tie_score(rows$pagerank), -rows$placement_value)
}

placement_benchmark <- function(matches, players, placements, cutoff) {
  result <- list(comparison = placement_empty_comparison(), correlations = analysis_empty_correlations(),
                 coverage = placement_empty_coverage())
  collapse <- function(x) { x <- sort(unique(x[!is.na(x)])); if (length(x)) paste(x, collapse = ";") else NA_character_ }
  for (event in sort(unique(matches$tournament_id))) {
    event_matches <- matches[matches$tournament_id == event, , drop = FALSE]
    network <- analyze_networks(event_matches, players, NULL, cutoff)
    r <- network$rankings[network$rankings$scope == "combined", , drop = FALSE]
    p <- placements[placements$tournament_id == event, , drop = FALSE]
    ids <- sort(union(r$player_id, p$player_id))
    at_r <- match(ids, r$player_id); at_p <- match(ids, p$player_id)
    in_network <- !is.na(at_r)
    has_place <- !is.na(at_p) & is.finite(p$placement_value[at_p])
    status <- ifelse(!in_network, "placed_not_in_event_network",
               ifelse(is.na(at_p), "no_placement_record",
                ifelse(has_place, "matched", "placement_unknown")))
    rows <- data.frame(tournament_id = rep(event, length(ids)),
      game_edition = collapse(event_matches$game_edition), tier = collapse(event_matches$tier),
      player_id = ids, handle = players$handle[match(ids, players$player_id)], match_status = status,
      pagerank = r$pagerank[at_r], pagerank_rank_event = r$pagerank_rank[at_r], wins = r$wins[at_r],
      losses = r$losses[at_r], matches_played = r$matches_played[at_r],
      placement_best = p$placement_best[at_p], placement_worst = p$placement_worst[at_p],
      placement_value = p$placement_value[at_p], placement_label = p$placement_label[at_p],
      placement_basis = p$placement_basis[at_p], pagerank_rank_matched = NA_real_,
      placement_rank_matched = NA_real_, placement_source_url = p$source_url[at_p],
      stringsAsFactors = FALSE)
    matched <- which(rows$match_status == "matched")
    rows$pagerank_rank_matched[matched] <- rank(-analysis_pagerank_tie_score(rows$pagerank[matched]), ties.method = "average")
    rows$placement_rank_matched[matched] <- rank(rows$placement_value[matched], ties.method = "average")
    rows <- rows[order(is.na(rows$placement_value), rows$placement_value,
                       is.na(rows$pagerank_rank_event), rows$pagerank_rank_event, rows$player_id), , drop = FALSE]
    result$comparison <- rbind(result$comparison, rows)
    both <- rows[rows$match_status == "matched", , drop = FALSE]
    stated <- both[both$placement_basis %in% "stated_placement", , drop = FALSE]
    correlations <- rbind(placement_correlation(event, placement_comparisons[["all"]], both),
                          placement_correlation(event, placement_comparisons[["stated"]], stated))
    if (!nrow(p)) correlations$status <- "no_placement_records"
    result$correlations <- rbind(result$correlations, correlations)
    result$coverage <- rbind(result$coverage, data.frame(tournament_id = event,
      game_edition = rows$game_edition[1], tier = rows$tier[1], event_nodes = nrow(r),
      event_matches = nrow(event_matches), placement_rows = nrow(p), matched_all = nrow(both),
      matched_stated = nrow(stated), no_placement_record = sum(status == "no_placement_record"),
      placed_not_in_event_network = sum(status == "placed_not_in_event_network"),
      placement_unknown = sum(status == "placement_unknown"), stringsAsFactors = FALSE))
  }
  rownames(result$comparison) <- NULL; rownames(result$correlations) <- NULL; rownames(result$coverage) <- NULL
  result
}

placement_status <- function(benchmark) {
  if (is.null(benchmark)) return("No sourced placement table was supplied; the placement benchmark is unavailable.")
  all_bases <- benchmark$correlations[benchmark$correlations$comparison == placement_comparisons[["all"]], , drop = FALSE]
  stated <- benchmark$correlations[benchmark$correlations$comparison == placement_comparisons[["stated"]], , drop = FALSE]
  paste0("Per-event comparisons computed for ", sum(all_bases$status == "computed"), " of ", nrow(all_bases),
    " events using all placement bases and ", sum(stated$status == "computed"), " using stated placements only; ",
    sum(benchmark$coverage$matched_all), " matched player-event pairs (", sum(benchmark$coverage$matched_stated),
    " stated). Positive rho means higher event PageRank goes with a better finish.")
}

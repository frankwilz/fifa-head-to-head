# Audit the bounded observed cohort; this does not certify unobserved history.
analysis_cohort_audit <- function(matches, players, inventory = NULL, decisions = NULL) {
  required <- c("match_id", "tournament_id", "game_edition", "player1_id", "player2_id", "source_url")
  if (!all(required %in% names(matches))) stop("Cohort audit needs canonical match identifiers and sources.")
  if (!all(c("player_id", "handle", "source_url") %in% names(players))) stop("Cohort audit needs canonical players.")
  if (anyNA(matches$match_id) || anyDuplicated(matches$match_id)) stop("Audit requires unique match IDs.")
  if (anyNA(players$player_id) || anyDuplicated(players$player_id)) stop("Audit requires unique player IDs.")
  ids <- unique(c(matches$player1_id, matches$player2_id))
  if (anyNA(ids) || any(!ids %in% players$player_id)) stop("Audit found an unknown participant.")
  empty <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  if (is.null(decisions)) decisions <- data.frame(decision_id = character(), decision_type = character(),
    record_ids = character(), player_id = character(), source_url = character(), decision = character(),
    reason = character(), reviewed_at = character(), stringsAsFactors = FALSE)
  fields <- c("decision_id", "decision_type", "record_ids", "player_id", "source_url", "decision", "reason", "reviewed_at")
  if (!all(fields %in% names(decisions)) || anyDuplicated(decisions$decision_id)) stop("Invalid cohort decisions table.")
  if (nrow(decisions)) {
    if (any(empty(decisions$decision_id) | empty(decisions$reason) | empty(decisions$decision))) stop("Decisions need an ID, outcome and reason.")
    if (any(!grepl("^https://[^[:space:]]+$", decisions$source_url))) stop("Audit decisions need HTTPS evidence.")
    dates <- as.Date(decisions$reviewed_at, format = "%Y-%m-%d")
    if (anyNA(dates) || any(format(dates, "%Y-%m-%d") != decisions$reviewed_at)) stop("Invalid audit review date.")
    linked_players <- decisions$player_id[!empty(decisions$player_id)]
    if (any(!linked_players %in% players$player_id)) stop("Decision references an unknown canonical player.")
    links <- unlist(strsplit(decisions$record_ids[!empty(decisions$record_ids)], "|", fixed = TRUE))
    if (any(!links %in% matches$match_id)) stop("Decision references an unknown match.")
  }
  events <- data.frame(tournament_id = character(), game_edition = character(), observed_matches = integer(),
    observed_players = integer(), exact_dates = integer(), event_end_bounds = integer(), distinct_sources = integer(),
    cohort_status = character(), expected_matches = integer(), observed_scope = character(), omitted_scope = character(),
    source_url = character(), reviewed_at = character(), stringsAsFactors = FALSE)
  if (!is.null(inventory)) {
    needed <- c("tournament_id", "game_edition", "cohort_status", "expected_matches", "observed_scope", "omitted_scope", "source_url", "reviewed_at")
    if (!all(needed %in% names(inventory)) || anyDuplicated(paste(inventory$tournament_id, inventory$game_edition))) stop("Invalid event inventory.")
    if (any(!inventory$cohort_status %in% c("complete_selected_event", "partial_event"))) stop("Unknown inventory completeness status.")
    if (any(empty(inventory$tournament_id) | empty(inventory$game_edition) |
            empty(inventory$observed_scope) | empty(inventory$omitted_scope))) stop("Inventory needs explicit event, edition and coverage scope.")
    if (any(empty(inventory$source_url) | !grepl("^https://[^[:space:]]+$", inventory$source_url))) stop("Inventory needs HTTPS source evidence.")
    reviewed <- suppressWarnings(as.Date(inventory$reviewed_at, format = "%Y-%m-%d"))
    if (anyNA(reviewed) || any(format(reviewed, "%Y-%m-%d") != inventory$reviewed_at)) stop("Invalid inventory review date.")
    expected_text <- as.character(inventory$expected_matches)
    expected <- suppressWarnings(as.numeric(expected_text))
    known <- !empty(expected_text)
    if (any(known & (!is.finite(expected) | expected < 0 | expected != floor(expected) |
                     expected > .Machine$integer.max))) stop("Expected fixture counts must be nonnegative whole numbers.")
    if (any(inventory$cohort_status == "complete_selected_event" & !known)) stop("Complete events require an expected fixture count.")
  }
  for (tournament in unique(matches$tournament_id)) {
    selected <- matches[matches$tournament_id == tournament, , drop = FALSE]
    editions <- unique(selected$game_edition)
    if (length(editions) != 1L) stop("A tournament ID must identify one edition.")
    at <- if (is.null(inventory)) NA_integer_ else match(paste(tournament, editions), paste(inventory$tournament_id, inventory$game_edition))
    inv <- function(field, default = NA_character_) if (is.na(at)) default else inventory[[field]][at]
    expected <- suppressWarnings(as.integer(inv("expected_matches")))
    status <- inv("cohort_status", "not_reviewed")
    if (status == "complete_selected_event" && (is.na(expected) || nrow(selected) != expected)) stop("Complete-event inventory count disagrees with observations: ", tournament)
    exact <- if ("date_precision" %in% names(selected)) sum(selected$date_precision == "day", na.rm = TRUE) else if ("date" %in% names(selected)) sum(!empty(selected$date)) else 0L
    bounds <- if ("date_precision" %in% names(selected)) sum(selected$date_precision == "event_end", na.rm = TRUE) else 0L
    events <- rbind(events, data.frame(tournament_id = tournament, game_edition = editions,
      observed_matches = nrow(selected), observed_players = length(unique(c(selected$player1_id, selected$player2_id))),
      exact_dates = exact, event_end_bounds = bounds, distinct_sources = length(unique(selected$source_url)),
      cohort_status = status, expected_matches = expected, observed_scope = inv("observed_scope"),
      omitted_scope = inv("omitted_scope"), source_url = inv("source_url"), reviewed_at = inv("reviewed_at"), stringsAsFactors = FALSE))
  }
  candidates <- data.frame(candidate_id = character(), tournament_id = character(), player_a = character(),
    player_b = character(), records = integer(), record_ids = character(), distinct_sources = integer(),
    review_status = character(), decision_id = character(), stringsAsFactors = FALSE)
  keys <- paste(matches$tournament_id, pmin(matches$player1_id, matches$player2_id), pmax(matches$player1_id, matches$player2_id), sep = "|")
  for (key in unique(keys[duplicated(keys)])) {
    selected <- matches[keys == key, , drop = FALSE]
    matches_review <- which(vapply(decisions$record_ids, function(x) {
      if (empty(x)) return(FALSE)
      setequal(strsplit(x, "|", fixed = TRUE)[[1]], selected$match_id)
    }, logical(1)) & decisions$decision_type == "repeated_pair")
    if (length(matches_review) > 1L) stop("More than one audit decision for a repeated pair.")
    candidates <- rbind(candidates, data.frame(candidate_id = paste0("pair_", nrow(candidates) + 1L),
      tournament_id = selected$tournament_id[1], player_a = min(selected$player1_id[1], selected$player2_id[1]),
      player_b = max(selected$player1_id[1], selected$player2_id[1]), records = nrow(selected),
      record_ids = paste(sort(selected$match_id), collapse = "|"), distinct_sources = length(unique(selected$source_url)),
      review_status = if (length(matches_review)) decisions$decision[matches_review] else "needs_review",
      decision_id = if (length(matches_review)) decisions$decision_id[matches_review] else NA_character_, stringsAsFactors = FALSE))
  }
  identities <- players[players$player_id %in% ids, c("player_id", "handle", "source_url"), drop = FALSE]
  identities$identity_status <- "source_handle_retained"
  identities$decision_ids <- NA_character_
  for (i in seq_len(nrow(identities))) {
    at <- which(!empty(decisions$player_id) & decisions$player_id == identities$player_id[i] & decisions$decision_type == "identity")
    if (length(at)) {
      identities$identity_status[i] <- paste(unique(decisions$decision[at]), collapse = "|")
      identities$decision_ids[i] <- paste(decisions$decision_id[at], collapse = "|")
    }
  }
  # A handle identifies the source record, not a verified legal identity.
  summary <- data.frame(measure = c("observed_matches", "observed_players", "observed_events", "complete_selected_events", "repeated_pair_groups", "unreviewed_repeated_pairs", "reviewed_identity_decisions"),
    value = c(nrow(matches), length(ids), nrow(events), sum(events$cohort_status == "complete_selected_event"),
      nrow(candidates), sum(candidates$review_status == "needs_review"), sum(decisions$decision_type == "identity")), stringsAsFactors = FALSE)
  list(events = events, duplicate_candidates = candidates, identities = identities,
    decisions = decisions, summary = summary)
}

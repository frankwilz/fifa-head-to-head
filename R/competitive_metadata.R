# Retrospective, event-specific evidence. reviewed_at is a knowledge snapshot;
# it is deliberately independent of the match eligibility cutoff.
analysis_competitive_metadata <- function(matches, players, observations = NULL,
                                          reviewed_at = as.Date("2026-12-01")) {
  empty <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  date_value <- function(x, label) {
    text <- as.character(x)
    result <- suppressWarnings(as.Date(text, format = "%Y-%m-%d"))
    if (anyNA(result) || any(format(result, "%Y-%m-%d") != text)) stop(label, " needs YYYY-MM-DD dates.")
    result
  }
  reviewed_at <- date_value(reviewed_at, "reviewed_at")
  if (length(reviewed_at) != 1L) stop("reviewed_at must be a single date.")
  required <- c("match_id", "tournament_id", "game_edition", "player1_id", "player2_id", "date", "platform", "source_url")
  if (!all(required %in% names(matches))) stop("Competitive metadata needs canonical match fields.")
  if (!"player_id" %in% names(players) || anyDuplicated(players$player_id) || anyNA(players$player_id)) stop("Competitive metadata needs unique players.")
  if (anyNA(matches$match_id) || anyDuplicated(matches$match_id)) stop("Competitive metadata needs unique match IDs.")
  if (anyNA(c(matches$player1_id, matches$player2_id)) || any(!c(matches$player1_id, matches$player2_id) %in% players$player_id)) stop("Unknown metadata match participant.")
  fields <- c("metadata_id", "player_id", "tournament_id", "game_edition", "field", "value", "valid_from", "valid_to", "source_url", "context_source_url", "retrieved_at", "status", "notes")
  if (is.null(observations)) observations <- as.data.frame(setNames(replicate(length(fields), character(), simplify = FALSE), fields), stringsAsFactors = FALSE)
  if (!all(fields %in% names(observations))) stop("Competitive metadata observation schema is incomplete.")
  if (!"scheme" %in% names(observations)) observations$scheme <- rep(NA_character_, nrow(observations))
  if (!"validity_basis" %in% names(observations)) observations$validity_basis <- rep("date_window", nrow(observations))
  if (!"match_id" %in% names(observations)) observations$match_id <- rep("*", nrow(observations))
  observations$match_id[empty(observations$match_id)] <- "*"
  if (nrow(observations)) {
    if (any(empty(observations$metadata_id)) || anyDuplicated(observations$metadata_id)) stop("Metadata IDs must be unique and nonmissing.")
    if (any(!observations$field %in% c("competitive_region", "platform")) || any(!observations$status %in% c("verified", "unknown"))) stop("Unsupported metadata field or status.")
    if (any(!observations$validity_basis %in% c("date_window", "entire_event"))) stop("Unknown metadata validity basis.")
    if (any(!observations$player_id %in% c("*", players$player_id))) stop("Metadata references an unknown player.")
    if (any(empty(observations$tournament_id) | empty(observations$game_edition) | empty(observations$notes))) stop("Metadata needs an event, edition and evidence notes.")
    from <- date_value(observations$valid_from, "valid_from")
    to <- date_value(observations$valid_to, "valid_to")
    retrieval <- date_value(observations$retrieved_at, "retrieved_at")
    if (any(from > to)) stop("Metadata validity interval is reversed.")
    verified <- observations$status == "verified"
    if (any(verified & observations$field == "competitive_region" & empty(observations$scheme))) stop("Verified regions require an explicit coding scheme.")
    if (any(verified & (empty(observations$value) | empty(observations$source_url) | !grepl("^https://[^[:space:]]+$", observations$source_url)))) stop("Verified metadata requires a value and HTTPS evidence.")
    if (any(!verified & !empty(observations$value))) stop("Unknown metadata cannot carry an asserted value.")
    if (any(!empty(observations$context_source_url) & !grepl("^https://[^[:space:]]+$", observations$context_source_url))) stop("Metadata context evidence must be HTTPS.")
  } else {
    from <- to <- retrieval <- as.Date(character())
  }
  canonical_platform <- function(x) {
    x[empty(x)] <- NA_character_
    x[x %in% c("PlayStation 5", "PlayStation5")] <- "PS5"
    x[x %in% c("PS4", "PlayStation4")] <- "PlayStation 4"
    x
  }
  dates <- as.character(matches$date)
  imprecise <- empty(dates)
  if (any(imprecise)) {
    if (!"event_end_date" %in% names(matches)) stop("Unknown match dates need an event end bound.")
    dates[imprecise] <- as.character(matches$event_end_date[imprecise])
  }
  effective_dates <- date_value(dates, "Match day/event end bound")
  participants <- matches[rep(seq_len(nrow(matches)), each = 2L), c("match_id", "tournament_id", "game_edition"), drop = FALSE]
  participants$player_id <- as.vector(t(as.matrix(matches[c("player1_id", "player2_id")])))
  participants$match_date <- rep(as.character(matches$date), each = 2L)
  participants$date_basis <- rep(ifelse(imprecise, "event_end_bound", "exact_day"), each = 2L)
  participants$metadata_reviewed_at <- rep(as.character(reviewed_at), nrow(participants))
  participants$competitive_region <- rep(NA_character_, nrow(participants))
  participants$region_status <- rep("not_sourced", nrow(participants))
  participants$region_source_url <- rep(NA_character_, nrow(participants))
  participants$region_retrieved_at <- rep(NA_character_, nrow(participants))
  participants$region_scheme <- rep(NA_character_, nrow(participants))
  participants$platform <- canonical_platform(rep(as.character(matches$platform), each = 2L))
  participants$platform_status <- ifelse(empty(participants$platform), "not_sourced", "recorded_match")
  source_column <- if ("platform_source_url" %in% names(matches)) matches$platform_source_url else matches$source_url
  participants$platform_source_url <- ifelse(empty(participants$platform), NA_character_, rep(as.character(source_column), each = 2L))
  # Legacy CSVs do not record a retrieval date per platform observation.
  participants$platform_retrieved_at <- rep(NA_character_, nrow(participants))
  issues <- data.frame(match_id = character(), player_id = character(), field = character(), status = character(), metadata_ids = character(), reason = character(), stringsAsFactors = FALSE)
  for (i in seq_len(nrow(participants))) {
    row <- participants[i, , drop = FALSE]
    when <- effective_dates[(i + 1L) %/% 2L]
    event <- observations$tournament_id == row$tournament_id & observations$game_edition == row$game_edition & observations$player_id %in% c("*", row$player_id) & observations$match_id %in% c("*", row$match_id)
    for (field in c("competitive_region", "platform")) {
      prefix <- if (field == "competitive_region") "region" else "platform"
      relevant <- which(event & observations$field == field)
      applicable <- relevant[from[relevant] <= when & to[relevant] >= when & retrieval[relevant] <= reviewed_at]
      # An event-end bound is not the observed day. Without an earlier bound,
      # only evidence explicitly covering the entire event is safe to apply.
      uncertain <- applicable[imprecise[(i + 1L) %/% 2L] &
                               observations$validity_basis[applicable] != "entire_event"]
      applicable <- setdiff(applicable, uncertain)
      verified <- applicable[observations$status[applicable] == "verified"]
      if (!length(verified)) {
        if (length(relevant) && empty(participants[[field]][i])) {
          participants[[paste0(prefix, "_status")]][i] <- if (length(uncertain)) "uncertain_match_date" else if (any(retrieval[relevant] > reviewed_at)) "not_available_at_review" else if (!length(applicable)) "outside_validity" else "not_sourced"
        }
        next
      }
      values <- observations$value[verified]
      if (field == "platform") values <- canonical_platform(values)
      prior <- participants[[field]][i]
      # Never select a convenient source when overlapping evidence disagrees.
      conflict <- length(unique(values)) > 1L || (!empty(prior) && any(values != prior))
      schemes <- unique(observations$scheme[verified])
      if (field == "competitive_region" && length(schemes) != 1L) conflict <- TRUE
      urls <- unique(c(observations$source_url[verified], observations$context_source_url[verified]))
      urls <- urls[!empty(urls)]
      participants[[paste0(prefix, "_source_url")]][i] <- paste(urls, collapse = "|")
      participants[[paste0(prefix, "_retrieved_at")]][i] <- paste(sort(unique(observations$retrieved_at[verified])), collapse = "|")
      participants[[field]][i] <- if (conflict) NA_character_ else values[1]
      participants[[paste0(prefix, "_status")]][i] <- if (conflict) "conflict" else "verified"
      if (field == "competitive_region") participants$region_scheme[i] <- paste(schemes, collapse = "|")
      if (conflict) issues <- rbind(issues, data.frame(match_id = row$match_id, player_id = row$player_id,
        field = field, status = "conflict", metadata_ids = paste(observations$metadata_id[verified], collapse = "|"),
        reason = "Applicable sources disagree; value withheld, original match input retained unchanged.", stringsAsFactors = FALSE))
    }
  }
  coverage <- data.frame(scope = character(), field = character(), participants = integer(), known = integer(),
    unknown = integer(), conflicts = integer(), known_fraction = numeric(), distinct_values = integer(), distinct_schemes = integer(), status = character(), stringsAsFactors = FALSE)
  player_scope <- data.frame(scope = character(), player_id = character(), competitive_region = character(), region_status = character(),
    region_scheme = character(), platform = character(), platform_status = character(), observations = integer(), stringsAsFactors = FALSE)
  scopes <- if (nrow(matches)) c("combined", sort(unique(matches$game_edition))) else character()
  for (scope in scopes) {
    subset <- if (scope == "combined") participants else participants[participants$game_edition == scope, , drop = FALSE]
    for (field in c("competitive_region", "platform")) {
      prefix <- if (field == "competitive_region") "region" else "platform"
      known <- !empty(subset[[field]])
      values <- unique(subset[[field]][known])
      schemes <- if (field == "competitive_region") unique(subset$region_scheme[known]) else character()
      coverage <- rbind(coverage, data.frame(scope = scope, field = field, participants = nrow(subset), known = sum(known),
        unknown = sum(!known), conflicts = sum(subset[[paste0(prefix, "_status")]] == "conflict"),
        known_fraction = if (nrow(subset)) mean(known) else NA_real_, distinct_values = length(values), distinct_schemes = length(schemes),
        status = if (!any(known)) "unavailable" else if (length(schemes) > 1L) "mixed_region_schemes" else if (length(values) < 2L) "single_observed_category" else if (all(known)) "complete_observed_cohort" else "partial", stringsAsFactors = FALSE))
    }
    for (id in unique(subset$player_id)) {
      rows <- subset[subset$player_id == id, , drop = FALSE]
      summarize <- function(field, status_field) {
        if (any(rows[[status_field]] == "conflict")) return(list(value = NA_character_, status = "conflict"))
        known <- !empty(rows[[field]])
        values <- unique(rows[[field]][known])
        if (length(values) > 1L) return(list(value = NA_character_, status = "mixed_across_matches"))
        if (!all(known)) return(list(value = NA_character_, status = if (any(known)) "partial_unknown" else "not_sourced"))
        list(value = values[1], status = "consistent_observed_matches")
      }
      region <- summarize("competitive_region", "region_status")
      schemes <- unique(rows$region_scheme[!empty(rows$competitive_region)])
      if (length(schemes) > 1L) region <- list(value = NA_character_, status = "mixed_region_schemes")
      platform <- summarize("platform", "platform_status")
      player_scope <- rbind(player_scope, data.frame(scope = scope, player_id = id,
        competitive_region = region$value, region_status = region$status,
        region_scheme = if (length(schemes)) paste(schemes, collapse = "|") else NA_character_,
        platform = platform$value, platform_status = platform$status, observations = nrow(rows), stringsAsFactors = FALSE))
    }
  }
  rownames(participants) <- rownames(coverage) <- rownames(player_scope) <- NULL
  list(participants = participants, coverage = coverage, issues = issues, player_scope = player_scope)
}

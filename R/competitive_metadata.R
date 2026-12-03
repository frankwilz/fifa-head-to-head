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
  prefixes <- c(competitive_region = "region", event_eligibility_region = "eligibility_region", platform = "platform")
  region_fields <- c("competitive_region", "event_eligibility_region")
  if (!"scheme" %in% names(observations)) observations$scheme <- rep(NA_character_, nrow(observations))
  if (!"validity_basis" %in% names(observations)) observations$validity_basis <- rep("date_window", nrow(observations))
  if (!"match_id" %in% names(observations)) observations$match_id <- rep("*", nrow(observations))
  if (!"evidence_method" %in% names(observations)) observations$evidence_method <- rep("direct_source", nrow(observations))
  observations$evidence_method[empty(observations$evidence_method)] <- "direct_source"
  observations$match_id[empty(observations$match_id)] <- "*"
  if (nrow(observations)) {
    if (any(empty(observations$metadata_id)) || anyDuplicated(observations$metadata_id)) stop("Metadata IDs must be unique and nonmissing.")
    if (any(!observations$field %in% names(prefixes)) || any(!observations$status %in% c("verified", "unknown"))) stop("Unsupported metadata field or status.")
    if (any(!observations$evidence_method %in% c("direct_source", "season_rule_inference", "indexed_secondary_source"))) stop("Unknown metadata evidence method.")
    if (any(!observations$validity_basis %in% c("date_window", "entire_event"))) stop("Unknown metadata validity basis.")
    if (any(!observations$player_id %in% c("*", players$player_id))) stop("Metadata references an unknown player.")
    if (any(empty(observations$tournament_id) | empty(observations$game_edition) | empty(observations$notes))) stop("Metadata needs an event, edition and evidence notes.")
    from <- date_value(observations$valid_from, "valid_from")
    to <- date_value(observations$valid_to, "valid_to")
    retrieval <- date_value(observations$retrieved_at, "retrieved_at")
    if (any(from > to)) stop("Metadata validity interval is reversed.")
    verified <- observations$status == "verified"
    if (any(verified & observations$field %in% region_fields & empty(observations$scheme))) stop("Verified regions require an explicit coding scheme.")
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
  # Broad event eligibility is separate from a player's qualifying/registered
  # competition region. Neither field inherits a static country or region.
  for (field in region_fields) {
    prefix <- prefixes[[field]]
    participants[[field]] <- rep(NA_character_, nrow(participants))
    participants[[paste0(prefix, "_status")]] <- rep("not_sourced", nrow(participants))
    for (suffix in c("source_url", "retrieved_at", "scheme", "evidence_method"))
      participants[[paste0(prefix, "_", suffix)]] <- rep(NA_character_, nrow(participants))
  }
  participants$platform <- canonical_platform(rep(as.character(matches$platform), each = 2L))
  participants$platform_status <- ifelse(empty(participants$platform), "not_sourced", "recorded_match")
  source_column <- if ("platform_source_url" %in% names(matches)) matches$platform_source_url else matches$source_url
  participants$platform_source_url <- ifelse(empty(participants$platform), NA_character_, rep(as.character(source_column), each = 2L))
  # Legacy CSVs do not record a retrieval date per platform observation.
  participants$platform_retrieved_at <- rep(NA_character_, nrow(participants))
  participants$platform_evidence_method <- ifelse(empty(participants$platform), NA_character_, "direct_source")
  issues <- data.frame(match_id = character(), player_id = character(), field = character(), status = character(), metadata_ids = character(), reason = character(), stringsAsFactors = FALSE)
  for (i in seq_len(nrow(participants))) {
    row <- participants[i, , drop = FALSE]
    when <- effective_dates[(i + 1L) %/% 2L]
    event <- observations$tournament_id == row$tournament_id & observations$game_edition == row$game_edition & observations$player_id %in% c("*", row$player_id) & observations$match_id %in% c("*", row$match_id)
    for (field in names(prefixes)) {
      prefix <- prefixes[[field]]
      relevant <- which(event & observations$field == field)
      applicable <- relevant[from[relevant] <= when & to[relevant] >= when & retrieval[relevant] <= reviewed_at]
      # An event-end bound is not the observed day. Without an earlier bound,
      # only evidence explicitly covering the entire event is safe to apply.
      uncertain <- applicable[imprecise[(i + 1L) %/% 2L] &
                               observations$validity_basis[applicable] != "entire_event" &
                               observations$status[applicable] == "verified"]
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
      if (field %in% region_fields && length(schemes) != 1L) conflict <- TRUE
      urls <- unique(c(observations$source_url[verified], observations$context_source_url[verified]))
      urls <- urls[!empty(urls)]
      participants[[paste0(prefix, "_source_url")]][i] <- paste(urls, collapse = "|")
      participants[[paste0(prefix, "_retrieved_at")]][i] <- paste(sort(unique(observations$retrieved_at[verified])), collapse = "|")
      participants[[paste0(prefix, "_evidence_method")]][i] <- paste(sort(unique(observations$evidence_method[verified])), collapse = "|")
      participants[[field]][i] <- if (conflict) NA_character_ else values[1]
      participants[[paste0(prefix, "_status")]][i] <- if (conflict) "conflict" else "verified"
      if (field %in% region_fields) participants[[paste0(prefix, "_scheme")]][i] <- paste(schemes, collapse = "|")
      if (conflict) issues <- rbind(issues, data.frame(match_id = row$match_id, player_id = row$player_id,
        field = field, status = "conflict", metadata_ids = paste(observations$metadata_id[verified], collapse = "|"),
        reason = "Applicable sources disagree; value withheld, original match input retained unchanged.", stringsAsFactors = FALSE))
    }
  }
  coverage <- data.frame(scope = character(), field = character(), participants = integer(), known = integer(),
    unknown = integer(), conflicts = integer(), known_fraction = numeric(), distinct_values = integer(), distinct_schemes = integer(), status = character(), stringsAsFactors = FALSE)
  player_scope <- data.frame(scope = character(), player_id = character(), competitive_region = character(), region_status = character(),
    region_scheme = character(), region_evidence_method = character(), event_eligibility_region = character(),
    eligibility_region_status = character(), eligibility_region_scheme = character(), eligibility_region_evidence_method = character(),
    platform = character(), platform_status = character(), observations = integer(), stringsAsFactors = FALSE)
  scopes <- if (nrow(matches)) c("combined", sort(unique(matches$game_edition))) else character()
  for (scope in scopes) {
    subset <- if (scope == "combined") participants else participants[participants$game_edition == scope, , drop = FALSE]
    for (field in names(prefixes)) {
      prefix <- prefixes[[field]]
      known <- !empty(subset[[field]])
      values <- unique(subset[[field]][known])
      schemes <- if (field %in% region_fields) unique(subset[[paste0(prefix, "_scheme")]][known]) else character()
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
      eligibility <- summarize("event_eligibility_region", "eligibility_region_status")
      eligibility_schemes <- unique(rows$eligibility_region_scheme[!empty(rows$event_eligibility_region)])
      if (length(eligibility_schemes) > 1L) eligibility <- list(value = NA_character_, status = "mixed_region_schemes")
      methods <- function(column, field) {
        values <- rows[[column]][!empty(rows[[field]])]
        if (length(values)) paste(sort(unique(values)), collapse = "|") else NA_character_
      }
      platform <- summarize("platform", "platform_status")
      player_scope <- rbind(player_scope, data.frame(scope = scope, player_id = id,
        competitive_region = region$value, region_status = region$status,
        region_scheme = if (length(schemes)) paste(schemes, collapse = "|") else NA_character_,
        region_evidence_method = methods("region_evidence_method", "competitive_region"),
        event_eligibility_region = eligibility$value, eligibility_region_status = eligibility$status,
        eligibility_region_scheme = if (length(eligibility_schemes)) paste(eligibility_schemes, collapse = "|") else NA_character_,
        eligibility_region_evidence_method = methods("eligibility_region_evidence_method", "event_eligibility_region"),
        platform = platform$value, platform_status = platform$status, observations = nrow(rows), stringsAsFactors = FALSE))
    }
  }
  # Preserve input orientation; consumers can join outcomes later by match_id.
  # These flags certify only compatible metadata, not a win-rate calculation.
  match_pairs <- matches[c("match_id", "tournament_id", "game_edition", "player1_id", "player2_id")]
  match_pairs$match_date <- as.character(matches$date)
  match_pairs$date_basis <- ifelse(imprecise, "event_end_bound", "exact_day")
  pair_fields <- c("competitive_region", "region_status", "region_scheme", "region_evidence_method",
    "region_source_url", "region_retrieved_at", "event_eligibility_region", "eligibility_region_status",
    "eligibility_region_scheme", "eligibility_region_evidence_method", "eligibility_region_source_url",
    "eligibility_region_retrieved_at", "platform", "platform_status", "platform_source_url", "platform_retrieved_at",
    "platform_evidence_method")
  for (side in 1:2) {
    at <- 2L * seq_len(nrow(matches)) - (2L - side)
    for (field in pair_fields) match_pairs[[paste0(field, side)]] <- participants[[field]][at]
  }
  conflict <- match_pairs$region_status1 == "conflict" | match_pairs$region_status2 == "conflict"
  unknown <- empty(match_pairs$competitive_region1) | empty(match_pairs$competitive_region2) |
    empty(match_pairs$region_scheme1) | empty(match_pairs$region_scheme2)
  incompatible <- match_pairs$region_scheme1 != match_pairs$region_scheme2
  match_pairs$comparison_status <- ifelse(conflict, "conflicting_region_evidence",
    ifelse(unknown, "unknown_region", ifelse(incompatible, "incompatible_region_schemes", "comparable_regions")))
  comparable <- match_pairs$comparison_status == "comparable_regions"
  match_pairs$within_region <- match_pairs$cross_region <- rep(NA, nrow(matches))
  match_pairs$within_region[comparable] <- match_pairs$competitive_region1[comparable] == match_pairs$competitive_region2[comparable]
  match_pairs$cross_region[comparable] <- !match_pairs$within_region[comparable]

  pair_coverage <- data.frame(scope = character(), region_scheme = character(), comparison_status = character(),
    fixtures = integer(), within_region = integer(), cross_region = integer(),
    both_direct_source = integer(), any_season_rule_inference = integer(), any_indexed_secondary_source = integer(),
    stringsAsFactors = FALSE)
  for (scope in scopes) {
    subset <- if (scope == "combined") match_pairs else match_pairs[match_pairs$game_edition == scope, , drop = FALSE]
    append_bucket <- function(rows, status, scheme = NA_character_) {
      paired <- status == "comparable_regions"
      data.frame(scope = scope, region_scheme = scheme, comparison_status = status,
        fixtures = nrow(rows), within_region = if (paired) sum(rows$within_region) else NA_integer_,
        cross_region = if (paired) sum(rows$cross_region) else NA_integer_,
        both_direct_source = sum(rows$region_evidence_method1 == "direct_source" &
                                 rows$region_evidence_method2 == "direct_source", na.rm = TRUE),
        any_season_rule_inference = sum(grepl("season_rule_inference", rows$region_evidence_method1, fixed = TRUE) |
                                        grepl("season_rule_inference", rows$region_evidence_method2, fixed = TRUE)),
        any_indexed_secondary_source = sum(grepl("indexed_secondary_source", rows$region_evidence_method1, fixed = TRUE) |
                                           grepl("indexed_secondary_source", rows$region_evidence_method2, fixed = TRUE)),
        stringsAsFactors = FALSE)
    }
    rows <- subset[subset$comparison_status == "comparable_regions", , drop = FALSE]
    schemes <- sort(unique(rows$region_scheme1))
    if (!length(schemes)) pair_coverage <- rbind(pair_coverage, append_bucket(rows, "comparable_regions"))
    for (scheme in schemes) pair_coverage <- rbind(pair_coverage,
      append_bucket(rows[rows$region_scheme1 == scheme, , drop = FALSE], "comparable_regions", scheme))
    # Unavailable buckets are explicit even when their count is zero. Their
    # within/cross counts are undefined, never silently converted to zero.
    for (status in c("unknown_region", "conflicting_region_evidence", "incompatible_region_schemes"))
      pair_coverage <- rbind(pair_coverage, append_bucket(subset[subset$comparison_status == status, , drop = FALSE], status))
  }
  rownames(participants) <- rownames(coverage) <- rownames(player_scope) <- rownames(match_pairs) <- rownames(pair_coverage) <- NULL
  list(participants = participants, coverage = coverage, issues = issues, player_scope = player_scope,
       match_pairs = match_pairs, pair_coverage = pair_coverage)
}

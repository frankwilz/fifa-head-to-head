source("R/cohort_audit.R")
fail <- function(x) stopifnot(inherits(try(x, silent = TRUE), "try-error"))
players <- data.frame(player_id = c("A", "B", "C"), handle = c("Alpha", "Beta", "Gamma"),
  source_url = "https://example.invalid/players")
matches <- data.frame(match_id = c("m1", "m2", "m3"), tournament_id = "event", game_edition = "FC24",
  player1_id = c("A", "B", "A"), player2_id = c("B", "A", "C"),
  date_precision = c("day", "day", "event_end"), source_url = "https://example.invalid/results")
inventory <- data.frame(tournament_id = "event", game_edition = "FC24",
  cohort_status = "complete_selected_event", expected_matches = "3", observed_scope = "Selected finals event",
  omitted_scope = "Qualifiers and other events", source_url = "https://example.invalid/results", reviewed_at = "2026-12-01")
decisions <- data.frame(decision_id = "review1", decision_type = "repeated_pair", record_ids = "m1|m2",
  player_id = NA_character_, source_url = "https://example.invalid/results", decision = "retain_distinct_series",
  reason = "Distinct bracket stages are documented in the source", reviewed_at = "2026-12-01")
a <- analysis_cohort_audit(matches, players, inventory, decisions)
stopifnot(a$events$observed_matches == 3L, a$events$observed_players == 3L,
  a$events$exact_dates == 2L, a$events$event_end_bounds == 1L,
  nrow(a$duplicate_candidates) == 1L, a$duplicate_candidates$records == 2L,
  a$duplicate_candidates$review_status == "retain_distinct_series")
# Repeated opponents must remain visible; no unsupported automatic deduplication.
unreviewed <- analysis_cohort_audit(matches, players)
stopifnot(unreviewed$duplicate_candidates$review_status == "needs_review",
          unreviewed$events$cohort_status == "not_reviewed")
bad <- inventory; bad$expected_matches <- "3.9"; fail(analysis_cohort_audit(matches, players, bad))
bad <- inventory; bad$expected_matches <- "2"; fail(analysis_cohort_audit(matches, players, bad))
bad <- inventory; bad$source_url <- "http://example.invalid"; fail(analysis_cohort_audit(matches, players, bad))
bad <- inventory; bad$reviewed_at <- "2026-02-30"; fail(analysis_cohort_audit(matches, players, bad))
bad <- decisions; bad$record_ids <- "m1|unknown"; fail(analysis_cohort_audit(matches, players, decisions = bad))
bad <- matches; bad$player2_id[1] <- "unknown"; fail(analysis_cohort_audit(bad, players))

# The checked-in source/decision registers must resolve every repeated pair,
# and newly curated series retain their recorded aggregate goals and dates.
raw <- read.csv("data/raw/public_matches.csv")
p <- read.csv("data/raw/public_players.csv")
public <- analysis_cohort_audit(raw, p, read.csv("data/raw/cohort_inventory.csv"),
                              read.csv("data/raw/cohort_decisions.csv"))
stopifnot(all(public$duplicate_candidates$review_status == "retain_distinct_series"),
          sum(public$events$observed_matches) == nrow(raw),
          sum(public$events$cohort_status == "complete_selected_event") == 1L)
added <- raw[match(c("fifa22_worlds_r16_paulo_peixoto", "fifa22_worlds_qf_emre_paulo"), raw$match_id), ]
stopifnot(identical(added$score1, c(7L, 5L)), identical(added$score2, c(2L, 3L)),
          all(added$date == "2022-07-16"), all(added$decision == "aggregate"))
cat("Cohort audit tests passed: rematches, inventory validation, scope, decisions and added source series.\n")

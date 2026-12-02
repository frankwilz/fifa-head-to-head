source("R/competitive_metadata.R")
fail <- function(x) stopifnot(inherits(try(x, silent = TRUE), "try-error"))
players <- data.frame(player_id = c("A", "B", "C"), country = c("AR", "GB", "US"), region = "unverified_flag_mapping")
matches <- data.frame(match_id = c("m1", "m2"), tournament_id = "event", game_edition = "FC24",
  player1_id = c("A", "A"), player2_id = c("B", "C"), date = "2024-07-13",
  event_end_date = "2024-07-13", platform = NA_character_, source_url = "https://example.invalid/results")
observation <- function(id = "o1", player = "A", field = "competitive_region", value = "Europe",
                        scheme = "qualifying_region") {
  data.frame(metadata_id = id, player_id = player, tournament_id = "event", game_edition = "FC24",
    field = field, value = value, valid_from = "2024-07-01", valid_to = "2024-07-31",
    source_url = "https://example.invalid/rules", context_source_url = NA_character_,
    retrieved_at = "2026-12-01", status = "verified", notes = "Explicit event-time evidence",
    scheme = scheme, match_id = "*", validity_basis = "date_window")
}
none <- analysis_competitive_metadata(matches, players)
stopifnot(nrow(none$participants) == 4L, all(is.na(none$participants$competitive_region)),
          all(none$participants$region_status == "not_sourced"))
x <- analysis_competitive_metadata(matches, players, observation())
stopifnot(all(x$participants$competitive_region[x$participants$player_id == "A"] == "Europe"),
          all(is.na(x$participants$competitive_region[x$participants$player_id != "A"])),
          x$player_scope$region_scheme[x$player_scope$scope == "combined" & x$player_scope$player_id == "A"] == "qualifying_region")
# Event-wide rules join to each participant exactly once, without multiplying fixtures.
all_event <- analysis_competitive_metadata(matches, players, observation(player = "*"))
stopifnot(nrow(all_event$participants) == 4L, all(all_event$participants$competitive_region == "Europe"))
prior <- analysis_competitive_metadata(matches, players, observation(), reviewed_at = as.Date("2026-11-06"))
stopifnot(all(is.na(prior$participants$competitive_region)),
          all(prior$participants$region_status[prior$participants$player_id == "A"] == "not_available_at_review"))
bad <- observation(); bad$valid_from <- "2024-07-14"
outside <- analysis_competitive_metadata(matches, players, bad)
stopifnot(all(outside$participants$region_status[outside$participants$player_id == "A"] == "outside_validity"))

# An event-end eligibility bound cannot masquerade as the actual match day.
undated <- matches[1L, ]; undated$date <- NA_character_
short <- observation(); short$valid_from <- short$valid_to <- "2024-07-13"
uncertain <- analysis_competitive_metadata(undated, players, short)
stopifnot(all(is.na(uncertain$participants$competitive_region)),
          uncertain$participants$region_status[1] == "uncertain_match_date")
short$validity_basis <- "entire_event"
whole_event <- analysis_competitive_metadata(undated, players, short)
stopifnot(whole_event$participants$competitive_region[1] == "Europe",
          whole_event$participants$date_basis[1] == "event_end_bound")

# Conflicting values and equal labels under incompatible schemes are withheld.
other <- observation("o2", value = "North America")
conflict <- analysis_competitive_metadata(matches, players, rbind(observation(), other))
stopifnot(all(is.na(conflict$participants$competitive_region)), nrow(conflict$issues) == 2L)
other <- observation("o2", scheme = "broad_event_eligibility")
incompatible <- analysis_competitive_metadata(matches, players, rbind(observation(), other))
stopifnot(all(is.na(incompatible$participants$competitive_region)), nrow(incompatible$issues) == 2L)
first <- observation(); first$match_id <- "m1"
second <- observation("o2", scheme = "broad_event_eligibility"); second$match_id <- "m2"
mixed <- analysis_competitive_metadata(matches, players, rbind(first, second))
at <- mixed$player_scope$scope == "combined" & mixed$player_scope$player_id == "A"
stopifnot(is.na(mixed$player_scope$competitive_region[at]), mixed$player_scope$region_status[at] == "mixed_region_schemes")
partial <- analysis_competitive_metadata(matches, players, first)
at <- partial$player_scope$scope == "combined" & partial$player_scope$player_id == "A"
stopifnot(is.na(partial$player_scope$competitive_region[at]), partial$player_scope$region_status[at] == "partial_unknown")
platform_matches <- matches; platform_matches$platform <- "PS5"
same <- analysis_competitive_metadata(platform_matches, players, observation(field = "platform", value = "PlayStation 5"))
stopifnot(all(same$participants$platform == "PS5"))
conflict <- analysis_competitive_metadata(platform_matches, players, observation(field = "platform", value = "Xbox One"))
stopifnot(all(is.na(conflict$participants$platform[conflict$participants$player_id == "A"])))
bad <- observation(); bad$scheme <- NA_character_; fail(analysis_competitive_metadata(matches, players, bad))
bad <- observation(); bad$retrieved_at <- "2026-02-30"; fail(analysis_competitive_metadata(matches, players, bad))
bad <- observation(); bad$source_url <- NA_character_; fail(analysis_competitive_metadata(matches, players, bad))
cat("Competitive metadata tests passed: time-aware joins, uncertainty, schemes, conflicts, missingness and provenance.\n")

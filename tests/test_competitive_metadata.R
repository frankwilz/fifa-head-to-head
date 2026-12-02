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
placeholder <- short; placeholder$status <- "unknown"; placeholder$value <- NA_character_
placeholder$validity_basis <- "date_window"
unsourced <- analysis_competitive_metadata(undated, players, placeholder)
stopifnot(all(is.na(unsourced$participants$competitive_region)),
          all(unsourced$participants$region_status == "not_sourced"))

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

# Event-wide European eligibility cannot masquerade as an individual qualifying
# region, even when every participant satisfies that event rule.
broad <- observation("broad", player = "*", field = "event_eligibility_region",
                     value = "Europe", scheme = "broad_event_eligibility_region")
eligibility <- analysis_competitive_metadata(matches, players, broad)
stopifnot(all(eligibility$participants$event_eligibility_region == "Europe"),
          all(eligibility$participants$eligibility_region_status == "verified"),
          all(is.na(eligibility$participants$competitive_region)),
          all(eligibility$match_pairs$comparison_status == "unknown_region"),
          all(is.na(eligibility$match_pairs$within_region)),
          all(is.na(eligibility$match_pairs$cross_region)),
          all(c("competitive_region", "event_eligibility_region", "platform") %in% eligibility$coverage$field))
bad <- broad; bad$scheme <- NA_character_; fail(analysis_competitive_metadata(matches, players, bad))

# Hand-checkable oriented pairs: A-B crosses two categories, while A-C stays
# within one category. Only A uses the explicitly labeled season-rule inference.
a <- observation("A", "A", value = "Europe East", scheme = "fcpro10")
b <- observation("B", "B", value = "Europe West", scheme = "fcpro10")
c <- observation("C", "C", value = "Europe East", scheme = "fcpro10")
a$evidence_method <- "season_rule_inference"
b$evidence_method <- c$evidence_method <- "direct_source"
a$context_source_url <- "https://example.invalid/season-rules"
paired <- analysis_competitive_metadata(matches, players, rbind(a, b, c))
pairs <- paired$match_pairs
stopifnot(nrow(pairs) == nrow(matches), !anyDuplicated(pairs$match_id),
          identical(pairs$match_id, matches$match_id),
          identical(pairs$player1_id, matches$player1_id),
          identical(pairs$player2_id, matches$player2_id),
          identical(pairs$competitive_region1, c("Europe East", "Europe East")),
          identical(pairs$competitive_region2, c("Europe West", "Europe East")),
          all(pairs$comparison_status == "comparable_regions"),
          identical(pairs$within_region, c(FALSE, TRUE)),
          identical(pairs$cross_region, c(TRUE, FALSE)),
          all(pairs$region_evidence_method1 == "season_rule_inference"),
          all(pairs$region_evidence_method2 == "direct_source"),
          all(pairs$region_retrieved_at1 == "2026-12-01"),
          all(grepl("https://example.invalid/season-rules", pairs$region_source_url1, fixed = TRUE)))
coverage <- paired$pair_coverage
at <- coverage$scope == "combined" & coverage$comparison_status == "comparable_regions"
stopifnot(coverage$region_scheme[at] == "fcpro10", coverage$fixtures[at] == 2L,
          coverage$within_region[at] == 1L, coverage$cross_region[at] == 1L,
          coverage$both_direct_source[at] == 0L, coverage$any_season_rule_inference[at] == 2L,
          coverage$fixtures[coverage$scope == "combined" & coverage$comparison_status == "unknown_region"] == 0L)
swapped <- matches[2:1, ]
swapped$player1_id <- matches$player2_id[2:1]
swapped$player2_id <- matches$player1_id[2:1]
oriented <- analysis_competitive_metadata(swapped, players, rbind(a, b, c))$match_pairs
stopifnot(identical(oriented$match_id, c("m2", "m1")),
          identical(oriented$competitive_region1, c("Europe East", "Europe West")),
          identical(oriented$region_evidence_method1, c("direct_source", "direct_source")),
          identical(oriented$cross_region, c(FALSE, TRUE)))
coexists <- analysis_competitive_metadata(matches, players, rbind(
  transform(a, evidence_method = NULL), broad))
stopifnot(all(coexists$participants$competitive_region[coexists$participants$player_id == "A"] == "Europe East"),
          all(coexists$participants$event_eligibility_region == "Europe"), nrow(coexists$issues) == 0L)

# A cross-scheme pair is retained with both labels/schemes but cannot be
# classified as within/cross. Conflicts outrank the resulting unknown value.
b_other <- b; b_other$scheme <- "fgs22"
mismatch <- analysis_competitive_metadata(matches, players, rbind(a, b_other, c))
stopifnot(mismatch$match_pairs$comparison_status[1] == "incompatible_region_schemes",
          mismatch$match_pairs$region_scheme1[1] == "fcpro10",
          mismatch$match_pairs$region_scheme2[1] == "fgs22",
          is.na(mismatch$match_pairs$cross_region[1]), is.na(mismatch$match_pairs$within_region[1]),
          mismatch$match_pairs$comparison_status[2] == "comparable_regions")
unknown_pair <- analysis_competitive_metadata(matches, players, rbind(a, b))$match_pairs
stopifnot(unknown_pair$comparison_status[1] == "comparable_regions",
          unknown_pair$comparison_status[2] == "unknown_region", is.na(unknown_pair$cross_region[2]))
a_conflict <- a; a_conflict$metadata_id <- "A_conflict"; a_conflict$value <- "Africa"
conflicted <- analysis_competitive_metadata(matches, players, rbind(a, a_conflict, b, c))
stopifnot(all(conflicted$match_pairs$comparison_status == "conflicting_region_evidence"),
          all(is.na(conflicted$match_pairs$within_region)), all(is.na(conflicted$match_pairs$cross_region)))

# Combined coverage stratifies compatible fixtures by scheme, even when the
# same players appear in scopes with incompatible historical classifications.
old_matches <- matches[1L, ]; old_matches$match_id <- "old_m1"
old_matches$tournament_id <- "old_event"; old_matches$game_edition <- "FIFA22"
old_matches$date <- old_matches$event_end_date <- "2022-07-17"
old_a <- a; old_b <- b
old_a$metadata_id <- "oldA"; old_b$metadata_id <- "oldB"
old_a$tournament_id <- old_b$tournament_id <- "old_event"
old_a$game_edition <- old_b$game_edition <- "FIFA22"
old_a$valid_from <- old_b$valid_from <- "2022-07-01"
old_a$valid_to <- old_b$valid_to <- "2022-07-31"
old_a$scheme <- old_b$scheme <- "fgs22"
multi <- analysis_competitive_metadata(rbind(old_matches, matches), players, rbind(old_a, old_b, a, b, c))
counts <- multi$pair_coverage[multi$pair_coverage$scope == "combined" &
                              multi$pair_coverage$comparison_status == "comparable_regions", ]
stopifnot(setequal(counts$region_scheme, c("fgs22", "fcpro10")),
          counts$fixtures[counts$region_scheme == "fgs22"] == 1L,
          counts$fixtures[counts$region_scheme == "fcpro10"] == 2L)
for (scope in unique(multi$pair_coverage$scope)) {
  at <- multi$pair_coverage$scope == scope
  expected <- if (scope == "combined") 3L else sum(multi$match_pairs$game_edition == scope)
  stopifnot(sum(multi$pair_coverage$fixtures[at]) == expected)
}
empty <- analysis_competitive_metadata(matches[FALSE, ], players)
stopifnot(nrow(empty$match_pairs) == 0L, nrow(empty$pair_coverage) == 0L,
          all(c("region_scheme1", "region_scheme2", "within_region", "cross_region") %in% names(empty$match_pairs)))
bad <- a; bad$evidence_method <- "nationality_proxy"; fail(analysis_competitive_metadata(matches, players, bad))
# Search-indexed secondary evidence remains distinctly labeled in participant
# and pair outputs; it is never silently promoted to direct-source evidence.
secondary <- observation("secondary_platform", player = "*", field = "platform", value = "PS5")
secondary$evidence_method <- "indexed_secondary_source"
with_secondary <- analysis_competitive_metadata(matches, players, secondary)
stopifnot(all(with_secondary$participants$platform == "PS5"),
          all(with_secondary$participants$platform_evidence_method == "indexed_secondary_source"),
          all(with_secondary$match_pairs$platform_evidence_method1 == "indexed_secondary_source"),
          all(with_secondary$match_pairs$platform_evidence_method2 == "indexed_secondary_source"))
secondary_region <- b; secondary_region$evidence_method <- "indexed_secondary_source"
secondary_pairs <- analysis_competitive_metadata(matches, players, rbind(a, secondary_region, c))
at <- secondary_pairs$pair_coverage$scope == "combined" &
  secondary_pairs$pair_coverage$comparison_status == "comparable_regions"
stopifnot(secondary_pairs$pair_coverage$any_indexed_secondary_source[at] == 1L,
          secondary_pairs$pair_coverage$both_direct_source[at] == 0L)
cat("Competitive metadata tests passed: time-aware joins, separate eligibility, comparable oriented pairs, evidence methods, schemes, conflicts and coverage.\n")

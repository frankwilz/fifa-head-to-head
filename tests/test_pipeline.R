# Two isolated public-data runs verify exports, report counts and determinism.
rscript <- file.path(R.home("bin"),"Rscript")
first <- tempfile("fifah2h-run1-"); second <- tempfile("fifah2h-run2-")
for (path in c(first,second)) {
  status <- system2(rscript,c("scripts/run_pipeline.R",shQuote(paste0("--output-dir=",path))),stdout=FALSE)
  if (status != 0) stop("Isolated pipeline failed")
}
metrics <- read.csv(file.path(first,"results/metrics.csv"))
raw <- read.csv("data/raw/public_matches.csv")
stopifnot(metrics$matches[metrics$scope=="combined"]==nrow(raw),
          nrow(metrics)==length(unique(raw$game_edition))+1L)
triads <- read.csv(file.path(first,"results/triads/summary.csv"))
simulations <- read.csv(file.path(first,"results/triads/simulations.csv"))
robustness <- read.csv(file.path(first,"results/robustness/summary.csv"))
participants <- read.csv(file.path(first,"results/competitive-metadata/participants.csv"),na.strings=c("","NA"))
pairs <- read.csv(file.path(first,"results/competitive-metadata/match-pairs.csv"),na.strings=c("","NA"))
pair_coverage <- read.csv(file.path(first,"results/competitive-metadata/pair-coverage.csv"),na.strings=c("","NA"))
stopifnot(setequal(unique(triads$scope), metrics$scope),
          all(triads$replicates == 1000L),
          nrow(simulations) == nrow(metrics) * 1000L,
          all(table(simulations$scope) == 1000L),
          nrow(robustness) == nrow(metrics) * 3L,
          nrow(participants) == 2L * nrow(raw),
          !anyDuplicated(paste(participants$match_id, participants$player_id)),
          file.exists(file.path(first,"results/figures/triads-observed-vs-null.png")),
          file.exists(file.path(first,"results/figures/robustness-removal.png")))
# Source-backed public handoff: metadata never changes fixtures or invents a
# qualifying region from broad event eligibility/nationality.
stopifnot(nrow(pairs) == nrow(raw), !anyDuplicated(pairs$match_id),
          identical(pairs$player1_id, raw$player1_id[match(pairs$match_id,raw$match_id)]),
          identical(pairs$player2_id, raw$player2_id[match(pairs$match_id,raw$match_id)]),
          all(!is.na(participants$platform)),
          sum(participants$platform_evidence_method == "indexed_secondary_source") == 6L,
          sum(!is.na(participants$competitive_region)) == 33L,
          sum(pairs$comparison_status == "comparable_regions") == 13L,
          sum(pair_coverage$fixtures[pair_coverage$scope == "combined"]) == nrow(raw))
fc24_jafonso <- participants$game_edition == "FC24" & participants$player_id == "player_jafonso"
stopifnot(all(participants$competitive_region[fc24_jafonso] == "Europe West"),
          all(participants$region_evidence_method[fc24_jafonso] == "season_rule_inference"),
          all(pairs$comparison_status[pairs$game_edition == "FIFA22"] == "comparable_regions"))
for (scope in metrics$scope) {
  for (kind in c("win","played")) {
    graph <- igraph::read_graph(file.path(first,"results/graphs",paste0(scope,"-",kind,".graphml")),format="graphml")
    edges <- read.csv(file.path(first,"results/graphs",paste0(scope,"-",kind,"-edges.csv")))
    stopifnot(igraph::ecount(graph)==nrow(edges))
  }
}
placement_dir <- file.path(first,"results/placement-benchmark")
stopifnot(all(file.exists(file.path(placement_dir,c("comparison.csv","correlations.csv","coverage.csv","status.csv")))))
placement_corr <- read.csv(file.path(placement_dir,"correlations.csv"))
events <- unique(raw$tournament_id)
stopifnot(nrow(placement_corr)==2L*length(events), setequal(placement_corr$scope,events))
placed <- read.csv("data/raw/placements.csv")
stopifnot(sum(read.csv(file.path(placement_dir,"coverage.csv"))$placement_rows)==nrow(placed))
bridge_dir <- file.path(first,"results/bridges")
stopifnot(all(file.exists(file.path(bridge_dir,c("betweenness.csv","summary.csv","status.csv","cross-region-coverage.csv","cross-region-pairs.csv","cross-region-records.csv")))),
          file.exists(file.path(first,"results/figures/bridge-players.png")))
bridge_summary <- read.csv(file.path(bridge_dir,"summary.csv"))
betweenness <- read.csv(file.path(bridge_dir,"betweenness.csv"))
stopifnot(identical(bridge_summary$scope,metrics$scope), identical(bridge_summary$nodes,metrics$nodes),
          nrow(betweenness)==sum(metrics$nodes), all(betweenness$betweenness_normalized>=0 & betweenness$betweenness_normalized<=1,na.rm=TRUE))
region_coverage <- read.csv(file.path(bridge_dir,"cross-region-coverage.csv"))
stopifnot(identical(region_coverage$fixtures,metrics$matches),
          identical(with(region_coverage,same_region+cross_region+scheme_mismatch_excluded+region_unknown_excluded),region_coverage$fixtures))
# The combined scope counts the same comparable fixtures as the editions, by scheme.
region_records <- read.csv(file.path(bridge_dir,"cross-region-pairs.csv"))
editions_only <- region_coverage[region_coverage$scope!="combined",]
stopifnot(region_coverage$cross_region[region_coverage$scope=="combined"]==sum(editions_only$cross_region),
          sum(region_records$fixtures[region_records$scope=="combined"])==region_coverage$cross_region[region_coverage$scope=="combined"])
# RQ2: every analysed scope and player, communities numbered by size, and
# region comparisons that use exactly the metadata's comparable fixtures.
community_dir <- file.path(first,"results/communities")
stopifnot(all(file.exists(file.path(community_dir,c("membership.csv","summary.csv","profiles.csv","assortativity.csv","attribute-comparison.csv","settings.csv")))),
          file.exists(file.path(first,"results/figures/communities.png")))
membership <- read.csv(file.path(community_dir,"membership.csv"),na.strings=c("","NA"))
community_summary <- read.csv(file.path(community_dir,"summary.csv"),na.strings=c("","NA"))
assortativity <- read.csv(file.path(community_dir,"assortativity.csv"),na.strings=c("","NA"))
stopifnot(identical(community_summary$scope,metrics$scope), identical(community_summary$nodes,metrics$nodes),
          identical(community_summary$fixtures,metrics$matches), nrow(membership)==sum(metrics$nodes),
          !anyDuplicated(paste(membership$scope,membership$player_id)),
          all(vapply(split(membership,membership$scope),function(d) all(diff(d$community_size[order(d$community)])<=0),logical(1))),
          all(community_summary$p_upper>0 & community_summary$p_upper<=1,na.rm=TRUE),
          !any(assortativity$attribute=="platform"))
region_rows <- assortativity[assortativity$scope=="combined" & assortativity$attribute=="competitive_region",]
comparable <- pair_coverage[pair_coverage$scope=="combined" & pair_coverage$comparison_status=="comparable_regions" & !is.na(pair_coverage$region_scheme),]
stopifnot(identical(region_rows$comparable_fixtures[match(comparable$region_scheme,region_rows$scheme)],comparable$fixtures))
files <- list.files(first,recursive=TRUE)
stopifnot(identical(files,list.files(second,recursive=TRUE)))
one <- unname(tools::md5sum(file.path(first,files)))
two <- unname(tools::md5sum(file.path(second,files)))
stopifnot(identical(one,two))
report <- readLines(file.path(first,"reports/analysis-notes.md"))
stopifnot(any(grepl(paste0(nrow(raw)," source-backed"),report)))
# A custom-input run must not inherit the public event inventory/region records,
# even when its one fixture happens to share a tournament ID with that cohort.
custom <- tempfile("fifah2h-custom-"); dir.create(custom)
output <- tempfile("fifah2h-custom-output-")
one_match <- raw[1L, , drop = FALSE]
players <- read.csv("data/raw/public_players.csv")
ids <- c(one_match$player1_id, one_match$player2_id)
write.csv(one_match, file.path(custom,"matches.csv"), row.names=FALSE, na="")
write.csv(players[players$player_id %in% ids, , drop=FALSE],
          file.path(custom,"players.csv"), row.names=FALSE, na="")
invisible(file.copy("data/examples/earnings.csv",file.path(custom,"earnings.csv")))
status <- system2(rscript,c("scripts/run_pipeline.R",shQuote(paste0("--input-dir=",custom)),
                          shQuote(paste0("--output-dir=",output))),stdout=FALSE)
if(status != 0) stop("Custom-input final analysis failed")
custom_metrics <- read.csv(file.path(output,"results/metrics.csv"))
custom_participants <- read.csv(file.path(output,"results/competitive-metadata/participants.csv"))
custom_triads <- read.csv(file.path(output,"results/triads/summary.csv"))
stopifnot(custom_metrics$matches[custom_metrics$scope=="combined"]==1L,
          nrow(custom_participants)==2L,
          all(is.na(custom_participants$competitive_region)),
          all(custom_triads$status=="fewer_than_three_players"))
# A public historical cutoff excludes later events without applying full-cohort
# audit references or certifying an event that is only partially observed then.
historical <- tempfile("fifah2h-historical-")
status <- system2(rscript,c("scripts/run_pipeline.R","--cutoff=2018-08-04",
                          shQuote(paste0("--output-dir=",historical))),stdout=FALSE)
if(status != 0) stop("Historical-cutoff final analysis failed")
historical_events <- read.csv(file.path(historical,"results/cohort-audit/events.csv"))
historical_notes <- readLines(file.path(historical,"reports/analysis-notes.md"))
stopifnot(nrow(historical_events)==1L,
          historical_events$cohort_status=="not_reviewed",
          any(grepl("Historical fixture/earnings cutoff is 2018-08-04",historical_notes,fixed=TRUE)))
unlink(c(first,second,custom,output,historical),recursive=TRUE)
# A placement error must stop the run after the quality report is written.
bad_in <- tempfile("fifah2h-badplace-"); bad_out <- tempfile("fifah2h-badout-"); dir.create(bad_in)
invisible(file.copy(file.path("data/clean",c("matches.csv","players.csv","earnings.csv")),bad_in))
bad <- placed; bad$player_id[1] <- "player_not_in_cohort"
utils::write.csv(bad,file.path(bad_in,"placements.csv"),row.names=FALSE,na="")
status <- suppressWarnings(system2(rscript,c("scripts/run_pipeline.R",shQuote(paste0("--input-dir=",bad_in)),shQuote(paste0("--output-dir=",bad_out))),stdout=FALSE,stderr=FALSE))
issues <- read.csv(file.path(bad_out,"results/quality-issues.csv"))
stopifnot(status!=0, any(issues$table=="placements" & issues$severity=="error" & issues$reason=="unknown player_id"),
          !file.exists(file.path(bad_out,"results/placement-benchmark")))
unlink(c(bad_in,bad_out),recursive=TRUE)
cat("Pipeline integration and reproducibility checks passed.\n")

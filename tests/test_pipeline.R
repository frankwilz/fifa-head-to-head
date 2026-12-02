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
participants <- read.csv(file.path(first,"results/competitive-metadata/participants.csv"))
stopifnot(setequal(unique(triads$scope), metrics$scope),
          all(triads$replicates == 1000L),
          nrow(simulations) == nrow(metrics) * 1000L,
          all(table(simulations$scope) == 1000L),
          nrow(robustness) == nrow(metrics) * 3L,
          nrow(participants) == 2L * nrow(raw),
          !anyDuplicated(paste(participants$match_id, participants$player_id)),
          file.exists(file.path(first,"results/figures/triads-observed-vs-null.png")),
          file.exists(file.path(first,"results/figures/robustness-removal.png")))
for (scope in metrics$scope) {
  for (kind in c("win","played")) {
    graph <- igraph::read_graph(file.path(first,"results/graphs",paste0(scope,"-",kind,".graphml")),format="graphml")
    edges <- read.csv(file.path(first,"results/graphs",paste0(scope,"-",kind,"-edges.csv")))
    stopifnot(igraph::ecount(graph)==nrow(edges))
  }
}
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
file.copy("data/examples/earnings.csv",file.path(custom,"earnings.csv"))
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
cat("Pipeline integration and reproducibility checks passed.\n")

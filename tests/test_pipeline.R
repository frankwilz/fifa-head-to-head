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
stopifnot(identical(region_coverage$fixtures,metrics$matches))
files <- list.files(first,recursive=TRUE)
stopifnot(identical(files,list.files(second,recursive=TRUE)))
one <- unname(tools::md5sum(file.path(first,files)))
two <- unname(tools::md5sum(file.path(second,files)))
stopifnot(identical(one,two))
report <- readLines(file.path(first,"reports/analysis-notes.md"))
stopifnot(any(grepl(paste0(nrow(raw)," source-backed"),report)))
unlink(c(first,second),recursive=TRUE)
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

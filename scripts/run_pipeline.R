# Run from the repository root. Public default inputs and all computation are offline.
args <- commandArgs(trailingOnly=TRUE)
value <- function(key, fallback) {
  hit <- args[startsWith(args,paste0(key,"="))]
  if (length(hit)>1L) stop("Duplicate argument: ",key)
  if (length(hit)) substring(hit,nchar(key)+2L) else fallback
}
known <- c("--input-dir=","--output-dir=","--cutoff=")
if (length(args) && any(!vapply(args,function(a) any(startsWith(a,known)),logical(1))))
  stop("Usage: Rscript scripts/run_pipeline.R [--input-dir=DIR] [--output-dir=DIR] [--cutoff=YYYY-MM-DD]")
source("config/project.R"); source("R/data.R"); source("R/analysis.R"); source("R/report.R"); source("R/metadata.R"); source("R/status.R")
source("R/cohort_audit.R"); source("R/competitive_metadata.R")
source("R/triads.R"); source("R/robustness.R"); source("R/final_analysis.R"); source("R/final_report.R")
source("R/placements.R"); source("R/bridges.R"); source("R/communities.R")
cutoff_text <- value("--cutoff",as.character(project_config$cutoff))
cutoff <- as.Date(cutoff_text,format="%Y-%m-%d")
if (is.na(cutoff) || format(cutoff,"%Y-%m-%d") != cutoff_text) stop("Invalid cutoff; use YYYY-MM-DD")
input_dir <- value("--input-dir","")
public <- !nzchar(input_dir)
base_dir <- value("--output-dir",if (public) "." else "data/input/analysis")
out <- file.path(base_dir,"results"); clean <- file.path(base_dir,"data","clean")
report <- file.path(base_dir,"reports","analysis-notes.md")
dir.create(out,recursive=TRUE,showWarnings=FALSE);dir.create(clean,recursive=TRUE,showWarnings=FALSE)
read_optional <- function(path) if(file.exists(path)) read.csv(path,colClasses="character",na.strings=c("","NA")) else NULL
if (public) {
  paths <- file.path("data/raw",c("public_matches.csv","public_players.csv","public_earnings.csv"))
  m <- read_project_csv(paths[1],names(read.csv("data/examples/matches.csv"))[1:14])
  p <- read_project_csv(paths[2],names(read.csv("data/examples/players.csv")))
  e <- read_project_csv(paths[3],names(read.csv("data/examples/earnings.csv")))
  metadata_paths <- file.path("data/raw",c("tournaments.csv","profile_attributes.csv"))
  enriched <- enrich_metadata(m,p,read_optional(metadata_paths[1]),read_optional(metadata_paths[2]),cutoff)
  inputs <- validate_inputs(enriched$matches,enriched$players,e,cutoff,project_config$editions)
  inputs$issues <- rbind(inputs$issues,enriched$issues)
  paths <- c(paths,metadata_paths[file.exists(metadata_paths)])
  known_events <- unique(c(m$tournament_id,read_optional(metadata_paths[1])$tournament_id))
  placement_path <- "data/raw/placements.csv"
} else {
  paths <- file.path(input_dir,c("matches.csv","players.csv","earnings.csv"))
  inputs <- load_inputs(input_dir,cutoff,project_config$editions)
  known_events <- unique(read_project_csv(paths[1],"tournament_id")$tournament_id)
  placement_path <- file.path(input_dir,"placements.csv")
}
# Placement rows are optional. Validate them before the quality report is
# written so a placement error stops the run like any other input error.
placement_input <- NULL
if (file.exists(placement_path)) {
  checked <- validate_placements(read_project_csv(placement_path,names(read.csv("data/examples/placements.csv"))),
    inputs$matches,inputs$players,known_events)
  inputs$issues <- rbind(inputs$issues,checked$issues)
  placement_input <- checked$placements
  paths <- c(paths,placement_path)
}
inputs$has_errors <- any(inputs$issues$severity=="error")
utils::write.csv(inputs$issues,file.path(out,"quality-issues.csv"),row.names=FALSE,na="")
if (inputs$has_errors) stop("Data validation failed. Review ",file.path(out,"quality-issues.csv"),"; previous results may be stale.")
if (!nrow(inputs$matches)) stop("No eligible completed 1v1 matches at the cutoff; previous results may be stale.")
metadata_dir <- if (public) "data/raw" else input_dir
observations_path <- file.path(metadata_dir,"competitive_metadata.csv")
audit_paths <- if (public) file.path("data/raw",c("cohort_inventory.csv","cohort_decisions.csv")) else character()
competitive <- analysis_competitive_metadata(inputs$matches,inputs$players,
  read_optional(observations_path),reviewed_at=project_config$metadata_reviewed_at)
# Registered completeness and decisions describe the entire checked-in cohort.
# A historical cutoff that excludes fixtures cannot inherit those assertions.
registered_cohort <- public && nrow(inputs$matches) == nrow(m)
audit <- analysis_cohort_audit(inputs$matches,inputs$players,
  if(registered_cohort) read_optional(audit_paths[1]) else NULL,
  if(registered_cohort) read_optional(audit_paths[2]) else NULL)
write_analysis_tables(competitive,file.path(out,"competitive-metadata"))
write_analysis_tables(audit,file.path(out,"cohort-audit"))
metadata_sources_path <- if(public) "data/raw/metadata_sources.csv" else file.path(input_dir,"metadata_sources.csv")
optional_paths <- c(observations_path,audit_paths,metadata_sources_path)
paths <- unique(c(paths,optional_paths[file.exists(optional_paths)]))
for (name in c("matches","players","earnings"))
  utils::write.csv(inputs[[name]],file.path(clean,paste0(name,".csv")),row.names=FALSE,na="")
a <- analyze_networks(inputs$matches,inputs$players,inputs$earnings,cutoff)
final <- analyze_final_questions(inputs$matches,inputs$players,a$graphs,project_config)
write_analysis_tables(final$triads,file.path(out,"triads"))
write_analysis_tables(final$robustness,file.path(out,"robustness"))
for (name in c("metrics","rankings","correlations","degree_distribution","random_baseline"))
  utils::write.csv(a[[name]],file.path(out,paste0(gsub("_","-",name),".csv")),row.names=FALSE,na="")
dir.create(file.path(out,"graphs"),showWarnings=FALSE)
for (scope in names(a$graphs)) for (kind in c("win","played")) {
  graph <- a$graphs[[scope]][[kind]]
  stem <- file.path(out,"graphs",paste0(scope,"-",kind))
  igraph::write_graph(graph,paste0(stem,".graphml"),format="graphml")
  utils::write.csv(igraph::as_data_frame(graph,what="edges"),paste0(stem,"-edges.csv"),row.names=FALSE,na="")
}
major <- inputs$matches[which(inputs$matches$tier %in% project_config$major_tiers),,drop=FALSE]
major_dir <- file.path(out,"major-tier-sensitivity");dir.create(major_dir,showWarnings=FALSE)
unlink(file.path(major_dir,c("metrics.csv","rankings.csv","correlations.csv","rank-comparison.csv","rank-correlations.csv")))
if (nrow(major)) {
  s <- analyze_networks(major,inputs$players,inputs$earnings,cutoff)
  for (name in c("metrics","rankings","correlations"))
    utils::write.csv(s[[name]],file.path(major_dir,paste0(name,".csv")),row.names=FALSE,na="")
  comparison <- compare_sensitivity(a,s)
  utils::write.csv(comparison$ranks,file.path(major_dir,"rank-comparison.csv"),row.names=FALSE,na="")
  utils::write.csv(comparison$correlations,file.path(major_dir,"rank-correlations.csv"),row.names=FALSE,na="")
  sensitivity_status <- if (nrow(major)==nrow(inputs$matches)) "All observed fixtures are world/major events; no domestic-event contrast is available." else paste0("World/major subset exported with common-player rank comparisons (",nrow(major)," of ",nrow(inputs$matches)," fixtures retained).")
} else sensitivity_status <- "No reviewed event-scope classification is available for a world/major subset."
utils::write.csv(data.frame(status=sensitivity_status),file.path(major_dir,"status.csv"),row.names=FALSE)
placement_dir <- file.path(out,"placement-benchmark");dir.create(placement_dir,showWarnings=FALSE)
unlink(file.path(placement_dir,c("comparison.csv","correlations.csv","coverage.csv","status.csv")))
placement <- if (is.null(placement_input)) NULL else placement_benchmark(inputs$matches,inputs$players,placement_input,cutoff)
if (!is.null(placement)) for (name in c("comparison","correlations","coverage"))
  utils::write.csv(placement[[name]],file.path(placement_dir,paste0(name,".csv")),row.names=FALSE,na="")
utils::write.csv(data.frame(status=placement_status(placement)),file.path(placement_dir,"status.csv"),row.names=FALSE)
# RQ4: betweenness on every played scope; cross-region win rates only from
# sourced event-time regions in the competitive-metadata participant table
# (#20), otherwise an explicit unavailable status. Never from country flags.
bridges <- bridge_analysis(a,inputs$matches,competitive$participants)
bridge_dir <- file.path(out,"bridges");dir.create(bridge_dir,showWarnings=FALSE)
for (name in c("players","summary","coverage","pairs","records"))
  utils::write.csv(bridges[[name]],file.path(bridge_dir,c(players="betweenness.csv",summary="summary.csv",coverage="cross-region-coverage.csv",pairs="cross-region-pairs.csv",records="cross-region-records.csv")[[name]]),row.names=FALSE,na="")
utils::write.csv(data.frame(part=c("betweenness","cross_region"),status=unname(bridges_status(bridges))),file.path(bridge_dir,"status.csv"),row.names=FALSE)
# RQ2: seeded Louvain communities, a degree-preserving rewiring baseline,
# country/region assortativity and community-attribute agreement. Regions come
# only from the competitive-metadata tables (#20), never from country flags.
communities <- community_analysis(a,inputs$matches,competitive$participants,competitive$player_scope,project_config$seed)
write_analysis_tables(communities,file.path(out,"communities"))
availability <- coverage_summary(inputs,a,project_config$editions,placement,bridges)
availability <- rbind(availability,communities_availability(communities),final_availability(final,competitive,audit))
utils::write.csv(availability,file.path(out,"availability.csv"),row.names=FALSE,na="")
write_figures(a,file.path(out,"figures"))
write_final_figures(final,file.path(out,"figures"))
write_placement_figure(placement,file.path(out,"figures"))
write_bridge_figure(a,bridges,file.path(out,"figures"))
write_cross_region_figure(bridges,file.path(out,"figures"))
write_community_figure(a,communities,file.path(out,"figures"))
write_analysis_notes(a,inputs,cutoff,project_config$editions,report,
  if (public) "checked-in public cohort" else "user-supplied canonical CSVs",sensitivity_status,availability,placement,bridges,communities)
append_final_notes(final,competitive,audit,project_config,report,cutoff=cutoff)
paths <- c(paths,"config/project.R")
manifest <- data.frame(key=c("cutoff","input_mode","metadata_reviewed_at","triad_replicates","robustness_replicates","seed","R","igraph","jsonlite",paste0("md5:",basename(paths))),
  value=c(as.character(cutoff),if(public)"public" else "custom",as.character(project_config$metadata_reviewed_at),
    as.character(project_config$triad_replicates),as.character(project_config$robustness_replicates),as.character(project_config$seed),R.version.string,
    as.character(packageVersion("igraph")),as.character(packageVersion("jsonlite")),unname(tools::md5sum(paths))))
utils::write.csv(manifest,file.path(out,"run-manifest.csv"),row.names=FALSE)
writeLines(sub("[[:space:]]+$","",capture.output(sessionInfo())),file.path(out,"session-info.txt"))
cat("Validated ",nrow(inputs$matches)," matches; generated ",nrow(a$metrics)," network scopes.\nAnalysis notes: ",report,"\n",sep="")

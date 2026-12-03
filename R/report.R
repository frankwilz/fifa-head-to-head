leading_rankings <- function(r, n=10L) {
  r <- r[order(r$pagerank_rank,r$handle),,drop=FALSE]
  if (nrow(r)<=n) return(r)
  r[r$pagerank_rank<=r$pagerank_rank[n],,drop=FALSE]
}

markdown_table <- function(x, digits=4) {
  if (!nrow(x)) return("No observations available.")
  y <- as.data.frame(lapply(x, function(v) {
    if (is.numeric(v)) v <- ifelse(is.finite(v), format(round(v, digits), trim=TRUE, scientific=FALSE), "unavailable")
    v <- as.character(v); v[is.na(v)] <- "unknown"; gsub("|", "\\|", v, fixed=TRUE)
  }), stringsAsFactors=FALSE)
  paste(c(paste0("| ", paste(names(y), collapse=" | "), " |"),
          paste0("| ", paste(rep("---", ncol(y)), collapse=" | "), " |"),
          apply(y, 1, function(v) paste0("| ", paste(v, collapse=" | "), " |"))), collapse="\n")
}

placement_notes <- function(placement) {
  heading <- c("## RQ1: tournament placements", "")
  if (is.null(placement)) return(c(heading, placement_status(NULL), ""))
  table <- merge(placement$correlations, placement$coverage[,c("tournament_id","event_nodes","event_matches","placement_rows")],
                 by.x="scope", by.y="tournament_id", sort=FALSE)
  table <- table[order(table$scope, table$comparison), c("scope","comparison","event_nodes","event_matches","placement_rows","n_complete","spearman_rho","status")]
  c(heading,
    "Each event is compared only with its own network: PageRank is recomputed from that event's matches, so pooled career or edition PageRank is never set against one event's finish. Placements are sourced ranges; a tied group shares the range midpoint (four quarterfinal losers, 5-8, all take 6.5, the average rank of those places). Spearman correlations use the PageRank tie score against the negative placement midpoint, so **positive rho means higher event PageRank goes with a better finish**. `stated_placement` rows come from a source that states the place; `elimination_round` rows apply a documented bracket convention to the round the source shows. Both bases are reported together and stated-only separately.", "",
    paste0("Status: ", placement_status(placement)), "",
    markdown_table(table), "",
    "Per-player rows, including players with no placement record and placed players absent from the observed event network, are in results/placement-benchmark/comparison.csv; coverage counts are in coverage.csv. Missing placements stay missing.", "",
    paste0("Limitations: events contribute ", min(placement$coverage$event_matches), "-", max(placement$coverage$event_matches), " observed fixtures (median ", stats::median(placement$coverage$event_matches), "), and ", sum(placement$correlations$status != "computed"), " of ", nrow(placement$correlations), " comparisons report a status rather than a statistic. In knockout-only event networks PageRank largely counts rounds won, and elimination-round placements are a function of those same matches, so agreement there is close to tautological; the stated-only comparison and events with group-stage matches are the more informative checks. Several events are observed only from later rounds, so earlier finishers appear as placed but outside the event network. Ranges create ties and reduce information. No significance tests are claimed, and agreement with placements does not validate PageRank as a measure of global player strength."), "",
    "![Event PageRank and tournament placement](../results/figures/pagerank-vs-placement.png)", "")
}

bridge_notes <- function(bridges) {
  heading <- c("## RQ4: bridge players and cross-region win rates", "")
  if (is.null(bridges)) return(c(heading, "Bridge analysis was not run.", ""))
  status <- bridges_status(bridges)
  combined <- bridges$players[bridges$players$scope=="combined",,drop=FALSE]
  top <- head(combined[combined$betweenness>0,c("handle","betweenness_rank","betweenness_normalized","opponents","articulation_point","players_separated")],10)
  s <- bridges$summary
  leader <- if (nrow(top)) top$handle[1] else NA_character_
  cut <- combined[combined$articulation_point,,drop=FALSE]
  c(heading,
    "Betweenness is computed on the undirected played network with **unweighted shortest paths**: every played edge has length 1. Fixture counts measure how strongly two players are connected, so they are not used as distances (that would make frequent opponents look far apart). Normalised betweenness divides by (n - 1)(n - 2)/2, the number of player pairs that exclude the player, with n counting every player in the scope; pairs in different components have no path and contribute zero. RQ5 (#18) uses the same convention. A **bridge player** is an articulation point, whose removal splits their component; `players_separated` counts players who would lose their path to the largest remaining piece. Ties share average ranks after rounding to 12 significant digits and are listed by player_id.", "",
    markdown_table(s[,c("scope","nodes","played_edges","components","giant_component_nodes","players_positive_betweenness","articulation_points","max_betweenness_normalized","status")]), "",
    if (nrow(top)) paste0("Leading bridge players in the combined network (", nrow(cut), " of ", nrow(combined), " players are articulation points):") else "No player lies on a shortest path between two others in the combined network.", "",
    if (nrow(top)) markdown_table(top) else NULL, if (nrow(top)) "" else NULL,
    if (nrow(top)) paste0("**", leader, "** has the highest betweenness in the combined network. Interpretation is limited by sampling: the network is mostly knockout brackets from a few events, so players who reach late rounds of several events (or who appear in two editions' events) connect otherwise separate brackets almost by construction. ", sum(s$scope!="combined" & s$components==1L & s$played_edges==s$nodes-1L), " of ", sum(s$scope!="combined"), " edition networks are trees (one connected component with n - 1 played edges), as single-elimination brackets are; in a tree every player with more than one distinct opponent is an articulation point, so articulation status there mostly records bracket progression. High betweenness here means a player links the observed events; it does not establish that the player bridges real competitive communities.", if (isTRUE(top$articulation_point[1])) paste0(" Removing ", leader, " would cut ", top$players_separated[1], " players off from the rest of the observed network, which reflects which events have been collected rather than a measured bridging skill.") else "") else NULL, if (nrow(top)) "" else NULL,
    paste0("**Cross-region win rates.** ", status[["cross_region"]], " The unit is one fixture (series/tie); win rates use decisive fixtures only, with draws counted separately, and need at least ", bridges$coverage$min_decisive[1], " decisive fixtures per region or pair. A fixture is compared only when both players' regions use the same coding scheme; pairs and per-region records are kept separate by scheme, so equal labels from different schemes are never pooled. Coverage by scope is in results/bridges/cross-region-coverage.csv; pairs and records in cross-region-pairs.csv and cross-region-records.csv."), "",
    "Per-player betweenness for every scope is in results/bridges/betweenness.csv; scope summaries and statuses in summary.csv and status.csv.", "",
    "![Bridge players](../results/figures/bridge-players.png)", "",
    if (any(bridges$records$scope=="combined" & bridges$records$status=="computed")) c("![Cross-region win rates](../results/figures/cross-region-win-rates.png)", "") else NULL)
}

write_analysis_notes <- function(a, inputs, cutoff, editions, report_path, input_label, sensitivity_status, availability, placement = NULL, bridges = NULL) {
  m <- a$metrics; r <- a$rankings; cohort <- r[r$scope=="combined",,drop=FALSE]
  top <- leading_rankings(cohort)[,c("handle","pagerank_rank","pagerank","wins","losses","opponents")]
  coverage <- data.frame(game_edition=editions,
    matches=vapply(editions,function(e) sum(inputs$matches$game_edition==e),integer(1)))
  careers <- cohort[is.finite(cohort$earnings_usd),,drop=FALSE]
  gap <- careers[order(-abs(careers$pagerank_minus_earnings_rank),careers$handle),,drop=FALSE]
  gap <- head(gap[,c("handle","earnings_usd","pagerank_rank_earnings_subset","earnings_rank","pagerank_minus_earnings_rank")],10)
  money <- a$correlations[a$correlations$scope=="combined" & a$correlations$comparison=="pagerank_vs_earnings",,drop=FALSE]
  best <- cohort$handle[which.min(cohort$pagerank_rank)]
  text <- c(
    "# Competitive FIFA analysis notes", "",
    paste0("Historical fixture/earnings cutoff: **",cutoff,"** (America/Vancouver). Generated analysis notes; the frozen November 6 submission manuscript is stored separately."), "",
    "## Results and current status", "",
    paste0("The R workflow validates ",nrow(inputs$matches)," source-backed head-to-head fixtures involving ",nrow(cohort)," players across ",sum(coverage$matches>0)," of ",length(editions)," proposed editions. Input: ",input_label,". Official world, continental and domestic events are represented. All editions having observations does not imply complete historical coverage."), "",
    paste0("Within the observed combined network, **",best,"** has the largest weighted PageRank. This is a sample-dependent ranking, affected by event selection, bracket progression and unequal coverage across editions; it cannot establish the strongest professional globally."), "",
    if(nrow(money) && money$status=="computed") paste0("RQ1's combined comparison with provider-recorded career earnings now computes: **Spearman rho = ",format(round(money$spearman_rho,4),nsmall=4),"**, using **",money$n_complete," matched players**. Provider totals are incomplete observations, not verified complete actual career earnings. The per-edition comparison statuses are reported below.") else "The combined earnings comparison has insufficient matched nonconstant observations; see its explicit status below.", "",
    "## Availability and data quality", "",
    markdown_table(availability), "",
    markdown_table(coverage), "",
    paste0("The input includes ",sum(inputs$earnings$scope=="career")," career and ",sum(inputs$earnings$scope=="edition")," edition earnings snapshots. Of the combined network's ",nrow(cohort)," players, ",nrow(careers)," have matched career measurements. Unlisted player/game observations remain missing, never zero. ",sum(is.na(inputs$matches$date))," fixtures retain unknown exact match days and use sourced event-end bounds only for cutoff eligibility."), "",
    paste0("Validation recorded ",sum(inputs$issues$severity=="error")," errors, ",sum(inputs$issues$severity=="excluded")," exclusion notices and ",sum(inputs$issues$severity=="warning")," uncertainty warnings. Counts refer to notices rather than necessarily distinct rows. Clean CSVs preserve IDs and sources; results/quality-issues.csv records the notices."), "",
    "The earnings estimand is now explicitly the amount the provider reports at retrieval. Earlier exclusions treated incomplete profiles as unusable for any comparison. That was unnecessarily restrictive for a comparison with provider-recorded totals. The revised analysis does not claim that missing tournaments have been repaired, add known prizes onto potentially overlapping totals, or backdate November 6 observations into the November 4 snapshot. See docs/earnings-provenance.md for retrieval evidence, aliases and identity exclusions.", "",
    "## Network construction and descriptive metrics", "",
    "One completed source-listed 1v1 bracket fixture or series contributes one played-edge unit; historical multi-leg ties count once as aggregate series. A decisive fixture creates a loser-to-winner edge. Repeated opponents accumulate edge weight. Completed draws enter the played network only. Penalty winners are explicit; shootout scores are not goal totals. Only participating players enter a scope. Combined and edition networks are exported as GraphML and edge CSVs.", "",
    markdown_table(m[,c("scope","nodes","matches","win_edges","played_edges","density_played","mean_degree_played","components_played","giant_component_fraction")]), "",
    "In-degree counts distinct opponents beaten, incoming strength counts won fixtures, played degree counts distinct opponents, and played strength counts fixtures. Low degree can reflect knockout format and omitted stages; it does not alone demonstrate regional isolation.", "",
    "## RQ1: rankings and recorded earnings", "",
    "Weighted PageRank uses damping 0.85. Average ranks handle ties after scores are rounded to 12 significant digits for ranking/correlation only; raw PageRank is retained. Negative rank gaps indicate a better PageRank position than the comparison rank. Earnings rank gaps use the identical matched player subset. Combined graphs use career totals; edition graphs use only the corresponding game's reported totals. Each snapshot must be dated no later than the cutoff.", "",
    markdown_table(top), "",
    markdown_table(a$correlations), "",
    "Largest absolute differences between PageRank and provider-recorded career-earnings ranks (within the matched subset):", "",
    markdown_table(gap), "",
    "Career totals may include games or competition formats absent from this 1v1 network. Provider pages omit known tournaments, and players with recorded earnings are not a random subset. Edition totals are separate measurements and absent game rows are not inferred as zero. Correlations describe the observed data; no causal interpretation or statistical-significance claim is made.", "",
    placement_notes(placement),
    bridge_notes(bridges),
    "## Event-scope sensitivity and random reference graphs", "",
    paste0("Event-scope sensitivity: ",sensitivity_status), "",
    "`research_event_scope_v1` classifies world championships as world, the international eChampions League as major, and domestic ePremier League events as regional. These are research categories, not official or Liquipedia tier labels. The world/major subset, full-sample comparison ranks and correlations are exported under results/major-tier-sensitivity/. Rank changes are calculated on the same shared players, so simply removing players does not mechanically improve everyone else's comparison rank. Since domestic records are concentrated in FIFA20/21, this sensitivity also changes edition coverage; it cannot isolate a pure tournament-tier effect. Small cups and open qualifiers remain underrepresented.", "",
    "For each scope, 100 seeded undirected G(n,m) graphs retain the observed player and played-edge counts. Density and mean degree match by construction, so comparison uses giant-component fraction and global transitivity. Simulation 2.5%–97.5% intervals are null-model reference ranges, not population confidence intervals. Undefined transitivity is retained as undefined, with finite replicate counts exported.", "",
    markdown_table(a$random_baseline[,c("scope","observed_giant_fraction","random_giant_mean","random_giant_q025","random_giant_q975","observed_transitivity","random_transitivity_mean")]), "",
    "## Figures and reproducibility", "",
    "Run `Rscript scripts/run_pipeline.R` from the repository root and `Rscript scripts/test.R` for checks. The default run is offline. API cache normalization is executable through scripts/normalize_earnings.R; live earnings requests still require a local key. Approved Liquipedia exports can use the canonical CSV path. results/run-manifest.csv records the cutoff, input hashes and dependency versions; results/session-info.txt records the R environment.", "",
    "![Leading PageRank scores](../results/figures/pagerank-top10.png)", "",
    "![PageRank and recorded career earnings](../results/figures/pagerank-vs-earnings.png)", "",
    "![Observed played network](../results/figures/played-network.png)", "",
    "![Opponent-degree distribution](../results/figures/degree-distribution.png)", "",
    "## Remaining work", "",
    "The cohort audit, event-time metadata handoff, RQ3 triad simulations and RQ5 removal experiments run in the pipeline. Regional coverage is partial; use the explicitly compatible fixture subsets and retain historical schemes separately. A country flag is not proof of a qualifying region. Tournament-placement availability and limitations are recorded above. The merged RQ4 bridge framework reports its own minimum-sample and mixed-scheme statuses; RQ2 pipeline/assortativity integration remains a separate teammate task. Broader collection and approved bulk access remain external work for global coverage, not prerequisites for reproducing this cohort.", "",
    "The frozen November 6 manuscript describes that earlier evidence snapshot. Current analysis notes include December 1 follow-up work; the project timeline records the distinction. Report/video preparation and the December 3 presentation remain separate deliverables. No submission or access application was sent.", "",
    "## Sources", "",
    "Match evidence: data/raw/sources.csv, data/raw/match_sources_expansion.csv and docs/match-expansion.md. Earnings snapshots and identity decisions: data/raw/earnings_sources.csv and docs/earnings-provenance.md. Event classifications and platform sources: data/raw/tournaments.csv. These registers link the official competition reports and provider profiles used by each record.", "",
    "Methods and access documentation: [igraph PageRank](https://r.igraph.org/reference/page_rank.html), [Esports Earnings API](https://www.esportsearnings.com/apidocs), [Liquipedia API](https://liquipedia.net/api) and [API terms](https://liquipedia.net/api-terms-of-use)."
  )
  dir.create(dirname(report_path),recursive=TRUE,showWarnings=FALSE)
  writeLines(text,report_path)
}

write_figures <- function(a, output_dir) {
  dir.create(output_dir, recursive=TRUE, showWarnings=FALSE)
  r <- a$rankings[a$rankings$scope=="combined",,drop=FALSE]
  top <- leading_rankings(r)
  png(file.path(output_dir,"pagerank-top10.png"),width=1600,height=1050,res=160)
  par(mar=c(5,10,5,2)); barplot(rev(top$pagerank),names.arg=rev(top$handle),horiz=TRUE,
    las=1,col="#147d92",border=NA,xlab="Weighted PageRank",main="Observed cohort: leading PageRank scores")
  mtext("First 10 positions with boundary ties; source-covered results only",side=3,line=.4,cex=.8)
  dev.off()
  g <- a$graphs$combined$played
  set.seed(20261104)
  layout <- igraph::layout_with_fr(g,weights=NA)
  png(file.path(output_dir,"played-network.png"),width=1800,height=1300,res=160)
  par(mar=c(2,2,5,2))
  pr <- r$pagerank[match(igraph::V(g)$name,r$player_id)]
  igraph::plot.igraph(g,layout=layout,vertex.label=ifelse(igraph::V(g)$name %in% top$player_id,igraph::V(g)$handle,NA),
    vertex.size=5+15*sqrt(pr/max(pr)),vertex.color="#9dd9df",vertex.frame.color="#147d92",
    vertex.label.cex=.85,vertex.label.color="#17334b",vertex.label.dist=1.4,
    edge.color="#93a6b2",edge.width=1+log1p(igraph::E(g)$weight),
    main="Observed head-to-head played network")
  mtext("Node size reflects PageRank; leading ranks labeled; edges count observed series/ties",side=3,line=.5,cex=.85)
  dev.off()
  d <- a$degree_distribution[a$degree_distribution$scope=="combined",,drop=FALSE]
  png(file.path(output_dir,"degree-distribution.png"),width=1500,height=1000,res=160)
  par(mar=c(5,5,4,2)); barplot(d$players,names.arg=d$degree,col="#147d92",border=NA,
    xlab="Distinct opponents played",ylab="Players",main="Observed opponent-degree distribution")
  dev.off()
  money <- r[is.finite(r$earnings_usd),,drop=FALSE]
  png(file.path(output_dir,"pagerank-vs-earnings.png"),width=1500,height=1100,res=160)
  par(mar=c(5,5,5,2))
  if(nrow(money)) {
    plot(money$earnings_usd+1,money$pagerank,log="x",pch=19,col="#147d92",
      xlab="Provider-recorded career earnings + $1 (USD; logarithmic scale)",ylab="Weighted PageRank",
      main="PageRank and recorded career earnings")
    label <- order(money$pagerank,decreasing=TRUE)[seq_len(min(5L,nrow(money)))]
    text(money$earnings_usd[label]+1,money$pagerank[label],labels=money$handle[label],pos=3,cex=.7)
    mtext(paste0(nrow(money)," matched players; incomplete provider coverage; observational comparison"),side=3,line=.5,cex=.8)
  } else { plot.new();text(.5,.5,"No matched career-earnings observations at this cutoff") }
  dev.off()

}

write_placement_figure <- function(placement, output_dir) {
  dir.create(output_dir, recursive=TRUE, showWarnings=FALSE)
  path <- file.path(output_dir,"pagerank-vs-placement.png")
  rows <- if (is.null(placement)) placement_empty_comparison() else placement$comparison[placement$comparison$match_status=="matched",,drop=FALSE]
  if (!is.null(placement)) {
    all_bases <- placement$correlations[placement$correlations$comparison=="pagerank_vs_placement_all_bases",,drop=FALSE]
    rows <- rows[rows$tournament_id %in% all_bases$scope[all_bases$status=="computed"],,drop=FALSE]
    omitted <- sum(all_bases$status!="computed")
  }
  if (!nrow(rows)) {
    png(path,width=1500,height=1000,res=160); par(mar=c(2,2,4,2)); plot.new()
    title("Event PageRank and tournament placement"); text(.5,.5,"No matched player placements at this cutoff")
    dev.off(); return(invisible(path))
  }
  events <- unique(rows$tournament_id)
  columns <- min(3L,length(events)); lines <- ceiling(length(events)/columns)
  png(path,width=620*columns+160,height=560*lines+200,res=160)
  par(mfrow=c(lines,columns),mar=c(4.5,4.5,4,1),oma=c(0,0,3,0))
  for (event in events) {
    e <- rows[rows$tournament_id==event,,drop=FALSE]
    field <- placement$comparison[placement$comparison$tournament_id==event,,drop=FALSE]
    limit <- c(.5, max(c(e$placement_worst,field$pagerank_rank_event),na.rm=TRUE)+.5)
    plot(NA,xlim=limit,ylim=rev(limit),xlab="Placement (1 = champion; range midpoint)",
      ylab="Event PageRank rank (1 = top)",main=event,cex.main=.95)
    abline(0,1,lty=2,col="#93a6b2")
    segments(e$placement_best,e$pagerank_rank_event,e$placement_worst,e$pagerank_rank_event,col="#147d92")
    points(e$placement_value,e$pagerank_rank_event,pch=ifelse(e$placement_basis=="stated_placement",19,1),col="#147d92")
    stated <- e$placement_basis=="stated_placement"
    text(e$placement_value[stated],e$pagerank_rank_event[stated],e$handle[stated],pos=4,cex=.65,col="#17334b")
    corr <- placement$correlations[placement$correlations$scope==event & placement$correlations$comparison=="pagerank_vs_placement_all_bases",]
    mtext(paste0("n = ",corr$n_complete,"; ",if (corr$status=="computed") paste0("rho = ",format(round(corr$spearman_rho,3),nsmall=3)) else gsub("_"," ",corr$status)),side=3,line=.3,cex=.7)
  }
  mtext("Event PageRank vs. sourced placement (filled = stated place, hollow = elimination-round range; dashed = agreement)",outer=TRUE,line=1.4,cex=.85)
  mtext(paste0(omitted," events with fewer than 3 usable matched players are omitted; see results/placement-benchmark/correlations.csv"),outer=TRUE,line=.2,cex=.7)
  dev.off()
  invisible(path)
}

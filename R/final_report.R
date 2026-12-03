# Saved tables remain the source of every plotted value and generated claim.
final_availability <- function(final, competitive, audit) {
  p <- competitive$participants
  present <- function(x) !is.na(x) & nzchar(as.character(x))
  region <- present(p$competitive_region)
  platform <- present(p$platform)
  pairs <- competitive$match_pairs
  comparable <- pairs$comparison_status == "comparable_regions"
  both <- sum(comparable)
  cross <- sum(pairs$cross_region[comparable])
  secondary_platform <- sum(grepl("indexed_secondary_source", p$platform_evidence_method, fixed=TRUE))
  data.frame(
    feature = c("bounded_cohort_audit", "event_time_competitive_regions",
                "event_time_platforms", "regional_comparison_input", "RQ3_triad_simulations", "RQ5_player_removal"),
    status = c("available", if (all(region)) "available" else if (any(region)) "partial" else "unavailable",
               if (all(platform)) "available" else if (any(platform)) "partial" else "unavailable",
               if (both) "available_subset" else "insufficient_data", "available", "available"),
    evidence = c(paste0(nrow(audit$events), " observed events; bounded cohort and decision registers exported"),
      paste0(sum(region), "/", nrow(p), " participant-fixture regions; ", both,
             " fixtures have compatible qualifying-region evidence; schemes remain separate"),
      paste0(sum(platform), "/", nrow(p), " participant-fixture platforms; ", secondary_platform,
             " use explicitly labeled indexed secondary evidence"),
      paste0(both, "/", nrow(pairs), " fixtures usable by scheme; ", cross,
             " cross-region fixtures; see match-pairs.csv and pair-coverage.csv"),
      paste0(length(unique(final$triads$summary$scope)), " scopes; ",
             unique(final$triads$summary$replicates)[1], " seeded fixture-outcome simulations each"),
      paste0(length(unique(final$robustness$summary$scope)), " scopes; static degree/betweenness and ",
             unique(final$robustness$summary$replicates[final$robustness$summary$strategy == "random"])[1],
             " random orders each")), stringsAsFactors = FALSE)
}

write_final_figures <- function(final, output_dir) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  s <- final$triads$summary
  # Focus on transitive/cyclic triangles and direction-sensitive closure;
  # the full 16-type census (including disconnected triples) stays in the CSV.
  t <- s[s$scope == "combined" & s$statistic %in% c("triad_030T", "triad_030C"), , drop = FALSE]
  closure <- s[s$scope == "combined" & s$statistic == "directed_transitivity", , drop = FALSE]
  png(file.path(output_dir, "triads-observed-vs-null.png"), width = 1800, height = 1050, res = 170)
  par(mfrow = c(1, 2), mar = c(5, 5, 4, 1), oma = c(1, 0, 3, 0))
  panel <- function(values, labels, title, ylab) {
    upper <- max(c(values$observed, values$null_q975, .01), na.rm = TRUE)
    plot(seq_len(nrow(values)), values$observed, type = "n", xaxt = "n",
         xlim = c(.5, nrow(values) + .5), ylim = c(0, upper * 1.25),
         xlab = "", ylab = ylab, main = title)
    axis(1, at = seq_len(nrow(values)), labels = labels)
    segments(seq_len(nrow(values)) + .08, values$null_q025,
             seq_len(nrow(values)) + .08, values$null_q975, col = "#d38130", lwd = 4)
    points(seq_len(nrow(values)) + .08, values$null_mean, pch = 18, cex = 1.5, col = "#d38130")
    points(seq_len(nrow(values)) - .08, values$observed, pch = 19, cex = 1.3, col = "#147d92")
    legend("topright", c("Observed", "Null mean and 95% range"),
           pch = c(19, 18), col = c("#147d92", "#d38130"), bty = "n", cex = .75)
  }
  panel(t, ifelse(t$statistic == "triad_030T", "Transitive (030T)", "Cycle (030C)"),
        "Three-arc tournament triangles", "Induced player triples")
  panel(closure, "Directed closure", "Transitive closure of directed two-paths", "Fraction closed")
  mtext("RQ3: observed outcomes and a fixed-schedule null", outer = TRUE, side = 3, line = 1.4, font = 2)
  mtext(paste0(t$nodes[1], " players; ", t$replicates[1],
               " fair-outcome simulations; ranges describe the null, not population uncertainty"),
        outer = TRUE, side = 3, line = .2, cex = .8)
  dev.off()

  curves <- final$robustness$curves
  c <- curves[curves$scope == "combined", , drop = FALSE]
  colors <- c(degree = "#c05252", betweenness = "#147d92", random = "#56894b")
  png(file.path(output_dir, "robustness-removal.png"), width = 1600, height = 1100, res = 170)
  par(mar = c(5, 6, 5, 2))
  plot(0, 0, type = "n", xlim = c(0, 1), ylim = c(0, 1),
       xlab = "Fraction of original players removed",
       ylab = "Largest component / original player count",
       main = "RQ5: connectivity under player removal")
  random <- c[c$strategy == "random", , drop = FALSE]
  polygon(c(random$fraction_removed, rev(random$fraction_removed)),
          c(random$giant_fraction_q025, rev(random$giant_fraction_q975)),
          col = adjustcolor(colors["random"], alpha.f = .2), border = NA)
  for (strategy in names(colors)) {
    at <- c[c$strategy == strategy, , drop = FALSE]
    lines(at$fraction_removed, at$giant_fraction_mean, col = colors[strategy], lwd = 2.5,
          lty = if (strategy == "random") 2 else 1)
  }
  legend("topright", c("Static degree", "Static betweenness", "Mean random order"),
         col = colors, lty = c(1, 1, 2), lwd = 2.5, bty = "n", cex = .9)
  mtext(paste0(random$replicates[1],
               " random orders; shading is order-to-order 2.5%–97.5% range; paths unweighted"),
        side = 3, line = .5, cex = .8)
  dev.off()
  invisible(NULL)
}

append_final_notes <- function(final, competitive, audit, config, report_path, cutoff = config$cutoff) {
  t <- final$triads$summary
  pooled <- t[t$scope == "combined" & t$statistic %in%
                c("triad_030T", "triad_030C", "directed_transitivity"),
              c("statistic", "observed", "null_mean", "null_q025", "null_q975",
                "null_finite_replicates", "p_two_sided", "status"), drop = FALSE]
  r <- final$robustness$summary
  pooled_r <- r[r$scope == "combined",
    c("strategy", "nodes", "replicates", "auc_mean", "auc_q025", "auc_q975"), drop = FALSE]
  extra <- c("## December 1 analysis: cohort and event-time metadata", "",
    paste0("Historical fixture/earnings cutoff is ", cutoff,
      "; metadata was reviewed retrospectively through ", config$metadata_reviewed_at,
      ". Retrieval dates and event-validity dates are separate. This run does not change the frozen mid-project manuscript."), "",
    "The retained event cohort and alias/identity decisions are audited in `results/cohort-audit/` and `docs/cohort-audit.md`. Coverage is bounded and is not a census of competitive play. Candidate duplicate flags require source-level review rather than automatic deletion.", "",
    markdown_table(competitive$coverage[competitive$coverage$field == "competitive_region",
      c("scope","participants","known","unknown","distinct_values","distinct_schemes","status")]), "",
    "Competitive region denotes the relevant season's evidenced qualifying/registered division, not nationality, present residence or the domestic league that awarded a final seat. Direct season classifications and same-season-rule inferences are labeled separately. Broad event eligibility is a different field and never fills a missing qualifying region. The FIFA23 platform uses an explicitly labeled search-indexed secondary event listing; other platform observations retain their own provenance.", "",
    markdown_table(competitive$pair_coverage[competitive$pair_coverage$scope == "combined" & competitive$pair_coverage$fixtures > 0,
      c("region_scheme","comparison_status","fixtures","within_region","cross_region")]), "",
    "Oriented match pairs, method flags, participant records and conservative player-scope attributes are exported in `results/competitive-metadata/`. Pair eligibility requires two known regions under the same scheme. Keep historical schemes separate and report the included subset; pooled attributes with mixed or partially unknown histories remain unavailable. These are inputs to RQ2/RQ4, not computed win rates or assortativity. See `docs/competitive-metadata.md` and `docs/metadata-evidence.md`.", "",
    "## RQ3: triads under randomized fixture outcomes", "",
    paste0("Each of the ", length(unique(t$scope)), " combined/edition scopes uses ",
      config$triad_replicates, " seeded simulations. Each decisive observed series gets an independent fair winner; the opponent schedule, repeated meetings and draw-only participation stay fixed. Win arcs are rebuilt loser → winner and then aggregated. Induced directed triads use binary arc presence, retaining reciprocal arcs."), "",
    "Directed transitivity is the fraction of ordered, distinct-vertex paths i → j → k that also have i → k; it is undefined without a two-path. This differs from undirected clustering. Null ranges are descriptive simulation reference ranges. Two-sided empirical p-values use corrected tail counts; undefined null values and zero variance have explicit statuses. These are exploratory, unadjusted comparisons across correlated statistics, not evidence about a globally sampled player population.", "",
    markdown_table(pooled), "",
    "The complete 16-type census, path statistics, finite replicate counts and raw simulation draws are in `results/triads/`. Knockout sampling limits the interpretation: holding its schedule fixed does not remove the bracket-selection process. Method and checks: `docs/triads.md`.", "",
    "![Observed triangle patterns and directed closure](../results/figures/triads-observed-vs-null.png)", "",
    "## RQ5: player-removal robustness", "",
    paste0("Static degree and static unweighted-betweenness orders are compared with ",
      config$robustness_replicates, " seeded random player orders per scope. Targets are ranked once; betweenness is not recomputed after deletion. Fixture frequencies are strengths, not path distances, so shortest paths are unweighted. Stable IDs break ties."), "",
    "Every curve includes zero removals and the empty graph. Largest-component size is divided by the original cohort size. AUC is the trapezoidal area over the fraction removed; larger values mean connectivity persists longer under that particular removal strategy. Random quantiles describe variation across orders, not population confidence intervals.", "",
    markdown_table(pooled_r), "",
    "Full scope curves, AUC summaries, removal audits and raw trajectories are in `results/robustness/`; method and checks are in `docs/robustness.md`. Central-player removal is a structural experiment on this observed opponent network, not a forecast of tournament outcomes.", "",
    "![Connectivity under player removal](../results/figures/robustness-removal.png)", "")
  original <- readLines(report_path)
  at <- match("## Remaining work", original)
  if (is.na(at)) writeLines(c(original, "", extra), report_path) else
    writeLines(c(head(original, at - 1L), extra, original[at:length(original)]), report_path)
}

# Frank's RQ3/RQ5 computations use the same validated scopes as RQ1. Keep the
# pure analysis modules separate so each can be checked on known small graphs.
analysis_scope_seed <- function(scope, base_seed, offset = 0L) {
  points <- utf8ToInt(scope)
  as.integer(base_seed + offset + sum(points * seq_along(points)))
}

analyze_final_questions <- function(matches, players, graphs, config) {
  triads <- robustness <- vector("list", length(graphs))
  names(triads) <- names(robustness) <- names(graphs)
  for (scope in names(graphs)) {
    selected <- if (scope == "combined") matches else
      matches[matches$game_edition == scope, , drop = FALSE]
    triads[[scope]] <- analysis_triads(scope, selected, players,
      replicates = config$triad_replicates,
      seed = analysis_scope_seed(scope, config$seed, 30000L))
    robustness[[scope]] <- analysis_robustness(scope, graphs[[scope]]$played,
      replicates = config$robustness_replicates,
      seed = analysis_scope_seed(scope, config$seed, 50000L))
  }
  combine <- function(x, field) {
    result <- do.call(rbind, lapply(x, `[[`, field))
    rownames(result) <- NULL
    result
  }
  list(triads = list(summary = combine(triads, "summary"),
                     simulations = combine(triads, "simulations")),
       robustness = list(curves = combine(robustness, "curves"),
                         summary = combine(robustness, "summary"),
                         removals = combine(robustness, "removals"),
                         trajectories = combine(robustness, "trajectories")))
}

write_analysis_tables <- function(tables, directory) {
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  for (name in names(tables)) {
    utils::write.csv(tables[[name]],
      file.path(directory, paste0(gsub("_", "-", name), ".csv")),
      row.names = FALSE, na = "")
  }
}

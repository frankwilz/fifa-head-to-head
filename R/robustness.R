# RQ5: progressive removal from the undirected played network. Fixture weights
# measure meeting frequency, not distance: degree and betweenness use topology
# only. Target rankings are STATIC, computed once before any player is removed.
analysis_robustness <- function(scope, played, replicates = 100L, seed = 20261127L) {
  if (!requireNamespace("igraph", quietly = TRUE)) stop("Install igraph before running analysis.")
  if (length(scope) != 1L || is.na(scope) || !is.character(scope) || !nzchar(scope))
    stop("scope must be one nonempty string.")
  if (!inherits(played, "igraph") || igraph::is_directed(played))
    stop("Robustness expects an undirected played graph.")
  if (!igraph::is_simple(played)) stop("The played graph must have no loops or parallel edges.")
  integer_scalar <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x) &&
    x == floor(x) && x >= 0 && x <= .Machine$integer.max
  if (!integer_scalar(replicates) || replicates < 1L) stop("replicates must be a positive integer.")
  if (!integer_scalar(seed)) stop("seed must be a nonnegative integer.")
  replicates <- as.integer(replicates)
  seed <- as.integer(seed)
  n <- igraph::vcount(played)
  ids <- if (n) igraph::V(played)$name else character()
  if (length(ids) != n || anyNA(ids) || any(!nzchar(ids)) || anyDuplicated(ids))
    stop("Players must have unique nonempty vertex names.")

  # Canonical vertex order makes a seed refer to the same ID permutations even
  # if a caller constructs an equivalent graph in a different vertex order.
  ids <- sort(ids, method = "radix")
  degree <- igraph::degree(played, v = ids, loops = FALSE)
  between <- igraph::betweenness(played, v = ids, directed = FALSE,
                                 weights = NA, normalized = FALSE)
  names(degree) <- names(between) <- ids
  targets <- list(
    degree = ids[order(-degree, ids, method = "radix")],
    betweenness = ids[order(-signif(between, 12L), ids, method = "radix")]
  )
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit({
    if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv)
    else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
      rm(".Random.seed", envir = .GlobalEnv)
  }, add = TRUE)
  set.seed(seed)

  largest <- function(g) {
    if (!igraph::vcount(g)) 0L else as.integer(max(igraph::components(g)$csize))
  }
  empty_removals <- data.frame(scope = character(), strategy = character(),
    replicate = integer(), step = integer(), player_id = character(),
    initial_degree = numeric(), initial_betweenness = numeric(), stringsAsFactors = FALSE)
  trajectories <- removals <- auc_runs <- list()
  run <- function(strategy, replicate, removal_order) {
    g <- played
    giant <- integer(n + 1L)
    giant[1L] <- largest(g)
    for (step in seq_len(n)) {
      g <- igraph::delete_vertices(g, removal_order[step])
      giant[step + 1L] <- largest(g)
    }
    x <- if (n) (0:n) / n else 0
    y <- if (n) giant / n else NA_real_
    curve <- data.frame(scope = scope, strategy = strategy, replicate = replicate,
      removed = 0:n, fraction_removed = x, giant_nodes = giant,
      giant_fraction = y, stringsAsFactors = FALSE)
    removal <- if (n) data.frame(scope = scope, strategy = strategy,
      replicate = replicate, step = seq_len(n), player_id = removal_order,
      initial_degree = as.numeric(degree[removal_order]),
      initial_betweenness = as.numeric(between[removal_order]), stringsAsFactors = FALSE) else empty_removals
    # Trapezoidal integral over removal fractions, with both endpoints retained.
    auc <- if (n) sum(diff(x) * (head(y, -1L) + tail(y, -1L)) / 2) else NA_real_
    list(curve = curve, removals = removal, auc = data.frame(strategy = strategy,
      replicate = replicate, auc = auc, stringsAsFactors = FALSE))
  }
  index <- 0L
  for (strategy in c("degree", "betweenness", "random")) {
    count <- if (strategy == "random") replicates else 1L
    for (replicate in seq_len(count)) {
      removal_order <- if (strategy == "random") ids[sample.int(n)] else targets[[strategy]]
      current <- run(strategy, replicate, removal_order)
      index <- index + 1L
      trajectories[[index]] <- current$curve
      removals[[index]] <- current$removals
      auc_runs[[index]] <- current$auc
    }
  }
  trajectories <- do.call(rbind, trajectories)
  removals <- do.call(rbind, removals)
  auc_runs <- do.call(rbind, auc_runs)
  describe <- function(x) {
    x <- x[is.finite(x)]
    if (!length(x)) return(c(mean = NA_real_, sd = NA_real_, q025 = NA_real_, q975 = NA_real_))
    c(mean = mean(x), sd = if (length(x) > 1L) stats::sd(x) else NA_real_,
      q025 = unname(stats::quantile(x, 0.025)), q975 = unname(stats::quantile(x, 0.975)))
  }
  curves <- summary <- list()
  for (strategy in c("degree", "betweenness", "random")) {
    selected <- trajectories[trajectories$strategy == strategy, , drop = FALSE]
    count <- if (strategy == "random") replicates else 1L
    for (step in 0:n) {
      at_step <- selected[selected$removed == step, , drop = FALSE]
      d <- describe(at_step$giant_fraction)
      curves[[length(curves) + 1L]] <- data.frame(scope = scope, strategy = strategy,
        removed = step, fraction_removed = if (n) step / n else 0,
        replicates = count, giant_nodes_mean = mean(at_step$giant_nodes),
        giant_fraction_mean = d["mean"], giant_fraction_sd = d["sd"],
        giant_fraction_q025 = d["q025"], giant_fraction_q975 = d["q975"],
        status = if (n) "computed" else "empty_graph", row.names = NULL, stringsAsFactors = FALSE)
    }
    d <- describe(auc_runs$auc[auc_runs$strategy == strategy])
    summary[[length(summary) + 1L]] <- data.frame(scope = scope, strategy = strategy,
      targeting = if (strategy == "random") "uniform random permutation" else "static initial ranking",
      path_metric = "unweighted shortest paths; fixture weights ignored",
      tie_break = "player_id ascending; betweenness rounded to 12 significant digits",
      nodes = n, played_edges = igraph::ecount(played), replicates = count,
      seed = seed, initial_giant_fraction = if (n) largest(played) / n else NA_real_,
      auc_mean = d["mean"], auc_sd = d["sd"], auc_q025 = d["q025"], auc_q975 = d["q975"],
      status = if (n) "computed" else "empty_graph", row.names = NULL, stringsAsFactors = FALSE)
  }
  list(curves = do.call(rbind, curves), summary = do.call(rbind, summary),
       removals = removals, trajectories = trajectories)
}

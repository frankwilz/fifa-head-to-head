# RQ3: directed induced triads and a fair-outcome null conditional on the
# observed fixture schedule. Load R/analysis.R before calling these functions.

analysis_triads_types <- function() {
  c("003", "012", "102", "021D", "021U", "021C", "111D", "111U",
    "030T", "030C", "201", "120D", "120U", "120C", "210", "300")
}

analysis_triads_statistics <- function(win) {
  if (!igraph::is_directed(win) || !igraph::is_simple(win)) {
    stop("Triad statistics require a simple directed graph without loops.")
  }
  n <- igraph::vcount(win)
  census <- if (n >= 3L) as.numeric(igraph::triad_census(win)) else rep(0, 16L)
  names(census) <- paste0("triad_", analysis_triads_types())
  # A[i,j] is an unweighted loser -> winner arc. A^2 counts directed
  # two-paths i -> j -> k. Remove i == k backtracks, so all three vertices
  # are distinct even when reciprocal arcs exist. A[i,k] closes transitively.
  a <- as.matrix(igraph::as_adjacency_matrix(win, sparse = FALSE))
  a <- (a > 0) * 1
  two <- a %*% a
  paths <- sum(two) - sum(diag(two))
  closed <- sum(two * a)
  c(census, directed_two_paths = paths, closed_directed_two_paths = closed,
    directed_transitivity = if (paths > 0) closed / paths else NA_real_)
}

analysis_triads_randomize_outcomes <- function(matches) {
  # This is a hypothetical outcome table for graph construction only; recorded
  # scores and provenance remain untouched and are not synthetic source data.
  decisive <- which(!analysis_is_draw(matches))
  randomized <- matches
  if (length(decisive)) {
    first <- pmin(matches$player1_id[decisive], matches$player2_id[decisive])
    second <- pmax(matches$player1_id[decisive], matches$player2_id[decisive])
    first_wins <- stats::rbinom(length(decisive), size = 1L, prob = 0.5) == 1L
    randomized$winner_id[decisive] <- ifelse(first_wins, first, second)
    randomized$loser_id[decisive] <- ifelse(first_wins, second, first)
  }
  randomized
}

analysis_triads <- function(scope, matches, players, replicates = 1000L,
                            seed = NULL) {
  # Some igraph operations also advance R's RNG internally. Restore the state
  # around the entire function, including observed-graph construction.
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit({
    if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv)
    else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv)
  }, add = TRUE)
  if (!requireNamespace("igraph", quietly = TRUE)) stop("Install igraph before running analysis.")
  if (length(scope) != 1L || is.na(scope) || !is.character(scope) || !nzchar(scope)) {
    stop("scope must be one nonempty string.")
  }
  if (length(replicates) != 1L || !is.numeric(replicates) || !is.finite(replicates) ||
      replicates < 2 || replicates > .Machine$integer.max || replicates != floor(replicates)) {
    stop("replicates must be an integer of at least two.")
  }
  replicates <- as.integer(replicates)
  if (is.null(seed)) {
    points <- utf8ToInt(scope)
    seed <- 20261116 + sum(points * seq_along(points))
  }
  if (length(seed) != 1L || !is.numeric(seed) || !is.finite(seed) || seed < 0 ||
      seed > .Machine$integer.max || seed != floor(seed)) stop("seed must be one nonnegative integer.")
  seed <- as.integer(seed)
  required <- c("match_id", "player1_id", "player2_id", "winner_id", "loser_id")
  if (!is.data.frame(matches) || !all(required %in% names(matches))) {
    stop("Matches are missing required fixture/participant/outcome columns.")
  }
  if (!is.data.frame(players) || !"player_id" %in% names(players) ||
      anyNA(players$player_id) || any(!nzchar(as.character(players$player_id))) ||
      anyDuplicated(players$player_id)) stop("Player IDs must be unique and nonmissing.")
  for (column in required) matches[[column]] <- as.character(matches[[column]])
  if (anyNA(matches$match_id) || any(!nzchar(matches$match_id)) || anyDuplicated(matches$match_id)) {
    stop("Fixture IDs must be unique and nonmissing.")
  }
  ids <- c(matches$player1_id, matches$player2_id)
  if (anyNA(ids) || any(!nzchar(ids)) || any(!ids %in% players$player_id) ||
      any(matches$player1_id == matches$player2_id)) stop("Invalid or unknown fixture participants.")
  if (scope != "combined" && (!"game_edition" %in% names(matches) ||
      anyNA(matches$game_edition) || any(matches$game_edition != scope))) {
    stop("Non-combined scopes must contain only matches from the named edition.")
  }
  draws <- analysis_is_draw(matches)
  decisive <- which(!draws)
  ok <- (matches$winner_id[decisive] == matches$player1_id[decisive] &
         matches$loser_id[decisive] == matches$player2_id[decisive]) |
        (matches$winner_id[decisive] == matches$player2_id[decisive] &
         matches$loser_id[decisive] == matches$player1_id[decisive])
  if (anyNA(ok) || any(!ok)) stop("Decisive outcomes must name the two recorded participants.")
  if (any(draws & ((!is.na(matches$winner_id) & nzchar(matches$winner_id)) |
                    (!is.na(matches$loser_id) & nzchar(matches$loser_id))))) {
    stop("Draws cannot have winners or losers.")
  }
  # Fix fixture order before assigning random coins; row ordering must not
  # alter a seeded result. Metadata-only players are not analysis vertices.
  matches <- matches[order(matches$match_id), , drop = FALSE]
  graph <- function(x) {
    if (nrow(x)) return(analysis_graphs(x, players)$win)
    g <- igraph::make_empty_graph(n = 0L, directed = TRUE)
    igraph::V(g)$name <- character()
    g
  }
  win <- graph(matches)
  observed <- analysis_triads_statistics(win)
  set.seed(seed)
  simulated <- matrix(NA_real_, nrow = replicates, ncol = length(observed),
                      dimnames = list(NULL, names(observed)))
  win_edges <- reciprocal_pairs <- numeric(replicates)
  for (i in seq_len(replicates)) {
    random_win <- graph(analysis_triads_randomize_outcomes(matches))
    simulated[i, ] <- analysis_triads_statistics(random_win)
    win_edges[i] <- igraph::ecount(random_win)
    reciprocal_pairs[i] <- sum(igraph::which_mutual(random_win)) / 2
  }
  describe <- function(j) {
    x <- simulated[, j]
    x <- x[is.finite(x)]
    value <- observed[j]
    finite <- length(x)
    deviation <- if (finite > 1L) stats::sd(x) else NA_real_
    status <- if (igraph::vcount(win) < 3L) "fewer_than_three_players" else
      if (!is.finite(value)) "no_observed_directed_two_paths" else
      if (finite < 2L) "insufficient_defined_null_replicates" else
      if (deviation == 0) "zero_null_variance" else
      if (finite < replicates) "computed_conditional_on_defined_null" else "computed"
    infer <- igraph::vcount(win) >= 3L && is.finite(value) && finite >= 2L
    lower <- if (infer) (1 + sum(x <= value)) / (finite + 1) else NA_real_
    upper <- if (infer) (1 + sum(x >= value)) / (finite + 1) else NA_real_
    data.frame(statistic = names(observed)[j], observed = unname(value),
      null_mean = if (finite) mean(x) else NA_real_, null_sd = deviation,
      null_q025 = if (finite) unname(stats::quantile(x, .025)) else NA_real_,
      null_q975 = if (finite) unname(stats::quantile(x, .975)) else NA_real_,
      null_finite_replicates = finite, null_undefined_replicates = replicates - finite,
      z_score = if (infer && is.finite(deviation) && deviation > 0) (value - mean(x)) / deviation else NA_real_,
      p_lower = lower, p_upper = upper,
      p_two_sided = if (infer) min(1, 2 * min(lower, upper)) else NA_real_,
      status = status, row.names = NULL, stringsAsFactors = FALSE)
  }
  summary <- do.call(rbind, lapply(seq_along(observed), describe))
  metadata <- data.frame(scope = scope, model = "independent fair outcome per decisive fixture",
    replicates = replicates, seed = seed, nodes = igraph::vcount(win),
    fixtures = nrow(matches), decisive_fixtures = length(decisive), draw_fixtures = sum(draws),
    observed_win_edges = igraph::ecount(win),
    observed_reciprocal_pairs = sum(igraph::which_mutual(win)) / 2,
    player_triples = choose(igraph::vcount(win), 3), stringsAsFactors = FALSE)
  summary <- cbind(metadata[rep(1L, nrow(summary)), , drop = FALSE], summary)
  rownames(summary) <- NULL
  simulations <- data.frame(scope = scope, replicate = seq_len(replicates), seed = seed,
    win_edges = win_edges, reciprocal_pairs = reciprocal_pairs, simulated,
    row.names = NULL, check.names = FALSE, stringsAsFactors = FALSE)
  list(summary = summary, simulations = simulations)
}

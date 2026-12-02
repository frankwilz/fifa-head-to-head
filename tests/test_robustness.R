# Run from the repository root: Rscript tests/test_robustness.R
source("R/robustness.R")
assert_equal <- function(actual, expected, message) {
  if (!isTRUE(all.equal(unname(actual), unname(expected), check.attributes = FALSE))) stop(message)
}
named_graph <- function(edges, ids) {
  igraph::graph_from_data_frame(data.frame(from = edges[, 1], to = edges[, 2]),
    directed = FALSE, vertices = data.frame(name = ids))
}

# In a star, removing the hub immediately fragments the network. Targeting is
# static and ties between the leaves are broken by the stable player IDs.
star <- named_graph(cbind(rep("H", 4), c("D", "A", "C", "B")), c("H", "D", "A", "C", "B"))
s <- analysis_robustness("star", star, replicates = 40L, seed = 10L)
for (strategy in c("degree", "betweenness")) {
  order <- s$removals$player_id[s$removals$strategy == strategy]
  stopifnot(identical(order, c("H", "A", "B", "C", "D")))
  curve <- s$curves[s$curves$strategy == strategy, ]
  assert_equal(curve$giant_fraction_mean, c(1, rep(1 / 5, 4), 0),
    "Targeted hub removal should leave singleton leaves, normalized by original n.")
  assert_equal(s$summary$auc_mean[s$summary$strategy == strategy], 0.26,
    "AUC must include both endpoints with trapezoidal integration.")
}
stopifnot(s$summary$auc_mean[s$summary$strategy == "random"] > 0.26,
          all(s$curves$giant_fraction_q025 <= s$curves$giant_fraction_mean),
          all(s$curves$giant_fraction_q975 >= s$curves$giant_fraction_mean))

# Static ranking differs from recomputation: on the path A-B-C-D-E, C is the
# unique betweenness maximum. B and D retain their original next-place scores.
path <- named_graph(cbind(LETTERS[1:4], LETTERS[2:5]), LETTERS[1:5])
p <- analysis_robustness("path", path, replicates = 5L)
stopifnot(identical(p$removals$player_id[p$removals$strategy == "betweenness"], c("C", "B", "D", "A", "E")))
assert_equal(p$curves$giant_fraction_mean[p$curves$strategy == "betweenness"],
  c(1, 2/5, 2/5, 1/5, 1/5, 0), "Static path removal curve is wrong.")
# Frequency weights would distort shortest paths on this cycle with a chord.
# They must have no effect on the topology-based experiment.
weighted <- named_graph(rbind(c("A", "B"), c("B", "C"), c("C", "D"), c("D", "A"), c("A", "C")), LETTERS[1:4])
igraph::E(weighted)$weight <- c(1, 1, 1, 1, 100)
w <- analysis_robustness("weighted", weighted, replicates = 5L)
igraph::E(weighted)$weight <- c(99, 20, 3, 72, 1)
stopifnot(identical(w, analysis_robustness("weighted", weighted, replicates = 5L)))

# A disconnected cohort starts below one and is never renormalized by the
# surviving graph's size. Isolates count as components of size one.
disconnected <- named_graph(rbind(c("A", "B"), c("B", "C"), c("D", "E")), LETTERS[1:5])
d <- analysis_robustness("disconnected", disconnected, replicates = 5L)
assert_equal(d$curves$giant_fraction_mean[d$curves$removed == 0], rep(3/5, 3),
  "Disconnected graphs must start at the original largest-component fraction.")
assert_equal(d$curves$giant_fraction_mean[d$curves$strategy == "degree" & d$curves$removed == 1],
  2/5, "After removing B, the surviving D-E pair is 2/5 of the original cohort.")
stopifnot(all(d$curves$giant_fraction_mean[d$curves$removed == 5] == 0))

# Every random replicate is a full permutation. Fixed seed and canonical player
# order make equivalent graph construction orders reproducible.
for (replicate in unique(s$removals$replicate[s$removals$strategy == "random"])) {
  removed <- s$removals$player_id[s$removals$strategy == "random" & s$removals$replicate == replicate]
  stopifnot(identical(sort(removed), sort(igraph::V(star)$name)))
}
set.seed(47); before <- .Random.seed
stopifnot(identical(s, analysis_robustness("star", star, replicates = 40L, seed = 10L)), identical(before, .Random.seed))
reordered <- igraph::permute(star, c(5, 4, 3, 2, 1))
stopifnot(identical(s, analysis_robustness("star", reordered, replicates = 40L, seed = 10L)))
stopifnot(!identical(s$removals, analysis_robustness("star", star, replicates = 40L, seed = 11L)$removals))
rm(".Random.seed", envir = .GlobalEnv)
invisible(analysis_robustness("star", star, replicates = 1L))
stopifnot(!exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))

# Edgeless, singleton and empty graphs are explicit and finite where defined.
edgeless <- igraph::make_empty_graph(3, directed = FALSE)
igraph::V(edgeless)$name <- c("C", "B", "A")
e <- analysis_robustness("edgeless", edgeless, replicates = 3L)
assert_equal(e$curves$giant_fraction_mean[e$curves$strategy == "degree"],
  c(1/3, 1/3, 1/3, 0), "Edgeless graph curve should count singletons.")
single <- igraph::make_empty_graph(1, directed = FALSE)
igraph::V(single)$name <- "only"
one <- analysis_robustness("single", single, replicates = 2L)
stopifnot(all(one$summary$auc_mean == 0.5))
zero <- analysis_robustness("empty", igraph::make_empty_graph(0, directed = FALSE), replicates = 2L)
stopifnot(all(zero$summary$status == "empty_graph"), all(is.na(zero$summary$auc_mean)),
          all(is.na(zero$curves$giant_fraction_mean)), nrow(zero$removals) == 0,
          all(zero$curves$removed == 0))

# Reject inputs whose interpretation would silently change the study.
invalid <- list(igraph::as_directed(star), igraph::make_ring(4, directed = FALSE))
for (g in invalid) stopifnot(inherits(try(analysis_robustness("bad", g), silent = TRUE), "try-error"))
stopifnot(inherits(try(analysis_robustness("bad", star, replicates = 0L), silent = TRUE), "try-error"),
          inherits(try(analysis_robustness("bad", star, replicates = 1.5), silent = TRUE), "try-error"),
          inherits(try(analysis_robustness("bad", star, seed = NA_real_), silent = TRUE), "try-error"))
cat("Robustness tests passed: targeting, curves/AUC, topology weights, original-cohort normalization, random permutations, RNG and edge cases.\n")

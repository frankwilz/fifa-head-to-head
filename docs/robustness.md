# RQ5: player-removal robustness

`analysis_robustness(scope, played, replicates = 100L, seed = 20261127L)` in
`R/robustness.R` analyzes the undirected, simple played network. Run it separately
for the pooled cohort and each edition. This is an experiment on the observed
opponent network, not a prediction of real tournament elimination or the global
esports population.

## Removal strategies

- **Degree:** rank players once by their initial number of distinct opponents.
- **Betweenness:** rank once by initial, unnormalized betweenness on unweighted
  shortest paths. Fixture-count edge weights measure connection strength, so
  they are ignored rather than treated as distances. The normalization factor
  would be common to all players and would not change the order.
- **Random:** draw 100 independent uniform permutations of the original player
  IDs. A fixed seed and sorted IDs make the experiment reproducible. One hundred
  repetitions give a practical descriptive Monte Carlo reference for these
  small graphs; they do not justify a population confidence interval.

Both targeted orders are **static**, not recalculated after deletion. Equal
scores are resolved by ascending stable player ID. Betweenness scores are
rounded to 12 significant digits only for ordering, so numerical roundoff does
not break mathematical ties. The removal audit retains the unrounded scores.
Static targeting answers whether the most central players in the original
network sustain connectivity; adaptive attacks answer a different question.

## Curves, uncertainty and normalization

Each run removes one player at a time, retaining the initial graph and the empty
graph endpoint. If the original cohort has `n` players and `k` have been removed,
the horizontal coordinate is `k/n` and the vertical coordinate is the size of
the remaining largest connected component divided by **the original `n`**.
Thus a disconnected cohort can start below one, and the vertical coordinate
never changes its denominator as players disappear. Isolates are components of
size one; after all players have been removed the value is zero.

The curve export reports mean, sample SD and empirical 2.5%/97.5% quantiles at
each deletion count. These quantiles describe variation across the random
orders, not a confidence interval for the mean. Targeted strategies have one
run: quantiles equal the curve and their sample SD is unavailable. AUC is the
trapezoidal integral over `k/n`, including both endpoints; higher AUC means
connectivity persists longer under the specified strategy. AUC summaries use
the same descriptive statistics across random runs. For `n=0`, fractions and
AUC are undefined (`NA`) with `empty_graph` status; no player removals are
invented.

## API outputs

- `curves`: one row per scope, strategy and number removed; mean, SD, quantiles,
  original-node normalization and explicit status.
- `summary`: three rows per scope with the method conventions, graph size,
  repetition count, seed, initial largest-component fraction and AUC summary.
- `removals`: the complete strategy/replicate/step/player-ID audit, including
  initial degree and betweenness.
- `trajectories`: each run's raw largest-component sizes and normalized curve,
  enabling independent checks of the uncertainty bands and AUC.

The function preserves the caller's random state, including its absence.
Directed, unnamed, looped and parallel-edge graphs are rejected. Repeated
fixtures should already be aggregated into a single played edge by the normal
network builder.

Implementation references: [igraph betweenness](https://r.igraph.org/reference/betweenness.html)
defines the shortest-path measure and the distance interpretation of weights;
[igraph components](https://r.igraph.org/reference/components.html) defines the
connected-component sizes. Local tests use hand-checkable stars, paths,
disconnected and edgeless graphs, equivalent graph permutations and RNG checks.

# RQ3: directed triads and randomized fixture outcomes

`R/triads.R` supplies `analysis_triads(scope, matches, players, replicates = 1000L, seed = NULL)`. Call it with validated, cutoff-filtered matches from one edition, or all eligible matches for `scope = "combined"`. The function checks participant/outcome consistency and scope membership; it does not independently apply the study cutoff. Only players participating in those fixtures become graph vertices, including players appearing only in draws.

The return value has two tables:

- `summary`: one row per statistic, with the observed value, null mean/SD/2.5th and 97.5th percentiles, finite and undefined null counts, z-score where defined, empirical tail probabilities, two-sided p-value, status, cohort sizes, seed and repetition count.
- `simulations`: one row per repetition, with every simulated statistic and diagnostic win-arc/reciprocal-pair counts. This retains the evidence behind the reported null summaries.

The default seed is derived deterministically from the scope name. Fixture IDs are sorted before assigning random outcomes, so shuffling input rows does not change a seeded result. The caller's random state is restored, including when it was originally absent. Reproducibility still depends on the R/igraph versions and RNG kind recorded for the pipeline run.

## Observed statistics

Build the directed win graph with the project's existing rule: loser → winner, weighted by decisive series won. The census analyzes the binary presence of each directed arc, rather than its fixture-count weight. Repeated victories aggregate; opposite winners in different meetings create reciprocal arcs. Completed draws create no win arcs but retain their participants in the vertex set.

The [igraph triad census](https://r.igraph.org/reference/triad_census.html) classifies each induced three-player subgraph into one of its 16 directed states. All states are exported, including disconnected ones. `030T` is a transitive three-arc tournament and `030C` a directed three-cycle. Census counts sum to the number of three-player subsets. These are induced motifs, not counts of every possibly overlapping path embedded in a larger motif.

Directed transitivity is defined explicitly for this study. Let `A[i,j]` indicate a loser-to-winner arc. Count ordered paths `i → j → k` with all three players distinct; a path closes transitively when `i → k` also exists. The statistic is the fraction of these paths that close. A transitive tournament triangle has value 1; a directed three-cycle has value 0. Reciprocal two-player backtracks are excluded. The table also exports the denominator (`directed_two_paths`) and numerator (`closed_directed_two_paths`). With no qualifying paths, the ratio is missing and its status explains why.

This custom direction-sensitive statistic must not be confused with [igraph global transitivity](https://r.igraph.org/reference/transitivity.html), which ignores directions on directed input. It also differs from a weighted clustering coefficient.

## Conditional null model

For each of 1,000 repetitions, independently assign each observed decisive fixture's winner with probability 0.5 to either participant, then rebuild the aggregated win graph and recalculate the statistics. Every series gets its own random coin. Randomizing only unique opponent pairs would incorrectly prevent reciprocal outcomes from repeat meetings.

The model holds fixed the participating players, observed matchups, per-pair fixture multiplicities, edition/event membership and draws. It does not hold fixed individual win totals, aggregated win-arc count, degree or reciprocity. Simulation win-arc and reciprocal-pair diagnostics make these differences inspectable. Observed scores/provenance are never replaced by synthetic source records; hypothetical outcome tables are used only to construct simulated graphs.

This asks whether outcome direction on the observed schedule is unusual under equal-strength independent outcomes. It does not recreate tournament brackets, decide who advances, estimate player strength or correct the selective event sample. Conditioning on an observed knockout schedule is a substantial limitation: competitors' appearances and repeated opportunities were determined by actual results.

## Inference and interpretation

For `B` finite null values and observed value `t`, lower and upper empirical tails use `(1 + count(null <= t))/(B + 1)` and `(1 + count(null >= t))/(B + 1)`. The two-sided value is twice the smaller inclusive tail, capped at 1. The correction prevents zero p-values. Z-scores are descriptive and omitted for zero null variance. Null percentile bands describe simulation variation, not confidence intervals for a global player population.

Statuses identify graphs with fewer than three players, undefined observed directed closure, too few defined null values, zero null variance and ordinary computed comparisons. If some simulated graphs have no directed two-paths, their undefined closure ratios are excluded and counted explicitly; any ratio inference is conditional on the subset with a defined denominator. Review this missingness before interpreting it.

The 19 exported statistics are correlated, and their p-values are exploratory and unadjusted for multiple comparisons. Interpret the transitive/cyclic patterns with the actual graph sizes, repeated meetings, sparse cycles and knockout-stage sampling; do not turn an isolated small p-value into a claim about all competitive FIFA/EA FC players.

Run the meaningful checks with `Rscript tests/test_triads.R`. They include known directed motifs, analytically expected cycle frequency under the fair triangle null, repeated-fixture reciprocity, draw-only participants, undefined ratios, reproducibility and preservation of the caller's RNG.

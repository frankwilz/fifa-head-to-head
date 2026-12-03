# RQ2: communities and attribute assortativity

`community_analysis()` in `R/communities.R` runs once per analysed scope (the
pooled cohort and each edition) on the same validated fixtures as RQ1 and RQ4.
Results are in `results/communities/` and `results/figures/communities.png`;
the generated discussion is the RQ2 section of `reports/analysis-notes.md`.

## Communities

- **Detection:** Louvain (`igraph::cluster_louvain`) on the undirected played
  network, weighted by fixtures, with the fixed seed in `analysis_communities()`.
  Communities are numbered by size, ties broken by the smallest player ID, so
  labels are stable across runs. Edgeless scopes put each player alone and
  leave modularity undefined.
- **Null model:** sparse graphs and trees are highly modular even at random, so
  modularity is compared with 200 degree-preserving rewirings of each played
  graph (`igraph::rewire` with `keeping_degseq`, 10 swaps per edge). Rewiring
  drops edge attributes, so the observed fixture weights are reassigned to the
  rewired edges in random order: each null graph keeps every player's number of
  distinct opponents and the observed set of edge weights. Each null graph is
  re-clustered with Louvain. `p_upper` is (1 + rewirings at least as modular) /
  (1 + rewirings). Scopes with fewer than 4 players or 3 edges report
  `too_small_for_rewiring`.
- **Profiles:** for each community, `internal_fixtures` have both players inside
  it and `boundary_fixtures` cross its edge. `dominant_event_share` is the share
  of internal fixtures from its most common event; the scope summary weights it
  by internal fixtures (`dominant_event_share_within`). High values mean the
  communities mostly reproduce the collected events.

## Attributes

| Attribute | Level | Source | Used for |
| --- | --- | --- | --- |
| `country` | fixed per player | sourced profile country code (nationality proxy) | assortativity, community comparison |
| `competitive_region` | per fixture, per scheme | competitive-metadata participant table (#20) | assortativity; community comparison only when consistent within the scope |
| `platform` | per fixture | event/match platform | community comparison only |

- Country is never used as a competitive region, and missing regions are never
  filled from country.
- Regions are compared only within one coding scheme. A fixture with regions
  under two schemes is counted in `scheme_mismatch_excluded`.
- Platform assortativity is not reported: both players in a fixture share its
  platform, so the coefficient would be 1 whenever it is defined.
- Community comparisons need one value per player per scope. Region and
  platform enter them only when every one of the player's fixtures in that
  scope agrees (player-scope status `consistent_observed_matches`); mixed,
  partially unknown and unsourced values are excluded, and `players_with_attribute`
  reports the matched sample.

## Statistics

- **Assortativity:** Newman's nominal coefficient over comparable fixtures (both
  labels known under one scheme). Each fixture adds one unit to the symmetric
  mixing matrix, so with labels fixed per player it equals the coefficient on
  the fixture-weighted played graph. `within_fraction` is the observed share of
  same-label fixtures and `expected_within_fraction` the share expected from the
  label mix alone. At least 10 comparable fixtures are required.
  For player-level labels (country), 999 permutations shuffle labels among the
  scope's labelled players, which keeps the comparable fixtures fixed.
  Event-time region labels can differ across a player's fixtures, so no
  player-level permutation exists and `p_upper` stays empty.
- **Community agreement:** adjusted Rand index (0 = chance agreement) and
  normalised mutual information between communities and the attribute among
  labelled players, with at least 10 such players, two categories and two
  communities. NMI is inflated when there are many small groups, so a 999-draw
  permutation test of the ARI guards against chance.
- All p-values are exploratory and unadjusted for the many scopes and
  attributes tested.

## Statuses

| Status | Meaning |
| --- | --- |
| `computed` | statistic reported |
| `unavailable_no_known_attribute` | no player in the scope has the attribute |
| `no_comparable_fixtures` | labels exist, but no fixture has both under one scheme |
| `insufficient_fixtures` / `insufficient_players` | below the minimum sample |
| `single_category` / `single_community` | agreement or assortativity is undefined |

All randomized steps use per-scope seeds derived from `project_config$seed`
(`analysis_scope_seed()`), and each restores the caller's RNG state.
`settings.csv` records the seed, replicate and permutation counts, and the
minimum sample sizes.

## Interpretation limits

Communities and mixing depend on which events were collected and on their
formats. FIFA21 domestic league fixtures are over half of the cohort, edition
networks have 3-40 players, and every edition except FIFA21 is a knockout
bracket (a forest of trees). Louvain returns one
partition at one resolution. Communities that coincide with events or platform
divisions describe the collected schedule, not the structure of the
professional scene.

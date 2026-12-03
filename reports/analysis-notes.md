# Competitive FIFA analysis notes

Historical fixture/earnings cutoff: **2026-11-06** (America/Vancouver). Generated analysis notes; the frozen November 6 submission manuscript is stored separately.

## Results and current status

The R workflow validates 131 source-backed head-to-head fixtures involving 82 players across 9 of 9 proposed editions. Input: checked-in public cohort. Official world, continental and domestic events are represented. All editions having observations does not imply complete historical coverage.

Within the observed combined network, **Shellzz** has the largest weighted PageRank. This is a sample-dependent ranking, affected by event selection, bracket progression and unequal coverage across editions; it cannot establish the strongest professional globally.

RQ1's combined comparison with provider-recorded career earnings now computes: **Spearman rho = 0.3379**, using **48 matched players**. Provider totals are incomplete observations, not verified complete actual career earnings. The per-edition comparison statuses are reported below.

## Availability and data quality

| feature | status | evidence |
| --- | --- | --- |
| edition_observations | available | 9/9 editions represented; not complete populations |
| career_earnings_comparison | available | 48 matched players; provider-recorded totals |
| edition_earnings_comparisons | available | 9/9 edition comparisons have >=3 nonconstant matched pairs |
| event_scope_sensitivity | available | 53 world/major and 78 domestic fixtures; research classification |
| country_attributes | partial | 50/82 active players with sourced country codes |
| exact_match_dates | partial | 97/131 exact days; remaining event-end bounds preserved |
| full_historical_corpus | partial | Selective official-event cohort; all editions represented does not imply complete coverage |
| LPDB_live_collection | requires_approved_access | Offline approved-export path and earnings normalization work; no Liquipedia credential supplied |
| tournament_placement_benchmark | partial | 7/10 events have >=3 nonconstant matched pairs; 102 matched player-event pairs (11 stated placements) |
| cross_region_win_rates | partial | 13/131 fixtures with comparable sourced event-time regions for both players (same scheme); 10 decisive cross-region fixtures; win rates need 5 per region or pair within one scheme |
| bounded_cohort_audit | available | 10 observed events; bounded cohort and decision registers exported |
| event_time_competitive_regions | partial | 33/262 participant-fixture regions; 13 fixtures have compatible qualifying-region evidence; schemes remain separate |
| event_time_platforms | available | 262/262 participant-fixture platforms; 6 use explicitly labeled indexed secondary evidence |
| regional_comparison_input | available_subset | 13/131 fixtures usable by scheme; 10 cross-region fixtures; see match-pairs.csv and pair-coverage.csv |
| RQ3_triad_simulations | available | 10 scopes; 1000 seeded fixture-outcome simulations each |
| RQ5_player_removal | available | 10 scopes; static degree/betweenness and 100 random orders each |

| game_edition | matches |
| --- | --- |
| FIFA18 | 2 |
| FIFA19 | 2 |
| FIFA20 | 7 |
| FIFA21 | 71 |
| FIFA22 | 5 |
| FIFA23 | 3 |
| FC24 | 7 |
| FC25 | 11 |
| FC26 | 23 |

The input includes 48 career and 222 edition earnings snapshots. Of the combined network's 82 players, 48 have matched career measurements. Unlisted player/game observations remain missing, never zero. 34 fixtures retain unknown exact match days and use sourced event-end bounds only for cutoff eligibility.

Validation recorded 0 errors, 0 exclusion notices and 35 uncertainty warnings. Counts refer to notices rather than necessarily distinct rows. Clean CSVs preserve IDs and sources; results/quality-issues.csv records the notices.

The earnings estimand is now explicitly the amount the provider reports at retrieval. Earlier exclusions treated incomplete profiles as unusable for any comparison. That was unnecessarily restrictive for a comparison with provider-recorded totals. The revised analysis does not claim that missing tournaments have been repaired, add known prizes onto potentially overlapping totals, or backdate November 6 observations into the November 4 snapshot. See docs/earnings-provenance.md for retrieval evidence, aliases and identity exclusions.

## Network construction and descriptive metrics

One completed source-listed 1v1 bracket fixture or series contributes one played-edge unit; historical multi-leg ties count once as aggregate series. A decisive fixture creates a loser-to-winner edge. Repeated opponents accumulate edge weight. Completed draws enter the played network only. Penalty winners are explicit; shootout scores are not goal totals. Only participating players enter a scope. Combined and edition networks are exported as GraphML and edge CSVs.

| scope | nodes | matches | win_edges | played_edges | density_played | mean_degree_played | components_played | giant_component_fraction |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| combined | 82 | 131 | 126 | 124 | 0.0373 | 3.0244 | 1 | 1.0000 |
| FC24 | 8 | 7 | 7 | 7 | 0.2500 | 1.7500 | 1 | 1.0000 |
| FC25 | 12 | 11 | 11 | 11 | 0.1667 | 1.8333 | 1 | 1.0000 |
| FC26 | 24 | 23 | 23 | 23 | 0.0833 | 1.9167 | 1 | 1.0000 |
| FIFA18 | 3 | 2 | 2 | 2 | 0.6667 | 1.3333 | 1 | 1.0000 |
| FIFA19 | 3 | 2 | 2 | 2 | 0.6667 | 1.3333 | 1 | 1.0000 |
| FIFA20 | 8 | 7 | 7 | 7 | 0.2500 | 1.7500 | 1 | 1.0000 |
| FIFA21 | 40 | 71 | 67 | 65 | 0.0833 | 3.2500 | 1 | 1.0000 |
| FIFA22 | 7 | 5 | 5 | 5 | 0.2381 | 1.4286 | 2 | 0.5714 |
| FIFA23 | 4 | 3 | 3 | 3 | 0.5000 | 1.5000 | 1 | 1.0000 |

In-degree counts distinct opponents beaten, incoming strength counts won fixtures, played degree counts distinct opponents, and played strength counts fixtures. Low degree can reflect knockout format and omitted stages; it does not alone demonstrate regional isolation.

## RQ1: rankings and recorded earnings

Weighted PageRank uses damping 0.85. Average ranks handle ties after scores are rounded to 12 significant digits for ranking/correlation only; raw PageRank is retained. Negative rank gaps indicate a better PageRank position than the comparison rank. Earnings rank gaps use the identical matched player subset. Combined graphs use career totals; edition graphs use only the corresponding game's reported totals. Each snapshot must be dated no later than the cutoff.

| handle | pagerank_rank | pagerank | wins | losses | opponents |
| --- | --- | --- | --- | --- | --- |
| Shellzz | 1 | 0.0975 | 6 | 0 | 6 |
| RvPLegend10 | 2 | 0.0799 | 5 | 0 | 5 |
| Nassada | 3 | 0.0528 | 2 | 1 | 3 |
| Vejrgang | 4 | 0.0499 | 5 | 1 | 6 |
| Ollelito | 5 | 0.0462 | 5 | 1 | 6 |
| Mhaywxrd | 6 | 0.0418 | 4 | 1 | 5 |
| Tom Leese | 7 | 0.0312 | 6 | 1 | 6 |
| ManuBachoore | 8 | 0.0307 | 5 | 1 | 6 |
| MarcMarleyyy | 9 | 0.0265 | 6 | 3 | 7 |
| Diogo Mendes | 10 | 0.0205 | 4 | 1 | 5 |

| scope | comparison | n_complete | spearman_rho | status |
| --- | --- | --- | --- | --- |
| combined | pagerank_vs_wins | 82 | 0.9688 | computed |
| combined | pagerank_vs_earnings | 48 | 0.3379 | computed |
| FC24 | pagerank_vs_wins | 8 | 1.0000 | computed |
| FC24 | pagerank_vs_earnings | 7 | 0.4335 | computed |
| FC25 | pagerank_vs_wins | 12 | 0.9920 | computed |
| FC25 | pagerank_vs_earnings | 11 | -0.1151 | computed |
| FC26 | pagerank_vs_wins | 24 | 0.9795 | computed |
| FC26 | pagerank_vs_earnings | 4 | -0.3162 | computed |
| FIFA18 | pagerank_vs_wins | 3 | 1.0000 | computed |
| FIFA18 | pagerank_vs_earnings | 3 | 0.8660 | computed |
| FIFA19 | pagerank_vs_wins | 3 | 1.0000 | computed |
| FIFA19 | pagerank_vs_earnings | 3 | 0.8660 | computed |
| FIFA20 | pagerank_vs_wins | 8 | 1.0000 | computed |
| FIFA20 | pagerank_vs_earnings | 4 | 0.7379 | computed |
| FIFA21 | pagerank_vs_wins | 40 | 0.9728 | computed |
| FIFA21 | pagerank_vs_earnings | 10 | 0.5030 | computed |
| FIFA22 | pagerank_vs_wins | 7 | 0.8807 | computed |
| FIFA22 | pagerank_vs_earnings | 6 | 0.4638 | computed |
| FIFA23 | pagerank_vs_wins | 4 | 1.0000 | computed |
| FIFA23 | pagerank_vs_earnings | 4 | 0.6325 | computed |

Largest absolute differences between PageRank and provider-recorded career-earnings ranks (within the matched subset):

| handle | earnings_usd | pagerank_rank_earnings_subset | earnings_rank | pagerank_minus_earnings_rank |
| --- | --- | --- | --- | --- |
| PHzin | 635235.02 | 41.5 | 6 | 35.5 |
| RvPLegend10 | 89762.63 | 2.0 | 35 | -33.0 |
| Neat | 408545.17 | 41.5 | 9 | 32.5 |
| Gorilla | 404021.96 | 41.5 | 11 | 30.5 |
| Brice | 34765.66 | 13.0 | 42 | -29.0 |
| Obrun2002 | 310295.46 | 41.5 | 16 | 25.5 |
| Shellzz | 150258.94 | 1.0 | 26 | -25.0 |
| Diogo Mendes | 129640.49 | 7.0 | 29 | -22.0 |
| Umut | 756907.63 | 25.0 | 3 | 22.0 |
| Samugamer | 2000.00 | 27.0 | 48 | -21.0 |

Career totals may include games or competition formats absent from this 1v1 network. Provider pages omit known tournaments, and players with recorded earnings are not a random subset. Edition totals are separate measurements and absent game rows are not inferred as zero. Correlations describe the observed data; no causal interpretation or statistical-significance claim is made.

## RQ1: tournament placements

Each event is compared only with its own network: PageRank is recomputed from that event's matches, so pooled career or edition PageRank is never set against one event's finish. Placements are sourced ranges; a tied group shares the range midpoint (four quarterfinal losers, 5-8, all take 6.5, the average rank of those places). Spearman correlations use the PageRank tie score against the negative placement midpoint, so **positive rho means higher event PageRank goes with a better finish**. `stated_placement` rows come from a source that states the place; `elimination_round` rows apply a documented bracket convention to the round the source shows. Both bases are reported together and stated-only separately.

Status: Per-event comparisons computed for 7 of 10 events using all placement bases and 0 using stated placements only; 102 matched player-event pairs (11 stated). Positive rho means higher event PageRank goes with a better finish.

| scope | comparison | event_nodes | event_matches | placement_rows | n_complete | spearman_rho | status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| fc24_world_championship | pagerank_vs_placement_all_bases | 8 | 7 | 9 | 8 | 1.0000 | computed |
| fc24_world_championship | pagerank_vs_placement_stated_only | 8 | 7 | 9 | 1 | unavailable | insufficient_complete_pairs |
| fc25_world_championship | pagerank_vs_placement_all_bases | 12 | 11 | 12 | 12 | 0.9052 | computed |
| fc25_world_championship | pagerank_vs_placement_stated_only | 12 | 11 | 12 | 1 | unavailable | insufficient_complete_pairs |
| fc26_world_championship | pagerank_vs_placement_all_bases | 24 | 23 | 24 | 24 | 0.9452 | computed |
| fc26_world_championship | pagerank_vs_placement_stated_only | 24 | 23 | 24 | 1 | unavailable | insufficient_complete_pairs |
| fifa18_world_championship | pagerank_vs_placement_all_bases | 3 | 2 | 3 | 3 | 0.8660 | computed |
| fifa18_world_championship | pagerank_vs_placement_stated_only | 3 | 2 | 3 | 1 | unavailable | insufficient_complete_pairs |
| fifa19_world_championship | pagerank_vs_placement_all_bases | 3 | 2 | 3 | 3 | 0.8660 | computed |
| fifa19_world_championship | pagerank_vs_placement_stated_only | 3 | 2 | 3 | 2 | unavailable | insufficient_complete_pairs |
| fifa20_epremier_league | pagerank_vs_placement_all_bases | 8 | 7 | 8 | 8 | 1.0000 | computed |
| fifa20_epremier_league | pagerank_vs_placement_stated_only | 8 | 7 | 8 | 1 | unavailable | insufficient_complete_pairs |
| fifa21_epremier_league | pagerank_vs_placement_all_bases | 40 | 71 | 40 | 40 | 0.8632 | computed |
| fifa21_epremier_league | pagerank_vs_placement_stated_only | 40 | 71 | 40 | 1 | unavailable | insufficient_complete_pairs |
| fifa22_echampions_league | pagerank_vs_placement_all_bases | 3 | 2 | 3 | 2 | unavailable | insufficient_complete_pairs |
| fifa22_echampions_league | pagerank_vs_placement_stated_only | 3 | 2 | 3 | 1 | unavailable | insufficient_complete_pairs |
| fifa22_world_championship | pagerank_vs_placement_all_bases | 5 | 3 | 1 | 1 | unavailable | insufficient_complete_pairs |
| fifa22_world_championship | pagerank_vs_placement_stated_only | 5 | 3 | 1 | 1 | unavailable | insufficient_complete_pairs |
| fifa23_world_championship | pagerank_vs_placement_all_bases | 4 | 3 | 1 | 1 | unavailable | insufficient_complete_pairs |
| fifa23_world_championship | pagerank_vs_placement_stated_only | 4 | 3 | 1 | 1 | unavailable | insufficient_complete_pairs |

Per-player rows, including players with no placement record and placed players absent from the observed event network, are in results/placement-benchmark/comparison.csv; coverage counts are in coverage.csv. Missing placements stay missing.

Limitations: events contribute 2-71 observed fixtures (median 5), and 13 of 20 comparisons report a status rather than a statistic. In knockout-only event networks PageRank largely counts rounds won, and elimination-round placements are a function of those same matches, so agreement there is close to tautological; the stated-only comparison and events with group-stage matches are the more informative checks. Several events are observed only from later rounds, so earlier finishers appear as placed but outside the event network. Ranges create ties and reduce information. No significance tests are claimed, and agreement with placements does not validate PageRank as a measure of global player strength.

![Event PageRank and tournament placement](../results/figures/pagerank-vs-placement.png)

## RQ4: bridge players and cross-region win rates

Betweenness is computed on the undirected played network with **unweighted shortest paths**: every played edge has length 1. Fixture counts measure how strongly two players are connected, so they are not used as distances (that would make frequent opponents look far apart). Normalised betweenness divides by (n - 1)(n - 2)/2, the number of player pairs that exclude the player, with n counting every player in the scope; pairs in different components have no path and contribute zero. RQ5 (#18) uses the same convention. A **bridge player** is an articulation point, whose removal splits their component; `players_separated` counts players who would lose their path to the largest remaining piece. Ties share average ranks after rounding to 12 significant digits and are listed by player_id.

| scope | nodes | played_edges | components | giant_component_nodes | players_positive_betweenness | articulation_points | max_betweenness_normalized | status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| combined | 82 | 124 | 1 | 82 | 60 | 13 | 0.5877 | computed |
| FC24 | 8 | 7 | 1 | 8 | 4 | 4 | 0.6667 | computed |
| FC25 | 12 | 11 | 1 | 12 | 6 | 6 | 0.7091 | computed |
| FC26 | 24 | 23 | 1 | 24 | 14 | 14 | 0.6680 | computed |
| FIFA18 | 3 | 2 | 1 | 3 | 1 | 1 | 1.0000 | computed |
| FIFA19 | 3 | 2 | 1 | 3 | 1 | 1 | 1.0000 | computed |
| FIFA20 | 8 | 7 | 1 | 8 | 4 | 4 | 0.6667 | computed |
| FIFA21 | 40 | 65 | 1 | 40 | 34 | 2 | 0.5994 | computed |
| FIFA22 | 7 | 5 | 2 | 4 | 2 | 2 | 0.2000 | computed |
| FIFA23 | 4 | 3 | 1 | 4 | 2 | 2 | 0.6667 | computed |

Leading bridge players in the combined network (13 of 82 players are articulation points):

| handle | betweenness_rank | betweenness_normalized | opponents | articulation_point | players_separated |
| --- | --- | --- | --- | --- | --- |
| Tekkz | 1 | 0.5877 | 8 | TRUE | 39 |
| nicolas99fc | 2 | 0.3869 | 7 | TRUE | 2 |
| MarcMarleyyy | 3 | 0.3784 | 7 | TRUE | 1 |
| Shellzz | 4 | 0.2106 | 6 | FALSE | 0 |
| ManuBachoore | 5 | 0.1666 | 6 | TRUE | 1 |
| Dragon | 6 | 0.1639 | 5 | FALSE | 0 |
| GuiBarros | 7 | 0.1470 | 2 | FALSE | 0 |
| Vejrgang | 8 | 0.1295 | 6 | FALSE | 0 |
| Ollelito | 9 | 0.1205 | 6 | FALSE | 0 |
| Diogo Mendes | 10 | 0.1105 | 5 | FALSE | 0 |

**Tekkz** has the highest betweenness in the combined network. Interpretation is limited by sampling: the network is mostly knockout brackets from a few events, so players who reach late rounds of several events (or who appear in two editions' events) connect otherwise separate brackets almost by construction. 7 of 9 edition networks are trees (one connected component with n - 1 played edges), as single-elimination brackets are; in a tree every player with more than one distinct opponent is an articulation point, so articulation status there mostly records bracket progression. High betweenness here means a player links the observed events; it does not establish that the player bridges real competitive communities. Removing Tekkz would cut 39 players off from the rest of the observed network, which reflects which events have been collected rather than a measured bridging skill.

**Cross-region win rates.** 10 decisive cross-region fixtures have comparable sourced regions for both players (3 coding schemes, kept separate); 1 region win rate(s) and 0 region-pair win rate(s) reach the minimum of 5. 118 of 131 fixtures are excluded for an unknown region. These are small, selected samples, not estimates of regional strength. The unit is one fixture (series/tie); win rates use decisive fixtures only, with draws counted separately, and need at least 5 decisive fixtures per region or pair. A fixture is compared only when both players' regions use the same coding scheme; pairs and per-region records are kept separate by scheme, so equal labels from different schemes are never pooled. Coverage by scope is in results/bridges/cross-region-coverage.csv; pairs and records in cross-region-pairs.csv and cross-region-records.csv.

Per-player betweenness for every scope is in results/bridges/betweenness.csv; scope summaries and statuses in summary.csv and status.csv.

![Bridge players](../results/figures/bridge-players.png)

![Cross-region win rates](../results/figures/cross-region-win-rates.png)

## Event-scope sensitivity and random reference graphs

Event-scope sensitivity: World/major subset exported with common-player rank comparisons (53 of 131 fixtures retained).

`research_event_scope_v1` classifies world championships as world, the international eChampions League as major, and domestic ePremier League events as regional. These are research categories, not official or Liquipedia tier labels. The world/major subset, full-sample comparison ranks and correlations are exported under results/major-tier-sensitivity/. Rank changes are calculated on the same shared players, so simply removing players does not mechanically improve everyone else's comparison rank. Since domestic records are concentrated in FIFA20/21, this sensitivity also changes edition coverage; it cannot isolate a pure tournament-tier effect. Small cups and open qualifiers remain underrepresented.

For each scope, 100 seeded undirected G(n,m) graphs retain the observed player and played-edge counts. Density and mean degree match by construction, so comparison uses giant-component fraction and global transitivity. Simulation 2.5%–97.5% intervals are null-model reference ranges, not population confidence intervals. Undefined transitivity is retained as undefined, with finite replicate counts exported.

| scope | observed_giant_fraction | random_giant_mean | random_giant_q025 | random_giant_q975 | observed_transitivity | random_transitivity_mean |
| --- | --- | --- | --- | --- | --- | --- |
| combined | 1.0000 | 0.9479 | 0.9024 | 0.9878 | 0.1484 | 0.0361 |
| FC24 | 1.0000 | 0.8638 | 0.6250 | 1.0000 | 0.0000 | 0.1625 |
| FC25 | 1.0000 | 0.8192 | 0.5833 | 0.9604 | 0.0000 | 0.1524 |
| FC26 | 1.0000 | 0.7904 | 0.6250 | 0.9167 | 0.0000 | 0.0605 |
| FIFA18 | 1.0000 | 1.0000 | 1.0000 | 1.0000 | 0.0000 | 0.0000 |
| FIFA19 | 1.0000 | 1.0000 | 1.0000 | 1.0000 | 0.0000 | 0.0000 |
| FIFA20 | 1.0000 | 0.8538 | 0.6250 | 1.0000 | 0.0000 | 0.1725 |
| FIFA21 | 1.0000 | 0.9638 | 0.9000 | 1.0000 | 0.2601 | 0.0820 |
| FIFA22 | 0.5714 | 0.7414 | 0.4964 | 0.8571 | 0.0000 | 0.1370 |
| FIFA23 | 1.0000 | 0.9400 | 0.7500 | 1.0000 | 0.0000 | 0.2400 |

## Figures and reproducibility

Run `Rscript scripts/run_pipeline.R` from the repository root and `Rscript scripts/test.R` for checks. The default run is offline. API cache normalization is executable through scripts/normalize_earnings.R; live earnings requests still require a local key. Approved Liquipedia exports can use the canonical CSV path. results/run-manifest.csv records the cutoff, input hashes and dependency versions; results/session-info.txt records the R environment.

![Leading PageRank scores](../results/figures/pagerank-top10.png)

![PageRank and recorded career earnings](../results/figures/pagerank-vs-earnings.png)

![Observed played network](../results/figures/played-network.png)

![Opponent-degree distribution](../results/figures/degree-distribution.png)

## December 1 analysis: cohort and event-time metadata

Historical fixture/earnings cutoff is 2026-11-06; metadata was reviewed retrospectively through 2026-12-01. Retrieval dates and event-validity dates are separate. This run does not change the frozen mid-project manuscript.

The retained event cohort and alias/identity decisions are audited in `results/cohort-audit/` and `docs/cohort-audit.md`. Coverage is bounded and is not a census of competitive play. Candidate duplicate flags require source-level review rather than automatic deletion.

| scope | participants | known | unknown | distinct_values | distinct_schemes | status |
| --- | --- | --- | --- | --- | --- | --- |
| combined | 262 | 33 | 229 | 8 | 3 | mixed_region_schemes |
| FC24 | 14 | 6 | 8 | 4 | 1 | partial |
| FC25 | 22 | 14 | 8 | 4 | 1 | partial |
| FC26 | 46 | 0 | 46 | 0 | 0 | unavailable |
| FIFA18 | 4 | 0 | 4 | 0 | 0 | unavailable |
| FIFA19 | 4 | 0 | 4 | 0 | 0 | unavailable |
| FIFA20 | 14 | 0 | 14 | 0 | 0 | unavailable |
| FIFA21 | 142 | 0 | 142 | 0 | 0 | unavailable |
| FIFA22 | 10 | 10 | 0 | 3 | 1 | complete_observed_cohort |
| FIFA23 | 6 | 3 | 3 | 2 | 1 | partial |

Competitive region denotes the relevant season's evidenced qualifying/registered division, not nationality, present residence or the domestic league that awarded a final seat. Direct season classifications and same-season-rule inferences are labeled separately. Broad event eligibility is a different field and never fills a missing qualifying region. The FIFA23 platform uses an explicitly labeled search-indexed secondary event listing; other platform observations retain their own provenance.

| region_scheme | comparison_status | fixtures | within_region | cross_region |
| --- | --- | --- | --- | --- |
| ea_fcpro_registered_season_region_10_v1 | comparable_regions | 7 | 1 | 6 |
| ea_fgs22_registered_qualifier_region_v1 | comparable_regions | 5 | 2 | 3 |
| ea_fgs23_season_qualifying_region_v1 | comparable_regions | 1 | 0 | 1 |
| unknown | unknown_region | 118 | unavailable | unavailable |

Oriented match pairs, method flags, participant records and conservative player-scope attributes are exported in `results/competitive-metadata/`. Pair eligibility requires two known regions under the same scheme. Keep historical schemes separate and report the included subset; pooled attributes with mixed or partially unknown histories remain unavailable. These are inputs to RQ2/RQ4, not computed win rates or assortativity. See `docs/competitive-metadata.md` and `docs/metadata-evidence.md`.

## RQ3: triads under randomized fixture outcomes

Each of the 10 combined/edition scopes uses 1000 seeded simulations. Each decisive observed series gets an independent fair winner; the opponent schedule, repeated meetings and draw-only participation stay fixed. Win arcs are rebuilt loser → winner and then aggregated. Induced directed triads use binary arc presence, retaining reciprocal arcs.

Directed transitivity is the fraction of ordered, distinct-vertex paths i → j → k that also have i → k; it is undefined without a two-path. This differs from undirected clustering. Null ranges are descriptive simulation reference ranges. Two-sided empirical p-values use corrected tail counts; undefined null values and zero variance have explicit statuses. These are exploratory, unadjusted comparisons across correlated statistics, not evidence about a globally sampled player population.

| statistic | observed | null_mean | null_q025 | null_q975 | null_finite_replicates | p_two_sided | status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| triad_030T | 17.0000 | 12.7730 | 9.0000 | 16.0000 | 1000 | 0.038 | computed |
| triad_030C | 0.0000 | 4.2450 | 1.0000 | 8.0000 | 1000 | 0.020 | computed |
| directed_transitivity | 0.1038 | 0.0745 | 0.0521 | 0.0968 | 1000 | 0.014 | computed |

The complete 16-type census, path statistics, finite replicate counts and raw simulation draws are in `results/triads/`. Knockout sampling limits the interpretation: holding its schedule fixed does not remove the bracket-selection process. Method and checks: `docs/triads.md`.

![Observed triangle patterns and directed closure](../results/figures/triads-observed-vs-null.png)

## RQ5: player-removal robustness

Static degree and static unweighted-betweenness orders are compared with 100 seeded random player orders per scope. Targets are ranked once; betweenness is not recomputed after deletion. Fixture frequencies are strengths, not path distances, so shortest paths are unweighted. Stable IDs break ties.

Every curve includes zero removals and the empty graph. Largest-component size is divided by the original cohort size. AUC is the trapezoidal area over the fraction removed; larger values mean connectivity persists longer under that particular removal strategy. Random quantiles describe variation across orders, not population confidence intervals.

| strategy | nodes | replicates | auc_mean | auc_q025 | auc_q975 |
| --- | --- | --- | --- | --- | --- |
| degree | 82 | 1 | 0.1095 | 0.1095 | 0.1095 |
| betweenness | 82 | 1 | 0.1154 | 0.1154 | 0.1154 |
| random | 82 | 100 | 0.3098 | 0.2047 | 0.4034 |

Full scope curves, AUC summaries, removal audits and raw trajectories are in `results/robustness/`; method and checks are in `docs/robustness.md`. Central-player removal is a structural experiment on this observed opponent network, not a forecast of tournament outcomes.

![Connectivity under player removal](../results/figures/robustness-removal.png)

## Remaining work

The cohort audit, event-time metadata handoff, RQ3 triad simulations and RQ5 removal experiments run in the pipeline. Regional coverage is partial; use the explicitly compatible fixture subsets and retain historical schemes separately. A country flag is not proof of a qualifying region. Tournament-placement availability and limitations are recorded above. The merged RQ4 bridge framework reports its own minimum-sample and mixed-scheme statuses; RQ2 pipeline/assortativity integration remains a separate teammate task. Broader collection and approved bulk access remain external work for global coverage, not prerequisites for reproducing this cohort.

The frozen November 6 manuscript describes that earlier evidence snapshot. Current analysis notes include December 1 follow-up work; the project timeline records the distinction. Report/video preparation and the December 3 presentation remain separate deliverables. No submission or access application was sent.

## Sources

Match evidence: data/raw/sources.csv, data/raw/match_sources_expansion.csv and docs/match-expansion.md. Earnings snapshots and identity decisions: data/raw/earnings_sources.csv and docs/earnings-provenance.md. Event classifications and platform sources: data/raw/tournaments.csv. These registers link the official competition reports and provider profiles used by each record.

Methods and access documentation: [igraph PageRank](https://r.igraph.org/reference/page_rank.html), [Esports Earnings API](https://www.esportsearnings.com/apidocs), [Liquipedia API](https://liquipedia.net/api) and [API terms](https://liquipedia.net/api-terms-of-use).

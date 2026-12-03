# Who Really Beats Whom

A reproducible R project for the head-to-head network of competitive FIFA / EA Sports FC players. The frozen progress report records the **November 6, 2026** snapshot. The **December 1 analysis update** adds a cohort audit, conservative event-time metadata, directed-triad simulations (RQ3) and player-removal experiments (RQ5).

**Current evidence:** 131 source-backed series and 82 players across all 9 editions, including two newly sourced FIFA22 series. November 6 provider-recorded earnings support RQ1 comparisons, and 53 world/major versus 78 domestic fixtures support sensitivity analysis. Sampling, earnings and competitive-region coverage remain incomplete. See [the cohort audit](docs/cohort-audit.md), [metadata limits](docs/competitive-metadata.md), [coverage](docs/data-coverage.md) and [availability](results/availability.csv).

## Run it

From this repository's root, with R 4.4 or later:

```sh
Rscript scripts/setup.R
Rscript scripts/test.R
Rscript scripts/run_pipeline.R
```

The analysis uses base R and igraph; jsonlite supports the prepared earnings API client. The checked-in cohort runs offline. The environment used for the saved results is recorded in [the run manifest](results/run-manifest.csv) and [session information](results/session-info.txt). `setup.R` installs missing dependencies from CRAN; it does not pin or downgrade installed versions.

Read the [mid-project report](reports/mid-project-report.md), [metrics](results/metrics.csv), [rankings](results/rankings.csv), and [correlation availability](results/correlations.csv). Figures are under `results/figures/`; GraphML and edge lists are under `results/graphs/`.

![PageRank in the observed cohort](results/figures/pagerank-top10.png)

## What is implemented

- CSV validation with provenance, stable IDs, score/decision checks, duplicate rejection, explicit date precision, and a cutoff. Invalid data stops analysis after a quality report is written.
- Weighted directed win networks (loser → winner), undirected played networks, pooled and edition scopes, descriptive metrics and degree distributions. Completed draws enter the played network only.
- Weighted PageRank, wins and correctly scoped earnings rank comparisons, with explicit missing-data statuses and ties handled consistently.
- Seeded G(n,m) reference networks and an executed world/major-versus-domestic sensitivity run, using documented research event-scope categories.
- Directed induced triads and explicitly directed two-path closure against 1,000 seeded, fair-outcome simulations per scope; repeats and draw-only participants are preserved. [Method](docs/triads.md), [results](results/triads/summary.csv).
- Seeded Louvain communities per scope against 200 degree-preserving rewirings, country and event-time region assortativity, and community agreement with country, region and platform, with explicit sample-size statuses. [Method](docs/communities.md), [results](results/communities/summary.csv).
- Bridge players by normalized betweenness and articulation points, and cross-region win rates from sourced event-time regions, kept separate by coding scheme. [Results](results/bridges/summary.csv).
- Static degree/betweenness removal and 100 seeded random orders per scope, with original-cohort component normalization, uncertainty ranges, AUC and removal audits. [Method](docs/robustness.md), [results](results/robustness/summary.csv).
- A bounded event/identity audit and event-time participant metadata handoff with explicit missing/conflict/scheme statuses. These do not infer qualifying regions from nationality.
- Attributed public records and a generated mid-project report. Test fixtures are separate from empirical data.
- Cached, throttled Esports Earnings API preparation with a no-network dry run and tested cache-to-CSV normalization. Approved Liquipedia export ingestion is documented; no unsupported LPDB endpoint is invented.

## Add data

Review [the data dictionary](docs/data-dictionary.md) and [API access instructions](docs/api-access.md). Create local `data/input/matches.csv`, `players.csv`, and `earnings.csv` using the headers in `data/examples/`, then run:

```sh
Rscript scripts/run_pipeline.R --input-dir=data/input
```

Custom-input outputs default to ignored `data/input/analysis/`, preserving the public result snapshot. `--output-dir=DIR` overrides the base output directory. `--cutoff=YYYY-MM-DD` overrides the analysis cutoff. The canonical file named `earnings.csv` may contain only its header while earnings are unavailable. API JSON exports can now be normalized with `scripts/normalize_earnings.R` using reviewed identity and game maps; see the access instructions.

```sh
Rscript scripts/fetch_api.R
```

This prints the earnings request plan without reading credentials or accessing the network. Live calls require a reviewed local job file, a local environment key and `--live`. Never commit keys, private exports, or unreviewed raw API payloads. Do not request keys through repository issues.

## Structure and remaining work

| Location | Purpose |
| --- | --- |
| `R/` | Validation, network analysis, report/figure generation, API client |
| `scripts/` | Setup, pipeline, API fetch, and tests |
| `data/raw/` | Attributed, manually curated public records and source register |
| `data/clean/` | Validated CSVs generated from the public records |
| `data/examples/` | Empty canonical schema templates |
| `config/` | Cutoff, editions, major-tier definitions, example API jobs |
| `results/` | Saved tables, graphs, figures, and environment manifest |
| `reports/` | Final two-page progress report and generated analysis notes |
| `docs/` | Data dictionary, sources/coverage, access instructions, timeline |
| `tests/` | Meaningful validation, graph, ranking, and mocked API checks |

The [timeline](docs/timeline.md) distinguishes completed work from remaining dependencies. Frank's cohort audit, metadata handoff, RQ3 and RQ5 run together. Platform evidence covers all 262 participant records (six explicitly labeled secondary observations); qualifying regions cover 33 records and support 13 comparable fixtures across separately reported schemes. See [the evidence review](docs/metadata-evidence.md). The merged RQ1 placement benchmark runs from [sourced placements](docs/placement-provenance.md). The merged RQ4 framework now consumes the metadata and keeps its own sample/scheme requirements; RQ2 exports/assortativity and presentation production remain teammate work. The original plan targets final writing/video by December 2 and presentation December 3; verify the course's actual submission requirements separately.

Run the same three commands above to regenerate all outputs offline. Triad and robustness tables live in `results/triads/` and `results/robustness/`; final figures include `triads-observed-vs-null.png` and `robustness-removal.png`. The run manifest records simulation counts, seeds, metadata review date and input hashes. Historical fixture eligibility remains November 6; newly retrieved retrospective evidence is dated December 1 and is not backdated into the frozen report.

No code reuse license has been selected; see `LICENSE`. Any future Liquipedia educational-access application must satisfy its then-current open-source and attribution conditions before collection.

The submission manuscript in `reports/mid-project-report.md` is frozen to the November 6 evidence snapshot and follows the four-question, two-page assignment rubric. Pipeline runs write `reports/analysis-notes.md` so they do not overwrite the finalized manuscript. `reports/build_submission.py` creates an editable Word document using python-docx; render it to PDF for submission. The report retains sampling and earnings limitations.

The submission report includes clickable repository and evidence links plus compact versions of the saved played-network and earnings figures. Regenerate the combined panel with `Rscript reports/make_progress_figure.R` before rebuilding the Word document. Full-size figures remain under `results/figures/`.

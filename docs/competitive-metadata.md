# Event-time competitive metadata

This December 1 retrospective review supplies a conservative handoff for RQ2
and RQ4. Evidence retrieval dates are separate from event applicability and the
historical fixture/earnings cutoff. It does not overwrite static nationality,
player identities or the frozen November 6 manuscript.

## Evidence and limits

The current 131-series cohort has **262 participant-fixture records**. Platform
is supported for **256** records; the six FIFA23 participant records remain
unknown. Some platform provenance is inherited from the original fixture/event
register, whose retrieval dates are not copied into newly invented per-row dates.

New retrospective platform evidence includes:

- [UEFA's 2022 eChampions League explanation](https://www.uefa.com/uefachampionsleague/news/0275-1512a3146607-e8945a5fe630-1000--echampions-league-finals/): PlayStation 5 and European eligibility.
- [EA's official FC Pro 24 rules](https://www.ea.com/games/ea-sports-fc/fc-pro/ea-sports-fc-pro-24-offizielle-regeln): supported PS5 platform and live-event scope.
- Original FIFA 2018/2019 recaps, applied to individual semifinal/final IDs to distinguish console-specific semifinals from cross-console finals.
- [Atlanta United's 2022 World Cup report](https://www.atlutd.com/news/preview-how-to-watch-fifae-world-cup-denmark-ea-sports): PS5 for the Copenhagen event.

Region evidence is substantially weaker. UEFA supports **Europe as broad event
eligibility** for the two observed eChampions League series: four participant
records involving three players. This is labeled
`broad_event_eligibility_region`. It does **not** establish each player's
qualifying subregion. There is only one observed regional category, so these
records cannot support cross-region win rates or meaningful regional
assortativity. All other event-time regions remain unknown. Country flags,
represented clubs, residence eligibility and a region used in a different
qualifier are not substituted.

Issue #20 therefore retains an empirical dependency: comparable, sourced
event-time qualifying regions across at least two categories are still needed
for the regional parts of RQ2/RQ4. Graph-only analyses can proceed independently.

## Observation schema

`data/raw/competitive_metadata.csv` contains:

| Field | Meaning |
| --- | --- |
| `metadata_id` | Unique evidence record |
| `player_id` | Stable ID, or `*` for a rule applying to every event participant |
| `tournament_id`, `game_edition` | Exact event scope |
| `field`, `value` | `competitive_region` or `platform`; unknown values stay blank |
| `valid_from`, `valid_to` | Inclusive applicability interval, separate from retrieval |
| `source_url`, `context_source_url` | Primary evidence and optional supporting context |
| `retrieved_at` | Actual evidence review/retrieval date |
| `status`, `notes` | `verified`/`unknown` and an explicit rationale |
| `scheme` | Required coding scheme for verified regions; incompatible schemes are not merged |
| `match_id` | Optional exact fixture, or `*` for event scope |
| `validity_basis` | Optional `date_window` (default) or explicit `entire_event` evidence |

Unknown-day fixtures retain an event-end eligibility bound. A narrow dated
observation cannot be assigned to them as if they occurred on the final day;
only evidence explicitly applying to the entire event is eligible. Mark
`entire_event` only when the source actually supports that scope. The current
new verified observations concern exact-day matches.

## Join behavior and outputs

`analysis_competitive_metadata()` validates IDs, provenance, strict dates,
schemes and statuses. It joins by event, edition, participant/fixture and
applicability, filtering evidence against `metadata_reviewed_at` (December 1).
Conflicting values or overlapping incompatible region schemes are withheld,
with an issue row. Source observations remain unchanged.

The pipeline exports `results/competitive-metadata/`:

- `participants.csv`: exactly two rows per fixture, including statuses,
  provenance, date basis and regional scheme.
- `coverage.csv`: per-scope counts, missing/conflicting values, category/scheme
  counts and explicit unavailable/single-category statuses.
- `player-scope.csv`: conservative attributes for later network joins. A player
  receives an aggregate value only when all observed matches support one
  consistent value and compatible scheme. Mixed/partly unknown histories stay
  explicit.
- `issues.csv`: applicable-source conflicts.

Static country/region columns never certify qualifying region. Custom inputs
may supply their own optional `competitive_metadata.csv`; the pipeline does not
reuse the public observations. Meaningful checks cover missingness, time
uncertainty, review cutoffs, incompatible schemes, conflicts and row cardinality.

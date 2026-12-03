# Event-time competitive metadata

This December 1 retrospective review supplies a conservative handoff for RQ2
and RQ4. Evidence retrieval dates are separate from event applicability and the
historical fixture/earnings cutoff. It does not overwrite static nationality,
player identities or the frozen November 6 manuscript.

## Evidence and limits

The current 131-series cohort has **262 participant-fixture records**. Platform
is supported for **all 262**: 256 retain organizer/participant-source evidence,
and six FIFA23 records use an explicitly labeled secondary event listing.
Inherited platform retrieval dates are not replaced by invented per-row dates.

New retrospective platform evidence includes:

- [UEFA's 2022 eChampions League explanation](https://www.uefa.com/uefachampionsleague/news/0275-1512a3146607-e8945a5fe630-1000--echampions-league-finals/): PlayStation 5 and European eligibility.
- [EA's official FC Pro 24 rules](https://www.ea.com/games/ea-sports-fc/fc-pro/ea-sports-fc-pro-24-offizielle-regeln): supported PS5 platform and live-event scope.
- Original FIFA 2018/2019 recaps, applied to individual semifinal/final IDs to distinguish console-specific semifinals from cross-console finals.
- [Atlanta United's 2022 World Cup report](https://www.atlutd.com/news/preview-how-to-watch-fifae-world-cup-denmark-ea-sports): PS5 for the Copenhagen event.

Qualifying-region evidence supports **33 participant records** and **13
compatible fixtures**, including **10 cross-region fixtures**. Historical
ranking/roster classifications are tied to the relevant season. Where a
same-season rule supports event applicability, the derivation is labeled
`season_rule_inference`; direct seasonal classifications remain `direct_source`.
This is neither nationality nor necessarily the domestic qualification route.

UEFA's broad European eligibility is now a separate
`event_eligibility_region`, never a replacement for qualifying division. The
three historical qualifying schemes stay separate in the analysis handoff.
All unsupported participant histories remain explicit. The completed bounded
review, exact sources, coverage and interpretation limits are documented in
[metadata-evidence.md](metadata-evidence.md).

## Observation schema

`data/raw/competitive_metadata.csv` contains:

| Field | Meaning |
| --- | --- |
| `metadata_id` | Unique evidence record |
| `player_id` | Stable ID, or `*` for a rule applying to every event participant |
| `tournament_id`, `game_edition` | Exact event scope |
| `field`, `value` | `competitive_region`, `event_eligibility_region` or `platform`; unknown stays blank |
| `valid_from`, `valid_to` | Inclusive applicability interval, separate from retrieval |
| `source_url`, `context_source_url` | Evidence source and optional supporting context; source level is recorded separately |
| `retrieved_at` | Actual evidence review/retrieval date |
| `status`, `notes` | `verified`/`unknown` and an explicit rationale |
| `scheme` | Required coding scheme for verified regions; incompatible schemes are not merged |
| `match_id` | Optional exact fixture, or `*` for event scope |
| `validity_basis` | Optional `date_window` (default) or explicit `entire_event` evidence |
| `evidence_method` | `direct_source` (default), `season_rule_inference` or `indexed_secondary_source` |

Unknown-day fixtures retain an event-end eligibility bound. A narrow dated
observation cannot be assigned to them as if they occurred on the final day;
only evidence explicitly applying to the entire event is eligible. Mark
`entire_event` only when the source actually supports that scope. The FC25
season-rule observations cover the entire event despite unknown exact match
days; their bound is not presented as an observed day of play.

## Join behavior and outputs

`analysis_competitive_metadata()` validates IDs, provenance, strict dates,
schemes and statuses. It joins by event, edition, participant/fixture and
applicability, filtering evidence against `metadata_reviewed_at` (December 1).
Conflicting values or overlapping incompatible region schemes are withheld,
with an issue row. Source observations remain unchanged.

The pipeline exports `results/competitive-metadata/`:

- `participants.csv`: exactly two rows per fixture, including statuses,
  provenance, date basis, qualifying/eligibility schemes and evidence methods.
- `coverage.csv`: per-scope counts, missing/conflicting values, category/scheme
  counts and explicit unavailable/single-category statuses.
- `player-scope.csv`: conservative attributes for later network joins. A player
  receives an aggregate value only when all observed matches support one
  consistent value and compatible scheme. Mixed/partly unknown histories stay
  explicit.
- `issues.csv`: applicable-source conflicts.
- `match-pairs.csv`: one oriented row per fixture; two region labels/schemes,
  provenance, platforms, compatibility status and defined within/cross flags.
- `pair-coverage.csv`: fixture eligibility counts by scope and compatible
  scheme, including explicit unknown/conflict/incompatible buckets. It does
  not combine incompatible historical schemes or calculate win rates.

Static country/region columns never certify qualifying region. Custom inputs
may supply their own optional `competitive_metadata.csv`; the pipeline does not
reuse the public observations. Meaningful checks cover missingness, time
uncertainty, review cutoffs, incompatible schemes, conflicts and row cardinality.

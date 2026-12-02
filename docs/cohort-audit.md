# Final cohort audit — December 1, 2026

The current checked-in cohort has **131 series, 82 source-identified players and
10 events across nine editions**. It remains a selected event sample. The frozen
November 6 progress report used 129 series and 81 players; it has not been
rewritten to include evidence retrieved later.

## Added evidence

Two FIFA22 World Cup series were added from Atlanta United's own
[July 16 live report](https://www.atlutd.com/news/preview-how-to-watch-fifae-world-cup-denmark-ea-sports),
corroborated by its [quarterfinal recap](https://www.atlutd.com/news/paulo-neto-atlanta-united-top-8-world-falls-in-quarterfinals-fifae-world-cup):

| Date | Stage | Winner | Opponent | Aggregate goals |
| --- | --- | --- | --- | --- |
| 2022-07-16 | Round of 16 | Paulo Neto | LJR_Peixoto | 7–2 |
| 2022-07-16 | Quarterfinal | Emre Yilmaz | Paulo Neto | 5–3 |

These are two source-listed series, not four individual legs. The new opponent
retains the source handle `LJR_Peixoto`; no legal name, earnings profile or
competitive region is inferred. The source register records retrieval on
December 1 separately from the historical match date. The new results satisfy
the historical fixture cutoff, but were not part of the November 6 snapshot.

## Bounded scope and review decisions

`data/raw/cohort_inventory.csv` records each event's observed and omitted stages,
source and review date. Only the selected FIFA21 ePremier League finals event
has a source-supported complete count (71 series). Completeness of that event
does not mean complete coverage of its edition. Other events remain partial;
unknown full-event fixture totals are left blank.

Collection prioritized explicit opponent pairs, reported outcomes and
source-supported dates. The two added series improve sparse FIFA22 coverage.
Unpaired FC25 round-of-16 anecdotes, unidentified opponents, group-stage summary
totals and exhibitions remain excluded. This is the retained final cohort for
this analysis; it is not a promise of a complete historical census.

`data/raw/cohort_decisions.csv` records six repeated-opponent groups as genuine
separate FIFA21 series, eight previously curated alias merges, the series/leg
unit, conflicting FIFA22 goal accounting, exclusions and the new source. These
December 1 entries review the stored provenance and prior curation; they do not
claim a fresh transcription of every historical source page. Each repeated-pair
decision lists the exact source-order match IDs. No record is automatically
deleted merely because the same opponents meet again.

The placement work also flagged a conflicting FIFA23 final opponent in a later
EA player biography. A December 1 recheck of the readable
[FIFAe event report](https://www.fifa.gg/news/manubachoore-claims-the-fifae-world-champion-title)
explicitly supports Mark11, the existing 3–3 aggregate and ManuBachoore's penalty
win. Decision `audit_027` retains that direct event report and records the
disagreement; no match outcome or score is silently replaced.

The identity audit distinguishes a source handle from a verified real-world or
provider identity. Unresolved provider matches for Jafonso, LuukWijdeveld,
Nassada and Alihanlion remain missing. Marc Marley's provider duplication risk,
Jamboo's discrepancies and Harry Hesketh's possible provider conflation remain
explicit. These preserve the November 6 earnings decisions; no new provider
snapshot or invented earnings total is introduced. Other source-handle records
remain labeled as such rather than being declared fully resolved.

## Reproduction and historical cutoffs

`analysis_cohort_audit()` in `R/cohort_audit.R` exports event counts, duplicate
candidates, identity statuses, decisions and summary measures to
`results/cohort-audit/`. It validates whole-number completeness counts, source
URLs, dates and linked IDs. The normal data validator still checks outcomes,
scores, eligibility and schema before analysis.

The registered inventory/decisions describe the entire current cohort. If a
public `--cutoff` excludes fixtures, the pipeline audits the remaining rows
without inheriting full-cohort completeness assertions or links to omitted
matches. Such event coverage is `not_reviewed`, rather than falsely complete.
Custom inputs also do not inherit the public cohort register. See
`tests/test_cohort_audit.R` and the historical/custom pipeline checks.

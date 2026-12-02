# Tournament placements (RQ1 benchmark, issue #21)

`data/raw/placements.csv` holds one row per player per observed event. Every row cites the page that shows that player's finish. All pages were read on **2026-12-01** (`evidence_date`). No placement was derived from `matches.csv` alone, and no exact place was invented.

## Columns and conventions

| Column | Meaning |
| --- | --- |
| `player_id`, `tournament_id` | Stable IDs from `public_players.csv` and `public_matches.csv`; joins use the player/event pair |
| `placement_best`, `placement_worst` | Finish range; equal bounds mean an exact place; both empty means "participated, place not reported" |
| `placement_basis` | `stated_placement` when the page states the place (champion, runner-up); `elimination_round` when the page shows the round lost and the range follows the convention below |
| `placement_label`, `notes` | Human-readable round and the supporting wording or caveat |

Elimination-round convention: final loser = 2; semifinal (or console-final) losers = 3–4 unless a third-place match is reported; quarterfinal (or console-semifinal) losers = 5–8; round-of-16 losers = 9–16; FC26 round-of-24 playoff losers = 17–24; FIFA21 ePL group-stage exits = 17–40 (field of 40 stated on the Xbox results page; no group standings published). Group or league-phase positions are not final placements and are not used.

A tied group shares the range midpoint, which equals the average rank of the places it covers (5–8 → 6.5), matching `ties.method = "average"`. Validation rejects overfilled or overlapping ranges. Spearman correlations use the PageRank tie score against the negative midpoint, so positive rho means agreement.

## Eligibility and cutoff

A placement counts only when its event has cutoff-eligible matches. `evidence_date` records retrieval for provenance; it is not filtered by the cutoff, because a finished event's placement does not change (unlike earnings totals, which accumulate).

## Coverage by event

| Event | Source | Rows | Notes |
| --- | --- | ---: | --- |
| fc24_world_championship | [FC Pro finals results](https://www.fcpro.com/games/ea-sports-fc/fc-pro/news/fc-pro-world-championship-finals-results) | 9 | QF–final; page also names ManuBachoore's R16 loss to Yuval (no score, so not in matches.csv) |
| fc25_world_championship | [EA review](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-world-championship-2025-review) | 12 | Four other R16 losers unnamed; third-place match not on this page |
| fc26_world_championship | [EA review](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-world-championship-26-review) | 24 | R24–final; bottom 12 of the 36-player league phase unnamed |
| fifa18_world_championship | [FIFA](https://inside.fifa.com/news/msdossary-crowned-fifa-eworld-cup-champion) | 3 | Other semifinal loser (Marcuzo) has no player record |
| fifa19_world_championship | [FIFA](https://inside.fifa.com/news/moauba-becomes-first-german-to-win-fifa-eworld-cup) | 3 | Runner-up stated; other semifinal loser (Rafsou) has no player record |
| fifa20_epremier_league | [Premier League](https://www.premierleague.com/en/news/1786632) | 8 | Finals day only |
| fifa21_epremier_league | Premier League [Xbox](https://www.premierleague.com/en/news/2075924), [PS4](https://www.premierleague.com/en/news/2076123), [finals](https://www.premierleague.com/en/news/2077050) | 40 | Complete finals event, including group stage |
| fifa22_echampions_league | [EA](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-open-or-how-to-watch-match-week-6), [UEFA](https://www.uefa.com/uefachampionsleague/news/0275-1540e9292923-a32a5d102020-1000--stars-shine-as-echampions-league-finals-wow-stockholm/) | 3 | Tekkz's double-elimination exit round not stated: place left unknown |
| fifa22_world_championship | [FIFA](https://www.fifa.com/en/articles/umut-crowned-world-champion-fifae-world-cup-2022) | 1 | Article body empty on fetch; champion from headline only, final-loser row omitted |
| fifa23_world_championship | [fifa.gg](https://www.fifa.gg/news/manubachoore-claims-the-fifae-world-champion-title) | 1 | Original placement curation used the headline; the cohort audit later retrieved the body. Extra placements have not been added to this table. |

## Open items

- **FIFA23 source conflict resolved in the December 1 cohort audit:** the now-readable [official FIFAe event report](https://www.fifa.gg/news/manubachoore-claims-the-fifae-world-champion-title) explicitly identifies Mark11 as final opponent, the 3–3 aggregate after extra time and ManuBachoore as penalty winner. The conflicting later EA biography is not used to replace that direct event report; see `audit_027` in the cohort decision register.
- Additional FIFA22 World Cup and FIFA23 placement rows remain a benchmark follow-up. The FIFA23 event body and the newly sourced FIFA22 club reports are now readable; their extra placement evidence is not yet incorporated into this table.
- Rerun after #19 settles the final cohort and IDs; an unknown `player_id` stops the pipeline with a quality issue.

## Limitations

Most events have few observed fixtures, so several comparisons report insufficient matched pairs. In knockout-only event networks PageRank largely counts rounds won, and elimination-round places are a function of those same matches, so high agreement there is close to tautological. Only champions and one runner-up are stated placements, so no stated-only comparison computes. The FIFA21 ePL group stage is the one place where PageRank can separate players that share a finish range. Ranges create ties and reduce information. No significance tests are claimed, and agreement does not validate PageRank as a measure of global player strength.

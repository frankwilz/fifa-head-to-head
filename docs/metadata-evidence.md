# Issue 20 evidence review — December 1, 2026

This completes the source review for the **bounded 131-series cohort**. Unknown
regions remain explicit. The usable handoff is **33/262 participant qualifying-
region records**, **13 compatible fixtures** (10 cross-region), and **262/262
platform records**. Six platform observations use a labeled secondary source.
This does not establish full historical or population coverage.

## Meaning and temporal applicability

`competitive_region` means the organizer's qualifying/registered **season
division** evidenced for the player and relevant event. It is not nationality,
current physical residence, national-team representation or necessarily the
domestic league that awarded the final seat. Each observation retains its own
event/edition key and actual December 1 evidence date.

Three schemes are deliberately kept separate:

| Scheme | Basis | Applicable editions |
| --- | --- | --- |
| `ea_fgs22_registered_qualifier_region_v1` | Explicit 2022 regional ranking plus organizer's same-qualifier-all-year rule | FIFA22 |
| `ea_fcpro_registered_season_region_10_v1` | Named regional roster/Cup standings plus the applicable FC Pro season rule | FC24, FC25 |
| `ea_fgs23_season_qualifying_region_v1` | Direct organizer retrospective naming the player's 2023 qualifying affiliation | FIFA23 |

FGS23's relocation provision is not an absolute season lock. Its two direct
classifications describe that season's qualifying affiliation, not an inferred
July residence or a copied 2022 region. Definitions changed between seasons;
equal-looking labels do not authorize merging incompatible schemes.

Broad European eligibility for eChampions League is retained separately as
`event_eligibility_region`. It cannot fill a missing player qualifying division.

## FIFA22: all observed participant records covered

FIFA's historical achievement entries explicitly name these 2022 divisions:

| Player | Division | Evidence |
| --- | --- | --- |
| Umut | Europe East | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/umut/achievements) |
| Nicolas99fc | Europe West | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/nicolas99fc/achievements) |
| EmreYilmaz | Europe West | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/emreyilmaz/achievements) |
| Paulo Neto | Latin America South | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/pauloneto999/achievements) |
| LJR_Peixoto | Europe West | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/ljr_peixoto/achievements) |
| Tekkz | Europe West | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/tekkz/achievements) |
| Matias Bonanno | Europe West | [FIFAe achievements](https://www.fifa.gg/ea-sports-fc/player/matiasbonanno9/achievements) |

[EA's FIFA22 season description](https://www.ea.com/able/news/pitch-notes-fifa-22-global-series)
requires players to retain their qualifier throughout the year. Applying the
explicit same-season division to the observed FIFA22 event is labeled
`season_rule_inference`. Country flags and ranking positions are not imported.
Paulo's South American regional division is not replaced by North America
merely because he represented Atlanta United in eMLS.

## FC24: four players, two comparable fixtures

The [November 2023 official FC24 roster](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-open-global-swiss-watch-links)
lists xcharifx/Charif under Africa, AbuMakkah under Middle East, Jafonso under
Europe West and K1John under North America. The Charif stream link identifies
the `xcharifx_` handle.

[FC24 rules](https://www.ea.com/games/ea-sports-fc/fc-pro/ea-sports-fc-pro-24-offizielle-regeln)
§2.5 prevent a relocated player being treated as resident in a new region until
the season concludes; §4.1 includes Worlds in the regional system. The resulting
event classification is an explicit same-season inference. Jafonso's eMLS
qualification route does not turn his registered season division into North
America. Invited players without a named regional entry stay unknown.

## FC25: eight supported players

The [official final Cup standings](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-25-pitch-notes)
name AbuMakkah (Middle East), Brice/Emre Yilmaz/ManuBachoore (Europe West),
Nicolas99fc (LATAM South) and Obrun2002 (Europe East). The
[official regional-qualifier roster](https://www.ea.com/games/ea-sports-fc/fc-pro/news/fc-pro-open-global-qualifier-who-qualified)
adds Jonny (Europe East) and GuiBarros10/GuiBarros (LATAM South).

[FC25 rules](https://www.ea.com/games/ea-sports-fc/fc-pro/ea-sports-fc-pro-25-official-rules)
§2.5 and §4.1 provide the same-season applicability. These are labeled
inferences. Regions from FC24 or FC25 are not carried into FC26.

## FIFA23: two direct seasonal affiliations and platform evidence

[EA's retrospective](https://www.ea.com/games/ea-sports-fc/fc-pro/news/the-four-automatic-qualifiers-for-fc-pro-open)
explicitly connects Mark11 to Oceania and PHzin to Latin America South while
discussing their 2023 World Cup performances. Their FIFAe achievement pages
corroborate that season's ranking classifications. ManuBachoore and Obrun2002
remain unknown: older rankings, domestic clubs and 2v2 regional divisions are
not interchangeable with the individual 2023 qualifying scheme.

The [Liquipedia event overview](https://liquipedia.net/easportsfc/FIFAe_World_Cup/2023)
explicitly lists PlayStation 5 in its public search-index excerpt. This limited
secondary fact fills the three observed July 19 series (six participants), with
`evidence_method=indexed_secondary_source`. No direct rendered-HTML request,
LPDB call or access bypass was used. The [FGS23 rulebook](https://media.contentapi.ea.com/content/dam/ea/fifa/fifa-23/compete/official-rules/fgs23-official-rules.pdf)
corroborates season PS5 use, but its event list does not directly establish the
World Cup final; it is context, not a claimed primary final-platform source.
Primary-only sensitivity can exclude these six platform observations by method.

## Analysis handoff and remaining unknowns

| Edition | Known qualifying-region participant records | Compatible fixtures | Cross-region fixtures |
| --- | ---: | ---: | ---: |
| FIFA22 | 10/10 | 5 | 3 |
| FIFA23 | 3/6 | 1 | 1 |
| FC24 | 6/14 | 2 | 2 |
| FC25 | 14/22 | 5 | 4 |
| Other editions | 0/210 | 0 | unavailable |

`match-pairs.csv` preserves the original player1/player2 orientation, provenance
and evidence method. `comparison_status=comparable_regions` requires two known
divisions under the same scheme. `pair-coverage.csv` counts compatible,
unknown, conflicting and incompatible fixtures by scope and scheme. No win-rate
or assortativity result is calculated by this metadata task.

The merged RQ4 framework retains its own minimum of five decisive fixtures per
reported region/pair and rejects mixed schemes in a pooled scope. Metadata
eligibility alone does not mean those rate-reporting requirements are met.

For RQ4, join outcomes by `match_id`, then analyze comparable fixtures within
the declared scheme and report the denominator. For RQ2, use conservative
`player-scope.csv` attributes and disclose the node/edge subset excluded for
unknown or mixed histories. Do not pool all three schemes as one fixed label.

The reviewed older-event and FC26 evidence did not establish acceptable
individual qualifying divisions for this handoff. UK league eligibility,
nationality, present club, platform and another season's region are not used as
substitutes. The remaining 229 unknown participant records are a reported data
limit, rather than silently filled values. The source/access register is
`data/raw/metadata_sources.csv`.

When loading the handoff in R, preserve the canonical empty-cell convention:

```r
pairs <- read.csv("results/competitive-metadata/match-pairs.csv",
                  na.strings = c("", "NA"), stringsAsFactors = FALSE)
usable <- pairs[pairs$comparison_status == "comparable_regions", ]
# Analyze each region_scheme1 group separately; join outcomes by match_id.
```

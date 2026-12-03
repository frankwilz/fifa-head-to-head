# Timeline and current scope

Historical fixture/earnings cutoff: **November 6, 2026** (America/Vancouver). Current analysis update: **December 1, 2026**. The frozen report records the earlier snapshot; new retrievals and commits use their actual dates.

| Proposal period | Deliverable | Current status |
| --- | --- | --- |
| Oct 16 | Proposal | Supplied by the user; submission not independently verified |
| Oct 17–26 | Keys and clean CSVs | Public collection expanded to 129 fixtures across all nine editions; live provider-recorded earnings imported. Approved LPDB bulk access remains external. |
| Oct 27–Nov 5 | Win/played graphs, descriptive metrics, RQ1 | Implemented and run, including career/edition earnings comparisons and world/major-versus-domestic sensitivity. Global-population coverage remains incomplete. |
| Nov 6 | Mid-project report | Updated evidence-based research draft in `reports/`; not submitted |
| Nov 7–20 | Communities (RQ2), triads (RQ3), bridges (RQ4) | RQ2 communities run in the pipeline with a degree-preserving null, country/region assortativity and community-attribute comparisons; region comparisons report insufficient data. RQ4 bridge framework merged. RQ3 implemented/run December 1 with 1,000 simulations per scope. The metadata handoff provides 13 compatible fixtures, stratified by scheme; full regional coverage remains partial. |
| Nov 21–27 | Robustness (RQ5) and final figures | Implemented and run December 1: static degree/betweenness, 100 random orders per scope, saved curves and figures. |
| Nov 28–Dec 2 | Final report and video | Separate deliverables; original presentation target Dec 3. Report/admin issues #3–15 remain closed as requested. |

December 1 data work adds an event/identity decision register and two official
Atlanta United FIFA22 series, for 131 series/82 players. The metadata handoff
supports all platforms, labels six secondary observations, and provides a
source-backed regional subset with explicit unknowns and scheme limits.
See `docs/cohort-audit.md` and `docs/competitive-metadata.md`.

Remaining empirical dependencies are comparable event-time qualifying regions,
unresolved provider identities and broader coverage for global conclusions.
RQ1 placements are now implemented in the merged teammate work. The current cohort is explicitly bounded; earnings are measured
provider snapshots with incomplete coverage. `results/availability.csv` records
computations separately from those limits.

Responsibilities follow the proposal: Frank—collection, cleaning, network construction and later RQ3/RQ5; AbdulHaady—descriptive analysis/RQ1 and later RQ2/RQ4; both—reports and presentation. These roles do not imply that both have already authored this implementation or submitted the draft.

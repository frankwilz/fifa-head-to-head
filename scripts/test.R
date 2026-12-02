for (f in c("tests/test_data.R", "tests/test_analysis.R", "tests/test_api_clients.R", "tests/test_normalize_earnings.R", "tests/test_metadata.R", "tests/test_sensitivity.R", "tests/test_communities.R", "tests/test_cohort_audit.R", "tests/test_competitive_metadata.R", "tests/test_triads.R", "tests/test_robustness.R", "tests/test_placements.R", "tests/test_bridges.R", "tests/test_pipeline.R")) {
  status <- system2(file.path(R.home("bin"), "Rscript"), f)
  if (status != 0) stop("Failed: ", f)
}
cat("All project tests passed.\n")

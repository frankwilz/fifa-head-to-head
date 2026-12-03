# RQ2 building block: community detection on the undirected played network.
# Edge weights count fixtures between two players, so repeated meetings pull
# players into the same community. Louvain is randomized in igraph, so a fixed
# seed is used and the caller's RNG state is restored afterwards, as in
# analysis_random_baseline(). Community labels are renumbered by size (largest
# first, ties by smallest player_id) so labels are stable across runs.

analysis_communities <- function(scope, played, seed = 20261120L) {
  if (!requireNamespace("igraph", quietly = TRUE)) stop("Install igraph before running analysis.")
  if (igraph::is_directed(played)) stop("Community detection expects the undirected played network.")
  ids <- igraph::V(played)$name
  n <- length(ids)
  m <- igraph::ecount(played)
  if (n == 0L) {
    membership <- integer()
    modularity <- NA_real_
  } else if (m == 0L) {
    # No fixtures means no community structure: each player stands alone.
    membership <- seq_len(n)
    modularity <- NA_real_
  } else {
    had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
    on.exit({
      if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv)
      else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv)
    }, add = TRUE)
    set.seed(seed)
    weights <- igraph::E(played)$weight
    found <- igraph::cluster_louvain(played, weights = weights)
    membership <- as.integer(igraph::membership(found))
    modularity <- igraph::modularity(played, membership, weights = weights)
  }
  sizes <- tabulate(membership, nbins = if (n) max(membership) else 0L)
  first_id <- vapply(seq_along(sizes), function(k) min(ids[membership == k]), character(1))
  order_old <- order(-sizes, first_id)
  relabel <- integer(length(sizes))
  relabel[order_old] <- seq_along(order_old)
  community <- relabel[membership]
  community_size <- tabulate(community, nbins = length(sizes))[community]
  list(
    membership = data.frame(scope = rep(scope, n), player_id = ids, community = community,
                            community_size = community_size, stringsAsFactors = FALSE),
    summary = data.frame(scope = scope, method = "Louvain (igraph::cluster_louvain), fixture-weighted",
                         seed = as.integer(seed), nodes = n, played_edges = m,
                         communities = length(sizes),
                         largest_community = if (n) max(sizes) else 0L,
                         modularity = modularity, stringsAsFactors = FALSE)
  )
}

# ---- RQ2 pipeline: null baseline, attribute assortativity, attribute comparison ----
# Everything below runs on the same validated scopes as RQ1/RQ4. Randomized
# parts take an explicit seed and restore the caller's RNG state.

community_with_seed <- function(seed, fun) {
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit({
    if (had_seed) assign(".Random.seed", old_seed, envir = .GlobalEnv)
    else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv)
  }, add = TRUE)
  set.seed(seed)
  fun()
}

# Louvain modularity on degree-preserving rewirings of the played graph. The
# observed fixture weights are reassigned to the rewired edges in random order,
# so each null graph keeps every player's number of distinct opponents and the
# observed set of edge weights. Sparse graphs and trees score high modularity
# even at random, so the observed value is only read against this reference.
community_null_modularity <- function(played, observed, replicates = 200L, seed = 1L) {
  n <- igraph::vcount(played); m <- igraph::ecount(played)
  result <- function(status, values = numeric()) list(replicates = length(values),
    mean = if (length(values)) mean(values) else NA_real_,
    q025 = if (length(values)) unname(stats::quantile(values, .025, type = 7)) else NA_real_,
    q975 = if (length(values)) unname(stats::quantile(values, .975, type = 7)) else NA_real_,
    p_upper = if (length(values) && is.finite(observed)) (1 + sum(values >= observed - 1e-12)) / (1 + length(values)) else NA_real_,
    status = status)
  if (!n) return(result("empty_scope"))
  if (!m) return(result("no_played_edges"))
  if (n < 4L || m < 3L) return(result("too_small_for_rewiring"))
  weights <- igraph::E(played)$weight
  values <- community_with_seed(seed, function() vapply(seq_len(replicates), function(i) {
    g <- igraph::rewire(played, igraph::keeping_degseq(loops = FALSE, niter = 10L * m))
    w <- weights[sample.int(m)]
    igraph::modularity(g, igraph::membership(igraph::cluster_louvain(g, weights = w)), weights = w)
  }, numeric(1)))
  result("computed", values)
}

# Nominal assortativity over fixtures: each comparable fixture adds one unit to
# the symmetric mixing matrix (half to each orientation). With labels fixed per
# player this equals Newman's coefficient on the fixture-weighted played graph.
community_nominal_mixing <- function(l1, l2) {
  cats <- sort(unique(c(l1, l2)))
  e <- matrix(0, length(cats), length(cats))
  i <- match(l1, cats); j <- match(l2, cats)
  for (k in seq_along(i)) {
    e[i[k], j[k]] <- e[i[k], j[k]] + .5
    e[j[k], i[k]] <- e[j[k], i[k]] + .5
  }
  e <- e / length(l1)
  a <- rowSums(e); within <- sum(diag(e)); expected <- sum(a^2)
  list(categories = length(cats), within = within, expected = expected,
       r = if (expected < 1 - 1e-12) (within - expected) / (1 - expected) else NA_real_)
}

community_empty_assortativity <- function() {
  data.frame(scope = character(), attribute = character(), scheme = character(), label_level = character(),
    fixtures = integer(), comparable_fixtures = integer(), unknown_excluded = integer(),
    scheme_mismatch_excluded = integer(), players_with_attribute = integer(), categories = integer(),
    within_fraction = numeric(), expected_within_fraction = numeric(), assortativity = numeric(),
    within_fixtures = integer(), within_fixtures_regional_tier = integer(),
    permutations = integer(), p_upper = numeric(), status = character(), stringsAsFactors = FALSE)
}

# v1/v2 and s1/s2 are the two endpoints' labels and coding schemes, one entry
# per fixture. A fixture is comparable only when both labels are known under
# the same scheme; each scheme gets its own row, never a pooled one. With
# player-level labels (`player_labels`, named by player_id, one scheme) a
# permutation test shuffles labels among the scope's labelled players, which
# keeps the comparable fixtures fixed. Event-time labels can differ between a
# player's fixtures, so no player-level permutation exists and p stays empty.
community_assortativity_rows <- function(scope, attribute, matches, v1, v2, s1, s2, label_level,
                                         player_labels = NULL, min_fixtures = 10L, permutations = 999L, seed = 1L) {
  known <- !is.na(v1) & !is.na(v2)
  comparable <- known & !is.na(s1) & !is.na(s2) & s1 == s2
  schemes <- sort(unique(c(s1[!is.na(v1)], s2[!is.na(v2)])))
  schemes <- schemes[!is.na(schemes)]
  out <- community_empty_assortativity()
  row <- function(scheme, sel, players, mix, status, p = NA_real_, b = 0L) data.frame(scope = scope, attribute = attribute,
    scheme = scheme, label_level = label_level, fixtures = nrow(matches), comparable_fixtures = sum(sel),
    unknown_excluded = sum(!known), scheme_mismatch_excluded = sum(known & !comparable), players_with_attribute = players,
    categories = if (is.null(mix)) 0L else mix$categories,
    within_fraction = if (is.null(mix)) NA_real_ else mix$within,
    expected_within_fraction = if (is.null(mix)) NA_real_ else mix$expected,
    assortativity = if (is.null(mix) || status != "computed") NA_real_ else mix$r,
    within_fixtures = sum(sel & v1 == v2, na.rm = TRUE),
    within_fixtures_regional_tier = if ("tier" %in% names(matches)) sum(sel & v1 == v2 & matches$tier %in% "regional", na.rm = TRUE) else NA_integer_,
    permutations = as.integer(b), p_upper = p, status = status, stringsAsFactors = FALSE)
  if (!length(schemes)) return(rbind(out, row(NA_character_, rep(FALSE, nrow(matches)), 0L, NULL, "unavailable_no_known_attribute")))
  for (scheme in schemes) {
    sel <- comparable & s1 == scheme
    players <- length(unique(c(matches$player1_id[!is.na(v1) & s1 %in% scheme], matches$player2_id[!is.na(v2) & s2 %in% scheme])))
    mix <- if (any(sel)) community_nominal_mixing(v1[sel], v2[sel]) else NULL
    status <- if (!any(sel)) "no_comparable_fixtures" else if (sum(sel) < min_fixtures) "insufficient_fixtures"
      else if (is.na(mix$r)) "single_category" else "computed"
    p <- NA_real_; b <- 0L
    if (status == "computed" && !is.null(player_labels)) {
      pool <- player_labels[!is.na(player_labels)]
      p1 <- matches$player1_id[sel]; p2 <- matches$player2_id[sel]
      null <- community_with_seed(seed, function() vapply(seq_len(permutations), function(i) {
        shuffled <- setNames(sample(unname(pool)), names(pool))
        community_nominal_mixing(shuffled[p1], shuffled[p2])$r
      }, numeric(1)))
      null <- null[is.finite(null)]
      b <- length(null)
      p <- (1 + sum(null >= mix$r - 1e-12)) / (1 + b)
    }
    out <- rbind(out, row(scheme, sel, players, mix, status, p, b))
  }
  out
}

community_empty_comparison <- function() {
  data.frame(scope = character(), attribute = character(), scheme = character(), players = integer(),
    players_with_attribute = integer(), categories = integer(), communities_represented = integer(),
    adjusted_rand = numeric(), nmi = numeric(), permutations = integer(), ari_null_mean = numeric(),
    p_upper = numeric(), status = character(), stringsAsFactors = FALSE)
}

# Does community membership line up with a player attribute? Both are per
# player per scope, so attributes enter only as one value per player in that
# scope. Agreement uses the adjusted Rand index (0 = chance) and normalised
# mutual information; small samples inflate NMI, so the permutation p-value
# (labels shuffled among the labelled players) is the guard against chance.
community_attribute_comparison <- function(scope, attribute, community, values, schemes, min_players = 10L,
                                           permutations = 999L, seed = 1L) {
  known <- !is.na(values) & !is.na(schemes)
  out <- community_empty_comparison()
  row <- function(scheme, sel, status, ari = NA_real_, nmi = NA_real_, b = 0L, null_mean = NA_real_, p = NA_real_)
    data.frame(scope = scope, attribute = attribute, scheme = scheme, players = length(community),
      players_with_attribute = sum(sel), categories = length(unique(values[sel])),
      communities_represented = length(unique(community[sel])), adjusted_rand = ari, nmi = nmi,
      permutations = as.integer(b), ari_null_mean = null_mean, p_upper = p, status = status, stringsAsFactors = FALSE)
  if (!any(known)) return(rbind(out, row(NA_character_, known, "unavailable_no_known_attribute")))
  for (scheme in sort(unique(schemes[known]))) {
    sel <- known & schemes == scheme
    status <- if (sum(sel) < min_players) "insufficient_players" else if (length(unique(values[sel])) < 2L) "single_category"
      else if (length(unique(community[sel])) < 2L) "single_community" else "computed"
    if (status != "computed") { out <- rbind(out, row(scheme, sel, status)); next }
    labels <- as.integer(factor(values[sel])); groups <- community[sel]
    ari <- igraph::compare(groups, labels, method = "adjusted.rand")
    nmi <- igraph::compare(groups, labels, method = "nmi")
    null <- community_with_seed(seed, function() vapply(seq_len(permutations), function(i)
      igraph::compare(groups, sample(labels), method = "adjusted.rand"), numeric(1)))
    out <- rbind(out, row(scheme, sel, "computed", ari, nmi, permutations, mean(null),
                          (1 + sum(null >= ari - 1e-12)) / (1 + permutations)))
  }
  out
}

# Per-community description: how many of its fixtures stay inside it, and how
# concentrated those internal fixtures are in one event. Communities that map
# onto single events reflect which events were collected.
community_profiles <- function(scope, membership, matches, rankings) {
  comm <- setNames(membership$community, membership$player_id)
  c1 <- comm[matches$player1_id]; c2 <- comm[matches$player2_id]
  rank <- rankings[rankings$scope == scope, , drop = FALSE]
  out <- NULL
  for (k in sort(unique(membership$community))) {
    members <- membership[membership$community == k, , drop = FALSE]
    inside <- matches[c1 == k & c2 == k, , drop = FALSE]
    touching <- sum(xor(c1 == k, c2 == k))
    events <- if (nrow(inside)) sort(table(inside$tournament_id), decreasing = TRUE) else integer()
    top_event <- if (length(events)) sort(names(events)[events == max(events)])[1] else NA_character_
    pr <- rank$pagerank[match(members$player_id, rank$player_id)]
    lead <- if (any(is.finite(pr))) members$handle[order(-pr, members$player_id)][1] else NA_character_
    countries <- members$country[!is.na(members$country)]
    modal <- if (length(countries)) { tab <- table(countries); sort(names(tab)[tab == max(tab)])[1] } else NA_character_
    out <- rbind(out, data.frame(scope = scope, community = k, size = nrow(members),
      internal_fixtures = nrow(inside), boundary_fixtures = touching,
      dominant_event = top_event, dominant_event_share = if (nrow(inside)) max(events) / nrow(inside) else NA_real_,
      events = length(events), editions = if (nrow(inside)) paste(sort(unique(inside$game_edition)), collapse = "|") else NA_character_,
      leading_player = lead, players_with_country = length(countries), modal_country = modal,
      modal_country_share = if (length(countries)) mean(countries == modal) else NA_real_, stringsAsFactors = FALSE))
  }
  out
}

# Run RQ2 for every scope produced by analyze_networks(). `matches` are the
# cutoff-eligible fixtures behind those graphs; `participants` and
# `player_scope` come from analysis_competitive_metadata() (or NULL). Seeds:
# Louvain keeps analysis_communities()'s fixed seed; the null model and the
# permutation tests derive per-scope seeds from `base_seed`.
community_analysis <- function(a, matches, participants = NULL, player_scope = NULL, base_seed = 20261104L,
                               replicates = 200L, permutations = 999L, min_fixtures = 10L, min_players = 10L) {
  out <- list(membership = NULL, summary = NULL, profiles = NULL,
              assortativity = community_empty_assortativity(), attribute_comparison = community_empty_comparison())
  endpoint <- function(table, field, ids, players) {
    if (is.null(table)) return(rep(NA_character_, length(ids)))
    table[[field]][match(paste(ids, players, sep = "\r"), paste(table$match_id, table$player_id, sep = "\r"))]
  }
  for (scope in names(a$graphs)) {
    g <- a$graphs[[scope]]$played
    selected <- if (scope == "combined") matches else matches[matches$game_edition == scope, , drop = FALSE]
    expected <- a$metrics$matches[a$metrics$scope == scope]
    if (length(expected) && nrow(selected) != expected) stop("Community fixtures for ", scope, " do not match the analysed network.")
    found <- analysis_communities(scope, g)
    seed_for <- function(offset) analysis_scope_seed(scope, base_seed, offset)
    null <- community_null_modularity(g, found$summary$modularity, replicates, seed_for(70000L))
    ids <- igraph::V(g)$name
    country <- setNames(as.character(igraph::V(g)$country), ids)
    country[!is.na(country) & !nzchar(country)] <- NA_character_
    ps <- if (is.null(player_scope)) NULL else player_scope[player_scope$scope == scope, , drop = FALSE]
    pick <- function(field, status_field, keep = "consistent_observed_matches") {
      if (is.null(ps)) return(rep(NA_character_, length(ids)))
      x <- ps[match(ids, ps$player_id), , drop = FALSE]
      ifelse(!is.na(x[[status_field]]) & x[[status_field]] == keep, as.character(x[[field]]), NA_character_)
    }
    region <- pick("competitive_region", "region_status"); region_scheme <- pick("region_scheme", "region_status")
    platform <- pick("platform", "platform_status")
    membership <- found$membership
    membership$handle <- igraph::V(g)$handle[match(membership$player_id, ids)]
    membership$country <- unname(country[membership$player_id])
    membership$competitive_region <- region[match(membership$player_id, ids)]
    membership$region_scheme <- region_scheme[match(membership$player_id, ids)]
    membership$platform <- platform[match(membership$player_id, ids)]
    membership <- membership[, c("scope", "player_id", "handle", "community", "community_size",
                                 "country", "competitive_region", "region_scheme", "platform")]
    comm <- setNames(membership$community, membership$player_id)
    within <- if (nrow(selected)) comm[selected$player1_id] == comm[selected$player2_id] else logical()
    profiles <- community_profiles(scope, membership, selected, a$rankings)
    inside <- profiles[profiles$internal_fixtures > 0, , drop = FALSE]
    summary <- found$summary
    summary$fixtures <- nrow(selected)
    summary$components <- if (igraph::vcount(g)) igraph::components(g)$no else 0L
    summary$null_replicates <- null$replicates; summary$null_modularity_mean <- null$mean
    summary$null_modularity_q025 <- null$q025; summary$null_modularity_q975 <- null$q975
    summary$p_upper <- null$p_upper; summary$null_status <- null$status
    summary$within_community_fixture_fraction <- if (length(within)) mean(within) else NA_real_
    summary$dominant_event_share_within <- if (nrow(inside)) sum(inside$dominant_event_share * inside$internal_fixtures) / sum(inside$internal_fixtures) else NA_real_
    # Assortativity: country is fixed per player; competitive region is read
    # per fixture so event-time changes are never pooled. Platform is shared by
    # both players of a fixture by construction, so its assortativity would be
    # 1 whenever defined and is not reported.
    c1 <- unname(country[selected$player1_id]); c2 <- unname(country[selected$player2_id])
    scheme_c <- "country_code"
    a_country <- community_assortativity_rows(scope, "country", selected, c1, c2,
      ifelse(is.na(c1), NA, scheme_c), ifelse(is.na(c2), NA, scheme_c), "player",
      player_labels = country, min_fixtures = min_fixtures, permutations = permutations, seed = seed_for(71000L))
    r1 <- endpoint(participants, "competitive_region", selected$match_id, selected$player1_id)
    r2 <- endpoint(participants, "competitive_region", selected$match_id, selected$player2_id)
    s1 <- endpoint(participants, "region_scheme", selected$match_id, selected$player1_id)
    s2 <- endpoint(participants, "region_scheme", selected$match_id, selected$player2_id)
    a_region <- community_assortativity_rows(scope, "competitive_region", selected, r1, r2, s1, s2, "fixture",
      min_fixtures = min_fixtures, permutations = permutations, seed = seed_for(72000L))
    cmp <- rbind(
      community_attribute_comparison(scope, "country", membership$community, membership$country,
        ifelse(is.na(membership$country), NA, scheme_c), min_players, permutations, seed_for(73000L)),
      community_attribute_comparison(scope, "competitive_region", membership$community, membership$competitive_region,
        membership$region_scheme, min_players, permutations, seed_for(74000L)),
      community_attribute_comparison(scope, "platform", membership$community, membership$platform,
        ifelse(is.na(membership$platform), NA, "event_platform"), min_players, permutations, seed_for(75000L)))
    out$membership <- rbind(out$membership, membership); out$summary <- rbind(out$summary, summary)
    out$profiles <- rbind(out$profiles, profiles)
    out$assortativity <- rbind(out$assortativity, a_country, a_region)
    out$attribute_comparison <- rbind(out$attribute_comparison, cmp)
  }
  for (name in names(out)) if (!is.null(out[[name]])) rownames(out[[name]]) <- NULL
  out$settings <- data.frame(base_seed = as.integer(base_seed), null_replicates = as.integer(replicates),
    permutations = as.integer(permutations), min_fixtures = as.integer(min_fixtures), min_players = as.integer(min_players))
  out
}

communities_availability <- function(x) {
  s <- x$summary; combined <- s[s$scope == "combined", , drop = FALSE]
  a <- x$assortativity; cmp <- x$attribute_comparison
  computed_a <- sum(a$status == "computed")
  country <- a[a$scope == "combined" & a$attribute == "country", , drop = FALSE]
  region_rows <- a$attribute == "competitive_region"
  region_ok <- any(region_rows & a$status == "computed") ||
    any(cmp$attribute == "competitive_region" & cmp$status == "computed")
  communities <- paste0(nrow(s), " scopes; seeded Louvain; ", sum(s$null_status == "computed"),
    " scopes compared with ", max(c(0L, s$null_replicates)), " degree-preserving rewirings",
    if (nrow(combined)) paste0("; combined modularity ", format(round(combined$modularity, 3), nsmall = 3),
      " vs null mean ", format(round(combined$null_modularity_mean, 3), nsmall = 3)) else "")
  assortativity <- paste0(computed_a, "/", nrow(a), " scope-attribute rows computed",
    if (nrow(country)) paste0("; combined country uses ", country$comparable_fixtures[1], "/", country$fixtures[1], " fixtures") else "",
    "; platform is shared within a fixture by construction and not tested")
  region <- if (region_ok) "Region comparisons computed for at least one scheme; see results/communities/" else
    paste0(sum(region_rows & a$comparable_fixtures > 0), " scope-scheme rows have comparable region fixtures; none reaches the minimum of ",
      x$settings$min_fixtures, " fixtures (assortativity) or ", x$settings$min_players, " players (community comparison) within one scheme")
  data.frame(feature = c("RQ2_communities", "RQ2_attribute_assortativity", "RQ2_region_comparisons"),
    status = c(if (nrow(s)) "available" else "unavailable",
               if (!computed_a) "insufficient_data" else if (computed_a == nrow(a)) "available" else "partial",
               if (region_ok) "partial" else "insufficient_data"),
    evidence = c(communities, assortativity, region), stringsAsFactors = FALSE)
}

write_community_figure <- function(a, x, output_dir, layout_seed = 20261104L) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(output_dir, "communities.png")
  g <- a$graphs$combined$played
  mem <- x$membership[x$membership$scope == "combined", , drop = FALSE]
  prof <- x$profiles[x$profiles$scope == "combined", , drop = FALSE]
  s <- x$summary[x$summary$scope == "combined", , drop = FALSE]
  png(path, width = 2000, height = 1400, res = 160)
  on.exit(dev.off())
  if (!igraph::vcount(g) || !igraph::ecount(g)) {
    par(mar = c(2, 2, 4, 2)); plot.new(); title("Communities in the observed played network")
    text(.5, .5, "No played fixtures at this cutoff"); return(invisible(path))
  }
  # Fixed categorical order (validated palette): communities are already
  # numbered by size, so colour follows the community, never a rank shuffle.
  palette <- c("#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647")
  other <- "#c8ced3"
  comm <- mem$community[match(igraph::V(g)$name, mem$player_id)]
  colour <- ifelse(comm <= length(palette), palette[pmin(comm, length(palette))], other)
  # Same seed and layout call as played-network.png, so the two figures align.
  layout <- community_with_seed(layout_seed, function() igraph::layout_with_fr(g, weights = NA))
  shown <- prof[prof$community <= length(palette), , drop = FALSE]
  rank <- a$rankings[a$rankings$scope == "combined", , drop = FALSE]
  lead_ids <- vapply(shown$community, function(k) {
    ids <- mem$player_id[mem$community == k]
    ids[order(-rank$pagerank[match(ids, rank$player_id)], ids)][1]
  }, character(1))
  par(mar = c(1, 1, 5, 1))
  igraph::plot.igraph(g, layout = layout, vertex.color = colour, vertex.frame.color = "#17334b",
    vertex.size = 6, vertex.label = ifelse(igraph::V(g)$name %in% lead_ids, igraph::V(g)$handle, NA),
    vertex.label.cex = .8, vertex.label.color = "#17334b", vertex.label.dist = 1.3, vertex.label.font = 2, vertex.label.family = "sans",
    edge.color = ifelse({ e <- igraph::ends(g, igraph::E(g), names = FALSE); comm[e[, 1]] == comm[e[, 2]] }, "#93a6b2", "#d9dfe3"),
    edge.width = 1 + log1p(igraph::E(g)$weight), edge.lty = 1,
    main = "Communities in the observed played network (combined scope)")
  mtext(paste0("Louvain, fixture-weighted, seed ", s$seed, "; modularity ", format(round(s$modularity, 3), nsmall = 3),
               " vs ", format(round(s$null_modularity_mean, 3), nsmall = 3), " in degree-preserving rewirings; ",
               "labels: highest-PageRank player per community"), side = 3, line = .4, cex = .8)
  legend_text <- paste0(shown$community, ": ", shown$size, " players; ",
    ifelse(is.na(shown$dominant_event), "no internal fixtures",
           paste0(round(100 * shown$dominant_event_share), "% of internal fixtures in ", shown$dominant_event)))
  fill <- palette[shown$community]
  if (any(prof$community > length(palette))) { legend_text <- c(legend_text, "other communities"); fill <- c(fill, other) }
  legend("bottomleft", legend = legend_text, pt.bg = fill, pch = 21, col = "#17334b", pt.cex = 1.6,
         bty = "n", cex = .75, text.col = "#17334b", title = "Community (size; main event)", title.adj = 0)
  invisible(path)
}

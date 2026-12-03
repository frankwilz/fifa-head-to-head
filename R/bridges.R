# RQ4: bridge players and cross-region win rates.
#
# Graph-distance convention (shared with RQ5, #18): betweenness is computed on
# the undirected played network with UNWEIGHTED shortest paths, i.e. every
# played edge has length 1 whatever its fixture count. Played-edge weights
# measure how strongly two players are connected, so using them as distances
# would make frequent opponents look far apart. Normalised betweenness divides
# by the number of player pairs that exclude the player, (n - 1)(n - 2) / 2,
# where n counts all players in the scope; pairs in different components have
# no path and contribute zero, so scopes stay comparable with whole-scope
# giant-component fractions.
#
# A bridge player is an articulation point: removing the player splits their
# component. `players_separated` counts players who would lose their path to
# the largest remaining piece of that component. Rankings use the same
# 12-significant-digit tie score and average ranks as PageRank, then player_id.

bridges_path_convention <- "unweighted hop count; fixture counts are not used as path lengths"
bridges_normalization <- "(n - 1)(n - 2) / 2 pairs among all players in the scope"

bridges_empty_players <- function() {
  data.frame(scope = character(), player_id = character(), handle = character(), nodes = integer(),
    played_edges = integer(), component_nodes = integer(), opponents = numeric(),
    betweenness = numeric(), betweenness_normalized = numeric(), betweenness_rank = numeric(),
    articulation_point = logical(), players_separated = integer(), stringsAsFactors = FALSE)
}

bridges_empty_summary <- function() {
  data.frame(scope = character(), nodes = integer(), played_edges = integer(), components = integer(),
    giant_component_nodes = integer(), path_convention = character(), normalization = character(),
    players_positive_betweenness = integer(), articulation_points = integer(),
    max_betweenness_normalized = numeric(), top_player_ids = character(), status = character(),
    stringsAsFactors = FALSE)
}

bridges_betweenness <- function(scope, played) {
  if (!requireNamespace("igraph", quietly = TRUE)) stop("Install igraph before running analysis.")
  if (igraph::is_directed(played)) stop("Betweenness expects the undirected played network.")
  ids <- igraph::V(played)$name
  n <- length(ids); m <- igraph::ecount(played)
  if (n == 0L) {
    summary <- bridges_empty_summary()
    summary[1, ] <- list(scope, 0L, 0L, 0L, 0L, bridges_path_convention, bridges_normalization,
                         0L, 0L, NA_real_, NA_character_, "no_players")
    return(list(players = bridges_empty_players(), summary = summary))
  }
  handles <- igraph::vertex_attr(played, "handle")
  if (is.null(handles)) handles <- rep(NA_character_, n)
  components <- igraph::components(played)
  raw <- unname(igraph::betweenness(played, directed = FALSE, weights = NA, normalized = FALSE))
  pairs <- (n - 1) * (n - 2) / 2
  normalized <- if (n >= 3L) raw / pairs else rep(NA_real_, n)
  articulation <- ids %in% names(igraph::articulation_points(played))
  separated <- integer(n)
  for (i in which(articulation)) {
    members <- ids[components$membership == components$membership[i]]
    rest <- igraph::delete_vertices(igraph::induced_subgraph(played, members), ids[i])
    separated[i] <- as.integer(length(members) - 1L - max(igraph::components(rest)$csize))
  }
  score <- signif(raw, digits = 12L)
  players <- data.frame(scope = scope, player_id = ids, handle = handles, nodes = n, played_edges = m,
    component_nodes = components$csize[components$membership], opponents = unname(igraph::degree(played, loops = FALSE)),
    betweenness = raw, betweenness_normalized = normalized,
    betweenness_rank = rank(-score, ties.method = "average"), articulation_point = articulation,
    players_separated = separated, stringsAsFactors = FALSE)
  players <- players[order(players$betweenness_rank, players$player_id), , drop = FALSE]
  rownames(players) <- NULL
  status <- if (n < 3L) "too_few_players" else if (m == 0L) "no_played_edges" else if (all(score == 0)) "no_intermediary_paths" else "computed"
  top <- if (status == "computed") paste(sort(ids[score == max(score)]), collapse = ";") else NA_character_
  summary <- data.frame(scope = scope, nodes = n, played_edges = m, components = components$no,
    giant_component_nodes = max(components$csize), path_convention = bridges_path_convention,
    normalization = bridges_normalization, players_positive_betweenness = sum(score > 0),
    articulation_points = sum(articulation),
    max_betweenness_normalized = if (n >= 3L) max(normalized) else NA_real_,
    top_player_ids = top, status = status, stringsAsFactors = FALSE)
  list(players = players, summary = summary)
}

# ---- Cross-region win rates -------------------------------------------------
# Regions come from the competitive-metadata participant table (#20,
# R/competitive_metadata.R), keyed by (match_id, player_id): that module has
# already validated sources, applied event-time validity windows and withheld
# conflicting values. A country flag or the undated players.csv `region`
# column is never used as a substitute. The unit is one fixture row (one
# head-to-head series/tie). Win rates use decisive fixtures only: draws are
# counted and reported but enter neither numerator nor denominator. A fixture
# is cross-region when both participants have a verified region under the same
# coding scheme and the regions differ; fixtures with either region unknown
# are excluded and counted. Regions from different schemes are not comparable:
# comparability is decided fixture by fixture, and pairs and per-region records
# are keyed by scheme, so a scope spanning several schemes is stratified rather
# than pooled (equal labels under two schemes stay separate) or dropped.

bridges_empty_region_pairs <- function() {
  data.frame(scope = character(), region_scheme = character(), region_a = character(), region_b = character(), fixtures = integer(),
    draws = integer(), decisive = integer(), wins_a = integer(), wins_b = integer(),
    win_rate_a = numeric(), status = character(), stringsAsFactors = FALSE)
}

bridges_empty_region_records <- function() {
  data.frame(scope = character(), region_scheme = character(), region = character(), cross_region_fixtures = integer(),
    draws = integer(), decisive = integer(), wins = integer(), losses = integer(),
    win_rate = numeric(), status = character(), stringsAsFactors = FALSE)
}

bridges_participant_regions <- function(participants) {
  if (is.null(participants)) return(NULL)
  required <- c("match_id", "player_id", "competitive_region", "region_scheme")
  if (!all(required %in% names(participants))) stop("Participant regions need columns: ", paste(required, collapse = ", "))
  x <- participants[, required, drop = FALSE]
  for (column in required) {
    x[[column]] <- trimws(as.character(x[[column]]))
    x[[column]][!is.na(x[[column]]) & !nzchar(x[[column]])] <- NA_character_
  }
  if (anyNA(x$match_id) || anyNA(x$player_id)) stop("Participant regions need match_id and player_id.")
  if (anyDuplicated(paste(x$match_id, x$player_id, sep = "\r"))) stop("Participant regions must have one row per fixture participant.")
  x$region_scheme[is.na(x$competitive_region)] <- NA_character_
  x
}

bridges_cross_region <- function(scope, matches, regions, min_decisive = 5L) {
  draw <- analysis_is_draw(matches)
  lookup <- function(player, field) {
    if (is.null(regions)) return(rep(NA_character_, nrow(matches)))
    regions[[field]][match(paste(matches$match_id, player, sep = "\r"),
                           paste(regions$match_id, regions$player_id, sep = "\r"))]
  }
  r1 <- lookup(matches$player1_id, "competitive_region"); r2 <- lookup(matches$player2_id, "competitive_region")
  s1 <- lookup(matches$player1_id, "region_scheme"); s2 <- lookup(matches$player2_id, "region_scheme")
  schemes <- sort(unique(c(s1[!is.na(r1)], s2[!is.na(r2)])))
  schemes <- schemes[!is.na(schemes)]
  known <- !is.na(r1) & !is.na(r2)
  comparable <- known & !is.na(s1) & !is.na(s2) & s1 == s2
  cross <- comparable & r1 != r2
  status_for <- function(decisive) ifelse(decisive >= min_decisive, "computed", "insufficient_decisive_fixtures")
  pairs <- bridges_empty_region_pairs(); records <- bridges_empty_region_records()
  if (any(cross)) {
    x <- data.frame(scheme = s1[cross], r1 = r1[cross], r2 = r2[cross], draw = draw[cross],
      winner_region = ifelse(draw[cross], NA_character_,
        ifelse(matches$winner_id[cross] == matches$player1_id[cross], r1[cross], r2[cross])),
      stringsAsFactors = FALSE)
    x$a <- pmin(x$r1, x$r2); x$b <- pmax(x$r1, x$r2)
    pair_key <- paste(x$scheme, x$a, x$b, sep = "\r")
    for (key in sort(unique(pair_key))) {
      y <- x[pair_key == key, , drop = FALSE]
      decisive <- sum(!y$draw); wins_a <- sum(y$winner_region == y$a[1], na.rm = TRUE)
      pairs <- rbind(pairs, data.frame(scope = scope, region_scheme = y$scheme[1], region_a = y$a[1], region_b = y$b[1],
        fixtures = nrow(y), draws = sum(y$draw), decisive = decisive, wins_a = wins_a, wins_b = decisive - wins_a,
        win_rate_a = if (decisive >= min_decisive) wins_a / decisive else NA_real_,
        status = status_for(decisive), stringsAsFactors = FALSE))
    }
    for (scheme in sort(unique(x$scheme))) {
      z <- x[x$scheme == scheme, , drop = FALSE]
      for (region in sort(unique(c(z$r1, z$r2)))) {
        y <- z[z$r1 == region | z$r2 == region, , drop = FALSE]
        decisive <- sum(!y$draw); wins <- sum(y$winner_region == region, na.rm = TRUE)
        records <- rbind(records, data.frame(scope = scope, region_scheme = scheme, region = region,
          cross_region_fixtures = nrow(y), draws = sum(y$draw), decisive = decisive, wins = wins, losses = decisive - wins,
          win_rate = if (decisive >= min_decisive) wins / decisive else NA_real_,
          status = status_for(decisive), stringsAsFactors = FALSE))
      }
    }
  }
  # The scope is "computed" only when some region or region pair reaches the
  # minimum on its own; decisive fixtures are never pooled across schemes.
  status <- if (!any(!is.na(c(r1, r2)))) "unavailable_no_sourced_regions"
    else if (!any(comparable) && any(known)) "mixed_region_schemes"
    else if (!sum(cross & !draw)) "no_decisive_cross_region_fixtures"
    else if (any(c(pairs$status, records$status) == "computed")) "computed"
    else "insufficient_decisive_fixtures"
  coverage <- data.frame(scope = scope, fixtures = nrow(matches),
    participants_with_region = sum(!is.na(c(r1, r2))), both_regions_known = sum(known),
    same_region = sum(comparable & r1 == r2), cross_region = sum(cross),
    cross_region_decisive = sum(cross & !draw), cross_region_draws = sum(cross & draw),
    region_unknown_excluded = sum(!known), scheme_mismatch_excluded = sum(known & !comparable),
    region_scheme = if (length(schemes)) paste(schemes, collapse = "|") else NA_character_,
    min_decisive = as.integer(min_decisive), status = status, stringsAsFactors = FALSE)
  rownames(pairs) <- NULL; rownames(records) <- NULL
  list(coverage = coverage, pairs = pairs, records = records)
}

# Run both parts for every scope produced by analyze_networks(). `matches`
# must be the same cutoff-eligible fixtures used to build those graphs, and
# `participants` the competitive-metadata participant table (or NULL).
bridge_analysis <- function(a, matches, participants = NULL, min_decisive = 5L) {
  regions <- bridges_participant_regions(participants)
  out <- list(players = bridges_empty_players(), summary = bridges_empty_summary(), coverage = NULL,
              pairs = bridges_empty_region_pairs(), records = bridges_empty_region_records())
  for (scope in names(a$graphs)) {
    b <- bridges_betweenness(scope, a$graphs[[scope]]$played)
    out$players <- rbind(out$players, b$players); out$summary <- rbind(out$summary, b$summary)
    selected <- if (scope == "combined") matches else matches[matches$game_edition == scope, , drop = FALSE]
    expected <- a$metrics$matches[a$metrics$scope == scope]
    if (length(expected) && nrow(selected) != expected) stop("Region fixtures for ", scope, " do not match the analysed network.")
    cr <- bridges_cross_region(scope, selected, regions, min_decisive)
    out$coverage <- rbind(out$coverage, cr$coverage)
    out$pairs <- rbind(out$pairs, cr$pairs); out$records <- rbind(out$records, cr$records)
  }
  rownames(out$summary) <- NULL; rownames(out$coverage) <- NULL
  out
}

bridges_status <- function(bridges) {
  combined <- bridges$coverage[bridges$coverage$scope == "combined", , drop = FALSE]
  computed <- bridges$summary$status == "computed"
  n_schemes <- if (nrow(combined) && !is.na(combined$region_scheme)) length(strsplit(combined$region_scheme, "|", fixed = TRUE)[[1]]) else 0L
  scheme_note <- if (n_schemes > 1L) paste0(" (", n_schemes, " coding schemes, kept separate)") else ""
  computed_records <- bridges$records$scope == "combined" & bridges$records$status == "computed"
  computed_pairs <- bridges$pairs$scope == "combined" & bridges$pairs$status == "computed"
  c(betweenness = paste0(sum(computed), "/", nrow(bridges$summary), " scopes have computed betweenness",
      if (all(computed)) "." else "; the others report an explicit status in summary.csv."),
    cross_region = if (!nrow(combined)) "No analysed scopes." else switch(combined$status,
      unavailable_no_sourced_regions = "Unavailable: no verified event-time competitive regions are available for these fixtures (#20), and country flags are not used as a substitute.",
      mixed_region_schemes = paste0("Not computed: every fixture with two verified regions pairs different coding schemes (", combined$region_scheme, "), which are not comparable."),
      no_decisive_cross_region_fixtures = paste0("Not computed: ", combined$participants_with_region, " fixture participants have a verified region (", combined$region_scheme, "), but no decisive fixture has two different verified regions under one scheme."),
      insufficient_decisive_fixtures = paste0("Not computed: ", combined$cross_region_decisive, " decisive cross-region fixtures have comparable sourced regions for both players", scheme_note, ", but no region or region pair reaches the minimum of ", combined$min_decisive, " on its own."),
      paste0(combined$cross_region_decisive, " decisive cross-region fixtures have comparable sourced regions for both players", scheme_note, "; ",
        sum(computed_records), " region win rate(s) and ", sum(computed_pairs), " region-pair win rate(s) reach the minimum of ", combined$min_decisive, ". ",
        combined$region_unknown_excluded, " of ", combined$fixtures, " fixtures are excluded for an unknown region",
        if (combined$scheme_mismatch_excluded) paste0(" and ", combined$scheme_mismatch_excluded, " for mismatched schemes") else "",
        ". These are small, selected samples, not estimates of regional strength.")))
}

write_bridge_figure <- function(a, bridges, output_dir, top_n = 10L) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(output_dir, "bridge-players.png")
  g <- a$graphs$combined$played
  p <- bridges$players[bridges$players$scope == "combined", , drop = FALSE]
  png(path, width = 2600, height = 1300, res = 160)
  on.exit(dev.off())
  if (!nrow(p) || !any(p$betweenness > 0)) {
    par(mar = c(2, 2, 4, 2)); plot.new(); title("Bridge players in the observed played network")
    text(.5, .5, "No player lies on a shortest path between two others at this cutoff")
    return(invisible(path))
  }
  layout(matrix(1:2, 1), widths = c(1.35, 1))
  at <- match(igraph::V(g)$name, p$player_id)
  share <- p$betweenness_normalized[at]
  top <- head(p[p$betweenness > 0, , drop = FALSE], top_n)
  label <- function(rows) ifelse(is.na(rows$handle), rows$player_id, rows$handle)
  set.seed(20261104)
  coords <- igraph::layout_with_fr(g, weights = NA)
  par(mar = c(1, 1, 5, 1))
  igraph::plot.igraph(g, layout = coords,
    vertex.label = ifelse(igraph::V(g)$name %in% top$player_id, label(p[at, ]), NA),
    vertex.size = 3 + 18 * sqrt(share / max(share)),
    vertex.color = ifelse(p$articulation_point[at], "#e07b39", "#9dd9df"),
    vertex.frame.color = ifelse(p$articulation_point[at], "#9c4a17", "#147d92"),
    vertex.label.cex = .8, vertex.label.color = "#17334b", vertex.label.dist = 1.3,
    edge.color = "#93a6b2", edge.width = 1 + log1p(igraph::E(g)$weight),
    main = "Combined played network: node size = normalised betweenness")
  mtext("Orange = articulation point (removal splits its component); leading betweenness labeled", side = 3, line = .4, cex = .8)
  par(mar = c(5, 10, 5, 2))
  barplot(rev(top$betweenness_normalized), names.arg = rev(label(top)), horiz = TRUE, las = 1, border = NA, xlim = c(0, max(top$betweenness_normalized) * 1.05),
    col = rev(ifelse(top$articulation_point, "#e07b39", "#147d92")),
    xlab = "Normalised betweenness (unweighted shortest paths)", main = paste0("Leading bridge players (top ", nrow(top), ")"))
  mtext(paste0(sum(p$articulation_point), " articulation points among ", nrow(p), " players; ties broken by player_id"), side = 3, line = .4, cex = .8)
  invisible(path)
}

write_cross_region_figure <- function(bridges, output_dir) {
  path <- file.path(output_dir, "cross-region-win-rates.png")
  rows <- bridges$records[bridges$records$scope == "combined" & bridges$records$status == "computed", , drop = FALSE]
  if (!nrow(rows)) { unlink(path); return(invisible(NULL)) }
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  png(path, width = 1500, height = 1000, res = 160); on.exit(dev.off())
  par(mar = c(5, 9, 5, 2))
  labels <- paste0(rows$region, " (", rows$wins, "-", rows$losses, ")")
  if (length(unique(rows$region_scheme)) > 1L) labels <- paste0(labels, "\n", rows$region_scheme)
  barplot(rev(rows$win_rate), names.arg = rev(labels), horiz = TRUE, las = 1, xlim = c(0, 1),
    col = "#147d92", border = NA, xlab = "Win rate in decisive cross-region fixtures",
    main = "Cross-region win rates (combined scope)")
  abline(v = .5, lty = 2, col = "#93a6b2")
  mtext(paste0("Sourced event-time regions, ", if (length(unique(rows$region_scheme)) == 1L) rows$region_scheme[1] else "compared within each coding scheme",
    "; draws excluded; regions below the fixture minimum omitted"), side = 3, line = .4, cex = .8)
  invisible(path)
}

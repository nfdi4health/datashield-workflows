# Checks the fixed core of an analysis plan and returns the problems found
# (character(0) if none), worded by `texts$plan`. Only what the workflow
# itself relies on is checked: the symbol, the studies with their server
# packages (shared ones from the top-level `packages`, expand_plan_studies()) (mock data, installs) and the variables (mock data). Steps only
# need a title and a unique id, and an optional `depends_on` may only name
# steps earlier in the plan; everything else in a step is free and goes
# to Claude as written. An optional `package-status` list may only use
# package_statuses(). An optional `mock-data` is `plan` or the name of a
# folder under utils/mock_data (check_project_mock_data() checks its
# files); an optional `studies` list in a step may only name the plan's
# servers. Unknown top-level entries are allowed. `types` are
# the variable types the settings allow; read_analysis_plan() has already
# set each known type's `kind`.
validate_analysis_plan <- function(plan, types, texts) {
  problems <- character(0)
  add <- function(key, ...) problems <<- c(problems, fill_template(texts$plan[[key]], list(...)))
  label <- function(key, name, section, index) {
    if (is.character(name)) {
      return(fill_template(texts$plan[[key]], list(NAME = name)))
    }
    fill_template(texts$plan$label_entry, list(SECTION = section, INDEX = index))
  }
  is_name <- function(x) is.character(x) && length(x) == 1 && identical(make.names(x), x)
  duplicated_of <- function(x) paste(unique(x[duplicated(x)]), collapse = ", ")
  # The text values of one field across a list of entries, skipping entries
  # that aren't lists or whose field isn't text.
  text_values <- function(entries, field) {
    values <- lapply(entries, function(e) {
      if (is.list(e) && is.character(e[[field]])) {
        return(e[[field]])
      }
      NULL
    })
    unlist(values)
  }

  if (!is_name(plan$symbol)) {
    add("symbol")
  }

  # Versions: one per package, in quotes (YAML reads an unquoted 6.10 as
  # the number 6.1: only quoted versions are exact).
  check_versions <- function(pkgs, l) {
    if (!is.list(pkgs) || is.null(names(pkgs))) {
      add("packages", LABEL = l)
      return(invisible())
    }
    bad <- names(pkgs)[!vapply(pkgs, function(v) (is.character(v) || is.numeric(v)) && length(v) == 1, logical(1))]
    if (length(bad) > 0) {
      add("one_version", LABEL = l, PACKAGES = paste(bad, collapse = ", "))
    }
    unquoted <- names(pkgs)[vapply(pkgs, is.numeric, logical(1))]
    if (length(unquoted) > 0) {
      add("version_quotes", LABEL = l, PACKAGES = paste(unquoted, collapse = ", "))
    }
  }
  # The packages shared by all studies (top-level `packages`).
  if (!is.null(plan$packages)) {
    check_versions(plan$packages, "packages")
  }
  # Packages of single studies (`study-specific-packages`): only the plan's
  # studies, each with its packages and versions.
  specific <- plan$`study-specific-packages`
  if (!is.null(specific)) {
    servers_known <- vapply(plan$studies, function(s) if (is.list(s) && is.character(s$server)) s$server else NA_character_, character(1))
    if (!is.list(specific) || is.null(names(specific))) {
      add("study_specific", NAMES = "not a mapping of study names")
    } else {
      unknown <- setdiff(names(specific), servers_known)
      if (length(unknown) > 0) {
        add("study_specific", NAMES = paste(unknown, collapse = ", "))
      }
    }
  }

  studies <- plan$studies
  if (!is.list(studies) || length(studies) == 0) {
    add("no_studies")
  } else {
    for (i in seq_along(studies)) {
      s <- studies[[i]]
      l <- label("label_study", s$server, "studies", i)
      if (!is_name(s$server)) {
        add("server_name", LABEL = l)
      }
      pkgs <- s$packages
      if (!is.list(pkgs) || length(pkgs) == 0 || is.null(names(pkgs)) || any(!nzchar(names(pkgs)))) {
        add("packages", LABEL = l)
      } else if (!isTRUE(s$expanded)) {
        check_versions(pkgs, l)
      } else if (!is.null(s$own_packages)) {
        check_versions(s$own_packages, l)
      }
    }
    servers <- text_values(studies, "server")
    if (anyDuplicated(servers)) {
      add("duplicate_servers", NAMES = duplicated_of(servers))
    }
  }

  variables <- plan$variables
  if (!is.list(variables) || length(variables) == 0) {
    add("no_variables")
  } else {
    for (i in seq_along(variables)) {
      v <- variables[[i]]
      problems <- c(problems, check_plan_variable(v, label("label_variable", v$name, "variables", i), types, texts))
    }
    names_seen <- text_values(variables, "name")
    if (anyDuplicated(names_seen)) {
      add("duplicate_variables", NAMES = duplicated_of(names_seen))
    }
  }

  steps <- plan$steps
  if (!is.list(steps) || length(steps) == 0) {
    add("no_steps")
  } else {
    for (i in seq_along(steps)) {
      s <- steps[[i]]
      if (!is.list(s) || !is.character(s$title) || !nzchar(s$title)) {
        add("step_title", LABEL = label("", NULL, "steps", i))
      } else if (!is.character(s$id) || !grepl("^[A-Za-z0-9_-]+$", s$id)) {
        add("step_id", TITLE = s$title)
      }
    }
    ids <- text_values(steps, "id")
    if (anyDuplicated(ids)) {
      add("duplicate_steps", NAMES = duplicated_of(ids))
    }
    # depends_on: ids of steps earlier in the plan (scripts run in plan order)
    for (i in seq_along(steps)) {
      s <- steps[[i]]
      if (!is.list(s) || !"depends_on" %in% names(s) || is.null(s$depends_on)) {
        next
      }
      deps <- unlist(s$depends_on)
      earlier <- text_values(steps[seq_len(i - 1)], "id")
      if (!is.character(deps) && length(deps) > 0) {
        add("depends_on", TITLE = s$title, STEPS = paste(deps, collapse = ", "))
      } else if (length(setdiff(deps, earlier)) > 0) {
        add("depends_on", TITLE = s$title, STEPS = paste(setdiff(deps, earlier), collapse = ", "))
      }
    }
  }

  # studies: the servers a step runs on (default: all); the analyst's choice
  servers <- text_values(plan$studies, "server")
  for (s in plan$steps) {
    if (!is.list(s) || !"studies" %in% names(s)) {
      next
    }
    chosen <- unlist(s$studies)
    if (!is.character(chosen) || length(chosen) == 0 || anyDuplicated(chosen) || length(setdiff(chosen, servers)) > 0) {
      add("step_studies", TITLE = s$title %||% s$id %||% "?", SERVERS = paste(servers, collapse = ", "))
    }
  }

  mock <- plan$`mock-data`
  if (!is.null(mock) && !(is.character(mock) && length(mock) == 1 && grepl("^[A-Za-z0-9][A-Za-z0-9._-]*$", mock))) {
    add("mock_data")
  }

  statuses <- plan$`package-status`
  if (!is.null(statuses) && (!is.character(unlist(statuses)) || !all(unlist(statuses) %in% package_statuses()))) {
    add("package_status", ALLOWED = paste(package_statuses(), collapse = ", "), FOUND = paste(unlist(statuses), collapse = ", "))
  }

  problems
}

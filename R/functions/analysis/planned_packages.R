# The packages the analysis may use although the study servers don't have
# them yet ("planned", user 2026-11-13/12-01): drafted and tested with them
# in DSLite, so the analyst can ask the data owners for exactly what the
# scripts need. From the plan's `planned-packages` (name: version, or a
# list of names; "" or no version = the current one) plus the boxes ticked
# in the bot's open pull request (read_package_boxes()); a box unticked
# there takes the package out again, unless the analyst wrote it into the
# plan themselves (the line the bot writes ends with `line_marker`,
# update_plan_planned_packages()). Packages the studies already have are
# left out. Returns a named character vector: name -> version ("" for the
# current one), sorted by name.
planned_packages <- function(plan, plan_lines, boxes, installed_on_studies, line_marker) {
  from_plan <- plan$`planned-packages`
  versions <- character(0)
  if (is.list(from_plan) && !is.null(names(from_plan))) {
    versions <- vapply(from_plan, function(v) if (is.null(v)) "" else as.character(v)[1], character(1))
  } else if (length(from_plan) > 0) {
    versions <- setNames(rep("", length(unlist(from_plan))), as.character(unlist(from_plan)))
  }
  # Written by the bot (from a ticked box): an unticked box takes it out.
  by_bot <- any(grepl("^planned-packages:", plan_lines) & endsWith(trimws(plan_lines), line_marker))
  if (by_bot) {
    versions <- versions[!names(versions) %in% boxes$unticked]
  }
  for (p in setdiff(boxes$ticked, names(versions))) {
    versions[[p]] <- ""
  }
  versions <- versions[!names(versions) %in% installed_on_studies]
  if (length(versions) == 0) {
    return(setNames(character(0), character(0)))
  }
  versions[order(names(versions))]
}

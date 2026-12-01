# The provenance of a bot's report: which Claude models, prompt templates,
# config files, release of datashield-workflows and other tools (e.g. the
# analysis bot's dsAnalysis) produced it (record_provenance(),
# workflow_release()), as one small visible line and a hidden marker for
# later reading (the outcome record, dev-notes/feedback-loop.md):
#   <!-- bot-suggest-provenance: {"commit":…,"version":…,"model":{…},"prompt":{…},"config":{…},"tool":{…}} -->
# The visible line names the release ("datashield-workflows v1.2.3
# (3538f52)"), so a reader can tell later what ran, also behind @main.
provenance_footer <- function() {
  reg <- getOption("bot.provenance")
  get_kind <- function(kind) if (is.environment(reg)) reg[[kind]] %||% list() else list()
  release <- workflow_release()
  data <- list(commit = release$commit, version = release$version, model = get_kind("model"),
               prompt = get_kind("prompt"), config = get_kind("config"), tool = get_kind("tool"))
  models <- unique(unlist(data$model))
  tools <- vapply(names(data$tool), function(n) sprintf(" · %s %s", n, data$tool[[n]]), character(1))
  visible <- sprintf("<sub>Made with %s · prompts %s · config %s · datashield-workflows %s%s</sub>",
    if (length(models) > 0) paste(models, collapse = ", ") else "no Claude call",
    short_hash(data$prompt), short_hash(data$config), release$label, paste(tools, collapse = ""))
  json <- jsonlite::toJSON(data, auto_unbox = TRUE)
  json <- gsub("--", "-\\u002d", json, fixed = TRUE)  # an HTML comment can't hold "--"
  c(visible, sprintf("<!-- bot-suggest-provenance: %s -->", json))
}

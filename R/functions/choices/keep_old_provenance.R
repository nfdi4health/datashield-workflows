# Puts the provenance of the run that made the report back into a report
# rebuilt after a box change (`new`, lines), taken from the description it
# replaces (`old`, lines): rebuilding calls no Claude, so the fresh footer
# would say "no Claude call" and the outcome record would store that.
# Without an old footer the new one stays.
keep_old_provenance <- function(new, old) {
  is_visible <- function(x) startsWith(x, "<sub>Made with ")
  is_marker <- function(x) startsWith(x, "<!-- bot-suggest-provenance: ")
  old_visible <- old[is_visible(old)]
  old_marker <- old[is_marker(old)]
  if (length(old_visible) > 0) {
    new[is_visible(new)] <- old_visible[1]
  }
  if (length(old_marker) > 0) {
    new[is_marker(new)] <- old_marker[1]
  }
  new
}

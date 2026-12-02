test_that("log_claude_code_usage() lists refused tool calls", {
  result <- list(num_turns = 3, usage = list(input_tokens = 1, output_tokens = 2),
    permission_denials = list(list(tool_name = "Bash"), list(tool_name = "Bash"), list(tool_name = "Write")))
  expect_message(log_claude_code_usage(result, "test"), "3 tool call\\(s\\) refused by the permission rules: Bash \\(2\\), Write \\(1\\)")
  expect_no_message(log_claude_code_usage(list(num_turns = 1), "test"), message = "refused")
})

test_that("log_claude_code_usage() shows the refused Bash commands", {
  result <- list(num_turns = 1, permission_denials = list(list(tool_name = "Bash", tool_input = list(command = "cd .agent &&  Rscript x.R"))))
  expect_message(log_claude_code_usage(result, "test"), "refused: cd .agent && Rscript x.R", fixed = TRUE)
})

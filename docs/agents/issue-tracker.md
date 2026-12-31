# GitHub Issues

File requests as issues, never PRs. Before filing each session, run `gh repo view --json nameWithOwner`. Confirm any target other than `zachjustice/swangin-v2`. Explain closures in a comment first.

Use native sub-issues and blockers or prefix child bodies with `Part of #<parent>` and `Blocked by: #<blocker>`. Wait for all blockers to close.

Wayfinder is the issue workflow for work split across child issues. The map is the parent issue, labeled `wayfinder:map`. Keep notes, decisions, questions and ordered child links there. Use a task list if sub-issues are unavailable.

Label each child `wayfinder:<type>` using `research`, `prototype`, `grilling` (a requirements interview) or `task`. In map order, claim the first open, unassigned child with no blockers. Comment on the child with the answer, close it and link the summary on the map.

# GitHub Issues

Use `gh` in this repo. Before the first issue creation each session, run
`gh repo view --json nameWithOwner`. If the target differs from
`zachjustice/swangin-v2`, confirm it with the user before filing.

- Publish issues and specs with `gh issue create --title "..." --body-file -`.
- Fetch a ticket with `gh issue view <n> --json number,title,body,labels,comments`.
- List open issues with `gh issue list --state open`. Filter with `--label`.
- Change labels with `gh issue edit <n> --add-label ...` or `--remove-label ...`.
- Explain a closure with `gh issue comment <n> --body "..."` before `gh issue close <n>`.

**PRs as a request surface: no.**

## Relationships

Use `gh issue edit <parent> --add-sub-issue <child>` and
`gh issue edit <child> --add-blocked-by <blocker>`. If unavailable, put
`Part of #<parent>` and `Blocked by: #<blocker>` at the top of the child body.
Work can start once every blocker is closed. Check native open blockers with
`gh api repos/{owner}/{repo}/issues/<n> --jq .issue_dependencies_summary.blocked_by`.

## Wayfinder

Keep one `wayfinder:map` issue with notes, decisions and open questions.
Link child issues in map order and label each `wayfinder:<type>` using
`research`, `prototype`, `grilling` or `task`. If sub-issues are unavailable,
keep a task list on the map. Claim the first open, unassigned, unblocked
child in map order with `gh issue edit <n> --add-assignee @me`.
Comment with the answer, close the child and add a summary and link to the map.

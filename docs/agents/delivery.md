# Deliver a change

For a small fix, reproduce the problem, fix it and check both the failing case and a related case that should stay the same.

For larger changes, keep one short note in `build/NAME/`. Track the goal, decisions, evidence and next check. If several people or agents contribute, name an owner for each part and review the result together. When the user requests approval at a milestone, show the options and wait for their choice before proceeding.

1. **Set the goal.** What should players notice? What should stay the same? Check [past decisions](../../README.md#development) before changing approved motion.
2. **Save a baseline.** Check the working diff and save relevant inputs before editing. Pick cases that show both the intended change and any likely side effects. Keep other conditions the same.
3. **Explore.** Compare distinct approaches at gameplay speed and distance in daylight. Use side views and close-ups to explain what you see. Label sketches so reviewers can tell them apart from gameplay.
4. **Implement.** Work directly unless independent parts can proceed in parallel. Run the quickest check that could catch a mistake. For movement, watch how the character enters and leaves the action.
5. **Review.** For substantial redesigns, start a fresh independent critic at each meaningful milestone, including the choice of direction, implementation and integration. Use `fork_turns="none"` and ask for review only. Send the goal, constraints, success criteria and paths to the evidence. Leave out your preference and earlier verdicts. Ask what breaks, how to reproduce it and what remains untested. For smaller changes, use a critic when the risk warrants it.
6. **Refine.** Verify findings and have the owner fix them. Bring back the same critic for retries at that milestone. Recheck only what changed.
7. **Integrate.** Try the combined result in normal play (`godot --path game -- --no-save`) or run the changed tool. Run `make check`. Report what passed, what the user approved and what remains unverified. Keep changes local unless authorized to publish.

## Choose a check

Run `make import` in each new worktree and after asset changes.

- Use `tools/check.sh --list` to find automated checks. Run the relevant ones with `tools/check.sh ID ...`.
- Use `tools/evidence.py drills` to find repeatable actions to [record and compare](evidence.md). Use `make animations` to inspect poses in Godot.
- For gameplay changes, inspect `make rally`. Run `tools/evidence.py profile NAME` with the window visible to verify 60 FPS. Check resolution, scaling and power in `summary.json`. Recorded movies run at a fixed rate.
- For menus, use `make interface ARGS=--current RESOLUTION=800x450` or `make interface` for all sizes.

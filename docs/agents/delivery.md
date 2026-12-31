# Deliver a change

**When to use this file**

Follow this guide for changes to gameplay, physics, animations, poses, assets, environments, audio or UI. Skip it for changes limited to documentation or tests.

For a small fix, reproduce the problem, fix it and check both the failing case and a related case that should stay the same.

For larger changes, keep one short note in `build/NAME/`. Track the goal, decisions, evidence and next check. Split independent work when useful, name an owner for each part and review the result together. Reuse a review across skills when the build and criteria match. Honor requested approval points by showing the options and waiting for the user's choice.

1. **Set the goal.** What should players notice or be able to do? Name the intended change and what must stay true. Check [past decisions](../../README.md#development). For example, a new jump arc can change the time to apex while the [legs still switch places once in midair](../art/jump/decisions.md).
2. **Capture a reference before editing.** Check the working diff and pick cases that expose the change and likely side effects. Save the inputs with the reference capture so you can repeat each case under the same conditions.
3. **Explore.** For open creative work, credit references and explain what they teach. Compare ideas that differ in how they solve the problem. Use the target scene's camera, pace and lighting. Label sketches and use diagnostic views where they help explain an observation.
4. **Implement.** Run the quickest check that could catch a mistake. When correctness depends on keeping two values in sync, look for one source or an automated check. Keep unrelated refactors separate.
5. **Review.** For substantial redesigns, start a fresh independent critic at each meaningful milestone, including the choice of direction, implementation and integration. Use `fork_turns="none"` and ask for review only. Send the goal, constraints, success criteria and paths to the evidence. Leave out your preference and earlier verdicts. Ask what breaks, how to reproduce it and what remains untested. For smaller changes, use a critic when the risk warrants it.
6. **Refine.** Verify findings and have the owner fix them. Bring back the same critic for retries at that milestone. Recheck only what changed.
7. **Integrate.** Try the combined result in normal play (`godot --path game -- --no-save`) or run the changed tool. Run `make check`. Report what passed, what the user approved and what remains unverified. Keep changes local unless authorized to publish.

## Choose a check

Match the evidence to the claim. Movement data recorded each physics tick can establish when an input took effect. Watch the action in play to judge whether the player could anticipate the contact and see the body absorb it while still in control.

Run `make import` in each new worktree and after asset changes. Check the [README](../../README.md) for the target arena's route, asset generators and capture options.

- Use `tools/check.sh --list` to find automated checks. Run the relevant ones with `tools/check.sh ID ...`.
- Use `tools/evidence.py drills` to find repeatable actions to [record and compare](evidence.md). Use `make animations` to inspect poses in Godot.
- For gameplay changes, inspect a replay of the affected route (`make rally` for Three Oaks) and [verify 60 FPS in live play](evidence.md#performance).
- For menus, use `make interface ARGS=--current RESOLUTION=800x450` or `make interface` for all sizes.

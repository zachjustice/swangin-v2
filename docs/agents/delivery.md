# Deliver a change

For a small fix, reproduce it, make the change and check the failing case plus a neighbor. Combine steps when one comparison answers them. For uncertain design or material risk, use the full loop below. A mixed issue, model and motion change shares one lead and one review per milestone.

1. **Intent.** Name the player-visible result, protected action and acceptance criteria. Link approved decisions. Start at chase distance in daylight. Use profile and close-ups to explain what happens at speed.
2. **Baseline.** Inspect the working diff. Save relevant dirty inputs with the reference before editing. Match rig, trajectory, scene, controls, rate, camera, lighting and display settings except for the intended change. Pick cases and expected differences now.
3. **Explore.** Reproduce a defect or compare distinct physical ideas under those conditions. Label sketches, studio poses, recorded play and live runs. Pause at each requested approval gate with the comparison and tradeoff.
4. **Implement.** Work directly by default. Split only separable work. Integrate dependencies first. Run the cheapest discriminating check, then render the affected action, boundary and control.
5. **Challenge.** For substantial redesigns, start a fresh independent read-only critic at each meaningful milestone (direction, implementation and integration) (`fork_turns="none"`). For smaller changes, seek independent criticism where risk warrants it. Honor requested model and effort. Send goal, constraints, criteria and raw paths in under 150 words. Omit preferences and prior verdicts. Ask for the strongest counterexample, adjacent transition, protected control and gaps. Require impact, location and repro. Count a review covering this build and criteria once.
6. **Refine and decide.** Verify findings. The owner fixes by default. Bring back that milestone’s critic for retries. Respect explicit role separation. The user decides taste at requested gates. Record the decision and reopen only affected criteria when evidence changes.
7. **Integrate.** Try changed paths and edges through normal play (`godot --path game -- --no-save`) or the changed tool. Run focused checks then `make check`. Report evidence, approvals and unverified scope. Keep work local unless publication is authorized.

For multi-step work keep one short note in `build/NAME/`. Update rows in place. Resume from the next check and one brief or sheet. Keep logs on disk and quote only the first failure. Preserve lasting choices with reproduction steps in [art](../art/).

| Criterion or decision | Status and source | Owner | Matched evidence | Risk or next check |
| --- | --- | --- | --- | --- |

## Choose a check

Run `make import` per worktree and after asset changes. Use `tools/check.sh --list` for check IDs. Lab drills use a separate vocabulary.

| Player action | Lab drills | Checks |
| --- | --- | --- |
| [Running jump](../art/jump/decisions.md) | stride, grapple control | motion poses animations |
| [Standing jump](../art/standing-jump/decisions.md) or drop | single, fall, drift | motion feedback |
| [Running swing](../art/grapple/arc/decisions.md), reversal, recast | grapple, held, swing | poses quick-cast release |
| Ranger grip or gear | grapple, held, stride (sprint), dash (burst) | cast poses motion |
| Tree or perch | trunk, mantle, rail | grove boughs decks traverse view |

- [Named traces, movies, comparisons and galleries](evidence.md). Use `make animations` for live rig inspection.
- Gameplay changes also need `make rally`. Verify 60 FPS with a visible `tools/evidence.py profile NAME`. Check resolution, scaling and power in summary.json. Fixed-rate movies cannot establish performance.
- Menu changes use `make interface ARGS=--current RESOLUTION=800x450` or `make interface` for all sizes.

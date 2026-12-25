---
name: create-game-asset
description: Create or update game assets with delegated implementation, independent adversarial review, and in-game verification. Use when the user wants a big change to game assets.
---

# Create a game asset 

The lead agent owns the final result. Use the user's brief and references, project conventions, and existing behavior to define what success looks like. Identify what should change and which nearby behaviors and visual qualities should be preserved. Use the project's normal asset pipeline, gameplay entry points, and available checks.

1. **Delegate implementation.** Spawn one or more implementing sub-agent(s) with the brief, references, acceptance criteria, and relevant project guidance. If more implementers would help, give them distinct areas of ownership and coordinate integration. Ask implementers to report changed files, evidence, and any gaps.
2. **Commission independent adversarial review.** Spawn a separate, read-only review agent. Give it the original brief and references, the integrated changes, and the means to inspect and run them. Ask it to actively try to disprove the acceptance criteria using the actual deliverable. Require an explicit approval or changes requested, with locations, evidence, and reproduction steps where applicable.
   - For visuals, check reference fidelity, silhouette and readability at gameplay camera angles and distances, and appearance under representative lighting and in motion. For characters, also check outfit fit, clipping, rigging, and animation. Check import and scene integration where relevant.
   - For mechanics, exercise the normal gameplay loop, relevant edge cases and state transitions, and interactions with adjacent systems. Check controls, feedback, and animation when they affect play. Compare against existing behavior outside the requested change.
3. **Fix and re-review.** Have the implementer address actionable findings. Return the revised integrated result to an independent reviewer to verify fixes and look for regressions. Repeat until the reviewer explicitly approves the version being delivered. Send any subsequent material changes back through review.
4. **Verify the result as lead.** Personally run the relevant project checks and play or exercise the integrated change in the game through its normal entry point. Look at assets in context and in motion and exercise mechanics through representative play. Confirm the requested outcome and check for visual and gameplay regressions. If this pass finds a problem, reopen the fix and review loop.

Report what shipped, the independent review outcome, and what you personally verified. If tooling or a concrete blocker prevents independent review or in-game verification, name the missing check and the blocker and state what remains unverified.

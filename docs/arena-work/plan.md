# Canopy Adventure team board

One player, three bots. Work in the shared checkout. Preserve unrelated work. Prefer the simplest correct code. Check renders from multiple angles, including gameplay views. Use the user's images for style and keep original characters and setting. No commits. The coordinator runs make check, multi-angle captures and profiling. Run targeted headless scripts with separate logs under build/ as needed.

| Owner | Scope | Paired critic | State |
| --- | --- | --- | --- |
| motion | High aim, targeting, tree contact and matching tests | grove | Approved in review-motion.md |
| grove | Giant playable forest, varied routes and clear center, forest geometry and tests | art | Approved in review-grove.md |
| art | Cohesive stylized visuals, shader, lighting and character treatment | motion | Approved in review-art.md |

Each owner maintains a separate motion.md, grove.md or art.md here. Record contracts, risks, tests, revisions and answers to reviews. Each critic writes a separate review-OWNER.md here. Challenge the plan early, then inspect actual changes and failure cases, request corrections and verify them. Send messages to your partner when ready and after each review. Report to the coordinator. Stay available for follow-up. Read the other files for dependencies.

Grove owns grove.gd and forest*.gd geometry, forest tests and new arena layout code. Art owns shaders, valley.gd, explorer visuals, scenery styling and UI styling. Motion owns input, camera, movement, collision response, targeting and controls/gameplay tests. Coordinate any shared files directly before editing. Keep anchor and collision data consistent across systems. Do not overwrite existing art sources or reference captures. 

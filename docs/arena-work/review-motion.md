# Review of motion

First pass. chase.gd changes pitch during collision recovery and follow. Exercise actual held manual input at a deck and in free air, verify the world ray and player movement basis after recoil, and ensure contact with deck trusses does not count as a tree jump. Heartwood currently combines bark and deck geometry. Watch for free energy from repeating a contact jump on one wall or pulling into a wall with a tether. Confirm unchanged winch and southwest escape cases in forest_collision.gd.

Round two. Reviewed the manual aim override and bark plant. Aim captures at intermediate and vertical pitches show the player fading without a camera obstruction and skyward targeting at the new maximum. A short hook plus release after a bark plant could consume a stale jump. Requested invalidating the window on hook launch and checking for lost dash speed on glancing contact. Requested a real new-ring aim case and truss and repeated jump checks.

Round three. Motion shortened the jump window for fast glances, cleared it on hook or dash and preserved rising trajectories. The revised demo landed the recovery on frame 720 and finished the round. Reviewed gameplay.gd cases for deck structure, one jump per landing, sideways velocity, overhead casting and steering while swinging. All 390 gameplay checks passed with the tilted high rings. Approved.

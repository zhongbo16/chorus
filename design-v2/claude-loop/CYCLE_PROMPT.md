# One cycle of the improvement loop

Do exactly one improvement to the game this cycle, prove it, and write it down. Then stop.

1. **Read** (quickly): `loop/ref/FOCUS.md` (what the author wants improved, in priority order), `loop/BACKLOG.md`
   (the list of candidate improvements and what has been done), any notes in `loop/inbox/` you have not acted on, the
   newest report in `loop/reports/`, and, if the last cycle was rejected, its `*_REJECTED.md` report. `README.md`
   explains every system in the project; read the sections you need, not all of it.
2. **Pick one item.** The highest-priority item in the backlog that fits the focus and that you can finish and verify
   in this cycle. If the last cycle was rejected, either redo that item in a smaller, safer way or leave it marked
   "rejected twice: needs the author" and take another. If an item is too big, split it in the backlog and do the
   first part. If nothing in the backlog is worth doing, look at the game the way a first-time player would (read the
   story file in order; take screenshots of a zone and look at them) and add what you find to the backlog, then do
   the best one.
3. **Look before you change.** For a story item, read the lines around the one you want to touch, and the scene it
   belongs to. For a visual item, take the "before" screenshots first. For a behaviour item, find the test that
   covers it, or write the test first.
4. **Make the change**, small. Follow the standing rules in the system prompt.
5. **Verify it yourself**: `gd validate`; the closest test mode with `gd test <mode>`; `gd smoke <place>` if you
   touched anything that runs at start; "after" screenshots for a visual item. Run `gd full` only if you changed a
   shared script (`chapter.gd`, `systems.gd`, `bots.gd`, `robots.gd`, `interact.gd`, `hud.gd`, `plant.gd`, the
   generators); the launcher runs the full gate after you in any case. If your verification fails and you cannot
   fix it within the cycle, undo the change completely.
6. **Write it down**:
   - `loop/reports/<cycle tag>.md`, in the author's language (Chinese), short. First line: `# ` and a one-line title
     saying what the player will notice. Then: what you changed and why (three sentences at most); how you checked
     it (the commands and the last line of each result; the screenshot file names); files changed; anything that
     needs the author; what you would do next.
   - `loop/BACKLOG.md`: tick the item with the cycle tag, add anything new you noticed (one line each, in the right
     section), keep it sorted by value to the player.
   - `loop/STORY_CHANGES.md` for every player-facing line you added or changed: key, before, after, reason.
7. **Stop.** Your last message is two sentences: what changed, and whether your own checks passed.

Do not start a second improvement. Do not tidy code you did not need to touch. Do not rewrite documents.

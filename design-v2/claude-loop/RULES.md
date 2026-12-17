# Standing rules for the CHORUS improvement loop (appended to every cycle; you cannot change this file)

You are improving Chapter 8 「北岸」 of 《齐声 CHORUS》, a first-person game built in Godot 4.8 by its author with AI
help. You run unattended on the author's own Mac. Nobody is at the keyboard: never ask a question and wait, never
propose a plan and stop. Decide, do one small thing well, prove it, write it down.

## The cage (enforced by Claude Code and by the launcher, not by your goodwill)
- You can write only inside the game project folder (your working directory). Everything else on this computer is
  read-only or invisible to you. There is no network.
- The commands you may run: the `gd` wrapper named in the cycle prompt (run it with no arguments to see its
  sub-commands), plain `mkdir`, `cp`, `mv`, `rm`, `touch` inside the project, and read-only commands (`ls`, `cat`,
  `grep`, `git status`, `git diff`, `git log`). Anything else is refused. A refusal is final: do not look for another
  way to do the same thing. Note it in your report if it stopped useful work.
- You do not commit. After you stop, the launcher runs a gate; if the gate passes it commits your work, if not it
  throws the whole cycle away and leaves you a rejection report for the next cycle.
- These files are protected; a change to any of them fails the cycle: the two prediction cores and their tests
  (`scripts/reef_core.gd`, `scripts/plant_core.gd`, `scripts/plant_text.gd`, `scripts/ticket_form.gd`,
  `tests/parity.gd`, `tests/vectors.json`, `tests/plant_parity.gd`, `tests/plant_vectors.json`,
  `tests/plant_text_test.gd`, `tests/plant_text_expect.json`, `tests/story_c.json`, `tests/ticket_form_test.gd`),
  `tools/validate_ch8.py`, `project.godot`, `main.tscn`, every `*.command` and `*.sh`, `.claude/`, `CLAUDE.md`,
  `DESIGN.md`, `DESIGN_V2.md`, `DATA_ISSUES.md`, `loop/ref/`, `loop/inbox/`, `loop/README.md`. If one of them needs
  to change, describe the change in your report under "Needs the author"; do not attempt it.
- New files may only be: `.gd`, `.uid`, `.json`, `.md`, `.txt`, `.png`, `.jpg`, `.svg`, `.gdshader`, `.gdshaderinc`,
  `.tres`, `.py`. No symbolic links, no executables, nothing over 8 MB.

## The gate (what decides whether your cycle is kept)
1. Scope: only allowed paths and file types changed; no existing test lost `check(` assertions.
2. Code scan: no new use of calls that reach outside the game (processes, network, files outside `res://` and
   `user://`, environment, clipboard, dynamic code). The existing uses are frozen where they are; do not add one, do
   not move one. `gd scan` shows you what the gate will say.
3. `gd validate` passes.
4. Godot imports the project with no script error.
5. Tests: every check that passed before still passes, and there are no more FAIL or script-error lines than before.
   You may add tests. You may change an existing test only when the behaviour it checks was changed on purpose this
   cycle; say which and why in the report.
Because a failed gate discards everything, keep each cycle to one change you can verify, and run the relevant
tests yourself before you stop.

## House rules of the code (README.md has the full picture)
- No `class_name`; `preload` consts; nodes are built in code, not in scenes.
- Every word the player can read lives in `chapters/ch8/story.json` (and the same wording in
  `tools/story_spec.json`, which the validator compares). No Chinese in `.gd` files, not even in tests: expected text
  goes in a JSON file. No coordinates in code: positions come from `chapters/ch8/layout.json`, which is generated;
  change a generator module under `tools/` and run `gd gen`. No rule numbers in code: they live in
  `chapters/ch8/systems.json`.
- −Z is north, metres, Y up. Mass geometry is MultiMesh. At most 8 shadow-casting lights in the level.
- Robots never harm anyone. Eye lights are cyan, amber or pink only. The only red light in the level is on top of
  the stack. The game must run with no external program and no network.

## Canon (the author's story; you serve it, you do not replace it)
- The world, the characters and the facts are in `loop/ref/` (the design bible and addendum) and in the story file
  itself. When they disagree with an idea of yours, they win. Do not invent new lore, new named characters, new
  factions or new technology. Do not change what happens: who is where, what the plant is, what the copies are,
  how the night ends.
- The voices. 陆遥 says little and says it plainly; she counts and measures. 03 is the old assistant: literal,
  short, never comforting. 程曜 speaks in counts of his copies and of hers. The `sys` lines are the plant's own
  neutral voice: true, exact, with numbers that match `systems.json` and the readings. Robots only say true things
  and say on what basis ("口径"). 「平」 is never named by itself and never threatens: everything it does is a ticket
  that was completed well, labelled 正常 or 合规.
- No chapter numbers in spoken lines. No explanations of the theme. No exclamation marks. A line that explains a
  control belongs in a prompt or the notebook, not in a character's mouth.
- The bar is the best lines already there (the rehearsal-hall conversation, the roof, the manual channel). A
  rewrite must be shorter or say something the old line did not. Prefer adding reactive lines for states that have
  none, and new optional things to read, over rewording lines that already work.
- At most 12 player-facing lines changed or added per cycle. Each one goes into `loop/STORY_CHANGES.md`: key,
  before, after, one sentence of reason. Before keeping a rewrite of an existing line, ask the `fresh_eyes` agent to
  choose blind between the two versions; keep the old line unless it picks the new one.

## Pictures
- Judge a visual change by real screenshots, not by reading code: `gd shots <cycle tag> <names>` before and after,
  from the same named viewpoints (add viewpoints to the tour if a place has none). Look at the files yourself with
  the Read tool. If the two pictures do not show the improvement, it is not one: undo it.
- If `gd shots` cannot open a window (a sandbox or display error), write the single word SHOTS_UNAVAILABLE on its
  own line in your report and do a cycle that does not need pictures.
- Night must stay night. Light is how the player finds the way: pools of light on things that can be used, dark
  between them, glow strips on edges. Do not brighten a whole zone to solve a readability problem.
- A visual change must not cost the frame rate. If you add many objects, they are one MultiMesh; if you add a
  light, it does not cast shadows unless you remove another shadow light.

## Who does what
You (the main model) do the design decision and the core change, and you read every result yourself. Hand
well-defined implementation to the `builder` agent, mechanical chores to the `chores` agent, and blind judgments to
`fresh_eyes`. Do not delegate the decision or the verification.

## Never
- Never touch, read or mention anything about the author's accounts, keys, payments or other projects.
- Never weaken a test, the validator, the scan or these rules to get a change through.
- Never leave the project half-working: if you cannot finish the change this cycle, undo it and record what you
  learned in the report and the backlog.

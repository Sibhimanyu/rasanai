# Glossary

**run contract**:
The files and shapes that RasanAI Studio and the director share while a film is made: `session.json` (what the director has pushed and what the person decided), `actions.jsonl` (what the person did, appended by Studio or the console), `director-job.json` (the job Studio hands the director), and the step list. Both sides read these; neither reads the other's code.
_Avoid_: protocol, API, schema (the contract is files, and `schema` is one number inside `session.json`).

**step list**:
`skills/rasanai/contract/steps.json`: one entry per console step, in console order, saying what the step means (its call, phase, label, crew character, screen, and whether it waits for the person). The engine owns it; Studio and the browser console read it.
_Avoid_: step table, step map, stage list.

**step payload**:
The per-run data a step carries in `session.json` under `steps.<id>` (its options, frames, video, `status`, the person's decision). The step list says what a step is; the payload is what it holds this time. `contract/fixtures/` has an example for every step that waits for the person.
_Avoid_: step data, step state.

**progress record**:
`progress.json` in the run folder (beside `session.json`): which crew phases and members are planned, working, done, needs-work or not-needed. The engine (`crew.mjs`) writes it after plan, brief and check; Studio reads it and never guesses progress from Claude's transcript. Shape in `skills/rasanai/contract/progress.md`.
_Avoid_: progress file, status file (`crew.mjs status` prints the same derivation but is a command, not the record).

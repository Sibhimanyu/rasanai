# Step payloads

The payload is what a step carries in `session.json` under `steps.<id>`. `scripts/lib/payloads.mjs` is the owner: `shapePayload(stepId, payload, {status?, partial?})` returns `{payload, warnings}`. This file only lists the keys; the code is the definition.

`console.mjs push` shapes every push and **never rejects** one. It fills the defaults consumers rely on, coerces obvious slips (a number for text, `"30"` for 30, one object for a list), keeps unknown keys untouched and stores the result. What it had to fix is in **`steps.<id>.warnings`** (a list of short sentences, replaced on every push, absent when the payload was clean) and on the pusher's stderr as `payload warning: ...`. A step that is not `awaiting` is never warned about missing lists; a `--merge` or decision-only push is shaped only where it speaks (nothing is filled). Steps with no shape (`research`, `build`) pass through.

Every shaped step may also carry `status` (`awaiting|working|done|skipped`), `question`, `context`, `decision` (text) and `recommended` (an id). Lists below default to `[]`; **need** means an awaiting push without it gets a warning.

| Step | Keys |
|---|---|
| `brief` | `fields` (need; `subject length_s kind aspect destination narration brand_name use_brand ...`), `choices`, `captures`, `findings`, `needs_source`; `budget`, `format`, `formats` are added by `console.mjs` |
| `brand` | `brand` (need; `roles` `{}`, `fonts`, `warnings`), `board` |
| `route` | `options` (need; `{id, label, why}`) |
| `footage` | `clips` (need) |
| `story` | `stories` (need; each `id`, `beats` defaulting `[]`), `boards` (derived from the stories' `shots` when not pushed) |
| `direction` | `gallery`, `suggestions` (legacy) |
| `films` | `films` (need; `{id, angle, title, ...}`) |
| `concept` | `options` (need) |
| `scenes` | `scenes` (need), `target_s`, `transition_default` (`"cut"`), `narrated` (`true`), `transitions` |
| `look` | `styles` (need unless `films` is pushed), `films`, `hook`, `sub` |
| `motion` | `cells` (need), `adjectives`, `tasting` |
| `styleframes` | `frames` (need unless `images` or `concepts`), `heroes`, `sheet`, `unplaced_moments`, or the per-concept review `concepts` (status chosen from the gates) |
| `animatic` | `scenes` (need), `music` and `voice` (objects; `alternatives` default `[]`), `video`, `audio`, `angles` |
| `reel` | `timeline` (need), `overlays`, `clips`, `video`; `captions`, `edl` as given |
| `transitions` | `menu`, `cells` (need) |
| `voice`, `music` | `options` (need), `unavailable` |
| `keyframes` | `issues`, `board` |
| `storyboard` | `frames` (need unless `boards`, `timeline` or `sheet`), `sheet` |
| `plan` | `shape`, `stated`, `agent` |
| `render`, `final` | `video` or `videos` (need), `poster`, `studio`, `scenes`, `versions`, `changes`, `duration`, `version` |

Full prose for the keys' meaning stays in `references/console.md`; one example per step is in `fixtures/`.

## The director job (`brief`)

Studio writes `<run>/director-job.json` before it starts the director: `{executable, arguments, cwd}` for `director-driver.mjs`, plus an optional **`brief`** object. When a headless run's first `console.mjs` command finds no `session.json` and the job has a `brief`, the engine seeds the session: `steps.brief` working with `fields`, `current: "brief"`, `title`, one activity "Reading your brief" and `working` "Reading your brief…" (`briefSeedSession` in `payloads.mjs`). An existing `session.json` is never touched (a resume). No job file or no `brief` (the browser console) behaves as before.

| `brief` key | Becomes |
|---|---|
| `title` | session `title` (default `RasanAI`) |
| `subject` | `fields.subject`, trimmed. Empty or missing: a plain session with no brief step |
| `length_s` | `fields.length_s` (default 45) |
| `aspect` | `fields.aspect` (default `16:9`) |
| `format` | `fields.format` (`{tile, option, scope?}`), and `kind` below |
| `kind` | `fields.kind`, only together with `format` |
| `brand` | `fields.brand_name` and `fields.use_brand: true`, when not empty |
| `sound` | `fields.sound` (the sound direction object), and `narration` below |
| `narration` | `fields.narration`, only together with `sound` (Studio sends it when the person set voiceover explicitly) |

`fixtures/seeded/` is a job and the session it seeds; `contract-check.mjs` verifies they match.

# Progress record

`progress.json` in the run folder, beside `session.json`. The engine owns it: `scripts/crew.mjs` rewrites it (atomically, tmp + rename) after `plan`, after each `brief` and after each `check`, from `crew/plan.json` and `crew/ledger.jsonl`. Studio reads it instead of guessing progress from Claude's transcript; nobody else writes it. A failed write is a warning on stderr, never a failed command. `scripts/lib/progress.mjs` builds it, and `crew.mjs status` uses the same derivation.

```json
{ "version": 1, "updated": "<ISO time>", "phase": "concepts",
  "phases":  [{ "phase": "research", "state": "done" }],
  "members": [{ "role": "script-writer", "key": "Sure", "phase": "concepts", "state": "working", "started": "<ISO>", "finished": null }] }
```

- `phases` and `members` are in plan order. `key` is null for a member with no key.
- Member `state`: `planned` (no ledger row yet), `working` (briefed, not checked), `done` (check accepted), `needs-work` (check failed, unverified or unanswered), `not-needed` (a conditional member nothing asked for).
- Phase `state`: `planned` (every member planned), `done` (every needed member done), otherwise `working`.
- `phase` (top level): the first phase working, else the first planned, else the last done; null when there is no plan.
- `started` is the member's first `brief` row time; `finished` the time of its last non-brief row (null while working or planned).
- Unknown fields must be ignored by readers; `version` changes only for breaking shape changes.

`fixtures/progress/progress.json` is an example; `contract-check.mjs` validates its shape and states.

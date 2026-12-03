# Run contract

`steps.json` is the only owner of what a console step means: its call (`stage`), `phase`, `label`, `crew`
character, `screen` and whether it `awaits` the person. Engine, browser console and Studio read it; none keeps a copy.
`scripts/lib/steps.mjs` loads it; `scripts/contract-check.mjs` validates it and `fixtures/`.

`screen` for `look` and `direction` is conditional on the payload: `styles` (look) or `films` (direction) opens the
look screen, otherwise a panel.

The five Swift tables disagreed on how `build`, `styleframes`, `keyframes` and `storyboard` are staged
(and the browser called `animatic` "Animatic" where Studio says "Storyboard"); the list records the chosen values.

What a step carries per run (its payload) and the `brief` in `director-job.json` are in `payloads.md`; `scripts/lib/payloads.mjs` shapes them.

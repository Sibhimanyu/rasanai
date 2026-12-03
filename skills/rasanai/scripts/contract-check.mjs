#!/usr/bin/env node
// Checks the run contract's step list (contract/steps.json) and its shared fixtures (contract/fixtures/<name>/session.json).
// Zero dependencies, fast. Prints one JSON object; exit 0 when ok, 1 when not.
//   node contract-check.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "contract");
const errors = [];
const err = (m) => errors.push(m);
const readJSON = (f) => { try { return JSON.parse(fs.readFileSync(f, "utf8")); } catch (e) { err(`${path.relative(DIR, f)}: ${e.message}`); return null; } };

const FIELDS = { id: "string", stage: "string", phase: "string", label: "string", crew: "string", screen: "string", awaits: "boolean" };
const STAGES = ["brief", "story", "look", "animatic", "final", "minor"];
const list = readJSON(path.join(DIR, "steps.json"));
const steps = list && Array.isArray(list.steps) ? list.steps : [];
if (list && list.version !== 1) err("steps.json: version must be 1");
if (list && !Array.isArray(list.steps)) err("steps.json: steps must be an array");
const ids = new Set();
for (const [i, s] of steps.entries()) {
  const where = `steps[${i}]${s && s.id ? ` (${s.id})` : ""}`;
  if (!s || typeof s !== "object") { err(`${where}: not an object`); continue; }
  for (const [k, t] of Object.entries(FIELDS)) {
    if (typeof s[k] !== t) err(`${where}: ${k} must be a ${t}`);
    else if (t === "string" && !s[k]) err(`${where}: ${k} is empty`);
  }
  for (const k of Object.keys(s)) if (!(k in FIELDS)) err(`${where}: unknown field ${k}`);
  if (typeof s.stage === "string" && !STAGES.includes(s.stage)) err(`${where}: stage ${s.stage} is not one of ${STAGES.join(", ")}`);
  if (ids.has(s.id)) err(`${where}: duplicate id`);
  ids.add(s.id);
}
// console.mjs runs its CLI on import, so read its STEPS from the source: it must derive them from steps.json (same ids, same order by construction)
// or, if someone writes a literal array again, that literal must equal the step list
const src = fs.readFileSync(path.join(DIR, "..", "scripts", "console.mjs"), "utf8");
const decl = src.match(/export const STEPS = ([^\n]*);/);
const order = steps.map((s) => s && s.id);
if (!decl) err("console.mjs: no `export const STEPS` found");
else if (decl[1].startsWith("[")) { let lit = null; try { lit = JSON.parse(decl[1]); } catch { /* not JSON */ } if (JSON.stringify(lit) !== JSON.stringify(order)) err("console.mjs STEPS literal differs from steps.json (same ids, same order)"); }
else if (!/^STEP_LIST\.map\(/.test(decl[1]) || !/STEP_LIST = JSON\.parse\(fs\.readFileSync\([^\n]*steps\.json/.test(src)) err("console.mjs STEPS must be derived from contract/steps.json");

const fixtures = [];
const fx = path.join(DIR, "fixtures");
for (const name of fs.existsSync(fx) ? fs.readdirSync(fx).sort() : []) {
  const f = path.join(fx, name, "session.json");
  if (!fs.existsSync(f)) { if (fs.statSync(path.join(fx, name)).isDirectory()) err(`fixtures/${name}: no session.json`); continue; }
  fixtures.push(name);
  const s = readJSON(f);
  if (!s) continue;
  if (typeof s !== "object" || Array.isArray(s) || typeof s.steps !== "object" || !s.steps) { err(`fixtures/${name}: session.json needs a steps object`); continue; }
  for (const id of [...Object.keys(s.steps), ...(s.current ? [s.current] : [])]) if (!ids.has(id)) err(`fixtures/${name}: unknown step id ${id}`);
  if (name !== "new" && !(s.steps[name] && s.steps[name].status === "awaiting" && s.current === name)) err(`fixtures/${name}: must be a session where ${name} is awaiting and current`);
}
for (const s of steps) if (s && s.awaits && !fixtures.includes(s.id)) err(`awaiting step ${s.id} has no fixture`);
if (!fixtures.includes("new")) err("fixtures/new (brand-new session) is missing");

console.log(JSON.stringify({ ok: !errors.length, steps: steps.length, fixtures: fixtures.length, errors }, null, 2));
process.exit(errors.length ? 1 : 0);

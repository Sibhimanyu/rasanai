#!/usr/bin/env node
// Checks the run contract's step list (contract/steps.json) and its shared fixtures (contract/fixtures/<name>/session.json).
// Zero dependencies, fast. Prints one JSON object; exit 0 when ok, 1 when not.
//   node contract-check.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { STEPS } from "./lib/steps.mjs";
import { shapePayload, briefSeedSession } from "./lib/payloads.mjs";
import { MEMBER_STATES, PHASE_STATES } from "./lib/progress.mjs";

const DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "contract");
const errors = [];
const err = (m) => errors.push(m);

// The browser console gets the list injected at this placeholder; without it the page silently shows no steps.
const PAGE = path.resolve(DIR, "..", "console", "index.html");
if (!fs.readFileSync(PAGE, "utf8").includes("/*__RASANAI_STEPS__*/[]")) err("console/index.html: step-list placeholder /*__RASANAI_STEPS__*/[] is missing");
const readJSON = (f) => { try { return JSON.parse(fs.readFileSync(f, "utf8")); } catch (e) { err(`${path.relative(DIR, f)}: ${e.message}`); return null; } };

const FIELDS = { id: "string", stage: "string", phase: "string", label: "string", crew: "string", screen: "string", awaits: "boolean" };
const STAGES = ["brief", "story", "look", "animatic", "final"]; // the browser console groups steps into exactly these five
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
// the engine reads its step ids from the same module, so this is the order console.mjs uses
if (JSON.stringify(STEPS) !== JSON.stringify(steps.map((s) => s && s.id))) err("lib/steps.mjs STEPS differ from steps.json");

const fixtures = [];
const fx = path.join(DIR, "fixtures");
for (const name of fs.existsSync(fx) ? fs.readdirSync(fx).sort() : []) {
  if (name === "progress") continue; // the progress record fixture is checked below, it is not a session
  const f = path.join(fx, name, "session.json");
  if (!fs.existsSync(f)) { if (fs.statSync(path.join(fx, name)).isDirectory()) err(`fixtures/${name}: no session.json`); continue; }
  fixtures.push(name);
  const s = readJSON(f);
  if (!s) continue;
  if (typeof s !== "object" || Array.isArray(s) || typeof s.steps !== "object" || !s.steps) { err(`fixtures/${name}: session.json needs a steps object`); continue; }
  for (const id of [...Object.keys(s.steps), ...(s.current ? [s.current] : [])]) if (!ids.has(id)) err(`fixtures/${name}: unknown step id ${id}`);
  for (const [id, p] of Object.entries(s.steps)) {
    // every fixture payload is already in shaped form (the seeded brief is deliberately minimal, so it is only held to no warnings): shaping it changes nothing, says nothing, and doing it twice is the same as once
    const r = shapePayload(id, p), r2 = shapePayload(id, r.payload);
    if (r.warnings.length) err(`fixtures/${name}: ${id} payload is not in shaped form: ${r.warnings.join("; ")}`);
    if (name !== "seeded" && JSON.stringify(r.payload) !== JSON.stringify(p)) err(`fixtures/${name}: ${id} payload changes when shaped (regenerate the fixture)`);
    if (JSON.stringify(r2.payload) !== JSON.stringify(r.payload) || r2.warnings.length) err(`fixtures/${name}: shapePayload is not idempotent for ${id}`);
  }
  if (name === "seeded") {
    // a session seeded from the director job's `brief`: exactly what briefSeedSession makes of fixtures/seeded/director-job.json
    const job = readJSON(path.join(fx, name, "director-job.json"));
    const stamp = s.updated;
    if (job && JSON.stringify({ ...briefSeedSession(job.brief || {}, stamp), schema: 1 }) !== JSON.stringify(s)) err("fixtures/seeded: session.json is not what briefSeedSession makes of director-job.json");
    if (!(s.steps.brief && s.steps.brief.status === "working" && s.current === "brief")) err("fixtures/seeded: brief must be working and current");
    continue;
  }
  if (name !== "new" && !(s.steps[name] && s.steps[name].status === "awaiting" && s.current === name)) err(`fixtures/${name}: must be a session where ${name} is awaiting and current`);
}
for (const s of steps) if (s && s.awaits && !fixtures.includes(s.id)) err(`awaiting step ${s.id} has no fixture`);
if (!fixtures.includes("new")) err("fixtures/new (brand-new session) is missing");

// the progress record (contract/progress.md): fixtures/progress/progress.json
{
  const p = readJSON(path.join(fx, "progress", "progress.json"));
  const W = "fixtures/progress/progress.json";
  const isTime = (v) => v === null || (typeof v === "string" && !Number.isNaN(Date.parse(v)));
  if (!p || typeof p !== "object" || Array.isArray(p)) err(`${W}: missing or not an object`);
  else {
    if (p.version !== 1) err(`${W}: version must be 1`);
    if (!isTime(p.updated) || p.updated === null) err(`${W}: updated must be an ISO time`);
    if (!Array.isArray(p.phases) || !Array.isArray(p.members)) err(`${W}: phases and members must be arrays`);
    else {
      const names = new Set();
      for (const [i, ph] of p.phases.entries()) {
        if (!ph || typeof ph.phase !== "string" || !ph.phase) err(`${W}: phases[${i}].phase must be a non-empty string`);
        else names.add(ph.phase);
        if (!ph || !PHASE_STATES.includes(ph.state)) err(`${W}: phases[${i}].state must be one of ${PHASE_STATES.join(", ")}`);
      }
      if (p.phase !== null && !names.has(p.phase)) err(`${W}: phase must be null or one of phases[].phase`);
      for (const [i, m] of p.members.entries()) {
        if (!m || typeof m.role !== "string" || !m.role) err(`${W}: members[${i}].role must be a non-empty string`);
        if (m && m.key !== null && typeof m.key !== "string") err(`${W}: members[${i}].key must be a string or null`);
        if (!m || !names.has(m.phase)) err(`${W}: members[${i}].phase must name one of phases[]`);
        if (!m || !MEMBER_STATES.includes(m.state)) err(`${W}: members[${i}].state must be one of ${MEMBER_STATES.join(", ")}`);
        if (!m || !isTime(m.started) || !isTime(m.finished)) err(`${W}: members[${i}].started and finished must be ISO times or null`);
      }
    }
  }
}

console.log(JSON.stringify({ ok: !errors.length, steps: steps.length, fixtures: fixtures.length, errors }, null, 2));
process.exit(errors.length ? 1 : 0);

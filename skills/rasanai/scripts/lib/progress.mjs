// The progress record: one derivation of "where is the crew" from crew/plan.json + crew/ledger.jsonl, shared by
// `crew.mjs status` and the file Studio reads (<run>/progress.json, beside session.json). Zero dependencies.
import fs from "node:fs";
import path from "node:path";

export const MEMBER_STATES = ["planned", "working", "done", "needs-work", "not-needed"];
export const PHASE_STATES = ["planned", "working", "done"];

// status's own words for a member's last ledger row
export const statusState = (r) => (!r ? "planned" : r.event === "brief" ? "dispatched" : r.event === "ok" ? "accepted" : "needs work");
const RECORD_STATE = { planned: "planned", dispatched: "working", accepted: "done", "needs work": "needs-work", "not needed": "not-needed" };
export const recordState = (s) => RECORD_STATE[s] || "planned";

const keyOf = (role, key) => `${role}|${key || ""}`;

// phases[].members[] with status's states, plus members outside the plan and the next unfinished phase.
// needed(member) -> false marks a conditional member that is not needed.
export function derive(plan, rows, needed = () => true) {
  const last = new Map(), first = new Map();
  for (const r of rows) {
    const k = keyOf(r.role, r.key);
    last.set(k, r);
    if (r.event === "brief" && !first.has(k)) first.set(k, r.t || null);
  }
  const phases = plan && Array.isArray(plan.phases)
    ? plan.phases.map((ph) => ({ phase: ph.phase, members: (ph.dispatch || []).map((x) => { const r = last.get(keyOf(x.role, x.key)); return { role: x.role, key: x.key, state: needed(x) ? statusState(r) : "not needed", problems: r && r.problems, started: first.get(keyOf(x.role, x.key)) || null, finished: r && r.event !== "brief" ? r.t || null : null }; }) }))
    : [];
  const inPlan = (r) => plan && Array.isArray(plan.phases) && plan.phases.some((ph) => (ph.dispatch || []).some((x) => x.role === r.role && String(x.key || "") === String(r.key || "")));
  const extra = [...last.values()].filter((r) => !inPlan(r)).map((r) => ({ role: r.role, key: r.key, state: statusState(r) }));
  const next = phases.find((ph) => ph.members.some((m) => m.state !== "accepted" && m.state !== "not needed")) || null;
  return { phases, extra, next, last };
}

// A phase with no live members is done only once every earlier phase is done, so a later empty phase never reads done early.
function phaseState(members, earlierDone) {
  const live = members.filter((m) => m.state !== "not-needed");
  if (!live.length) return earlierDone ? "done" : "planned";
  if (live.every((m) => m.state === "done")) return "done";
  if (live.every((m) => m.state === "planned")) return "planned";
  return "working";
}

export function buildRecord(plan, rows, needed, now = new Date()) {
  const d = derive(plan, rows, needed);
  const members = [], phases = [];
  for (const ph of d.phases) {
    const ms = ph.members.map((m) => ({ role: m.role, key: m.key || null, phase: ph.phase, state: recordState(m.state), started: m.started, finished: m.finished }));
    members.push(...ms);
    phases.push({ phase: ph.phase, state: phaseState(ms, phases.every((p) => p.state === "done")) });
  }
  const cur = phases.find((p) => p.state === "working") || phases.find((p) => p.state === "planned") || phases[phases.length - 1] || null;
  return { version: 1, updated: now.toISOString(), phase: cur ? cur.phase : null, phases, members };
}

// atomic: tmp file in the same folder, then rename
export function writeRecord(file, record) {
  const tmp = `${file}.${process.pid}.tmp`;
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(tmp, JSON.stringify(record, null, 2) + "\n");
  fs.renameSync(tmp, file);
}

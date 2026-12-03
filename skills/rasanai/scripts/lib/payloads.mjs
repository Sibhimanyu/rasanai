// Step payloads (contract/payloads.md): the one owner of what a step carries in session.json under steps.<id>.
// One shaping function per step that waits for the person; each fills the defaults Studio and the browser console rely on,
// coerces obvious type slips, keeps unknown extra keys, and says what it had to fix. Zero dependencies.
//
//   shapePayload(stepId, payload, { status?, partial? }) -> { payload, warnings: string[] }
//
// `status` is the status the step is pushed with (else payload.status, else awaiting); a step that is not awaiting (done, working,
// skipped) is never told it lacks its options. `partial: true` is a --merge or decision-only push: only keys present are coerced,
// nothing is filled (a fill would overwrite what the merge keeps). A step with no shape here passes through unchanged.
// Never throws and never rejects: a malformed payload is shaped as far as it can be and warned about.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const SKILL_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const STATUSES = ["awaiting", "working", "done", "skipped"];
const isObj = (x) => x !== null && typeof x === "object" && !Array.isArray(x);
const str = (x) => (x == null ? "" : String(x));
const readJSON = (p, d) => { try { return JSON.parse(fs.readFileSync(p, "utf8")); } catch { return d; } };
const kindOf = (v) => (v === null ? "null" : Array.isArray(v) ? "a list" : typeof v === "object" ? "an object" : `a ${typeof v}`);

// A shaper for one payload: `p` is a copy of the pushed payload, edited in place; `warn` collects what was fixed.
function kit(stepId, input, ctx) {
  const p = { ...input };
  const warnings = [];
  const partial = !!ctx.partial;
  const status = STATUSES.includes(ctx.status) ? ctx.status : STATUSES.includes(p.status) ? p.status : "awaiting";
  const asks = status === "awaiting"; // only then is a missing list a problem
  const warn = (m) => warnings.push(`${stepId}.${m}`);
  const has = (k) => p[k] !== undefined && p[k] !== null;
  const k = {
    p, warnings, warn, has, asks, partial,
    // a text field: numbers and booleans become text, null is dropped, an object is left and warned about
    text(key) {
      if (p[key] === null) { delete p[key]; return; }
      if (p[key] === undefined || typeof p[key] === "string") return;
      if (isObj(p[key]) || Array.isArray(p[key])) { warn(`${key}: expected text, got ${kindOf(p[key])}; left as is`); return; }
      warn(`${key}: expected text, got ${kindOf(p[key])}; made text`); p[key] = String(p[key]);
    },
    // an identifier (recommended, version): text or a number; null is dropped
    id(key) { if (p[key] === null) delete p[key]; else if (p[key] !== undefined && typeof p[key] !== "string" && typeof p[key] !== "number") { warn(`${key}: expected an id, got ${kindOf(p[key])}; made text`); p[key] = isObj(p[key]) && p[key].id != null ? String(p[key].id) : String(p[key]); } },
    num(key) {
      if (p[key] === null) { delete p[key]; return; }
      if (p[key] === undefined || typeof p[key] === "number" && Number.isFinite(p[key])) return;
      const n = typeof p[key] === "string" && p[key].trim() !== "" ? Number(p[key]) : NaN;
      if (Number.isFinite(n)) { warn(`${key}: expected a number, got "${p[key]}"; made a number`); p[key] = n; }
      else { warn(`${key}: expected a number, got ${kindOf(p[key])}; dropped`); delete p[key]; }
    },
    // a yes/no flag; `dflt` fills it when absent (unless partial)
    bool(key, dflt) {
      if (p[key] === null) delete p[key];
      if (p[key] === undefined) { if (dflt !== undefined && !partial) p[key] = dflt; return; }
      if (typeof p[key] === "boolean") return;
      const t = String(p[key]).trim().toLowerCase();
      if (["true", "yes", "on", "1"].includes(t)) { warn(`${key}: expected true or false, got ${kindOf(p[key])}; made true`); p[key] = true; }
      else if (["false", "no", "off", "none", "0", ""].includes(t)) { warn(`${key}: expected true or false, got ${kindOf(p[key])}; made false`); p[key] = false; }
      else { warn(`${key}: expected true or false, got ${kindOf(p[key])}; dropped`); delete p[key]; }
    },
    // a list. Missing: filled with [] (warned when `need` and the step is awaiting). One object instead of a list is wrapped.
    // `each(item, index)` shapes every entry; entries that are not objects are dropped when `objects` is set.
    list(key, { need = false, objects = false, each } = {}) {
      if (p[key] === null) delete p[key];
      if (p[key] === undefined) {
        if (partial) return;
        p[key] = [];
        if (need && asks) warn(`${key}: missing, ${stepId} needs a list of ${key}; set to []`);
        return;
      }
      if (!Array.isArray(p[key])) {
        if (isObj(p[key])) { warn(`${key}: expected a list, got an object; wrapped in a list`); p[key] = [p[key]]; }
        else { warn(`${key}: expected a list, got ${kindOf(p[key])}; set to []`); p[key] = []; }
      }
      if (objects) {
        const kept = p[key].filter(isObj);
        if (kept.length !== p[key].length) warn(`${key}: ${p[key].length - kept.length} entr${p[key].length - kept.length > 1 ? "ies were" : "y was"} not an object; dropped`);
        p[key] = kept;
      }
      if (each) p[key] = p[key].map((item, i) => each(item, i));
    },
    // a list of text; non-text entries are made text
    texts(key, opts = {}) {
      k.list(key, opts);
      if (Array.isArray(p[key]) && p[key].some((x) => typeof x !== "string")) { warn(`${key}: entries must be text; made text`); p[key] = p[key].map((x) => (typeof x === "string" ? x : isObj(x) ? JSON.stringify(x) : str(x))); }
    },
    // an object; missing is filled with `dflt` (a fresh copy)
    obj(key, { need = false, dflt } = {}) {
      if (p[key] === null) delete p[key];
      if (p[key] === undefined) {
        if (partial) return;
        if (dflt !== undefined) p[key] = JSON.parse(JSON.stringify(dflt));
        if (need && asks) warn(`${key}: missing, ${stepId} needs ${key}${dflt !== undefined ? "; set to {}" : ""}`);
        return;
      }
      if (!isObj(p[key])) { warn(`${key}: expected an object, got ${kindOf(p[key])}; ${dflt !== undefined ? "set to {}" : "dropped"}`); if (dflt !== undefined) p[key] = JSON.parse(JSON.stringify(dflt)); else delete p[key]; }
    },
    // an entry that must carry an id (text): a number becomes text, a missing one is made from its position
    withId(prefix) {
      return (item, i) => {
        if (!isObj(item)) return item;
        if (item.id === undefined || item.id === null || item.id === "") { warn(`entry ${i + 1} has no id; set to ${prefix}${i + 1}`); return { ...item, id: `${prefix}${i + 1}` }; }
        return typeof item.id === "string" ? item : { ...item, id: String(item.id) };
      };
    },
    // the fields every step may carry
    common() {
      if (p.status !== undefined && !STATUSES.includes(p.status)) { warn(`status: "${str(p.status)}" is not one of ${STATUSES.join(", ")}; dropped`); delete p.status; }
      for (const t of ["question", "context", "decision"]) k.text(t);
      k.id("recommended");
    },
  };
  return k;
}

// ---- shared pieces ------------------------------------------------------------------------------------------------

// `options: [{id, label, ...}]` pick lists (route, concept, voice, music): ids are text, a label falls back to the title or the id
function pickList(k, key = "options", { need = true, prefix = "o" } = {}) {
  const withId = k.withId(prefix);
  k.list(key, { need, objects: true, each: (o, i) => withId(o, i) });
}

// ---- one shaping function per step that awaits the person ---------------------------------------------------------

function shapeBrief(k) {
  const { p } = k;
  k.obj("fields", { need: true, dflt: {} });
  if (isObj(p.fields)) {
    const f = { ...p.fields };
    if (f.length_s !== undefined && f.length_s !== null && typeof f.length_s !== "number") {
      const n = typeof f.length_s === "string" && f.length_s.trim() !== "" ? Number(f.length_s) : NaN;
      if (Number.isFinite(n)) { k.warn(`fields.length_s: expected a number, got "${f.length_s}"; made a number`); f.length_s = n; }
      else { k.warn("fields.length_s: not a number; dropped"); delete f.length_s; }
    }
    for (const t of ["subject", "kind", "aspect", "destination", "brand_name"]) if (typeof f[t] === "number") { k.warn(`fields.${t}: expected text; made text`); f[t] = String(f[t]); }
    if (f.use_brand !== undefined && typeof f.use_brand !== "boolean") { k.warn("fields.use_brand: expected true or false; made a flag"); f.use_brand = ["true", "yes", "1"].includes(String(f.use_brand).toLowerCase()); }
    p.fields = f;
  }
  k.obj("choices");
  k.list("captures", { objects: true });
  k.list("findings");
  k.bool("needs_source");
}
const shapeBrand = (k) => {
  k.obj("brand"); // no brand reference in the project: stays absent (Studio then offers "Carry on without it")
  if (isObj(k.p.brand)) {
    const b = { ...k.p.brand };
    if (b.roles === undefined || b.roles === null) { if (!k.partial) b.roles = {}; } else if (!isObj(b.roles)) { k.warn("brand.roles: expected an object; set to {}"); b.roles = {}; }
    for (const key of ["fonts", "warnings"]) {
      if (b[key] === undefined || b[key] === null) { if (!k.partial) b[key] = []; } else if (!Array.isArray(b[key])) { k.warn(`brand.${key}: expected a list; set to []`); b[key] = []; }
    }
    k.p.brand = b;
  }
  k.text("board");
};
const shapeRoute = (k) => pickList(k, "options", { prefix: "o" });
const shapeFootage = (k) => k.list("clips", { need: true, objects: true });

// story: `boards` is one entry per concept; with none pushed it is derived from the stories' own shots[]. Old fields stay.
function storyBoards(k) {
  const { p } = k;
  const idx = (f, key) => { try { return Object.fromEntries((readJSON(path.join(SKILL_DIR, f), {})[key] || []).map((x) => [x.id, x.name])); } catch { return {}; } };
  const moveNames = idx("library/moves/index.json", "moves"), worldNames = idx("library/styles/atlas/index.json", "styles");
  const shotOf = (sh, i) => {
    const o = { id: str(sh.id) || `s${String(i + 1).padStart(2, "0")}`, t: Number.isFinite(Number(sh.t)) ? Number(sh.t) : null, ...(sh.image ? { image: str(sh.image) } : {}), words: str(sh.words), move: str(sh.move), carrier_state: str(sh.carrier_state), transition: str(sh.transition), ...(sh.see ? { see: str(sh.see) } : {}) };
    if (o.move && moveNames[o.move]) o.move_name = moveNames[o.move];
    return o;
  };
  const stories = Array.isArray(p.stories) ? p.stories : [];
  const boards = (Array.isArray(p.boards) ? p.boards : []).filter(isObj).map((b) => ({ ...b, concept: str(b.concept || b.id), shots: (Array.isArray(b.shots) ? b.shots : []).filter(isObj).map(shotOf) })).filter((b) => b.concept);
  if (!boards.length) {
    for (const st of stories.filter((x) => isObj(x) && Array.isArray(x.shots) && x.shots.length)) {
      boards.push({ concept: str(st.id), image: str(st.board_image || st.board || st.story_board) || undefined, shots: st.shots.filter(isObj).map(shotOf), style_world: st.style_world, carrier: st.carrier, signature_moment: st.signature_moment, sound_mode: st.sound_mode });
    }
  }
  for (const b of boards) { const st = stories.find((x) => isObj(x) && str(x.id) === b.concept); if (st && b.style_world == null && st.style_world != null) b.style_world = st.style_world; }
  for (const b of boards) { const w = typeof b.style_world === "string" ? b.style_world : null; if (w && worldNames[w]) b.style_world_name = worldNames[w]; }
  if (boards.length) p.boards = boards; else delete p.boards;
}
function shapeStory(k) {
  const { p } = k;
  const withId = k.withId("s");
  k.list("stories", { need: true, objects: true, each: (s, i) => { const o = withId(s, i); return { ...o, beats: Array.isArray(o.beats) ? o.beats : o.beats == null ? (k.partial ? o.beats : []) : (k.warn(`stories[${i}].beats: expected a list; set to []`), []) }; } });
  if (k.partial && !("stories" in p) && !("boards" in p)) return;
  storyBoards(k);
}

const shapeDirection = (k) => { k.list("gallery"); k.list("suggestions"); };
const shapeFilms = (k) => k.list("films", { need: true, objects: true, each: k.withId("f") });
const shapeConcept = (k) => pickList(k, "options", { prefix: "c" });
function shapeScenes(k) {
  const withId = k.withId("sc");
  k.list("scenes", { need: true, objects: true, each: (s, i) => { const o = withId(s, i); if (o.duration !== undefined && typeof o.duration !== "number") { const n = Number(o.duration); return Number.isFinite(n) && o.duration !== "" && o.duration !== null ? { ...o, duration: n } : (({ duration, ...rest }) => rest)(o); } return o; } });
  k.num("target_s");
  k.text("transition_default");
  if (!k.partial && k.p.transition_default === undefined) k.p.transition_default = "cut";
  k.bool("narrated", true);
  if (k.has("transitions")) k.texts("transitions");
}
function shapeLook(k) {
  const { p } = k;
  // the look screen is `styles` (the Look step) or `films` (the older single-step flow)
  const hasFilms = Array.isArray(p.films) && p.films.length > 0;
  if (!hasFilms || k.has("styles")) k.list("styles", { need: !hasFilms, objects: true, each: k.withId("l") });
  if (k.has("films")) k.list("films", { objects: true, each: k.withId("f") });
  k.text("hook"); k.text("sub");
}
const shapeMotion = (k) => { k.text("tasting"); k.list("cells", { need: true, objects: true, each: k.withId("m") }); k.texts("adjectives"); };
function shapeStyleframes(k, ctx) {
  const { p } = k;
  // per-concept review: 3 hero frames each + the juror's verdict. Every gate passed -> an optional review that closes itself
  // (nothing asked); any gate failed or no gate yet -> it waits for Approve / Rework unless the push names a status.
  if (Array.isArray(p.concepts)) {
    p.concepts = p.concepts.filter(isObj).map((c, i) => ({ ...c, id: String(c.id ?? c.concept ?? `concept-${i + 1}`), frames: (Array.isArray(c.frames) ? c.frames : []).filter(isObj).slice(0, 3) }));
    try { const wn = Object.fromEntries((readJSON(path.join(SKILL_DIR, "library/styles/atlas/index.json"), {}).styles || []).map((x) => [x.id, x.name])); for (const c of p.concepts) if (typeof c.style_world === "string" && wn[c.style_world]) c.style_world_name = wn[c.style_world]; } catch {}
    const gated = p.concepts.length > 0 && p.concepts.every((c) => isObj(c.gate) && (c.gate.ok === true || c.gate.action === "build"));
    if (gated && !ctx.status && !p.status) { p.status = "done"; p.optional_review = true; p.auto_continued = true; }
    else if (!ctx.status && !p.status) p.status = "awaiting";
  }
  const concepts = Array.isArray(p.concepts) && p.concepts.length > 0;
  // `frames` is the per-board form; `images` + `captions` the older one; `concepts` the per-concept review
  if (!(k.has("images") || concepts)) k.list("frames", { need: true, objects: true, each: k.withId("f") });
  else if (k.has("frames")) k.list("frames", { objects: true, each: k.withId("f") });
  k.list("heroes"); if (Array.isArray(p.heroes)) p.heroes = p.heroes.map(str);
  k.text("sheet");
  if (k.has("unplaced_moments")) k.list("unplaced_moments", { objects: true });
}
function shapeAnimatic(k) {
  const { p } = k;
  k.list("scenes", { need: true, objects: true, each: k.withId("sc") });
  if (isObj(p.music)) { const m = { ...p.music }; if (m.alternatives === undefined || m.alternatives === null) { if (!k.partial) m.alternatives = []; } else if (!Array.isArray(m.alternatives)) { k.warn("music.alternatives: expected a list; set to []"); m.alternatives = []; } p.music = m; }
  else if (k.has("music")) { k.warn(`music: expected an object, got ${kindOf(p.music)}; dropped`); delete p.music; }
  if (isObj(p.voice)) { const v = { ...p.voice }; if (v.alternatives === undefined || v.alternatives === null) { if (!k.partial) v.alternatives = []; } else if (!Array.isArray(v.alternatives)) { k.warn("voice.alternatives: expected a list; set to []"); v.alternatives = []; } p.voice = v; }
  else if (k.has("voice")) { k.warn(`voice: expected an object, got ${kindOf(p.voice)}; dropped`); delete p.voice; }
  k.text("video"); k.text("audio");
  if (k.has("angles")) k.bool("angles");
}
function shapeReel(k) {
  k.list("timeline", { need: true, objects: true });
  k.list("overlays", { objects: true });
  k.list("clips", { objects: true });
  k.text("video");
}
const shapeTransitions = (k) => { k.texts("menu"); k.list("cells", { need: true, objects: true, each: k.withId("t") }); };
const shapeVoice = (k) => { pickList(k, "options", { prefix: "v" }); k.text("unavailable"); };
const shapeMusic = (k) => { pickList(k, "options", { prefix: "mu" }); k.text("unavailable"); };
const shapeKeyframes = (k) => { k.list("issues"); k.text("board"); };
function shapeStoryboard(k) {
  const { p } = k;
  // the boards as tiles (`frames` or `boards`), a `timeline` or a `sheet`: at least one of them
  if (!(k.has("boards") || k.has("timeline") || k.has("sheet"))) k.list("frames", { need: true, objects: true, each: k.withId("b") });
  else if (k.has("frames")) k.list("frames", { objects: true, each: k.withId("b") });
  k.text("sheet");
  if (k.has("boards") && !Array.isArray(p.boards)) k.list("boards", { objects: true });
}
const shapePlan = (k) => { k.text("shape"); k.text("stated"); k.text("agent"); };
function shapeFinal(k) {
  const { p } = k;
  if (!k.has("videos")) { if (!k.has("video") && k.asks && !k.partial) k.warn("video: missing, a final needs `video` (or `videos`)"); k.text("video"); }
  else k.texts("videos");
  k.text("poster"); k.text("studio");
  k.list("scenes", { objects: true });
  k.list("versions", { objects: true });
  k.list("changes");
  k.num("duration");
  if (k.has("version") && typeof p.version !== "number") { const n = Number(p.version); if (Number.isFinite(n) && p.version !== "") { k.warn("version: expected a number; made a number"); p.version = n; } else k.id("version"); }
}

const SHAPES = {
  brief: shapeBrief, brand: shapeBrand, route: shapeRoute, footage: shapeFootage, story: shapeStory, direction: shapeDirection, films: shapeFilms,
  concept: shapeConcept, scenes: shapeScenes, look: shapeLook, motion: shapeMotion, styleframes: shapeStyleframes, animatic: shapeAnimatic,
  reel: shapeReel, transitions: shapeTransitions, voice: shapeVoice, music: shapeMusic, keyframes: shapeKeyframes, storyboard: shapeStoryboard,
  plan: shapePlan, render: shapeFinal, final: shapeFinal,
};
// The session a run starts with when Studio's director-job.json carries a `brief` (contract/payloads.md, "The director job"): steps.brief working with the
// brief's fields, current "brief", one activity "Reading your brief". Exactly what Studio's BriefSeed.swift wrote before the engine took this over.
export function briefSeedSession(brief, stamp) {
  const text = (v) => (typeof v === "string" ? v.trim() : "");
  const title = text(brief.title) || "RasanAI";
  const base = { title, current: "brief", steps: {} };
  const subject = text(brief.subject);
  if (!subject) return base;
  const fields = { subject, length_s: Number.isFinite(Number(brief.length_s)) ? Number(brief.length_s) : 45, aspect: text(brief.aspect) || "16:9" };
  if (isObj(brief.format)) { fields.format = brief.format; if (text(brief.kind)) fields.kind = text(brief.kind); }
  if (text(brief.brand)) { fields.brand_name = text(brief.brand); fields.use_brand = true; }
  if (isObj(brief.sound)) { fields.sound = brief.sound; if (brief.narration !== undefined && brief.narration !== null) fields.narration = brief.narration; }
  const msg = "Reading your brief";
  return { ...base, steps: { brief: { status: "working", fields, updated: stamp } }, activity: [{ t: stamp, msg, level: "info" }], working: { msg: msg + "…", t: stamp }, updated: stamp };
}
// the steps that have a shape here (every step that awaits the person)
export const SHAPED_STEPS = Object.keys(SHAPES);

export function shapePayload(stepId, payload, ctx = {}) {
  const shape = SHAPES[stepId];
  if (!shape || !isObj(payload)) return { payload, warnings: [] };
  const k = kit(stepId, payload, ctx);
  try {
    shape(k, ctx);
    k.common();
  } catch (e) {
    return { payload, warnings: [`${stepId}: could not be shaped (${e.message}); stored as pushed`] };
  }
  return { payload: k.p, warnings: k.warnings };
}

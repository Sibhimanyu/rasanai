// The step list (contract/steps.json), loaded once. The one owner of what each console step means; zero dependencies.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const STEPS_FILE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..", "contract", "steps.json");
export const STEP_LIST = JSON.parse(fs.readFileSync(STEPS_FILE, "utf8")).steps;
// ids in console order
export const STEPS = STEP_LIST.map((s) => s.id);
const BY_ID = new Map(STEP_LIST.map((s) => [s.id, s]));
export const byId = (id) => BY_ID.get(id);
export const isStep = (id) => BY_ID.has(id);

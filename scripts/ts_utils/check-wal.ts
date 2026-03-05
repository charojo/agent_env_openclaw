import { DatabaseSync } from "node:sqlite";
import path from "node:path";

const dbPath = "/home/chacker/projects/agent_env_openclaw/upstream/openclaw_data/memory/atom.sqlite";
const db = new DatabaseSync(dbPath);
const mode = db.prepare("PRAGMA journal_mode;").get() as { journal_mode: string };
const timeout = db.prepare("PRAGMA busy_timeout;").get() as { busy_timeout: number };
console.log(`Database: ${dbPath}`);
console.log(`Journal Mode: ${mode.journal_mode}`);
console.log(`Busy Timeout: ${timeout.busy_timeout}`);
db.close();

import postgres from "postgres";
import { ensureSchema } from "./schema";

export type SQL = ReturnType<typeof postgres>;

let ready: Promise<SQL> | null = null;

async function open(): Promise<SQL> {
  const url = process.env.DATABASE_URL?.trim();
  if (!url) throw new Error("DATABASE_URL is not configured");
  const sql = postgres(url, {
    // Fluid Compute reuses the instance. A tiny pool lets the People screen
    // run its reads at once without holding a stack of Supabase connections.
    // Transaction-mode Supavisor ignores startup GUCs, so query time stays at
    // the database default (2 minutes). Route maxDuration is the tighter cap.
    max: 3,
    prepare: false,
    fetch_types: false,
    idle_timeout: 60,
    max_lifetime: 60 * 10,
    connect_timeout: 10,
    ssl: url.includes("localhost") ? undefined : "require",
    onnotice: () => {},
  });
  try {
    await ensureSchema(sql);
  } catch (error) {
    await sql.end({ timeout: 1 });
    throw error;
  }
  return sql;
}

export function database(): Promise<SQL> {
  ready ??= open().catch((error: unknown) => {
    ready = null;
    throw error;
  });
  return ready;
}

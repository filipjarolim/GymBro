import { database } from "../db/client";
import { RequestError } from "../http";

export type Profile = {
  id: string;
  email: string | null;
  displayName: string;
  avatarURL: string | null;
  isTrainer: boolean;
};

type UserRow = {
  id: string;
  email: string | null;
  display_name: string;
  avatar_url: string | null;
  is_trainer: boolean;
};

const PROFILE_TTL_MS = 15_000;
const PROFILE_CACHE_MAX = 100;
const profileCache = new Map<string, { profile: Profile; expiresAt: number }>();

function readCachedProfile(id: string): Profile | undefined {
  const hit = profileCache.get(id);
  if (!hit) return undefined;
  if (hit.expiresAt <= Date.now()) {
    profileCache.delete(id);
    return undefined;
  }
  return hit.profile;
}

function writeCachedProfile(profile: Profile) {
  profileCache.delete(profile.id);
  profileCache.set(profile.id, { profile, expiresAt: Date.now() + PROFILE_TTL_MS });
  while (profileCache.size > PROFILE_CACHE_MAX) {
    const oldest = profileCache.keys().next().value;
    if (oldest === undefined) break;
    profileCache.delete(oldest);
  }
}

export function invalidateProfile(id: string) {
  profileCache.delete(id);
}

export function mapProfile(row: UserRow): Profile {
  return {
    id: row.id,
    email: row.email,
    displayName: row.display_name,
    avatarURL: row.avatar_url,
    isTrainer: row.is_trainer,
  };
}

export async function upsertGoogleUser(input: {
  sub: string;
  email: string | null;
  name: string;
  picture: string | null;
}): Promise<Profile> {
  const sql = await database();
  const [row] = await sql<UserRow[]>`
    insert into users (google_sub, email, display_name, avatar_url)
    values (${input.sub}, ${input.email}, ${input.name}, ${input.picture})
    on conflict (google_sub) do update set
      email = excluded.email,
      avatar_url = excluded.avatar_url
    returning id, email, display_name, avatar_url, is_trainer
  `;
  if (!row) throw new RequestError("server_error", 500);
  const profile = mapProfile(row);
  writeCachedProfile(profile);
  return profile;
}

export async function findUserById(id: string, options?: { fresh?: boolean }): Promise<Profile | null> {
  if (!options?.fresh) {
    const cached = readCachedProfile(id);
    if (cached) return cached;
  }
  const sql = await database();
  const [row] = await sql<UserRow[]>`
    select id, email, display_name, avatar_url, is_trainer
    from users
    where id = ${id}
  `;
  if (!row) return null;
  const profile = mapProfile(row);
  writeCachedProfile(profile);
  return profile;
}

function cleanName(value: string): string | null {
  const text = value.replace(/[\u0000-\u001F]/g, "").trim();
  if (text.length < 1 || text.length > 80) return null;
  return text;
}

export async function updateProfile(
  id: string,
  patch: { displayName?: string; isTrainer?: boolean },
): Promise<Profile> {
  const sql = await database();
  const current = await findUserById(id, { fresh: true });
  if (!current) throw new RequestError("unauthorized", 401);
  const displayName =
    patch.displayName === undefined ? current.displayName : cleanName(patch.displayName);
  if (!displayName) throw new RequestError("invalid_body", 400);
  const isTrainer = patch.isTrainer === undefined ? current.isTrainer : patch.isTrainer;
  const [row] = await sql<UserRow[]>`
    update users
    set display_name = ${displayName}, is_trainer = ${isTrainer}
    where id = ${id}
    returning id, email, display_name, avatar_url, is_trainer
  `;
  if (!row) throw new RequestError("unauthorized", 401);
  const profile = mapProfile(row);
  writeCachedProfile(profile);
  return profile;
}

export async function deleteUser(id: string): Promise<void> {
  invalidateProfile(id);
  const sql = await database();
  await sql`
    delete from conversations
    where id in (
      select conversation_id from conversation_members where user_id = ${id}
    )
  `;
  await sql`delete from users where id = ${id}`;
}

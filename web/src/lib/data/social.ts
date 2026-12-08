import { randomInt } from "node:crypto";
import type { SQL } from "../db/client";
import { database } from "../db/client";
import { RequestError, isUUID } from "../http";

const INVITE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const KINDS = new Set(["strength", "running", "walking", "cycling", "food"]);

export type Person = {
  linkId: string;
  id: string;
  displayName: string;
  avatarURL: string | null;
  isTrainer: boolean;
};

export type Invite = {
  code: string;
  expiresAt: string;
};

export type SharedActivity = {
  id: string;
  ownerId: string;
  ownerName: string;
  recipientId: string;
  recipientName: string;
  kind: string;
  title: string;
  summary: string;
  performedAt: string;
};

export type ChatMessage = {
  id: string;
  senderId: string;
  body: string;
  createdAt: string;
};

export type ConversationSummary = {
  id: string;
  otherUser: {
    id: string;
    displayName: string;
    avatarURL: string | null;
    isTrainer: boolean;
  };
  lastMessage: { body: string; createdAt: string; senderId: string } | null;
};

type PersonRow = {
  link_id: string;
  id: string;
  display_name: string;
  avatar_url: string | null;
  is_trainer: boolean;
};

function iso(value: Date | string): string {
  const date = value instanceof Date ? value : new Date(value);
  return date.toISOString();
}

function mapPerson(row: PersonRow): Person {
  return {
    linkId: row.link_id,
    id: row.id,
    displayName: row.display_name,
    avatarURL: row.avatar_url,
    isTrainer: row.is_trainer,
  };
}

function cleanText(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const text = value.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, "").trim();
  if (text.length < 1 || text.length > max) return null;
  return text;
}

async function linked(sql: SQL, a: string, b: string): Promise<boolean> {
  const rows = await sql`
    select 1 from trainer_clients
    where (trainer_id = ${a} and client_id = ${b})
       or (trainer_id = ${b} and client_id = ${a})
    limit 1
  `;
  return rows.length > 0;
}

function pairKey(a: string, b: string): string {
  return [a, b].sort().join(":");
}

export async function socialOverview(userId: string): Promise<{
  trainers: Person[];
  clients: Person[];
  invite: Invite | null;
}> {
  const sql = await database();
  const [clients, trainers, invites] = await Promise.all([
    sql<PersonRow[]>`
      select c.id as link_id, u.id, u.display_name, u.avatar_url, u.is_trainer
      from trainer_clients c
      join users u on u.id = c.client_id
      where c.trainer_id = ${userId}
      order by u.display_name
    `,
    sql<PersonRow[]>`
      select c.id as link_id, u.id, u.display_name, u.avatar_url, u.is_trainer
      from trainer_clients c
      join users u on u.id = c.trainer_id
      where c.client_id = ${userId}
      order by u.display_name
    `,
    sql<{ code: string; expires_at: Date | string }[]>`
      select code, expires_at
      from trainer_invites
      where trainer_id = ${userId}
        and redeemed_by is null
        and expires_at > now()
      order by created_at desc
      limit 1
    `,
  ]);
  const invite = invites[0];
  return {
    clients: clients.map(mapPerson),
    trainers: trainers.map(mapPerson),
    invite: invite ? { code: invite.code, expiresAt: iso(invite.expires_at) } : null,
  };
}

export async function createInvite(userId: string, isTrainer: boolean): Promise<Invite> {
  if (!isTrainer) throw new RequestError("not_trainer", 403);
  const sql = await database();
  let code = "";
  for (let i = 0; i < 8; i += 1) code += INVITE_ALPHABET[randomInt(INVITE_ALPHABET.length)];
  const [row] = await sql<{ code: string; expires_at: Date }[]>`
    with removed as (
      delete from trainer_invites
      where trainer_id = ${userId} and redeemed_by is null
    )
    insert into trainer_invites (code, trainer_id, expires_at)
    values (${code}, ${userId}, now() + interval '7 days')
    returning code, expires_at
  `;
  if (!row) throw new RequestError("server_error", 500);
  return { code: row.code, expiresAt: iso(row.expires_at) };
}

export async function redeemInvite(userId: string, rawCode: string): Promise<Person> {
  const code = rawCode.trim().toUpperCase();
  if (!/^[A-Z0-9]{8}$/.test(code)) throw new RequestError("invalid_code", 400);
  const sql = await database();
  return sql.begin(async (tx) => {
    const [invite] = await tx<{ trainer_id: string }[]>`
      select trainer_id
      from trainer_invites
      where code = ${code}
        and redeemed_by is null
        and expires_at > now()
      for update
    `;
    if (!invite) throw new RequestError("invalid_code", 400);
    if (invite.trainer_id === userId) throw new RequestError("own_code", 400);
    await tx`
      insert into trainer_clients (trainer_id, client_id)
      values (${invite.trainer_id}, ${userId})
      on conflict (trainer_id, client_id) do nothing
    `;
    await tx`
      update trainer_invites
      set redeemed_by = ${userId}
      where code = ${code}
    `;
    const [trainer] = await tx<PersonRow[]>`
      select c.id as link_id, u.id, u.display_name, u.avatar_url, u.is_trainer
      from trainer_clients c
      join users u on u.id = c.trainer_id
      where c.trainer_id = ${invite.trainer_id} and c.client_id = ${userId}
    `;
    if (!trainer) throw new RequestError("server_error", 500);
    return mapPerson(trainer);
  });
}

export async function removeLink(userId: string, linkId: string): Promise<void> {
  const sql = await database();
  const [link] = await sql<{ trainer_id: string; client_id: string }[]>`
    select trainer_id, client_id
    from trainer_clients
    where id = ${linkId}
      and (trainer_id = ${userId} or client_id = ${userId})
  `;
  if (!link) throw new RequestError("not_found", 404);
  const pair = pairKey(link.trainer_id, link.client_id);
  await sql`
    with removed_chat as (
      delete from conversations where unique_pair = ${pair}
    )
    delete from trainer_clients where id = ${linkId}
  `;
}

export async function listActivities(userId: string): Promise<SharedActivity[]> {
  const sql = await database();
  const rows = await sql<
    {
      id: string;
      owner_id: string;
      owner_name: string;
      recipient_id: string;
      recipient_name: string;
      kind: string;
      title: string;
      summary: string;
      performed_at: Date;
    }[]
  >`
    select
      s.id,
      s.owner_id,
      owner.display_name as owner_name,
      s.recipient_id,
      recipient.display_name as recipient_name,
      s.kind,
      s.title,
      s.summary,
      s.performed_at
    from activity_shares s
    join users owner on owner.id = s.owner_id
    join users recipient on recipient.id = s.recipient_id
    where s.owner_id = ${userId} or s.recipient_id = ${userId}
    order by s.performed_at desc
    limit 100
  `;
  return rows.map((row) => ({
    id: row.id,
    ownerId: row.owner_id,
    ownerName: row.owner_name,
    recipientId: row.recipient_id,
    recipientName: row.recipient_name,
    kind: row.kind,
    title: row.title,
    summary: row.summary,
    performedAt: iso(row.performed_at),
  }));
}

export async function shareActivity(
  userId: string,
  input: unknown,
): Promise<SharedActivity> {
  if (!input || typeof input !== "object") throw new RequestError("invalid_body", 400);
  const body = input as Record<string, unknown>;
  const recipientId = typeof body.recipientId === "string" ? body.recipientId : "";
  const localActivityId = typeof body.localActivityId === "string" ? body.localActivityId.trim() : "";
  const kind = typeof body.kind === "string" ? body.kind : "";
  const title = cleanText(body.title, 120);
  const summary = cleanText(body.summary, 2000);
  const performedAt = typeof body.performedAt === "string" ? new Date(body.performedAt) : null;
    if (
    !isUUID(recipientId) ||
    recipientId === userId ||
    !/^[A-Za-z0-9-]{1,64}$/.test(localActivityId) ||
    !KINDS.has(kind) ||
    !title ||
    !summary ||
    !performedAt ||
    Number.isNaN(performedAt.getTime())
  ) {
    throw new RequestError("invalid_body", 400);
  }
  const skew = performedAt.getTime() - Date.now();
  if (skew > 24 * 60 * 60 * 1000 || performedAt.getFullYear() < 2000) {
    throw new RequestError("invalid_body", 400);
  }

  const sql = await database();
  const [row] = await sql<{
    id: string;
    performed_at: Date | string;
    owner_name: string;
    recipient_name: string;
  }[]>`
    with saved as (
      insert into activity_shares (
        owner_id, recipient_id, local_activity_id, kind, title, summary, performed_at
      )
      select ${userId}, ${recipientId}, ${localActivityId}, ${kind}, ${title}, ${summary}, ${performedAt}
      where exists (
        select 1 from trainer_clients
        where (trainer_id = ${userId} and client_id = ${recipientId})
           or (trainer_id = ${recipientId} and client_id = ${userId})
      )
      on conflict (owner_id, recipient_id, local_activity_id) do update set
        kind = excluded.kind,
        title = excluded.title,
        summary = excluded.summary,
        performed_at = excluded.performed_at
      returning id, owner_id, recipient_id, performed_at
    )
    select
      saved.id,
      saved.performed_at,
      owner.display_name as owner_name,
      recipient.display_name as recipient_name
    from saved
    join users owner on owner.id = saved.owner_id
    join users recipient on recipient.id = saved.recipient_id
  `;
  if (!row) throw new RequestError("not_linked", 403);
  return {
    id: row.id,
    ownerId: userId,
    ownerName: row.owner_name,
    recipientId,
    recipientName: row.recipient_name,
    kind,
    title,
    summary,
    performedAt: iso(row.performed_at),
  };
}

async function conversationSummary(sql: SQL, userId: string, conversationId: string): Promise<ConversationSummary | null> {
  const [other] = await sql<
    { id: string; display_name: string; avatar_url: string | null; is_trainer: boolean }[]
  >`
    select u.id, u.display_name, u.avatar_url, u.is_trainer
    from conversation_members m
    join users u on u.id = m.user_id
    where m.conversation_id = ${conversationId} and m.user_id <> ${userId}
  `;
  if (!other) return null;
  const [last] = await sql<{ body: string; created_at: Date; sender_id: string }[]>`
    select body, created_at, sender_id
    from messages
    where conversation_id = ${conversationId}
    order by created_at desc
    limit 1
  `;
  return {
    id: conversationId,
    otherUser: {
      id: other.id,
      displayName: other.display_name,
      avatarURL: other.avatar_url,
      isTrainer: other.is_trainer,
    },
    lastMessage: last
      ? { body: last.body, createdAt: iso(last.created_at), senderId: last.sender_id }
      : null,
  };
}

export async function listConversations(userId: string): Promise<ConversationSummary[]> {
  const sql = await database();
  const rows = await sql<{
    id: string;
    other_id: string;
    display_name: string;
    avatar_url: string | null;
    is_trainer: boolean;
    body: string | null;
    created_at: Date | string | null;
    sender_id: string | null;
  }[]>`
    select
      c.id,
      u.id as other_id,
      u.display_name,
      u.avatar_url,
      u.is_trainer,
      last_message.body,
      last_message.created_at,
      last_message.sender_id
    from conversation_members mine
    join conversations c on c.id = mine.conversation_id
    join conversation_members other_member
      on other_member.conversation_id = c.id
     and other_member.user_id <> mine.user_id
    join users u on u.id = other_member.user_id
    left join lateral (
      select body, created_at, sender_id
      from messages
      where conversation_id = c.id
      order by created_at desc
      limit 1
    ) last_message on true
    where mine.user_id = ${userId}
    order by last_message.created_at desc nulls last
  `;
  return rows.map((row) => ({
    id: row.id,
    otherUser: {
      id: row.other_id,
      displayName: row.display_name,
      avatarURL: row.avatar_url,
      isTrainer: row.is_trainer,
    },
    lastMessage:
      row.body && row.created_at && row.sender_id
        ? { body: row.body, createdAt: iso(row.created_at), senderId: row.sender_id }
        : null,
  }));
}

export async function openConversation(userId: string, otherUserId: string): Promise<ConversationSummary> {
  if (otherUserId === userId) throw new RequestError("not_linked", 403);
  const sql = await database();
  if (!(await linked(sql, userId, otherUserId))) throw new RequestError("not_linked", 403);
  const pair = pairKey(userId, otherUserId);
  const [existing] = await sql<{ id: string }[]>`
    select id from conversations where unique_pair = ${pair}
  `;
  let conversationId = existing?.id;
  if (!conversationId) {
    try {
      conversationId = await sql.begin(async (tx) => {
        const [created] = await tx<{ id: string }[]>`
          insert into conversations (unique_pair)
          values (${pair})
          returning id
        `;
        if (!created) throw new RequestError("server_error", 500);
        await tx`
          insert into conversation_members (conversation_id, user_id)
          values (${created.id}, ${userId}), (${created.id}, ${otherUserId})
        `;
        return created.id;
      });
    } catch (error) {
      if (error instanceof RequestError) throw error;
      const code = error && typeof error === "object" && "code" in error ? String((error as { code: unknown }).code) : "";
      if (code !== "23505") throw error;
      const [raced] = await sql<{ id: string }[]>`
        select id from conversations where unique_pair = ${pair}
      `;
      if (!raced) throw error;
      conversationId = raced.id;
    }
  }
  const summary = await conversationSummary(sql, userId, conversationId);
  if (!summary) throw new RequestError("server_error", 500);
  return summary;
}

export async function listMessages(userId: string, conversationId: string): Promise<ChatMessage[] | null> {
  const sql = await database();
  const [member] = await sql`
    select 1 from conversation_members
    where conversation_id = ${conversationId} and user_id = ${userId}
  `;
  if (!member) return null;
  const rows = await sql<{ id: string; sender_id: string; body: string; created_at: Date }[]>`
    select id, sender_id, body, created_at
    from (
      select id, sender_id, body, created_at
      from messages
      where conversation_id = ${conversationId}
      order by created_at desc
      limit 200
    ) recent
    order by created_at asc
  `;
  return rows.map((row) => ({
    id: row.id,
    senderId: row.sender_id,
    body: row.body,
    createdAt: iso(row.created_at),
  }));
}

export async function postMessage(
  userId: string,
  conversationId: string,
  rawBody: unknown,
): Promise<ChatMessage> {
  const text = cleanText(rawBody, 2000);
  if (!text) throw new RequestError("invalid_body", 400);
  const sql = await database();
  const [row] = await sql<{ id: string; created_at: Date | string }[]>`
    insert into messages (conversation_id, sender_id, body)
    select ${conversationId}, ${userId}, ${text}
    where exists (
      select 1 from conversation_members
      where conversation_id = ${conversationId} and user_id = ${userId}
    )
    returning id, created_at
  `;
  if (!row) throw new RequestError("not_found", 404);
  return { id: row.id, senderId: userId, body: text, createdAt: iso(row.created_at) };
}

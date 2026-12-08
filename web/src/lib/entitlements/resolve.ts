import { metadata } from "../metadata";
import { database } from "../db/client";

export type SubscriptionTier = "free" | "pro";

export type EntitlementsSnapshot = {
  tier: SubscriptionTier;
  enforcement: boolean;
  entitlements: string[];
  limits: Record<string, number>;
  source: "catalog" | "subscription" | "override";
  expiresAt: string | null;
  refreshedAt: string;
  products: {
    proMonthly: string;
    proYearly: string;
  };
};

type SubscriptionRow = {
  product_id: string;
  status: string;
  expires_at: Date | null;
};

type OverrideRow = {
  entitlement_id: string;
};

function planFor(tier: SubscriptionTier) {
  return metadata.monetization.plans[tier];
}

function buildSnapshot(
  tier: SubscriptionTier,
  source: EntitlementsSnapshot["source"],
  extras: string[] = [],
  expiresAt: string | null = null,
): EntitlementsSnapshot {
  const plan = planFor(tier);
  const entitlements = Array.from(new Set([...plan.entitlements, ...extras]));
  return {
    tier,
    enforcement: Boolean(metadata.features.monetization.enforcement),
    entitlements,
    limits: { ...plan.limits },
    source,
    expiresAt,
    refreshedAt: new Date().toISOString(),
    products: { ...metadata.monetization.products },
  };
}

async function loadActiveSubscription(userId: string): Promise<SubscriptionRow | null> {
  try {
    const sql = await database();
    const [row] = await sql<SubscriptionRow[]>`
      select product_id, status, expires_at
      from subscriptions
      where user_id = ${userId}::uuid
        and status in ('active', 'grace', 'billing_retry')
        and (expires_at is null or expires_at > now())
      order by expires_at desc nulls last
      limit 1
    `;
    return row ?? null;
  } catch {
    return null;
  }
}

async function loadOverrides(userId: string): Promise<string[]> {
  try {
    const sql = await database();
    const rows = await sql<OverrideRow[]>`
      select entitlement_id
      from entitlement_overrides
      where user_id = ${userId}::uuid
        and (expires_at is null or expires_at > now())
    `;
    return rows.map((row) => row.entitlement_id);
  } catch {
    return [];
  }
}

/**
 * Resolve entitlements for an optional signed-in user.
 * Anonymous / no-sub users get the free catalog. Active Apple sub → pro.
 * Client must treat `enforcement: false` as unlock-all regardless of tier.
 */
export async function resolveEntitlements(userId: string | null): Promise<EntitlementsSnapshot> {
  if (!userId) {
    return buildSnapshot("free", "catalog");
  }

  const [subscription, overrides] = await Promise.all([
    loadActiveSubscription(userId),
    loadOverrides(userId),
  ]);

  if (subscription) {
    return buildSnapshot(
      "pro",
      "subscription",
      overrides,
      subscription.expires_at ? subscription.expires_at.toISOString() : null,
    );
  }

  if (overrides.length > 0) {
    return buildSnapshot("free", "override", overrides);
  }

  return buildSnapshot("free", "catalog");
}

export function entitlementRequiredResponse(entitlement: string): Response {
  return Response.json(
    {
      error: "entitlement_required",
      entitlement,
      status: "payment_required",
    },
    { status: 402, headers: { "Cache-Control": "no-store" } },
  );
}

/** For future Bro AI / sync routes — no-op while enforcement is off. */
export async function requireEntitlement(
  userId: string | null,
  entitlement: string,
): Promise<EntitlementsSnapshot | Response> {
  const snapshot = await resolveEntitlements(userId);
  if (!snapshot.enforcement) return snapshot;
  if (snapshot.entitlements.includes(entitlement)) return snapshot;
  return entitlementRequiredResponse(entitlement);
}

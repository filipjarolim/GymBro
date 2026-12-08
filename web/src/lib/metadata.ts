import raw from "../contracts/metadata.json";
import { isAuthConfigured } from "./auth/config";

export type ProductMetadata = typeof raw;

/** Single import path for pages and API routes — keep in sync with `Shared/GymBroManifest.swift`. */
export const metadata = raw as ProductMetadata;

export function publicConfig() {
  return {
    schemaVersion: metadata.schemaVersion,
    product: {
      name: metadata.product.name,
      slug: metadata.product.slug,
      tagline: metadata.product.tagline,
      bundleIdentifier: metadata.product.bundleIdentifier,
      applicationId: metadata.product.applicationId,
      appGroupIdentifier: metadata.product.appGroupIdentifier,
      defaultAPIBaseURL: metadata.product.defaultAPIBaseURL,
    },
    compatibility: metadata.compatibility,
    features: {
      auth: {
        status: isAuthConfigured() ? "available" : "not_configured",
        providers: metadata.features.auth.providers,
      },
      sync: { status: metadata.features.sync.status },
      monetization: {
        status: metadata.features.monetization.status,
        enforcement: metadata.features.monetization.enforcement,
        models: metadata.features.monetization.models,
      },
    },
    monetization: metadata.monetization,
    dataSources: metadata.dataSources,
  };
}

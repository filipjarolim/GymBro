import type { MetadataRoute } from "next";

export default function sitemap(): MetadataRoute.Sitemap {
  const base = process.env.NEXT_PUBLIC_SITE_URL ?? "https://web-one-opal-24.vercel.app";
  const lastModified = new Date();
  return ["/", "/about", "/privacy", "/terms"].map((path) => ({
    url: `${base}${path}`,
    lastModified,
  }));
}

import type { Metadata } from "next";
import { metadata as product } from "@/lib/metadata";
import "./globals.css";

const siteURL = process.env.NEXT_PUBLIC_SITE_URL ?? "https://web-one-opal-24.vercel.app";

export const metadata: Metadata = {
  metadataBase: new URL(siteURL),
  title: {
    default: `${product.product.name} — ${product.product.tagline}`,
    template: `%s · ${product.product.name}`,
  },
  description: product.product.tagline,
  openGraph: {
    title: product.product.name,
    description: product.product.tagline,
    siteName: product.product.name,
    type: "website",
  },
  twitter: {
    card: "summary",
    title: product.product.name,
    description: product.product.tagline,
  },
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}

import Link from "next/link";
import type { ReactNode } from "react";
import { metadata } from "@/lib/metadata";

export function LegalLayout({
  title,
  children,
}: {
  title: string;
  children: ReactNode;
}) {
  return (
    <div className="page">
      <header className="header">
        <Link href="/">{metadata.product.name}</Link>
        <nav className="nav">
          <Link href="/about">About</Link>
          <Link href="/privacy">Privacy</Link>
          <Link href="/terms">Terms</Link>
        </nav>
      </header>
      <main className="main">
        <h1>{title}</h1>
        {children}
      </main>
      <footer className="footer">
        <p>
          © {new Date().getFullYear()} {metadata.legal.publisher}.{" "}
          {metadata.product.name} · Effective {metadata.legal.effectiveDate}
        </p>
      </footer>
    </div>
  );
}

import Link from "next/link";
import { metadata } from "@/lib/metadata";

export default function HomePage() {
  return (
    <div className="page">
      <header className="header">
        <span>{metadata.product.name}</span>
        <nav className="nav">
          <Link href="/about">About</Link>
          <Link href="/privacy">Privacy</Link>
          <Link href="/terms">Terms</Link>
        </nav>
      </header>
      <main className="main">
        <h1 className="heroTitle">{metadata.product.name}</h1>
        <p>{metadata.product.tagline}</p>
        <div className="card">
          <p>
            Native iOS and Android workout tracker. Exercise catalog from{" "}
            <a href={metadata.dataSources.exercises.url} rel="noopener noreferrer">
              wger.de
            </a>
            . Minimum iOS {metadata.compatibility.minIOS}, Android API{" "}
            {metadata.compatibility.minAndroid}.
          </p>
          <p>
            Public API:{" "}
            <code>{metadata.api.routes.config}</code>,{" "}
            <code>{metadata.api.routes.compatibility}</code>
          </p>
        </div>
        <div className="card">
          <h2>Legal</h2>
          <ul>
            <li>
              <Link href="/privacy">Privacy Policy</Link>
            </li>
            <li>
              <Link href="/terms">Terms of Use</Link>
            </li>
            <li>
              <Link href="/about">About &amp; contact</Link>
            </li>
          </ul>
        </div>
      </main>
      <footer className="footer">
        {metadata.legal.publisher} · Bundle ID {metadata.product.bundleIdentifier}
      </footer>
    </div>
  );
}

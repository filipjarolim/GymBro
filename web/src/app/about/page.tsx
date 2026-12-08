import { LegalLayout } from "@/components/LegalLayout";
import { metadata } from "@/lib/metadata";

export default function AboutPage() {
  return (
    <LegalLayout title="About GymBro">
      <p>
        {metadata.product.name} is a native iOS app for logging workouts and browsing
        exercises from the wger open API.
      </p>
      <h2>Publisher</h2>
      <p>{metadata.legal.publisher}</p>
      <h2>Contact</h2>
      <p>{metadata.legal.contactNote}</p>
      <h2>Data</h2>
      <p>{metadata.dataSources.exercises.attribution}</p>
      <p>{metadata.dataSources.food.attribution}</p>
      <h2>Roadmap</h2>
      <ul>
        <li>Sign in with Google, trainers and athletes, shared workouts, and chat.</li>
        <li>Cloud sync: {metadata.features.sync.status}</li>
        <li>
          Monetization: {metadata.features.monetization.status}
          {metadata.features.monetization.enforcement ? " (enforced)" : " (foundation, not enforced)"}
        </li>
      </ul>
    </LegalLayout>
  );
}

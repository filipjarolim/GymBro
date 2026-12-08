import { LegalLayout } from "@/components/LegalLayout";
import { metadata } from "@/lib/metadata";

export default function TermsPage() {
  return (
    <LegalLayout title="Terms of Use">
      <p>
        Effective date: {metadata.legal.effectiveDate}. By using {metadata.product.name}, you agree
        to these terms.
      </p>
      <h2>Service</h2>
      <p>
        The app helps you track workouts and browse exercises. Features may change; planned
        subscription or sync features will be disclosed in-app before purchase or activation.
      </p>
      <h2>Health &amp; fitness disclaimer</h2>
      <p>
        {metadata.product.name} is not medical advice. Consult a professional before starting any
        exercise program. You assume risk for activities you log.
      </p>
      <h2>Third-party content</h2>
      <p>{metadata.dataSources.exercises.attribution}</p>
      <h2>Acceptable use</h2>
      <p>
        Do not misuse the API, attempt unauthorized access, or reverse engineer the service except
        as allowed by law. Do not harass anyone in chat or share another person&apos;s workout
        outside the people you are connected with.
      </p>
      <h2>Trainers and athletes</h2>
      <p>
        Invite codes and shared workouts are visible only to the trainer and athlete you connect.
        Either person can remove the link. You are responsible for the workouts and messages you
        send.
      </p>
      <h2>Liability</h2>
      <p>
        The app is provided &quot;as is&quot; to the extent permitted by applicable law in{" "}
        {metadata.legal.jurisdiction}.
      </p>
      <h2>Contact</h2>
      <p>{metadata.legal.contactNote}</p>
    </LegalLayout>
  );
}

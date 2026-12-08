import { LegalLayout } from "@/components/LegalLayout";
import { metadata } from "@/lib/metadata";

export default function PrivacyPage() {
  return (
    <LegalLayout title="Privacy Policy">
      <p>
        Effective date: {metadata.legal.effectiveDate}. This policy describes how{" "}
        {metadata.product.name} handles information when you use the iOS app and this website.
      </p>
      <h2>Information we process</h2>
      <ul>
        <li>
          <strong>Workout data you create</strong> — stored on your device (App Group). A workout
          leaves the device only when you choose to share it.
        </li>
        <li>
          <strong>Google account</strong> — if you tap Continue with Google, we receive your Google
          account ID, email address, name, and profile photo, and store them to identify you.
        </li>
        <li>
          <strong>Trainer links</strong> — if you turn on the trainer role or redeem an invite
          code, we store that connection.
        </li>
        <li>
          <strong>Shared workouts and food days</strong> — title, time, and the text summary you
          send (duration, sets, exercise names, or calories, macros, and foods). The app does not
          record GPS routes today.
        </li>
        <li>
          <strong>Apple Health (optional)</strong> — if you connect Health, GymBro may read steps,
          body metrics, active energy, and dietary data, and may write completed workouts, active
          energy, and dietary protein you choose to sync.
        </li>
        <li>
          <strong>Chats</strong> — messages between a trainer and an athlete are stored so both
          people can read them.
        </li>
        <li>
          <strong>Exercise catalog</strong> — fetched from wger.de; see their terms for contributor
          content.
        </li>
        <li>
          <strong>Food diary, recipes, and custom foods</strong> — including photos you add —
          stay on your device until you choose to share that day’s summary with a trainer or
          athlete.
        </li>
        <li>
          <strong>Food search</strong> — the words you type are sent to Open Food Facts. Generic
          food lookups are also sent through this API to USDA FoodData Central.
        </li>
        <li>
          <strong>Notifications</strong> — only if you enable reminders; handled by Apple&apos;s
          notification system.
        </li>
        <li>
          <strong>Website/API logs</strong> — standard Vercel hosting logs (IP, user agent) for
          security and reliability.
        </li>
      </ul>
      <h2>Processors</h2>
      <p>
        The API runs on Vercel. Account, link, share, and chat data are stored in Postgres.
        Google processes the sign-in.
      </p>
      <h2>Your choices</h2>
      <p>
        Sign out removes the session from this iPhone. Delete account in the app removes your
        server profile, trainer links, shared workouts, and chats. Deleting the app removes
        on-device workout data. Disable notifications in iOS Settings.
      </p>
      <h2>Contact</h2>
      <p>{metadata.legal.contactNote}</p>
      <p>Jurisdiction: {metadata.legal.jurisdiction}.</p>
    </LegalLayout>
  );
}

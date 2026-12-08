export const maxDuration = 15;

export async function GET() {
  return Response.json({
    ok: true,
    service: "gymbro-web",
    timestamp: new Date().toISOString(),
  });
}

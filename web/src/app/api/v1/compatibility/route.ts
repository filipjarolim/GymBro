import { metadata } from "@/lib/metadata";

export const maxDuration = 15;

export async function GET() {
  return Response.json({
    minIOS: metadata.compatibility.minIOS,
    minAndroid: metadata.compatibility.minAndroid,
    minAPIVersion: metadata.compatibility.minAPIVersion,
    supportedAPIVersions: metadata.compatibility.supportedAPIVersions,
    forceUpgrade: false,
  });
}

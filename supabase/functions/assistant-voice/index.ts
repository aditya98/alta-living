import {
  authenticated,
  body,
  cors,
  failure,
  HttpError,
  json,
  quota,
} from "../_shared/http.ts";

Deno.serve(async (req) => {
  try {
    cors(req);
    if (req.method === "OPTIONS") {
      return new Response(null, { headers: cors(req) });
    }
    const { client, user } = await authenticated(req);
    const input = await body(req);
    const key = Deno.env.get("ELEVENLABS_API_KEY"),
      voice = Deno.env.get("ELEVENLABS_VOICE_ID");
    if (
      !key || !voice ||
      Deno.env.get("ELEVENLABS_COMMERCIAL_USE_APPROVED") !== "true"
    ) {
      throw new HttpError(
        503,
        "Voice is not enabled. Alta must configure a voice and approve its commercial licence.",
      );
    }
    if (
      typeof input.text !== "string" || !input.text.trim() ||
      input.text.length > 2000
    ) {
      throw new HttpError(
        400,
        "Speech requests must contain 1–2000 characters.",
      );
    }
    await quota(client, user.id, "voice");
    const response = await fetch(
      `https://api.elevenlabs.io/v1/text-to-speech/${
        encodeURIComponent(voice)
      }?output_format=mp3_44100_128`,
      {
        method: "POST",
        headers: {
          "xi-api-key": key,
          "Content-Type": "application/json",
          "Accept": "audio/mpeg",
        },
        body: JSON.stringify({
          text: input.text,
          model_id: Deno.env.get("ELEVENLABS_MODEL") ??
            "eleven_multilingual_v2",
        }),
        signal: AbortSignal.timeout(30000),
      },
    );
    if (!response.ok) {
      throw new HttpError(
        502,
        "Voice provider unavailable or quota exhausted.",
      );
    }
    const bytes = new Uint8Array(await response.arrayBuffer());
    if (bytes.length > 3000000) {
      throw new HttpError(502, "Voice response too large.");
    }
    let binary = "";
    for (let i = 0; i < bytes.length; i += 8192) {
      binary += String.fromCharCode(...bytes.subarray(i, i + 8192));
    }
    return json(req, { audio_base64: btoa(binary), mime_type: "audio/mpeg" });
    // Audio is returned to this user only and isn't uploaded to storage.
  } catch (e) {
    return failure(req, e);
  }
});

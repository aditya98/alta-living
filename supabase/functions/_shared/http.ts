import { createClient } from "https://esm.sh/@supabase/supabase-js@2.89.0";

export function cors(req: Request): Record<string, string> {
  const origin = req.headers.get("origin");
  const allowed = (Deno.env.get("ALLOWED_ORIGINS") ??
    "http://localhost:8085,http://127.0.0.1:8085")
    .split(",").map((x) => x.trim());
  if (origin && !allowed.includes(origin)) {
    throw new HttpError(403, "Origin not allowed.");
  }
  return {
    "Access-Control-Allow-Origin": origin ?? allowed[0],
    "Access-Control-Allow-Headers":
      "authorization, apikey, x-client-info, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}
export class HttpError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}
export function json(req: Request, data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...cors(req),
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}
export function failure(req: Request, error: unknown): Response {
  const status = error instanceof HttpError ? error.status : 500;
  const message = error instanceof HttpError
    ? error.message
    : "Service unavailable. Please try again later.";
  // Don't forward provider bodies, secrets, or internals to clients.
  let headers: Record<string, string> = { "Content-Type": "application/json" };
  try {
    headers = { ...headers, ...cors(req) };
  } catch { /* rejected origin */ }
  return new Response(JSON.stringify({ error: message }), { status, headers });
}
export function serviceClient() {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
}
export async function authenticated(req: Request) {
  const token = req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) throw new HttpError(401, "Sign in to use the assistant.");
  const client = serviceClient();
  const { data, error } = await client.auth.getUser(token);
  if (error || !data.user) {
    throw new HttpError(401, "Your session expired. Please sign in again.");
  }
  return { client, user: data.user };
}
export async function body(req: Request): Promise<Record<string, unknown>> {
  if (req.method !== "POST") throw new HttpError(405, "Use POST.");
  const reader = req.body?.getReader();
  if (!reader) throw new HttpError(400, "Missing request body.");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 20000) {
        await reader.cancel();
        throw new HttpError(413, "Request too large.");
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.length;
  }
  try {
    const value = JSON.parse(new TextDecoder().decode(bytes));
    if (!value || typeof value !== "object" || Array.isArray(value)) {
      throw new Error();
    }
    return value;
  } catch {
    throw new HttpError(400, "Invalid JSON.");
  }
}
export async function quota(
  client: ReturnType<typeof serviceClient>,
  uid: string,
  feature: string,
) {
  const { data, error } = await client.rpc("consume_assistant_quota", {
    p_user_id: uid,
    p_feature: feature,
  });
  if (error) throw new HttpError(503, "Usage control unavailable.");
  if (!data) {
    throw new HttpError(
      429,
      "Daily assistant limit reached. Please try again tomorrow.",
    );
  }
}

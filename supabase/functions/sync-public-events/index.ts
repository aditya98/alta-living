import {
  cors,
  failure,
  HttpError,
  json,
  serviceClient,
} from "../_shared/http.ts";
import { normalizeBic } from "../_shared/event_data.ts";

Deno.serve(async (req) => {
  try {
    cors(req);
    if (req.method === "OPTIONS") {
      return new Response(null, { headers: cors(req) });
    }
    if (req.method !== "POST") throw new HttpError(405, "Use POST.");
    // Only a trusted scheduler/service can trigger source fetching. No URL
    // input is accepted, preventing arbitrary fetches/SSRF and scraper abuse.
    const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!key || req.headers.get("Authorization") !== `Bearer ${key}`) {
      throw new HttpError(403, "Operator access required.");
    }
    const client = serviceClient();
    const { data: latest, error: lookupError } = await client.from(
      "local_events",
    ).select("checked_at")
      .eq("source", "BIC").order("checked_at", { ascending: false }).limit(1);
    if (lookupError) throw new Error("Database unavailable.");
    if (
      latest?.[0] &&
      Date.now() - Date.parse(latest[0].checked_at) < 60 * 60 * 1000
    ) return json(req, { skipped: true, reason: "Recently refreshed" });
    const response = await fetch(
      "https://bangaloreinternationalcentre.org/wp-json/tribe/events/v1/events?per_page=40",
      {
        headers: {
          "User-Agent": "AltaLiving/0.1 (+https://www.altaliving.in)",
          "Accept": "application/json",
        },
        redirect: "error",
        signal: AbortSignal.timeout(15000),
      },
    );
    if (!response.ok) {
      throw new HttpError(
        502,
        "The public event feed is unavailable. Existing data was preserved.",
      );
    }
    const payload = await response.json();
    const rows = normalizeBic(payload);
    if (Number(payload.total) <= 40) {
      // One transaction archives omitted/cancelled records only if the complete
      // snapshot fit in the page. Never archive from a truncated/failed feed.
      const { error } = await client.rpc("replace_bic_events", {
        p_rows: rows,
      });
      if (error) throw new Error("Could not store feed.");
    } else if (rows.length) {
      const { error } = await client.from("local_events").upsert(rows, {
        onConflict: "id",
      });
      if (error) throw new Error("Could not store feed.");
    }
    return json(req, {
      updated: rows.length,
      source: "BIC",
      checked_at: new Date().toISOString(),
    });
  } catch (e) {
    return failure(req, e);
  }
});

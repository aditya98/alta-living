export interface EventRow {
  id: string;
  title: string;
  source: string;
  url: string;
  area: string;
  category: string;
  status_note: string;
  starts_at: string;
  ends_at: string;
  checked_at: string;
  published: boolean;
}
export function decodeTitle(text: string): string {
  return text.replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(
      /&#x([a-f\d]+);/gi,
      (_, n) => String.fromCodePoint(parseInt(n, 16)),
    )
    .replace(/&amp;/g, "&").replace(/&quot;/g, '"').replace(/&apos;/g, "'")
    .replace(/&lt;/g, "<").replace(/&gt;/g, ">").slice(0, 300);
}
export function normalizeBic(payload: unknown, now = new Date()): EventRow[] {
  const items = (payload as { events?: unknown[] })?.events;
  if (!Array.isArray(items)) throw new Error("Invalid BIC feed.");
  const rows: EventRow[] = [];
  for (const value of items.slice(0, 40)) {
    const e = value as Record<string, unknown>;
    if (
      !e || !e.id || typeof e.title !== "string" || typeof e.url !== "string" ||
      typeof e.utc_start_date !== "string" || typeof e.utc_end_date !== "string"
    ) continue;
    const url = new URL(e.url);
    if (
      url.protocol !== "https:" ||
      url.hostname !== "bangaloreinternationalcentre.org"
    ) continue;
    const start = new Date(e.utc_start_date.replace(" ", "T") + "Z");
    const end = new Date(e.utc_end_date.replace(" ", "T") + "Z");
    if (
      !Number.isFinite(start.getTime()) || !Number.isFinite(end.getTime()) ||
      end < now || end < start
    ) continue;
    rows.push({
      id: `bic-${e.id}`,
      title: decodeTitle(e.title),
      source: "BIC",
      url: url.href,
      area: "Domlur",
      category: "Culture",
      status_note:
        "Confirm RSVP, fees and availability with Bangalore International Centre.",
      starts_at: start.toISOString(),
      ends_at: end.toISOString(),
      checked_at: now.toISOString(),
      published: true,
    });
  }
  return rows;
}

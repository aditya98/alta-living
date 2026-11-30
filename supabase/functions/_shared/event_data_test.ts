import { decodeTitle, normalizeBic } from "./event_data.ts";
const now = new Date("2026-11-30T00:00:00Z");
function equal(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`Expected ${expected}; got ${actual}`);
  }
}
Deno.test("BIC UTC dates, title decoding and attribution", () => {
  const rows = normalizeBic({
    events: [{
      id: 1,
      title: "Arts &amp; Ideas &#8217;",
      url: "https://bangaloreinternationalcentre.org/event/test/",
      utc_start_date: "2026-12-02 13:00:00",
      utc_end_date: "2026-12-02 14:30:00",
    }],
  }, now);
  equal(rows[0].starts_at, "2026-12-02T13:00:00.000Z");
  equal(rows[0].source, "BIC");
  equal(rows[0].title, "Arts & Ideas ’");
  equal(rows[0].checked_at, now.toISOString());
});
Deno.test("expired events and external URLs are excluded", () => {
  const rows = normalizeBic({
    events: [
      {
        id: 1,
        title: "Expired",
        url: "https://bangaloreinternationalcentre.org/event/old/",
        utc_start_date: "2025-12-02 13:00:00",
        utc_end_date: "2025-12-02 14:30:00",
      },
      {
        id: 2,
        title: "Bad link",
        url: "https://example.org",
        utc_start_date: "2026-12-02 13:00:00",
        utc_end_date: "2026-12-02 14:30:00",
      },
      {
        id: 3,
        title: "Invalid",
        url: "https://bangaloreinternationalcentre.org/event/invalid/",
        utc_start_date: "invalid",
        utc_end_date: "invalid",
      },
    ],
  }, now);
  equal(rows.length, 0);
});
Deno.test("feed input is bounded and malformed payloads fail", () => {
  let failed = false;
  try {
    normalizeBic({ not_events: [] }, now);
  } catch {
    failed = true;
  }
  equal(failed, true);
  equal(decodeTitle("x".repeat(400)).length, 300);
});

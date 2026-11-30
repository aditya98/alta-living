"""Refresh bundled BIC event metadata from its public Events Calendar API.

No authentication, scraping, or RSVP actions. Uses titles, times and source
links only; no external artwork or full descriptions are bundled. Snapshot is
dated, and expired events are hidden. Confirm reuse terms before public launch.
"""
from urllib.request import Request, urlopen
from datetime import datetime, timezone
from pathlib import Path
import json, html

root = Path(__file__).resolve().parents[1]
url = 'https://bangaloreinternationalcentre.org/wp-json/tribe/events/v1/events?per_page=40'
request = Request(url, headers={'User-Agent':'AltaLivingPrototype/0.1 (+https://www.altaliving.in)'})
data = json.loads(urlopen(request, timeout=30).read())
checked = datetime.now(timezone.utc).isoformat()
rows = []
for event in data['events']:
    rows.append({
      'id': 'bic-' + str(event['id']), 'title': html.unescape(event['title']),
      'source': 'BIC', 'url': event['url'], 'area': 'Domlur',
      'category': 'Culture',
      'starts_at': event['utc_start_date'].replace(' ', 'T') + 'Z',
      'ends_at': event['utc_end_date'].replace(' ', 'T') + 'Z',
      'checked_at': checked,
      'status_note': 'Source: Bangalore International Centre. Confirm RSVP, fees and availability with the organizer.',
    })
folder = root / 'assets/data'
folder.mkdir(exist_ok=True)
(folder / 'events.json').write_text(json.dumps(rows, indent=2, ensure_ascii=False) + '\n')
# SQL seed uses a fixed metadata snapshot; the deployed sync refreshes it later.
sql = "-- Public BIC metadata snapshot. Not a real-time ticket or RSVP feed.\n"
sql += "insert into public.local_events(id,title,source,url,area,category,starts_at,ends_at,checked_at,status_note,published)\n"
sql += "select id,title,source,url,area,category,starts_at,ends_at,checked_at,status_note,true from jsonb_to_recordset($events$"
sql += json.dumps(rows, ensure_ascii=False)
sql += "$events$::jsonb) as x(id text,title text,source text,url text,area text,category text,starts_at timestamptz,ends_at timestamptz,checked_at timestamptz,status_note text)\non conflict(id) do nothing;\n"
(root / 'supabase/events_seed.sql').write_text(sql)
print(f'Saved {len(rows)} source-attributed BIC events, checked {checked}.')

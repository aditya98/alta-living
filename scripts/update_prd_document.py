"""Update the existing Word PRD without replacing unrelated user-authored content.

Requires python-docx==1.2.0. Keeps a backup and copies the updated artifact into
docs/PRD.docx for development handover. Does not recreate the document/styles.
"""
import argparse
from pathlib import Path
import shutil
from copy import deepcopy
from docx import Document
from docx.oxml import OxmlElement
from docx.text.paragraph import Paragraph

ROOT = Path(__file__).resolve().parents[1]
VERSION = 'Version 0.3 · Development handover / staging specification · 30 Nov 2026'

REQUIREMENTS = {
    'AL-02': ('Search/filter/sort', 'Area/name word-prefix search, budget, bedrooms, rent basis and selected-date availability; 30 displayed results per server page.'),
    'AL-06': ('Saved-only comparison', 'Saved Homes → Compare; searchable bounded selector contains saved homes only; at most three selected; unsaving removes a comparison choice. Rent basis, separate deposit and draft terms remain explicit.'),
    'AL-08': ('Saved homes / collections', 'Owner-scoped shortlist and named collections; add/remove, rename/delete. No default budget exclusion of favourites. Maximum 100 saved homes per user.'),
    'AL-20': ('Ask Alta / chat history', 'Mindtrip-inspired scrollable conversation, starter prompts, bounded pinned composer and direct-browse context cards; real configured AI only; private history and unanswered saved questions.'),
    'AL-24': ('Account/security', 'Email sign-up/sign-in/sign-out, recovery request and authenticated password update; immutable Supabase user ID scopes private state. A provider browser launch is not a successful login.'),
    'AL-27': ('Separate global search', 'Standalone Search Alta area. All homes is a grouped catalogue entry, not a wall of properties; query handoff uses server search.'),
    'AL-28': ('Optional in-app tutorials', 'Nonblocking first-visit tour with Next/Back/Skip/replay via Help; property-specific guidance uses current listing facts. Completion/dismissal is device-local and requires no sign-in.'),
    'AL-29': ('Private user profile', 'Airbnb-inspired own-account profile: preferred name, optional bio/occupation/home city/languages and initials-avatar colour. Preserve living preferences; validate revisions/RLS. No public profile or fabricated identity badge.'),
    'AL-30': ('Google / Apple / Facebook login', 'Gated Supabase PKCE browser flows, native callback registration and cancellation/error/session-return handling. Credentials and exact redirects are required; demo controls are inactive.'),
    'AL-31': ('Predictable transitions', 'Immediate section switching; short opaque detail fade, stable page identity and reduced-motion support. Detail push/back preserves prior filtered or saved views.'),
    'AL-32': ('Container deployment', 'Locked official Supabase services, shared Traefik, n8n and separate PostgreSQL; private networks, persistent storage, health-check declarations and opt-in HTTPS. Actual Docker startup/config/runtime acceptance is required.'),
}


def after(paragraph, text, style=None):
    element = OxmlElement('w:p')
    paragraph._p.addnext(element)
    new = Paragraph(element, paragraph._parent)
    new.text = text
    if style:
        new.style = style
    return new


def update(source, backup):
    doc = Document(source)
    if not doc.paragraphs or 'Product Requirements Document' not in doc.paragraphs[0].text:
        raise ValueError('Unexpected document; preserving the original.')
    if any(p.text.startswith('12. Current implementation') for p in doc.paragraphs):
        raise ValueError('This document already contains the update; review it instead of duplicating sections.')
    table = next((t for t in doc.tables if any(row.cells[0].text.strip() == 'AL-01' for row in t.rows)), None)
    if table is None:
        raise ValueError('Requirements table not found; preserving the original.')
    backup.parent.mkdir(parents=True, exist_ok=True)
    if backup.exists() and backup.read_bytes() != source.read_bytes():
        raise ValueError('Backup already exists; refusing to overwrite it.')
    if not backup.exists():
        shutil.copy2(source, backup)
    after(doc.paragraphs[0], VERSION)
    for t in doc.tables:
        for row in t.rows:
            if row.cells[0].text.strip() == 'Visitor':
                row.cells[1].text = 'Browse, search, inspect conditions, discover Bengaluru and take/replay optional tutorials'
                row.cells[2].text = 'Published public catalogue and optional help only'
            if row.cells[0].text.strip() == 'Resident / applicant':
                row.cells[1].text = 'Save, compare saved homes, plan, request stays, track status and manage private profile/preferences'
    existing = {row.cells[0].text.strip(): row for row in table.rows}
    for key, (title, acceptance) in REQUIREMENTS.items():
        row = existing.get(key)
        if row is None:
            # Preserve the source's table layout, including non-integer grid
            # widths produced by its original editor, rather than normalizing it.
            table._tbl.append(deepcopy(table.rows[-1]._tr))
            row = table.rows[-1]
        row.cells[0].text = key
        row.cells[1].text = title
        row.cells[2].text = acceptance
    heading = next(p for p in doc.paragraphs if p.text.strip() == '5. Functional requirements')
    heading.insert_paragraph_before('4. Latest experience and infrastructure decisions', style=heading.style)
    for text in [
        'Retain Alta’s forest green, warm yellow and off-white palette, using Airbnb-style photo-led property browsing and Mindtrip-style workspace/chat layouts without copying competitor claims.',
        'Comparison belongs within Saved Homes and includes only the user’s saved shortlist, with at most three homes selected.',
        'First-time education is optional and replayable. Private user profiles, living preferences and provider consent are distinct flows.',
        'Google, Apple and Facebook login are gated Supabase PKCE integrations. Identity is scoped to the immutable user ID, not the presence or uniqueness of email.',
        'Container configuration covers the official Supabase service stack, separate n8n/PostgreSQL and one shared Traefik HTTP proxy. Databases remain private. Configuration is not a running deployment.',
    ]:
        heading.insert_paragraph_before(text)
    scale = next(p for p in doc.paragraphs if p.text.startswith('9. Scale targets'))
    after(scale, 'Near-term inventory target: 200 rentable units, potentially grouped into fewer homes/buildings. Unit count is not listing count. Catalogue browsing remains server-paginated; saved homes hydrate independently of the visible page. The 200-entry client cache is not an inventory cap. Comparison uses the per-user saved shortlist (maximum 100) and at most three detail panels. A 200-entry regression is not a hosted load-test SLA.')
    boundaries = next(p for p in doc.paragraphs if p.text.startswith('7. Explicit boundaries'))
    after(boundaries, 'Also outside this release: public profiles/profile-photo uploads and automatic n8n workflow activation. Social buttons, native callback registrations and Docker files do not certify live provider login or backend readiness.')
    metrics = next(p for p in doc.paragraphs if p.text.startswith('11. Metrics to instrument'))
    metrics.insert_paragraph_before('8. Configure and physically test all three social providers, exact redirects, Apple relay/missing email, cancellation and restored sessions. No provider is active merely because its button exists.')
    metrics.insert_paragraph_before('9. Install Docker/Compose 2.24.4+ and complete real configuration/startup, API/database/n8n health, DNS/TLS, owner setup, least-privilege webhooks and backup/restore acceptance. Docker is currently unavailable in the coding environment.')
    doc.add_paragraph('12. Current implementation and validation checkpoint', style=heading.style)
    for text in [
        '54 Flutter tests passed; analyzer reports no issues. Coverage includes rapid navigation, reduced motion, detail/back-state preservation, private profiles, saved-only comparison, optional tutorials and mocked OAuth launch/cancel/session return.',
        '67 isolated PostgreSQL contract checks passed, including profile ownership/validation and booking concurrency. Three Deno normalization tests previously passed.',
        'Web release, Android debug and iOS simulator builds succeeded. Physical-device acceptance, production signing and store releases remain outstanding.',
        '15 static deployment checks passed for source hashes/licence, Compose shapes, port/network isolation, persistent volumes, local/TLS routing and temporary credential-file guards. These are not Docker runtime checks.',
        'The Supabase stack is commit-locked and hash-verified. Docker is absent: no live backend/n8n containers, production environment, activated workflows or certificates were created.',
        'Hosted Supabase/provider credentials, official rental conditions, production monitoring/backups and real Google/Apple/Facebook callback acceptance remain unconfigured/unvalidated. No paid AI/voice calls or live-site deployment were performed.',
        'Supporting development documents: docs/PRD.md, docs/present-features.md, docs/validation.md, docs/social-login-profiles.md and deploy/README.md.',
    ]:
        doc.add_paragraph(text)
    doc.core_properties.title = 'Alta Living — Product Requirements Document'
    doc.core_properties.version = '0.3'
    temporary = source.with_name(source.stem + '.updated.docx')
    if temporary.exists():
        raise ValueError('Temporary document exists; preserving it.')
    doc.save(temporary)
    checked = Document(temporary)
    rows = {r.cells[0].text.strip() for t in checked.tables for r in t.rows}
    if not set(REQUIREMENTS) <= rows:
        raise ValueError('Document validation failed; original remains unchanged.')
    temporary.replace(source)
    destination = ROOT / 'docs/PRD.docx'
    shutil.copy2(source, destination)
    print(f'Updated {source}; repository copy: {destination}; backup: {backup}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--backup', type=Path, required=True)
    args = parser.parse_args()
    update(args.source.resolve(), args.backup.resolve())

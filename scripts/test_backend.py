"""Isolated PostgreSQL contract tests. Never connects to a production database.

Dependencies: pgserver, psycopg[binary]. The temporary cluster has minimal auth
and storage stubs, not a complete Supabase stack. Run from the project root.
"""
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta
from pathlib import Path
from tempfile import mkdtemp
import pgserver
import psycopg
from psycopg.types.json import Jsonb

ROOT = Path(__file__).resolve().parents[1]
server = pgserver.get_server(mkdtemp(prefix='alta-postgres-'), cleanup_mode='delete')
uri = server.get_uri()
db = psycopg.connect(uri, autocommit=True)
db.execute("""
  create role anon; create role authenticated; create role service_role bypassrls;
  create schema auth; create schema storage;
  create table auth.users(id uuid primary key);
  create function auth.uid() returns uuid language sql stable as
    $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
  grant usage on schema public,auth,storage to anon,authenticated,service_role;
  grant execute on function auth.uid() to anon,authenticated,service_role;
  create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
  create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text);
  alter table storage.objects enable row level security;
""")
for migration in sorted((ROOT / 'supabase/migrations').glob('*.sql')):
    db.execute(migration.read_text())
db.execute((ROOT / 'supabase/seed.sql').read_text())
db.execute((ROOT / 'supabase/events_seed.sql').read_text())
USER_A = '00000000-0000-0000-0000-000000000001'
USER_B = '00000000-0000-0000-0000-000000000002'
db.execute('insert into auth.users values (%s),(%s)', (USER_A, USER_B))
start = date.today() + timedelta(days=1)
end = start + timedelta(days=30)
checks = 0

def check(condition, label):
    global checks
    assert condition, label
    checks += 1
    print('PASS:', label)

def fails(fn, label, contains=None):
    try:
        fn()
    except psycopg.Error as error:
        check(contains is None or contains in str(error), label)
    else:
        raise AssertionError(label + ': unexpectedly succeeded')

def as_user(uid=USER_A):
    conn = psycopg.connect(uri, autocommit=True)
    conn.execute('set role authenticated')
    conn.execute("select set_config('request.jwt.claim.sub',%s,false)", (uid,))
    return conn

def quote(conn, begin=start, finish=end):
    return conn.execute("select public.quote_stay('harbour',%s,%s)", (begin, finish)).fetchone()[0]

def expected(q):
    return {k:v for k,v in q.items() if k not in ('currency','billing_basis')}

def request(conn, key, q, begin=start, finish=end):
    return conn.execute("select public.request_booking('harbour',%s,%s,%s,%s)",
        (begin, finish, key, Jsonb(expected(q)))).fetchone()[0]

try:
    a, b = as_user(), as_user(USER_B)
    catalog = db.execute('select * from public.search_homes(%s,%s)', (start,end)).fetchall()
    check(len(catalog) == 8, 'seeded catalog and availability RPC execute')
    filtered = db.execute("select * from public.search_homes(%s,%s,'JP Nagar',40000,2)", (start,end)).fetchall()
    check(len(filtered) == 1 and filtered[0][0]['id'] == 'harbour', 'server search, bedroom and budget filters')
    short = db.execute('select * from public.search_homes(%s,%s)', (start,start+timedelta(days=2))).fetchall()
    check(all(h[0]['available_units'] == 0 for h in short), 'minimum stay respected in discovery')
    q = quote(a)
    check(q['rent'] == 35000 and q['deposit'] == 35000 and q['nights'] == 30, 'server quote agrees with Flutter pricing')
    fails(lambda: quote(a,start,start+timedelta(days=6)), 'too-short quote rejected', 'minimum stay')
    fails(lambda: quote(a,None,end), 'null dates rejected')
    wrong = dict(q, rent=1)
    fails(lambda: request(a,'stale-price-key-123',wrong), 'client price tampering rejected', 'quote changed')
    booking = request(a,'same-request-key-123',q)
    again = request(a,'same-request-key-123',q)
    check(booking['id'] == again['id'] and booking['status'] == 'pending', 'idempotent pending booking')
    check(b.execute('select count(*) from public.bookings').fetchone()[0] == 0, 'another user cannot read private bookings')
    fails(lambda: b.execute('select public.cancel_booking_request(%s)', (booking['id'],)), 'another user cannot cancel request')
    fails(lambda: a.execute('update public.bookings set status=\'confirmed\''), 'direct booking writes denied')
    fails(lambda: a.execute('select * from public.units'), 'private inventory denied')
    fails(lambda: a.execute('select public.confirm_booking(%s)', (booking['id'],)), 'users cannot approve themselves')
    fails(lambda: db.execute('select public.confirm_booking(%s)', (booking['id'],)), 'draft terms cannot be confirmed', 'Draft terms')
    a.execute("select public.set_saved_home('harbour',true)")
    a.execute("select public.set_saved_home('harbour',true)")
    check(a.execute('select count(*) from public.saved_homes').fetchone()[0] == 1, 'shortlist mutation is retry-safe and owner scoped')
    fails(lambda: a.execute('insert into public.saved_homes values (%s,%s)', (USER_B,'lantern')), 'shortlist ownership enforced')
    a.execute('insert into public.enquiries(user_id,home_id,message) values (%s,%s,%s)', (USER_A,'harbour','Is this home pet friendly?'))
    check(b.execute('select count(*) from public.enquiries').fetchone()[0] == 0, 'enquiries are private')
    # Finalized policy is a test fixture only; existing draft snapshots stay draft.
    db.execute("update public.homes set rules=jsonb_set(rules,'{is_draft}','false') where id='harbour'")
    q = quote(a)
    first = request(a,'official-request-key-1',q)
    second = request(b,'official-request-key-2',q)
    db.execute('select public.confirm_booking(%s)', (first['id'],))
    fails(lambda: db.execute('select public.confirm_booking(%s)', (second['id'],)), 'overlapping confirmations rejected atomically', 'exclusion constraint')
    after = db.execute("select * from public.search_homes(%s,%s,'Harbour')", (start,end)).fetchone()[0]
    check(after['available_units'] == 0, 'confirmed inventory removed from discovery')
    q2 = quote(a,end,end+timedelta(days=30))
    adjacent = request(a,'adjacent-stay-request',q2,end,end+timedelta(days=30))
    db.execute('select public.confirm_booking(%s)', (adjacent['id'],))
    check(True, 'adjacent checkout/check-in dates can both confirm')
    fails(lambda: a.execute('select public.cancel_booking_request(%s)', (first['id'],)), 'confirmed stays require operator cancellation review')
    a.execute('select public.cancel_booking_request(%s)', (booking['id'],))
    check(a.execute('select status from public.bookings where id=%s', (booking['id'],)).fetchone()[0] == 'cancelled', 'own pending request can be withdrawn')
    # Concurrent HTTP-like retries each use an independent authenticated connection.
    future_start = end+timedelta(days=60)
    future_end = future_start+timedelta(days=30)
    future_quote = quote(a,future_start,future_end)
    def retry(_):
        with as_user() as conn:
            return request(conn,'parallel-idempotency-key',future_quote,future_start,future_end)['id']
    with ThreadPoolExecutor(max_workers=6) as pool:
        ids = list(pool.map(retry,range(12)))
    check(len(set(ids)) == 1, 'concurrent retries produce exactly one request')
    fails(lambda: db.execute("update public.homes set latitude=12.9 where id='harbour'"), 'coordinates must be supplied as a pair')
    db.execute("update public.homes set latitude=12.91,longitude=77.58 where id='harbour'")
    mapped = db.execute("select * from public.search_homes(%s,%s,'Harbour')",(future_start,future_end)).fetchone()[0]
    check(mapped['latitude'] == 12.91 and mapped['longitude'] == 77.58,'exact coordinates returned through discovery API')
    fails(lambda: a.execute("insert into public.local_events(id) values('fake')"), 'tenants cannot publish fabricated events')
    fails(lambda: a.execute("select public.consume_assistant_quota(%s,'text')",(USER_A,)), 'users cannot bypass assistant usage control')
    fails(lambda: a.execute("select public.replace_bic_events('[]')"), 'only trusted services may synchronize events')
    granted = [db.execute("select public.consume_assistant_quota(%s,'text')",(USER_A,)).fetchone()[0] for _ in range(31)]
    check(sum(granted) == 30 and not granted[-1],'daily AI request quota is enforced')
    def consume(_):
        with psycopg.connect(uri,autocommit=True) as conn:
            conn.execute('set role service_role')
            return conn.execute("select public.consume_assistant_quota(%s,'text')",(USER_B,)).fetchone()[0]
    with ThreadPoolExecutor(max_workers=6) as pool:
        results = list(pool.map(consume,range(40)))
    check(sum(results) == 30,'concurrent requests cannot exceed the AI quota')
    snapshot = [dict(id='bic-check-'+str(i),title='Contract test '+str(i),source='BIC',
      url='https://bangaloreinternationalcentre.org/event/contract-'+str(i)+'/',area='Domlur',category='Culture',
      status_note='Test fixture, not published outside the isolated database.',starts_at=str(start),ends_at=str(end),checked_at=str(date.today())) for i in range(2)]
    db.execute('select public.replace_bic_events(%s)',(Jsonb(snapshot),))
    check(a.execute('select count(*) from public.local_events').fetchone()[0] == 2,'event snapshot is publicly readable without tenant writes')
    db.execute('select public.replace_bic_events(%s)',(Jsonb(snapshot[:1]),))
    check(a.execute('select count(*) from public.local_events').fetchone()[0] == 1,'omitted events are archived atomically')
    fails(lambda: db.execute('select public.replace_bic_events(null)'), 'null feed cannot archive valid events')
    check(a.execute('select count(*) from public.local_events').fetchone()[0] == 1,'invalid snapshot preserves previous events')
    past = dict(snapshot[0],id='expired-fixture',source='Other',starts_at=str(start-timedelta(days=5)),ends_at=str(start-timedelta(days=3)))
    db.execute('insert into public.local_events(id,title,source,url,area,category,status_note,starts_at,ends_at,checked_at,published) values (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,true)',
      tuple(past[k] for k in ['id','title','source','url','area','category','status_note','starts_at','ends_at','checked_at']))
    check(a.execute("select count(*) from public.local_events where id='expired-fixture'").fetchone()[0] == 0,'expired events are hidden by database policy')
    from uuid import uuid4
    record_id=str(uuid4())
    payload={'summary':'Private collection overview','home_ids':['harbour'],'place_ids':[],'items':[]}
    record=a.execute('select public.write_flow_record(%s,%s,%s,%s,0)',(record_id,'collection','Near work',Jsonb(payload))).fetchone()[0]
    check(record['revision']==1,'owner-scoped workspace record is created')
    a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(record_id,'collection','Near work updated',Jsonb(payload)))
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(record_id,'collection','Stale edit',Jsonb(payload))),'stale workspace edits rejected')
    check(b.execute('select public.get_flow_record(%s)',(record_id,)).fetchone()[0] is None,'another tenant cannot hydrate private workspace content')
    catalog=a.execute('select * from public.flow_catalog()').fetchall()
    summary=next(row[0] for row in catalog if row[0]['id']==record_id)
    check(summary['data']['_partial'] and summary['data']['home_count']==1 and 'home_ids' not in summary['data'],'workspace listing returns a lightweight catalog')
    token=a.execute('select public.share_flow_record(%s)',(record_id,)).fetchone()[0]
    with psycopg.connect(uri,autocommit=True) as guest:
        guest.execute('set role anon')
        shared=guest.execute('select public.read_flow_share(%s)',(token,)).fetchone()[0]
        check(shared['name']=='Near work updated' and 'user_id' not in shared,'explicit bearer share exposes only the selected record')
        fails(lambda:guest.execute('select * from public.flow_records'),'anonymous private-workspace enumeration denied')
        a.execute('select public.revoke_flow_share(%s)',(record_id,))
        check(guest.execute('select public.read_flow_share(%s)',(token,)).fetchone()[0] is None,'revoked share links stop working')
    fails(lambda:b.execute('select public.share_flow_record(%s)',(record_id,)),'another tenant cannot share the owner record')
    bad={'items':[{'id':'bad','label':'Bad','type':'Link','url':'javascript:alert(1)','note':''}]}
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,0)',(str(uuid4()),'guide','Unsafe',Jsonb(bad))),'unsafe shared-content links rejected')
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,0)',(str(uuid4()),'guide','Malformed',Jsonb({'items':[{}]}))),'malformed planning content rejected')
    profile_id=str(uuid4())
    profile_data={'bio':'Settling into Bengaluru','occupation':'Designer','hometown':'Mysuru','languages':['English','Kannada'],'avatar_style':'forest','area':'JP Nagar','budget':75000,'tone':'Neutral','interests':['Art']}
    profile=a.execute('select public.write_flow_record(%s,%s,%s,%s,0)',(profile_id,'profile','Alex',Jsonb(profile_data))).fetchone()[0]
    check(profile['data']['bio']==profile_data['bio'],'private profile details persist alongside living preferences')
    check(b.execute('select public.get_flow_record(%s)',(profile_id,)).fetchone()[0] is None,'another user cannot read a profile')
    fails(lambda:b.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(profile_id,'profile','Intruder',Jsonb(profile_data))),'another user cannot edit a profile')
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(profile_id,'profile','Alex',Jsonb(dict(profile_data,bio='x'*501)))),'profile biography length enforced')
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(profile_id,'profile','Alex',Jsonb(dict(profile_data,avatar_style='https://tracker.example/a')))),'arbitrary avatar URLs rejected')
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(profile_id,'profile','Alex',Jsonb(dict(profile_data,languages=['unsupported'])))),'profile language options enforced')
    fails(lambda:a.execute('select public.write_flow_record(%s,%s,%s,%s,1)',(profile_id,'profile','Alex',Jsonb(dict(profile_data,languages=['English']*7)))),'profile language list bounded')
    check(a.execute('select public.is_alta_staff()').fetchone()[0] is False,'new user is not implicitly an Alta operator')
    fails(lambda:a.execute('insert into public.alta_staff values(%s,true)',(USER_A,)),'tenant cannot provision staff role')
    fails(lambda:a.execute('select * from public.staff_booking_queue()'),'operator queues require staff authorization')
    db.execute('insert into public.alta_staff values(%s,true)',(USER_A,))
    check(a.execute('select public.is_alta_staff()').fetchone()[0] is True,'trusted provisioning enables the staff role')
    pending=a.execute('select id from public.bookings where request_key=%s',('parallel-idempotency-key',)).fetchone()[0]
    reviewed=a.execute("select public.staff_review_booking(%s,'approve','Verified final terms')",(pending,)).fetchone()[0]
    check(reviewed['status']=='confirmed','authorized staff review confirms only final conflict-free requests')
    check(a.execute('select count(*) from public.booking_review_audit where booking_id=%s',(pending,)).fetchone()[0]==1,'staff approval is audited')
    fails(lambda:b.execute('select public.staff_review_booking(%s,%s,%s)',(second['id'],'approve','Not authorized')),'tenant cannot invoke staff confirmation')
    draft_home={'name':'Test draft','area':'JP Nagar','description':'Private test property','bedrooms':1,'square_feet':600,'monthly_rent':37000,
      'unit_count':2,'unit_type':'Entire home','image':'https://www.altaliving.in/homes/harbour/08-1bhk-bedroom.jpg','rules':q['rules']}
    submission_id=str(uuid4())
    a.execute('select public.write_flow_record(%s,%s,%s,%s,0)',(submission_id,'service_request','Owner application',Jsonb({'category':'Owner submission','status':'pending','home':draft_home})))
    draft_id=a.execute('select public.staff_create_draft_home(%s,%s)',(Jsonb(draft_home),submission_id)).fetchone()[0]
    repeated_id=a.execute('select public.staff_create_draft_home(%s,%s)',(Jsonb(draft_home),submission_id)).fetchone()[0]
    check(draft_id==repeated_id,'owner-submission draft creation is idempotent')
    check(db.execute('select published from public.homes where id=%s',(draft_id,)).fetchone()[0] is False,'owner intake cannot publish a listing')
    rules=db.execute('select rules from public.homes where id=%s',(draft_id,)).fetchone()[0]
    fails(lambda:a.execute('select public.staff_update_home(%s,37000,%s,true,1)',(draft_id,Jsonb(rules))),'draft policies cannot be published through operations')
    rules['is_draft']=False
    a.execute('select public.staff_update_home(%s,37000,%s,true,1)',(draft_id,Jsonb(rules)))
    fails(lambda:a.execute('select public.staff_update_home(%s,38000,%s,true,1)',(draft_id,Jsonb(rules))),'stale staff policy updates rejected')
    check(b.execute('select count(*) from public.get_homes_by_ids(%s,%s,%s)',([draft_id],future_start,future_end)).fetchone()[0]==1,'approved catalog detail supports IDs outside the discovery page')
    fails(lambda:b.execute('select source_submission from public.homes'),'public reads cannot expose private intake linkage')
    first_page=db.execute('select * from public.search_homes(%s,%s,\'\',10000000,null,3,0)',(future_start,future_end)).fetchall()
    next_page=db.execute('select * from public.search_homes(%s,%s,\'\',10000000,null,3,3)',(future_start,future_end)).fetchall()
    check({r[0]['id']for r in first_page}.isdisjoint({r[0]['id']for r in next_page}),'stable discovery pages have no duplicate results')
    prefix=db.execute("select * from public.search_homes(%s,%s,'Har')",(future_start,future_end)).fetchall()
    check(prefix[0][0]['id']=='harbour','indexed word-prefix discovery supports autocomplete')
    a.close(); b.close()
    print(f'\n{checks} PostgreSQL contract checks passed. Hosted Supabase auth/storage still need integration testing.')
finally:
    db.close()
    server.cleanup()

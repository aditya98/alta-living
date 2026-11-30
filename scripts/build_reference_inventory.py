"""Write source traceability without shipping captures, private example text,
passwords, personal addresses or competitor marketing content in the app.
"""
from pathlib import Path
import csv, json, sys

root=Path(__file__).resolve().parents[1]
temp=Path(sys.argv[1])
families={
 'landing':('Positioning / acquisition','Alta discovery hero','/explore','Adapted'),
 'auth':('Account and recovery','Email/password account + recovery; third-party OAuth/OTP not connected','/settings','Partial / configured auth'),
 'preferences':('Onboarding / preferences','Optional living preferences, interests and assistant style','/preferences','Adapted'),
 'discovery':('Search / filters / discovery','Bengaluru homes with bounded pages, dates, budget and rent basis','/explore','Adapted'),
 'detail':('Property / location detail','Alta facts, terms, gallery, map and enquiry','/homes/:id','Adapted'),
 'gallery':('Photos / photo tour','Alta-owned photo viewer; no competitor photographs','/homes/:id/photos','Partial: viewing supported; uploads and room-tag editing deferred'),
 'notes':('Reviews / impressions / comments','Private visit impressions and planning notes, not imported public trust scores','/homes/:id','Partial adaptation'),
 'collections':('Saved / wishlist / collection','Named private home/place collections, edit/remove and controlled read-only sharing','/collections','Adapted'),
 'map':('Map / location / routing','Area-centre/exact-coordinate map; no routing or certainty from unverified addresses','/city','Partial adaptation'),
 'request':('Reservation / checkout / payment','Accepted authoritative quote and pending Alta request; no payment simulation','/homes/:id/request','Partial; payment integration required'),
 'events':('Experience / service discovery','Bengaluru places, dated BIC feed and outbound providers; no ticket reservation','/city','Partial adaptation'),
 'plan':('Trips / itinerary / calendar','Personal move-in plan, notes, scheduling, reorder and calendar','/plans','Adapted; not a reservation'),
 'sharing':('Invites / publishing / sharing','Explicit read-only collection/guide link and revocation; no multi-user messaging','/workspace/:id','Partial adaptation'),
 'chat':('Chat / messages / voice','Private questions/history and gated AI/voice; resident-host realtime chat deferred','/chats','Partial / gated providers'),
 'documents':('Media / receipts / documents','Private manual document tracker; scanning/uploads/extraction deferred','/documents','Partial; secure document integration required'),
 'guides':('Guides / content / inspiration','Editable local guides and source links, private until explicitly shared','/guides','Adapted; media-to-guide AI deferred'),
 'updates':('Notifications / support / feedback','Real in-app request status inbox and recorded support requests','/updates','Partial; delivery/helpdesk integration required'),
 'owners':('Host / owner / listing setup','Alta-managed owner application and authorized staff draft/policy review','/list-your-home','Adapted; no independent self-publishing'),
 'operations':('Host calendar / listing / earnings','Staff request/policy queues; dynamic rates, earnings, payout calendars not simulated','/operations','Partial adaptation'),
 'identity':('Identity / selfie / liveness','Not implemented; regulated provider and retention decisions needed','—','Deferred'),
 'money':('Payments / payouts / insurance / gift cards','No fake money flows; ledger, gateway, tax/licence decisions required','—','Deferred'),
 'privacy':('Account privacy / export / deletion','Private settings and recorded deletion review; no instant deletion/export certification','/settings','Partial adaptation'),
 'localization':('Language / currency / translation','Shared English UI/INR; real translation/currency services not simulated','—','Deferred'),
}
mindtrip=[
(1,1,'landing'),(2,3,'discovery'),(4,9,'auth'),(10,11,'preferences'),(12,15,'auth'),(16,31,'preferences'),(32,33,'discovery'),
(34,37,'chat'),(38,48,'documents'),(49,54,'chat'),(55,62,'detail'),(63,67,'notes'),(68,71,'collections'),(72,72,'chat'),(73,77,'plan'),
(78,83,'money'),(84,86,'map'),(87,114,'discovery'),(115,122,'sharing'),(123,129,'chat'),(130,157,'plan'),(158,161,'detail'),(162,177,'notes'),
(178,183,'plan'),(184,186,'documents'),(187,190,'sharing'),(191,199,'preferences'),(200,219,'plan'),(220,223,'preferences'),(224,231,'discovery'),
(232,243,'collections'),(244,248,'updates'),(249,256,'guides'),(257,263,'money'),(264,317,'guides'),(318,323,'documents'),(324,331,'money'),
(332,337,'sharing'),(338,339,'discovery'),(340,343,'preferences'),(344,345,'plan'),(346,350,'documents'),(351,351,'landing'),(352,362,'preferences'),
(363,363,'privacy'),(364,369,'auth'),(370,370,'chat'),(371,374,'auth'),(375,375,'chat')]
ios=[(1,13,'auth'),(14,15,'updates'),(16,35,'discovery'),(36,54,'detail'),(55,83,'discovery'),(84,100,'detail'),(101,114,'request'),(115,128,'money'),
(129,133,'gallery'),(134,145,'notes'),(146,150,'detail'),(151,160,'map'),(161,182,'owners'),(183,188,'chat'),(189,191,'detail'),(192,194,'updates'),
(195,199,'collections'),(200,223,'events'),(224,239,'identity'),(240,254,'events'),(255,285,'collections'),(286,320,'plan'),(321,358,'chat'),
(359,376,'owners'),(377,387,'operations'),(388,407,'guides'),(408,420,'money'),(421,431,'money'),(432,454,'preferences'),(455,481,'owners'),
(482,489,'privacy'),(490,499,'auth'),(500,503,'privacy'),(504,506,'money'),(507,509,'localization'),(510,512,'auth')]
web=[(1,13,'auth'),(14,35,'discovery'),(36,52,'detail'),(53,60,'sharing'),(61,64,'gallery'),(65,69,'detail'),(70,85,'request'),(86,97,'identity'),
(98,107,'notes'),(108,112,'map'),(113,116,'owners'),(117,124,'updates'),(125,155,'events'),(156,170,'events'),(171,240,'owners'),(241,280,'operations'),
(281,328,'gallery'),(329,358,'detail'),(359,374,'guides'),(375,437,'operations'),(438,439,'updates'),(440,445,'money'),(446,463,'collections'),
(464,481,'plan'),(482,502,'request'),(503,504,'guides'),(505,532,'chat'),(533,554,'preferences'),(555,555,'updates'),(556,558,'localization'),
(559,571,'money'),(572,586,'auth'),(587,607,'privacy'),(608,610,'updates'),(611,623,'money'),(624,628,'operations'),(629,636,'auth')]
audit=[]
for source,platform,ledger,ocr,ranges in [
 ('Mindtrip','web',temp/'alta-full-review/ledger.json',temp/'alta-full-ocr.json',mindtrip),
 ('Airbnb','ios',temp/'alta-airbnb-review/ledger.json',temp/'alta-airbnb-review/ios-ocr.json',ios),
 ('Airbnb','web',temp/'alta-airbnb-review/ledger.json',temp/'alta-airbnb-review/web-ocr.json',web)]:
    source_rows=json.loads(ledger.read_text());texts={r['file']:' '.join(x['text'] for x in r['lines']).lower() for r in json.loads(ocr.read_text())}
    for entry in source_rows:
        file=entry['file']
        if source=='Airbnb' and ('iOS' in file)!=(platform=='ios'):continue
        number=int(file[-7:-4]);family=next((kind for start,end,kind in ranges if start<=number<=end),None)
        if family is None:raise ValueError('Unmapped screenshot: '+file)
        title,adaptation,route,status=families[family]
        if 'recently viewed' in texts[file] and family=='collections':
            adaptation='Named collections are supported; recently-viewed history is not implemented.'
            status='Partial: recently-viewed history deferred'
        signals=[s for s in ['search','map','filter','date','save','share','delete','review','password','price','calendar','note','upload','request','confirm','cancel','profile','payment','publish'] if s in texts[file]]
        audit.append({'source':source,'platform':platform,'screen':f'{number:03}','file':file,'sha256':entry['sha256'],
          'flow_family':title,'observed_ui_signals':'; '.join(signals),'alta_adaptation':adaptation,'route':route,'status':status,
          'review_method':'Numbered visual overview + full local OCR'})
if len(audit)!=1523:raise ValueError(f'Expected 1523 screenshot records, found {len(audit)}')
with (root/'docs/reference-screen-inventory.csv').open('w',newline='') as handle:
    writer=csv.DictWriter(handle,fieldnames=list(audit[0]));writer.writeheader();writer.writerows(audit)
print('Saved',len(audit),'audited screenshot records; originals and personal example content were not bundled.')

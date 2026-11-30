-- SAMPLE inventory and DRAFT terms, NOT a copy of live availability.
insert into public.homes(id,name,area,description,bedrooms,square_feet,monthly_rent,image,unit_type,metro,published,rules)
select id,name,area,description,bedrooms,square_feet,monthly_rent,'assets/images/'||id||'.jpg',unit_type,metro,true,
  '{"minimum_nights":7,"deposit_months":1,"notice_days":15,"cancellation":"Draft: contact Alta before arrival; any refund requires review.","inclusions":["Furnished home","Wi-Fi","Housekeeping"],"is_draft":true}'::jsonb
from (values
 ('harbour','Harbour','JP Nagar','Rooms in a two-bedroom home in Dollars Colony, JP Nagar.',2,900,35000,'Private room','400 m to JP Nagar 4th Phase Metro'),
 ('lantern','Lantern','Hulimavu','Light-filled one-bedroom homes off Bannerghatta Road.',1,600,35000,'Private room','1 km to Kalena Agrahara Metro'),
 ('linden','Linden','Hulimavu','One-bedroom homes and a studio in a small building.',1,600,35000,'Private room','1 km to Hulimavu Metro'),
 ('meridian','Meridian','Hulimavu','Furnished two-bedroom homes close to everyday essentials.',2,1100,35000,'Private room','1 km to Hulimavu Metro'),
 ('wren','Wren','Vasanthapura','A welcoming one-bedroom retreat off Kanakapura Road.',1,600,45000,'Private room','1.9 km to Konankunte Cross Metro'),
 ('cedar','Cedar','Bellandur','Spacious three-bedroom homes on the Outer Ring Road.',3,1900,45000,'Private room','800 m to Cessna Business Park'),
 ('juniper','Juniper','Yelachenahalli','A three-bedroom home with room to spread out.',3,2100,45000,'Private room','750 m to Yelachenahalli Metro'),
 ('skyline','Skyline','Bilekahalli','A one-bedroom executive suite close to IIM Bangalore.',1,600,62000,'Entire home','2 km to IIMB Metro')
) as v(id,name,area,description,bedrooms,square_feet,monthly_rent,unit_type,metro)
on conflict (id) do nothing;
insert into public.units(home_id,label) select id,'Demo unit 01' from public.homes
where id in ('harbour','lantern','linden','meridian','wren') on conflict (home_id,label) do nothing;

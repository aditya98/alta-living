-- Additional Alta-owned photo assets; no competitor photography.
update public.homes set images='["assets/images/harbour-gallery-1.jpg", "assets/images/harbour-gallery-2.jpg"]'::jsonb where id='harbour' and images='[]'::jsonb;
update public.homes set images='["assets/images/cedar-gallery-1.jpg"]'::jsonb where id='cedar' and images='[]'::jsonb;
update public.homes set images='["assets/images/lantern-gallery-1.jpg"]'::jsonb where id='lantern' and images='[]'::jsonb;
update public.homes set images='["assets/images/linden-gallery-1.jpg"]'::jsonb where id='linden' and images='[]'::jsonb;
update public.homes set images='["assets/images/skyline-gallery-1.jpg", "assets/images/skyline-gallery-2.jpg"]'::jsonb where id='skyline' and images='[]'::jsonb;

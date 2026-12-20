-- Keep the eligible sites in sync with CulturalCreature.curatedGlobalCreatures.
begin;
drop policy if exists "collectibles: insert own" on public.user_collectibles;
revoke insert, update on public.user_collectibles from public, anon, authenticated;

create or replace function public.collect_hunt_creature(
  p_creature text, p_lat double precision, p_lon double precision,
  p_accuracy double precision, p_time timestamptz
) returns timestamptz
language plpgsql security definer set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  site_lat double precision;
  site_lon double precision;
  hav double precision;
  saved timestamptz;
begin
  if uid is null or (p_lat between -90 and 90 and p_lon between -180 and 180
    and p_accuracy > 0 and p_accuracy <= 50
    and p_time between now() - interval '30 seconds' and now() + interval '5 seconds') is not true
  then raise exception 'Fresh precise GPS required'; end if;

  select lat, lon into site_lat, site_lon from (values
    ('c_johor', 1.4586, 103.7618),
    ('c_taiyaki', 35.6655, 139.7708),
    ('c_maneki', 35.6480, 139.6486),
    ('c_burger', 35.1983, -111.6513),
    ('c_bao', 31.2272, 121.4922),
    ('c_elephant', 13.7437, 100.4888),
    ('c_owl', 37.9715, 23.7267),
    ('c_nandi', 9.9195, 78.1193),
    ('c_moose', 51.1784, -115.5708),
    ('c_hornbill', 2.2889, 111.8289),
    ('c_croissant', 48.8867, 2.3431)
  ) as sites(id, lat, lon) where id = p_creature;
  if not found then raise exception 'Unknown Hunt site'; end if;

  hav := sin(radians(p_lat - site_lat)/2)^2
    + cos(radians(site_lat))*cos(radians(p_lat))*sin(radians(p_lon - site_lon)/2)^2;
  if hav > sin(50.0 / (2 * 6371000))^2 then
    raise exception 'Outside Hunt radius';
  end if;

  insert into public.user_collectibles(user_id, collectible_id)
    values (uid, p_creature) on conflict do nothing;
  select collected_at into saved from public.user_collectibles
    where user_id = uid and collectible_id = p_creature;
  return saved;
end;
$$;
revoke all on function public.collect_hunt_creature(text,float8,float8,float8,timestamptz) from public, anon;
grant execute on function public.collect_hunt_creature(text,float8,float8,float8,timestamptz) to authenticated;
commit;

-- An approved contribution is a second way to earn one permanent Hunt icon.
-- Match the subject in the title, never generic terms in an address or review.
begin;
create or replace function public.hunt_subject_id(post_title text)
returns text language sql immutable strict set search_path = ''
as $$
  select id from (values
    ('c_laksa', 'sarawak laksa|laksa sarawak|kuching laksa|laksa kuching'),
    ('c_nasi_lemak', 'nasi lemak'),
    ('c_cendol', 'penang (cendol|chendul)|(cendol|chendul) penang'),
    ('c_batik', 'batik|batik malaysia'),
    ('c_batu', 'batu caves|gua batu'),
    ('c_klcc', 'petronas (twin )?towers|menara berkembar petronas|klcc'),
    ('c_langkawi', 'langkawi eagle|dataran lang|eagle square'),
    ('c_kinabalu', 'mount kinabalu|gunung kinabalu|kinabalu park'),
    ('c_orangutan', 'orang ?utan(s)?'),
    ('c_rafflesia', 'rafflesia'),
    ('c_turtle', 'sea turtle(s)?|cherating turtle sanctuary'),
    ('c_wau', 'wau bulan'),
    ('c_hornbill', 'hornbill(s)?|burung kenyalang'),
    ('c_johor', 'malayan tiger|johor tiger|harimau malaya|sultan ibrahim building'),
    ('c_taiyaki', 'taiyaki|tsukiji market'),
    ('c_maneki', 'maneki (neko|cat)|gotokuji temple'),
    ('c_burger', 'cowboy slider|route 66'),
    ('c_bao', 'bao bao dumpling|yuyuan old street'),
    ('c_elephant', 'royal chang|wat arun'),
    ('c_owl', 'athena owl|parthenon|acropolis of athens'),
    ('c_nandi', 'nandi sentinel|meenakshi (amman )?temple'),
    ('c_moose', 'timber moose|banff bow valley'),
    ('c_croissant', 'croissant(s)?')
  ) as subjects(id, pattern)
  where regexp_replace(lower(post_title), '[^[:alnum:]]+', ' ', 'g')
        ~ ('(^| )(' || pattern || ')( |$)')
  order by id limit 1
$$;

create or replace function public.award_discovery_hunt_icon()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  icon text := public.hunt_subject_id(new.title);
begin
  if icon is not null then
    insert into public.user_collectibles (user_id, collectible_id)
    values (new.user_id, icon)
    on conflict (user_id, collectible_id) do nothing;
  end if;
  return new;
end;
$$;
revoke all on function public.award_discovery_hunt_icon() from public, anon, authenticated;

drop trigger if exists award_discovery_hunt_icon on public.discoveries;
create trigger award_discovery_hunt_icon after insert or update on public.discoveries
for each row when (new.user_id is not null and new.is_approved and new.review_status = 'approved')
execute function public.award_discovery_hunt_icon();

insert into public.user_collectibles (user_id, collectible_id)
select distinct user_id, public.hunt_subject_id(title)
from public.discoveries
where user_id is not null and is_approved and review_status = 'approved'
  and public.hunt_subject_id(title) is not null
on conflict (user_id, collectible_id) do nothing;
commit;

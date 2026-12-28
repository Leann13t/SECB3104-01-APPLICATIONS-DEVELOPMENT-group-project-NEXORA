-- =============================================================================
-- LoraGuide: real per-user data
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again: every statement checks before creating.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. PROFILES  (one row per user: username, email, avatar, bio)
-- -----------------------------------------------------------------------------
alter table public.profiles add column if not exists bio text;
alter table public.profiles add column if not exists updated_at timestamptz default now();

alter table public.profiles enable row level security;

drop policy if exists "profiles: read own" on public.profiles;
create policy "profiles: read own" on public.profiles
  for select to authenticated using (auth.uid() = id);

drop policy if exists "profiles: insert own" on public.profiles;
create policy "profiles: insert own" on public.profiles
  for insert to authenticated with check (auth.uid() = id);

drop policy if exists "profiles: update own" on public.profiles;
create policy "profiles: update own" on public.profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- -----------------------------------------------------------------------------
-- 2. DISCOVERIES  (cultural gems shared by users)
-- -----------------------------------------------------------------------------
alter table public.discoveries add column if not exists location text;
alter table public.discoveries add column if not exists cultural_significance text;
alter table public.discoveries add column if not exists contributor text;
alter table public.discoveries add column if not exists is_approved boolean not null default false;
alter table public.discoveries add column if not exists updated_at timestamptz not null default now();

alter table public.discoveries alter column id set default gen_random_uuid();
alter table public.discoveries alter column created_at set default now();
alter table public.discoveries alter column user_id set default auth.uid();
alter table public.discoveries alter column user_id drop not null; -- starter content has no owner

alter table public.discoveries drop constraint if exists discoveries_category_check;
alter table public.discoveries add constraint discoveries_category_check
  check (category in ('food', 'heritage', 'murals', 'crafts', 'other'));

alter table public.discoveries enable row level security;

-- Everyone (guests included) sees approved gems; owners also see their own
-- pending ones.
drop policy if exists "discoveries: read approved or own" on public.discoveries;
create policy "discoveries: read approved or own" on public.discoveries
  for select using (is_approved or auth.uid() = user_id);

drop policy if exists "discoveries: insert own" on public.discoveries;
create policy "discoveries: insert own" on public.discoveries
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "discoveries: update own" on public.discoveries;
create policy "discoveries: update own" on public.discoveries
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "discoveries: delete own" on public.discoveries;
create policy "discoveries: delete own" on public.discoveries
  for delete to authenticated using (auth.uid() = user_id);

-- App users cannot approve their own posts. New posts start "In Review", and
-- editing the content sends a post back to review. Approve posts in the
-- Table Editor (set is_approved = true); the dashboard is not an app user.
create or replace function public.discoveries_review_guard()
returns trigger
language plpgsql
as $$
begin
  if auth.uid() is not null then
    if tg_op = 'INSERT' then
      new.is_approved := false;
    elsif (new.title, new.description, new.category, new.image_url,
           new.location, new.latitude, new.longitude, new.cultural_significance)
          is distinct from
          (old.title, old.description, old.category, old.image_url,
           old.location, old.latitude, old.longitude, old.cultural_significance) then
      new.is_approved := false;
    else
      new.is_approved := old.is_approved;
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists discoveries_review_guard on public.discoveries;
create trigger discoveries_review_guard
  before insert or update on public.discoveries
  for each row execute function public.discoveries_review_guard();

-- -----------------------------------------------------------------------------
-- 3. SAVED DISCOVERIES  (bookmarks)
-- -----------------------------------------------------------------------------
create table if not exists public.saved_discoveries (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  discovery_id uuid not null references public.discoveries (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, discovery_id)
);

alter table public.saved_discoveries enable row level security;

drop policy if exists "saved: read own" on public.saved_discoveries;
create policy "saved: read own" on public.saved_discoveries
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "saved: insert own" on public.saved_discoveries;
create policy "saved: insert own" on public.saved_discoveries
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "saved: delete own" on public.saved_discoveries;
create policy "saved: delete own" on public.saved_discoveries
  for delete to authenticated using (auth.uid() = user_id);

-- -----------------------------------------------------------------------------
-- 4. USER COLLECTIBLES  (Hunt creatures each user has collected)
-- -----------------------------------------------------------------------------
create table if not exists public.user_collectibles (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  collectible_id text not null,
  collected_at timestamptz not null default now(),
  primary key (user_id, collectible_id)
);

alter table public.user_collectibles enable row level security;

drop policy if exists "collectibles: read own" on public.user_collectibles;
create policy "collectibles: read own" on public.user_collectibles
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "collectibles: insert own" on public.user_collectibles;
create policy "collectibles: insert own" on public.user_collectibles
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "collectibles: delete own" on public.user_collectibles;
create policy "collectibles: delete own" on public.user_collectibles
  for delete to authenticated using (auth.uid() = user_id);

-- -----------------------------------------------------------------------------
-- 5. STORAGE  (photos; each user writes only inside a folder named by their id)
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('discoveries', 'discoveries', true), ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "photos: read own folder" on storage.objects;
create policy "photos: read own folder" on storage.objects
  for select to authenticated
  using (bucket_id in ('discoveries', 'avatars')
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "photos: upload to own folder" on storage.objects;
create policy "photos: upload to own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id in ('discoveries', 'avatars')
              and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "photos: update own folder" on storage.objects;
create policy "photos: update own folder" on storage.objects
  for update to authenticated
  using (bucket_id in ('discoveries', 'avatars')
         and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "photos: delete own folder" on storage.objects;
create policy "photos: delete own folder" on storage.objects
  for delete to authenticated
  using (bucket_id in ('discoveries', 'avatars')
         and (storage.foldername(name))[1] = auth.uid()::text);

-- -----------------------------------------------------------------------------
-- 6. STARTER CONTENT  (approved sample gems, so Home and Map are not empty)
--    Not owned by any user. Delete them in the Table Editor whenever you like.
-- -----------------------------------------------------------------------------
insert into public.discoveries
  (title, category, location, description, latitude, longitude, contributor,
   cultural_significance, is_approved, user_id)
select v.title, v.category, v.location, v.description, v.latitude, v.longitude,
       v.contributor, v.cultural_significance, true, null
from (values
  ('Tan Hiok Nee Cultural Street', 'heritage',
   'Jalan Tan Hiok Nee, Johor Bahru, Johor, Malaysia',
   'Historic cultural lane in downtown Johor Bahru named after leader Tan Hiok Nee, featuring century-old bakeries, traditional Hainanese coffee shops, and pre-war Chinese shophouses.',
   1.4578, 103.7644, 'LoraGuide Team',
   'Center of Johor Bahru Chinese diaspora heritage and historical Ngee Heng Kongsi trade history along Sungai Segget.'),
  ('Restoran Hua Mui & Authentic Johor Laksa', 'food',
   'Jalan Trus, Bandar Johor Bahru, Johor, Malaysia',
   'Iconic heritage cafe operating since 1946 serving traditional Hainanese chicken chop and royal Johor Laksa made with spaghetti and rich spiced fish gravy.',
   1.4582, 103.7648, 'LoraGuide Team',
   'Culinary monument bridging Hainanese migrant cooking with traditional royal Johor Malay banquet recipes.'),
  ('Pasar Karat Heritage Street Murals', 'murals',
   'Jalan Segget, Johor Bahru, Johor, Malaysia',
   'Large-scale urban wall paintings illustrating early Gambier and Pepper traders, traditional river boats, and multiracial street life of old Johor.',
   1.4589, 103.7635, 'LoraGuide Team',
   'Revitalizing old Johor Bahru riverside alleys through public community storytelling and youth arts.'),
  ('Kompleks Kraf Johor (Johor Craft Complex)', 'crafts',
   'Jalan Cenderasari, Larkin, Johor Bahru, Johor, Malaysia',
   'Dedicated artisan center showcasing authentic Johor songket weaving, copper tooling, wood carving, and traditional Zapin musical instruments.',
   1.4932, 103.7431, 'LoraGuide Team',
   'Preserving ancient Malay royal court weaving and Johor Zapin folk heritage for future generations.'),
  ('Sibu Central Market Kampua Stalls', 'food',
   'Jalan Channel, Sibu, Sarawak, Malaysia',
   'Morning hawker stalls serving springy Foochow kampua mee tossed in shallot oil with char siu, alongside kompia buns baked in clay ovens.',
   2.2884, 111.8305, 'LoraGuide Team',
   'Foochow settlers brought these recipes to Sibu in 1901; kampua and kompia remain the town''s signature heritage foods.'),
  ('Tua Pek Kong Temple & Pagoda', 'heritage',
   'Jalan Temple, Sibu, Sarawak, Malaysia',
   'Riverside Taoist temple first built in 1871 with a seven-storey pagoda overlooking the Rajang River.',
   2.2876, 111.8281, 'LoraGuide Team',
   'A landmark of Sibu''s Chinese community that survived wartime bombing and anchors the town''s waterfront festivals.')
) as v(title, category, location, description, latitude, longitude, contributor, cultural_significance)
where not exists (select 1 from public.discoveries d where d.title = v.title);

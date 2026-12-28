-- =============================================================================
-- LoraGuide: automatic AI review of discoveries
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run,
-- after 20261210_real_user_data.sql. Safe to run again.
--
-- The `review-discovery` Edge Function (supabase/functions/review-discovery)
-- asks Gemini whether a post is a real cultural place (food, heritage,
-- murals, crafts or a related attraction) and sets the result here.
-- =============================================================================

-- pending  : waiting for the AI (or the AI call failed; it can be retried)
-- approved : public on Home and Map
-- rejected : only the owner sees it, with the AI's reason in review_note
alter table public.discoveries
  add column if not exists review_status text not null default 'pending';
alter table public.discoveries
  add column if not exists review_note text;

alter table public.discoveries drop constraint if exists discoveries_review_status_check;
alter table public.discoveries add constraint discoveries_review_status_check
  check (review_status in ('pending', 'approved', 'rejected'));

-- Existing rows keep their current state.
update public.discoveries
set review_status = case when is_approved then 'approved' else 'pending' end
where review_status = 'pending' and is_approved;

-- App users still cannot approve their own posts or change the review
-- result. New posts and content edits go back to 'pending'. Only callers
-- without a user (the Edge Function's service role, or the dashboard) can
-- set the review fields. `is_approved` always follows `review_status`, so
-- the existing "read approved or own" policy keeps working.
create or replace function public.discoveries_review_guard()
returns trigger
language plpgsql
as $$
begin
  if auth.uid() is not null then
    if tg_op = 'INSERT' then
      new.review_status := 'pending';
      new.review_note := null;
    elsif (new.title, new.description, new.category, new.image_url,
           new.location, new.latitude, new.longitude, new.cultural_significance)
          is distinct from
          (old.title, old.description, old.category, old.image_url,
           old.location, old.latitude, old.longitude, old.cultural_significance) then
      new.review_status := 'pending';
      new.review_note := null;
    else
      new.review_status := old.review_status;
      new.review_note := old.review_note;
    end if;
  elsif tg_op = 'INSERT' then
    -- Rows added from the dashboard with is_approved = true (starter
    -- content) count as approved.
    if new.is_approved and new.review_status = 'pending' then
      new.review_status := 'approved';
    end if;
  elsif new.is_approved is distinct from old.is_approved
        and new.review_status is not distinct from old.review_status then
    -- Approving by ticking is_approved in the Table Editor still works.
    new.review_status := case when new.is_approved then 'approved' else 'pending' end;
  end if;
  new.is_approved := new.review_status = 'approved';
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists discoveries_review_guard on public.discoveries;
create trigger discoveries_review_guard
  before insert or update on public.discoveries
  for each row execute function public.discoveries_review_guard();

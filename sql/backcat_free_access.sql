-- Back.Cat: free for everyone, private to each user. Run once in the Supabase SQL editor.
--  1. Lets a new signup join Back.Cat themselves (the app calls catalog_join() right after sign-in). No subscription, no tiers.
--  2. Puts a fair-use ceiling on stored rows per user (3,000 songs, 500 royalty statements) so a free account can't be used to fill the database.
--  3. Closes the two helper functions to anonymous (not-signed-in) callers.
--  4. Pitch Log signups also get Back.Cat access, so Pitch Log's song picker works for them.
-- Data privacy is already in place and is NOT changed: every Back.Cat table is locked to the owner's own rows
-- (user_id = signed-in user) AND to people with Back.Cat access.
begin;

create or replace function public.catalog_join()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'not authenticated'; end if;
  insert into platform.app_access (user_id, app) values ((select auth.uid()), 'catalog') on conflict do nothing;
end $$;
revoke all on function public.catalog_join() from public, anon;
grant execute on function public.catalog_join() to authenticated;

-- Fair-use ceilings (raise the numbers any time).
create or replace function song_like_this.enforce_row_cap()
returns trigger language plpgsql security definer set search_path = '' as $$
declare cap int := tg_argv[0]::int; n int;
begin
  execute format('select count(*) from song_like_this.%I where user_id = $1', tg_table_name) into n using new.user_id;
  if n >= cap then
    raise exception 'Back.Cat limit reached: % rows maximum for %', cap, tg_table_name using errcode = 'check_violation';
  end if;
  return new;
end $$;
revoke all on function song_like_this.enforce_row_cap() from public, anon, authenticated;

drop trigger if exists songs_row_cap on song_like_this.songs;
create trigger songs_row_cap before insert on song_like_this.songs
  for each row execute function song_like_this.enforce_row_cap('3000');
drop trigger if exists statements_row_cap on song_like_this.royalty_statements;
create trigger statements_row_cap before insert on song_like_this.royalty_statements
  for each row execute function song_like_this.enforce_row_cap('500');

-- Helper functions: signed-in users only.
revoke all on function song_like_this.overlap_count(text[], text[]) from public, anon;
grant execute on function song_like_this.overlap_count(text[], text[]) to authenticated, service_role;
revoke all on function song_like_this.touch_updated_at() from public, anon;
grant execute on function song_like_this.touch_updated_at() to authenticated, service_role;

-- Pitch Log signups also get Back.Cat (free), so the song picker and Priority panel work for them.
create or replace function public.pitch_log_start_trial()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare uid uuid := (select auth.uid());
begin
  if uid is null then raise exception 'not authenticated'; end if;
  insert into platform.app_access (user_id, app) values (uid, 'pitch_log') on conflict do nothing;
  insert into platform.app_access (user_id, app) values (uid, 'catalog') on conflict do nothing;
  insert into pitch_log.pl_subscriptions (user_id) values (uid) on conflict (user_id) do nothing;
  return public.pitch_log_status();
end $$;

commit;

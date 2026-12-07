-- Back.Cat: export my data + delete my data. Run once in the Supabase SQL editor.

create or replace function public.catalog_export_my_data()
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'exported_at', now(),
    'app', 'back_cat',
    'songs',              coalesce((select jsonb_agg(to_jsonb(t)) from song_like_this.songs t), '[]'::jsonb),
    'song_pro_ids',       coalesce((select jsonb_agg(to_jsonb(t)) from song_like_this.song_pro_ids t), '[]'::jsonb),
    'royalty_statements', coalesce((select jsonb_agg(to_jsonb(t)) from song_like_this.royalty_statements t), '[]'::jsonb),
    'royalty_song_totals',coalesce((select jsonb_agg(to_jsonb(t)) from song_like_this.royalty_song_totals t), '[]'::jsonb),
    'tag_options',        coalesce((select jsonb_agg(to_jsonb(t)) from song_like_this.tag_options t), '[]'::jsonb)
  );
$$;
revoke all on function public.catalog_export_my_data() from public, anon;
grant execute on function public.catalog_export_my_data() to authenticated;

create or replace function public.catalog_delete_my_data()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'Not signed in'; end if;
  delete from song_like_this.royalty_song_totals where user_id = uid;
  delete from song_like_this.song_pro_ids        where user_id = uid;
  delete from song_like_this.royalty_statements  where user_id = uid;
  delete from song_like_this.songs               where user_id = uid;
  delete from song_like_this.tag_options         where user_id = uid;
  delete from platform.app_access                where user_id = uid and app = 'catalog';
  return 'deleted';
end $$;
revoke all on function public.catalog_delete_my_data() from public, anon;
grant execute on function public.catalog_delete_my_data() to authenticated;

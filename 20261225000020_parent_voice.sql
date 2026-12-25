-- ============================================================================
--  Family Learn - «سجّل بصوتك»: the parent's own recordings of the words and
--  sentences of «القراءة والكتابة». Safe to run again: recordings are kept.
--   * only the parent saves and deletes; the family's phones only listen;
--   * a family never reads another family's recordings;
--   * key = '<ar|en>:<text>', audio only, size and number are limited.
-- ============================================================================
create table if not exists public.voice_clips (
  family_id  uuid not null references public.families (id) on delete cascade,
  key        text not null check (key ~ '^(ar|en):.' and length(key) <= 400),
  mime       text not null check (mime ~ '^audio/(mp4|webm|ogg|aac|mpeg|wav)$'),
  data       text not null check (length(data) between 1 and 700000),
  updated_at timestamptz not null default now(),
  primary key (family_id, key)
);
alter table public.voice_clips enable row level security;
revoke all on public.voice_clips from anon, authenticated;

create or replace function public.voice_list() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('key', key) order by key), '[]'::jsonb)
    from public.voice_clips where family_id = app.my_family_id()
$$;

create or replace function public.voice_get(p_key text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('mime', mime, 'data', data)
    from public.voice_clips where family_id = app.my_family_id() and key = p_key
$$;

create or replace function public.voice_save(p_key text, p_mime text, p_data text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_family uuid := app.require_parent();
begin
  if coalesce(p_key, '') !~ '^(ar|en):.' or length(p_key) > 400
     or coalesce(p_mime, '') !~ '^audio/(mp4|webm|ogg|aac|mpeg|wav)$'
     or length(coalesce(p_data, '')) not between 1 and 700000
     or p_data !~ '^[A-Za-z0-9+/]+={0,2}$' then
    perform app.fail('not_found');
  end if;
  if not exists (select 1 from public.voice_clips where family_id = v_family and key = p_key)
     and (select count(*) from public.voice_clips where family_id = v_family) >= 2000 then
    perform app.fail('rate_limited');
  end if;
  insert into public.voice_clips (family_id, key, mime, data) values (v_family, p_key, p_mime, p_data)
  on conflict (family_id, key) do update set mime = excluded.mime, data = excluded.data, updated_at = now();
end $$;

create or replace function public.voice_delete(p_key text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_family uuid := app.require_parent();
begin
  delete from public.voice_clips where family_id = v_family and key = p_key;
end $$;

revoke all on function public.voice_list() from public, anon;
revoke all on function public.voice_get(text) from public, anon;
revoke all on function public.voice_save(text, text, text) from public, anon;
revoke all on function public.voice_delete(text) from public, anon;
grant execute on function public.voice_list() to authenticated;
grant execute on function public.voice_get(text) to authenticated;
grant execute on function public.voice_save(text, text, text) to authenticated;
grant execute on function public.voice_delete(text) to authenticated;
notify pgrst, 'reload schema';

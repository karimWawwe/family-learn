-- ============================================================================
--  Family Learn - handwriting for «الإملاء»: the child writes with a finger,
--  the Edge Function "handwriting" asks Claude to read it EXACTLY as written.
--  This keeps a daily limit per profile (cost control). Safe to run again.
-- ============================================================================
do $$
begin
  if to_regclass('public.handwriting_usage') is null then
    create table public.handwriting_usage (
      profile_id uuid not null references public.profiles (id) on delete cascade,
      day        date not null,
      n          int  not null default 0,
      primary key (profile_id, day)
    );
    alter table public.handwriting_usage enable row level security;
    revoke all on public.handwriting_usage from anon, authenticated;
  end if;
end $$;

-- Called by the Edge Function as the signed-in user: checks the profile and counts one reading.
create or replace function public.handwriting_prepare(p_profile uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_day date := (now() at time zone app.profile_tz(p_profile))::date;
  v_n int;
  v_limit constant int := 150;
begin
  perform app.require_profile(p_profile);
  insert into public.handwriting_usage (profile_id, day, n) values (p_profile, v_day, 1)
  on conflict (profile_id, day) do update set n = public.handwriting_usage.n + 1
  returning n into v_n;
  if v_n > v_limit then perform app.fail('daily_limit'); end if;
  return jsonb_build_object('remaining_today', v_limit - v_n);
end $$;

revoke all on function public.handwriting_prepare(uuid) from public, anon;
grant execute on function public.handwriting_prepare(uuid) to authenticated;
notify pgrst, 'reload schema';

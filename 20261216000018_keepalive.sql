-- Family Learn - keep-alive: a harmless public function the GitHub workflow calls every day,
-- so the free Supabase project sees a successful database query and is never paused.
create or replace function public.keepalive() returns text
language sql stable security definer set search_path = '' as $$
  select 'ok ' || now()::text
$$;
revoke all on function public.keepalive() from public;
grant execute on function public.keepalive() to anon, authenticated;
notify pgrst, 'reload schema';

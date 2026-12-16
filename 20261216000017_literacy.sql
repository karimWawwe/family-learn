-- ============================================================================
--  Family Learn - «القراءة والكتابة» (reading, writing, spelling and
--  pronunciation in Arabic and English), progress per child.
--
--  Needs migrations 0001-0016. Safe to run again: progress is kept.
--   * a child's phone reads and writes only its own progress (app.require_profile);
--   * the parent reads every child of the family (parent dashboard);
--   * item codes are checked, answers trimmed, stars capped, rate limited.
--  Item codes: <ar|en>.<y|o>.lNN       (a finished lesson, with stars)
--              <ar|en>.<y|o>.lNN.eN    (one answer to one exercise)
-- ============================================================================

do $$
begin
  if to_regclass('public.literacy_events') is null then
    create table public.literacy_events (
      id          bigint generated always as identity primary key,
      profile_id  uuid not null references public.profiles (id) on delete cascade,
      item        text not null check (item ~ '^(ar|en)\.(y|o)\.l[0-9]{2}(\.e[0-9]{1,2})?$'),
      kind        text not null check (kind in ('answer', 'lesson')),
      correct     boolean not null default true,
      stars       int not null default 0 check (stars between 0 and 3),
      answer      text not null default '' check (length(answer) <= 300),
      expected    text not null default '' check (length(expected) <= 300),
      created_at  timestamptz not null default now()
    );
    create index literacy_events_profile on public.literacy_events (profile_id, item, created_at desc);
    alter table public.literacy_events enable row level security;
    revoke all on public.literacy_events from anon, authenticated;
  end if;
end $$;

-- Progress of one profile: every exercise (attempts, mistakes, last answer)
-- and every finished lesson (best stars).
create or replace function public.literacy_state(p_profile uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform app.require_profile(p_profile);
  return jsonb_build_object(
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object(
               'item', a.item, 'attempts', a.attempts, 'wrong', a.wrong,
               'last_correct', l.correct, 'last_answer', l.answer, 'expected', l.expected,
               'last_at', l.created_at) order by a.item), '[]'::jsonb)
        from (select item, count(*) attempts, count(*) filter (where not correct) wrong
                from public.literacy_events
               where profile_id = p_profile and kind = 'answer'
               group by item) a
        join lateral (select e.correct, e.answer, e.expected, e.created_at
                        from public.literacy_events e
                       where e.profile_id = p_profile and e.kind = 'answer' and e.item = a.item
                       order by e.created_at desc, e.id desc
                       limit 1) l on true),
    'lessons', (
      select coalesce(jsonb_agg(jsonb_build_object(
               'item', item, 'best_stars', best, 'times', times, 'last_at', last_at) order by item), '[]'::jsonb)
        from (select item, max(stars) best, count(*) times, max(created_at) last_at
                from public.literacy_events
               where profile_id = p_profile and kind = 'lesson'
               group by item) b));
end $$;

-- One answer (p_kind = 'answer') or one finished lesson (p_kind = 'lesson', with stars).
create or replace function public.literacy_log(
  p_profile uuid, p_item text, p_kind text, p_correct boolean, p_stars int, p_answer text, p_expected text
) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform app.require_profile(p_profile);
  if coalesce(p_item, '') !~ '^(ar|en)\.(y|o)\.l[0-9]{2}(\.e[0-9]{1,2})?$'
     or coalesce(p_kind, '') not in ('answer', 'lesson')
     or (p_kind = 'answer' and p_item !~ '\.e[0-9]{1,2}$')
     or (p_kind = 'lesson' and p_item ~ '\.e[0-9]{1,2}$') then
    perform app.fail('not_found');
  end if;
  if (select count(*) from public.literacy_events
       where profile_id = p_profile and created_at > now() - interval '1 minute') >= 90 then
    perform app.fail('rate_limited');
  end if;
  insert into public.literacy_events (profile_id, item, kind, correct, stars, answer, expected)
  values (p_profile, p_item, p_kind,
          case when p_kind = 'answer' then coalesce(p_correct, false) else true end,
          case when p_kind = 'lesson' then least(greatest(coalesce(p_stars, 1), 1), 3) else 0 end,
          left(btrim(coalesce(p_answer, '')), 300),
          left(btrim(coalesce(p_expected, '')), 300));
end $$;

revoke all on function public.literacy_state(uuid) from public, anon;
revoke all on function public.literacy_log(uuid, text, text, boolean, int, text, text) from public, anon;
grant execute on function public.literacy_state(uuid) to authenticated;
grant execute on function public.literacy_log(uuid, text, text, boolean, int, text, text) to authenticated;

notify pgrst, 'reload schema';

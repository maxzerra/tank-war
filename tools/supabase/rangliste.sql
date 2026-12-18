-- Tank War: Rangliste (einmal im Supabase SQL Editor ausführen, nach setup.sql)
-- Zeigt die besten 50 Konto-Spieler nach Level (XP) oder Siegen. Nur der Spielername wird gezeigt, nie der Benutzername.
create or replace function public.tw_rangliste(t text default null, o text default 'xp') returns json
language plpgsql stable security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); r json;
begin
  with k as (
    select name, updated_at,
      left(trim(regexp_replace(coalesce(data->'names'->>0, ''), '[[:cntrl:]<>]', '', 'g')), 12) as nick,
      case when data->>'xp' ~ '^[0-9]{1,9}$' then (data->>'xp')::int else 0 end as xp,
      case when data->>'w' ~ '^[0-9]{1,7}$' then (data->>'w')::int else 0 end as w
    from tw_konten),
  s as (
    select *, rank() over (order by case when o = 'w' then w else xp end desc,
                                    case when o = 'w' then xp else w end desc) as pl
    from k where xp > 0 or w > 0)
  select json_build_object(
    'top', coalesce((select json_agg(json_build_object('p', pl, 'n', nick, 'x', xp, 'w', w, 'me', name = me) order by pl, updated_at)
                     from (select * from s order by pl, updated_at limit 50) x), '[]'::json),
    'me', (select json_build_object('p', pl, 'n', nick, 'x', xp, 'w', w) from s where name = me))
  into r;
  return r;
end $$;
revoke all on function public.tw_rangliste(text, text) from public;
grant execute on function public.tw_rangliste(text, text) to anon, authenticated;

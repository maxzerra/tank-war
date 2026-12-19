-- Tank War: Saison-Pass (nach setup.sql, rangliste.sql, schutz.sql und belohnungen.sql ausführen). Kann mehrfach ausgeführt werden.
-- Enthält schon die Grenzen aus belohnungen.sql (260 XP pro Match + 1000, 6000 XP pro Tag; am Doppel-XP-Wochenende doppelt). belohnungen.sql danach NICHT mehr ausführen, sonst fehlen die Saison-XP.
-- Saison n dauert 28 Tage ab Montag 14.12.2026 00:00 UTC (gleich wie im Spiel: SZ0).
-- Saison-XP für die Rangliste = die geprüften XP aus schutz.sql (dx), gezählt nur in der laufenden Saison.
-- Der Saison-Stand im Spiel (data.sz, data.fx) wird wie bisher im data-JSON gespeichert.

alter table public.tw_konten
  add column if not exists s_nr int not null default 0,   -- Saison, zu der s_xp gehört
  add column if not exists s_xp int not null default 0;   -- geprüfte XP in dieser Saison

create or replace function public.tw_saison() returns int
language sql stable set search_path = public as $$
  select greatest(1, floor(extract(epoch from now() - timestamptz '2026-12-14 00:00:00+00') / (28 * 86400))::int + 1)
$$;
revoke all on function public.tw_saison() from public, anon, authenticated;

create or replace function public.tw_speichern(t text, d jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  n text := tw_wer(t); k tw_konten; heute date := (now() at time zone 'Europe/Berlin')::date;
  sek int; dm int; dw int; dx int; sn int := tw_saison();
  -- Doppel-XP-Wochenende (Sa/So in geraden Kalenderwochen, wie im Spiel): doppelte XP-Grenzen
  x2 int := case when extract(isodow from now() at time zone 'Europe/Berlin') in (6, 7)
    and extract(week from now() at time zone 'Europe/Berlin')::int % 2 = 0 then 2 else 1 end;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if d is null or jsonb_typeof(d) <> 'object' then return json_build_object('err', 'daten'); end if;
  select * into k from tw_konten where name = n for update;
  if k.r_at is null then
    -- erster Stand dieses Kontos (zählt nicht für die Saison)
    dm := least(tw_zahl(d, 'm'), 60); dw := least(tw_zahl(d, 'w'), 30, dm); dx := least(tw_zahl(d, 'xp'), 3000);
    update tw_konten set data = d, updated_at = now(), rm = dm, rw = dw, rx = dx, r_at = now(),
      r_tag = heute, r_tm = 0, r_tw = 0, r_tx = 0, s_nr = sn, s_xp = 0 where name = n;
    return json_build_object('ok', true);
  end if;
  if k.r_tag is distinct from heute then k.r_tm := 0; k.r_tw := 0; k.r_tx := 0; end if;
  if k.s_nr is distinct from sn then k.s_xp := 0; end if;
  sek := greatest(0, extract(epoch from now() - k.r_at))::int;
  dm := greatest(0, tw_zahl(d, 'm') - tw_zahl(k.data, 'm'));
  dm := least(dm, sek / 40, greatest(0, 60 - k.r_tm));
  dw := greatest(0, tw_zahl(d, 'w') - tw_zahl(k.data, 'w'));
  dw := least(dw, dm, greatest(0, 60 - k.r_tw));
  dx := greatest(0, tw_zahl(d, 'xp') - tw_zahl(k.data, 'xp'));
  dx := least(dx, case when dm > 0 then dm * 260 * x2 + 1000 else 0 end, greatest(0, 6000 * x2 - k.r_tx));
  update tw_konten set data = d, updated_at = now(),
    rm = rm + dm, rw = rw + dw, rx = rx + dx,
    r_at = case when dm > 0 then now() else r_at end,
    r_tag = heute, r_tm = k.r_tm + dm, r_tw = k.r_tw + dw, r_tx = k.r_tx + dx,
    s_nr = sn, s_xp = k.s_xp + dx
  where name = n;
  return json_build_object('ok', true);
end $$;
revoke all on function public.tw_speichern(text, jsonb) from public;
grant execute on function public.tw_speichern(text, jsonb) to anon, authenticated;

-- Rangliste: o = 'xp' (Level), 'w' (Siege) oder 's' (Saison-XP der laufenden Saison)
create or replace function public.tw_rangliste(t text default null, o text default 'xp') returns json
language plpgsql stable security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); r json; sn int := tw_saison();
begin
  with k as (
    select name, updated_at,
      left(trim(regexp_replace(coalesce(data->'names'->>0, ''), '[[:cntrl:]<>]', '', 'g')), 12) as nick,
      rx as xp, rw as w, case when s_nr = sn then s_xp else 0 end as s
    from tw_konten),
  s as (
    select *, rank() over (order by case when o = 'w' then w when o = 's' then s else xp end desc,
                                    case when o = 'w' then xp else w end desc) as pl
    from k where case when o = 's' then s > 0 else xp > 0 or w > 0 end)
  select json_build_object(
    'top', coalesce((select json_agg(json_build_object('p', pl, 'n', nick, 'x', xp, 'w', w, 's', s, 'me', name = me) order by pl, updated_at)
                     from (select * from s order by pl, updated_at limit 50) x), '[]'::json),
    'me', (select json_build_object('p', pl, 'n', nick, 'x', xp, 'w', w, 's', s) from s where name = me),
    'saison', sn)
  into r;
  return r;
end $$;
revoke all on function public.tw_rangliste(text, text) from public;
grant execute on function public.tw_rangliste(text, text) to anon, authenticated;

-- Tank War: Schutz für die Rangliste (einmal im Supabase SQL Editor ausführen, nach setup.sql und rangliste.sql)
-- Der Spielstand vom Gerät wird weiter ganz gespeichert. Für die Rangliste zählt aber nur, was plausibel ist:
--   * höchstens 1 Match je 40 Sekunden seit dem letzten gezählten Match
--   * Siege höchstens so viele wie Matches
--   * XP nur zusammen mit Matches: höchstens 130 pro Match + 700 (Aufgaben, Erfolge)
--   * pro Tag höchstens 60 Matches, 60 Siege und 5000 XP
--   * der erste Stand eines Kontos zählt höchstens mit 3000 XP, 30 Siegen und 60 Matches
-- Kann mehrfach ausgeführt werden.

alter table public.tw_konten
  add column if not exists rx int not null default 0,          -- XP für die Rangliste
  add column if not exists rw int not null default 0,          -- Siege für die Rangliste
  add column if not exists rm int not null default 0,          -- Matches für die Rangliste
  add column if not exists r_at timestamptz,                   -- letztes Speichern
  add column if not exists r_tag date,                         -- Tag der Tageszähler
  add column if not exists r_tm int not null default 0,        -- Matches heute
  add column if not exists r_tw int not null default 0,        -- Siege heute
  add column if not exists r_tx int not null default 0;        -- XP heute

create or replace function public.tw_zahl(d jsonb, k text) returns int
language sql immutable set search_path = public as $$
  select case when d->>k ~ '^[0-9]{1,9}$' then (d->>k)::int else 0 end
$$;
revoke all on function public.tw_zahl(jsonb, text) from public, anon, authenticated;

-- Bestehende Konten einmal übernehmen (mit denselben Obergrenzen wie ein neuer Stand)
update public.tw_konten set
  rx = least(tw_zahl(data, 'xp'), 3000), rw = least(tw_zahl(data, 'w'), 30, least(tw_zahl(data, 'm'), 60)),
  rm = least(tw_zahl(data, 'm'), 60), r_at = now()
where r_at is null and data <> '{}'::jsonb;

create or replace function public.tw_speichern(t text, d jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  n text := tw_wer(t); k tw_konten; heute date := (now() at time zone 'Europe/Berlin')::date;
  sek int; dm int; dw int; dx int; tm int; tw int; tx int;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if d is null or jsonb_typeof(d) <> 'object' then return json_build_object('err', 'daten'); end if;
  select * into k from tw_konten where name = n for update;
  if k.r_at is null then
    -- erster Stand dieses Kontos
    dm := least(tw_zahl(d, 'm'), 60); dw := least(tw_zahl(d, 'w'), 30, dm); dx := least(tw_zahl(d, 'xp'), 3000);
    update tw_konten set data = d, updated_at = now(), rm = dm, rw = dw, rx = dx, r_at = now(),
      r_tag = heute, r_tm = 0, r_tw = 0, r_tx = 0 where name = n;
    return json_build_object('ok', true);
  end if;
  if k.r_tag is distinct from heute then k.r_tm := 0; k.r_tw := 0; k.r_tx := 0; end if;
  sek := greatest(0, extract(epoch from now() - k.r_at))::int;
  -- Zuwachs gegenüber dem zuletzt gespeicherten Stand, gedeckelt
  dm := greatest(0, tw_zahl(d, 'm') - tw_zahl(k.data, 'm'));
  dm := least(dm, sek / 40, greatest(0, 60 - k.r_tm));
  dw := greatest(0, tw_zahl(d, 'w') - tw_zahl(k.data, 'w'));
  dw := least(dw, dm, greatest(0, 60 - k.r_tw));
  dx := greatest(0, tw_zahl(d, 'xp') - tw_zahl(k.data, 'xp'));
  dx := least(dx, case when dm > 0 then dm * 130 + 700 else 0 end, greatest(0, 5000 - k.r_tx));
  update tw_konten set data = d, updated_at = now(),
    rm = rm + dm, rw = rw + dw, rx = rx + dx,
    r_at = case when dm > 0 then now() else r_at end,
    r_tag = heute, r_tm = k.r_tm + dm, r_tw = k.r_tw + dw, r_tx = k.r_tx + dx
  where name = n;
  return json_build_object('ok', true);
end $$;
revoke all on function public.tw_speichern(text, jsonb) from public;
grant execute on function public.tw_speichern(text, jsonb) to anon, authenticated;

-- Rangliste liest nur noch die geprüften Werte
create or replace function public.tw_rangliste(t text default null, o text default 'xp') returns json
language plpgsql stable security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); r json;
begin
  with k as (
    select name, updated_at,
      left(trim(regexp_replace(coalesce(data->'names'->>0, ''), '[[:cntrl:]<>]', '', 'g')), 12) as nick,
      rx as xp, rw as w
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

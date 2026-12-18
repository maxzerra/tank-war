-- Tank War: Wochen-Challenge (einmal ausführen, nach setup.sql). Kann mehrfach ausgeführt werden.
-- Pro Konto und Woche zählt die beste Zeit bis zum Sieg (in Zehntelsekunden).
-- Plausibilität: nur die aktuelle Woche (Montag bis 3 Uhr auch noch die letzte), 5 bis 80 Runden,
-- mindestens 3 Sekunden pro Runde, höchstens 1 Stunde, höchstens 1 Zeit je 15 Sekunden pro Konto.

create table if not exists public.tw_woche (
  name text not null references public.tw_konten(name) on delete cascade,
  woche text not null check (woche ~ '^[0-9]{4}-W[0-9]{2}$'),
  zeit int not null,                         -- beste Zeit in Zehntelsekunden
  runden int not null,
  versuche int not null default 1,
  best_at timestamptz not null default now(),
  last_at timestamptz not null default now(),
  primary key (name, woche)
);
create index if not exists tw_woche_rang on public.tw_woche (woche, zeit, best_at);
alter table public.tw_woche enable row level security;
revoke all on public.tw_woche from anon, authenticated;

create or replace function public.tw_woche_jetzt(verzug interval default '0'::interval) returns text
language sql stable set search_path = public as $$
  select to_char((now() - verzug) at time zone 'Europe/Berlin', 'IYYY-"W"IW')
$$;
revoke all on function public.tw_woche_jetzt(interval) from public, anon, authenticated;

create or replace function public.tw_woche_senden(t text, w text, z int, r int) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t); k tw_woche; pl int;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if w is null or (w <> tw_woche_jetzt() and w <> tw_woche_jetzt('3 hours')) then return json_build_object('err', 'woche'); end if;
  if z is null or r is null or r < 5 or r > 80 or z < r * 30 or z > 36000 then return json_build_object('err', 'zeit'); end if;
  select * into k from tw_woche where name = n and woche = w for update;
  if found then
    if k.last_at > now() - interval '15 seconds' then return json_build_object('err', 'schnell'); end if;
    update tw_woche set versuche = versuche + 1, last_at = now(),
      zeit = least(zeit, z), runden = case when z < zeit then r else runden end,
      best_at = case when z < zeit then now() else best_at end
    where name = n and woche = w;
  else
    insert into tw_woche(name, woche, zeit, runden) values (n, w, z, r);
  end if;
  select count(*) + 1 into pl from tw_woche x
    where x.woche = w and (x.zeit, x.best_at) < (select y.zeit, y.best_at from tw_woche y where y.name = n and y.woche = w);
  return json_build_object('ok', true, 'best', (select zeit from tw_woche where name = n and woche = w), 'platz', pl);
end $$;
revoke all on function public.tw_woche_senden(text, text, int, int) from public;
grant execute on function public.tw_woche_senden(text, text, int, int) to anon, authenticated;

create or replace function public.tw_woche_top(t text default null, w text default null) returns json
language plpgsql stable security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); wk text := coalesce(w, tw_woche_jetzt()); r json;
begin
  with s as (
    select x.name, x.zeit, x.best_at,
      left(trim(regexp_replace(coalesce(k.data->'names'->>0, ''), '[[:cntrl:]<>]', '', 'g')), 12) as nick,
      rank() over (order by x.zeit, x.best_at) as pl
    from tw_woche x join tw_konten k on k.name = x.name where x.woche = wk)
  select json_build_object('w', wk,
    'top', coalesce((select json_agg(json_build_object('p', pl, 'n', nick, 'z', zeit, 'me', name = me) order by pl)
                     from (select * from s order by pl limit 20) y), '[]'::json),
    'me', (select json_build_object('p', pl, 'z', zeit) from s where name = me))
  into r;
  return r;
end $$;
revoke all on function public.tw_woche_top(text, text) from public;
grant execute on function public.tw_woche_top(text, text) to anon, authenticated;

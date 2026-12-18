-- Tank War: Online-Rang mit Wertungspunkten (Elo) und Ligen. Nach setup.sql und freunde.sql ausführen. Kann mehrfach ausgeführt werden.
-- Fälschungssicher, so gut es ohne Spiel-Server geht:
--   * Jedes Match hat eine Match-ID vom Host. Jeder Spieler mit Konto holt beim Start eine Startmarke (tw_rang_start).
--   * Am Ende meldet jeder sein Ergebnis (Plätze aller Konto-Spieler per Freundes-Code). Gewertet wird erst,
--     wenn die Mehrheit der beteiligten Konten (mindestens 2) dasselbe Ergebnis meldet.
--   * Nur Konten mit Startmarke zählen, das Match muss mindestens 45 Sekunden gedauert haben (Serverzeit),
--     Meldungen nach 40 Minuten verfallen.
--   * Dieselben zwei Konten zählen höchstens 6 Matches pro Tag gegeneinander (gegen Punkte-Schieben).
-- Tabellen nur über die Funktionen erreichbar (RLS an, keine Rechte).

create table if not exists public.tw_rang (
  name text primary key references public.tw_konten(name) on delete cascade,
  elo int not null default 1000,
  spiele int not null default 0,
  siege int not null default 0,
  hoch int not null default 1000,
  updated_at timestamptz not null default now()
);
create index if not exists tw_rang_elo on public.tw_rang (elo desc);

create table if not exists public.tw_rang_lauf (
  mid text not null,
  name text not null references public.tw_konten(name) on delete cascade,
  started_at timestamptz not null default now(),
  primary key (mid, name)
);
create index if not exists tw_rang_lauf_at on public.tw_rang_lauf (started_at);

create table if not exists public.tw_rang_meldung (
  mid text not null,
  name text not null references public.tw_konten(name) on delete cascade,
  erg text not null,
  at timestamptz not null default now(),
  primary key (mid, name)
);

create table if not exists public.tw_rang_spiel (
  mid text not null,
  name text not null references public.tw_konten(name) on delete cascade,
  platz int not null,
  d int not null,
  at timestamptz not null default now(),
  primary key (mid, name)
);
create index if not exists tw_rang_spiel_name on public.tw_rang_spiel (name, at);

alter table public.tw_rang enable row level security;
alter table public.tw_rang_lauf enable row level security;
alter table public.tw_rang_meldung enable row level security;
alter table public.tw_rang_spiel enable row level security;
revoke all on public.tw_rang, public.tw_rang_lauf, public.tw_rang_meldung, public.tw_rang_spiel from anon, authenticated;

-- Startmarke: beim Start jedes Online-Matches. Alte Einträge werden aufgeräumt.
create or replace function public.tw_rang_start(t text, m text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t);
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if m is null or m !~ '^[a-z0-9]{12,24}$' then return json_build_object('err', 'id'); end if;
  delete from tw_rang_lauf where started_at < now() - interval '2 hours';
  delete from tw_rang_meldung where at < now() - interval '2 hours';
  if (select count(*) from tw_rang_lauf where name = n and started_at > now() - interval '1 minute') >= 6 then
    return json_build_object('err', 'schnell'); end if;
  insert into tw_rang_lauf(mid, name) values (m, n) on conflict do nothing;
  return json_build_object('ok', true, 'f', tw_fid_von(n));
end $$;

-- Ergebnis melden: r = [[Freundes-Code, Platz], ...], Platz 1 = bester. Gleicher Platz = Unentschieden (zählt nicht).
create or replace function public.tw_rang_melden(t text, m text, r jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  n text := tw_wer(t); l tw_rang_lauf; e jsonb; nm text; pl int; v_erg text; k int; need int; agree int;
  names text[] := '{}'; places int[] := '{}'; elos int[]; games int[]; i int; j int; cnt int; s numeric; ex numeric; dd numeric; kf int;
  ds int[]; heute date := (now() at time zone 'Europe/Berlin')::date; mine int := null;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  select * into l from tw_rang_lauf where mid = coalesce(m, '') and name = n;
  if l.mid is null then return json_build_object('err', 'start'); end if;
  if l.started_at > now() - interval '45 seconds' then return json_build_object('err', 'kurz'); end if;
  if l.started_at < now() - interval '40 minutes' then return json_build_object('err', 'alt'); end if;
  if exists(select 1 from tw_rang_spiel where mid = m) then
    return json_build_object('ok', true, 'fertig', true, 'd', (select d from tw_rang_spiel where mid = m and name = n),
      'elo', (select elo from tw_rang where name = n)); end if;
  if r is null or jsonb_typeof(r) <> 'array' or jsonb_array_length(r) < 2 or jsonb_array_length(r) > 4 then
    return json_build_object('err', 'daten'); end if;
  -- Plätze in Konten übersetzen, nur Konten mit Startmarke für dieses Match
  for e in select * from jsonb_array_elements(r) loop
    if jsonb_typeof(e) <> 'array' or e->>0 !~ '^[A-Z2-9]{6}$' or e->>1 !~ '^[1-4]$' then return json_build_object('err', 'daten'); end if;
    select k2.name into nm from tw_konten k2 join tw_rang_lauf x on x.name = k2.name and x.mid = m where k2.fid = e->>0;
    if nm is not null and not (nm = any(names)) then names := names || nm; places := places || (e->>1)::int; end if;
  end loop;
  if not (n = any(names)) or array_length(names, 1) < 2 then return json_build_object('err', 'spieler'); end if;
  -- Ergebnis eindeutig als Text (sortiert nach Konto), damit gleiche Meldungen gleich aussehen
  select string_agg(a.nm || ':' || a.pl, ',' order by a.nm) into v_erg from unnest(names, places) as a(nm, pl);
  insert into tw_rang_meldung(mid, name, erg) values (m, n, v_erg) on conflict (mid, name) do update set erg = excluded.erg, at = now();
  k := array_length(names, 1);
  need := greatest(2, k / 2 + 1);
  select count(*) into agree from tw_rang_meldung where mid = m and tw_rang_meldung.erg = v_erg;
  if agree < need then return json_build_object('ok', true, 'warte', true); end if;
  -- Nur einmal werten (gleichzeitige Meldungen)
  perform pg_advisory_xact_lock(hashtext('tw_rang:' || m));
  if exists(select 1 from tw_rang_spiel where mid = m) then
    return json_build_object('ok', true, 'fertig', true, 'd', (select d from tw_rang_spiel where mid = m and name = n),
      'elo', (select elo from tw_rang where name = n)); end if;
  insert into tw_rang(name) select unnest(names) on conflict do nothing;
  elos := array(select (select elo from tw_rang where name = a) from unnest(names) a);
  games := array(select (select spiele from tw_rang where name = a) from unnest(names) a);
  ds := array_fill(0, array[k]);
  for i in 1..k loop
    kf := case when games[i] < 10 then 48 else 32 end; dd := 0; cnt := 0;
    for j in 1..k loop
      continue when i = j or places[i] = places[j];
      -- Punkte-Schieben: höchstens 6 gewertete Matches pro Tag gegen dasselbe Konto
      continue when (select count(*) from tw_rang_spiel a join tw_rang_spiel b on a.mid = b.mid
                     where a.name = names[i] and b.name = names[j] and (a.at at time zone 'Europe/Berlin')::date = heute) >= 6;
      s := case when places[i] < places[j] then 1 else 0 end;
      ex := 1 / (1 + power(10::numeric, (elos[j] - elos[i]) / 400.0));
      dd := dd + (s - ex); cnt := cnt + 1;
    end loop;
    if cnt > 0 then ds[i] := round(kf * dd / greatest(1, k - 1)); end if;
  end loop;
  for i in 1..k loop
    update tw_rang set elo = greatest(0, elo + ds[i]), spiele = spiele + 1,
      siege = siege + case when places[i] = (select min(p) from unnest(places) p) then 1 else 0 end,
      hoch = greatest(hoch, elo + ds[i]), updated_at = now()
    where name = names[i];
    insert into tw_rang_spiel(mid, name, platz, d) values (m, names[i], places[i], ds[i]);
    if names[i] = n then mine := ds[i]; end if;
  end loop;
  return json_build_object('ok', true, 'fertig', true, 'd', mine, 'elo', (select elo from tw_rang where name = n));
end $$;

-- Mein Rang (und optional die Änderung durch ein Match)
create or replace function public.tw_rang_ich(t text, m text default null) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t); r tw_rang;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  select * into r from tw_rang where name = n;
  return json_build_object('f', tw_fid_von(n), 'elo', coalesce(r.elo, 1000), 'spiele', coalesce(r.spiele, 0),
    'siege', coalesce(r.siege, 0), 'hoch', coalesce(r.hoch, 1000),
    'd', (select d from tw_rang_spiel where mid = m and name = n),
    'platz', case when r.spiele > 0 then (select count(*) + 1 from tw_rang x where x.spiele > 0 and x.elo > r.elo) end);
end $$;

-- Bestenliste nach Wertungspunkten (nur Spielername, nie der Benutzername)
create or replace function public.tw_rang_top(t text default null) returns json
language plpgsql stable security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); res json;
begin
  with s as (select r.name, r.elo, r.spiele, r.siege, r.updated_at, tw_nick(k.data) as nick,
               rank() over (order by r.elo desc) as pl
             from tw_rang r join tw_konten k on k.name = r.name where r.spiele > 0)
  select json_build_object(
    'top', coalesce((select json_agg(json_build_object('p', pl, 'n', nick, 'e', elo, 'g', spiele, 'w', siege, 'me', name = me) order by pl, updated_at)
                     from (select * from s order by pl, updated_at limit 50) x), '[]'::json),
    'me', (select json_build_object('p', pl, 'n', nick, 'e', elo, 'g', spiele, 'w', siege) from s where name = me))
  into res;
  return res;
end $$;

revoke all on function public.tw_rang_start(text, text), public.tw_rang_melden(text, text, jsonb),
  public.tw_rang_ich(text, text), public.tw_rang_top(text) from public;
grant execute on function public.tw_rang_start(text, text), public.tw_rang_melden(text, text, jsonb),
  public.tw_rang_ich(text, text), public.tw_rang_top(text) to anon, authenticated;

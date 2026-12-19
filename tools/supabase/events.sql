-- Tank War: anonyme Spielstatistik (einmal im Supabase SQL Editor ausführen)
-- Gezählt wird nur: welches Ereignis, ein kurzer Schlüssel (z. B. Menü-Seite oder Spielart) und eine Zahl (Sekunden).
-- Keine Namen, keine Konten, keine Geräte- oder Sitzungs-IDs, keine IP-Adressen in der Tabelle.
-- Ereignisse:
--   start    App geöffnet (k: neu = erster Start, alt = schon gespielt)
--   view     Menü-Seite zum ersten Mal in dieser Sitzung geöffnet (k: Seite)
--   match    Match zu Ende gespielt (k: Spielart-Modus[-ar], n: Dauer in s)
--   abbruch  Match verlassen, bevor es fertig war (k: Spielart-Modus[-ar], n: gespielte s)
--   ende     Seite geschlossen (k: wo zuletzt, Zusatz -neu bei neuen Spielern, n: Sitzungsdauer in s)
--   erst     Schritte neuer Spieler (k: start, match1, name, match2, match3)
--   leistung Bildrate lag 3 s unter 45 fps, Grafik wurde gedrosselt (k: Spielart-Modus[-ar], n: fps)
create table if not exists public.tw_events (
  id bigint generated always as identity primary key,
  t timestamptz not null default now(),
  e text not null check (e in ('start', 'view', 'match', 'abbruch', 'ende', 'erst', 'leistung')),
  k text not null default '' check (k ~ '^[a-z0-9-]{0,24}$'),
  n int not null default 0 check (n between 0 and 86400)
);
create index if not exists tw_events_t on public.tw_events(t);
-- Falls die Tabelle schon ohne 'leistung' angelegt wurde:
alter table public.tw_events drop constraint if exists tw_events_e_check;
alter table public.tw_events add constraint tw_events_e_check check (e in ('start', 'view', 'match', 'abbruch', 'ende', 'erst', 'leistung'));
alter table public.tw_events enable row level security;
revoke all on public.tw_events from anon, authenticated;

-- Höchstens 25 Ereignisse pro Aufruf, unbekannte Werte werden verworfen.
-- Missbrauchsschutz: ab 20 000 Ereignissen pro Stunde (alle zusammen) wird nichts mehr gespeichert.
-- Daten älter als 90 Tage werden nebenbei gelöscht.
create or replace function public.tw_ev(l jsonb) returns json
language plpgsql security definer set search_path = public as $$
begin
  if jsonb_typeof(l) is distinct from 'array' or jsonb_array_length(l) > 25 then
    return json_build_object('err', 'ungueltig');
  end if;
  if (select count(*) from tw_events where t > now() - interval '1 hour') >= 20000 then
    return json_build_object('ok', 0);
  end if;
  insert into tw_events(e, k, n)
  select x->>0, coalesce(x->>1, ''), coalesce((x->>2)::int, 0)
  from jsonb_array_elements(l) x
  where jsonb_typeof(x) = 'array'
    and x->>0 in ('start', 'view', 'match', 'abbruch', 'ende', 'erst', 'leistung')
    and coalesce(x->>1, '') ~ '^[a-z0-9-]{0,24}$'
    and (case when coalesce(x->>2, '0') ~ '^[0-9]{1,5}$' then coalesce((x->>2)::int, 0) else -1 end) between 0 and 86400;
  if random() < 0.01 then delete from tw_events where t < now() - interval '90 days'; end if;
  return json_build_object('ok', 1);
end $$;
revoke all on function public.tw_ev(jsonb) from public;
grant execute on function public.tw_ev(jsonb) to anon, authenticated;

-- Auswertung (im SQL Editor):
--   Wo hören Spieler auf?        select k, count(*) from tw_events where e = 'ende' group by k order by 2 desc;
--   Neue Spieler, Schritt für Schritt: select k, count(*) from tw_events where e = 'erst' group by k order by 2 desc;
--   Wie lange dauern Matches?    select k, count(*), percentile_cont(0.5) within group (order by n) as median_s
--                                from tw_events where e = 'match' group by k order by 2 desc;
--   Wie oft wird gedrosselt?     select k, count(*), percentile_cont(0.5) within group (order by n) as median_fps
--                                from tw_events where e = 'leistung' group by k order by 2 desc;
--   Wie oft wird abgebrochen?    select k, count(*) filter (where e = 'abbruch') as abbruch, count(*) filter (where e = 'match') as fertig
--                                from tw_events where e in ('match', 'abbruch') group by k order by 2 desc;

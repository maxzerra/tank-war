-- Tank War: Wochen-Challenge mit Zeitmessung am Server (nach woche.sql ausführen). Kann mehrfach ausgeführt werden.
-- Beim Start holt das Spiel eine Startmarke. Beim Senden zählt die Zeit, die am Server vergangen ist
-- (minus 5 Sekunden Spielraum), wenn sie größer ist als die gemeldete. Eine erfundene schnelle Zeit hilft so nicht.

create table if not exists public.tw_woche_lauf (
  id text primary key,
  name text not null references public.tw_konten(name) on delete cascade,
  woche text not null,
  started_at timestamptz not null default now()
);
create index if not exists tw_woche_lauf_name on public.tw_woche_lauf (name, started_at);
alter table public.tw_woche_lauf enable row level security;
revoke all on public.tw_woche_lauf from anon, authenticated;

create or replace function public.tw_woche_start(t text, w text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t); s text := encode(gen_random_bytes(12), 'hex');
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if w is null or (w <> tw_woche_jetzt() and w <> tw_woche_jetzt('3 hours')) then return json_build_object('err', 'woche'); end if;
  delete from tw_woche_lauf where name = n and (started_at < now() - interval '3 hours' or id not in
    (select id from tw_woche_lauf where name = n order by started_at desc limit 9));
  insert into tw_woche_lauf(id, name, woche) values (s, n, w);
  return json_build_object('s', s);
end $$;

drop function if exists public.tw_woche_senden(text, text, int, int);
create or replace function public.tw_woche_senden(t text, w text, z int, r int, s text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t); k tw_woche; l tw_woche_lauf; pl int; el int;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if w is null or (w <> tw_woche_jetzt() and w <> tw_woche_jetzt('3 hours')) then return json_build_object('err', 'woche'); end if;
  delete from tw_woche_lauf where id = coalesce(s, '') and name = n and woche = w returning * into l;
  if l.id is null then return json_build_object('err', 'start'); end if;
  el := floor(extract(epoch from now() - l.started_at) * 10)::int;
  z := greatest(coalesce(z, 0), el - 50);
  if r is null or r < 5 or r > 80 or z < r * 30 or z > 36000 then return json_build_object('err', 'zeit'); end if;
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
  return json_build_object('ok', true, 'z', z, 'best', (select zeit from tw_woche where name = n and woche = w), 'platz', pl);
end $$;

revoke all on function public.tw_woche_start(text, text), public.tw_woche_senden(text, text, int, int, text) from public;
grant execute on function public.tw_woche_start(text, text), public.tw_woche_senden(text, text, int, int, text) to anon, authenticated;

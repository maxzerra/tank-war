-- Tank War: Liga-Belohnung zum Saisonende. Nach rang.sql und saison.sql ausführen (braucht tw_rang und tw_saison()). Kann mehrfach ausgeführt werden.
-- Für jede Saison merkt sich der Server pro Konto die höchsten Wertungspunkte und die Zahl gewerteter Online-Matches.
-- Nach dem Saisonende holt das Spiel die Belohnung einmal ab (tw_liga_lohn): Rahmen in Ligafarbe + Kisten, ab 3 gewerteten Matches.
-- Tabelle nur über die Funktionen erreichbar (RLS an, keine Rechte).

create table if not exists public.tw_liga_saison (
  name text not null references public.tw_konten(name) on delete cascade,
  s_nr int not null,
  best int not null default 0,
  spiele int not null default 0,
  abgeholt boolean not null default false,
  primary key (name, s_nr)
);
alter table public.tw_liga_saison enable row level security;
revoke all on public.tw_liga_saison from anon, authenticated;

-- Nach jedem gewerteten Match (tw_rang_melden erhöht spiele): Saison-Bestwert merken
create or replace function public.tw_liga_merken() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  if new.spiele > old.spiele then
    insert into tw_liga_saison(name, s_nr, best, spiele) values (new.name, tw_saison(), new.elo, 1)
    on conflict (name, s_nr) do update set best = greatest(tw_liga_saison.best, excluded.best), spiele = tw_liga_saison.spiele + 1;
  end if;
  return new;
end $$;
revoke all on function public.tw_liga_merken() from public;
drop trigger if exists tw_liga_merken on public.tw_rang;
create trigger tw_liga_merken after update of spiele on public.tw_rang for each row execute function public.tw_liga_merken();

-- Belohnung abholen: die jüngste abgelaufene, noch nicht abgeholte Saison mit mindestens 3 Matches. Ältere werden mit erledigt.
create or replace function public.tw_liga_lohn(t text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t); r tw_liga_saison;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  select * into r from tw_liga_saison where name = n and s_nr < tw_saison() and not abgeholt and spiele >= 3
    order by s_nr desc limit 1 for update;
  update tw_liga_saison set abgeholt = true where name = n and s_nr < tw_saison() and not abgeholt;
  if r.name is null then return json_build_object('neu', false); end if;
  return json_build_object('neu', true, 's', r.s_nr, 'e', r.best, 'g', r.spiele);
end $$;
revoke all on function public.tw_liga_lohn(text) from public;
grant execute on function public.tw_liga_lohn(text) to anon, authenticated;

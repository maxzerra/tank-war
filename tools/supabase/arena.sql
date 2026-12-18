-- Tank War: geteilte Arenen aus dem Arena-Editor (einmal im Supabase SQL Editor ausführen)
-- Der Editor speichert eine Arena als Text "A1..." (Größe, Wände, Kisten, Fässer).
-- Teilen legt sie hier ab und gibt einen kurzen Code (6 Zeichen) zurück. Kein Konto nötig, keine Personendaten.
create table if not exists public.tw_arena (
  code text primary key check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  daten text not null unique check (daten ~ '^A1[0-9A-HJKMNP-TV-Z]{40,80}$'),
  titel text not null default '' check (length(titel) <= 16),
  created_at timestamptz not null default now(),
  geladen int not null default 0
);
create index if not exists tw_arena_zeit on public.tw_arena(created_at);
alter table public.tw_arena enable row level security;
revoke all on public.tw_arena from anon, authenticated;

-- Arena teilen: gleiche Arena = gleicher Code. Missbrauchsschutz: höchstens 300 neue Arenen pro Stunde insgesamt.
create or replace function public.tw_arena_teilen(a text, n text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare c text; z text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int;
begin
  a := upper(coalesce(a, ''));
  if a !~ '^A1[0-9A-HJKMNP-TV-Z]{40,80}$' then return json_build_object('err', 'ungueltig'); end if;
  n := left(trim(regexp_replace(coalesce(n, ''), '[[:cntrl:]<>&"''`\\]', '', 'g')), 16);
  select code into c from tw_arena where daten = a;
  if c is not null then return json_build_object('c', c); end if;
  if (select count(*) from tw_arena where created_at > now() - interval '1 hour') >= 300 then
    return json_build_object('err', 'voll');
  end if;
  loop
    c := '';
    for i in 1..6 loop c := c || substr(z, 1 + (get_byte(gen_random_bytes(1), 0) % 32), 1); end loop;
    begin
      insert into tw_arena(code, daten, titel) values (c, a, n);
      return json_build_object('c', c);
    exception when unique_violation then
      select code into c from tw_arena where daten = a;   -- gleichzeitig dieselbe Arena geteilt
      if c is not null then return json_build_object('c', c); end if;
    end;
  end loop;
end $$;

-- Arena per Code laden
create or replace function public.tw_arena_laden(c text) returns json
language plpgsql security definer set search_path = public as $$
declare r tw_arena;
begin
  c := upper(coalesce(c, ''));
  if c !~ '^[A-HJ-NP-Z2-9]{6}$' then return json_build_object('err', 'ungueltig'); end if;
  update tw_arena set geladen = least(geladen + 1, 1000000000) where code = c returning * into r;
  if r.code is null then return json_build_object('err', 'unbekannt'); end if;
  return json_build_object('a', r.daten, 'n', r.titel);
end $$;

revoke all on function public.tw_arena_teilen(text, text) from public;
revoke all on function public.tw_arena_laden(text) from public;
grant execute on function public.tw_arena_teilen(text, text) to anon, authenticated;
grant execute on function public.tw_arena_laden(text) to anon, authenticated;

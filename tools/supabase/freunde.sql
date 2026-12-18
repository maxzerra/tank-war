-- Tank War: Freunde (einmal im Supabase SQL Editor ausführen, nach setup.sql)
-- Jedes Konto bekommt einen öffentlichen Freundes-Code (fid, 6 Zeichen). Andere Spieler sehen nur
-- diesen Code und den Spielernamen, nie den Benutzernamen. Zugriff nur über die Funktionen unten.
alter table public.tw_konten add column if not exists fid text unique check (fid ~ '^[A-Z2-9]{6}$');

create table if not exists public.tw_freunde (
  von text not null references public.tw_konten(name) on delete cascade,
  zu text not null references public.tw_konten(name) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (von, zu),
  check (von <> zu)
);
create index if not exists tw_freunde_zu on public.tw_freunde(zu);
alter table public.tw_freunde enable row level security;
revoke all on public.tw_freunde from anon, authenticated;

-- Freundes-Code eines Kontos, beim ersten Mal erzeugt
create or replace function public.tw_fid_von(n text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare f text; a text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int;
begin
  select fid into f from tw_konten where name = n;
  if f is not null then return f; end if;
  loop
    f := '';
    for i in 1..6 loop f := f || substr(a, 1 + (get_byte(gen_random_bytes(1), 0) % 32), 1); end loop;
    begin
      update tw_konten set fid = f where name = n and fid is null;
      exit;
    exception when unique_violation then null;
    end;
  end loop;
  select fid into f from tw_konten where name = n;
  return f;
end $$;
revoke all on function public.tw_fid_von(text) from public, anon, authenticated;

-- Spielername für die Liste (wie in der Rangliste)
create or replace function public.tw_nick(d jsonb) returns text
language sql immutable set search_path = public as $$
  select left(trim(regexp_replace(coalesce(d->'names'->>0, ''), '[[:cntrl:]<>]', '', 'g')), 12)
$$;

-- Meine Freunde: f = mein Code, l = meine Freunde (m = beide befreundet), neu = wer mich hinzugefügt hat
create or replace function public.tw_freunde(t text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare me text := tw_wer(t);
begin
  if me is null then return json_build_object('err', 'abgemeldet'); end if;
  perform tw_fid_von(me);
  perform tw_fid_von(zu) from tw_freunde where von = me;
  perform tw_fid_von(von) from tw_freunde where zu = me;
  return json_build_object(
    'f', (select fid from tw_konten where name = me),
    'l', coalesce((select json_agg(json_build_object('f', k.fid, 'n', tw_nick(k.data),
            'x', case when k.data->>'xp' ~ '^[0-9]{1,9}$' then (k.data->>'xp')::int else 0 end,
            'm', exists(select 1 from tw_freunde b where b.von = f.zu and b.zu = me)) order by f.created_at)
          from tw_freunde f join tw_konten k on k.name = f.zu where f.von = me), '[]'::json),
    'neu', coalesce((select json_agg(json_build_object('f', k.fid, 'n', tw_nick(k.data)) order by f.created_at desc)
          from tw_freunde f join tw_konten k on k.name = f.von
          where f.zu = me and not exists(select 1 from tw_freunde b where b.von = me and b.zu = f.von)), '[]'::json));
end $$;

-- Freund hinzufügen (an = true) oder entfernen (an = false), per Freundes-Code
create or replace function public.tw_freund(t text, f text, an boolean default true) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare me text := tw_wer(t); z text;
begin
  if me is null then return json_build_object('err', 'abgemeldet'); end if;
  select name into z from tw_konten where fid = upper(trim(coalesce(f, '')));
  if z is null then return json_build_object('err', 'unbekannt'); end if;
  if z = me then return json_build_object('err', 'selbst'); end if;
  if not an then
    delete from tw_freunde where von = me and zu = z;
    return json_build_object('ok', true);
  end if;
  if (select count(*) from tw_freunde where von = me) >= 100 then return json_build_object('err', 'voll'); end if;
  insert into tw_freunde(von, zu) values (me, z) on conflict do nothing;
  return json_build_object('ok', true);
end $$;

revoke all on function public.tw_nick(jsonb), public.tw_freunde(text), public.tw_freund(text, text, boolean) from public;
grant execute on function public.tw_freunde(text), public.tw_freund(text, text, boolean) to anon, authenticated;

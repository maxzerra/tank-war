-- Tank War: Konten mit Benutzername + Passwort (einmal im Supabase SQL Editor ausführen)
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.tw_konten (
  name text primary key check (name ~ '^[a-z0-9_]{3,16}$'),
  pw text not null,
  data jsonb not null default '{}'::jsonb check (pg_column_size(data) < 20000),
  fails int not null default 0,
  locked_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.tw_sitzungen (
  token_hash text primary key,
  name text not null references public.tw_konten(name) on delete cascade,
  created_at timestamptz not null default now()
);
-- Kein direkter Zugriff von außen: nur über die Funktionen unten
alter table public.tw_konten enable row level security;
alter table public.tw_sitzungen enable row level security;
revoke all on public.tw_konten, public.tw_sitzungen from anon, authenticated;

create or replace function public.tw_sitzung(n text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare t text := encode(gen_random_bytes(32), 'hex');
begin
  insert into tw_sitzungen(token_hash, name) values (encode(digest(t, 'sha256'), 'hex'), n);
  delete from tw_sitzungen where name = n and token_hash not in
    (select token_hash from tw_sitzungen where name = n order by created_at desc limit 10);
  return t;
end $$;
revoke all on function public.tw_sitzung(text) from public, anon, authenticated;

create or replace function public.tw_neu(n text, p text) returns json
language plpgsql security definer set search_path = public, extensions as $$
begin
  n := lower(trim(n));
  if n !~ '^[a-z0-9_]{3,16}$' then return json_build_object('err', 'name'); end if;
  if length(p) < 6 or length(p) > 72 then return json_build_object('err', 'pw'); end if;
  insert into tw_konten(name, pw) values (n, crypt(p, gen_salt('bf', 8))) on conflict do nothing;
  if not found then return json_build_object('err', 'vergeben'); end if;
  return json_build_object('name', n, 'token', tw_sitzung(n));
end $$;

create or replace function public.tw_login(n text, p text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare k tw_konten;
begin
  n := lower(trim(n));
  select * into k from tw_konten where name = n for update;
  if not found then return json_build_object('err', 'falsch'); end if;
  if k.locked_until > now() then return json_build_object('err', 'gesperrt'); end if;
  if k.pw <> crypt(p, k.pw) then
    update tw_konten set fails = case when fails >= 4 then 0 else fails + 1 end,
      locked_until = case when fails >= 4 then now() + interval '5 minutes' else null end where name = n;
    return json_build_object('err', 'falsch');
  end if;
  update tw_konten set fails = 0, locked_until = null where name = n;
  return json_build_object('name', n, 'token', tw_sitzung(n));
end $$;

create or replace function public.tw_wer(t text) returns text
language sql security definer set search_path = public, extensions as $$
  select name from tw_sitzungen where token_hash = encode(digest(coalesce(t, ''), 'sha256'), 'hex')
$$;
revoke all on function public.tw_wer(text) from public, anon, authenticated;

create or replace function public.tw_laden(t text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t);
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  return (select json_build_object('name', name, 'data', data) from tw_konten where name = n);
end $$;

create or replace function public.tw_speichern(t text, d jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare n text := tw_wer(t);
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  update tw_konten set data = d, updated_at = now() where name = n;
  return json_build_object('ok', true);
end $$;

create or replace function public.tw_abmelden(t text) returns json
language sql security definer set search_path = public, extensions as $$
  delete from tw_sitzungen where token_hash = encode(digest(coalesce(t, ''), 'sha256'), 'hex');
  select json_build_object('ok', true);
$$;

revoke all on function public.tw_neu(text, text), public.tw_login(text, text), public.tw_laden(text),
  public.tw_speichern(text, jsonb), public.tw_abmelden(text) from public;
grant execute on function public.tw_neu(text, text), public.tw_login(text, text), public.tw_laden(text),
  public.tw_speichern(text, jsonb), public.tw_abmelden(text) to anon, authenticated;

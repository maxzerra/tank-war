-- Tank War: Web-Push für Einladungen (einmal ausführen, nach setup.sql und freunde.sql)
-- Speichert pro Gerät die Push-Adresse. Die Einladung selbst (Raum-Code, Passwort) geht NICHT über Push,
-- nur der Hinweis "X lädt dich ein". Beim Öffnen holt das Spiel die Einladung wie bisher über MQTT.
create table if not exists public.tw_push (
  ep text primary key check (ep ~ '^https://' and length(ep) < 1000),
  d text not null check (d ~ '^[a-z0-9]{10}$'),
  k text not null,
  f text,
  p256dh text not null check (length(p256dh) between 20 and 200),
  auth text not null check (length(auth) between 8 and 100),
  ts timestamptz not null default now()
);
create index if not exists tw_push_d on public.tw_push(d);
create index if not exists tw_push_f on public.tw_push(f);
alter table public.tw_push enable row level security;
revoke all on public.tw_push from anon, authenticated;

create table if not exists public.tw_push_log (
  von text not null,
  zu text not null,
  ip text not null default '',
  ts timestamptz not null default now()
);
create index if not exists tw_push_log_ts on public.tw_push_log(ts);
alter table public.tw_push_log enable row level security;
revoke all on public.tw_push_log from anon, authenticated;

-- Gerät anmelden. d = Geräte-ID, k = geheimer Geräte-Schlüssel (nur das Gerät kennt ihn),
-- t = Konto-Token (optional, dann kommen auch Einladungen an den Freundes-Code an).
create or replace function public.tw_push_an(d text, k text, ep text, p256dh text, auth text, t text default null) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare h text; me text; f text;
begin
  if d !~ '^[a-z0-9]{10}$' or coalesce(length(k), 0) not between 16 and 64 then return json_build_object('err', 'ungueltig'); end if;
  if ep !~ '^https://' or length(ep) >= 1000 or coalesce(length(p256dh), 0) not between 20 and 200 or coalesce(length(auth), 0) not between 8 and 100 then
    return json_build_object('err', 'ungueltig'); end if;
  h := encode(digest(k, 'sha256'), 'hex');
  -- Eine Geräte-ID gehört dem Gerät, das sie zuerst angemeldet hat
  if exists(select 1 from tw_push p where p.d = tw_push_an.d and p.k <> h) then return json_build_object('err', 'belegt'); end if;
  if t is not null then me := tw_wer(t); if me is not null then f := tw_fid_von(me); end if; end if;
  insert into tw_push(ep, d, k, f, p256dh, auth) values (ep, d, h, f, p256dh, auth)
    on conflict on constraint tw_push_pkey do update set d = excluded.d, k = excluded.k, f = excluded.f, p256dh = excluded.p256dh, auth = excluded.auth, ts = now()
    where tw_push.k = excluded.k;
  delete from tw_push p where p.d = tw_push_an.d and p.ep not in (select q.ep from tw_push q where q.d = tw_push_an.d order by q.ts desc limit 3);
  return json_build_object('ok', true, 'f', f);
end $$;

-- Gerät abmelden
create or replace function public.tw_push_ab(d text, k text, ep text) returns json
language plpgsql security definer set search_path = public, extensions as $$
begin
  delete from tw_push p where p.ep = tw_push_ab.ep and p.d = tw_push_ab.d and p.k = encode(digest(coalesce(tw_push_ab.k, ''), 'sha256'), 'hex');
  return json_build_object('ok', true);
end $$;

-- Nur für die Edge Function: Ziele holen, mit Bremse gegen Spam.
-- von = Geräte-ID des Einladenden, zu = [{d, f}, ...] (höchstens 8)
create or replace function public.tw_push_ziele(von text, ip text, zu jsonb) returns json
language plpgsql security definer set search_path = public as $$
declare z jsonb; zd text; zf text; res json; ks text[] := '{}';
begin
  if von !~ '^[a-z0-9]{10}$' or jsonb_typeof(zu) <> 'array' then return '[]'::json; end if;
  delete from tw_push_log where ts < now() - interval '1 day';
  if (select count(*) from tw_push_log l where l.von = tw_push_ziele.von and l.ts > now() - interval '1 hour') >= 30 then return '[]'::json; end if;
  if coalesce(ip, '') <> '' and (select count(*) from tw_push_log l where l.ip = tw_push_ziele.ip and l.ts > now() - interval '1 hour') >= 60 then return '[]'::json; end if;
  for z in select * from jsonb_array_elements(zu) limit 8 loop
    zd := coalesce(z->>'d', ''); zf := coalesce(z->>'f', '');
    if zd !~ '^[a-z0-9]{10}$' then zd := ''; end if;
    if zf !~ '^[A-Z2-9]{6}$' then zf := ''; end if;
    if zd = von then continue; end if;
    -- pro Empfänger höchstens alle 20 Sekunden eine Mitteilung
    if zd <> '' and not exists(select 1 from tw_push_log l where l.zu = 'd:' || zd and l.ts > now() - interval '20 seconds') then
      ks := ks || ('d:' || zd); insert into tw_push_log(von, zu, ip) values (von, 'd:' || zd, coalesce(ip, '')); end if;
    if zf <> '' and not exists(select 1 from tw_push_log l where l.zu = 'f:' || zf and l.ts > now() - interval '20 seconds') then
      ks := ks || ('f:' || zf); insert into tw_push_log(von, zu, ip) values (von, 'f:' || zf, coalesce(ip, '')); end if;
  end loop;
  select coalesce(json_agg(json_build_object('ep', p.ep, 'p256dh', p.p256dh, 'auth', p.auth)), '[]'::json) into res
    from tw_push p where p.d <> von and (('d:' || p.d) = any(ks) or (p.f is not null and ('f:' || p.f) = any(ks)));
  return res;
end $$;

-- Nur für die Edge Function: abgelaufene Push-Adresse löschen
create or replace function public.tw_push_weg(ep text) returns void
language sql security definer set search_path = public as $$ delete from tw_push p where p.ep = tw_push_weg.ep $$;

revoke all on function public.tw_push_an(text, text, text, text, text, text), public.tw_push_ab(text, text, text),
  public.tw_push_ziele(text, text, jsonb), public.tw_push_weg(text) from public, anon, authenticated;
grant execute on function public.tw_push_an(text, text, text, text, text, text), public.tw_push_ab(text, text, text) to anon, authenticated;
grant execute on function public.tw_push_ziele(text, text, jsonb), public.tw_push_weg(text) to service_role;

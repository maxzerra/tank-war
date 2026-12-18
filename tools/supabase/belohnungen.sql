-- Tank War: Ranglisten-Schutz an das Belohnungs-Update anpassen (nach schutz.sql ausführen, kann mehrfach laufen)
-- Neu im Spiel: erster Sieg am Tag gibt doppelte XP, 3 Wochenaufgaben je +200 XP.
-- Darum: höchstens 260 XP pro Match + 1000 (Aufgaben, Wochenaufgaben, Erfolge), pro Tag höchstens 6000 XP.
-- Münzen und Kisten zählen nicht für die Rangliste und werden hier nicht geprüft.

create or replace function public.tw_speichern(t text, d jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  n text := tw_wer(t); k tw_konten; heute date := (now() at time zone 'Europe/Berlin')::date;
  sek int; dm int; dw int; dx int;
begin
  if n is null then return json_build_object('err', 'abgemeldet'); end if;
  if d is null or jsonb_typeof(d) <> 'object' then return json_build_object('err', 'daten'); end if;
  select * into k from tw_konten where name = n for update;
  if k.r_at is null then
    dm := least(tw_zahl(d, 'm'), 60); dw := least(tw_zahl(d, 'w'), 30, dm); dx := least(tw_zahl(d, 'xp'), 3000);
    update tw_konten set data = d, updated_at = now(), rm = dm, rw = dw, rx = dx, r_at = now(),
      r_tag = heute, r_tm = 0, r_tw = 0, r_tx = 0 where name = n;
    return json_build_object('ok', true);
  end if;
  if k.r_tag is distinct from heute then k.r_tm := 0; k.r_tw := 0; k.r_tx := 0; end if;
  sek := greatest(0, extract(epoch from now() - k.r_at))::int;
  dm := greatest(0, tw_zahl(d, 'm') - tw_zahl(k.data, 'm'));
  dm := least(dm, sek / 40, greatest(0, 60 - k.r_tm));
  dw := greatest(0, tw_zahl(d, 'w') - tw_zahl(k.data, 'w'));
  dw := least(dw, dm, greatest(0, 60 - k.r_tw));
  dx := greatest(0, tw_zahl(d, 'xp') - tw_zahl(k.data, 'xp'));
  dx := least(dx, case when dm > 0 then dm * 260 + 1000 else 0 end, greatest(0, 6000 - k.r_tx));
  update tw_konten set data = d, updated_at = now(),
    rm = rm + dm, rw = rw + dw, rx = rx + dx,
    r_at = case when dm > 0 then now() else r_at end,
    r_tag = heute, r_tm = k.r_tm + dm, r_tw = k.r_tw + dw, r_tx = k.r_tx + dx
  where name = n;
  return json_build_object('ok', true);
end $$;
revoke all on function public.tw_speichern(text, jsonb) from public;
grant execute on function public.tw_speichern(text, jsonb) to anon, authenticated;

// Tank War: Einladung als Web-Push an Freunde und letzte Gegner.
// Deploy ohne JWT-Prüfung (das Spiel nutzt den Publishable Key):  verify_jwt = false
// Secrets: VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT (z. B. https://maxzerra.github.io/tank-war)
// SUPABASE_URL und SUPABASE_SERVICE_ROLE_KEY stellt Supabase selbst bereit.
import webpush from "npm:web-push@3.6.7";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "content-type, apikey, authorization, x-client-info",
};
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
webpush.setVapidDetails(Deno.env.get("VAPID_SUBJECT") || "https://maxzerra.github.io/tank-war", Deno.env.get("VAPID_PUBLIC_KEY")!, Deno.env.get("VAPID_PRIVATE_KEY")!);

async function rpc(fn: string, body: unknown) {
  const r = await fetch(URL_ + "/rest/v1/rpc/" + fn, {
    method: "POST",
    headers: { apikey: KEY, Authorization: "Bearer " + KEY, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  if (!r.ok) throw new Error(fn + " " + r.status);
  const t = await r.text();
  return t ? JSON.parse(t) : null;
}

const clean = (v: unknown, n: number) => String(v ?? "").replace(/[\u0000-\u001f<>]/g, "").trim().slice(0, n);
const MODES: Record<string, string> = { team: "2 gegen 2", hill: "Hügel", flag: "Flagge" };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  if (req.method !== "POST") return json({ err: "post" }, 405);
  let b: { d?: string; n?: string; md?: string; zu?: { d?: string; f?: string }[] };
  try { b = await req.json(); } catch { return json({ err: "json" }, 400); }
  const von = clean(b.d, 10);
  if (!/^[a-z0-9]{10}$/.test(von) || !Array.isArray(b.zu)) return json({ err: "ungueltig" }, 400);
  const zu = b.zu.slice(0, 8).map((z) => ({ d: clean(z?.d, 10), f: clean(z?.f, 6) }));
  const ip = (req.headers.get("x-forwarded-for") || "").split(",")[0].trim().slice(0, 60);
  let ziele: { ep: string; p256dh: string; auth: string }[] = [];
  try { ziele = (await rpc("tw_push_ziele", { von, ip, zu })) || []; } catch (e) { return json({ err: String(e) }, 500); }
  const name = clean(b.n, 12) || "Ein Freund", md = MODES[clean(b.md, 8)] || "";
  // Nur der Hinweis geht über Push – Raum-Code und Passwort holt das Spiel selbst
  const payload = JSON.stringify({ t: "inv", n: name, md, ts: Date.now() });
  let ok = 0;
  await Promise.all(ziele.map(async (z) => {
    try {
      await webpush.sendNotification({ endpoint: z.ep, keys: { p256dh: z.p256dh, auth: z.auth } }, payload, { TTL: 180, urgency: "high", topic: "tw-inv" });
      ok++;
    } catch (e) {
      const st = (e as { statusCode?: number }).statusCode;
      if (st === 404 || st === 410) await rpc("tw_push_weg", { ep: z.ep }).catch(() => {});
    }
  }));
  return json({ ok });
});

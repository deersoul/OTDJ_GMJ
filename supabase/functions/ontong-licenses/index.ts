import { feeds, run } from "./match.mjs";

// Only the private scheduled database job holds the signing key. Never use
// the app's publishable key to authorize downloads or accept a caller URL.
Deno.serve(async (req) => {
  const token = Deno.env.get("ONTONG_LICENSE_TOKEN");
  const stamp = req.headers.get("x-time") ?? "";
  const signature = req.headers.get("x-signature") ?? "";
  if (req.method !== "POST" || !token || !/^\d{10}$/.test(stamp) ||
      !/^[a-f0-9]{64}$/.test(signature) ||
      Math.abs(Date.now()/1000 - Number(stamp)) > 90) return new Response(null, {status:403});
  const text = await req.text();
  const encode = new TextEncoder();
  const key = await crypto.subtle.importKey("raw", encode.encode(token),
    {name:"HMAC", hash:"SHA-256"}, false, ["verify"]);
  const bytes = Uint8Array.from(signature.match(/../g)!, (v) => parseInt(v, 16));
  if (!await crypto.subtle.verify("HMAC", key, bytes, encode.encode(stamp + "." + text)))
    return new Response(null, {status:403});
  const {group, merchants} = JSON.parse(text);
  if (!Object.hasOwn(feeds, group) || !Array.isArray(merchants))
    return new Response(null, {status:400});

  const today = new Date(Date.now()+9*3600000).toISOString().slice(0,10);
  const site = "https://file.localdata.go.kr/file/";
  try {
    const data = await run(group, merchants, today, async (file: string) => {
      const path = file + "/info";
      return await fetch(site + "download/" + path + "?orgCode=6300000_ALL", {
        headers: {Referer: site + path},
        redirect: "error", signal: AbortSignal.timeout(28000),
      });
    });
    return Response.json(data);
  } catch (err) {
    console.error(group, err instanceof Error ? err.message : "source error");
    return Response.json({error:"source unavailable"}, {status:502});
  }
});

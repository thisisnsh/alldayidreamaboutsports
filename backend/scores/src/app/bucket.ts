import { createHash, createHmac } from "node:crypto";
import { mkdir, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";

export interface Bucket { endpoint: string; bucket: string; accessKeyId: string; secretAccessKey: string }
export interface Item { key: string; body: string | Uint8Array; type: "application/json" | "image/png"; cache: string }
export type Put = (item: Item) => Promise<void>;

const sha256 = (data: string | Uint8Array) => createHash("sha256").update(data).digest("hex");
const hmac = (key: string | Buffer, data: string) => createHmac("sha256", key).update(data).digest();

/** AWS Signature V4 for a single PUT, which is all an S3 SDK would be here for. */
export function signedPut(target: Bucket, item: Item, now = new Date()): { url: string; headers: Record<string, string> } {
  const url = new URL(`/${target.bucket}/${item.key}`, target.endpoint);
  const stamp = now.toISOString().replace(/[-:]|\.\d{3}/g, "");
  const scope = `${stamp.slice(0, 8)}/auto/s3/aws4_request`;
  const headers: Record<string, string> = {
    "cache-control": item.cache, "content-type": item.type, host: url.host, "x-amz-content-sha256": sha256(item.body), "x-amz-date": stamp,
  };
  const names = Object.keys(headers).sort();
  const signed = names.join(";");
  const request = ["PUT", url.pathname, "", ...names.map((n) => `${n}:${headers[n]}`), "", signed, headers["x-amz-content-sha256"]].join("\n");
  const signingKey = ["auto", "s3", "aws4_request"].reduce<Buffer>((k, part) => hmac(k, part), hmac(`AWS4${target.secretAccessKey}`, stamp.slice(0, 8)));
  const signature = hmac(signingKey, ["AWS4-HMAC-SHA256", stamp, scope, sha256(request)].join("\n")).toString("hex");
  const { host: _, ...sent } = headers;
  return { url: url.href, headers: { ...sent, authorization: `AWS4-HMAC-SHA256 Credential=${target.accessKeyId}/${scope}, SignedHeaders=${signed}, Signature=${signature}` } };
}

export function bucketPut(target: Bucket, fetchImpl: typeof fetch = fetch): Put {
  return async (item) => {
    const { url, headers } = signedPut(target, item);
    const response = await fetchImpl(url, { method: "PUT", headers, body: item.body as BodyInit, redirect: "error", signal: AbortSignal.timeout(15_000) });
    await response.body?.cancel();
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
  };
}

/** Same files on disk, to see what would be sent without sending it. */
export function folderPut(dir: string): Put {
  return async (item) => {
    const path = join(dir, item.key);
    await mkdir(dirname(path), { recursive: true });
    await writeFile(path, item.body);
  };
}

/** All four or none: a half-filled .env should fail at start, not quietly publish nothing. */
export function bucketFromEnv(env: NodeJS.ProcessEnv): Bucket | null {
  const names = ["SCORES_ENDPOINT", "SCORES_BUCKET", "SCORES_ACCESS_KEY_ID", "SCORES_SECRET_ACCESS_KEY"] as const;
  const missing = names.filter((n) => !env[n]);
  if (missing.length === names.length) return null;
  if (missing.length) throw new Error(`Missing ${missing.join(", ")}`);
  if (new URL(env.SCORES_ENDPOINT!).protocol !== "https:") throw new Error("SCORES_ENDPOINT must be https");
  return { endpoint: env.SCORES_ENDPOINT!, bucket: env.SCORES_BUCKET!, accessKeyId: env.SCORES_ACCESS_KEY_ID!, secretAccessKey: env.SCORES_SECRET_ACCESS_KEY! };
}

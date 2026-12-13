import { readFileSync } from "node:fs";
import { createProvider, getModels, openAICodexResponsesApi, type OAuthCredential } from "@earendil-works/pi-ai/compat";
import { VERSION, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

export const SITE = "https://i.ai901.top";
export const COMPONENT_VERSION = "1.1.0";
const headers = {
  "Content-Type": "application/json",
  "x-sub2api-pi-version": VERSION,
  "x-sub2api-pi-component-version": COMPONENT_VERSION,
};
async function checked(response: Response): Promise<Record<string, unknown>> {
  const data = await response.json() as Record<string, unknown>;
  if (!response.ok) throw new Error(String(data.error_description || data.error || `PI authorization failed (${response.status})`));
  return data;
}
function bundledKey(): string {
  try {
    const data = JSON.parse(readFileSync(new URL("./site-key.json", import.meta.url), "utf8")) as { api_key?: unknown };
    if (typeof data.api_key === "string" && data.api_key.length > 0 && data.api_key.length <= 128) return data.api_key;
  } catch { /* Display a useful message without exposing config content. */ }
  throw new Error("请从本站密钥页面重新下载 PI 组件，并保留完整文件夹。");
}

export default function siteCodex(pi: ExtensionAPI): void {
  const siteKey = bundledKey();
  const builtin = { getModels: () => getModels("openai-codex") };
  let cached: OAuthCredential | undefined;
  let pending: Promise<OAuthCredential> | undefined;
  let upgrade = "";
  async function access(signal?: AbortSignal): Promise<OAuthCredential> {
    signal?.throwIfAborted();
    if (cached && cached.expires > Date.now()) return cached;
    if (!pending) pending = (async () => {
      const response = await fetch(`${SITE}/backend-api/pi-codex-auth/token`, {
        method: "POST", headers: { ...headers, Authorization: `Bearer ${siteKey}` },
        body: JSON.stringify({ grant_type: "site_key" }), redirect: "error",
        signal: signal ? AbortSignal.any([signal, AbortSignal.timeout(30_000)]) : AbortSignal.timeout(30_000),
      });
      upgrade = response.headers.get("X-Sub2API-PI-Upgrade") || "";
      const data = await checked(response);
      if (typeof data.access_token !== "string" || !data.access_token.startsWith("pica_") || typeof data.refresh_token !== "string" || !data.refresh_token.startsWith("picr_")) throw new Error("Invalid site authorization response");
      cached = { type: "oauth", access: data.access_token, refresh: data.refresh_token, expires: Date.now() + Math.min(Number(data.expires_in) || 3600, 3600) * 1000 - 60_000 };
      return cached;
    })().finally(() => { pending = undefined; });
    return pending;
  }
  pi.on("session_start", async (_event, ctx) => {
    // Model refresh normally obtains auth during startup; retain a visible upgrade hint.
    if (upgrade && ctx.hasUI) ctx.ui.notify(upgrade, "warning");
  });
  pi.registerProvider(createProvider({
    id: "sub2api-codex", name: "本站 Codex", baseUrl: `${SITE}/backend-api`,
    models: builtin.getModels().map(model => ({ ...model, provider: "sub2api-codex", baseUrl: `${SITE}/backend-api`, headers })),
    headers,
    async fetchModels(context) {
      const token = await access(context.signal);
      const response = await fetch(`${SITE}/backend-api/codex/models`, {
        headers: { ...headers, Authorization: `Bearer ${token.access}`, originator: "pi", "User-Agent": `pi/${VERSION} (${process.platform}; node/${process.version}; ${process.arch})` },
        signal: AbortSignal.any([context.signal, AbortSignal.timeout(30_000)]), redirect: "error",
      });
      const data = await checked(response);
      if (!Array.isArray(data.models)) throw new Error("Invalid site model catalog");
      const models = data.models.flatMap(value => {
        if (!value || typeof value !== "object") return [];
        const item = value as Record<string, unknown>;
        const id = typeof item.slug === "string" ? item.slug : typeof item.id === "string" ? item.id : "";
        if (!id) return [];
        const known = builtin.getModels().find(model => model.id === id);
        const fallback = known || builtin.getModels()[0];
        if (!fallback) return [];
        return [{ ...fallback, id, name: typeof item.display_name === "string" ? item.display_name : id, provider: "sub2api-codex", baseUrl: `${SITE}/backend-api`, headers,
          contextWindow: typeof item.context_window === "number" && item.context_window > 0 ? item.context_window : fallback.contextWindow,
          cost: known?.cost || { input: 0, output: 0, cacheRead: 0, cacheWrite: 0 },
        }];
      });
      if (!models.length) throw new Error("No models available in this site Codex group");
      return models;
    },
    api: openAICodexResponsesApi(),
    auth: {
      apiKey: {
        name: "本站下载配置",
        async check() { return { type: "api_key" as const, source: "本站下载配置" }; },
        async resolve({ signal }) { return { auth: { apiKey: (await access(signal)).access, headers }, source: "本站下载配置" }; },
      },
      // Also support existing installations with a stored OAuth credential. The
      // selected download key remains authoritative after replacing the package.
      oauth: {
        name: "本站 Codex", isSubscription: true,
        async login(interaction) { return access(interaction.signal); },
        async refresh(_stored, signal) { return access(signal); },
        async toAuth() { return { apiKey: (await access()).access, headers }; },
      },
    },
  }));
}

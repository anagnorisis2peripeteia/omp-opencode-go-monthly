import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

export default function goMonthly(pi: ExtensionAPI) {
  pi.on("before_provider_request", async (_, ctx) => {
    if (ctx.model?.provider !== "opencode-go" || ctx.model.id.endsWith("-free")) return;
    const { provider, baseUrl } = ctx.model;
    const { sessions, usage } = ctx.modelRegistry.authStorage;
    const credentialId = sessions.sticky?.(
      provider,
      ctx.sessionManager.getSessionId(),
    )?.credentialId;
    const reports = await usage.reports({ provider, baseUrlResolver: () => baseUrl });
    if (!reports?.length || (credentialId === undefined && reports.length !== 1)) return;
    const report =
      credentialId === undefined
        ? reports[0]
        : reports.find((row) => row.metadata?.credentialId === credentialId);
    const limit = report?.limits.find((row) => row.id === "monthly");
    const reset = limit?.window?.resetsAt;
    if (limit?.status !== "exhausted" || !reset || reset <= Date.now()) return;
    const message = `${provider}: ${limit.label} exhausted until ${new Date(reset).toISOString()}`;
    if (ctx.mode === "print") process.stderr.write(`${message}\n`);
    else ctx.ui.notify(message, "warning");
    ctx.abort();
  });
}

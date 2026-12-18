import { expect, test } from "bun:test";
import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";
import goMonthly from "../index";

const future = Date.now() + 60_000;
function exhausted(credentialId: number, id = "monthly", resetsAt: number | null = future) {
  return {
    metadata: { credentialId },
    limits: [{ id, label: id, status: "exhausted", window: { resetsAt } }],
  };
}

async function blocked(
  reports = [exhausted(1)],
  credentialId?: number,
  id = "model",
  provider = "opencode-go",
) {
  let stopped = false;
  let request!: (event: unknown, ctx: ExtensionContext) => Promise<void>;
  goMonthly({
    on(_event: string, callback: typeof request) {
      request = callback;
    },
  } as unknown as ExtensionAPI);
  const authStorage = {
    sessions: { sticky: () => (credentialId === undefined ? undefined : { credentialId }) },
    usage: { reports: async () => reports },
  };
  await request({}, {
    model: { provider, id },
    modelRegistry: { authStorage },
    sessionManager: { getSessionId: () => "session" },
    ui: { notify: () => {} },
    abort: () => {
      stopped = true;
    },
  } as unknown as ExtensionContext);
  return stopped;
}

test("only paid Go requests stop at a known monthly cap", async () => {
  const reports = [exhausted(1)];
  expect(await blocked()).toBe(true);
  expect(await blocked(reports, 1, "model-free")).toBe(false);
  expect(await blocked(reports, 1, "model:free", "openrouter")).toBe(false);
  expect(await blocked([exhausted(1, "weekly")])).toBe(false);
  expect(await blocked([exhausted(1, "monthly", Date.now() - 1)])).toBe(false);
  expect(await blocked([exhausted(1, "monthly", null)])).toBe(false);
  expect(await blocked([])).toBe(false);
});

test("one exhausted account does not stop an unrelated or unidentified account", async () => {
  const reports = [exhausted(1), exhausted(2, "weekly")];
  expect(await blocked(reports, 1)).toBe(true);
  expect(await blocked(reports, 2)).toBe(false);
  expect(await blocked(reports, 3)).toBe(false);
  expect(await blocked(reports)).toBe(false);
  expect(await blocked([exhausted(1)], 2)).toBe(false);
});

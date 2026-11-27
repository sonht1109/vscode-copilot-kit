import type { Plugin } from "@opencode-ai/plugin";
import { realpathSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// Service folders link .opencode/plugins to the kit. Use the real path to find the kit root.
const KIT_ROOT = join(
  dirname(realpathSync(fileURLToPath(import.meta.url))),
  "..",
  "..",
);

export const KitUpdate: Plugin = async ({ $, client }) => {
  let message = "";
  let done = false;
  let shown = false;

  // Do not wait for the check here. The plugin start must stay fast.
  $`bash ${join(KIT_ROOT, "auto-update.sh")}`
    .quiet()
    .nothrow()
    .text()
    .then((out) => {
      message = out.trim();
    })
    .catch(() => {})
    .finally(() => {
      done = true;
    });

  return {
    // The TUI is not ready at plugin start. Show the toast at the first event after the check.
    event: async () => {
      if (!done || shown) return;
      shown = true;
      if (!message) return;
      try {
        await client.tui.showToast({
          body: {
            title: "Agent kit",
            message,
            variant: message.includes("failed") ? "warning" : "info",
            duration: 10000,
          },
        });
      } catch {
        // A lost toast must not break the session.
      }
    },
  };
};

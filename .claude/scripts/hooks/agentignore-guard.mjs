#!/usr/bin/env node
// Claude Code PreToolUse adapter for the agentignore-guard engine.
// If the guard fails, the tool call continues. The guard must not stop all work.
import { fileURLToPath } from "node:url";

const SELF = fileURLToPath(import.meta.url);

try {
  const { evaluate, parseHookInput, readStdin } =
    await import("../shared/agentignore-guard/engine.mjs");
  const call = parseHookInput(await readStdin());
  const decision = evaluate(call, { selfFiles: [SELF] });
  if (decision?.block) {
    process.stdout.write(
      JSON.stringify({
        hookSpecificOutput: {
          hookEventName: "PreToolUse",
          permissionDecision: "deny",
          permissionDecisionReason: decision.reason,
        },
      }),
    );
  }
} catch (err) {
  process.stderr.write(`agentignore-guard error: ${err?.message ?? err}\n`);
}
process.exit(0);

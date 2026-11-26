#!/usr/bin/env node
// GitHub Copilot preToolUse adapter for the agentignore-guard engine.
// The output has the Copilot CLI fields at the top level and the VS Code fields in
// hookSpecificOutput, so one script works for both.
// Copilot CLI denies the tool call when a preToolUse hook crashes. Thus all errors
// are caught here and the call continues.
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
        permissionDecision: "deny",
        permissionDecisionReason: decision.reason,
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

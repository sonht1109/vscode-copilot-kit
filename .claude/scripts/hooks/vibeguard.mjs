#!/usr/bin/env node
// Claude Code adapter for vibeguard. Usage: vibeguard.mjs pre|post
//   pre  (PreToolUse):  puts real values back into the tool input (updatedInput).
//   post (PostToolUse): replaces secrets in the tool output (updatedToolOutput).
// If pre cannot run, it denies a call that has a placeholder. Other errors let the
// call continue.
const mode = process.argv[2];
const warn = (msg) => process.stderr.write(`vibeguard: ${msg}\n`);
const out = (hookSpecificOutput) =>
  process.stdout.write(JSON.stringify({ hookSpecificOutput }));
const deny = (reason) =>
  out({
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: reason,
  });

let raw = null;
try {
  const hook = await import("../shared/vibeguard/hook.mjs");
  raw = JSON.parse(await hook.readStdin());
  if (mode === "pre") {
    const result = hook.handlePreToolUse(raw, raw.tool_input);
    if (result?.deny) deny(result.deny);
    else if (result)
      out({ hookEventName: "PreToolUse", updatedInput: result.input });
  } else if (mode === "post") {
    const result = hook.handlePostToolUse(raw, raw.tool_response, warn);
    if (result)
      out({ hookEventName: "PostToolUse", updatedToolOutput: result.output });
  }
} catch (err) {
  warn(`error: ${err?.message ?? err}`);
  if (mode === "pre" && JSON.stringify(raw?.tool_input ?? "").includes("__VG_"))
    deny(
      `vibeguard error: cannot restore placeholders (${err?.message ?? err})`,
    );
}
process.exit(0);

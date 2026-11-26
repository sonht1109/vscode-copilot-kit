#!/usr/bin/env node
// GitHub Copilot adapter for vibeguard. Usage: vibeguard.mjs pre|post
//   pre  (preToolUse):  puts real values back into the tool input.
//        Copilot CLI reads modifiedArgs. VS Code reads hookSpecificOutput.updatedInput.
//   post (postToolUse): replaces secrets in the tool result (Copilot CLI modifiedResult).
//        VS Code cannot replace a tool result. Thus in VS Code the model sees the output.
// Copilot CLI denies the call when a preToolUse hook crashes. Thus all errors are caught.
// If pre cannot run, it denies a call that has a placeholder.
const mode = process.argv[2];
const warn = (msg) => process.stderr.write(`vibeguard: ${msg}\n`);
const write = (obj) => process.stdout.write(JSON.stringify(obj));
const deny = (reason) =>
  write({
    permissionDecision: "deny",
    permissionDecisionReason: reason,
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: reason,
    },
  });

let input;
try {
  const hook = await import("../shared/vibeguard/hook.mjs");
  const raw = JSON.parse(await hook.readStdin());
  input = hook.toolInputOf(raw);
  if (mode === "pre") {
    const result = hook.handlePreToolUse(raw, input);
    if (result?.deny) deny(result.deny);
    else if (result)
      write({
        modifiedArgs: result.input,
        hookSpecificOutput: {
          hookEventName: "PreToolUse",
          updatedInput: result.input,
        },
      });
  } else if (mode === "post") {
    const text =
      raw.toolResult?.textResultForLlm ?? raw.tool_result?.text_result_for_llm;
    if (typeof text === "string") {
      const result = hook.handlePostToolUse(raw, text, warn);
      if (result)
        write({
          modifiedResult: {
            resultType: "success",
            textResultForLlm: result.output,
          },
        });
    }
  }
} catch (err) {
  warn(`error: ${err?.message ?? err}`);
  if (mode === "pre" && JSON.stringify(input ?? "").includes("__VG_"))
    deny(
      `vibeguard error: cannot restore placeholders (${err?.message ?? err})`,
    );
}
process.exit(0);

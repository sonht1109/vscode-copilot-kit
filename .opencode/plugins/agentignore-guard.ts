import type { Plugin } from "@opencode-ai/plugin";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { evaluate } from "./agentignore-shared/engine.mjs";

const selfFile = (() => {
  const file = fileURLToPath(import.meta.url);
  try {
    return fs.realpathSync(file);
  } catch {
    return file;
  }
})();

// Map OpenCode tool names and args to the names that the engine knows.
const toEngineCall = (tool: string, args: any, directory: string) => {
  const input = args && typeof args === "object" ? { ...args } : {};
  let name = tool;
  if (tool === "list") name = "ls";
  if (tool === "apply_patch" && typeof input.patchText === "string") {
    input.input = input.patchText;
  }
  const workdir =
    typeof input.workdir === "string" && input.workdir.trim()
      ? path.resolve(directory, input.workdir)
      : directory;
  return { tool: name, input, cwd: workdir };
};

export const AgentignoreGuard: Plugin = async ({ directory }) => {
  const root = directory || process.cwd();
  return {
    "tool.execute.before": async (input, output) => {
      let decision;
      try {
        decision = evaluate(toEngineCall(input.tool, output?.args, root), {
          selfFiles: [selfFile],
        });
      } catch (err) {
        // A guard error must not stop all tools. Log it and allow the call.
        console.warn(`[agentignore-guard] check failed: ${String(err)}`);
        return;
      }
      if (decision?.block) throw new Error(decision.reason);
    },
  };
};

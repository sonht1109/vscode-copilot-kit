// Run: node --test shared/vibeguard/test/hook.test.mjs
// Tests the hook runtime and both hook adapters end to end through stdin and stdout.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import * as fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { after, before, describe, test } from "node:test";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "../../..",
);
const CLAUDE = path.join(ROOT, ".claude/scripts/hooks/vibeguard.mjs");
const COPILOT = path.join(ROOT, ".github/scripts/hooks/vibeguard.mjs");
const SECRET = "S3cr3tP4ssw0rd123";
const PLACEHOLDER = /__VG_[A-Z0-9_]+?_[0-9a-f]{12}__/;

let tmp;
let env;
before(() => {
  tmp = fs.mkdtempSync(path.join(os.tmpdir(), "vibeguard-"));
  fs.writeFileSync(path.join(tmp, "config.json"), "{}");
  env = {
    ...process.env,
    VIBEGUARD_STATE_DIR: path.join(tmp, "state"),
    VIBEGUARD_CONFIG: path.join(tmp, "config.json"),
  };
  process.env.VIBEGUARD_STATE_DIR = env.VIBEGUARD_STATE_DIR;
  process.env.VIBEGUARD_CONFIG = env.VIBEGUARD_CONFIG;
});
after(() => fs.rmSync(tmp, { recursive: true, force: true }));

function run(script, mode, input) {
  const r = spawnSync("node", [script, mode], {
    input: typeof input === "string" ? input : JSON.stringify(input),
    env,
    encoding: "utf8",
  });
  assert.equal(r.status, 0, r.stderr);
  return r.stdout ? JSON.parse(r.stdout) : null;
}

describe("hook runtime", () => {
  test("post saves a private session file; pre restores from it", async () => {
    const { handlePostToolUse, handlePreToolUse } = await import("../hook.mjs");
    const raw = { session_id: "rt-1", cwd: tmp };
    const post = handlePostToolUse(raw, {
      stdout: `DB_PASSWORD=${SECRET}`,
      n: 1,
    });
    assert.doesNotMatch(JSON.stringify(post.output), new RegExp(SECRET));
    assert.equal(post.output.n, 1);

    const files = fs.readdirSync(env.VIBEGUARD_STATE_DIR);
    assert.equal(files.length, 1);
    const mode = fs.statSync(path.join(env.VIBEGUARD_STATE_DIR, files[0])).mode;
    assert.equal(mode & 0o077, 0);

    const ph = post.output.stdout.split("=")[1];
    const pre = handlePreToolUse(raw, { command: `psql -p '${ph}'` });
    assert.equal(pre.input.command, `psql -p '${SECRET}'`);
    assert.equal(handlePreToolUse(raw, { command: "ls" }), null);
    assert.equal(handlePostToolUse(raw, { stdout: "nothing here" }), null);
  });

  test("a placeholder from another session is denied", async () => {
    const { handlePostToolUse, handlePreToolUse } = await import("../hook.mjs");
    const post = handlePostToolUse(
      { session_id: "a", cwd: tmp },
      `DB_PASSWORD=${SECRET}`,
    );
    const ph = post.output.split("=")[1];
    const pre = handlePreToolUse(
      { session_id: "b", cwd: tmp },
      { command: ph },
    );
    assert.match(pre.deny, /unknown placeholder/);
  });

  test("parallel post hooks keep all mappings", async () => {
    const raw = { session_id: "par", cwd: tmp, tool_name: "Bash" };
    const values = Array.from(
      { length: 6 },
      (_, i) => `DB_PASSWORD=parallel-secret-${i}`,
    );
    const { spawn } = await import("node:child_process");
    const outs = await Promise.all(
      values.map(
        (v) =>
          new Promise((resolve) => {
            const p = spawn("node", [CLAUDE, "post"], { env });
            let out = "";
            p.stdout.on("data", (d) => (out += d));
            p.on("close", () => resolve(JSON.parse(out)));
            p.stdin.end(
              JSON.stringify({ ...raw, tool_response: { stdout: v } }),
            );
          }),
      ),
    );
    const { handlePreToolUse } = await import("../hook.mjs");
    const all = outs
      .map((o) => o.hookSpecificOutput.updatedToolOutput.stdout)
      .join("\n");
    const pre = handlePreToolUse(raw, { command: all });
    assert.equal(pre.input.command, values.join("\n"));
  });
});

describe("Claude Code adapter", () => {
  const base = { session_id: "claude-1", cwd: "" };

  test("post returns updatedToolOutput with the same shape", () => {
    const response = {
      stdout: `API_KEY=abcdefghij0123456789xyz`,
      stderr: "",
      interrupted: false,
      isImage: false,
    };
    const out = run(CLAUDE, "post", {
      ...base,
      cwd: tmp,
      tool_name: "Bash",
      tool_response: response,
    });
    const updated = out.hookSpecificOutput.updatedToolOutput;
    assert.equal(out.hookSpecificOutput.hookEventName, "PostToolUse");
    assert.deepEqual(Object.keys(updated), Object.keys(response));
    assert.match(updated.stdout, PLACEHOLDER);
  });

  test("pre returns updatedInput, a deny, or nothing", () => {
    const post = run(CLAUDE, "post", {
      ...base,
      cwd: tmp,
      tool_response: `DB_PASSWORD=${SECRET}`,
    });
    const ph = post.hookSpecificOutput.updatedToolOutput.split("=")[1];

    const pre = run(CLAUDE, "pre", {
      ...base,
      cwd: tmp,
      tool_name: "Bash",
      tool_input: { command: `echo ${ph}` },
    });
    assert.deepEqual(pre.hookSpecificOutput, {
      hookEventName: "PreToolUse",
      updatedInput: { command: `echo ${SECRET}` },
    });

    const unknown = ph.replace(/[0-9a-f]{12}__$/, "000000000000__");
    const denied = run(CLAUDE, "pre", {
      ...base,
      cwd: tmp,
      tool_input: { command: unknown },
    });
    assert.equal(denied.hookSpecificOutput.permissionDecision, "deny");

    assert.equal(
      run(CLAUDE, "pre", { ...base, cwd: tmp, tool_input: { command: "ls" } }),
      null,
    );
    assert.equal(run(CLAUDE, "pre", "not json"), null);
  });
});

describe("Copilot adapter", () => {
  test("CLI: post returns modifiedResult; pre returns modifiedArgs and updatedInput", () => {
    const raw = { sessionId: "cop-1", cwd: tmp, toolName: "bash" };
    const post = run(COPILOT, "post", {
      ...raw,
      toolArgs: { command: "cat .env" },
      toolResult: {
        resultType: "success",
        textResultForLlm: `DB_PASSWORD=${SECRET}`,
      },
    });
    assert.equal(post.modifiedResult.resultType, "success");
    const ph = post.modifiedResult.textResultForLlm.split("=")[1];
    assert.match(ph, PLACEHOLDER);

    const pre = run(COPILOT, "pre", {
      ...raw,
      toolArgs: JSON.stringify({ command: `echo ${ph}` }),
    });
    assert.deepEqual(pre.modifiedArgs, { command: `echo ${SECRET}` });
    assert.deepEqual(pre.hookSpecificOutput.updatedInput, {
      command: `echo ${SECRET}`,
    });
  });

  test("VS Code input: pre restores tool_input; unknown placeholder is denied", () => {
    const raw = { session_id: "vsc-1", cwd: tmp, tool_name: "run_in_terminal" };
    const post = run(COPILOT, "post", {
      ...raw,
      tool_result: {
        result_type: "success",
        text_result_for_llm: `DB_PASSWORD=${SECRET}`,
      },
    });
    const ph = post.modifiedResult.textResultForLlm.split("=")[1];
    const pre = run(COPILOT, "pre", { ...raw, tool_input: { command: ph } });
    assert.equal(pre.hookSpecificOutput.updatedInput.command, SECRET);

    const denied = run(COPILOT, "pre", {
      ...raw,
      session_id: "other",
      tool_input: { command: ph },
    });
    assert.equal(denied.permissionDecision, "deny");
    assert.equal(denied.hookSpecificOutput.permissionDecision, "deny");
  });
});

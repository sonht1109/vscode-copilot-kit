import type { Plugin } from "@opencode-ai/plugin";
import {
  buildPatternSet,
  findUnknownPlaceholders,
  loadConfig,
  PlaceholderSession,
  redactDeep,
  redactText,
  restoreDeep,
  restoreText,
} from "./vibeguard-shared/engine.mjs";

// OpenCode runs plugins in one process, so the sessions stay in memory.
// The built-in secret rules are always on. "enabled" in the config turns on only the
// rules from the config.
export const VibeGuardPrivacy: Plugin = async ({ directory }) => {
  const config = loadConfig(directory);
  const patterns = buildPatternSet(config.patterns, config.enabled);
  const log = (msg: string) => {
    if (config.debug) console.log(`[vibeguard] ${msg}`);
  };
  for (const e of patterns.errors)
    console.warn(`[vibeguard] bad regex ignored: ${e}`);
  log(`config=${config.loadedFrom || "none"} rules=${patterns.regex.length}`);

  const sessions = new Map<string, PlaceholderSession>();
  const getSession = (sessionID: unknown) => {
    const key = String(sessionID ?? "");
    if (!key) return null;
    let session = sessions.get(key);
    if (!session) {
      session = new PlaceholderSession({
        prefix: config.prefix,
        ttlMs: config.ttlMs,
        maxMappings: config.maxMappings,
      });
      sessions.set(key, session);
    }
    session.cleanup();
    return session;
  };

  const redact = (session: PlaceholderSession, text: string) =>
    redactText(text, patterns, session).text;

  return {
    "experimental.chat.messages.transform": async (_input, output) => {
      const msgs = output?.messages;
      if (!Array.isArray(msgs) || msgs.length === 0) return;
      const first: any = msgs[0];
      const session = getSession(
        first?.info?.sessionID ?? first?.parts?.[0]?.sessionID,
      );
      if (!session) return;

      for (const msg of msgs as any[]) {
        for (const part of Array.isArray(msg?.parts) ? msg.parts : []) {
          if (!part) continue;
          if (
            (part.type === "text" || part.type === "reasoning") &&
            typeof part.text === "string"
          ) {
            part.text = redact(session, part.text);
            continue;
          }
          if (
            part.type !== "tool" ||
            !part.state ||
            typeof part.state !== "object"
          )
            continue;
          const state = part.state;
          if (state.input && typeof state.input === "object") {
            state.input = redactDeep(state.input, patterns, session);
          }
          for (const key of ["output", "error", "raw"]) {
            if (typeof state[key] === "string")
              state[key] = redact(session, state[key]);
          }
        }
      }
    },

    "experimental.text.complete": async (input, output) => {
      if (typeof output?.text !== "string" || !output.text) return;
      const session = getSession(input?.sessionID);
      if (session) output.text = restoreText(output.text, session);
    },

    // Throwing here stops the tool. A tool must not run with a placeholder in place of
    // a real value.
    "tool.execute.before": async (input, output) => {
      const session = getSession(input?.sessionID);
      if (!session || !output?.args) return;
      const restored = restoreDeep(output.args, session);
      const unknown = findUnknownPlaceholders(
        JSON.stringify(restored),
        session,
      );
      if (unknown.length && config.blockUnknownPlaceholders) {
        throw new Error(
          `vibeguard: unknown placeholder ${unknown.slice(0, 3).join(", ")}. ` +
            "The mapping expired or comes from another session. " +
            "Read the source again to get a new placeholder.",
        );
      }
      output.args = restored;
    },
  };
};

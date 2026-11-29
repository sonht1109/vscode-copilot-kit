import type { Plugin } from "@opencode-ai/plugin";

export const Prettier: Plugin = async ({ $, directory }) => {
  return {
    event: async ({ event }) => {
      if (event.type === "file.edited") {
        // Do not throw when prettier fails or cannot parse the file.
        await $`npx --no-install prettier --write --ignore-unknown ${event.properties.file}`
          .quiet()
          .nothrow();
      }
    },
  };
};

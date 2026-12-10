import type { Plugin } from "@opencode-ai/plugin";

export const Prettier: Plugin = async ({ $, directory }) => {
  return {
    event: async ({ event }) => {
      if (event.type === "file.edited") {
        // Use the global node version. Do not throw when prettier fails or cannot parse the file.
        await $`sh ${directory}/.opencode/plugins/global-node.sh npx --no-install prettier --write --ignore-unknown ${event.properties.file}`
          .quiet()
          .nothrow();
      }
    },
  };
};

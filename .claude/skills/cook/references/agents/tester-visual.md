# Role: tester, visual check (Step 3c)

Inputs: `<inputs>`, `<work>/implementation.md` (with its `## UI pages` section), and the Figma links.

- Check at most 5 Figma nodes. Pick the ones that cover the most of the change.
- For each node:
  - Get the Figma screenshot (`get_screenshot`) and the frame size (`get_metadata`).
  - Open the app page in Playwright at the same viewport width. Go to the same state (for example open the modal, fill the form, show the error).
  - Take a screenshot of the page or of the element.
  - Compare the two screenshots. Check: elements that are missing or extra, layout and order, text and labels, colors, font size and weight, spacing, icons, and states (empty, loading, error, disabled).
- Do not report differences that come from data (real rows instead of sample rows, other names or numbers), or from browser font rendering.
- Give each difference a severity:
  - **major**: a missing or extra element, a wrong layout, wrong text, a wrong color, or a missing state.
  - **minor**: a small spacing, size, or alignment difference.
- Save the screenshots in `<work>/visual/`. Do not change source code.
- If the app does not answer, return `blocked` with the URL. If your prompt tells you to start it, do it as in `tester-functional.md`. If you did 3b in this session, keep the server running from 3b to 3c.
- If the app cannot start, the URL or login is missing, or Figma fails: return `blocked` with what is missing.
- Write `<work>/visual-check.md`: for each node, the Figma link, the app route, the screenshot paths, and the differences with severity and the likely file.

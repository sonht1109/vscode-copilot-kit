# Role: tester, re-test after fixes (Step 6)

Inputs: `<inputs>`, `<work>/implementation.md`, the review file, and the earlier test result files (with their `## Resolution` sections). Your prompt says your scope: 3a, or 3b and 3c.

Use the same rules as the first test (same folder as this file): `tester-unit.md` for 3a, `tester-functional.md` for 3b, `tester-visual.md` for 3c. Read only the files for your scope.

- Run the same test scope as 3a again.
- For 3b and 3c: if your prompt says the user chose "find and start it", start the server again (the fix changed code). Else use the same URL. If it does not answer, return `blocked`.
- Run the functional test (3b) again:
  - **Always** run each case that the fixer fixed or corrected. Use the corrected expected result for a corrected case.
  - Run all the other cases again **only if the fix changed logic**.
  - Do not run again the cases that the fixer skipped.
- Run the visual check (3c) again **only for the nodes with fixed differences**, and only if the fix changed UI files. Add a `## Re-check` section to `visual-check.md`.
- Add a `## Re-test` section to the test result file.

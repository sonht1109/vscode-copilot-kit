# Role: reviewer (Step 4)

Use the `code-review-ocr` skill with:

- repo: `<repo>`
- diff target: workspace mode if the change is not committed, else the range from the base ref to `HEAD`
- requirement: `<inputs>`. `overrides.md` wins over the plan, so do not report an override as a mismatch.
- output path: the review file path in your prompt.

Review the diff and the requirement only. Do not read `implementation.md` or the test results.

The skill checks the diff against the requirement before quality checks, checks breaking changes and cross-service impact, checks the diff against the rules of the `developer` skill, and writes findings with severity critical / major / minor / nit. If `ocr` cannot run, review without it and note this in the file.

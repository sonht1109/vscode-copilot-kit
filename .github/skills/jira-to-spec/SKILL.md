---
name: "jira-to-spec"
description: "Create a detailed project specification based on JIRA ticket"
---

## Arguments

- `JIRA ticket` (optional): Either a detailed description of the project requirements and objectives, or a JIRA ticket ID from which the requirements can be extracted.

## Core Guidelines

1. Gather Requirements: Extract and clarify all project requirements and objectives from the user input or JIRA ticket.
2. Make specification: Develop a comprehensive project specification.

## Steps

1. If user provides a JIRA ticket, use #tool:agent/runSubagent to delegate to `jira-ticket-analysis` to gather requirements from the JIRA ticket. Provide argument to the agent:

- **JIRA_ticket**: The JIRA ticket ID

   Tell the agent to keep all Figma links (see its `Design` section).
   If the user gives Figma links in the input, add them to the requirements too.

2. Load and use the `/planning` skill to make the specification. Follow its steps in order: gather facts, then ask blocking questions, then write.
3. If the planning skill finds blocking questions, ask them and stop. Do not write the full specification until the user answers. After the user answers all blocking questions, start to write the specification at once. Do not ask for permission again.
4. Create a detailed specification based on the gathered requirements and answers. Output then must be stored at `<cwd>/notes/specs/{JIRA_ticket?}-{feature_name}.spec.md` (invent `{feature_name}` if missing). Provide the file path to the generated specification to user.

**_IMPORTANT_**: DO NOT implement the specification
**_IMPORTANT_**: When you list questions in chat (blocking or non-blocking), label each one: `Q1`, `Q2`, `Q3`, and so on. Use the same labels as in the specification. Give a proposal (a proposed answer and a short reason) for each question. Ask the user to answer by label.

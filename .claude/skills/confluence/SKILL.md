---
name: confluence
description: >-
  Read, create, and edit Confluence pages with the Atlassian MCP without broken formatting. Use whenever you write to or fix a Confluence page (an atlassian.net/wiki link, a page ID, or a tiny link such as /wiki/x/...), post an RFC or spec to Confluence, or fix lists, bullets, or dashes on a page. Also load the `doc-writing` skill for the text rules.
---

# Confluence

The MCP converts Markdown to Confluence storage format. The converter breaks some content. Use storage format for edits.

## Known problems

| Problem | What you see on the page | Fix |
| --- | --- | --- |
| Nested list items are lost | Sub-items become flat siblings, or `    - ` text inside one paragraph | Write the list in storage format |
| A numbered item with sub-items splits the list | Numbering restarts at 1 after that item | Write the list in storage format |
| Em or en dashes | `—`, `–`, `&mdash;`, `&ndash;` | Use `-`. See the `doc-writing` skill |
| `content_file` fails | `Path traversal detected ... outside /app` | The MCP runs in Docker. Send the content inline |
| A draft page cannot be read | `There is no content with the given id` for a `resumedraft.action` link | Ask the user to publish it, or write the doc locally first |
| `create_page` publishes the page | There is no draft option | Ask the user before you create a page |
| Mermaid code block | The diagram shows as plain code | Use the `mermaid-cloud` macro. See [Mermaid diagrams](#mermaid-diagrams) |

## Read a page

1. Call `confluence_get_page` with the page ID, the full URL, or the tiny link. Use `convert_to_markdown=false` when you plan to edit.
2. A large page is saved to a file. Extract the storage body:

   ```sh
   jq -r '.result' <saved-file> | jq -r '.content.value' > page.xhtml
   ```

3. Use `scripts/storage_tool.py` to list headings or to get one section body:

   ```sh
   python3 -I scripts/storage_tool.py headings page.xhtml
   python3 -I scripts/storage_tool.py section page.xhtml "8. Plan"
   ```

## Edit a page

- Edit **one section at a time** with `confluence_update_page_section` and `content_format=storage`. This keeps the user's manual edits in other sections.
- Start from the **current** storage body of the section. Read the page again just before the edit. The user may have changed it.
- `heading_text` is the exact heading text, without the heading tag. Do not put the heading in `new_content`.
- Copy macros as they are, for example `<ac:structured-macro ac:name="mermaid-cloud" ...>`. Do not rebuild them.
- You can remove `local-id="..."` and `ac:local-id="..."` attributes to make the content shorter. Confluence makes new IDs.
- Send section updates one after another, not in parallel. Each update makes a new page version.
- Use `confluence_update_page` (the full page) only for a new page body, and only when the page has no manual edits to keep.

### Lists in storage format

Put a sub-list **inside** the `<li>` of its parent, after the `<p>`:

```html
<ol>
  <li><p><strong>Batch endpoints.</strong></p>
    <ul>
      <li><p>account-api: employees by ids.</p></li>
      <li><p>company-service: companies by ids.</p></li>
    </ul>
  </li>
  <li><p><strong>Shared client.</strong></p></li>
</ol>
```

Never close the `<ol>` before a sub-list and open a new `<ol start="2">` after it.

### Mermaid diagrams

The `mermaid-cloud` macro reads the diagram code from a page attachment. A Markdown `mermaid` code block shows as plain code, not as a diagram. To add a live diagram:

1. Choose a free attachment name `<pageId>-<n>`, for example `1965260809-1`. Call `confluence_get_attachments` to see the names that are already used.
2. Upload the Mermaid code as that attachment with `confluence_upload_attachment`. Use `content_base64` (from `base64 -w0 <file>`) and `filename` set to `<pageId>-<n>`, with no file extension. A PNG is not needed. The app renders the code.
3. Put the macro in the section with a section update:

   ```html
   <ac:structured-macro ac:name="mermaid-cloud" ac:schema-version="1" data-layout="default">
     <ac:parameter ac:name="filename">1965260809-1</ac:parameter>
     <ac:parameter ac:name="revision">1</ac:parameter>
   </ac:structured-macro>
   ```

4. To change a diagram, upload the same file name again. This makes a new attachment version. Set `revision` in the macro to that version number.

A diagram that the user made in the editor has a name like `embedded_<hash>.mmd`. Its code is in the app's own storage, not in an attachment. Copy that macro as it is. You cannot change its code with the MCP.

### First upload of a new document

Markdown is OK for the first upload only if the document has no nested lists. If it has nested lists, convert those sections to storage format, or upload and then fix those sections with section updates.

## Check after each write

Get the page again in storage format and run:

```sh
python3 -I scripts/storage_tool.py check page.xhtml
```

The check reports:

- em and en dashes (`—`, `–`, `&mdash;`, `&ndash;`)
- list items flattened into a paragraph (`    - ` inside `<p>`)
- numbered lists split by a sub-list (`</ol><ul>...</ul><ol>`), which makes the numbering restart or the sub-list lose its parent

Fix each issue and check again. A real title of another page keeps its exact text, even if it has a dash.

## Failure handling

- **Heading not found:** list the headings with the script, then use the exact text.
- **Version conflict:** read the page again and repeat the edit on the new body.
- **Page not readable:** do not guess the content. Tell the user and give the local file path.
- After 3 failed tries on the same edit, stop and tell the user.

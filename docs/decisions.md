# Product decisions

Decisions the user has made. Build to them and don't re-ask. Add new ones
with their date.

## 2026-11-30

- **AI connections:** the app hosts an MCP server on the local network. An
  assistant such as Claude Desktop can list scores, read setlists and propose
  setlists. Proposals wait in the app until the user approves them, and the
  app itself sends nothing to the cloud.
- **Sync:** merge per score. Every score and setlist gets a permanent id
  shared across devices. Edits to different items are all kept; when both
  devices changed the same item, the newer one wins. Deletes sync through
  Trash.
- **First run:** bundle 4–6 short public-domain scores instead of just the
  Minuet.
- **Support › Website / Latest news:** keep the "no website yet" placeholder
  until a site exists.

<!-- BEGIN:nextjs-agent-rules -->

# This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->

## Browse verification

The storefront is the browse UI. Leave cart and checkout as they are.

`pnpm test:e2e` runs Playwright against `http://localhost:8000`. It opens home, `/store`, one product, and a search, and writes a full-page screenshot for each step to `e2e/screenshots/` (git-ignored). The run fails if the store listing is empty, or if the product page is missing a title, price, or image.

From `store/`, with Postgres running:

```bash
pnpm --filter @dtc/backend exec medusa db:migrate
pnpm backend:seed
pnpm backend:dev        # http://localhost:9000/health
pnpm storefront:dev     # http://localhost:8000
cd apps/storefront && pnpm exec playwright install chromium   # once
cd apps/storefront && pnpm test:e2e
```

The product search index is filled when the backend starts. If `backend:seed` runs before that, it still creates the demo products and the next backend start indexes them. Set `NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY` in `apps/storefront/.env.local` before starting the storefront.

# Schema product page

The static page at https://sarkarshubhdeep.github.io/schema, built with Next.js (static export) and shadcn/ui, styled with Schema's design tokens. The design is on the Schema Dashboard canvas, boards "Product page (#199)".

```bash
npm install
npm run dev      # http://localhost:3000
npm run build    # writes the static site to out/
```

- **Deploys:** `.github/workflows/pages.yml` builds and publishes on every push to `main` that touches `site/` or `CHANGELOG.md`. It sets `PAGES_BASE_PATH=/schema`; locally the site runs at the root.
- **What's new** is read from `../CHANGELOG.md` at build time (`lib/changelog.ts`).
- **Links and the download button** live in `lib/site.ts`. Set `testFlightUrl` to the public TestFlight link; until then Download for Mac opens the repo.
- **Screenshots** in `assets/` are the Schema window captured from the Debug build with `-SchemaDemoData` (Today, Habits, Pomodoro, a tag page, a task page, search and find). Retake them when the app's look changes.
- **Colours** are Schema's tokens in `app/globals.css`: neutral greys, yellow only for the one primary button. Dark mode follows the device.

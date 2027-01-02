# PYRAMIDS+

**More Than a Club.** The repository currently contains the original bilingual static prototype plus an initial Supabase/PostgreSQL backend foundation.

## Current status

The static site remains the main application. Its pages, language switcher, responsive layout, Pyramids crest, and supplied ThmanyahSans font are preserved. The browser prototype still contains sample data and demo interactions; it does not yet use the new SQL schema. This package therefore is **not a production-ready platform** and must not be used to process real memberships, points, documents, payments, orders, or check-ins.

## Architecture recommendation

- Vercel serves the existing static frontend.
- Supabase Auth provides account and session management.
- Supabase Postgres stores application records and applies Row Level Security.
- Supabase Storage holds media and private documents in separate buckets.
- Trusted Postgres functions or Edge Functions perform atomic, privileged actions.
- Third-party payment, email, video, partner, and stadium providers remain separate integrations and require credentials and approvals.

See [the technical audit](docs/TECHNICAL_AUDIT.md) and [the integration checklist](docs/INTEGRATION_CHECKLIST.md).

## Current repository layout

```text
index.html                 Static entry point
app.js                     Existing prototype UI and sample interactions
styles.css                 Responsive styles and ThmanyahSans font setup
public/                    Pyramids crest and Arabic font files
vercel.json                Current static-site routing
supabase/migrations/       Initial database schema and RLS baseline
                           Sky Blue Stand campaigns and secure voting
docs/                      Audit and activation checklist
.env.example               Variable names only; no secret values
```

## Run the existing prototype locally

Open `index.html` in a modern browser. The current frontend does not require package installation. Features that mention demonstration mode are not connected to a real account or backend.

## Supabase database foundation

1. Create a separate Supabase development project.
2. Review `supabase/migrations/0001_core_schema.sql` with the project owner and security reviewer.
3. Apply it in the development project using the Supabase CLI migration workflow or SQL editor.
4. Configure Auth redirect URLs and email verification.
5. Add staff roles only through a trusted administrative process.
6. Verify RLS with separate anonymous, regular-user, and staff test accounts before connecting the UI.

The migration is a schema foundation. It has not been applied to a live Supabase project, and it does not by itself connect the existing frontend or enable real workflows.

## The Sky Blue Stand

The member navigation now includes a bilingual Sky Blue Stand concept page and the admin navigation includes a clearly locked management preview. It contains no live campaign, vote totals, or points claims. Voting and submission controls remain disabled until the frontend is connected to the backend and staff publish an authorized campaign.

`supabase/migrations/0002_sky_blue_stand.sql` adds campaign records, three-option-capable TIFO/kit options, moderated ideas, vote uniqueness, private media buckets, campaign results, server-side participation points, and notification/audit hooks. Apply it after `0001_core_schema.sql` in a development project and test with separate accounts before enabling the user interface.

The hero currently uses an original CSS stadium concept treatment rather than a match photograph. The built-in image-generation tool was unavailable in this session, so no synthetic crowd photo has been added or presented as a real club image.

## Environment variables

`.env.example` documents planned variable names. The current static site does not read these values yet. Never put a service-role key, payment secret, or webhook secret in browser code or commit a populated `.env` file.

Public frontend settings planned for a future Vite/Supabase client integration:

- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

Trusted-only settings, to be used only by a server or Edge Function:

- `SUPABASE_SERVICE_ROLE_KEY`
- Provider credentials documented in the integration checklist.

## Vercel deployment

The current Vercel project serves the repository root (`.`), which contains `index.html`. Keep Output Directory set to `.` for this static version. If a Vite build is introduced later, configure `npm run build` and set Output Directory to `dist` in the same change. The catch-all rewrite in `vercel.json` must be reviewed if routing architecture changes.

## Security notes

- Browser storage and frontend validation are not trusted for points or eligibility.
- The database migration denies direct client changes to points ledgers, roles, payment state, check-ins, and orders.
- Reward redemption is represented by a transaction-safe database function, but it needs development-project testing and an authenticated Supabase client before use.
- Private document Storage buckets, signed access, upload limits, retention, deletion, and guardian consent still need configuration and review.
- No production admin user, payment provider, partner, media provider, ticketing source, or club approval is configured.

## Testing

The SQL migration and its policies must be exercised in a disposable Supabase project with anonymous, member, and staff accounts before production use. Required workflow and security checks are listed in the master request and should be added to automated tests as the frontend/API integration is implemented. No test result should be reported as passing unless it was run against the applicable service and role.

# PYRAMIDS+ technical audit and implementation baseline

## Repository inspected

The existing project is a standalone static site containing `index.html`, `app.js`, `styles.css`, `vercel.json`, a crest image, and five ThmanyahSans WOFF2 weights. It has no package manifest, API server, database client, migrations, or server runtime.

## Existing experience

- The main dashboard and pages for membership, rewards, match-worn store, TV, scouting, campus, offers, newborn requests, and admin are rendered from one large `app.js` file.
- Arabic/English text is centralized in a large translations object. The document direction is switched with the selected language, and the supplied font is loaded for Arabic.
- The desktop/mobile layout and sidebar are present. The current root page works on Vercel after the project's Output Directory was set to `.`.
- Several screens and interactions are deliberately labeled as demo states in the existing README and UI.

## Important gaps found in source

- `localStorage` is the only persistence for points and selected UI state. It is not an account system or a trusted source of truth.
- The check-in confirmation button adds points in browser JavaScript; reward redemption subtracts points in browser JavaScript. Both can be changed by a user and are not secure transactions.
- Forms prevent submission and show a local success modal. No application is sent to a server or stored.
- The member card, match, rewards, partners, offer dates, counts, and admin records are hardcoded sample data. Some offer dates are already historical.
- Admin mode is a client-side toggle; there is no authentication or role enforcement. Admin actions display a success toast without persisting changes.
- The “member code” is generated randomly in the browser, not a QR credential and not validated by a server.
- The `vercel.json` catch-all rewrite is suitable only while `/index.html` is in the deployment output. If the app later becomes a framework build, deployment settings and rewrite behavior must be changed together.

## Recommended stack

Keep the current Vercel deployment and recognizable frontend while adding Supabase as the managed backend:

- **PostgreSQL on Supabase:** relational records, constraints, transactions, indexes, and reporting.
- **Supabase Auth:** email/password accounts, verification, reset, and managed sessions.
- **Supabase Storage:** public media only in public buckets; private identity and newborn documents in private buckets with short-lived signed access.
- **Postgres Row Level Security (RLS):** users can access only their own private records; staff access is permission-based.
- **Postgres RPC / Edge Functions:** trusted points awards, reward redemption, private document operations, coupon validation, and payment-provider callbacks.
- **Vercel:** static frontend delivery and later serverless routes if a provider callback or secret-bearing endpoint needs a Vercel-owned runtime.

This fits the current small static application and avoids putting service-role credentials in the browser. The browser may use only the Supabase project URL and anon/publishable key; RLS remains mandatory. Changing the full frontend to a new framework is not necessary for the first persistent workflows, and should be justified by measured routing or maintainability needs.

## Implementation order

1. Preserve and progressively componentize the current interface; replace fixed data and false-success interactions with explicit loading, empty, and unavailable states.
2. Add Supabase Auth, profiles, memberships, and private policies. Do not label a user as a verified club member until a trusted workflow creates that record.
3. Move points operations into a database ledger and transaction-safe functions. Add redemption and check-in only after eligibility rules and an authorized check-in source are configured.
4. Add submissions, requests, products, orders, content, campus records, offers, and admin permissions incrementally.
5. Add payments, email, streaming, physical cards, and partner integrations only after accounts, credentials, provider callbacks, and club approvals are available.

## External dependencies and limits

No Supabase, payment, email, streaming, club admin, ticketing, partner, or shipping credentials were present in the repository inspected. Consequently, real account provisioning, live partner benefits, money movement, stadium attendance validation, club-approved membership, and authorized media cannot be truthfully activated from the source code alone. The integration checklist records the inputs needed to activate them.

## Deployment note

The current Vercel project is configured to publish the repository root (`.`). The existing static site is live at `https://pyramidsplus.vercel.app/`. If a build step is introduced later, configure Vercel's build command and output directory to match it; do not revert the output directory to `public` while `index.html` remains at the repository root.

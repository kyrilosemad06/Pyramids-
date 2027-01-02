# Pyramids+ integration checklist

This checklist separates service setup from partner or club approvals. Do not paste secret keys into source files, GitHub, or chat.

## Supabase project

1. Create a Supabase project in the region appropriate for the club's audience and data residency requirements.
2. Record the project URL and publishable/anon key in Vercel Production and Preview environment variables.
3. Keep the service-role key only in trusted server or Edge Function secrets. Never expose it to browser code.
4. Run `supabase/migrations/0001_core_schema.sql` in a disposable development project first, review the policies, then apply it to production using a controlled migration workflow.
5. Configure Auth site URL and exact redirect URLs for local development and the Vercel domains. Enable email verification and password reset.
6. Configure email templates and sender identity. A verified sending domain/provider may be required for production deliverability.
7. Decide who may receive staff roles. Assign the initial administrator using a trusted SQL/admin procedure after verifying their identity; do not grant staff access based on a client-submitted field.

## Required browser configuration

- `VITE_SUPABASE_URL` — public project URL.
- `VITE_SUPABASE_ANON_KEY` — public/publishable key, protected by RLS.

## Trusted server secrets (only when the corresponding integration is implemented)

- `SUPABASE_SERVICE_ROLE_KEY` — server/Edge Function only.
- `EMAIL_PROVIDER_API_KEY` — optional email provider secret.
- `PAYMENT_PROVIDER_SECRET_KEY`, `PAYMENT_WEBHOOK_SECRET` — only after merchant onboarding and sandbox testing.
- `VIDEO_PROVIDER_API_KEY` — only for an authorized provider account.
- `MAPS_PROVIDER_KEY` — only if a maps service is selected and its restrictions are configured.

Use `.env.example` for names and never commit a populated `.env` file.

## Club and operational approvals

- Club-approved membership tiers, benefits, eligibility, expiry, and card issuance rules.
- Authorized staff identities and role/permission assignments.
- Stadium ticketing/check-in integration, match schedules, and a trusted scanning device or short-lived signed token design.
- Approval for the crest, club imagery, video, player data, match-worn merchandise, and any authenticity certificates.
- Consent and guardian workflow for minors, plus privacy review for scouting and newborn documents.
- Club-approved reward inventory, point policy, redemption terms, and fraud escalation process.
- Confirmed commercial contracts and coupon validation contacts for each partner. Proposed names in the prototype must not be represented as active integrations.
- Product fulfilment, shipping, cancellation, refund, and inventory ownership processes.
- Approved financial reward terms and review process for scouting referrals.

## Payments

1. Select an Egyptian provider only after the merchant confirms availability, fees, settlement, refunds, and supported payment methods.
2. Obtain a sandbox merchant account and webhook credentials.
3. Create checkout sessions on a trusted server/Edge Function. Never collect or store raw card data in this app.
4. Verify signed callbacks server-side and persist payment state idempotently. UI success must follow verified provider state only.
5. Complete provider sandbox cases for success, failure, cancellation, duplicate callback, and refund before any production enablement.

## Video and notifications

- Select an authorized video hosting/streaming account and document upload rights, playback restrictions, and live-stream availability.
- Select an email provider and configure domain authentication (SPF/DKIM/DMARC) before sending production messages.
- Configure push credentials only after the mobile/browser push product and consent flow are defined.

## Vercel

- Existing deployment: `https://pyramidsplus.vercel.app/`.
- Existing static project currently publishes repository root (`.`). Keep this for the current static site.
- When a Vite build is adopted, set the build command to `npm run build` and output directory to `dist`, then deploy and verify assets and routes.
- Add only public frontend variables to browser builds. Put trusted secrets in serverless/Edge Function settings.

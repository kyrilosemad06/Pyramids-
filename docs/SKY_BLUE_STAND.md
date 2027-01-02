# The Sky Blue Stand

## Frontend integration

- Added a bilingual navigation entry to the existing member and admin navigation.
- Added a responsive Sky Blue Stand page with matchday TIFO concept cards, chants, Kids Area, Fan Zone, next-match ideas, and third-kit campaign sections.
- Added a dedicated admin preview under the existing admin navigation.
- Kept sample designs, campaigns, and vote totals clearly labeled as fictional demo data.
- Demo votes are enabled locally: each persona can vote once per campaign, the sample tally increases, and 10 demo points are added. Uploads and real campaign submissions are not connected.
- Current hero artwork is a CSS atmosphere treatment, not a real match photo or a generated crowd image.

## Investor demo behavior`n`nDemo campaign votes and points are stored in browser localStorage. They are not official results and do not call the SQL migration or any remote service.`n`n## Backend foundation

Apply `supabase/migrations/0002_sky_blue_stand.sql` after the core schema migration. It provides:

- Campaign types: TIFO, chants, Kids Area, Fan Zone, next-match ideas, and third kit.
- Official campaign options and moderated supporter submissions.
- A unique user/campaign vote constraint and an authenticated `cast_sky_blue_vote` RPC.
- Results returned through an aggregate RPC without exposing voter identities.
- Private audio/image buckets with allowed MIME types, size caps, and owner/moderator policies.
- Configurable participation rules; points only change from trusted database functions.
- Submission status history, audit entries, and user notifications for status changes.

## Important operating rules

- A campaign must be created and opened by a permitted staff account before voting is possible.
- TIFO and third-kit options must be created by authorized staff. The database blocks opening a TIFO campaign without exactly three options and a third-kit campaign without at least two options. Both require opening and closing timestamps.
- Results are hidden during voting unless campaign configuration enables visibility.
- A unique vote per user and campaign is enforced by PostgreSQL. Repeated requests return the original vote and do not award points again.
- Staff review is required before idea/chant content is publicly visible. Rights confirmation is required on submissions.
- A top-voted idea is not automatically marked for implementation. Club approval remains a separate staff decision.
- Do not turn on participation points until staff configure the rules table and agree on eligibility and limits.

## Remaining work before activation

- Connect the UI to Supabase Auth and the campaign/results/RPC APIs.
- Add secure media-upload UI and playback from signed URLs; review consent/copyright terms.
- Add server-side per-campaign/daily rule limits, anti-abuse rate controls, and campaign-close notifications.
- Add an admin role bootstrap and confirm that role assignments are granted only by trusted staff.
- Test SQL, RLS, race conditions, moderation, RTL/LTR, and mobile UI in a disposable Supabase project.

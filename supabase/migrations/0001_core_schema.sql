-- Pyramids+ core schema baseline for Supabase Postgres.
-- Review in a development project before applying to production.
begin;

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 160),
  avatar_path text,
  locale text not null default 'en' check (locale in ('en','ar')),
  phone text,
  city text,
  date_of_birth date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.roles (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  description text not null default ''
);
create table if not exists public.permissions (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  description text not null default ''
);
create table if not exists public.role_permissions (
  role_id uuid not null references public.roles(id) on delete cascade,
  permission_id uuid not null references public.permissions(id) on delete cascade,
  primary key (role_id, permission_id)
);
create table if not exists public.user_roles (
  user_id uuid not null references auth.users(id) on delete cascade,
  role_id uuid not null references public.roles(id) on delete cascade,
  granted_by uuid references auth.users(id) on delete set null,
  granted_at timestamptz not null default now(),
  primary key (user_id, role_id)
);

create or replace function public.has_permission(required_code text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.user_roles ur
    join public.role_permissions rp on rp.role_id = ur.role_id
    join public.permissions p on p.id = rp.permission_id
    where ur.user_id = auth.uid() and p.code = required_code
  );
$$;
revoke all on function public.has_permission(text) from public;
grant execute on function public.has_permission(text) to anon, authenticated;

create table if not exists public.memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  tier text not null default 'free' check (tier in ('free','vip','physical_nfc')),
  status text not null default 'pending' check (status in ('pending','active','expired','suspended','rejected')),
  member_number text unique,
  issued_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists memberships_user_idx on public.memberships(user_id, created_at desc);
create table if not exists public.membership_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  request_type text not null check (request_type in ('vip','physical_card')),
  status text not null default 'submitted' check (status in ('submitted','under_review','approved','rejected','fulfilled')),
  details jsonb not null default '{}'::jsonb,
  reviewer_id uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.membership_cards (
  id uuid primary key default gen_random_uuid(),
  membership_id uuid not null unique references public.memberships(id) on delete cascade,
  public_card_id uuid not null unique default gen_random_uuid(),
  card_type text not null default 'digital' check (card_type in ('digital','nfc')),
  status text not null default 'active' check (status in ('active','revoked','expired')),
  issued_at timestamptz not null default now(),
  revoked_at timestamptz
);

create table if not exists public.points_wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  balance bigint not null default 0 check (balance >= 0),
  lifetime_earned bigint not null default 0 check (lifetime_earned >= 0),
  lifetime_redeemed bigint not null default 0 check (lifetime_redeemed >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.loyalty_rules (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  points integer not null check (points > 0),
  daily_limit integer not null default 1 check (daily_limit > 0),
  active boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.points_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  amount bigint not null check (amount <> 0),
  kind text not null check (kind in ('earn','redeem','adjustment','reversal')),
  reason_code text not null,
  reference_id uuid,
  idempotency_key text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (user_id, idempotency_key)
);
create index if not exists points_transactions_user_time_idx on public.points_transactions(user_id, created_at desc);

create table if not exists public.rewards (
  id uuid primary key default gen_random_uuid(),
  title_en text not null,
  title_ar text not null default '',
  description_en text not null default '',
  description_ar text not null default '',
  points_cost integer not null check (points_cost > 0),
  inventory integer check (inventory is null or inventory >= 0),
  active boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.reward_redemptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  reward_id uuid not null references public.rewards(id),
  points_cost integer not null check (points_cost > 0),
  status text not null default 'pending' check (status in ('pending','approved','fulfilled','cancelled')),
  created_at timestamptz not null default now(),
  unique (user_id, reward_id, id)
);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_id uuid not null references auth.users(id) on delete cascade,
  referred_user_id uuid unique references auth.users(id) on delete set null,
  code text not null unique,
  status text not null default 'pending' check (status in ('pending','qualified','rejected')),
  created_at timestamptz not null default now(),
  check (referred_user_id is null or referred_user_id <> referrer_id)
);

create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  opponent text not null,
  venue text,
  starts_at timestamptz not null,
  status text not null default 'scheduled' check (status in ('scheduled','live','completed','cancelled')),
  created_at timestamptz not null default now()
);
create table if not exists public.checkin_sessions (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches(id) on delete cascade,
  token_hash text not null unique,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  active boolean not null default false,
  points integer not null default 0 check (points >= 0),
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create table if not exists public.stadium_checkins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  match_id uuid not null references public.matches(id),
  session_id uuid not null references public.checkin_sessions(id),
  checked_in_at timestamptz not null default now(),
  unique (user_id, match_id)
);

create table if not exists public.player_submissions (
  id uuid primary key default gen_random_uuid(),
  tracking_id text not null unique default ('PY-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,10))),
  submitted_by uuid not null references auth.users(id) on delete cascade,
  player_name text not null,
  birth_date date,
  city text,
  position text,
  preferred_foot text check (preferred_foot is null or preferred_foot in ('left','right','both')),
  guardian_name text,
  guardian_consent_at timestamptz,
  video_url text,
  notes text not null default '',
  status text not null default 'submitted' check (status in ('submitted','under_review','needs_info','shortlisted','trial_invited','accepted','rejected')),
  assigned_scout uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.scout_evaluations (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.player_submissions(id) on delete cascade,
  scout_id uuid not null references auth.users(id) on delete cascade,
  private_notes text not null default '',
  rating smallint check (rating is null or rating between 1 and 5),
  created_at timestamptz not null default now()
);
create table if not exists public.newborn_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  child_name text not null,
  birth_date date not null,
  document_path text not null,
  status text not null default 'submitted' check (status in ('submitted','under_review','approved','rejected','fulfilling','fulfilled')),
  reviewer_id uuid references auth.users(id) on delete set null,
  reviewer_note text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  title_en text not null,
  title_ar text not null default '',
  description text not null default '',
  price_minor integer not null check (price_minor >= 0),
  currency text not null default 'EGP',
  inventory integer not null default 0 check (inventory >= 0),
  condition text,
  player_name text,
  match_details text,
  active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.authenticity_certificates (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null unique references public.products(id) on delete cascade,
  certificate_number text not null unique,
  status text not null default 'pending' check (status in ('pending','verified','revoked')),
  verified_by uuid references auth.users(id) on delete set null,
  verified_at timestamptz
);
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','paid','processing','shipped','delivered','cancelled','refunded')),
  total_minor integer not null check (total_minor >= 0),
  currency text not null default 'EGP',
  shipping_details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid not null references public.products(id),
  quantity integer not null check (quantity > 0),
  unit_price_minor integer not null check (unit_price_minor >= 0)
);
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  provider text not null,
  provider_reference text unique,
  status text not null default 'pending' check (status in ('pending','authorized','paid','failed','cancelled','refunded')),
  amount_minor integer not null check (amount_minor >= 0),
  currency text not null default 'EGP',
  provider_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.media_content (
  id uuid primary key default gen_random_uuid(),
  title_en text not null,
  title_ar text not null default '',
  description text not null default '',
  category text not null,
  provider text,
  provider_video_id text,
  visibility text not null default 'public' check (visibility in ('public','members','staff')),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  published_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.commentary_submissions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  media_path text,
  status text not null default 'submitted' check (status in ('submitted','under_review','approved','rejected','published')),
  reviewer_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.universities (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  city text
);
create table if not exists public.campus_ambassadors (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  university_id uuid not null references public.universities(id),
  status text not null default 'submitted' check (status in ('submitted','under_review','approved','rejected')),
  created_at timestamptz not null default now()
);
create table if not exists public.internship_opportunities (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  department text not null,
  description text not null default '',
  closes_at timestamptz,
  active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.internship_applications (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.internship_opportunities(id),
  user_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'submitted' check (status in ('submitted','under_review','accepted','rejected')),
  created_at timestamptz not null default now(),
  unique (opportunity_id,user_id)
);
create table if not exists public.campus_events (
  id uuid primary key default gen_random_uuid(),
  university_id uuid references public.universities(id),
  title text not null,
  location text,
  starts_at timestamptz not null,
  ends_at timestamptz,
  status text not null default 'draft' check (status in ('draft','published','cancelled','completed'))
);
create table if not exists public.campus_event_registrations (
  event_id uuid not null references public.campus_events(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  attended_at timestamptz,
  created_at timestamptz not null default now(),
  primary key (event_id,user_id)
);

create table if not exists public.partners (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null,
  confirmed boolean not null default false,
  active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  partner_id uuid not null references public.partners(id),
  title_en text not null,
  title_ar text not null default '',
  terms text not null default '',
  starts_at timestamptz,
  ends_at timestamptz,
  usage_limit integer check (usage_limit is null or usage_limit > 0),
  active boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.offers(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  code_hash text not null unique,
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null,
  title text not null,
  body text not null default '',
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_time_idx on public.notifications(user_id, created_at desc);
create table if not exists public.notification_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  in_app boolean not null default true,
  email boolean not null default true,
  push boolean not null default false,
  updated_at timestamptz not null default now()
);
create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- Account creation initializes private profile and wallet records. No staff role is ever inferred from signup metadata.
create or replace function public.on_auth_user_created()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(user_id, full_name, locale)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''),
          case when coalesce(new.raw_user_meta_data->>'locale','en') = 'ar' then 'ar' else 'en' end)
  on conflict (user_id) do nothing;
  insert into public.points_wallets(user_id) values (new.id) on conflict (user_id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.on_auth_user_created();

-- Atomic reward redemption. A unique idempotency key lets callers safely retry without a second debit.
create or replace function public.redeem_reward(p_reward_id uuid, p_idempotency_key text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  r public.rewards%rowtype;
  w public.points_wallets%rowtype;
  redemption_id uuid;
begin
  if uid is null then raise exception 'authentication_required' using errcode = '28000'; end if;
  if p_idempotency_key is null or length(p_idempotency_key) < 16 or length(p_idempotency_key) > 120 then
    raise exception 'invalid_idempotency_key' using errcode = '22023';
  end if;
  select reference_id into redemption_id from public.points_transactions
    where user_id = uid and idempotency_key = p_idempotency_key;
  if found then return redemption_id; end if;
  select * into r from public.rewards where id = p_reward_id for update;
  if not found or not r.active or (r.starts_at is not null and r.starts_at > now()) or (r.ends_at is not null and r.ends_at <= now()) then
    raise exception 'reward_unavailable' using errcode = 'P0001';
  end if;
  select * into w from public.points_wallets where user_id = uid for update;
  if not found then raise exception 'wallet_missing' using errcode = 'P0001'; end if;
  if w.balance < r.points_cost then raise exception 'insufficient_points' using errcode = 'P0001'; end if;
  if r.inventory is not null and r.inventory < 1 then raise exception 'out_of_stock' using errcode = 'P0001'; end if;
  insert into public.reward_redemptions(user_id,reward_id,points_cost)
  values(uid,r.id,r.points_cost) returning id into redemption_id;
  update public.points_wallets set balance = balance - r.points_cost,
      lifetime_redeemed = lifetime_redeemed + r.points_cost, updated_at = now()
    where user_id = uid;
  update public.rewards set inventory = case when inventory is null then null else inventory - 1 end where id = r.id;
  insert into public.points_transactions(user_id,amount,kind,reason_code,reference_id,idempotency_key)
  values(uid,-r.points_cost,'redeem','reward_redemption',redemption_id,p_idempotency_key);
  return redemption_id;
end;
$$;
revoke all on function public.redeem_reward(uuid,text) from public;
grant execute on function public.redeem_reward(uuid,text) to authenticated;

-- Enable RLS on every user or operational table. Public catalog policies are intentionally narrow.
do $$ declare t text; begin
  foreach t in array array[
    'profiles','roles','permissions','role_permissions','user_roles','memberships','membership_requests','membership_cards',
    'points_wallets','loyalty_rules','points_transactions','rewards','reward_redemptions','referrals','matches',
    'checkin_sessions','stadium_checkins','player_submissions','scout_evaluations','newborn_requests','products',
    'authenticity_certificates','orders','order_items','payments','media_content','commentary_submissions','universities',
    'campus_ambassadors','internship_opportunities','internship_applications','campus_events','campus_event_registrations',
    'partners','offers','coupons','notifications','notification_preferences','audit_logs'
  ] loop execute format('alter table public.%I enable row level security',t); end loop;
end $$;

create policy profiles_read_self_or_staff on public.profiles for select to authenticated
using (user_id = auth.uid() or public.has_permission('members.read'));
create policy profiles_update_self_or_staff on public.profiles for update to authenticated
using (user_id = auth.uid() or public.has_permission('members.write'))
with check (user_id = auth.uid() or public.has_permission('members.write'));
create policy profiles_insert_self on public.profiles for insert to authenticated with check (user_id = auth.uid());

create policy wallets_read_self_or_staff on public.points_wallets for select to authenticated
using (user_id = auth.uid() or public.has_permission('loyalty.read'));
create policy points_read_self_or_staff on public.points_transactions for select to authenticated
using (user_id = auth.uid() or public.has_permission('loyalty.read'));
create policy redemptions_read_self_or_staff on public.reward_redemptions for select to authenticated
using (user_id = auth.uid() or public.has_permission('loyalty.read'));
create policy rewards_read_active_or_staff on public.rewards for select to anon, authenticated
using (active = true or public.has_permission('rewards.manage'));
create policy rewards_manage_staff on public.rewards for all to authenticated
using (public.has_permission('rewards.manage')) with check (public.has_permission('rewards.manage'));

create policy memberships_read_self_or_staff on public.memberships for select to authenticated
using (user_id = auth.uid() or public.has_permission('members.read'));
create policy membership_requests_read_self_or_staff on public.membership_requests for select to authenticated
using (user_id = auth.uid() or public.has_permission('members.review'));
create policy membership_requests_create_self on public.membership_requests for insert to authenticated
with check (user_id = auth.uid());
create policy cards_read_self_or_staff on public.membership_cards for select to authenticated
using (exists (select 1 from public.memberships m where m.id = membership_id and (m.user_id = auth.uid() or public.has_permission('members.read'))));
create policy membership_staff_manage_requests on public.membership_requests for update to authenticated
using (public.has_permission('members.review')) with check (public.has_permission('members.review'));
create policy membership_staff_manage_records on public.memberships for update to authenticated
using (public.has_permission('members.write')) with check (public.has_permission('members.write'));
create policy membership_staff_manage_cards on public.membership_cards for update to authenticated
using (public.has_permission('members.write')) with check (public.has_permission('members.write'));

create policy player_submissions_read_owner_or_scout on public.player_submissions for select to authenticated
using (submitted_by = auth.uid() or public.has_permission('scouting.review'));
create policy player_submissions_create_owner on public.player_submissions for insert to authenticated
with check (submitted_by = auth.uid());
create policy player_submissions_staff_update on public.player_submissions for update to authenticated
using (public.has_permission('scouting.review')) with check (public.has_permission('scouting.review'));
create policy scout_evaluations_staff_access on public.scout_evaluations for all to authenticated
using (public.has_permission('scouting.review')) with check (public.has_permission('scouting.review'));
create policy newborn_requests_read_owner_or_staff on public.newborn_requests for select to authenticated
using (user_id = auth.uid() or public.has_permission('newborn.review'));
create policy newborn_requests_create_owner on public.newborn_requests for insert to authenticated with check (user_id = auth.uid());
create policy newborn_requests_staff_update on public.newborn_requests for update to authenticated
using (public.has_permission('newborn.review')) with check (public.has_permission('newborn.review'));
create policy commentary_read_owner_or_staff on public.commentary_submissions for select to authenticated
using (user_id = auth.uid() or public.has_permission('content.review'));
create policy commentary_create_owner on public.commentary_submissions for insert to authenticated with check (user_id = auth.uid());
create policy commentary_staff_update on public.commentary_submissions for update to authenticated
using (public.has_permission('content.review')) with check (public.has_permission('content.review'));
create policy campus_apps_read_owner_or_staff on public.campus_ambassadors for select to authenticated
using (user_id = auth.uid() or public.has_permission('campus.manage'));
create policy campus_apps_create_owner on public.campus_ambassadors for insert to authenticated with check (user_id = auth.uid());
create policy internship_apps_read_owner_or_staff on public.internship_applications for select to authenticated
using (user_id = auth.uid() or public.has_permission('campus.manage'));
create policy internship_apps_create_owner on public.internship_applications for insert to authenticated with check (user_id = auth.uid());
create policy campus_staff_manage on public.campus_ambassadors for update to authenticated
using (public.has_permission('campus.manage')) with check (public.has_permission('campus.manage'));
create policy internship_staff_manage on public.internship_applications for update to authenticated
using (public.has_permission('campus.manage')) with check (public.has_permission('campus.manage'));
create policy notifications_read_self on public.notifications for select to authenticated using (user_id = auth.uid());
create policy notifications_update_self on public.notifications for update to authenticated
using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy notification_preferences_self on public.notification_preferences for all to authenticated
using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy products_public_catalog on public.products for select to anon, authenticated
using (active = true or public.has_permission('store.manage'));
create policy rewards_public_catalog on public.rewards for select to anon, authenticated
using (active = true or public.has_permission('rewards.manage'));
create policy matches_public_read on public.matches for select to anon, authenticated using (true);
create policy media_public_read on public.media_content for select to anon, authenticated
using (status = 'published' and visibility = 'public' or (visibility = 'members' and status = 'published' and auth.uid() is not null) or public.has_permission('content.manage'));
create policy universities_public_read on public.universities for select to anon, authenticated using (true);
create policy internships_public_read on public.internship_opportunities for select to authenticated using (active = true or public.has_permission('campus.manage'));
create policy events_public_read on public.campus_events for select to authenticated using (status = 'published' or public.has_permission('campus.manage'));
create policy partners_confirmed_read on public.partners for select to anon, authenticated
using (confirmed and active or public.has_permission('partners.manage'));
create policy offers_confirmed_read on public.offers for select to anon, authenticated
using (active and exists(select 1 from public.partners p where p.id=partner_id and p.confirmed and p.active) or public.has_permission('partners.manage'));
create policy coupons_read_self on public.coupons for select to authenticated using (user_id = auth.uid());
create policy orders_read_owner_or_staff on public.orders for select to authenticated
using (user_id = auth.uid() or public.has_permission('store.orders'));
create policy order_items_read_owner_or_staff on public.order_items for select to authenticated
using (exists(select 1 from public.orders o where o.id=order_id and (o.user_id=auth.uid() or public.has_permission('store.orders'))));
create policy audit_logs_read_staff on public.audit_logs for select to authenticated
using (public.has_permission('audit.read'));
create policy products_staff_manage on public.products for all to authenticated
using (public.has_permission('store.manage')) with check (public.has_permission('store.manage'));
create policy certificates_staff_manage on public.authenticity_certificates for all to authenticated
using (public.has_permission('store.manage')) with check (public.has_permission('store.manage'));
create policy content_staff_manage on public.media_content for all to authenticated
using (public.has_permission('content.manage')) with check (public.has_permission('content.manage'));
create policy events_staff_manage on public.campus_events for all to authenticated
using (public.has_permission('campus.manage')) with check (public.has_permission('campus.manage'));
create policy internships_staff_manage on public.internship_opportunities for all to authenticated
using (public.has_permission('campus.manage')) with check (public.has_permission('campus.manage'));
create policy partners_staff_manage on public.partners for all to authenticated
using (public.has_permission('partners.manage')) with check (public.has_permission('partners.manage'));
create policy offers_staff_manage on public.offers for all to authenticated
using (public.has_permission('partners.manage')) with check (public.has_permission('partners.manage'));
create policy loyalty_rules_staff_manage on public.loyalty_rules for all to authenticated
using (public.has_permission('loyalty.manage')) with check (public.has_permission('loyalty.manage'));

-- The client cannot directly mutate points, roles, payments, check-ins, admin records, or order state.
revoke insert, update, delete on public.points_wallets, public.points_transactions, public.user_roles,
  public.role_permissions, public.permissions, public.roles, public.stadium_checkins, public.checkin_sessions,
  public.payments, public.audit_logs from anon, authenticated;
revoke update, delete on public.memberships, public.membership_cards from anon, authenticated;
revoke update, delete on public.reward_redemptions from anon, authenticated;
revoke insert, update, delete on public.orders, public.order_items from anon, authenticated;
revoke insert, update, delete on public.coupons from anon, authenticated;

commit;

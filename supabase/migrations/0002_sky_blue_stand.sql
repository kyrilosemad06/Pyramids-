-- The Sky Blue Stand: campaigns, moderated ideas, votes, results and auditable points.
begin;

insert into public.permissions(code,description) values
 ('sky_blue.manage','Create and publish Sky Blue Stand campaigns and options'),
 ('sky_blue.moderate','Review submissions, moderate content, and select approved ideas')
on conflict (code) do nothing;

create table if not exists public.sky_blue_campaigns (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('tifo','chant','kids_area','fan_zone','match_idea','third_kit')),
  title_en text not null,
  title_ar text not null,
  description_en text not null default '',
  description_ar text not null default '',
  match_id uuid references public.matches(id) on delete set null,
  status text not null default 'draft' check (status in ('draft','scheduled','open','closed','under_review','winner_selected','approved','implemented','cancelled')),
  opens_at timestamptz,
  closes_at timestamptz,
  results_visible_during_voting boolean not null default false,
  winner_option_id uuid,
  winner_submission_id uuid,
  approved_for_implementation boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (closes_at is null or opens_at is null or closes_at > opens_at),
  check (winner_option_id is null or winner_submission_id is null)
);
create index if not exists sky_blue_campaigns_status_time_idx on public.sky_blue_campaigns(status,opens_at,closes_at);
create index if not exists sky_blue_campaigns_match_idx on public.sky_blue_campaigns(match_id) where match_id is not null;

create table if not exists public.sky_blue_campaign_options (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.sky_blue_campaigns(id) on delete cascade,
  title_en text not null,
  title_ar text not null default '',
  description_en text not null default '',
  description_ar text not null default '',
  image_path text,
  sort_order smallint not null default 0,
  created_at timestamptz not null default now(),
  unique(campaign_id,sort_order),
  unique(campaign_id,id)
);

create table if not exists public.sky_blue_submissions (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.sky_blue_campaigns(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null default '',
  title text not null check (char_length(title) between 3 and 160),
  body text not null check (char_length(body) between 3 and 5000),
  media_path text,
  rights_confirmed boolean not null default false,
  status text not null default 'submitted' check (status in ('submitted','under_review','needs_edits','approved','shortlisted','selected','in_development','implemented','rejected','hidden')),
  creator_display_name text,
  implementation_update text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(campaign_id,id),
  check (campaign_id is not null)
);
create index if not exists sky_blue_submissions_campaign_status_idx on public.sky_blue_submissions(campaign_id,status,created_at desc);
create index if not exists sky_blue_submissions_user_idx on public.sky_blue_submissions(user_id,created_at desc);

create table if not exists public.sky_blue_votes (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.sky_blue_campaigns(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  option_id uuid,
  submission_id uuid,
  created_at timestamptz not null default now(),
  unique(campaign_id,user_id),
  foreign key(campaign_id,option_id) references public.sky_blue_campaign_options(campaign_id,id),
  foreign key(campaign_id,submission_id) references public.sky_blue_submissions(campaign_id,id),
  check ((option_id is not null and submission_id is null) or (option_id is null and submission_id is not null))
);
create index if not exists sky_blue_votes_option_idx on public.sky_blue_votes(campaign_id,option_id) where option_id is not null;
create index if not exists sky_blue_votes_submission_idx on public.sky_blue_votes(campaign_id,submission_id) where submission_id is not null;

create table if not exists public.sky_blue_idea_status_history (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.sky_blue_submissions(id) on delete cascade,
  old_status text,
  new_status text not null,
  actor_id uuid references auth.users(id) on delete set null,
  note text,
  created_at timestamptz not null default now()
);
create table if not exists public.sky_blue_featured_ideas (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.sky_blue_campaigns(id) on delete cascade,
  submission_id uuid not null references public.sky_blue_submissions(id) on delete cascade,
  featured_by uuid references auth.users(id) on delete set null,
  featured_at timestamptz not null default now(),
  unique(campaign_id,submission_id)
);
create table if not exists public.sky_blue_moderation_reports (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.sky_blue_submissions(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reason text not null check (char_length(reason) between 3 and 1000),
  status text not null default 'open' check(status in ('open','reviewing','resolved','dismissed')),
  reviewed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique(submission_id,reporter_id)
);
create table if not exists public.sky_blue_campaign_participants (
  campaign_id uuid not null references public.sky_blue_campaigns(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  first_participated_at timestamptz not null default now(),
  primary key(campaign_id,user_id)
);
create table if not exists public.sky_blue_points_rules (
  id uuid primary key default gen_random_uuid(),
  activity text not null unique check(activity in ('vote','approved_idea','approved_chant','approved_audio_chant','shortlisted_idea','selected_idea','special_kit_winner')),
  points integer not null check(points > 0),
  campaign_limit integer check(campaign_limit is null or campaign_limit > 0),
  active boolean not null default false,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

-- Private uploads are scoped to a user-owned first path segment. Staff access uses the same permissions as review.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
 ('sky-blue-audio','sky-blue-audio',false,10485760,array['audio/mpeg','audio/wav','audio/x-wav','audio/mp4','audio/aac']),
 ('sky-blue-media','sky-blue-media',false,8388608,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
create policy sky_blue_upload_own on storage.objects for insert to authenticated
with check (bucket_id in ('sky-blue-audio','sky-blue-media') and (storage.foldername(name))[1]=auth.uid()::text);
create policy sky_blue_read_own_or_moderator on storage.objects for select to authenticated
using (bucket_id in ('sky-blue-audio','sky-blue-media') and ((storage.foldername(name))[1]=auth.uid()::text or public.has_permission('sky_blue.moderate')));
create policy sky_blue_update_own on storage.objects for update to authenticated
using (bucket_id in ('sky-blue-audio','sky-blue-media') and (storage.foldername(name))[1]=auth.uid()::text)
with check (bucket_id in ('sky-blue-audio','sky-blue-media') and (storage.foldername(name))[1]=auth.uid()::text);
create policy sky_blue_delete_own_or_moderator on storage.objects for delete to authenticated
using (bucket_id in ('sky-blue-audio','sky-blue-media') and ((storage.foldername(name))[1]=auth.uid()::text or public.has_permission('sky_blue.moderate')));

alter table public.sky_blue_campaigns enable row level security;
alter table public.sky_blue_campaign_options enable row level security;
alter table public.sky_blue_submissions enable row level security;
alter table public.sky_blue_votes enable row level security;
alter table public.sky_blue_idea_status_history enable row level security;
alter table public.sky_blue_featured_ideas enable row level security;
alter table public.sky_blue_moderation_reports enable row level security;
alter table public.sky_blue_campaign_participants enable row level security;
alter table public.sky_blue_points_rules enable row level security;

create policy sky_campaigns_public_read on public.sky_blue_campaigns for select to anon,authenticated
using (status <> 'draft' or public.has_permission('sky_blue.manage'));
create policy sky_campaigns_staff_manage on public.sky_blue_campaigns for all to authenticated
using (public.has_permission('sky_blue.manage')) with check (public.has_permission('sky_blue.manage'));
create policy sky_options_public_read on public.sky_blue_campaign_options for select to anon,authenticated
using (exists(select 1 from public.sky_blue_campaigns c where c.id=campaign_id and c.status <> 'draft') or public.has_permission('sky_blue.manage'));
create policy sky_options_staff_manage on public.sky_blue_campaign_options for all to authenticated
using (public.has_permission('sky_blue.manage')) with check (public.has_permission('sky_blue.manage'));
create policy sky_submissions_visible_read on public.sky_blue_submissions for select to anon,authenticated
using (user_id=auth.uid() or (status in ('approved','shortlisted','selected','in_development','implemented') and exists(select 1 from public.sky_blue_campaigns c where c.id=campaign_id and c.status <> 'draft')) or public.has_permission('sky_blue.moderate'));
create policy sky_submissions_create_self on public.sky_blue_submissions for insert to authenticated
with check (user_id=auth.uid() and status='submitted');
create policy sky_submissions_staff_update on public.sky_blue_submissions for update to authenticated
using (public.has_permission('sky_blue.moderate')) with check (public.has_permission('sky_blue.moderate'));
create policy sky_votes_read_self_or_staff on public.sky_blue_votes for select to authenticated
using(user_id=auth.uid() or public.has_permission('sky_blue.manage'));
create policy sky_status_history_read_public_or_owner on public.sky_blue_idea_status_history for select to authenticated
using(exists(select 1 from public.sky_blue_submissions s where s.id=submission_id and (s.user_id=auth.uid() or s.status in ('approved','shortlisted','selected','in_development','implemented'))) or public.has_permission('sky_blue.moderate'));
create policy sky_status_history_staff_manage on public.sky_blue_idea_status_history for all to authenticated
using(public.has_permission('sky_blue.moderate')) with check(public.has_permission('sky_blue.moderate'));
create policy sky_featured_public_read on public.sky_blue_featured_ideas for select to anon,authenticated using(true);
create policy sky_featured_staff_manage on public.sky_blue_featured_ideas for all to authenticated
using(public.has_permission('sky_blue.moderate')) with check(public.has_permission('sky_blue.moderate'));
create policy sky_reports_reporter_or_staff on public.sky_blue_moderation_reports for select to authenticated
using(reporter_id=auth.uid() or public.has_permission('sky_blue.moderate'));
create policy sky_reports_create_self on public.sky_blue_moderation_reports for insert to authenticated with check(reporter_id=auth.uid());
create policy sky_reports_staff_update on public.sky_blue_moderation_reports for update to authenticated
using(public.has_permission('sky_blue.moderate')) with check(public.has_permission('sky_blue.moderate'));
create policy sky_participants_self_or_staff on public.sky_blue_campaign_participants for select to authenticated
using(user_id=auth.uid() or public.has_permission('sky_blue.manage'));
create policy sky_points_rules_staff on public.sky_blue_points_rules for all to authenticated
using(public.has_permission('sky_blue.manage')) with check(public.has_permission('sky_blue.manage'));

create or replace function public.validate_sky_blue_publish()
returns trigger language plpgsql set search_path = '' as $$
declare option_count integer;
begin
  if new.status='open' and (tg_op='INSERT' or old.status is distinct from new.status) then
    select count(*) into option_count from public.sky_blue_campaign_options where campaign_id=new.id;
    if new.type='tifo' and option_count<>3 then raise exception 'tifo_campaign_requires_exactly_three_options' using errcode='23514'; end if;
    if new.type='third_kit' and option_count<2 then raise exception 'third_kit_campaign_requires_at_least_two_options' using errcode='23514'; end if;
    if new.opens_at is null or new.closes_at is null then raise exception 'campaign_open_and_close_dates_required' using errcode='23514'; end if;
  end if;
  return new;
end;
$$;
drop trigger if exists sky_blue_validate_publish on public.sky_blue_campaigns;
create trigger sky_blue_validate_publish before insert or update of status on public.sky_blue_campaigns
for each row execute function public.validate_sky_blue_publish();

-- Any points created by this function are tied to a configured rule and unique activity reference.
create or replace function public.award_sky_blue_points(p_user_id uuid,p_activity text,p_reference_id uuid,p_idempotency_key text)
returns void language plpgsql security definer set search_path = '' as $$
declare rule_row public.sky_blue_points_rules%rowtype;
begin
  select * into rule_row from public.sky_blue_points_rules where activity=p_activity and active for update;
  if not found then return; end if;
  if exists(select 1 from public.points_transactions where user_id=p_user_id and idempotency_key=p_idempotency_key) then return; end if;
  insert into public.points_wallets(user_id) values(p_user_id) on conflict(user_id) do nothing;
  update public.points_wallets set balance=balance+rule_row.points,lifetime_earned=lifetime_earned+rule_row.points,updated_at=now()
    where user_id=p_user_id;
  insert into public.points_transactions(user_id,amount,kind,reason_code,reference_id,idempotency_key)
    values(p_user_id,rule_row.points,'earn','sky_blue_'||p_activity,p_reference_id,p_idempotency_key);
end;
$$;
revoke all on function public.award_sky_blue_points(uuid,text,uuid,text) from public,anon,authenticated;

create or replace function public.cast_sky_blue_vote(p_campaign_id uuid,p_option_id uuid default null,p_submission_id uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare uid uuid:=auth.uid(); c public.sky_blue_campaigns%rowtype; vote_id uuid;
begin
  if uid is null then raise exception 'authentication_required' using errcode='28000'; end if;
  if (p_option_id is null) = (p_submission_id is null) then raise exception 'choose_exactly_one_target' using errcode='22023'; end if;
  select * into c from public.sky_blue_campaigns where id=p_campaign_id for update;
  if not found or c.status<>'open' or (c.opens_at is not null and c.opens_at>now()) or (c.closes_at is not null and c.closes_at<=now()) then
    raise exception 'campaign_not_open' using errcode='P0001';
  end if;
  if p_option_id is not null and not exists(select 1 from public.sky_blue_campaign_options where id=p_option_id and campaign_id=p_campaign_id) then
    raise exception 'option_not_in_campaign' using errcode='22023';
  end if;
  if p_submission_id is not null and not exists(select 1 from public.sky_blue_submissions where id=p_submission_id and campaign_id=p_campaign_id and status in ('approved','shortlisted')) then
    raise exception 'submission_not_votable' using errcode='22023';
  end if;
  select id into vote_id from public.sky_blue_votes where campaign_id=p_campaign_id and user_id=uid;
  if found then return vote_id; end if;
  insert into public.sky_blue_campaign_participants(campaign_id,user_id) values(p_campaign_id,uid) on conflict do nothing;
  insert into public.sky_blue_votes(campaign_id,user_id,option_id,submission_id) values(p_campaign_id,uid,p_option_id,p_submission_id) returning id into vote_id;
  perform public.award_sky_blue_points(uid,'vote',vote_id,'sky-vote:'||vote_id::text);
  insert into public.notifications(user_id,kind,title,body) values(uid,'sky_blue_vote','Vote recorded','Your vote has been recorded.');
  return vote_id;
end;
$$;
revoke all on function public.cast_sky_blue_vote(uuid,uuid,uuid) from public,anon;
grant execute on function public.cast_sky_blue_vote(uuid,uuid,uuid) to authenticated;

create or replace function public.sky_blue_campaign_results(p_campaign_id uuid)
returns table(target_id uuid,vote_count bigint,share numeric)
language sql stable security definer set search_path = '' as $$
  with c as (select status,results_visible_during_voting from public.sky_blue_campaigns where id=p_campaign_id),
  counts as (
    select coalesce(v.option_id,v.submission_id) as id,count(*) as n
    from public.sky_blue_votes v cross join c
    where v.campaign_id=p_campaign_id and (c.status<>'open' or c.results_visible_during_voting)
    group by coalesce(v.option_id,v.submission_id)
  ), total as (select coalesce(sum(n),0) as n from counts)
  select counts.id,counts.n,case when total.n=0 then 0 else round(counts.n*100.0/total.n,1) end
  from counts cross join total;
$$;
revoke all on function public.sky_blue_campaign_results(uuid) from public;
grant execute on function public.sky_blue_campaign_results(uuid) to anon,authenticated;

create or replace function public.log_sky_blue_status_change()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if old.status is distinct from new.status then
    insert into public.sky_blue_idea_status_history(submission_id,old_status,new_status,actor_id,note)
    values(new.id,old.status,new.status,auth.uid(),new.implementation_update);
    insert into public.audit_logs(actor_id,action,entity_type,entity_id,reason,metadata)
    values(auth.uid(),'sky_blue.status_changed','sky_blue_submission',new.id,new.implementation_update,
      jsonb_build_object('old_status',old.status,'new_status',new.status));
    insert into public.notifications(user_id,kind,title,body)
    values(new.user_id,'sky_blue_update','Sky Blue Stand update','Your community submission status has changed.');
    if new.status='approved' and old.status<>'approved' then
      if exists(select 1 from public.sky_blue_campaigns c where c.id=new.campaign_id and c.type='chant') then
        perform public.award_sky_blue_points(new.user_id,case when new.media_path is null then 'approved_chant' else 'approved_audio_chant' end,new.id,'sky-approval:'||new.id::text);
      else
        perform public.award_sky_blue_points(new.user_id,'approved_idea',new.id,'sky-approval:'||new.id::text);
      end if;
    elsif new.status='shortlisted' and old.status<>'shortlisted' then
      perform public.award_sky_blue_points(new.user_id,'shortlisted_idea',new.id,'sky-shortlist:'||new.id::text);
    elsif new.status='selected' and old.status<>'selected' then
      perform public.award_sky_blue_points(new.user_id,'selected_idea',new.id,'sky-selected:'||new.id::text);
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists sky_blue_status_change on public.sky_blue_submissions;
create trigger sky_blue_status_change after update of status on public.sky_blue_submissions
for each row execute function public.log_sky_blue_status_change();

-- Clients submit ideas only through their own authenticated row; campaign dates/type/consent are checked here.
create or replace function public.submit_sky_blue_idea(p_campaign_id uuid,p_category text,p_title text,p_body text,p_media_path text,p_rights_confirmed boolean)
returns uuid language plpgsql security definer set search_path = '' as $$
declare uid uuid:=auth.uid(); c public.sky_blue_campaigns%rowtype; new_id uuid;
begin
  if uid is null then raise exception 'authentication_required' using errcode='28000'; end if;
  if not p_rights_confirmed then raise exception 'originality_confirmation_required' using errcode='22023'; end if;
  if p_media_path is not null and split_part(p_media_path,'/',1)<>uid::text then raise exception 'invalid_media_path' using errcode='22023'; end if;
  select * into c from public.sky_blue_campaigns where id=p_campaign_id;
  if not found or c.status<>'open' or c.type not in ('chant','kids_area','fan_zone','match_idea') or (c.opens_at is not null and c.opens_at>now()) or (c.closes_at is not null and c.closes_at<=now()) then
    raise exception 'campaign_not_accepting_ideas' using errcode='P0001';
  end if;
  insert into public.sky_blue_submissions(campaign_id,user_id,category,title,body,media_path,rights_confirmed)
  values(p_campaign_id,uid,left(coalesce(p_category,''),80),p_title,p_body,p_media_path,p_rights_confirmed) returning id into new_id;
  insert into public.sky_blue_campaign_participants(campaign_id,user_id) values(p_campaign_id,uid) on conflict do nothing;
  return new_id;
end;
$$;
revoke all on function public.submit_sky_blue_idea(uuid,text,text,text,text,boolean) from public,anon;
grant execute on function public.submit_sky_blue_idea(uuid,text,text,text,text,boolean) to authenticated;

-- Do not permit direct client writes to vote/point results or administrative campaign state.
revoke insert,update,delete on public.sky_blue_votes,public.sky_blue_campaign_participants,public.sky_blue_idea_status_history from anon,authenticated;

commit;

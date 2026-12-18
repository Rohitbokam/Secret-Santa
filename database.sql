-- Run once in the SQL editor of a new Supabase project.
-- Only santa_progress and the two checked RPCs are exposed to browsers.
begin;
create extension if not exists pgcrypto with schema extensions;
create schema santa_private;
revoke all on schema santa_private from public, anon, authenticated;

create table santa_private.members (
  id integer primary key check (id between 1 and 6),
  name text not null unique,
  pin_hash text
);
insert into santa_private.members(id,name) values
 (1,'Radha'),(2,'Geetha'),(3,'Bhama'),(4,'Krishna'),(5,'Ashok'),(6,'Ram');

create table santa_private.event (
  id integer primary key check (id=1),
  admin_hash text
);
insert into santa_private.event(id) values(1);

create table santa_private.assignments (
  giver integer primary key references santa_private.members(id),
  recipient integer not null unique references santa_private.members(id),
  drawn_at timestamptz,
  check (giver <> recipient)
);
create table santa_private.attempts (
  identity text primary key,
  failures integer not null default 0,
  locked_until timestamptz
);
alter table santa_private.members enable row level security;
alter table santa_private.event enable row level security;
alter table santa_private.assignments enable row level security;
alter table santa_private.attempts enable row level security;
revoke all on all tables in schema santa_private from public,anon,authenticated;

create table public.santa_progress (
  id integer primary key check (id=1),
  completed integer not null check(completed between 0 and 6),
  generation integer not null default 1
);
insert into public.santa_progress(id,completed) values(1,0);
alter table public.santa_progress enable row level security;
revoke all on public.santa_progress from public,anon,authenticated;
grant select on public.santa_progress to anon,authenticated;
create policy "Only aggregate progress is public" on public.santa_progress
 for select to anon,authenticated using (true);
alter publication supabase_realtime add table public.santa_progress;

-- Shuffle using cryptographically generated UUIDs; reject any permutation
-- containing a fixed point. Every accepted permutation is a derangement.
create function santa_private.make_draw() returns void
language plpgsql set search_path='' as $$
declare picks integer[];
begin
  if exists(select 1 from santa_private.assignments) then
    return;
  end if;
  loop
    select array_agg(id order by pg_catalog.gen_random_uuid()) into picks
      from santa_private.members;
    exit when not exists(select 1 from unnest(picks) with ordinality t(id,pos) where t.id=t.pos);
  end loop;
  insert into santa_private.assignments(giver,recipient)
    select pos::integer,id from unnest(picks) with ordinality t(id,pos);
end $$;

-- Called under the event row lock. Failed checks return normally so their
-- rate-limit counters are committed rather than rolled back by an exception.
create function santa_private.check_secret(p_identity text,p_secret text,p_hash text)
returns boolean language plpgsql set search_path='' as $$
declare a santa_private.attempts%rowtype;
begin
  insert into santa_private.attempts(identity) values(p_identity) on conflict do nothing;
  select * into a from santa_private.attempts where identity=p_identity for update;
  if a.locked_until > clock_timestamp() then return false; end if;
  if a.locked_until is not null then
    update santa_private.attempts set failures=0,locked_until=null where identity=p_identity;
    a.failures:=0;
  end if;
  if p_hash is not null and p_secret is not null and octet_length(p_secret) between 1 and 72
     and extensions.crypt(p_secret,p_hash)=p_hash then
    update santa_private.attempts set failures=0,locked_until=null where identity=p_identity;
    return true;
  end if;
  update santa_private.attempts set failures=a.failures+1,
   locked_until=case when a.failures+1>=5 then clock_timestamp()+interval '10 minutes' else null end
   where identity=p_identity;
  return false;
end $$;

create function public.santa_participate(p_name text,p_pin text,p_spin boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare m santa_private.members%rowtype; a santa_private.assignments%rowtype;
 options text[]; target text; n integer;
begin
  perform 1 from santa_private.event where id=1 for update;
  select * into m from santa_private.members where lower(name)=lower(regexp_replace(btrim(coalesce(p_name,'')), '\s+', '', 'g'));
  if m.id is null then
    return jsonb_build_object('ok',false,'error','Please enter a registered participant name.');
  end if;
  if not santa_private.check_secret('member:'||m.id,p_pin,m.pin_hash) then
    return jsonb_build_object('ok',false,'error','Incorrect PIN or temporarily locked. Try again later.');
  end if;
  perform santa_private.make_draw();
  select * into a from santa_private.assignments where giver=m.id;
  select name into target from santa_private.members where id=a.recipient;
  select completed into n from public.santa_progress where id=1;
  if a.drawn_at is not null then
    return jsonb_build_object('ok',true,'name',m.name,'already',true,'recipient',target,'completed',n);
  end if;
  select array_agg(p.name order by p.id) into options from santa_private.members p
    where p.id<>m.id and not exists(select 1 from santa_private.assignments x
      where x.recipient=p.id and x.drawn_at is not null);
  if coalesce(p_spin,false) then
    update santa_private.assignments set drawn_at=clock_timestamp() where giver=m.id and drawn_at is null;
    update public.santa_progress set completed=completed+1 where id=1 returning completed into n;
    return jsonb_build_object('ok',true,'name',m.name,'already',false,'recipient',target,'options',options,'completed',n);
  end if;
  return jsonb_build_object('ok',true,'name',m.name,'already',false,'options',options,'completed',n);
end $$;

-- An administrator can generate new private access codes without seeing pairings.
create function santa_private.new_pin(p_member integer) returns text
language plpgsql set search_path='' as $$
declare candidate text;
begin
  loop
    candidate:=encode(extensions.gen_random_bytes(8),'hex');
    exit when not exists(select 1 from santa_private.members where pin_hash is not null
      and extensions.crypt(candidate,pin_hash)=pin_hash);
  end loop;
  update santa_private.members set pin_hash=extensions.crypt(candidate,extensions.gen_salt('bf',10)) where id=p_member;
  delete from santa_private.attempts where identity='member:'||p_member;
  return candidate;
end $$;

create function public.santa_admin(p_password text,p_action text default 'status',p_name text default '',p_confirmation text default '')
returns jsonb language plpgsql security definer set search_path='' as $$
declare h text; m integer; code text; people jsonb; n integer;
begin
  select admin_hash into h from santa_private.event where id=1 for update;
  if not santa_private.check_secret('admin',p_password,h) then
    return jsonb_build_object('ok',false,'error','Invalid password or temporarily locked.');
  end if;
  if p_action='rotate_pin' then
    select id into m from santa_private.members where name=p_name;
    if m is null then return jsonb_build_object('ok',false,'error','Unknown member.'); end if;
    code:=santa_private.new_pin(m);
  elsif p_action='reset' then
    if p_confirmation<>'RESET' or p_confirmation is null then
      return jsonb_build_object('ok',false,'error','Type RESET to confirm a new event.');
    end if;
    delete from santa_private.assignments;
    perform santa_private.make_draw();
    update public.santa_progress set completed=0,generation=generation+1 where id=1;
  elsif p_action<>'status' or p_action is null then
    return jsonb_build_object('ok',false,'error','Unknown action.');
  end if;
  select jsonb_agg(jsonb_build_object('name',p.name,'completed',a.drawn_at is not null,'pin_set',p.pin_hash is not null) order by p.id)
   into people from santa_private.members p left join santa_private.assignments a on a.giver=p.id;
  select completed into n from public.santa_progress where id=1;
  return jsonb_build_object('ok',true,'members',people,'completed',n,'new_pin',code);
end $$;

-- Initial setup is only callable by the database owner, never the web app.
-- The owner runs SELECT * FROM santa_private.bootstrap(); once, copies the
-- generated secrets privately, then closes the SQL result. No secret is in Git.
create function santa_private.bootstrap() returns table(member text,private_code text)
language plpgsql set search_path='' as $$
declare h text; p record; secret text;
begin
  select admin_hash into h from santa_private.event where id=1 for update;
  if h is not null then raise exception 'Already configured'; end if;
  secret:=encode(extensions.gen_random_bytes(24),'hex');
  update santa_private.event set admin_hash=extensions.crypt(secret,extensions.gen_salt('bf',10)) where id=1;
  member:='ADMIN';private_code:=secret;return next;
  for p in select id,name from santa_private.members order by id loop
    member:=p.name;private_code:=santa_private.new_pin(p.id);return next;
  end loop;
  perform santa_private.make_draw();
end $$;
revoke all on all functions in schema santa_private from public,anon,authenticated;
revoke all on function public.santa_participate(text,text,boolean) from public,anon,authenticated;
revoke all on function public.santa_admin(text,text,text,text) from public,anon,authenticated;
grant execute on function public.santa_participate(text,text,boolean) to anon,authenticated;
grant execute on function public.santa_admin(text,text,text,text) to anon,authenticated;
commit;

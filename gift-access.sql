-- Run after database.sql and name-only.sql. Existing completed gifts remain closed.
begin;
alter table santa_private.assignments add column if not exists device_hash text;
create or replace function public.santa_gift(p_name text,p_device text,p_open boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare m santa_private.members%rowtype; a santa_private.assignments%rowtype; dev_hash text; target text; n integer;
begin
  if p_device is null or p_device !~ '^[0-9a-f]{64}$' then return jsonb_build_object('ok',false,'error','Please use a supported browser.'); end if;
  dev_hash:=encode(extensions.digest(p_device,'sha256'),'hex');
  perform 1 from santa_private.event where id=1 for update;
  select * into m from santa_private.members where lower(name)=lower(btrim(coalesce(p_name,'')));
  if m.id is null then return jsonb_build_object('ok',false,'error','Please enter a registered participant name.'); end if;
  perform santa_private.make_draw();
  select * into a from santa_private.assignments where giver=m.id;
  select completed into n from public.santa_progress where id=1;
  if a.drawn_at is not null then
    if a.device_hash is not null and a.device_hash=dev_hash then
      select name into target from santa_private.members where id=a.recipient;
      return jsonb_build_object('ok',true,'name',m.name,'opened',true,'already',true,'owner',true,'recipient',target,'completed',n);
    end if;
    return jsonb_build_object('ok',true,'name',m.name,'opened',true,'already',true,'owner',false,'completed',n);
  end if;
  if coalesce(p_open,false) then
    update santa_private.assignments set drawn_at=clock_timestamp(),device_hash=dev_hash where giver=m.id and drawn_at is null;
    update public.santa_progress set completed=completed+1 where id=1 returning completed into n;
    select name into target from santa_private.members where id=a.recipient;
    return jsonb_build_object('ok',true,'name',m.name,'opened',true,'already',false,'owner',true,'recipient',target,'completed',n);
  end if;
  return jsonb_build_object('ok',true,'name',m.name,'opened',false,'already',false,'owner',false,'completed',n);
end $$;
revoke all on function public.santa_gift(text,text,boolean) from public,anon,authenticated;
grant execute on function public.santa_gift(text,text,boolean) to anon,authenticated;
revoke execute on function public.santa_draw(text,boolean) from public,anon,authenticated;
revoke execute on function public.santa_participate(text,text,boolean) from public,anon,authenticated;
create or replace function public.santa_admin_matches(p_password text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare h text; people jsonb; n integer;
begin
  select admin_hash into h from santa_private.event where id=1 for update;
  if not santa_private.check_secret('admin',p_password,h) then return jsonb_build_object('ok',false,'error','Invalid password or temporarily locked.'); end if;
  select jsonb_agg(jsonb_build_object('name',m.name,'completed',a.drawn_at is not null,'recipient',case when a.drawn_at is not null then target.name else null end) order by m.id) into people
    from santa_private.members m left join santa_private.assignments a on a.giver=m.id left join santa_private.members target on target.id=a.recipient;
  select completed into n from public.santa_progress where id=1;
  return jsonb_build_object('ok',true,'members',people,'completed',n);
end $$;
revoke all on function public.santa_admin_matches(text) from public,anon,authenticated;
grant execute on function public.santa_admin_matches(text) to anon,authenticated;
commit;

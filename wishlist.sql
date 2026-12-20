-- Apply after the existing name-only, device-bound draw is installed.
-- Adds wish storage without changing any assignment or opening a draw.
begin;
alter table santa_private.assignments
  add column if not exists wishes text[],
  add column if not exists wish_device_hash text;
create unique index if not exists santa_wishes_one_name_per_browser
  on santa_private.assignments(wish_device_hash) where wish_device_hash is not null;

create or replace function public.santa_gift_with_wishes(
  p_name text, p_device text, p_open boolean default false, p_wishes text[] default null, p_generation integer default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  d jsonb; a santa_private.assignments%rowtype; h text; cleaned text[];
begin
  -- Guard against an open tab saving or spinning into a newly reset round.
  perform 1 from santa_private.event where id=1 for update;
  if p_generation is null or not exists(select from public.santa_progress where id=1 and generation=p_generation) then
    return jsonb_build_object('ok',false,'error','The draw has changed. Please refresh to start again.');
  end if;
  -- The current draw RPC validates the device and handles aliases.
  d:=public.santa_gift(p_name,p_device,false);
  if d->'ok' is distinct from 'true'::jsonb
    or d->'device_locked'='true'::jsonb
    or (d->'opened'='true'::jsonb and d->'owner' is distinct from 'true'::jsonb) then
    return d;
  end if;
  h:=encode(extensions.digest(p_device,'sha256'),'hex');
  select aa.* into a
    from santa_private.assignments aa join santa_private.members m on m.id=aa.giver
    where m.name=d->>'name' for update of aa;
  if not found then
    return jsonb_build_object('ok',false,'error','Your draw is unavailable. Please refresh and try again.');
  end if;

  if a.drawn_at is null and a.wish_device_hash is not null and a.wish_device_hash<>h then
    return jsonb_build_object('ok',false,'error','Wishes were already entered on a different browser. Use that browser to spin.');
  end if;

  if exists(select from santa_private.assignments where wish_device_hash=h and giver<>a.giver) then
    return jsonb_build_object('ok',false,'error','This browser already saved wishes for another name.');
  end if;
  if p_wishes is not null and a.wishes is null then
    select array_agg(btrim(w, E' \t\r\n') order by i) into cleaned
      from unnest(p_wishes) with ordinality as x(w,i);
    if array_ndims(p_wishes) is distinct from 1 or cardinality(cleaned) is distinct from 5
      or exists(select from unnest(cleaned) w where w is null or length(w) not between 1 and 100) then
      return jsonb_build_object('ok',false,'error','Enter five wishes, each between 1 and 100 characters.');
    end if;
    update santa_private.assignments set wishes=cleaned,wish_device_hash=h where giver=a.giver;
    a.wishes:=cleaned;
  end if;

  if coalesce(p_open,false) and a.drawn_at is null then
    if a.wishes is null then
      return jsonb_build_object('ok',false,'error','Save five wishes before spinning.');
    end if;
    d:=public.santa_gift(p_name,p_device,true);
  end if;
  return d || jsonb_build_object('wishes_saved',a.wishes is not null);
end $$;

create or replace function public.santa_match_wishes(p_name text,p_device text)
returns jsonb language sql stable security definer set search_path='' as $$
  select coalesce((
    select jsonb_build_object('authorized',true,'wishes',
      case when recipient.drawn_at is null or recipient.device_hash=recipient.wish_device_hash then recipient.wishes end)
    from santa_private.assignments giver
      join santa_private.members m on m.id=giver.giver
      join santa_private.assignments recipient on recipient.giver=giver.recipient
    where p_device ~ '^[0-9a-f]{64}$'
      and giver.drawn_at is not null
      and giver.device_hash=encode(extensions.digest(p_device,'sha256'),'hex')
      and lower(m.name)=lower(btrim(p_name))
  ),'{"authorized":false}'::jsonb);
$$;
revoke all on function public.santa_gift_with_wishes(text,text,boolean,text[],integer) from public,anon,authenticated;
revoke all on function public.santa_match_wishes(text,text) from public,anon,authenticated;
grant execute on function public.santa_gift_with_wishes(text,text,boolean,text[],integer) to anon,authenticated;
grant execute on function public.santa_match_wishes(text,text) to anon,authenticated;
commit;

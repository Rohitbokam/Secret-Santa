-- Name-only mode: no participant authentication. Share only with trusted friends.
begin;
create or replace function public.santa_draw(p_name text,p_spin boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare m santa_private.members%rowtype; a santa_private.assignments%rowtype; options text[]; target text; n integer;
begin
  perform 1 from santa_private.event where id=1 for update;
  select * into m from santa_private.members where lower(name)=lower(btrim(coalesce(p_name,'')));
  if m.id is null then return jsonb_build_object('ok',false,'error','Please enter a registered participant name.'); end if;
  perform santa_private.make_draw();
  select * into a from santa_private.assignments where giver=m.id;
  select name into target from santa_private.members where id=a.recipient;
  select completed into n from public.santa_progress where id=1;
  if a.drawn_at is not null then return jsonb_build_object('ok',true,'name',m.name,'already',true,'recipient',target,'completed',n); end if;
  select array_agg(p.name order by p.id) into options from santa_private.members p where p.id<>m.id and not exists(select 1 from santa_private.assignments x where x.recipient=p.id and x.drawn_at is not null);
  if coalesce(p_spin,false) then
    update santa_private.assignments set drawn_at=clock_timestamp() where giver=m.id and drawn_at is null;
    update public.santa_progress set completed=completed+1 where id=1 returning completed into n;
    return jsonb_build_object('ok',true,'name',m.name,'already',false,'recipient',target,'options',options,'completed',n);
  end if;
  return jsonb_build_object('ok',true,'name',m.name,'already',false,'options',options,'completed',n);
end $$;
revoke all on function public.santa_draw(text,boolean) from public,anon,authenticated;
grant execute on function public.santa_draw(text,boolean) to anon,authenticated;
-- Optional organiser setup, only callable in the owner's SQL editor.
create or replace function santa_private.setup_admin() returns text language plpgsql set search_path='' as $$
declare secret text; h text;
begin
  select admin_hash into h from santa_private.event where id=1 for update;
  if h is not null then raise exception 'Admin already configured'; end if;
  secret:=encode(extensions.gen_random_bytes(24),'hex');
  update santa_private.event set admin_hash=extensions.crypt(secret,extensions.gen_salt('bf',10)) where id=1;
  return secret;
end $$;
revoke all on function santa_private.setup_admin() from public,anon,authenticated;
commit;

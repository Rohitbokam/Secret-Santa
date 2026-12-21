-- Adds the spin-only application entry point without changing existing draws.
begin;
create or replace function public.santa_spin(p_name text, p_device text, p_open boolean, p_generation integer)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
  perform 1 from santa_private.event where id=1 for update;
  if p_generation is null or not exists(
    select 1 from public.santa_progress where id=1 and generation=p_generation
  ) then
    return jsonb_build_object('ok',false,'error','The draw has changed. Please refresh to start again.');
  end if;
  return public.santa_gift(p_name,p_device,p_open);
end $$;
revoke all on function public.santa_spin(text,text,boolean,integer) from public,anon,authenticated;
grant execute on function public.santa_spin(text,text,boolean,integer) to anon,authenticated;
commit;

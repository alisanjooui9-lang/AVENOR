-- AVENOR Motion Studio plan entitlements.
-- This migration enforces animation limits in Postgres and exposes only public plan limits to the storefront renderer.

create or replace function public.avenor_site_motion_limits(p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'plan', case when a.plan_key = 'trial' then 'free' else a.plan_key end,
    'allowed', case
      when a.plan_key in ('trial','free') then jsonb_build_array('none','fade-up','fade-in')
      when a.plan_key = 'pro' then jsonb_build_array('none','fade-up','fade-in','slide-left','slide-right','zoom-in')
      when a.plan_key = 'business' then jsonb_build_array('none','fade-up','fade-in','slide-left','slide-right','zoom-in','float','blur-in','rotate-in','bounce')
      else jsonb_build_array('none','fade-up','fade-in','slide-left','slide-right','zoom-in','float','blur-in','rotate-in','bounce','flip-in')
    end,
    'max_sections', case when a.plan_key in ('trial','free') then 2 when a.plan_key = 'pro' then 8 else 30 end,
    'max_delay', case when a.plan_key in ('trial','free') then 300 when a.plan_key = 'pro' then 800 when a.plan_key = 'business' then 1500 else 3000 end
  )
  from public.sites s
  join public.account_subscriptions a on a.user_id = s.owner_id
  where s.slug = p_slug and s.status = 'published'
    and ((a.status = 'trial' and a.trial_ends_at > now())
      or (a.status = 'active' and (a.current_period_end is null or a.current_period_end > now())))
  limit 1;
$$;

revoke all on function public.avenor_site_motion_limits(text) from public;
grant execute on function public.avenor_site_motion_limits(text) to anon, authenticated;

create or replace function public.avenor_guard_site_motion()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_plan text;
  v_allowed text[];
  v_max_sections integer;
  v_max_delay integer;
  v_animated integer := 0;
  v_section jsonb;
  v_animation text;
  v_delay integer;
begin
  if tg_op = 'UPDATE' and new.site_content is not distinct from old.site_content then return new; end if;

  select case when a.plan_key = 'trial' then 'free' else a.plan_key end into v_plan
  from public.account_subscriptions a
  where a.user_id = new.owner_id
    and ((a.status = 'trial' and a.trial_ends_at > now())
      or (a.status = 'active' and (a.current_period_end is null or a.current_period_end > now())));

  if v_plan is null then raise exception 'اشتراک فعال نیست؛ برای ویرایش افکت‌های سایت ابتدا پلن را فعال کن.'; end if;

  case v_plan
    when 'free' then v_allowed := array['none','fade-up','fade-in']; v_max_sections := 2; v_max_delay := 300;
    when 'pro' then v_allowed := array['none','fade-up','fade-in','slide-left','slide-right','zoom-in']; v_max_sections := 8; v_max_delay := 800;
    when 'business' then v_allowed := array['none','fade-up','fade-in','slide-left','slide-right','zoom-in','float','blur-in','rotate-in','bounce']; v_max_sections := 30; v_max_delay := 1500;
    else v_allowed := array['none','fade-up','fade-in','slide-left','slide-right','zoom-in','float','blur-in','rotate-in','bounce','flip-in']; v_max_sections := 30; v_max_delay := 3000;
  end case;

  if new.site_content ? 'sections' and jsonb_typeof(new.site_content->'sections') <> 'array' then
    raise exception 'ساختار بخش‌های سایت معتبر نیست.';
  end if;

  if jsonb_array_length(coalesce(new.site_content->'sections', '[]'::jsonb)) > 30 then
    raise exception 'حداکثر ۳۰ بخش در هر صفحه مجاز است.';
  end if;

  for v_section in select value from jsonb_array_elements(coalesce(new.site_content->'sections', '[]'::jsonb)) loop
    v_animation := coalesce(v_section->>'animation', 'none');
    if not (v_animation = any(v_allowed)) then raise exception 'افکت انتخاب‌شده در پلن فعلی در دسترس نیست.'; end if;
    if v_animation <> 'none' then v_animated := v_animated + 1; end if;
    if coalesce(v_section->>'animationDelay','') ~ '^[0-9]+$' then v_delay := (v_section->>'animationDelay')::integer; else v_delay := 0; end if;
    if v_delay > v_max_delay then raise exception 'تأخیر افکت از محدودیت پلن فعلی بیشتر است.'; end if;
  end loop;

  if v_animated > v_max_sections then raise exception 'تعداد بخش‌های متحرک از محدودیت پلن فعلی بیشتر است.'; end if;
  return new;
end;
$$;

drop trigger if exists avenor_site_motion_plan_guard on public.sites;
create trigger avenor_site_motion_plan_guard
before insert or update of site_content on public.sites
for each row execute function public.avenor_guard_site_motion();

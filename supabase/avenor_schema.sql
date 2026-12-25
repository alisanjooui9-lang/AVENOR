-- AVENOR multi-tenant website builder schema
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at timestamptz not null default now()
);

create table if not exists public.sites (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  slug text not null unique,
  tagline text not null default '',
  template text not null default 'noir'
    check (template in ('noir','pop','organic','grid','atlas','future','table','frame')),
  status text not null default 'draft' check (status in ('draft','published')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sites_slug_format check (slug ~ '^[a-z0-9][a-z0-9-]{2,39}$')
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null references public.sites(id) on delete cascade,
  name text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  unique(site_id, name)
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null references public.sites(id) on delete cascade,
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  description text not null default '',
  image_url text not null default '',
  price numeric(14,2) not null default 0 check (price >= 0),
  discount_percent integer not null default 0 check (discount_percent between 0 and 90),
  stock integer not null default 0 check (stock >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  site_id uuid not null references public.sites(id) on delete cascade,
  customer_name text not null,
  customer_email text not null default '',
  customer_phone text not null default '',
  status text not null default 'new' check (status in ('new','processing','completed','cancelled')),
  total numeric(14,2) not null default 0 check (total >= 0),
  note text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(14,2) not null check (unit_price >= 0)
);

create index if not exists sites_owner_idx on public.sites(owner_id);
create index if not exists sites_slug_published_idx on public.sites(slug, status);
create index if not exists categories_site_idx on public.categories(site_id);
create index if not exists products_site_idx on public.products(site_id, is_active);
create index if not exists orders_site_idx on public.orders(site_id, created_at desc);

alter table public.profiles enable row level security;
alter table public.sites enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "profile owner reads" on public.profiles;
create policy "profile owner reads" on public.profiles for select to authenticated using ((select auth.uid()) = id);
drop policy if exists "profile owner inserts" on public.profiles;
create policy "profile owner inserts" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
drop policy if exists "profile owner updates" on public.profiles;
create policy "profile owner updates" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

drop policy if exists "owners manage their sites" on public.sites;
create policy "owners manage their sites" on public.sites for all to authenticated
using ((select auth.uid()) = owner_id) with check ((select auth.uid()) = owner_id);
drop policy if exists "public reads published sites" on public.sites;
create policy "public reads published sites" on public.sites for select to anon, authenticated using (status = 'published');

drop policy if exists "owners manage categories" on public.categories;
create policy "owners manage categories" on public.categories for all to authenticated
using (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())))
with check (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())));
drop policy if exists "public reads published categories" on public.categories;
create policy "public reads published categories" on public.categories for select to anon, authenticated
using (exists (select 1 from public.sites s where s.id = site_id and s.status = 'published'));

drop policy if exists "owners manage products" on public.products;
create policy "owners manage products" on public.products for all to authenticated
using (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())))
with check (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())));
drop policy if exists "public reads active products" on public.products;
create policy "public reads active products" on public.products for select to anon, authenticated
using (is_active and exists (select 1 from public.sites s where s.id = site_id and s.status = 'published'));

-- Orders are visible to the store owner only. Public checkout is intentionally not enabled yet.
drop policy if exists "owners read orders" on public.orders;
create policy "owners read orders" on public.orders for select to authenticated
using (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())));
drop policy if exists "owners update orders" on public.orders;
create policy "owners update orders" on public.orders for update to authenticated
using (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())))
with check (exists (select 1 from public.sites s where s.id = site_id and s.owner_id = (select auth.uid())));
drop policy if exists "owners read order items" on public.order_items;
create policy "owners read order items" on public.order_items for select to authenticated
using (exists (select 1 from public.orders o join public.sites s on s.id = o.site_id where o.id = order_id and s.owner_id = (select auth.uid())));

grant select, insert, update, delete on public.sites, public.categories, public.products to authenticated;
grant select, update on public.orders to authenticated;
grant select on public.order_items to authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.sites, public.categories, public.products to anon;

-- Create a profile for each new account. No user-editable metadata is used for authorization.
create or replace function public.avenor_handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', ''));
  return new;
end;
$$;
revoke all on function public.avenor_handle_new_user() from public, anon, authenticated;
drop trigger if exists avenor_on_auth_user_created on auth.users;
create trigger avenor_on_auth_user_created after insert on auth.users
for each row execute procedure public.avenor_handle_new_user();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avenor-products','avenor-products',true,5242880,array['image/jpeg','image/png','image/webp','image/avif'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
allowed_mime_types = array['image/jpeg','image/png','image/webp','image/avif'];

drop policy if exists "public reads product images" on storage.objects;
create policy "public reads product images" on storage.objects for select to anon, authenticated
using (bucket_id = 'avenor-products');
drop policy if exists "users upload into own folder" on storage.objects;
create policy "users upload into own folder" on storage.objects for insert to authenticated
with check (bucket_id = 'avenor-products' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "users update own product images" on storage.objects;
create policy "users update own product images" on storage.objects for update to authenticated
using (bucket_id = 'avenor-products' and (storage.foldername(name))[1] = (select auth.uid())::text)
with check (bucket_id = 'avenor-products' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "users delete own product images" on storage.objects;
create policy "users delete own product images" on storage.objects for delete to authenticated
using (bucket_id = 'avenor-products' and (storage.foldername(name))[1] = (select auth.uid())::text);


-- AVENOR checkout hardening: reject duplicate product lines and invalid quantities
create or replace function public.avenor_create_order(
  p_slug text,
  p_customer_name text,
  p_customer_email text default '',
  p_customer_phone text default '',
  p_note text default '',
  p_items jsonb default '[]'::jsonb
) returns jsonb
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  v_site_id uuid;
  v_order_id uuid;
  v_item jsonb;
  v_product public.products%rowtype;
  v_qty integer;
  v_unit numeric(14,2);
  v_total numeric(14,2) := 0;
  v_count integer := 0;
  v_seen uuid[] := array[]::uuid[];
  v_product_id uuid;
begin
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{2,39}$' then raise exception 'شناسه فروشگاه معتبر نیست.'; end if;
  if length(trim(coalesce(p_customer_name,''))) < 2 or length(trim(coalesce(p_customer_name,''))) > 120 then raise exception 'نام مشتری باید بین ۲ تا ۱۲۰ نویسه باشد.'; end if;
  if length(coalesce(p_customer_phone,'')) > 40 or length(coalesce(p_customer_email,'')) > 254 or length(coalesce(p_note,'')) > 1000 then raise exception 'اطلاعات سفارش بیش از حد طولانی است.'; end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) < 1 or jsonb_array_length(p_items) > 30 then raise exception 'سبد خرید خالی یا بیش از حد بزرگ است.'; end if;
  select id into v_site_id from public.sites where slug=p_slug and status='published' limit 1;
  if v_site_id is null then raise exception 'فروشگاه منتشرشده پیدا نشد.'; end if;
  for v_item in select value from jsonb_array_elements(p_items) loop
    if coalesce(v_item->>'id','') !~* '^[0-9a-f-]{36}$' then raise exception 'شناسه محصول معتبر نیست.'; end if;
    v_product_id := (v_item->>'id')::uuid;
    if v_product_id = any(v_seen) then raise exception 'محصول تکراری در سبد خرید وجود دارد.'; end if;
    v_seen := array_append(v_seen,v_product_id);
    v_qty := coalesce((v_item->>'quantity')::integer,0);
    if v_qty < 1 or v_qty > 99 then raise exception 'تعداد محصول باید بین ۱ تا ۹۹ باشد.'; end if;
    select p.* into v_product from public.products p where p.id=v_product_id and p.site_id=v_site_id and p.is_active=true for update;
    if not found then raise exception 'یکی از محصولات دیگر در دسترس نیست.'; end if;
    if v_product.stock < v_qty then raise exception 'موجودی محصول «%» کافی نیست.',v_product.name; end if;
    v_unit := round(v_product.price * (100-v_product.discount_percent)::numeric / 100,2);
    v_total := v_total + v_unit*v_qty;
    v_count := v_count+1;
  end loop;
  insert into public.orders(site_id,customer_name,customer_email,customer_phone,status,total,note)
  values(v_site_id,trim(p_customer_name),trim(coalesce(p_customer_email,'')),trim(coalesce(p_customer_phone,'')),'new',v_total,trim(coalesce(p_note,'')))
  returning id into v_order_id;
  for v_item in select value from jsonb_array_elements(p_items) loop
    v_qty := (v_item->>'quantity')::integer;
    select p.* into v_product from public.products p where p.id=(v_item->>'id')::uuid and p.site_id=v_site_id and p.is_active=true;
    v_unit := round(v_product.price * (100-v_product.discount_percent)::numeric / 100,2);
    insert into public.order_items(order_id,product_id,product_name,quantity,unit_price) values(v_order_id,v_product.id,v_product.name,v_qty,v_unit);
    update public.products set stock=stock-v_qty,updated_at=now() where id=v_product.id;
  end loop;
  return jsonb_build_object('success',true,'order_id',v_order_id,'total',v_total,'items',v_count);
end;
$$;
revoke all on function public.avenor_create_order(text,text,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.avenor_create_order(text,text,text,text,text,jsonb) to anon,authenticated;


-- Editable storefront content
alter table public.sites add column if not exists site_content jsonb not null default '{}'::jsonb;
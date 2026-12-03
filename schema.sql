-- Stok Gudang: skema Supabase. Jalankan sekali di SQL Editor.

create table public.items (
  id uuid primary key default gen_random_uuid(),
  sku text not null default '',
  name text not null,
  unit text not null default 'pcs',
  stock integer not null default 0 check (stock >= 0),
  min_stock integer not null default 0 check (min_stock >= 0),
  loc text not null default '',
  created_at timestamptz not null default now()
);

create table public.divisions (
  id uuid primary key default gen_random_uuid(),
  name text not null unique
);

create table public.employees (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  division_id uuid not null references public.divisions(id) on delete restrict
);

-- Nama barang, karyawan, dan divisi disalin ke sini supaya riwayat tetap utuh
-- walaupun datanya dihapus atau diganti nama.
create table public.movements (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  item_id uuid references public.items(id) on delete set null,
  item_name text not null,
  unit text not null,
  type text not null check (type in ('awal','masuk','keluar')),
  qty integer not null check (qty > 0),
  note text not null default '',
  employee_name text,
  division_name text
);
create index movements_created_idx on public.movements (created_at);

-- Keamanan: karyawan (tanpa login) hanya boleh MELIHAT barang, divisi, karyawan,
-- dan mencatat pengambilan lewat fungsi take_items. Admin (login) bisa semuanya.
alter table public.items enable row level security;
alter table public.divisions enable row level security;
alter table public.employees enable row level security;
alter table public.movements enable row level security;

create policy items_read on public.items for select to anon, authenticated using (true);
create policy divisions_read on public.divisions for select to anon, authenticated using (true);
create policy employees_read on public.employees for select to anon, authenticated using (true);

create policy items_admin on public.items for all to authenticated using (true) with check (true);
create policy divisions_admin on public.divisions for all to authenticated using (true) with check (true);
create policy employees_admin on public.employees for all to authenticated using (true) with check (true);
create policy movements_admin on public.movements for all to authenticated using (true) with check (true);

-- Pengambilan oleh karyawan: semua barang dalam satu transaksi, stok dikunci
-- per baris sehingga dua orang yang mengambil bersamaan tidak bisa membuat stok minus.
create or replace function public.take_items(p_employee uuid, p_lines jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare
  emp record; l record; it record; q integer;
begin
  select e.name as ename, d.name as dname into emp
    from employees e join divisions d on d.id = e.division_id
    where e.id = p_employee;
  if not found then raise exception 'Karyawan tidak ditemukan'; end if;
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then
    raise exception 'Pilih minimal satu barang';
  end if;
  for l in select value from jsonb_array_elements(p_lines) loop
    q := (l.value->>'qty')::integer;
    if q is null or q < 1 then raise exception 'Jumlah tidak valid'; end if;
    select * into it from items where id = (l.value->>'item_id')::uuid for update;
    if not found then raise exception 'Barang tidak ditemukan'; end if;
    if it.stock < q then raise exception 'Stok % tidak cukup (sisa % %)', it.name, it.stock, it.unit; end if;
    update items set stock = stock - q where id = it.id;
    insert into movements (item_id, item_name, unit, type, qty, employee_name, division_name)
      values (it.id, it.name, it.unit, 'keluar', q, emp.ename, emp.dname);
  end loop;
end $$;

-- Barang masuk atau keluar yang dicatat admin.
create or replace function public.adjust_stock(p_item uuid, p_type text, p_qty integer, p_note text default '')
returns void language plpgsql security definer set search_path = public as $$
declare it record;
begin
  if auth.uid() is null then raise exception 'Harus masuk sebagai admin'; end if;
  if p_type not in ('masuk','keluar') or p_qty is null or p_qty < 1 then
    raise exception 'Data tidak valid';
  end if;
  select * into it from items where id = p_item for update;
  if not found then raise exception 'Barang tidak ditemukan'; end if;
  if p_type = 'keluar' and it.stock < p_qty then
    raise exception 'Jumlah melebihi stok (sisa % %)', it.stock, it.unit;
  end if;
  update items set stock = stock + case when p_type = 'masuk' then p_qty else -p_qty end where id = p_item;
  insert into movements (item_id, item_name, unit, type, qty, note)
    values (it.id, it.name, it.unit, p_type, p_qty, coalesce(p_note, ''));
end $$;

revoke all on function public.take_items(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.take_items(uuid, jsonb) to anon, authenticated;
revoke all on function public.adjust_stock(uuid, text, integer, text) from public, anon, authenticated;
grant execute on function public.adjust_stock(uuid, text, integer, text) to authenticated;

create table if not exists households (
  id uuid primary key,
  name text not null default 'Eat What',
  access_token text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists dishes (
  id uuid primary key,
  household_id uuid not null references households(id) on delete cascade,
  name text not null,
  category text not null,
  notes text not null default '',
  is_favorite boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null
);

create table if not exists dish_categories (
  household_id uuid not null references households(id) on delete cascade,
  title text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (household_id, title)
);

create table if not exists meal_plans (
  id uuid primary key,
  household_id uuid not null references households(id) on delete cascade,
  plan_date date not null,
  dish_ids uuid[] not null default '{}',
  note text not null default '',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  unique (household_id, plan_date)
);

create or replace function request_household_token()
returns text
language sql
stable
as $$
  select nullif(current_setting('request.headers', true)::json ->> 'x-household-token', '')
$$;

alter table households enable row level security;
alter table dishes enable row level security;
alter table dish_categories enable row level security;
alter table meal_plans enable row level security;

drop policy if exists "households_select_own_token" on households;
create policy "households_select_own_token"
on households for select
using (access_token = request_household_token());

drop policy if exists "households_insert_own_token" on households;
create policy "households_insert_own_token"
on households for insert
with check (access_token = request_household_token());

drop policy if exists "households_update_own_token" on households;
create policy "households_update_own_token"
on households for update
using (access_token = request_household_token())
with check (access_token = request_household_token());

drop policy if exists "dishes_select_household_token" on dishes;
create policy "dishes_select_household_token"
on dishes for select
using (
  exists (
    select 1 from households
    where households.id = dishes.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dishes_insert_household_token" on dishes;
create policy "dishes_insert_household_token"
on dishes for insert
with check (
  exists (
    select 1 from households
    where households.id = dishes.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dishes_update_household_token" on dishes;
create policy "dishes_update_household_token"
on dishes for update
using (
  exists (
    select 1 from households
    where households.id = dishes.household_id
      and households.access_token = request_household_token()
  )
)
with check (
  exists (
    select 1 from households
    where households.id = dishes.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dish_categories_select_household_token" on dish_categories;
create policy "dish_categories_select_household_token"
on dish_categories for select
using (
  exists (
    select 1 from households
    where households.id = dish_categories.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dish_categories_insert_household_token" on dish_categories;
create policy "dish_categories_insert_household_token"
on dish_categories for insert
with check (
  exists (
    select 1 from households
    where households.id = dish_categories.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dish_categories_update_household_token" on dish_categories;
create policy "dish_categories_update_household_token"
on dish_categories for update
using (
  exists (
    select 1 from households
    where households.id = dish_categories.household_id
      and households.access_token = request_household_token()
  )
)
with check (
  exists (
    select 1 from households
    where households.id = dish_categories.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "dish_categories_delete_household_token" on dish_categories;
create policy "dish_categories_delete_household_token"
on dish_categories for delete
using (
  exists (
    select 1 from households
    where households.id = dish_categories.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "meal_plans_select_household_token" on meal_plans;
create policy "meal_plans_select_household_token"
on meal_plans for select
using (
  exists (
    select 1 from households
    where households.id = meal_plans.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "meal_plans_insert_household_token" on meal_plans;
create policy "meal_plans_insert_household_token"
on meal_plans for insert
with check (
  exists (
    select 1 from households
    where households.id = meal_plans.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "meal_plans_update_household_token" on meal_plans;
create policy "meal_plans_update_household_token"
on meal_plans for update
using (
  exists (
    select 1 from households
    where households.id = meal_plans.household_id
      and households.access_token = request_household_token()
  )
)
with check (
  exists (
    select 1 from households
    where households.id = meal_plans.household_id
      and households.access_token = request_household_token()
  )
);

drop policy if exists "meal_plans_delete_household_token" on meal_plans;
create policy "meal_plans_delete_household_token"
on meal_plans for delete
using (
  exists (
    select 1 from households
    where households.id = meal_plans.household_id
      and households.access_token = request_household_token()
  )
);

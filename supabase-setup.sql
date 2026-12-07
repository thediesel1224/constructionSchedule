-- Dale Residence — Build Tracker : Supabase setup (idempotent, safe to re-run)
create extension if not exists pgcrypto;

create table if not exists phases (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  trade text not null default 'fin',          -- mob|found|frame|ext|mep|fin|close
  start date,
  days int not null default 5,
  ongoing boolean not null default false,
  note text default '',
  sort int not null default 0,
  status text not null default 'todo',          -- todo|active|done
  updated_at timestamptz not null default now()
);
-- if the table already exists from an earlier run:
alter table phases add column if not exists status text not null default 'todo';

create table if not exists milestones (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  type text not null default 'inspection',    -- inspection|decision|pour
  date date,
  updated_at timestamptz not null default now()
);

create table if not exists cards (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  col text not null default 'notstarted',      -- notstarted|doing|blocked|done
  phase_id uuid references phases(id) on delete set null,
  owner text default 'Unassigned',
  due date,
  note text default '',
  ord bigint not null default (extract(epoch from now())*1000)::bigint,
  updated_at timestamptz not null default now()
);

create table if not exists settings (
  id int primary key default 1 check (id = 1),
  project_start date,
  updated_at timestamptz not null default now()
);
insert into settings (id, project_start) values (1, null)
on conflict (id) do nothing;

create table if not exists audit_log (
  id bigserial primary key,
  ts timestamptz not null default now(),
  actor text default 'anon',
  action text, entity text, detail text
);

-- second-level rooms/areas being worked (daily-life disruption track)
create table if not exists areas (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  start date,
  days int not null default 7,
  status text not null default 'todo',          -- todo|active|done
  note text default '',
  updated_at timestamptz not null default now()
);

-- out-of-town windows
create table if not exists travel (
  id uuid primary key default gen_random_uuid(),
  label text not null,
  start date,
  end_date date,
  updated_at timestamptz not null default now()
);

-- wide-open RLS (trusted group only)
do $$ declare t text; begin
  foreach t in array array['phases','milestones','cards','settings','audit_log','areas','travel'] loop
    execute format('alter table %I enable row level security;', t);
    execute format('drop policy if exists "all_%1$s" on %1$I;', t);
    execute format('create policy "all_%1$s" on %1$I for all using (true) with check (true);', t);
  end loop;
end $$;

-- realtime
do $$ declare t text; begin
  foreach t in array array['phases','milestones','cards','settings','areas','travel'] loop
    if not exists (select 1 from pg_publication_tables
      where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
      execute format('alter publication supabase_realtime add table %I;', t);
    end if;
  end loop;
end $$;

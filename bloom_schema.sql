-- BLOOM — Supabase Schema
-- Paste this entire file into Supabase SQL Editor and click Run

create table public.profiles (
  id uuid references auth.users on delete cascade primary key,
  name text,
  cycle_len integer default 28,
  period_len integer default 5,
  last_period date,
  invite_code text unique,
  partner_id uuid references auth.users,
  partner_name text,
  conditions text[] default '{}',
  custom_conditions text[] default '{}',
  symptoms_menstrual text[] default '{}',
  symptoms_follicular text[] default '{}',
  symptoms_ovulation text[] default '{}',
  symptoms_luteal text[] default '{}',
  pain_level text,
  clotting text,
  regularity text,
  created_at timestamptz default now()
);

create table public.cycle_history (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles on delete cascade,
  detected_length integer not null,
  detected_at timestamptz default now()
);

create table public.logs (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references public.profiles on delete cascade,
  date_label text not null,
  cycle_day integer,
  phase text,
  feelings text[] default '{}',
  custom_feelings jsonb default '[]',
  mood_score_text text,
  mood_score_color text,
  flow text,
  sleep_hrs numeric(4,1),
  sleep_quality text,
  symptoms text[] default '{}',
  notes text,
  logged_at timestamptz default now(),
  unique(user_id, date_label)
);

create table public.privacy (
  user_id uuid references public.profiles on delete cascade primary key,
  phase boolean default true,
  mood boolean default true,
  symptoms boolean default true,
  flow boolean default true,
  sleep boolean default true,
  notes boolean default true
);

create table public.messages (
  id uuid default gen_random_uuid() primary key,
  host_user_id uuid references public.profiles on delete cascade,
  sender_name text not null,
  body text not null,
  sent_at timestamptz default now()
);

create table public.observations (
  id uuid default gen_random_uuid() primary key,
  partner_user_id uuid references public.profiles on delete cascade,
  noticed text[] default '{}',
  body text,
  logged_at timestamptz default now()
);

-- Row Level Security
alter table public.profiles enable row level security;
alter table public.cycle_history enable row level security;
alter table public.logs enable row level security;
alter table public.privacy enable row level security;
alter table public.messages enable row level security;
alter table public.observations enable row level security;

create policy "own profile read" on public.profiles for select using (auth.uid() = id);
create policy "own profile write" on public.profiles for all using (auth.uid() = id);
create policy "partner can read host profile" on public.profiles for select using (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.partner_id = profiles.id)
);
create policy "own logs" on public.logs for all using (auth.uid() = user_id);
create policy "partner reads logs" on public.logs for select using (
  exists (select 1 from public.profiles p where p.id = auth.uid() and p.partner_id = logs.user_id)
);
create policy "own cycle history" on public.cycle_history for all using (auth.uid() = user_id);
create policy "own privacy" on public.privacy for all using (auth.uid() = user_id);
create policy "host reads messages" on public.messages for select using (auth.uid() = host_user_id);
create policy "partner sends messages" on public.messages for insert with check (true);
create policy "own observations" on public.observations for all using (auth.uid() = partner_user_id);

-- Auto-create profile + privacy row on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, invite_code)
  values (
    new.id,
    'BLOOM.' || upper(substring(replace(gen_random_uuid()::text, '-', ''), 1, 4))
  );
  insert into public.privacy (user_id) values (new.id);
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

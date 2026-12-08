-- ROCKOLA · Círculo de amigos
-- Pega TODO este archivo en Supabase > SQL Editor > Run.
-- Es seguro ejecutarlo más de una vez.
-- Reglas: cada persona comparte máximo 2 canciones por semana (semana = lunes 00:00, hora de Guatemala).

-- ───────── Tablas ─────────
create table if not exists public.rk_profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  username    text not null unique check (username ~ '^[a-z0-9_]{3,20}$'),
  invite_code text not null unique default substr(replace(gen_random_uuid()::text, '-', ''), 1, 8),
  created_at  timestamptz not null default now()
);

create table if not exists public.rk_friendships (
  user_id    uuid not null references public.rk_profiles(id) on delete cascade,
  friend_id  uuid not null references public.rk_profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, friend_id),
  check (user_id <> friend_id)
);

create table if not exists public.rk_shares (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references public.rk_profiles(id) on delete cascade,
  track_id   text not null check (track_id ~ '^[0-9]{1,12}$'),
  track      jsonb not null,
  note       text check (note is null or char_length(note) <= 140),
  created_at timestamptz not null default now()
);
create index if not exists rk_shares_user_created_idx on public.rk_shares (user_id, created_at desc);

-- ───────── Seguridad por filas (RLS) ─────────
alter table public.rk_profiles    enable row level security;
alter table public.rk_friendships enable row level security;
alter table public.rk_shares      enable row level security;

drop policy if exists rk_profiles_select on public.rk_profiles;
create policy rk_profiles_select on public.rk_profiles for select to authenticated
  using (
    id = (select auth.uid())
    or exists (select 1 from public.rk_friendships f
               where f.user_id = (select auth.uid()) and f.friend_id = rk_profiles.id)
  );

drop policy if exists rk_profiles_insert on public.rk_profiles;
create policy rk_profiles_insert on public.rk_profiles for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists rk_profiles_update on public.rk_profiles;
create policy rk_profiles_update on public.rk_profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop policy if exists rk_friendships_select on public.rk_friendships;
create policy rk_friendships_select on public.rk_friendships for select to authenticated
  using (user_id = (select auth.uid()));
-- Sin políticas de insert/update/delete: las amistades solo se crean y quitan con las funciones de abajo.

drop policy if exists rk_shares_select on public.rk_shares;
create policy rk_shares_select on public.rk_shares for select to authenticated
  using (
    user_id = (select auth.uid())
    or exists (select 1 from public.rk_friendships f
               where f.user_id = (select auth.uid()) and f.friend_id = rk_shares.user_id)
  );

drop policy if exists rk_shares_insert on public.rk_shares;
create policy rk_shares_insert on public.rk_shares for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists rk_shares_delete on public.rk_shares;
create policy rk_shares_delete on public.rk_shares for delete to authenticated
  using (user_id = (select auth.uid()));

-- ───────── Límite: 2 canciones por semana ─────────
create or replace function public.rk_check_weekly_limit() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  select count(*) into n from public.rk_shares
   where user_id = new.user_id
     and (created_at at time zone 'America/Guatemala') >= date_trunc('week', now() at time zone 'America/Guatemala');
  if n >= 2 then
    raise exception 'Límite semanal: solo puedes compartir 2 canciones por semana';
  end if;
  return new;
end $$;

drop trigger if exists rk_shares_weekly_limit on public.rk_shares;
create trigger rk_shares_weekly_limit before insert on public.rk_shares
  for each row execute function public.rk_check_weekly_limit();

-- ───────── Funciones para el círculo ─────────
create or replace function public.rk_add_friend(code text) returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); fid uuid; fname text;
begin
  if me is null then raise exception 'Inicia sesión primero'; end if;
  if not exists (select 1 from public.rk_profiles where id = me) then
    raise exception 'Primero elige tu nombre de usuario';
  end if;
  select id, username into fid, fname from public.rk_profiles where invite_code = lower(trim(code));
  if fid is null then raise exception 'Código no válido'; end if;
  if fid = me then raise exception 'Ese es tu propio código'; end if;
  insert into public.rk_friendships (user_id, friend_id) values (me, fid), (fid, me) on conflict do nothing;
  return fname;
end $$;

create or replace function public.rk_remove_friend(friend uuid) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'Inicia sesión primero'; end if;
  delete from public.rk_friendships
   where (user_id = me and friend_id = friend) or (user_id = friend and friend_id = me);
end $$;

create or replace function public.rk_new_code() returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); c text;
begin
  if me is null then raise exception 'Inicia sesión primero'; end if;
  c := substr(replace(gen_random_uuid()::text, '-', ''), 1, 8);
  update public.rk_profiles set invite_code = c where id = me;
  return c;
end $$;

-- Solo usuarios con sesión pueden llamar estas funciones
revoke all on function public.rk_check_weekly_limit() from public, anon, authenticated;
revoke all on function public.rk_add_friend(text)     from public, anon;
revoke all on function public.rk_remove_friend(uuid)  from public, anon;
revoke all on function public.rk_new_code()           from public, anon;
grant execute on function public.rk_add_friend(text)    to authenticated;
grant execute on function public.rk_remove_friend(uuid) to authenticated;
grant execute on function public.rk_new_code()          to authenticated;

-- Las tablas no deben ser accesibles sin sesión
revoke all on public.rk_profiles, public.rk_friendships, public.rk_shares from anon;

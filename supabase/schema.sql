-- GELINSKI CONTABILIDADE | Supabase SQL
-- Execute no SQL Editor do Supabase antes de publicar.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  role text not null default 'user' check (role in ('user','admin')),
  access_status text not null default 'pending' check (access_status in ('pending','approved','denied')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create or replace function public.is_gelinski_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and access_status = 'approved'
  );
$$;

revoke all on function public.is_gelinski_admin() from public;
grant execute on function public.is_gelinski_admin() to authenticated;

-- Cada usuário pode consultar somente seu próprio perfil.
drop policy if exists "profile_select_self_or_admin" on public.profiles;
create policy "profile_select_self_or_admin"
on public.profiles for select to authenticated
using (id = auth.uid() or public.is_gelinski_admin());

-- Somente administrador aprovado pode alterar status/perfil.
drop policy if exists "admin_update_profiles" on public.profiles;
create policy "admin_update_profiles"
on public.profiles for update to authenticated
using (public.is_gelinski_admin())
with check (public.is_gelinski_admin());

-- Criação automática de perfil quando uma conta é criada no Auth.
create or replace function public.handle_new_gelinski_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, full_name, role, access_status)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name',''),
    'user',
    'pending'
  )
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_gelinski on auth.users;
create trigger on_auth_user_created_gelinski
after insert on auth.users
for each row execute procedure public.handle_new_gelinski_user();

-- Bootstrap do primeiro administrador:
-- 1) Crie sua conta pela tela "Solicitar cadastro".
-- 2) Confirme o e-mail (se a confirmação estiver habilitada).
-- 3) Copie o UUID em Authentication > Users.
-- 4) Execute a linha abaixo substituindo o UUID. Faça isso apenas para sua conta.
-- update public.profiles set role='admin', access_status='approved'
-- where id='COLE-SEU-UUID-AQUI';

-- IMPORTANTE:
-- Não crie políticas de INSERT/UPDATE para o próprio usuário.
-- Não permita que o usuário altere role ou access_status.
-- A função Edge usa service_role somente no servidor para cadastrar usuários.

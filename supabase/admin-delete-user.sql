-- Admin: list users and permanently delete a user.
-- Run once in Supabase Dashboard > SQL Editor. Safe to run again.

create or replace function public.admin_list_users(p_limit int default 100)
returns table(id uuid, email text, full_name text, created_at timestamptz, is_admin boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.is_fitness_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  return query
    select u.id, u.email::text, p.full_name, u.created_at,
           exists(select 1 from public.fitness_admins a where a.user_id = u.id)
    from auth.users u
    left join public.profiles p on p.id = u.id
    order by u.created_at desc
    limit least(greatest(coalesce(p_limit, 100), 1), 500);
end $$;
revoke all on function public.admin_list_users(int) from public, anon;
grant execute on function public.admin_list_users(int) to authenticated;

-- Removes the auth account; profiles and fitness_data are removed by "on delete cascade".
create or replace function public.admin_delete_user(p_user_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_fitness_admin() then raise exception 'forbidden' using errcode = '42501'; end if;
  if p_user_id = auth.uid() then raise exception 'cannot_delete_self'; end if;
  if exists(select 1 from public.fitness_admins a where a.user_id = p_user_id) then
    raise exception 'cannot_delete_admin';
  end if;
  delete from auth.users u where u.id = p_user_id;
  if not found then raise exception 'user_not_found'; end if;
end $$;
revoke all on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;

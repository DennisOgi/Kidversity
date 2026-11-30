-- Password resets without email.
--
-- Kidversity has no email provider, so "forgot password" emails cannot be
-- sent. Instead a trusted person sets a temporary password and hands it over:
--   * platform admins: anyone;
--   * school admins: teachers and students in their school;
--   * teachers: students in classes they teach.
-- The function returns the temporary password once; it is never stored in
-- plain text. The person's other sessions are signed out.

create or replace function private.can_reset_password(p_target uuid)
returns boolean
language sql
stable
security definer
set search_path = public, private
as $$
  select
    auth.uid() is not null
    and p_target <> auth.uid()
    and (
      -- Platform admin
      exists (
        select 1 from public.platform_admin_accounts
        where user_id = auth.uid() and active
      )
      -- School admin of a school the person belongs to
      or exists (
        select 1
        from public.school_members me
        join public.school_members them on them.school_id = me.school_id
        where me.user_id = auth.uid() and me.role = 'admin'
          and them.user_id = p_target
      )
      -- Teacher of a class the person is in
      or exists (
        select 1
        from public.classes c
        join public.class_members cm on cm.class_id = c.id
        where c.teacher_id = auth.uid() and cm.user_id = p_target
      )
    )
    -- Only platform admins may reset a platform admin.
    and (
      not exists (
        select 1 from public.platform_admin_accounts
        where user_id = p_target and active
      )
      or exists (
        select 1 from public.platform_admin_accounts
        where user_id = auth.uid() and active
      )
    );
$$;

create or replace function public.reset_user_password(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, private, extensions
as $$
declare
  v_words text[] := array[
    'Mango', 'Tiger', 'River', 'Sunny', 'Panda', 'Rocket', 'Maple', 'Cloud',
    'Lemon', 'Zebra', 'Comet', 'Coral', 'Falcon', 'Garden', 'Honey', 'Island',
    'Jungle', 'Koala', 'Lotus', 'Meadow', 'Nectar', 'Ocean', 'Pebble', 'Quartz',
    'Rainbow', 'Sparrow', 'Tulip', 'Violet', 'Willow', 'Yellow', 'Acorn', 'Breeze'
  ];
  v_bytes bytea := gen_random_bytes(4);
  v_word text := v_words[1 + (get_byte(v_bytes, 0) % array_length(v_words, 1))];
  v_number int := ((get_byte(v_bytes, 1) << 16) | (get_byte(v_bytes, 2) << 8) | get_byte(v_bytes, 3)) % 900000 + 100000;
  v_password text := v_word || '-' || v_number::text;
  v_name text;
begin
  if p_user is null then
    raise exception 'NOT_FOUND';
  end if;
  if p_user = auth.uid() then
    raise exception 'CANNOT_RESET_SELF';
  end if;
  if not private.can_reset_password(p_user) then
    raise exception 'NOT_AUTHORIZED';
  end if;

  update auth.users
  set encrypted_password = crypt(v_password, gen_salt('bf', 10)),
      updated_at = now()
  where id = p_user;
  if not found then
    raise exception 'NOT_FOUND';
  end if;

  -- Sign them out everywhere, so only the new password works from now on.
  delete from auth.sessions where user_id = p_user;

  select display_name into v_name from public.user_profiles where user_id = p_user;
  return jsonb_build_object(
    'password', v_password,
    'name', coalesce(v_name, 'This person'),
    'email', (select email from auth.users where id = p_user)
  );
end;
$$;

revoke all on function private.can_reset_password(uuid) from public, anon, authenticated;
revoke all on function public.reset_user_password(uuid) from public, anon;
grant execute on function public.reset_user_password(uuid) to authenticated;

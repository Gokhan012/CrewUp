create table if not exists public.photos (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  uploader_id uuid not null references public.profiles (id) on delete cascade,
  storage_path text not null unique,
  width int not null check (width between 1 and 20000),
  height int not null check (height between 1 and 20000),
  created_at timestamptz not null default now(),
  constraint photos_path_shape check (
    storage_path ~ (
      '^' || event_id::text || '/' || uploader_id::text
      || '/[0-9a-f]{32}\.(jpg|jpeg|png|webp|gif|heic|heif)$'
    )
  )
);

create index if not exists photos_event_id_idx on public.photos (event_id, created_at desc);
create index if not exists photos_uploader_id_idx on public.photos (uploader_id);

alter table public.photos enable row level security;

revoke all on public.photos from anon, authenticated;
grant select on public.photos to authenticated;

create or replace function public.path_uuid(p_path text, p_part int)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select case
    when split_part(p_path, '/', p_part)
      ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then split_part(p_path, '/', p_part)::uuid
  end;
$$;

create or replace function public.can_add_photos(p_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.event_members m
    where m.event_id = p_event_id
      and m.user_id = (select auth.uid())
      and (m.rsvp <> 'no' or m.role = 'owner')
  );
$$;

create or replace function public.shares_album_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.event_members mine
    join public.photos p on p.event_id = mine.event_id
    where mine.user_id = (select auth.uid()) and p.uploader_id = p_user_id
  );
$$;

revoke execute on function public.path_uuid(text, int) from public, anon;
grant execute on function public.path_uuid(text, int) to authenticated;
revoke execute on function public.can_add_photos(uuid) from public, anon;
grant execute on function public.can_add_photos(uuid) to authenticated;
revoke execute on function public.shares_album_with(uuid) from public, anon;
grant execute on function public.shares_album_with(uuid) to authenticated;

drop policy if exists photos_select_member on public.photos;
create policy photos_select_member on public.photos
  for select to authenticated
  using (public.is_event_member(event_id));

drop policy if exists profiles_select_album on public.profiles;
create policy profiles_select_album on public.profiles
  for select to authenticated
  using (public.shares_album_with(id));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  (
    'event-photos', 'event-photos', false, 10485760,
    array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif']
  ),
  (
    'avatars', 'avatars', true, 5242880,
    array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif']
  )
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists event_photos_select on storage.objects;
create policy event_photos_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'event-photos'
    and (
      public.path_uuid(name, 2) = (select auth.uid())
      or public.is_event_member(public.path_uuid(name, 1))
    )
  );

drop policy if exists event_photos_insert on storage.objects;
create policy event_photos_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'event-photos'
    and public.path_uuid(name, 2) = (select auth.uid())
    and public.can_add_photos(public.path_uuid(name, 1))
    and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{32}\.(jpg|jpeg|png|webp|gif|heic|heif)$'
  );

drop policy if exists event_photos_delete on storage.objects;
create policy event_photos_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'event-photos'
    and (
      public.path_uuid(name, 2) = (select auth.uid())
      or public.is_event_owner(public.path_uuid(name, 1))
    )
  );

drop policy if exists avatars_select_own on storage.objects;
create policy avatars_select_own on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and public.path_uuid(name, 1) = (select auth.uid()));

drop policy if exists avatars_insert_own on storage.objects;
create policy avatars_insert_own on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and public.path_uuid(name, 1) = (select auth.uid())
    and name ~ '^[0-9a-f-]{36}/[0-9a-f]{32}\.(jpg|jpeg|png|webp|gif|heic|heif)$'
  );

drop policy if exists avatars_delete_own on storage.objects;
create policy avatars_delete_own on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and public.path_uuid(name, 1) = (select auth.uid()));

alter table public.profiles drop constraint if exists profiles_avatar_path_shape;
alter table public.profiles add constraint profiles_avatar_path_shape check (
  avatar_url is null
  or avatar_url ~ ('^' || id::text || '/[0-9a-f]{32}\.(jpg|jpeg|png|webp|gif|heic|heif)$')
) not valid;

create or replace function public.check_photo_upload(p_event_id uuid, p_count int)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from public.events e where e.id = p_event_id) then
    raise exception 'EVENT_NOT_FOUND';
  end if;
  if not public.is_event_member(p_event_id) then
    raise exception 'NOT_MEMBER';
  end if;
  if not public.can_add_photos(p_event_id) then
    raise exception 'DECLINED_CANT_ADD';
  end if;
  if p_count is null or p_count < 0 then
    raise exception 'INVALID_INPUT';
  end if;
  if p_count > 20 then
    raise exception 'TOO_MANY_PHOTOS';
  end if;
  if (select count(*) from public.photos p where p.event_id = p_event_id) + p_count > 200 then
    raise exception 'ALBUM_FULL';
  end if;
end;
$$;

create or replace function public.add_photos(
  p_event_id uuid,
  p_paths text[],
  p_widths int[],
  p_heights int[]
)
returns setof public.photos
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_uid uuid := (select auth.uid());
  v_count int := coalesce(cardinality(p_paths), 0);
  v_ids uuid[];
begin
  perform 1 from public.events e where e.id = p_event_id for update;
  perform public.check_photo_upload(p_event_id, v_count);
  if coalesce(cardinality(p_widths), 0) <> v_count
     or coalesce(cardinality(p_heights), 0) <> v_count then
    raise exception 'INVALID_INPUT';
  end if;
  if v_count = 0 then
    return;
  end if;
  with added as (
    insert into public.photos (event_id, uploader_id, storage_path, width, height)
    select p_event_id, v_uid, t.path, t.width, t.height
    from unnest(p_paths, p_widths, p_heights) as t (path, width, height)
    returning id
  )
  select array_agg(a.id) into v_ids from added a;
  perform public.notify_members(
    'photosAdded',
    p_event_id,
    v_uid,
    (select array_agg(m.user_id) from public.event_members m where m.event_id = p_event_id),
    jsonb_build_object('count', v_count, 'photoIds', array_to_string(v_ids, ','))
  );
  return query select p.* from public.photos p where p.id = any (v_ids);
end;
$$;

create or replace function public.delete_photo(p_photo_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_photo public.photos;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  select * into v_photo from public.photos p where p.id = p_photo_id for update;
  if not found then
    raise exception 'PHOTO_NOT_FOUND';
  end if;
  if v_photo.uploader_id <> v_uid then
    raise exception 'NOT_UPLOADER';
  end if;
  delete from public.photos p where p.id = p_photo_id;
  return v_photo.storage_path;
end;
$$;

revoke execute on function public.check_photo_upload(uuid, int) from public, anon;
grant execute on function public.check_photo_upload(uuid, int) to authenticated;
revoke execute on function public.add_photos(uuid, text[], int[], int[]) from public, anon;
grant execute on function public.add_photos(uuid, text[], int[], int[]) to authenticated;
revoke execute on function public.delete_photo(uuid) from public, anon;
grant execute on function public.delete_photo(uuid) to authenticated;

alter table public.photos replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'photos'
  ) then
    alter publication supabase_realtime add table public.photos;
  end if;
end;
$$;

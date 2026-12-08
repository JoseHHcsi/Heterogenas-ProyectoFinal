-- Esquema de la trivia en vivo.
-- Se ejecuta en el SQL Editor de Supabase o con `supabase db push`.

-- ============================================================
-- Tablas
-- ============================================================

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null,
  created_at timestamptz not null default now()
);

-- Packs de preguntas. owner_id nulo = pack público (de ejemplo).
create table public.question_packs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references auth.users (id) on delete cascade,
  title text not null,
  created_at timestamptz not null default now()
);

create table public.questions (
  id uuid primary key default gen_random_uuid(),
  pack_id uuid not null references public.question_packs (id) on delete cascade,
  position int not null,
  prompt text not null,
  options text[] not null check (array_length(options, 1) between 2 and 4),
  correct_index int not null,
  time_limit_seconds int not null default 20,
  unique (pack_id, position),
  check (correct_index >= 0 and correct_index < array_length(options, 1))
);

create type public.room_status as enum ('lobby', 'question', 'reveal', 'finished');

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  host_id uuid not null references auth.users (id) on delete cascade,
  pack_id uuid not null references public.question_packs (id),
  status public.room_status not null default 'lobby',
  current_position int,
  question_started_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.room_players (
  room_id uuid not null references public.rooms (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  nickname text not null,
  score int not null default 0,
  joined_at timestamptz not null default now(),
  primary key (room_id, user_id)
);

create table public.answers (
  room_id uuid not null references public.rooms (id) on delete cascade,
  question_id uuid not null references public.questions (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  choice int not null,
  is_correct boolean not null,
  points int not null,
  answered_at timestamptz not null default now(),
  primary key (room_id, question_id, user_id)
);

-- ============================================================
-- Funciones auxiliares
-- ============================================================

create or replace function public.is_room_member(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from room_players where room_id = p_room and user_id = auth.uid())
      or exists (select 1 from rooms where id = p_room and host_id = auth.uid());
$$;

-- Crea el perfil al registrarse.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, username)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'username', split_part(new.email, '@', 1)));
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================
-- Row Level Security
-- ============================================================

alter table public.profiles enable row level security;
alter table public.question_packs enable row level security;
alter table public.questions enable row level security;
alter table public.rooms enable row level security;
alter table public.room_players enable row level security;
alter table public.answers enable row level security;

create policy "perfiles visibles" on public.profiles for select to authenticated using (true);
create policy "editar mi perfil" on public.profiles for update to authenticated using (id = auth.uid());

create policy "ver packs públicos o propios" on public.question_packs for select to authenticated
  using (owner_id is null or owner_id = auth.uid());
create policy "crear mis packs" on public.question_packs for insert to authenticated
  with check (owner_id = auth.uid());
create policy "borrar mis packs" on public.question_packs for delete to authenticated
  using (owner_id = auth.uid());

-- Los jugadores NO leen la tabla questions (tiene la respuesta correcta);
-- la pregunta actual se obtiene con get_current_question().
create policy "dueño ve sus preguntas" on public.questions for select to authenticated
  using (exists (select 1 from question_packs p where p.id = pack_id and p.owner_id = auth.uid()));
create policy "dueño agrega preguntas" on public.questions for insert to authenticated
  with check (exists (select 1 from question_packs p where p.id = pack_id and p.owner_id = auth.uid()));

create policy "ver salas" on public.rooms for select to authenticated using (true);

create policy "ver jugadores de mis salas" on public.room_players for select to authenticated
  using (public.is_room_member(room_id));

create policy "ver mis respuestas" on public.answers for select to authenticated
  using (user_id = auth.uid());

-- ============================================================
-- RPCs (toda la lógica del juego pasa por aquí)
-- ============================================================

create or replace function public.create_room(p_pack uuid)
returns public.rooms language plpgsql security definer set search_path = public as $$
declare
  v_room rooms;
  v_code text;
begin
  if not exists (select 1 from question_packs where id = p_pack and (owner_id is null or owner_id = auth.uid())) then
    raise exception 'Pack no disponible';
  end if;
  loop
    v_code := upper(substr(md5(random()::text), 1, 5));
    exit when not exists (select 1 from rooms where code = v_code);
  end loop;
  insert into rooms (code, host_id, pack_id) values (v_code, auth.uid(), p_pack) returning * into v_room;
  return v_room;
end;
$$;

create or replace function public.join_room(p_code text, p_nickname text)
returns public.rooms language plpgsql security definer set search_path = public as $$
declare
  v_room rooms;
begin
  select * into v_room from rooms where code = upper(trim(p_code));
  if v_room.id is null then raise exception 'La sala no existe'; end if;
  if v_room.status <> 'lobby' then raise exception 'La partida ya empezó'; end if;
  insert into room_players (room_id, user_id, nickname)
  values (v_room.id, auth.uid(), p_nickname)
  on conflict (room_id, user_id) do update set nickname = excluded.nickname;
  return v_room;
end;
$$;

-- El anfitrión avanza: lobby -> pregunta 1 -> revelar -> pregunta 2 ... -> finished
create or replace function public.advance_room(p_room uuid)
returns public.rooms language plpgsql security definer set search_path = public as $$
declare
  v_room rooms;
  v_next int;
begin
  select * into v_room from rooms where id = p_room for update;
  if v_room.host_id <> auth.uid() then raise exception 'Solo el anfitrión puede avanzar'; end if;

  if v_room.status = 'question' then
    update rooms set status = 'reveal' where id = p_room returning * into v_room;
    return v_room;
  end if;

  if v_room.status = 'finished' then return v_room; end if;

  select min(position) into v_next from questions
   where pack_id = v_room.pack_id
     and position > coalesce(v_room.current_position, -1);

  if v_next is null then
    update rooms set status = 'finished' where id = p_room returning * into v_room;
  else
    update rooms set status = 'question', current_position = v_next, question_started_at = now()
     where id = p_room returning * into v_room;
  end if;
  return v_room;
end;
$$;

-- Pregunta actual sin la respuesta correcta (salvo en fase "reveal").
create or replace function public.get_current_question(p_room uuid)
returns table (
  id uuid, question_number int, total int, prompt text, options text[],
  time_limit_seconds int, started_at timestamptz, correct_index int
) language sql stable security definer set search_path = public as $$
  select q.id, q.position,
         (select count(*)::int from questions where pack_id = r.pack_id),
         q.prompt, q.options, q.time_limit_seconds, r.question_started_at,
         case when r.status = 'reveal' then q.correct_index end
    from rooms r
    join questions q on q.pack_id = r.pack_id and q.position = r.current_position
   where r.id = p_room and public.is_room_member(p_room);
$$;

-- Puntaje: 1000 máximo, baja con el tiempo hasta 500 si es correcta.
create or replace function public.submit_answer(p_room uuid, p_choice int)
returns public.answers language plpgsql security definer set search_path = public as $$
declare
  v_room rooms;
  v_q questions;
  v_elapsed numeric;
  v_points int := 0;
  v_correct boolean;
  v_answer answers;
begin
  select * into v_room from rooms where id = p_room;
  if v_room.status <> 'question' then raise exception 'No hay pregunta activa'; end if;
  if not exists (select 1 from room_players where room_id = p_room and user_id = auth.uid()) then
    raise exception 'No estás en esta sala';
  end if;
  select * into v_q from questions where pack_id = v_room.pack_id and position = v_room.current_position;

  v_elapsed := extract(epoch from now() - v_room.question_started_at);
  if v_elapsed > v_q.time_limit_seconds + 1 then raise exception 'Se acabó el tiempo'; end if;

  v_correct := p_choice = v_q.correct_index;
  if v_correct then
    v_points := 500 + round(500 * greatest(0, 1 - v_elapsed / v_q.time_limit_seconds));
  end if;

  insert into answers (room_id, question_id, user_id, choice, is_correct, points)
  values (p_room, v_q.id, auth.uid(), p_choice, v_correct, v_points)
  returning * into v_answer;

  update room_players set score = score + v_points where room_id = p_room and user_id = auth.uid();
  return v_answer;
end;
$$;

-- ============================================================
-- Realtime: los clientes escuchan cambios de salas y jugadores
-- ============================================================

alter publication supabase_realtime add table public.rooms;
alter publication supabase_realtime add table public.room_players;

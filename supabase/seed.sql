-- Pack público de ejemplo para probar sin crear preguntas.
with pack as (
  insert into public.question_packs (owner_id, title)
  values (null, 'Cultura general (demo)')
  returning id
)
insert into public.questions (pack_id, position, prompt, options, correct_index, time_limit_seconds)
select pack.id, q.position, q.prompt, q.options, q.correct_index, 20
from pack, (values
  (1, '¿Cuál es el planeta más grande del sistema solar?', array['Saturno', 'Júpiter', 'Neptuno', 'Tierra'], 1),
  (2, '¿En qué año llegó el ser humano a la Luna?', array['1965', '1969', '1972', '1959'], 1),
  (3, '¿Qué lenguaje usa Flutter?', array['Kotlin', 'Swift', 'Dart', 'JavaScript'], 2),
  (4, '¿Cuál es la capital de Baja California?', array['Tijuana', 'Ensenada', 'Mexicali', 'Tecate'], 2),
  (5, '¿Cuántos bits tiene un byte?', array['4', '8', '16', '32'], 1)
) as q(position, prompt, options, correct_index);

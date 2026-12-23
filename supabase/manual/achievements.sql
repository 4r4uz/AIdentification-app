-- Logros: catálogo inicial y entrega automática.
-- Usa las tablas existentes achievements y user_achievements, sin cambiar sus
-- columnas. Se puede ejecutar más de una vez. Si algo falla, no aplica nada.
BEGIN;

-- Comprueba que la base sea la esperada antes de cambiar algo.
DO $check$
DECLARE
  v_problems text;
BEGIN
  SELECT string_agg(
    expected.table_name || '.' || expected.column_name || ' ('
      || coalesce('es ' || existing.data_type, 'no existe') || ')',
    ', '
  )
  INTO v_problems
  FROM (
    VALUES
      ('achievements', 'id', 'integer|bigint|smallint'),
      ('achievements', 'name', 'text|character varying'),
      ('achievements', 'description', 'text|character varying'),
      ('achievements', 'icon_url', 'text|character varying'),
      ('achievements', 'requirement_type', 'text|character varying'),
      ('achievements', 'requirement_value', 'integer|bigint|smallint'),
      ('user_achievements', 'user_id', 'uuid'),
      ('user_achievements', 'achievement_id', 'integer|bigint|smallint'),
      ('user_achievements', 'unlocked_at',
        'timestamp without time zone|timestamp with time zone'),
      ('detections', 'user_id', 'uuid'),
      ('detections', 'species_id', 'integer|bigint|smallint')
  ) AS expected (table_name, column_name, data_types)
  LEFT JOIN information_schema.columns AS existing
    ON existing.table_schema = 'public'
    AND existing.table_name = expected.table_name
    AND existing.column_name = expected.column_name
  WHERE existing.data_type IS NULL
    OR existing.data_type <> ALL (string_to_array(expected.data_types, '|'));

  IF v_problems IS NOT NULL THEN
    RAISE EXCEPTION 'Columnas distintas a las esperadas: %. No se aplicó ningún cambio.',
      v_problems;
  END IF;

  SELECT string_agg(existing.column_name::text, ', ')
  INTO v_problems
  FROM information_schema.columns AS existing
  WHERE existing.table_schema = 'public'
    AND existing.table_name = 'user_achievements'
    AND existing.column_name NOT IN ('user_id', 'achievement_id', 'unlocked_at')
    AND existing.is_nullable = 'NO'
    AND existing.column_default IS NULL
    AND existing.is_identity = 'NO'
    AND existing.is_generated = 'NEVER';

  IF v_problems IS NOT NULL THEN
    RAISE EXCEPTION 'user_achievements exige otras columnas: %. No se aplicó ningún cambio.',
      v_problems;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS proc
    WHERE proc.pronamespace = 'public'::regnamespace
      AND proc.proname = 'get_my_game_progress'
      AND proc.pronargs = 0
      AND proc.proargnames @> ARRAY['total_xp', 'correct_attempts']
  ) THEN
    RAISE EXCEPTION 'Falta la función get_my_game_progress con total_xp y correct_attempts. No se aplicó ningún cambio.';
  END IF;

  -- Sin una clave única, un logro podría entregarse más de una vez. Si ya hay
  -- filas repetidas, esto falla y no se aplica nada.
  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_index AS idx
    WHERE idx.indrelid = 'public.user_achievements'::regclass
      AND idx.indisunique
      AND idx.indisvalid
      AND idx.indimmediate
      AND idx.indpred IS NULL
      AND idx.indexprs IS NULL
      AND idx.indnkeyatts = 2
      AND (
        SELECT array_agg(attribute.attname::text ORDER BY attribute.attname)
        FROM pg_catalog.pg_attribute AS attribute
        WHERE attribute.attrelid = idx.indrelid
          AND attribute.attnum = ANY (
            (idx.indkey::smallint[])[0:idx.indnkeyatts - 1]
          )
      ) = ARRAY['achievement_id', 'user_id']
  ) THEN
    CREATE UNIQUE INDEX user_achievements_user_achievement_key
      ON public.user_achievements (user_id, achievement_id);
  END IF;
END;
$check$;

INSERT INTO public.achievements (
  name,
  description,
  requirement_type,
  requirement_value
)
SELECT
  seed.name,
  seed.description,
  seed.requirement_type,
  seed.requirement_value
FROM (
  VALUES
    ('Primer avistamiento', 'Guarda tu primer avistamiento.', 'detections', 1),
    ('Observador de terreno', 'Guarda 5 avistamientos.', 'detections', 5),
    ('Explorador de fauna', 'Guarda 25 avistamientos.', 'detections', 25),
    ('Guardián de la fauna', 'Guarda 100 avistamientos.', 'detections', 100),
    ('Coleccionista', 'Descubre 3 especies distintas.', 'species', 3),
    ('Naturalista', 'Descubre 10 especies distintas.', 'species', 10),
    ('Enciclopedia viviente', 'Descubre 25 especies distintas.', 'species', 25),
    ('Primera respuesta', 'Acierta tu primera pregunta de trivia.', 'trivia_correct', 1),
    ('Mente curiosa', 'Acierta 25 respuestas de trivia.', 'trivia_correct', 25),
    ('Experto en trivia', 'Acierta 100 respuestas de trivia.', 'trivia_correct', 100),
    ('Primeros pasos', 'Reúne 100 XP.', 'xp', 100),
    ('Gran trayectoria', 'Reúne 2000 XP.', 'xp', 2000)
) AS seed (name, description, requirement_type, requirement_value)
WHERE NOT EXISTS (
  SELECT 1
  FROM public.achievements AS existing
  WHERE existing.name = seed.name
);

-- Calcula el avance del usuario conectado, guarda los logros que acaba de
-- cumplir y devuelve el catálogo. newly_unlocked solo es verdadero en la
-- llamada que entrega el logro, para mostrar el aviso una sola vez.
CREATE OR REPLACE FUNCTION public.get_my_achievements()
RETURNS TABLE (
  id integer,
  name text,
  description text,
  icon_url text,
  requirement_type text,
  requirement_value integer,
  current_value bigint,
  unlocked_at timestamp with time zone,
  newly_unlocked boolean
)
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $function$
#variable_conflict use_column
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión para ver tus logros.';
  END IF;

  RETURN QUERY
  WITH totals AS (
    SELECT
      (
        SELECT count(*)
        FROM public.detections AS detection
        WHERE detection.user_id = v_user_id
      ) AS detections,
      (
        SELECT count(DISTINCT detection.species_id)
        FROM public.detections AS detection
        WHERE detection.user_id = v_user_id
      ) AS species,
      coalesce(progress.correct_attempts, 0)::bigint AS trivia_correct,
      coalesce(progress.total_xp, 0)::bigint AS xp
    FROM (SELECT 1) AS one_row
    LEFT JOIN public.get_my_game_progress() AS progress ON true
  ),
  catalog AS (
    SELECT
      achievement.id,
      achievement.name::text AS name,
      achievement.description::text AS description,
      achievement.icon_url::text AS icon_url,
      achievement.requirement_type::text AS requirement_type,
      achievement.requirement_value::integer AS requirement_value,
      CASE achievement.requirement_type::text
        WHEN 'detections' THEN totals.detections
        WHEN 'species' THEN totals.species
        WHEN 'trivia_correct' THEN totals.trivia_correct
        WHEN 'xp' THEN totals.xp
      END AS current_value
    FROM public.achievements AS achievement
    CROSS JOIN totals
    WHERE achievement.requirement_value > 0
      AND achievement.requirement_type::text
        IN ('detections', 'species', 'trivia_correct', 'xp')
  ),
  granted AS (
    INSERT INTO public.user_achievements AS earned (
      user_id,
      achievement_id,
      unlocked_at
    )
    SELECT v_user_id, catalog.id, now()
    FROM catalog
    WHERE catalog.current_value >= catalog.requirement_value
    ON CONFLICT (user_id, achievement_id) DO NOTHING
    RETURNING earned.achievement_id
  )
  SELECT
    catalog.id::integer,
    catalog.name,
    catalog.description,
    catalog.icon_url,
    catalog.requirement_type,
    catalog.requirement_value,
    catalog.current_value,
    CASE
      WHEN granted.achievement_id IS NOT NULL THEN now()
      ELSE previous.unlocked_at::timestamp with time zone
    END,
    granted.achievement_id IS NOT NULL
  FROM catalog
  LEFT JOIN granted ON granted.achievement_id = catalog.id
  LEFT JOIN public.user_achievements AS previous
    ON previous.achievement_id = catalog.id
    AND previous.user_id = v_user_id
  ORDER BY
    array_position(
      ARRAY['detections', 'species', 'trivia_correct', 'xp'],
      catalog.requirement_type
    ),
    catalog.requirement_value,
    catalog.id;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_achievements() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_achievements() TO authenticated;

COMMIT;

-- Resultado: deben aparecer los logros con su requisito y su meta.
SELECT id, name, requirement_type, requirement_value
FROM public.achievements
ORDER BY requirement_type, requirement_value;

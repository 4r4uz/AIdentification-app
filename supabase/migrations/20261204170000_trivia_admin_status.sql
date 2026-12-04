BEGIN;

ALTER TABLE public.trivias
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

CREATE OR REPLACE FUNCTION public.get_public_trivias()
RETURNS TABLE (
  id integer,
  question text,
  options jsonb,
  category text,
  difficulty text,
  points integer,
  species_id integer,
  explanation text,
  source_url text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT
    trivia.id,
    trivia.question,
    to_jsonb(trivia.options),
    trivia.category,
    trivia.difficulty,
    coalesce(trivia.points, 10),
    trivia.species_id,
    trivia.explanation,
    trivia.source_url
  FROM public.trivias AS trivia
  WHERE trivia.is_active
  ORDER BY trivia.id;
$function$;

REVOKE ALL ON FUNCTION public.get_public_trivias() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_trivias() TO anon, authenticated;

COMMIT;

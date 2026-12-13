-- 006_rls.sql
-- Propósito: defensa EN PROFUNDIDAD en las TABLAS NUEVAS creadas por 002/003.
-- Las 10 tablas existentes (roles, usuarios, pacientes, representados,
-- profesionales, bloques_horarios, citas, derivaciones, controles_cronicos,
-- logs_auditoria) YA TIENEN RLS activado: no se modifican aquí.
--
-- CONTEXTO IMPORTANTE:
--   * La API autentica con su PROPIO JWT (RBAC en app/, no Supabase Auth).
--   * El backend se conecta con el rol postgres indicado en DATABASE_URL;
--     ese rol tiene BYPASSRLS, por lo que estas políticas NO afectan a la API.
--   * En consecuencia, las políticas de abajo solo limitan el acceso directo
--     desde PostgREST/Supabase Auth. No son la autorización principal.
--   * NO se usa SECURITY DEFINER ni user_metadata: no hay funciones con
--     privilegios elevados ni claims de Supabase Auth en nuestro JWT.
--   * Tampoco se usa auth.uid() en las políticas activas: los IDs de usuario
--     son enteros (id_usuario) y auth.uid() devuelve un UUID de Supabase Auth
--     que en este proyecto siempre sería NULL. Agregar un cast forzado daría
--     errores en tiempo de ejecución y una falsa sensación de seguridad.
--     Si en el futuro se migra a Supabase Auth, se podría evaluar:
--       -- CREATE POLICY ... ON public.notificaciones FOR SELECT
--       --   TO authenticated USING (usuario_id = (auth.uid()::text)::integer);
--
-- Idempotente: DROP POLICY IF EXISTS + CREATE POLICY dentro de bloques DO.

DO $$
DECLARE
  v_tabla text;
BEGIN
  FOREACH v_tabla IN ARRAY ARRAY[
    'especialidades', 'plantillas_agenda', 'inasistencia_avisos',
    'notificaciones', 'info_posta', 'rondas_medicas',
    'contactos_emergencia', 'idempotencia', 'solicitudes_diferidas'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', v_tabla);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- Catálogos e información pública: solo SELECT para authenticated.
-- Las escrituras las hace únicamente el backend (rol postgres).
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  -- especialidades no tiene columna activo: lectura completa del catálogo.
  DROP POLICY IF EXISTS leer_especialidades ON public.especialidades;
  CREATE POLICY leer_especialidades ON public.especialidades
    FOR SELECT TO authenticated USING (true);

  DROP POLICY IF EXISTS leer_plantillas ON public.plantillas_agenda;
  CREATE POLICY leer_plantillas ON public.plantillas_agenda
    FOR SELECT TO authenticated USING (activo);

  DROP POLICY IF EXISTS leer_info_posta ON public.info_posta;
  CREATE POLICY leer_info_posta ON public.info_posta
    FOR SELECT TO authenticated USING (activo);

  DROP POLICY IF EXISTS leer_rondas ON public.rondas_medicas;
  CREATE POLICY leer_rondas ON public.rondas_medicas
    FOR SELECT TO authenticated USING (activo);

  DROP POLICY IF EXISTS leer_contactos ON public.contactos_emergencia;
  CREATE POLICY leer_contactos ON public.contactos_emergencia
    FOR SELECT TO authenticated USING (activo);
END $$;

-- ---------------------------------------------------------------------------
-- Tablas sensibles: bloqueo explícito para authenticated.
-- Con USING(false)/WITH CHECK(false) ninguna sesión autenticada vía Supabase
-- Auth puede leer o escribir estos datos; el backend con rol postgres sí.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  v_tabla text;
  v_politica text;
BEGIN
  FOREACH v_tabla IN ARRAY ARRAY[
    'inasistencia_avisos', 'notificaciones',
    'idempotencia', 'solicitudes_diferidas'
  ]
  LOOP
    v_politica := 'sin_acceso_directo_' || v_tabla;
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', v_politica, v_tabla);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR ALL TO authenticated '
      || 'USING (false) WITH CHECK (false)',
      v_politica, v_tabla
    );
  END LOOP;
END $$;

-- Nota: anon NO recibe ninguna política. Si más adelante la app Flutter
-- consulta PostgREST directo, se evaluarían políticas de SELECT explícitas
-- para anon en info_posta, rondas_medicas y contactos_emergencia.

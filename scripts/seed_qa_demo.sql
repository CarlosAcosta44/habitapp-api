-- ============================================================================
-- HabitApp — Script Idempotente de Datos de Prueba (QA / Demostración en Vivo)
-- ============================================================================
-- INSTRUCCIONES:
-- 1. Crea o selecciona 3 cuentas existentes en HabitApp (1 por cada rol).
-- 2. Reemplaza ÚNICAMENTE los 3 correos en el bloque DECLARE de abajo.
-- 3. Ejecuta este script en Supabase SQL Editor (Dashboard → SQL Editor → Run).
-- 4. Es 100% idempotente: puedes ejecutarlo varias veces sin duplicar registros.
-- ============================================================================

DO $$
DECLARE
  -- ── SOLO EDITA ESTOS 3 CORREOS ────────────────────────────────────────────
  v_email_usuario    TEXT := 'usuario.demo@habitapp.com';
  v_email_entrenador TEXT := 'entrenador.demo@habitapp.com';
  v_email_admin      TEXT := 'admin.demo@habitapp.com';
  -- ──────────────────────────────────────────────────────────────────────────

  v_id_usuario       UUID;
  v_id_entrenador_u  UUID;
  v_id_admin_u       UUID;

  v_rol_usuario      UUID;
  v_rol_entrenador   UUID;
  v_rol_admin        UUID;

  v_id_entrenador    UUID;
  v_cat_salud        UUID;
  v_cat_mente        UUID;
  v_cat_deporte      UUID;

  v_hab_agua         UUID;
  v_hab_ejercicio    UUID;
  v_hab_lectura      UUID;
  v_hab_meditacion   UUID;
  v_hab_archivado    UUID;

  v_rutina_1         UUID;
  v_rutina_2         UUID;
  v_reto_inscrito    UUID;
  v_reto_disponible  UUID;
  v_foro_1           UUID;
  v_foro_2           UUID;
  v_dia              INTEGER;
BEGIN
  -- 1. Resolver IDs de los 3 usuarios por correo
  SELECT idusuario INTO v_id_usuario      FROM gestion.usuarios WHERE LOWER(correo) = LOWER(v_email_usuario)    LIMIT 1;
  SELECT idusuario INTO v_id_entrenador_u FROM gestion.usuarios WHERE LOWER(correo) = LOWER(v_email_entrenador) LIMIT 1;
  SELECT idusuario INTO v_id_admin_u      FROM gestion.usuarios WHERE LOWER(correo) = LOWER(v_email_admin)      LIMIT 1;

  IF v_id_usuario IS NULL THEN
    RAISE EXCEPTION 'No se encontró el usuario con correo: %', v_email_usuario;
  END IF;
  IF v_id_entrenador_u IS NULL THEN
    RAISE EXCEPTION 'No se encontró el entrenador con correo: %', v_email_entrenador;
  END IF;
  IF v_id_admin_u IS NULL THEN
    RAISE EXCEPTION 'No se encontró el administrador con correo: %', v_email_admin;
  END IF;

  -- 2. Resolver IDs de roles
  SELECT idrol INTO v_rol_usuario    FROM gestion.roles WHERE UPPER(nombrerol) IN ('USUARIO', 'USER') LIMIT 1;
  SELECT idrol INTO v_rol_entrenador FROM gestion.roles WHERE UPPER(nombrerol) IN ('ENTRENADOR', 'TRAINER') LIMIT 1;
  SELECT idrol INTO v_rol_admin      FROM gestion.roles WHERE UPPER(nombrerol) IN ('ADMINISTRADOR', 'ADMIN') LIMIT 1;

  -- 3. Asegurar roles, estado Activo y perfil completo (género + fecha nacimiento)
  UPDATE gestion.usuarios
     SET idrol = COALESCE(v_rol_usuario, idrol),
         estado_cuenta = 'Activo',
         genero = COALESCE(genero, 'Masculino'),
         fechanacimiento = COALESCE(fechanacimiento, DATE '1999-05-15'),
         puntostotales = GREATEST(puntostotales, 320)
   WHERE idusuario = v_id_usuario;

  UPDATE gestion.usuarios
     SET idrol = COALESCE(v_rol_entrenador, idrol),
         estado_cuenta = 'Activo',
         genero = COALESCE(genero, 'Femenino'),
         fechanacimiento = COALESCE(fechanacimiento, DATE '1992-08-20'),
         puntostotales = GREATEST(puntostotales, 540)
   WHERE idusuario = v_id_entrenador_u;

  UPDATE gestion.usuarios
     SET idrol = COALESCE(v_rol_admin, idrol),
         estado_cuenta = 'Activo',
         genero = COALESCE(genero, 'Masculino'),
         fechanacimiento = COALESCE(fechanacimiento, DATE '1990-01-10'),
         puntostotales = GREATEST(puntostotales, 800)
   WHERE idusuario = v_id_admin_u;

  -- 4. Asegurar perfil de Entrenador y Administrador
  SELECT identrenador INTO v_id_entrenador
    FROM seguimiento.entrenadores
   WHERE idusuario = v_id_entrenador_u
   LIMIT 1;

  IF v_id_entrenador IS NULL THEN
    INSERT INTO seguimiento.entrenadores (especialidad, certificacion, experiencia, idusuario)
    VALUES ('Hábitos Saludables y Mindfulness', 'Certificación Internacional Coaching Wellness', 6, v_id_entrenador_u)
    RETURNING identrenador INTO v_id_entrenador;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM gestion.administradores WHERE idusuario = v_id_admin_u) THEN
    INSERT INTO gestion.administradores (nivelacceso, idusuario)
    VALUES ('SuperAdmin', v_id_admin_u);
  END IF;

  -- 5. Resolver categorías existentes
  SELECT idcategoria INTO v_cat_salud   FROM seguimiento.categorias_habitos ORDER BY nombre LIMIT 1;
  SELECT idcategoria INTO v_cat_deporte FROM seguimiento.categorias_habitos WHERE LOWER(nombre) LIKE '%deport%' OR LOWER(nombre) LIKE '%ejerc%' LIMIT 1;
  SELECT idcategoria INTO v_cat_mente   FROM seguimiento.categorias_habitos WHERE LOWER(nombre) LIKE '%ment%' OR LOWER(nombre) LIKE '%lect%' LIMIT 1;
  v_cat_deporte := COALESCE(v_cat_deporte, v_cat_salud);
  v_cat_mente   := COALESCE(v_cat_mente, v_cat_salud);

  -- 6. Hábitos activos (4) + 1 archivado para el Usuario Demo
  SELECT idhabito INTO v_hab_agua FROM seguimiento.habitos
   WHERE idusuario = v_id_usuario AND nombre = 'Beber 2L de agua' LIMIT 1;
  IF v_hab_agua IS NULL THEN
    INSERT INTO seguimiento.habitos (nombre, descripcion, fechainicio, estado, puntos, idusuario, idcategoria, meta_diaria, unidad_medida, dias_semana)
    VALUES ('Beber 2L de agua', 'Hidratación constante durante el día', CURRENT_DATE - 14, 'Activo', 10, v_id_usuario, v_cat_salud, 8, 'vasos', '{1,2,3,4,5,6,7}')
    RETURNING idhabito INTO v_hab_agua;
  END IF;

  SELECT idhabito INTO v_hab_ejercicio FROM seguimiento.habitos
   WHERE idusuario = v_id_usuario AND nombre = 'Rutina de ejercicio 30 min' LIMIT 1;
  IF v_hab_ejercicio IS NULL THEN
    INSERT INTO seguimiento.habitos (nombre, descripcion, fechainicio, estado, puntos, idusuario, idcategoria, meta_diaria, unidad_medida, dias_semana)
    VALUES ('Rutina de ejercicio 30 min', 'Cardio o fuerza moderada', CURRENT_DATE - 14, 'Activo', 15, v_id_usuario, v_cat_deporte, 1, 'sesión', '{1,2,3,4,5,6,7}')
    RETURNING idhabito INTO v_hab_ejercicio;
  END IF;

  SELECT idhabito INTO v_hab_lectura FROM seguimiento.habitos
   WHERE idusuario = v_id_usuario AND nombre = 'Leer 20 páginas' LIMIT 1;
  IF v_hab_lectura IS NULL THEN
    INSERT INTO seguimiento.habitos (nombre, descripcion, fechainicio, estado, puntos, idusuario, idcategoria, meta_diaria, unidad_medida, dias_semana)
    VALUES ('Leer 20 páginas', 'Lectura enfocada antes de dormir', CURRENT_DATE - 10, 'Activo', 10, v_id_usuario, v_cat_mente, 20, 'páginas', '{1,2,3,4,5,6,7}')
    RETURNING idhabito INTO v_hab_lectura;
  END IF;

  SELECT idhabito INTO v_hab_meditacion FROM seguimiento.habitos
   WHERE idusuario = v_id_usuario AND nombre = 'Meditación guiada 10 min' LIMIT 1;
  IF v_hab_meditacion IS NULL THEN
    INSERT INTO seguimiento.habitos (nombre, descripcion, fechainicio, estado, puntos, idusuario, idcategoria, meta_diaria, unidad_medida, dias_semana)
    VALUES ('Meditación guiada 10 min', 'Respiración consciente al despertar', CURRENT_DATE - 7, 'Activo', 10, v_id_usuario, v_cat_mente, 1, 'sesión', '{1,2,3,4,5,6,7}')
    RETURNING idhabito INTO v_hab_meditacion;
  END IF;

  SELECT idhabito INTO v_hab_archivado FROM seguimiento.habitos
   WHERE idusuario = v_id_usuario AND nombre = 'Reducir café nocturno' LIMIT 1;
  IF v_hab_archivado IS NULL THEN
    INSERT INTO seguimiento.habitos (nombre, descripcion, fechainicio, fechafin, estado, puntos, idusuario, idcategoria, meta_diaria, unidad_medida, dias_semana)
    VALUES ('Reducir café nocturno', 'Hábito completado y archivado para demo', CURRENT_DATE - 30, CURRENT_DATE - 5, 'Inactivo', 10, v_id_usuario, v_cat_salud, 1, 'veces', '{1,2,3,4,5,6,7}')
    RETURNING idhabito INTO v_hab_archivado;
  END IF;

  -- 7. Registros de los últimos 5 días (para rachas vivas, heatmap y gráficas de Progreso)
  FOR v_dia IN 0..4 LOOP
    IF NOT EXISTS (
      SELECT 1 FROM seguimiento.registro_habitos
       WHERE idhabito = v_hab_agua AND fecha = CURRENT_DATE - v_dia
    ) THEN
      INSERT INTO seguimiento.registro_habitos (fecha, completado, puntos_ganados, observacion, idhabito, idusuario, progreso_actual)
      VALUES (CURRENT_DATE - v_dia, true, 10, 'Meta de hidratación cumplida', v_hab_agua, v_id_usuario, 8);
    END IF;

    IF v_dia BETWEEN 1 AND 3 AND NOT EXISTS (
      SELECT 1 FROM seguimiento.registro_habitos
       WHERE idhabito = v_hab_ejercicio AND fecha = CURRENT_DATE - v_dia
    ) THEN
      INSERT INTO seguimiento.registro_habitos (fecha, completado, puntos_ganados, observacion, idhabito, idusuario, progreso_actual)
      VALUES (CURRENT_DATE - v_dia, true, 15, 'Sesión completada', v_hab_ejercicio, v_id_usuario, 1);
    END IF;

    IF v_dia IN (1, 2) AND NOT EXISTS (
      SELECT 1 FROM seguimiento.registro_habitos
       WHERE idhabito = v_hab_lectura AND fecha = CURRENT_DATE - v_dia
    ) THEN
      INSERT INTO seguimiento.registro_habitos (fecha, completado, puntos_ganados, observacion, idhabito, idusuario, progreso_actual)
      VALUES (CURRENT_DATE - v_dia, true, 10, 'Lectura nocturna', v_hab_lectura, v_id_usuario, 20);
    END IF;
  END LOOP;

  -- 8. Vincular Usuario ↔ Entrenador + crear 2 rutinas y asignar 1
  IF NOT EXISTS (
    SELECT 1 FROM seguimiento.usuario_entrenador
     WHERE idusuario = v_id_usuario AND identrenador = v_id_entrenador
  ) THEN
    INSERT INTO seguimiento.usuario_entrenador (idusuario, identrenador, fechainicio)
    VALUES (v_id_usuario, v_id_entrenador, CURRENT_DATE - 7);
  END IF;

  SELECT idrutina INTO v_rutina_1 FROM seguimiento.rutinas
   WHERE identrenador = v_id_entrenador AND objetivo = 'Plan Energía Matutina 21 Días' LIMIT 1;
  IF v_rutina_1 IS NULL THEN
    INSERT INTO seguimiento.rutinas (tipo, descripcion, duracion, objetivo, nivel, identrenador)
    VALUES ('Bienestar', 'Rutina integral de hidratación, estiramiento y enfoque mental.', 21, 'Plan Energía Matutina 21 Días', 'Intermedio', v_id_entrenador)
    RETURNING idrutina INTO v_rutina_1;
  END IF;

  SELECT idrutina INTO v_rutina_2 FROM seguimiento.rutinas
   WHERE identrenador = v_id_entrenador AND objetivo = 'Desconexión Digital Nocturna' LIMIT 1;
  IF v_rutina_2 IS NULL THEN
    INSERT INTO seguimiento.rutinas (tipo, descripcion, duracion, objetivo, nivel, identrenador)
    VALUES ('Descanso', 'Higiene del sueño y lectura sin pantallas 1 hora antes de dormir.', 14, 'Desconexión Digital Nocturna', 'Principiante', v_id_entrenador)
    RETURNING idrutina INTO v_rutina_2;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM seguimiento.usuario_rutina
     WHERE idusuario = v_id_usuario AND idrutina = v_rutina_1
  ) THEN
    INSERT INTO seguimiento.usuario_rutina (idusuario, idrutina, fechainicio, estado)
    VALUES (v_id_usuario, v_rutina_1, CURRENT_DATE - 5, 'Activo');
  END IF;

  -- 9. Retos comunitarios (1 inscrito + 1 disponible)
  SELECT idreto INTO v_reto_inscrito FROM comunidad.retos
   WHERE titulo = 'Reto Hidratación 7 Días (QA)' LIMIT 1;
  IF v_reto_inscrito IS NULL THEN
    INSERT INTO comunidad.retos (titulo, descripcion, puntos_recompensa, icono, fechainicio, fechafin, estado, idusuario_creador)
    VALUES ('Reto Hidratación 7 Días (QA)', 'Cumple tu meta diaria de agua durante 7 días seguidos.', 100, '💧', CURRENT_DATE - 2, CURRENT_DATE + 12, 'Activo', v_id_entrenador_u)
    RETURNING idreto INTO v_reto_inscrito;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM comunidad.usuario_reto
     WHERE idusuario = v_id_usuario AND idreto = v_reto_inscrito
  ) THEN
    INSERT INTO comunidad.usuario_reto (idusuario, idreto, fechainscripcion, estado)
    VALUES (v_id_usuario, v_reto_inscrito, CURRENT_DATE - 2, 'En Curso');
  END IF;

  SELECT idreto INTO v_reto_disponible FROM comunidad.retos
   WHERE titulo = 'Reto Caminata Activa 14 Días (QA)' LIMIT 1;
  IF v_reto_disponible IS NULL THEN
    INSERT INTO comunidad.retos (titulo, descripcion, puntos_recompensa, icono, fechainicio, fechafin, estado, idusuario_creador)
    VALUES ('Reto Caminata Activa 14 Días (QA)', 'Camina al menos 30 minutos diarios y registra tu progreso.', 150, '🏃', CURRENT_DATE, CURRENT_DATE + 14, 'Activo', v_id_entrenador_u)
    RETURNING idreto INTO v_reto_disponible;
  END IF;

  -- 10. Foros comunitarios y comentarios (para Comunidad y Moderación Admin)
  SELECT idforo INTO v_foro_1 FROM comunidad.foros
   WHERE titulo = 'Consejos para mantener la racha en fines de semana' LIMIT 1;
  IF v_foro_1 IS NULL THEN
    INSERT INTO comunidad.foros (titulo, descripcion, categoria, idusuario)
    VALUES ('Consejos para mantener la racha en fines de semana', '¿Qué estrategias les funcionan mejor para no perder consistencia sábado y domingo?', 'Bienestar', v_id_usuario)
    RETURNING idforo INTO v_foro_1;
  END IF;

  SELECT idforo INTO v_foro_2 FROM comunidad.foros
   WHERE titulo = 'Hilo de prueba para moderación QA' LIMIT 1;
  IF v_foro_2 IS NULL THEN
    INSERT INTO comunidad.foros (titulo, descripcion, categoria, idusuario)
    VALUES ('Hilo de prueba para moderación QA', 'Publicación de ejemplo creada para validar eliminación desde el Panel de Administración.', 'General', v_id_usuario)
    RETURNING idforo INTO v_foro_2;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM comunidad.comentarios WHERE idforo = v_foro_1 AND idusuario = v_id_entrenador_u) THEN
    INSERT INTO comunidad.comentarios (contenido, idforo, idusuario)
    VALUES ('Programar recordatorios 30 minutos más tarde los fines de semana ayuda muchísimo a sostener el hábito.', v_foro_1, v_id_entrenador_u);
  END IF;

  -- 11. Notificación de ejemplo para el Usuario Demo
  IF NOT EXISTS (
    SELECT 1 FROM gestion.notificaciones
     WHERE idusuario = v_id_usuario AND titulo = 'Nueva rutina asignada'
  ) THEN
    INSERT INTO gestion.notificaciones (titulo, mensaje, tipo, leida, idusuario)
    VALUES ('Nueva rutina asignada', 'Tu entrenador te asignó el Plan Energía Matutina 21 Días.', 'Recomendación', false, v_id_usuario);
  END IF;

  RAISE NOTICE '✅ Seed QA completado exitosamente para Usuario (%), Entrenador (%) y Admin (%).',
    v_email_usuario, v_email_entrenador, v_email_admin;
END $$;


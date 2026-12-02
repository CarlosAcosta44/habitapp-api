/*============================================================================
  ROW LEVEL SECURITY (RLS) Y POLÍTICAS DE ACCESO — HABITAPP (34 TABLAS)
  Arquitectura:
  - Backend centralizado (habitapp-api NestJS) opera con rol `service_role` (BYPASSRLS).
  - RLS activo en las 34 tablas de `comunidad` (13), `gestion` (11) y `seguimiento` (10)
    como defensa en profundidad ante cualquier acceso directo por PostgREST (`anon` / `authenticated`).
============================================================================*/

/*============================================================================
  1. HABILITACIÓN DE ROW LEVEL SECURITY EN LAS 34 TABLAS
============================================================================*/

-- Esquema: comunidad (13 tablas)
ALTER TABLE comunidad.administrador_articulo ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.articulos ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.comentarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.foro_administrador ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.foros ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.habitos_publicados ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.reacciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.reto_tareas ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.retos ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.usuario_foro ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.usuario_reto ENABLE ROW LEVEL SECURITY;
ALTER TABLE comunidad.usuario_tarea_progreso ENABLE ROW LEVEL SECURITY;

-- Esquema: gestion (11 tablas)
ALTER TABLE gestion.administradores ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.amigos ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.historial_puntos ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.identidades ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.logros ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.notificaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.refresh_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.usuario_logro ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.usuarios ENABLE ROW LEVEL SECURITY;
ALTER TABLE gestion.verificacion_tokens ENABLE ROW LEVEL SECURITY;

-- Esquema: seguimiento (10 tablas)
ALTER TABLE seguimiento.categorias_habitos ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.entrenadores ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.habitos ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.perfil_salud ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.recordatorios ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.registro_habitos ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.rutinas ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.seguimientos ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.usuario_entrenador ENABLE ROW LEVEL SECURITY;
ALTER TABLE seguimiento.usuario_rutina ENABLE ROW LEVEL SECURITY;


/*============================================================================
  2. POLÍTICAS RLS — ESQUEMA: COMUNIDAD (13 TABLAS)
============================================================================*/

-- 2.1. comunidad.administrador_articulo
CREATE POLICY "AdminArticulo: Solo Admin gestiona"
  ON comunidad.administrador_articulo
  USING (gestion.es_admin());

-- 2.2. comunidad.articulos
CREATE POLICY "Foros/Artic: Gestión Admin art"
  ON comunidad.articulos
  USING (gestion.es_admin());

CREATE POLICY "Foros/Artic: Lectura pública art"
  ON comunidad.articulos FOR SELECT
  USING (true);

-- 2.3. comunidad.comentarios
CREATE POLICY "Comentarios: Admin puede MODERAR (borrar)"
  ON comunidad.comentarios FOR DELETE
  USING (gestion.es_admin());

CREATE POLICY "Comentarios: Autor gestiona su comentario"
  ON comunidad.comentarios
  USING ((auth.uid() = idusuario));

CREATE POLICY "Comentarios: Lectura pública"
  ON comunidad.comentarios FOR SELECT
  USING (true);

-- 2.4. comunidad.foro_administrador
CREATE POLICY "ForoAdmin: Solo Admin gestiona"
  ON comunidad.foro_administrador
  USING (gestion.es_admin());

-- 2.5. comunidad.foros
CREATE POLICY "Foros/Artic: Gestión Admin"
  ON comunidad.foros
  USING (gestion.es_admin());

CREATE POLICY "Foros/Artic: Lectura pública"
  ON comunidad.foros FOR SELECT
  USING (true);

-- 2.6. comunidad.habitos_publicados
CREATE POLICY "Lectura pública de hábitos"
  ON comunidad.habitos_publicados FOR SELECT
  USING (true);

CREATE POLICY "Insertar hábitos"
  ON comunidad.habitos_publicados FOR INSERT
  WITH CHECK ((auth.uid() = idusuario));

CREATE POLICY "Modificar propios hábitos"
  ON comunidad.habitos_publicados FOR UPDATE
  USING ((auth.uid() = idusuario));

CREATE POLICY "Actualizar conteo de clones"
  ON comunidad.habitos_publicados FOR UPDATE
  USING (true);

CREATE POLICY "Eliminar propios hábitos"
  ON comunidad.habitos_publicados FOR DELETE
  USING ((auth.uid() = idusuario));

-- 2.7. comunidad.quotes
CREATE POLICY "Permitir lectura de frases a todos"
  ON comunidad.quotes FOR SELECT
  USING (true);

-- 2.8. comunidad.reacciones
CREATE POLICY "Reacciones: Dueño gestiona reacción"
  ON comunidad.reacciones
  USING ((auth.uid() = idusuario));

CREATE POLICY "Reacciones: Lectura pública"
  ON comunidad.reacciones FOR SELECT
  USING (true);

-- 2.9. comunidad.reto_tareas
CREATE POLICY "RetoTareas: Admin gestiona"
  ON comunidad.reto_tareas
  USING (gestion.es_admin());

CREATE POLICY "RetoTareas: Lectura publica"
  ON comunidad.reto_tareas FOR SELECT
  USING (true);

-- 2.10. comunidad.retos
CREATE POLICY "Retos: Admin gestiona"
  ON comunidad.retos
  USING (gestion.es_admin());

CREATE POLICY "Retos: Lectura publica"
  ON comunidad.retos FOR SELECT
  USING (true);

-- 2.11. comunidad.usuario_foro
CREATE POLICY "Foro_User: Acceso implicado/Admin"
  ON comunidad.usuario_foro
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

-- 2.12. comunidad.usuario_reto
CREATE POLICY "Usuario Reto: lectura publica"
  ON comunidad.usuario_reto FOR SELECT
  USING (true);

CREATE POLICY "UsuarioReto: Dueño ve su participacion"
  ON comunidad.usuario_reto FOR SELECT
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioReto: Dueño se inscribe"
  ON comunidad.usuario_reto FOR INSERT
  WITH CHECK (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioReto: Dueño actualiza"
  ON comunidad.usuario_reto FOR UPDATE
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioReto: Dueño o admin elimina"
  ON comunidad.usuario_reto FOR DELETE
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

-- 2.13. comunidad.usuario_tarea_progreso
CREATE POLICY "TareaProgreso: Dueño ve su progreso"
  ON comunidad.usuario_tarea_progreso FOR SELECT
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "TareaProgreso: Dueño registra progreso"
  ON comunidad.usuario_tarea_progreso FOR INSERT
  WITH CHECK (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "TareaProgreso: Dueño actualiza"
  ON comunidad.usuario_tarea_progreso FOR UPDATE
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "TareaProgreso: Dueño o admin elimina"
  ON comunidad.usuario_tarea_progreso FOR DELETE
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));


/*============================================================================
  3. POLÍTICAS RLS — ESQUEMA: GESTION (11 TABLAS)
============================================================================*/

-- 3.1. gestion.administradores
CREATE POLICY "Admins: Solo Admin gestiona admins"
  ON gestion.administradores
  USING (gestion.es_admin());

-- 3.2. gestion.amigos
CREATE POLICY "Amigos: Participantes ven la relacion"
  ON gestion.amigos FOR SELECT
  USING (((auth.uid() = idusuario_solicitante) OR (auth.uid() = idusuario_receptor) OR gestion.es_admin()));

CREATE POLICY "Amigos: Solicitante crea solicitud"
  ON gestion.amigos FOR INSERT
  WITH CHECK ((auth.uid() = idusuario_solicitante));

CREATE POLICY "Amigos: Participantes actualizan estado"
  ON gestion.amigos FOR UPDATE
  USING (((auth.uid() = idusuario_solicitante) OR (auth.uid() = idusuario_receptor) OR gestion.es_admin()));

CREATE POLICY "Amigos: Participantes o admin eliminan"
  ON gestion.amigos FOR DELETE
  USING (((auth.uid() = idusuario_solicitante) OR (auth.uid() = idusuario_receptor) OR gestion.es_admin()));

-- 3.3. gestion.historial_puntos
CREATE POLICY "Puntos: Admin gestiona todo"
  ON gestion.historial_puntos
  USING (gestion.es_admin());

CREATE POLICY "Puntos: Dueño ve sus puntos"
  ON gestion.historial_puntos FOR SELECT
  USING ((auth.uid() = idusuario));

-- 3.4. gestion.identidades
CREATE POLICY "Identidades: Dueño ve sus identidades"
  ON gestion.identidades FOR SELECT
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "Identidades: Solo Admin o sistema gestiona"
  ON gestion.identidades
  USING (gestion.es_admin());

-- 3.5. gestion.logros
CREATE POLICY "Logros: Admin gestiona catalogo"
  ON gestion.logros
  USING (gestion.es_admin());

CREATE POLICY "Logros: Lectura publica"
  ON gestion.logros FOR SELECT
  USING (true);

-- 3.6. gestion.notificaciones
CREATE POLICY "Notif: Admin gestiona todo"
  ON gestion.notificaciones
  USING (gestion.es_admin());

CREATE POLICY "Notif: Dueño gestiona sus notif"
  ON gestion.notificaciones
  USING ((auth.uid() = idusuario));

-- 3.7. gestion.refresh_tokens
CREATE POLICY "RefreshTokens: Solo sistema (service_role)"
  ON gestion.refresh_tokens
  USING (false);

-- 3.8. gestion.roles
CREATE POLICY "Roles: Gestión total Admin"
  ON gestion.roles
  USING (gestion.es_admin());

CREATE POLICY "Roles: Lectura pública"
  ON gestion.roles FOR SELECT
  USING (true);

-- 3.9. gestion.usuario_logro
CREATE POLICY "Usuario Logros: lectura publica"
  ON gestion.usuario_logro FOR SELECT
  USING (true);

CREATE POLICY "UsuarioLogro: Dueño ve sus logros"
  ON gestion.usuario_logro FOR SELECT
  USING (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioLogro: Sistema y admin insertan"
  ON gestion.usuario_logro FOR INSERT
  WITH CHECK (((auth.uid() = idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioLogro: Admin gestiona"
  ON gestion.usuario_logro FOR UPDATE
  USING (gestion.es_admin());

CREATE POLICY "UsuarioLogro: Admin elimina"
  ON gestion.usuario_logro FOR DELETE
  USING (gestion.es_admin());

-- 3.10. gestion.usuarios
CREATE POLICY "Usuarios: Admin gestiona todo"
  ON gestion.usuarios
  USING (gestion.es_admin());

CREATE POLICY "Usuarios: Dueño gestiona su perfil"
  ON gestion.usuarios
  USING ((auth.uid() = idusuario));

CREATE POLICY "Usuarios: Entrenador ve a sus pupilos"
  ON gestion.usuarios FOR SELECT
  USING (seguimiento.es_entrenador_de(idusuario));

-- 3.11. gestion.verificacion_tokens
CREATE POLICY "VerificacionTokens: Solo sistema (service_role)"
  ON gestion.verificacion_tokens
  USING (false);


/*============================================================================
  4. POLÍTICAS RLS — ESQUEMA: SEGUIMIENTO (10 TABLAS)
============================================================================*/

-- 4.1. seguimiento.categorias_habitos
CREATE POLICY "Categorias: Gestión Admin"
  ON seguimiento.categorias_habitos
  USING (gestion.es_admin());

CREATE POLICY "Categorias: Lectura pública"
  ON seguimiento.categorias_habitos FOR SELECT
  USING (true);

-- 4.2. seguimiento.entrenadores
CREATE POLICY "Entrenadores: Gestión Admin"
  ON seguimiento.entrenadores
  USING (gestion.es_admin());

CREATE POLICY "Entrenadores: Lectura pública"
  ON seguimiento.entrenadores FOR SELECT
  USING (true);

-- 4.3. seguimiento.habitos
CREATE POLICY "Habitos: Admin gestiona todo"
  ON seguimiento.habitos
  USING (gestion.es_admin());

CREATE POLICY "Habitos: Dueño gestiona sus habitos"
  ON seguimiento.habitos
  USING ((auth.uid() = idusuario));

CREATE POLICY "Habitos: Entrenador ve habitos de pupilo"
  ON seguimiento.habitos FOR SELECT
  USING (seguimiento.es_entrenador_de(idusuario));

-- 4.4. seguimiento.perfil_salud
CREATE POLICY "Salud: Admin gestiona"
  ON seguimiento.perfil_salud
  USING (gestion.es_admin());

CREATE POLICY "Salud: Dueño gestiona"
  ON seguimiento.perfil_salud
  USING ((auth.uid() = idusuario));

CREATE POLICY "Salud: Entrenador ve salud de pupilo"
  ON seguimiento.perfil_salud FOR SELECT
  USING (seguimiento.es_entrenador_de(idusuario));

-- 4.5. seguimiento.recordatorios
CREATE POLICY "Recordatorios: Acceso dueño"
  ON seguimiento.recordatorios
  USING ((EXISTS (
    SELECT 1
    FROM seguimiento.habitos h
    WHERE ((h.idhabito = recordatorios.idhabito) AND (h.idusuario = auth.uid()))
  )));

-- 4.6. seguimiento.registro_habitos
CREATE POLICY "Registros: Admin gestiona todo"
  ON seguimiento.registro_habitos
  USING (gestion.es_admin());

CREATE POLICY "Registros: Dueño gestiona"
  ON seguimiento.registro_habitos
  USING ((auth.uid() = idusuario));

CREATE POLICY "Registros: Entrenador ve registros de pupilo"
  ON seguimiento.registro_habitos FOR SELECT
  USING (seguimiento.es_entrenador_de(idusuario));

-- 4.7. seguimiento.rutinas
CREATE POLICY "Rutinas: Admin gestiona todo"
  ON seguimiento.rutinas
  USING (gestion.es_admin());

CREATE POLICY "Rutinas: Entrenador gestiona sus rutinas"
  ON seguimiento.rutinas
  USING ((EXISTS (
    SELECT 1
    FROM seguimiento.entrenadores e
    WHERE ((e.identrenador = rutinas.identrenador) AND (e.idusuario = auth.uid()))
  )));

CREATE POLICY "Rutinas: Usuario ve su rutina"
  ON seguimiento.rutinas FOR SELECT
  USING ((EXISTS (
    SELECT 1
    FROM seguimiento.usuario_rutina ur
    WHERE ((ur.idrutina = rutinas.idrutina) AND (ur.idusuario = auth.uid()))
  )));

-- 4.8. seguimiento.seguimientos
CREATE POLICY "Seguimientos: Usuario ve sus reportes"
  ON seguimiento.seguimientos FOR SELECT
  USING (((auth.uid() = idusuario) OR seguimiento.es_entrenador_de(idusuario) OR gestion.es_admin()));

CREATE POLICY "Seguimientos: Entrenador crea seguimiento"
  ON seguimiento.seguimientos FOR INSERT
  WITH CHECK (((EXISTS (
    SELECT 1
    FROM seguimiento.entrenadores e
    WHERE ((e.identrenador = seguimientos.identrenador) AND (e.idusuario = auth.uid()))
  )) OR gestion.es_admin()));

CREATE POLICY "Seguimientos: Entrenador autor actualiza"
  ON seguimiento.seguimientos FOR UPDATE
  USING (((EXISTS (
    SELECT 1
    FROM seguimiento.entrenadores e
    WHERE ((e.identrenador = seguimientos.identrenador) AND (e.idusuario = auth.uid()))
  )) OR gestion.es_admin()));

CREATE POLICY "Seguimientos: Entrenador autor o admin elimina"
  ON seguimiento.seguimientos FOR DELETE
  USING (((EXISTS (
    SELECT 1
    FROM seguimiento.entrenadores e
    WHERE ((e.identrenador = seguimientos.identrenador) AND (e.idusuario = auth.uid()))
  )) OR gestion.es_admin()));

-- 4.9. seguimiento.usuario_entrenador
CREATE POLICY "Relacion: Acceso partes implicadas"
  ON seguimiento.usuario_entrenador
  USING (((auth.uid() = idusuario) OR (EXISTS (
    SELECT 1
    FROM seguimiento.entrenadores e
    WHERE ((e.identrenador = usuario_entrenador.identrenador) AND (e.idusuario = auth.uid()))
  )) OR gestion.es_admin()));

-- 4.10. seguimiento.usuario_rutina
CREATE POLICY "UsuarioRutina: Usuario ve sus rutinas"
  ON seguimiento.usuario_rutina FOR SELECT
  USING (((auth.uid() = idusuario) OR seguimiento.es_entrenador_de(idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioRutina: Entrenador asigna rutina"
  ON seguimiento.usuario_rutina FOR INSERT
  WITH CHECK (((EXISTS (
    SELECT 1
    FROM (seguimiento.rutinas r
      JOIN seguimiento.entrenadores e ON ((e.identrenador = r.identrenador)))
    WHERE ((r.idrutina = usuario_rutina.idrutina) AND (e.idusuario = auth.uid()))
  )) OR gestion.es_admin()));

CREATE POLICY "UsuarioRutina: Usuario o entrenador actualiza"
  ON seguimiento.usuario_rutina FOR UPDATE
  USING (((auth.uid() = idusuario) OR seguimiento.es_entrenador_de(idusuario) OR gestion.es_admin()));

CREATE POLICY "UsuarioRutina: Admin elimina asignacion"
  ON seguimiento.usuario_rutina FOR DELETE
  USING (gestion.es_admin());

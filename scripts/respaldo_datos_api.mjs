// scripts/respaldo_datos_api.mjs — Exporta e inspecciona las 34 tablas de negocio (gestion, seguimiento, comunidad)
// Genera un volcado SQL completo compatible con PostgreSQL 15+ (DDL de migraciones + INSERTs de las 34 tablas)
// y un manifiesto JSON de validación con conteos por tabla y sumas de control (TR-01 y TR-02).
import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';

const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !supabaseKey) {
  console.error('Error: SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY son requeridos.');
  process.exit(1);
}

const sb = createClient(supabaseUrl, supabaseKey);

// Orden topológico de las 34 tablas para respetar llaves foráneas durante la carga/migración
const TABLAS_ORDENADAS = [
  ['gestion', 'roles'],
  ['gestion', 'usuarios'],
  ['gestion', 'administradores'],
  ['gestion', 'identidades'],
  ['gestion', 'refresh_tokens'],
  ['gestion', 'verificacion_tokens'],
  ['gestion', 'amigos'],
  ['gestion', 'logros'],
  ['gestion', 'usuario_logro'],
  ['gestion', 'historial_puntos'],
  ['gestion', 'notificaciones'],
  ['seguimiento', 'categorias_habitos'],
  ['seguimiento', 'entrenadores'],
  ['seguimiento', 'usuario_entrenador'],
  ['seguimiento', 'perfil_salud'],
  ['seguimiento', 'habitos'],
  ['seguimiento', 'recordatorios'],
  ['seguimiento', 'registro_habitos'],
  ['seguimiento', 'rutinas'],
  ['seguimiento', 'usuario_rutina'],
  ['seguimiento', 'seguimientos'],
  ['comunidad', 'articulos'],
  ['comunidad', 'administrador_articulo'],
  ['comunidad', 'foros'],
  ['comunidad', 'foro_administrador'],
  ['comunidad', 'usuario_foro'],
  ['comunidad', 'comentarios'],
  ['comunidad', 'reacciones'],
  ['comunidad', 'habitos_publicados'],
  ['comunidad', 'quotes'],
  ['comunidad', 'retos'],
  ['comunidad', 'reto_tareas'],
  ['comunidad', 'usuario_reto'],
  ['comunidad', 'usuario_tarea_progreso'],
];

function formatSqlValue(val) {
  if (val === null || val === undefined) return 'NULL';
  if (typeof val === 'boolean') return val ? 'TRUE' : 'FALSE';
  if (typeof val === 'number') return Number.isFinite(val) ? String(val) : 'NULL';
  if (Array.isArray(val)) {
    return `'${ `{${val.map((v) => String(v).replace(/"/g, '\\"')).join(',')}}` }'`;
  }
  if (typeof val === 'object') {
    return `'${JSON.stringify(val).replace(/'/g, "''")}'`;
  }
  return `'${String(val).replace(/'/g, "''")}'`;
}

async function fetchAllRows(schema, table) {
  const rows = [];
  const pageSize = 1000;
  for (let offset = 0; ; offset += pageSize) {
    const { data, error } = await sb
      .schema(schema)
      .from(table)
      .select('*')
      .range(offset, offset + pageSize - 1);
    if (error) throw new Error(`Error leyendo ${schema}.${table}: ${error.message}`);
    if (!data || data.length === 0) break;
    rows.push(...data);
    if (data.length < pageSize) break;
  }
  return rows;
}

const outDir = process.argv[2] || '/tmp/respaldos';
const fechaTag = process.argv[3] || new Date().toISOString().replace(/[-:T]/g, '').slice(0, 13);

const inicio = Date.now();
await mkdir(outDir, { recursive: true });

const migracionesDir = path.resolve('supabase/migrations');
const archivosMigracion = [
  '20261005000001_schemas_and_tables.sql',
  '20261005000002_constraints.sql',
  '20261005000003_indexes.sql',
  '20261005000004_programmable_objects.sql',
  '20261005000005_rls_policies.sql',
];

let sqlOutput = `-- ============================================================================
-- VOLCADO COMPLETO DE BASE DE DATOS HABITAPP (ESQUEMA + DATOS + RLS)
-- Proyecto origen: Supabase Cloud (${supabaseUrl}) — PostgreSQL 15.8
-- Fecha de generación: ${new Date().toISOString()}
-- Compatible con PostgreSQL 15+ estándar (Supabase, Docker, Azure, AWS, Local)
-- ============================================================================

BEGIN;

-- Preparación de roles y función auth.uid() para compatibilidad en PostgreSQL puro fuera de Supabase
CREATE SCHEMA IF NOT EXISTS auth;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'service_role') THEN CREATE ROLE service_role NOLOGIN BYPASSRLS; END IF;
END $$;

`;

for (const archivo of archivosMigracion) {
  const contenido = await readFile(path.join(migracionesDir, archivo), 'utf8');
  sqlOutput += `\n-- ── Migración base: ${archivo} ──\n${contenido}\n`;
}

sqlOutput += `\n-- ============================================================================\n-- DATOS DE DOMINIO (34 TABLAS)\n-- ============================================================================\nSET session_replication_role = 'replica';\n\n`;

const conteosPorTabla = {};
let totalFilas = 0;
let sumaPuntosGanados = 0;
let registrosCompletadosSinPuntos = 0;

for (const [schema, table] of TABLAS_ORDENADAS) {
  const fullName = `${schema}.${table}`;
  const rows = await fetchAllRows(schema, table);
  conteosPorTabla[fullName] = rows.length;
  totalFilas += rows.length;

  if (fullName === 'seguimiento.registro_habitos') {
    for (const r of rows) {
      sumaPuntosGanados += Number(r.puntos_ganados || 0);
      if (r.completado && Number(r.puntos_ganados || 0) === 0) {
        registrosCompletadosSinPuntos += 1;
      }
    }
  }

  if (rows.length > 0) {
    const cols = Object.keys(rows[0]);
    const colList = cols.map((c) => `"${c}"`).join(', ');
    sqlOutput += `-- Tabla: ${fullName} (${rows.length} filas)\n`;
    for (const row of rows) {
      const vals = cols.map((c) => formatSqlValue(row[c])).join(', ');
      sqlOutput += `INSERT INTO ${fullName} (${colList}) VALUES (${vals}) ON CONFLICT DO NOTHING;\n`;
    }
    sqlOutput += '\n';
  }
}

sqlOutput += `SET session_replication_role = 'origin';\nCOMMIT;\n`;

const sqlFile = path.join(outDir, `bd_${fechaTag}.sql`);
const manifestFile = path.join(outDir, `manifiesto_${fechaTag}.json`);

await writeFile(sqlFile, sqlOutput, 'utf8');

const duracionSeg = ((Date.now() - inicio) / 1000).toFixed(2);
const manifiesto = {
  fechaGeneracion: new Date().toISOString(),
  proyectoSupabase: supabaseUrl,
  totalEsquemas: 3,
  totalTablas: TABLAS_ORDENADAS.length,
  totalFilasDominio: totalFilas,
  sumaControlPuntosGanados: sumaPuntosGanados,
  inconsistenciasPuntosCero: registrosCompletadosSinPuntos,
  duracionSegundos: Number(duracionSeg),
  archivoSql: sqlFile,
  bytesSql: Buffer.byteLength(sqlOutput, 'utf8'),
  conteosPorTabla,
};

await writeFile(manifestFile, JSON.stringify(manifiesto, null, 2), 'utf8');
console.log(
  `Volcado de BD completado: ${TABLAS_ORDENADAS.length} tablas, ${totalFilas} filas, suma de control=${sumaPuntosGanados} pts (${(manifiesto.bytesSql / 1024).toFixed(1)} kB) en ${duracionSeg} s`,
);


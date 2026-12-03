// scripts/respaldo_storage.mjs — Descarga el bucket "avatars" de Supabase Storage a ./respaldo_avatars
import 'dotenv/config';
import { createClient } from '@supabase/supabase-js';
import { createHash } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';

const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !supabaseKey) {
  console.error('Error: SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY son requeridos.');
  process.exit(1);
}

const sb = createClient(supabaseUrl, supabaseKey);
const BUCKET = 'avatars';
const SALIDA = process.env.AVATARS_BACKUP_DIR || './respaldo_avatars';

let totalArchivos = 0;
let totalBytes = 0;
const mapaRutas = {};

function sanitizeSegment(seg) {
  if (Buffer.byteLength(seg, 'utf8') <= 180) return seg;
  const hash = createHash('sha256').update(seg).digest('hex').slice(0, 16);
  return `${seg.slice(0, 48)}__${hash}`;
}

function sanitizeRelativePath(relPath) {
  return relPath.split('/').map(sanitizeSegment).join('/');
}

async function copiar(prefijo = '') {
  for (let offset = 0; ; offset += 100) {
    const { data, error } = await sb.storage.from(BUCKET).list(prefijo, { limit: 100, offset });
    if (error) throw error;
    if (!data || data.length === 0) break;

    for (const item of data) {
      if (item.name === '.emptyFolderPlaceholder') continue;
      const rutaOriginal = prefijo ? `${prefijo}/${item.name}` : item.name;
      if (item.id === null) {
        await copiar(rutaOriginal);
        continue;
      }
      const { data: blob, error: e } = await sb.storage.from(BUCKET).download(rutaOriginal);
      if (e) throw e;
      const rutaLocal = sanitizeRelativePath(rutaOriginal);
      mapaRutas[rutaLocal] = rutaOriginal;
      const destino = path.join(SALIDA, rutaLocal);
      await mkdir(path.dirname(destino), { recursive: true });
      const buffer = Buffer.from(await blob.arrayBuffer());
      await writeFile(destino, buffer);
      totalArchivos += 1;
      totalBytes += buffer.length;
    }
    if (data.length < 100) break;
  }
}

const inicio = Date.now();
await mkdir(SALIDA, { recursive: true });
await copiar();
await writeFile(path.join(SALIDA, '_storage_manifest.json'), JSON.stringify(mapaRutas, null, 2), 'utf8');
const duracionMs = Date.now() - inicio;
console.log(
  `Respaldo de avatars completado: ${totalArchivos} archivos (${(totalBytes / 1024).toFixed(1)} kB) en ${(duracionMs / 1000).toFixed(2)} s`,
);

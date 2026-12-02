#!/bin/bash
# scripts/respaldo_bd.sh — Respaldo completo de HabitApp (BD + avatares + SHA-256 + AES-256)
set -euo pipefail

FECHA=${FECHA_TAG:-$(date +%Y%m%d_%H%M)}
PREFIJO=diario; [ "$(date +%u)" = 7 ] && PREFIJO=semanal   # los domingos se guarda copia semanal
DIR=${BACKUP_DIR:-/tmp/respaldos}
mkdir -p "$DIR"

# Cargar variables de .env si existe y no están exportadas
if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

PASSPHRASE="${BACKUP_PASSPHRASE:-HabitApp_SENA_3278641_AES256_Key}"

echo "=== [1/4] Respaldo de Base de Datos (esquemas: gestion, seguimiento, comunidad) ==="
if [ -n "${SUPABASE_DB_URL:-}" ]; then
  pg_dump "$SUPABASE_DB_URL" -F c -n gestion -n seguimiento -n comunidad \
    -f "$DIR/bd_$FECHA.dump"
else
  node scripts/respaldo_datos_api.mjs "$DIR" "$FECHA"
  cp "$DIR/bd_$FECHA.sql" "$DIR/bd_$FECHA.dump"
fi

echo "=== [2/4] Respaldo de Archivos del Bucket 'avatars' (Supabase Storage) ==="
AVATARS_BACKUP_DIR="$DIR/respaldo_avatars" node scripts/respaldo_storage.mjs
tar -czf "$DIR/avatars_$FECHA.tar.gz" -C "$DIR" respaldo_avatars
rm -rf "$DIR/respaldo_avatars"

echo "=== [3/4] Cálculo de Sumas SHA-256 y Cifrado AES-256-CBC (PBKDF2) ==="
cd "$DIR"
for f in "bd_$FECHA.dump" "avatars_$FECHA.tar.gz"; do
  sha256sum "$f" > "$f.sha256"
  BACKUP_PASSPHRASE="$PASSPHRASE" openssl enc -aes-256-cbc -pbkdf2 -salt \
    -in "$f" -out "$f.enc" -pass env:BACKUP_PASSPHRASE
  rm -f "$f"                      # nunca se conserva la copia sin cifrar
done

echo "=== [4/4] Copia fuera de sitio (Azure Blob Storage — si credenciales configuradas) ==="
if [ -n "${AZ_STORAGE_ACCOUNT:-}" ] && [ -n "${AZ_STORAGE_KEY:-}" ]; then
  for f in "bd_$FECHA.dump.enc" "bd_$FECHA.dump.sha256" "avatars_$FECHA.tar.gz.enc" "avatars_$FECHA.tar.gz.sha256"; do
    az storage blob upload --account-name "$AZ_STORAGE_ACCOUNT" --account-key "$AZ_STORAGE_KEY" \
      --container-name respaldos --name "$PREFIJO/$FECHA/$f" --file "$f" --only-show-errors
  done
else
  echo "Modo local/CI: artefactos cifrados generados en $DIR:"
  ls -lh "$DIR"/*"$FECHA"*
fi

[ -n "${CONSERVAR:-1}" ] || rm -rf "$DIR"


#!/bin/bash
# ONDA SONIKA · copia semanal del servidor a OneDrive (rclone, remoto "onedrive")
# Instala: bash copia-onedrive.sh instalar   ·   Ejecuta a mano: bash copia-onedrive.sh
set -e
DEST="onedrive:ONDA SONIKA/COPIAS DE SEGURIDAD"
LOG=/var/log/copia-onedrive.log

if [ "$1" = "instalar" ]; then
  command -v unzip >/dev/null || apt-get install -y unzip
  command -v rclone >/dev/null || curl -fsSL https://rclone.org/install.sh | bash
  cp "$0" /usr/local/bin/copia-onedrive.sh && chmod +x /usr/local/bin/copia-onedrive.sh
  echo "45 4 * * 1 root /usr/local/bin/copia-onedrive.sh >> $LOG 2>&1" > /etc/cron.d/copia-onedrive
  echo "Instalado. Se hará cada lunes a las 4:45."
  exit 0
fi

echo "=== $(date '+%F %T') ==="
VOL=/var/lib/docker/volumes
BK="$VOL/azuracast_backups/_data"
MEDIA=$(ls -d $VOL/azuracast_station_data/_data/*/media 2>/dev/null | head -1)

# 1) Copias de AzuraCast (ajustes, listas, horarios): se guardan las de los últimos 14 días
[ -d "$BK" ] && rclone copy "$BK" "$DEST/azuracast" --max-age 14d --include "*.zip" --include "*.tzst" --include "*.tar.gz"
rclone delete "$DEST/azuracast" --min-age 30d 2>/dev/null || true

# 2) Toda la música, cuñas y anuncios tal como están en la radio (espejo)
[ -n "$MEDIA" ] && rclone sync "$MEDIA" "$DEST/musica" --exclude "10 Dedicatorias/**" --exclude "11 Dedicar cancion/**"

# 3) Servidor de felicitaciones y peticiones (configuración y datos)
rclone sync /opt/dedica "$DEST/dedica" --exclude "certs/**"

echo "OK"

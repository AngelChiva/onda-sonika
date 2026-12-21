#!/bin/bash
# ONDA SONIKA · copia semanal del servidor a OneDrive (rclone, remoto "onedrive")
# Instala: bash copia-onedrive.sh instalar   ·   Ejecuta a mano: bash copia-onedrive.sh
# Aviso: si existe /etc/copia-onedrive.conf con AVISO_URL=<url de healthchecks.io>,
#        avisa de que ha ido bien (y healthchecks manda un correo si falla o si no llega el aviso).
DEST="onedrive:ONDA SONIKA/COPIAS DE SEGURIDAD"
LOG=/var/log/copia-onedrive.log
[ -f /etc/copia-onedrive.conf ] && . /etc/copia-onedrive.conf

if [ "$1" = "instalar" ]; then
  command -v unzip >/dev/null || apt-get install -y unzip
  command -v rclone >/dev/null || curl -fsSL https://rclone.org/install.sh | bash
  cp "$0" /usr/local/bin/copia-onedrive.sh && chmod +x /usr/local/bin/copia-onedrive.sh
  echo "45 4 * * 1 root /bin/bash /usr/local/bin/copia-onedrive.sh >> $LOG 2>&1" > /etc/cron.d/copia-onedrive
  echo "Instalado. Se hará cada lunes a las 4:45."
  exit 0
fi

aviso() { [ -n "$AVISO_URL" ] && curl -fsS -m 15 --retry 3 --data-raw "$2" "$AVISO_URL$1" >/dev/null 2>&1; true; }
fallo() { echo "FALLO: $1"; aviso /fail "ONDA SONIKA - la copia de seguridad ha fallado: $1"; exit 1; }

echo "=== $(date '+%F %T') ==="
aviso /start "inicio"
VOL=/var/lib/docker/volumes
BK="$VOL/azuracast_backups/_data"
MEDIA=$(ls -d $VOL/azuracast_station_data/_data/*/media 2>/dev/null | head -1)

# 0) Comprobaciones: la copia diaria de AzuraCast existe y es reciente (menos de 2 días)
[ -d "$BK" ] || fallo "no encuentro la carpeta de copias de AzuraCast"
[ -n "$(find "$BK" -maxdepth 1 -type f -mtime -2 2>/dev/null)" ] || fallo "AzuraCast no ha hecho su copia diaria en los últimos 2 días"
[ -n "$MEDIA" ] || fallo "no encuentro la carpeta de música"
rclone lsd onedrive: >/dev/null 2>&1 || fallo "no puedo entrar en OneDrive (puede que haya que volver a conectar la cuenta)"

# 1) Copias de AzuraCast (ajustes, listas, horarios): las de los últimos 14 días
rclone copy "$BK" "$DEST/azuracast" --max-age 14d --include "*.zip" --include "*.zst" --include "*.gz" || fallo "error subiendo las copias de AzuraCast"
rclone delete "$DEST/azuracast" --min-age 30d 2>/dev/null || true

# 2) Toda la música, cuñas y anuncios tal como están en la radio (espejo)
rclone sync "$MEDIA" "$DEST/musica" --exclude "10 Dedicatorias/**" --exclude "11 Dedicar cancion/**" || fallo "error subiendo la música"

# 3) Servidor de felicitaciones y peticiones (configuración y datos)
rclone sync /opt/dedica "$DEST/dedica" --exclude "certs/**" || fallo "error subiendo el servidor de peticiones"

echo "OK"
aviso "" "ONDA SONIKA - copia semanal correcta $(date '+%F %T')"

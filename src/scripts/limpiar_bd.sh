#!/bin/bash
# Borra la base justicia y la crea vacia, para despues correr los scripts uno por uno en DBeaver.
# Uso (desde la Terminal): bash ~/Desktop/Facultad/2026/tp-final-base-de-datos/src/scripts/limpiar_bd.sh

PSQL=$(command -v psql)
for p in /Applications/Postgres.app/Contents/Versions/latest/bin/psql /Library/PostgreSQL/*/bin/psql \
         /opt/homebrew/opt/postgresql@*/bin/psql /usr/local/opt/postgresql@*/bin/psql; do
    if [ -z "$PSQL" ] && [ -x "$p" ]; then PSQL=$p; fi
done
if [ ! -x "$PSQL" ]; then
    echo "No encontré psql. ¿Postgres está instalado y abierto?"
    exit 1
fi

read -r -p "Usuario de Postgres [postgres]: " PGUSER
export PGUSER=${PGUSER:-postgres}
read -r -s -p "Contraseña de $PGUSER en Postgres (si no tiene, Enter): " PGPASSWORD
echo
export PGPASSWORD
export PGHOST=${PGHOST:-localhost}

"$PSQL" -d postgres -q -c "DROP DATABASE IF EXISTS justicia WITH (FORCE)" -c "CREATE DATABASE justicia" || exit 1

echo "Listo: la base justicia quedó vacía."
echo "En DBeaver: clic derecho en la conexión > Invalidar/Reconectar, y corré los scripts del 01 al 08 en orden."

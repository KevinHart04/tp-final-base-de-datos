#!/bin/bash
# Crea la base justicia desde cero y corre los scripts 01 a 08 en orden.
# Uso (desde la Terminal): bash ~/Desktop/Facultad/2026/tp-final-base-de-datos/src/scripts/correr_todo.sh

cd "$(dirname "$0")" || exit 1

PSQL=$(command -v psql)
for p in /Applications/Postgres.app/Contents/Versions/latest/bin/psql /Library/PostgreSQL/*/bin/psql \
         /opt/homebrew/opt/postgresql@*/bin/psql /usr/local/opt/postgresql@*/bin/psql; do
    if [ -z "$PSQL" ] && [ -x "$p" ]; then PSQL=$p; fi
done
if [ ! -x "$PSQL" ]; then
    echo "No encontré psql. ¿Postgres está instalado y abierto?"
    exit 1
fi

echo "Usando $PSQL"

# Usuario y contraseña de Postgres (los mismos que usás en DBeaver, NO los de la Mac)
read -r -p "Usuario de Postgres [postgres]: " PGUSER
export PGUSER=${PGUSER:-postgres}
read -r -s -p "Contraseña de $PGUSER en Postgres (si no tiene, Enter): " PGPASSWORD
echo
export PGPASSWORD
export PGHOST=${PGHOST:-localhost}
echo "== Creando la base justicia de cero"
"$PSQL" -d postgres -q -c "DROP DATABASE IF EXISTS justicia WITH (FORCE)" -c "CREATE DATABASE justicia" || exit 1

for f in Jena/01_creacion.sql Chate/02_vistas.sql Chate/03_funciones.sql Kevin/04_triggers.sql \
         Chate/05_procedimientos.sql Chate/06_usuarios_permisos.sql Jena/07_poblado.sql; do
    echo "== $f"
    if ! "$PSQL" -d justicia -q -v ON_ERROR_STOP=1 -f "$f" > /dev/null 2> /tmp/justicia_error.txt; then
        echo "FALLÓ $f:"
        grep -v "NOTICE" /tmp/justicia_error.txt
        exit 1
    fi
done

echo "== Kevin/08_testing.sql"
"$PSQL" -d justicia -q -f Kevin/08_testing.sql 2>&1 | grep -oE "(T|O)[0-9]+ (OK|FALLA).*|ERROR.*"

echo
echo "Listo. Filas cargadas:"
"$PSQL" -d justicia -q -c "SELECT (SELECT COUNT(*) FROM Persona) AS personas, (SELECT COUNT(*) FROM Condena) AS condenas, (SELECT COUNT(*) FROM CambioCondena) AS cambios"

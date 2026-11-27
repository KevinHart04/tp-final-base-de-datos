@echo off
rem Borra la base justicia y la crea vacia, para despues correr los scripts uno por uno en DBeaver (Windows).
rem Uso: doble clic en este archivo, o desde la consola: limpiar_bd.bat

chcp 65001 >nul
setlocal

set "PSQL="
where psql >nul 2>nul && set "PSQL=psql"
if not defined PSQL (
    for /d %%D in ("C:\Program Files\PostgreSQL\*") do (
        if exist "%%D\bin\psql.exe" set "PSQL=%%D\bin\psql.exe"
    )
)
if not defined PSQL (
    echo No encontre psql. Esta instalado PostgreSQL?
    pause
    exit /b 1
)

set "PGUSER="
set /p "PGUSER=Usuario de Postgres [postgres]: "
if "%PGUSER%"=="" set "PGUSER=postgres"
set /p "PGPASSWORD=Contrasena de %PGUSER% en Postgres: "
set "PGHOST=localhost"

"%PSQL%" -d postgres -q -c "DROP DATABASE IF EXISTS justicia WITH (FORCE)" -c "CREATE DATABASE justicia"
if errorlevel 1 (
    echo Hubo un error. Revisa el mensaje de arriba.
    pause
    exit /b 1
)

echo Listo: la base justicia quedo vacia.
echo En DBeaver: clic derecho en la conexion, Invalidar/Reconectar, y corre los scripts del 01 al 08 en orden.
pause

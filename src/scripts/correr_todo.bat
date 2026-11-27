@echo off
rem Crea la base justicia desde cero y corre los scripts 01 a 08 en orden (Windows).
rem Uso: doble clic en este archivo, o desde la consola: correr_todo.bat

chcp 65001 >nul
setlocal
cd /d "%~dp0"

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
echo Usando %PSQL%

set "PGUSER="
set /p "PGUSER=Usuario de Postgres [postgres]: "
if "%PGUSER%"=="" set "PGUSER=postgres"
set /p "PGPASSWORD=Contrasena de %PGUSER% en Postgres: "
set "PGHOST=localhost"
set "PGCLIENTENCODING=UTF8"
set "PGOPTIONS=-c client_min_messages=warning"

echo == Creando la base justicia de cero
"%PSQL%" -d postgres -q -c "DROP DATABASE IF EXISTS justicia WITH (FORCE)" -c "CREATE DATABASE justicia"
if errorlevel 1 goto error

for %%F in (Jena\01_creacion.sql Chate\02_vistas.sql Chate\03_funciones.sql Kevin\04_triggers.sql Chate\05_procedimientos.sql Chate\06_usuarios_permisos.sql Jena\07_poblado.sql) do (
    echo == %%F
    "%PSQL%" -d justicia -q -v ON_ERROR_STOP=1 -f "%%F" >nul
    if errorlevel 1 (
        echo FALLO %%F
        goto error
    )
)

echo == Kevin\08_testing.sql
set "PGOPTIONS="
"%PSQL%" -d justicia -q -f Kevin\08_testing.sql 2>&1 | findstr /C:" OK:" /C:"FALLA" /C:"ERROR"

echo.
echo Listo. Filas cargadas:
"%PSQL%" -d justicia -q -c "SELECT (SELECT COUNT(*) FROM Persona) AS personas, (SELECT COUNT(*) FROM Condena) AS condenas, (SELECT COUNT(*) FROM CambioCondena) AS cambios"
pause
exit /b 0

:error
echo.
echo Se freno por un error. Revisa el mensaje de arriba.
pause
exit /b 1

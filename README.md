# TPFI Base de Datos: Sistema de Justicia

Trabajo Final Práctico Integrador de Base de Datos (FCyT UADER), Propuesta 2: Sistema de Justicia.
Grupo: Chatelain Agustin, Galdini Jenaro y Hartmann Kevin.

La base registra personas, causas judiciales, acusados, condenas y sus cambios (extensiones, reducciones, traslados y prisión domiciliaria), con reglas de negocio controladas por dominios, CHECK y triggers, y usuarios con permisos por rol.

## Contenido del repositorio

```
1ra Entrega BBDD TPFI.pdf                 Modelo, diagrama de clases y reglas de negocio
3ra Entrega BBDD TPFI-4.pdf               Consultas, objetos, usuarios, poblado y testing
Diccionario de datos ... .xlsx            Diccionario de datos
src/
  backup_justicia.sql                     Backup completo de la base (pg_dump)
  scripts/
    Jena/01_creacion.sql                  Dominios y tablas
    Chate/02_vistas.sql                   Vistas
    Chate/03_funciones.sql                Funciones auxiliares y consultas A a F
    Kevin/04_triggers.sql                 Triggers
    Chate/05_procedimientos.sql           Procedimientos (sp_*)
    Chate/06_usuarios_permisos.sql        Roles, usuarios y permisos
    Jena/07_poblado.sql                   Datos de prueba (1680 filas)
    Kevin/08_testing.sql                  Plan de testing (58 pruebas)
    correr_todo.sh / correr_todo.bat      Crea la base de cero y corre todo (Mac-Linux / Windows)
    limpiar_bd.sh  / limpiar_bd.bat       Deja la base vacía (Mac-Linux / Windows)
```

## Requisitos

- PostgreSQL 15 o más nuevo (probado en 16 y 18).
- Un usuario superusuario de Postgres (normalmente `postgres`) y su contraseña.
- DBeaver, si se quieren correr los scripts a mano.

## Opción 1: correr todo de una

Borra la base `justicia`, la crea de cero, corre los scripts 01 a 07 y después el testing.

**Mac o Linux** (desde la Terminal):
```bash
bash src/scripts/correr_todo.sh
```

**Windows:** doble clic en `src\scripts\correr_todo.bat`.

Piden usuario (Enter usa `postgres`) y la contraseña de Postgres (la misma que se usa en DBeaver, no la de la computadora). Al final tienen que aparecer 58 líneas con `OK` y estas cantidades: 300 personas, 120 condenas y 250 cambios.

## Opción 2: correr los scripts uno por uno en DBeaver

1. Dejar la base vacía con `limpiar_bd.sh` (Mac/Linux) o `limpiar_bd.bat` (Windows). La primera vez también se puede crear a mano: clic derecho en *Databases* → *Create New Database* → `justicia`.
2. En DBeaver, editar la conexión (F4): usuario `postgres` y en **Database** poner **`justicia`**. Si ya estaba conectada, *Invalidar/Reconectar*.
3. Abrir un editor SQL y confirmar que arriba diga `public@justicia`.
4. Correr cada script en este orden, con **Alt + X** (Windows) u **Option + X** (Mac), que ejecuta el script completo:
   1. `Jena/01_creacion.sql` (pide confirmar el `DROP SCHEMA`: aceptar)
   2. `Chate/02_vistas.sql`
   3. `Chate/03_funciones.sql`
   4. `Kevin/04_triggers.sql`
   5. `Chate/05_procedimientos.sql`
   6. `Chate/06_usuarios_permisos.sql`
   7. `Jena/07_poblado.sql`
   8. `Kevin/08_testing.sql`: antes activar la salida del servidor (**Ctrl + Shift + O**, en Mac **Cmd + Shift + O**) para ver los `OK`.

En lugar de abrir cada archivo se puede escribir en una consola de DBeaver, por ejemplo:
```sql
@include /ruta/al/repo/src/scripts/Jena/01_creacion.sql
```
En Windows la ruta es del estilo `C:\Users\...\src\scripts\Jena\01_creacion.sql`. Así siempre se corre la versión del repo.

Para volver a cargar todo, se arranca de nuevo desde el 01 (borra todo). El 07 no se puede correr dos veces seguidas.

## Usuarios

| Usuario | Contraseña | Rol | Qué puede hacer |
|---|---|---|---|
| `admin_bd` | `admin123` | superusuario | Administrar la base y correr los scripts |
| `secretario` | `secretario123` | `rol_secretaria` | Cargar personas, domicilios y causas, e imputar acusados |
| `juez` | `juez123` | `rol_juzgado` | Cambiar estados, dictar condenas, registrar cambios y resolver causas |
| `invitado` | `invitado123` | `rol_consulta` | Solo leer las vistas y ejecutar las consultas A a F |

`propietario_sistema` no es un usuario: es un rol sin login, dueño de las tablas y de las funciones con `SECURITY DEFINER`, para que esas funciones no corran con permisos de superusuario.

Las contraseñas son de ejemplo.

## Qué hace cada script

- **01_creacion:** borra el esquema `public`, crea el rol `propietario_sistema`, los dominios del diccionario y las 13 tablas con sus PK, FK, UNIQUE, NOT NULL y CHECK.
- **02_vistas:** las 6 vistas que usan las consultas (`vw_*`).
- **03_funciones:** `fn_edad`, `fn_fecha_fin_condena`, `fn_domicilio_principal` y las consultas A a F (`fn_*`), que solo leen vistas.
- **04_triggers:** los 10 triggers. Los cambios de una condena se cargan en `CambioCondena` y `trg_cambio_aplicar` los aplica a la `Condena`.
- **05_procedimientos:** `sp_dictar_condena`, `sp_resolver_causa`, `sp_trasladar_condenados` y `sp_liberar_condenas_cumplidas`. Están hechos como funciones porque devuelven un valor; se llaman con `SELECT sp_...(...)`.
- **06_usuarios_permisos:** roles, usuarios y permisos.
- **07_poblado:** carga los datos, armados para que cada consulta tenga un resultado conocido.
- **08_testing:** las pruebas T01 a T49 y O01 a O09 de la 3ra entrega. No modifica los datos.

Ejemplos de consultas:
```sql
SELECT * FROM fn_causas_secretaria(1);          -- A
SELECT * FROM fn_condenados_con_cambios(1);     -- B
SELECT * FROM fn_causas_con_familiares();       -- C
SELECT fn_cantidad_prision_domiciliaria();      -- D
SELECT * FROM fn_condenados_y_sobreseidos();    -- E
SELECT * FROM fn_condenas_vencidas_con_traslados(); -- F
```

## Problemas comunes

- **`current transaction is aborted` (25P02):** algo falló antes y la conexión quedó trabada. Ese no es el error real. En DBeaver: *Invalidar/Reconectar* y volver a correr. Si se repite, buscar el primer error en el *Execution Log*.
- **`relation "persona" does not exist`** o las tablas no aparecen: el editor está en otra base. Revisar que arriba diga `public@justicia` o ejecutar `SELECT current_database();`.
- **`permission denied for schema public`:** se está conectado con un usuario que no es superusuario o a otra base.
- **DBeaver muestra tablas vacías de `sp_resolver_causa` al correr el 07:** es normal, son las causas que se cierran (la función no devuelve valor).
- **Windows, `.sh`:** usar los `.bat`. Si `psql` no se encuentra, PostgreSQL no está instalado en `C:\Program Files\PostgreSQL`.

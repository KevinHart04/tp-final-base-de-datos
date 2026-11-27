-- TPFI Base de Datos - Sistema de Justicia
-- 06_usuarios_permisos.sql
-- Correr con el superusuario. Las contraseñas son de ejemplo.

BEGIN;

-- Roles y usuarios (se crean una sola vez)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_secretaria') THEN CREATE ROLE rol_secretaria NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_juzgado') THEN CREATE ROLE rol_juzgado NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_consulta') THEN CREATE ROLE rol_consulta NOLOGIN; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'admin_bd') THEN CREATE ROLE admin_bd LOGIN SUPERUSER PASSWORD 'admin123'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'secretario') THEN CREATE ROLE secretario LOGIN PASSWORD 'secretario123'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'juez') THEN CREATE ROLE juez LOGIN PASSWORD 'juez123'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'invitado') THEN CREATE ROLE invitado LOGIN PASSWORD 'invitado123'; END IF;
END $$;

GRANT rol_secretaria TO secretario;
GRANT rol_juzgado TO juez;
GRANT rol_consulta TO invitado;

-- Nadie crea objetos ni ejecuta funciones salvo que se le otorgue
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO rol_secretaria, rol_juzgado, rol_consulta;

-- rol_secretaria: carga personas, familiares, domicilios y causas, e imputa acusados
GRANT SELECT ON ALL TABLES IN SCHEMA public TO rol_secretaria;
GRANT INSERT, UPDATE ON Persona, RelacionFamiliar, Domicilio TO rol_secretaria;
GRANT INSERT ON PropiedadDomicilio, CausaJudicial, Acusado TO rol_secretaria;

-- rol_juzgado: cambia estados, registra cambios de condena y da de baja condenas
GRANT SELECT ON ALL TABLES IN SCHEMA public TO rol_juzgado;
GRANT UPDATE (estadoActual) ON Acusado TO rol_juzgado;
GRANT UPDATE (fechaBajaLibertad) ON Condena TO rol_juzgado;
GRANT INSERT ON CambioCondena TO rol_juzgado;

-- Los id SERIAL usan secuencias: quien inserta necesita poder usarlas
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO rol_secretaria, rol_juzgado;

-- rol_consulta: solo vistas
GRANT SELECT ON vw_involucrados_causa, vw_relaciones_familiares, vw_causas_estado,
                vw_condenas_detalle, vw_domicilio_principal, vw_resumen_cambios_condena
    TO rol_consulta;

-- Consultas A a F: todos los roles
GRANT EXECUTE ON FUNCTION fn_causas_secretaria, fn_condenados_con_cambios, fn_causas_con_familiares,
    fn_cantidad_prision_domiciliaria, fn_condenados_y_sobreseidos, fn_condenas_vencidas_con_traslados
    TO rol_secretaria, rol_juzgado, rol_consulta;

-- Funciones auxiliares: no para rol_consulta
GRANT EXECUTE ON FUNCTION fn_edad, fn_fecha_fin_condena, fn_domicilio_principal
    TO rol_secretaria, rol_juzgado;

-- Procedimientos: solo rol_juzgado
GRANT EXECUTE ON FUNCTION sp_dictar_condena, sp_resolver_causa, sp_trasladar_condenados,
    sp_liberar_condenas_cumplidas
    TO rol_juzgado;

COMMIT;

--
-- PostgreSQL database dump
--

\restrict Sdae8phcYXVxcTRJSac2aZsCPusMVRefjd5KMdpQ21L93Yecf32pWLXdQ9o8KAX

-- Dumped from database version 18.4
-- Dumped by pg_dump version 18.4

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: direccion; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.direccion AS character varying(200)
	CONSTRAINT direccion_check CHECK ((TRIM(BOTH FROM VALUE) <> ''::text));


ALTER DOMAIN public.direccion OWNER TO postgres;

--
-- Name: dni; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.dni AS integer
	CONSTRAINT dni_check CHECK ((VALUE > 0));


ALTER DOMAIN public.dni OWNER TO postgres;

--
-- Name: duracion_meses; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.duracion_meses AS integer
	CONSTRAINT duracion_meses_check CHECK ((VALUE > 0));


ALTER DOMAIN public.duracion_meses OWNER TO postgres;

--
-- Name: estado_acusado; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.estado_acusado AS character varying(20)
	CONSTRAINT estado_acusado_check CHECK (((VALUE)::text = ANY ((ARRAY['INDAGADO'::character varying, 'PROCESADO'::character varying, 'CONDENADO'::character varying, 'SOBRESEIDO'::character varying])::text[])));


ALTER DOMAIN public.estado_acusado OWNER TO postgres;

--
-- Name: estado_civil; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.estado_civil AS character varying(20)
	CONSTRAINT estado_civil_check CHECK (((VALUE)::text = ANY ((ARRAY['SOLTERO'::character varying, 'CASADO'::character varying, 'DIVORCIADO'::character varying, 'VIUDO'::character varying, 'CONVIVIENTE'::character varying])::text[])));


ALTER DOMAIN public.estado_civil OWNER TO postgres;

--
-- Name: nivel_educacion; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.nivel_educacion AS character varying(20)
	CONSTRAINT nivel_educacion_check CHECK (((VALUE)::text = ANY ((ARRAY['SIN_INSTRUCCION'::character varying, 'PRIMARIO'::character varying, 'SECUNDARIO'::character varying, 'TERCIARIO'::character varying, 'UNIVERSITARIO'::character varying])::text[])));


ALTER DOMAIN public.nivel_educacion OWNER TO postgres;

--
-- Name: nombre; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.nombre AS character varying(100)
	CONSTRAINT nombre_check CHECK ((TRIM(BOTH FROM VALUE) <> ''::text));


ALTER DOMAIN public.nombre OWNER TO postgres;

--
-- Name: razon; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.razon AS character varying(255)
	CONSTRAINT razon_check CHECK ((TRIM(BOTH FROM VALUE) <> ''::text));


ALTER DOMAIN public.razon OWNER TO postgres;

--
-- Name: tipo_cambio_condena; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.tipo_cambio_condena AS character varying(30)
	CONSTRAINT tipo_cambio_condena_check CHECK (((VALUE)::text = ANY ((ARRAY['EXTENSION_CONDENA'::character varying, 'REDUCCION_CONDENA'::character varying, 'CAMBIO_UNIDAD_CARCELARIA'::character varying, 'PRISION_DOMICILIARIA'::character varying])::text[])));


ALTER DOMAIN public.tipo_cambio_condena OWNER TO postgres;

--
-- Name: tipo_parentesco; Type: DOMAIN; Schema: public; Owner: postgres
--

CREATE DOMAIN public.tipo_parentesco AS character varying(20)
	CONSTRAINT tipo_parentesco_check CHECK (((VALUE)::text = ANY ((ARRAY['MADRE'::character varying, 'PADRE'::character varying, 'HERMANO'::character varying, 'HIJO'::character varying])::text[])));


ALTER DOMAIN public.tipo_parentesco OWNER TO postgres;

--
-- Name: fn_aplicar_cambio_condena(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_aplicar_cambio_condena() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    IF NEW.tipoCambio = 'EXTENSION_CONDENA' THEN
        UPDATE Condena
        SET duracionMeses = duracionMeses + NEW.mesesVariacion
        WHERE id = NEW.condena_id;
    ELSIF NEW.tipoCambio = 'REDUCCION_CONDENA' THEN
        UPDATE Condena
        SET duracionMeses = duracionMeses - NEW.mesesVariacion
        WHERE id = NEW.condena_id;
    ELSIF NEW.tipoCambio = 'CAMBIO_UNIDAD_CARCELARIA' THEN
        UPDATE Condena
        SET unidadCarcelaria_id = NEW.unidadCarcelaria_id,
            domicilio_id = NULL
        WHERE id = NEW.condena_id;
    ELSIF NEW.tipoCambio = 'PRISION_DOMICILIARIA' THEN
        UPDATE Condena co
        SET domicilio_id = dp.domicilio_id,
            unidadCarcelaria_id = NULL
        FROM Acusado a
        JOIN vw_domicilio_principal dp ON dp.persona_dni = a.persona_dni
        WHERE co.id = NEW.condena_id
          AND a.id = co.acusado_id;
    END IF;
    RETURN NULL;
END;
$$;


ALTER FUNCTION public.fn_aplicar_cambio_condena() OWNER TO propietario_sistema;

--
-- Name: fn_cantidad_prision_domiciliaria(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_cantidad_prision_domiciliaria() RETURNS integer
    LANGUAGE sql
    AS $$
    SELECT COUNT(DISTINCT d.dni)::INTEGER
    FROM vw_condenas_detalle d
    WHERE d.domicilio_id IS NOT NULL
      AND d.situacion = 'VIGENTE';
$$;


ALTER FUNCTION public.fn_cantidad_prision_domiciliaria() OWNER TO propietario_sistema;

--
-- Name: fn_causas_con_familiares(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_causas_con_familiares() RETURNS TABLE(numerointernoregistro integer, dni1 integer, persona1 text, rol1 text, dni2 integer, persona2 text, rol2 text, parentesco text)
    LANGUAGE sql
    AS $$
    SELECT i1.numeroInternoRegistro,
           i1.dni, i1.nombres || ' ' || i1.apellidos, i1.rol,
           i2.dni, i2.nombres || ' ' || i2.apellidos, i2.rol,
           CASE WHEN r.familiar_dni = i1.dni
                THEN i1.nombres || ' ' || i1.apellidos || ' es ' || r.tipo || ' de ' || i2.nombres || ' ' || i2.apellidos
                ELSE i2.nombres || ' ' || i2.apellidos || ' es ' || r.tipo || ' de ' || i1.nombres || ' ' || i1.apellidos
           END
    FROM vw_involucrados_causa i1
    JOIN vw_involucrados_causa i2
      ON i2.numeroInternoRegistro = i1.numeroInternoRegistro
     AND i2.dni > i1.dni
    JOIN vw_relaciones_familiares r
      ON (r.persona_dni = i1.dni AND r.familiar_dni = i2.dni)
      OR (r.persona_dni = i2.dni AND r.familiar_dni = i1.dni)
    ORDER BY i1.numeroInternoRegistro;
$$;


ALTER FUNCTION public.fn_causas_con_familiares() OWNER TO propietario_sistema;

--
-- Name: fn_causas_secretaria(integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) RETURNS TABLE(numerointernoregistro integer, fechaalta date, fecharesolucion date, fiscalia character varying, juez text, secretario text, estado text, cantidadenestado bigint)
    LANGUAGE sql
    AS $$
    SELECT c.numeroInternoRegistro, c.fechaAlta, c.fechaResolucion,
           c.fiscalia, c.juez, c.secretario, c.estado,
           COUNT(*) OVER (PARTITION BY c.estado)
    FROM vw_causas_estado c
    WHERE c.secretaria_id = p_secretaria_id
      AND c.fechaAlta >= CURRENT_DATE - INTERVAL '6 months'
    ORDER BY CASE c.estado WHEN 'VIGENTE' THEN 0 ELSE 1 END, c.fechaAlta;
$$;


ALTER FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) OWNER TO propietario_sistema;

--
-- Name: fn_condenados_con_cambios(integer, integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer DEFAULT 5) RETURNS TABLE(dni integer, nombres character varying, apellidos character varying, numerointernoregistro integer, extensiones bigint, reducciones bigint, totalcambios bigint)
    LANGUAGE sql
    AS $$
    SELECT d.dni, d.nombres, d.apellidos, d.numeroInternoRegistro,
           r.extensiones, r.reducciones,
           r.extensiones + r.reducciones
    FROM vw_condenas_detalle d
    JOIN vw_resumen_cambios_condena r ON r.condena_id = d.condena_id
    WHERE d.secretaria_id = p_secretaria_id
      AND r.extensiones + r.reducciones >= p_minimo
    ORDER BY r.extensiones + r.reducciones DESC;
$$;


ALTER FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer) OWNER TO propietario_sistema;

--
-- Name: fn_condenados_y_sobreseidos(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_condenados_y_sobreseidos() RETURNS TABLE(dni integer, nombres character varying, apellidos character varying, causascondenado text, causassobreseido text)
    LANGUAGE sql
    AS $$
    SELECT i.dni, i.nombres, i.apellidos,
           STRING_AGG(i.numeroInternoRegistro::TEXT, ', ') FILTER (WHERE i.estadoActual = 'CONDENADO'),
           STRING_AGG(i.numeroInternoRegistro::TEXT, ', ') FILTER (WHERE i.estadoActual = 'SOBRESEIDO')
    FROM vw_involucrados_causa i
    WHERE i.rol = 'ACUSADO'
    GROUP BY i.dni, i.nombres, i.apellidos
    HAVING BOOL_OR(i.estadoActual = 'CONDENADO')
       AND BOOL_OR(i.estadoActual = 'SOBRESEIDO');
$$;


ALTER FUNCTION public.fn_condenados_y_sobreseidos() OWNER TO propietario_sistema;

--
-- Name: fn_condenas_vencidas_con_traslados(integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer DEFAULT 3) RETURNS TABLE(condena_id integer, dni integer, nombres character varying, apellidos character varying, numerointernoregistro integer, fechainicio date, fechafin date, traslados bigint)
    LANGUAGE sql
    AS $$
    SELECT d.condena_id, d.dni, d.nombres, d.apellidos, d.numeroInternoRegistro,
           d.fechaInicio, d.fechaFin, r.traslados
    FROM vw_condenas_detalle d
    JOIN vw_resumen_cambios_condena r ON r.condena_id = d.condena_id
    WHERE d.fechaFin < CURRENT_DATE
      AND r.traslados > p_minimo
    ORDER BY r.traslados DESC;
$$;


ALTER FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer) OWNER TO propietario_sistema;

--
-- Name: fn_domicilio_principal(integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_domicilio_principal(p_dni integer) RETURNS integer
    LANGUAGE sql
    AS $$
    SELECT dp.domicilio_id
    FROM vw_domicilio_principal dp
    WHERE dp.persona_dni = p_dni;
$$;


ALTER FUNCTION public.fn_domicilio_principal(p_dni integer) OWNER TO propietario_sistema;

--
-- Name: fn_edad(integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_edad(p_dni integer) RETURNS integer
    LANGUAGE sql
    AS $$
    SELECT EXTRACT(YEAR FROM AGE(CURRENT_DATE, p.fechaNacimiento))::INTEGER
    FROM Persona p
    WHERE p.dni = p_dni;
$$;


ALTER FUNCTION public.fn_edad(p_dni integer) OWNER TO propietario_sistema;

--
-- Name: fn_fecha_fin_condena(integer); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_fecha_fin_condena(p_condena_id integer) RETURNS date
    LANGUAGE sql
    AS $$
    SELECT (c.fechaInicio + c.duracionMeses * INTERVAL '1 month')::DATE
    FROM Condena c
    WHERE c.id = p_condena_id;
$$;


ALTER FUNCTION public.fn_fecha_fin_condena(p_condena_id integer) OWNER TO propietario_sistema;

--
-- Name: fn_validar_acusado_estado(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_acusado_estado() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    IF OLD.estadoActual = NEW.estadoActual THEN
        RETURN NEW;
    END IF;
    IF NOT ((OLD.estadoActual = 'INDAGADO' AND NEW.estadoActual = 'PROCESADO')
         OR (OLD.estadoActual = 'PROCESADO' AND NEW.estadoActual IN ('CONDENADO', 'SOBRESEIDO'))) THEN
        RAISE EXCEPTION 'Transición de estado no permitida: % a %', OLD.estadoActual, NEW.estadoActual;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_acusado_estado() OWNER TO propietario_sistema;

--
-- Name: fn_validar_cambio_condena(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_cambio_condena() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_condena RECORD;
BEGIN
    IF NEW.fechaCambio IS NULL THEN
        NEW.fechaCambio := CURRENT_DATE;
    END IF;
    SELECT co.*, a.persona_dni INTO v_condena
    FROM Condena co
    JOIN Acusado a ON a.id = co.acusado_id
    WHERE co.id = NEW.condena_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La condena % no existe', NEW.condena_id;
    END IF;
    IF v_condena.fechaBajaLibertad IS NOT NULL THEN
        RAISE EXCEPTION 'La condena ya fue dada de baja';
    END IF;
    IF NEW.tipoCambio = 'REDUCCION_CONDENA'
       AND v_condena.duracionMeses - NEW.mesesVariacion <= 0 THEN
        RAISE EXCEPTION 'La reducción supera la duración de la condena';
    END IF;
    IF NEW.tipoCambio = 'CAMBIO_UNIDAD_CARCELARIA'
       AND NEW.unidadCarcelaria_id = v_condena.unidadCarcelaria_id THEN
        RAISE EXCEPTION 'La condena ya se cumple en esa unidad';
    END IF;
    IF NEW.tipoCambio = 'PRISION_DOMICILIARIA'
       AND NOT EXISTS (SELECT 1 FROM vw_domicilio_principal
                       WHERE persona_dni = v_condena.persona_dni) THEN
        RAISE EXCEPTION 'El acusado no tiene domicilio principal vigente';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_cambio_condena() OWNER TO propietario_sistema;

--
-- Name: fn_validar_condena_domiciliaria(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_condena_domiciliaria() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_domicilio_principal INTEGER;
BEGIN
    IF (NEW.domicilio_id IS NULL) = (NEW.unidadCarcelaria_id IS NULL) THEN
        RAISE EXCEPTION 'La condena debe tener un único lugar de cumplimiento: domicilio o unidad carcelaria';
    END IF;
    IF NEW.domicilio_id IS NOT NULL THEN
        SELECT dp.domicilio_id INTO v_domicilio_principal
        FROM vw_domicilio_principal dp
        JOIN Acusado a ON a.persona_dni = dp.persona_dni
        WHERE a.id = NEW.acusado_id;
        IF v_domicilio_principal IS NULL THEN
            RAISE EXCEPTION 'El acusado no tiene domicilio principal vigente';
        END IF;
        IF v_domicilio_principal <> NEW.domicilio_id THEN
            RAISE EXCEPTION 'Para prisión domiciliaria debe usarse el domicilio principal vigente del acusado';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_condena_domiciliaria() OWNER TO propietario_sistema;

--
-- Name: fn_validar_condena_no_delete(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_condena_no_delete() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    RAISE EXCEPTION 'Las condenas no se borran: use fechaBajaLibertad para darla de baja';
END;
$$;


ALTER FUNCTION public.fn_validar_condena_no_delete() OWNER TO propietario_sistema;

--
-- Name: fn_validar_condena_solo_condenado(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_condena_solo_condenado() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_estado_acusado estado_acusado;
    v_fecha_alta_causa DATE;
BEGIN
    SELECT a.estadoActual, c.fechaAlta
    INTO v_estado_acusado, v_fecha_alta_causa
    FROM Acusado a
    JOIN CausaJudicial c ON c.numeroInternoRegistro = a.causa_id
    WHERE a.id = NEW.acusado_id;
    IF v_estado_acusado IS DISTINCT FROM 'CONDENADO' THEN
        RAISE EXCEPTION 'Solo se puede registrar la condena de un acusado CONDENADO (estado actual: %)', v_estado_acusado;
    END IF;
    IF NEW.fechaInicio < v_fecha_alta_causa THEN
        RAISE EXCEPTION 'La fecha de inicio de la condena no puede ser anterior al alta de la causa (%)', v_fecha_alta_causa;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_condena_solo_condenado() OWNER TO propietario_sistema;

--
-- Name: fn_validar_condena_update(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_condena_update() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    -- pg_trigger_depth() = 1: UPDATE directo; > 1: UPDATE hecho por otro trigger
    IF pg_trigger_depth() = 1
       AND (NEW.duracionMeses <> OLD.duracionMeses
            OR NEW.unidadCarcelaria_id IS DISTINCT FROM OLD.unidadCarcelaria_id
            OR NEW.domicilio_id IS DISTINCT FROM OLD.domicilio_id) THEN
        RAISE EXCEPTION 'Los cambios de condena deben registrarse en CambioCondena';
    END IF;
    IF OLD.fechaBajaLibertad IS NOT NULL
       AND NEW.fechaBajaLibertad IS DISTINCT FROM OLD.fechaBajaLibertad THEN
        RAISE EXCEPTION 'La condena ya fue dada de baja';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_condena_update() OWNER TO propietario_sistema;

--
-- Name: fn_validar_fecha_nacimiento(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_fecha_nacimiento() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    IF NEW.fechaNacimiento > CURRENT_DATE THEN
        RAISE EXCEPTION 'La fecha de nacimiento no puede ser futura';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_fecha_nacimiento() OWNER TO propietario_sistema;

--
-- Name: fn_validar_propiedad_principal(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_propiedad_principal() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
    -- las filas que se estan cerrando no se controlan (las cierra trg_propiedad_rotacion)
    IF NEW.esPrincipal AND NEW.fechaHasta IS NULL THEN
        IF EXISTS (SELECT 1
                   FROM PropiedadDomicilio
                   WHERE persona_dni = NEW.persona_dni
                     AND esPrincipal = TRUE
                     AND fechaHasta IS NULL
                     AND id <> NEW.id) THEN
            RAISE EXCEPTION 'La persona ya tiene un domicilio principal vigente';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_propiedad_principal() OWNER TO propietario_sistema;

--
-- Name: fn_validar_propiedad_rotacion(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.fn_validar_propiedad_rotacion() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    propietario_anterior RECORD;
BEGIN
    IF NEW.fechaHasta IS NOT NULL THEN
        RETURN NEW; -- se esta cargando un periodo ya cerrado (historial)
    END IF;
    SELECT * INTO propietario_anterior
    FROM PropiedadDomicilio
    WHERE domicilio_id = NEW.domicilio_id
      AND fechaHasta IS NULL;
    IF FOUND THEN
        IF propietario_anterior.persona_dni = NEW.persona_dni THEN
            RAISE EXCEPTION 'La persona ya es dueña vigente del domicilio';
        END IF;
        IF NEW.fechaDesde < propietario_anterior.fechaDesde THEN
            RAISE EXCEPTION 'La fecha de inicio no puede ser anterior al período del dueño actual';
        END IF;
        UPDATE PropiedadDomicilio
        SET fechaHasta = NEW.fechaDesde
        WHERE id = propietario_anterior.id;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_validar_propiedad_rotacion() OWNER TO propietario_sistema;

--
-- Name: sp_dictar_condena(integer, date, integer, integer, boolean); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.sp_dictar_condena(p_acusado_id integer, p_fecha_inicio date, p_duracion_meses integer, p_unidad_id integer, p_domiciliaria boolean DEFAULT false) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_dni INTEGER;
    v_estado estado_acusado;
    v_domicilio INTEGER;
    v_condena_id INTEGER;
BEGIN
    IF p_acusado_id IS NULL OR p_fecha_inicio IS NULL OR p_duracion_meses IS NULL THEN
        RAISE EXCEPTION 'El acusado, la fecha de inicio y la duración son obligatorios';
    END IF;
    SELECT persona_dni, estadoActual INTO v_dni, v_estado
    FROM Acusado
    WHERE id = p_acusado_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El acusado % no existe', p_acusado_id;
    END IF;
    IF v_estado <> 'PROCESADO' THEN
        RAISE EXCEPTION 'Solo se puede condenar a un acusado PROCESADO (estado actual: %)', v_estado;
    END IF;
    IF COALESCE(p_domiciliaria, FALSE) THEN
        v_domicilio := fn_domicilio_principal(v_dni);
        IF v_domicilio IS NULL THEN
            RAISE EXCEPTION 'El acusado no tiene domicilio principal vigente';
        END IF;
        p_unidad_id := NULL;
    ELSIF p_unidad_id IS NULL THEN
        RAISE EXCEPTION 'Debe indicarse la unidad carcelaria';
    END IF;
    UPDATE Acusado SET estadoActual = 'CONDENADO' WHERE id = p_acusado_id;
    INSERT INTO Condena (fechaInicio, duracionMeses, acusado_id, domicilio_id, unidadCarcelaria_id)
    VALUES (p_fecha_inicio, p_duracion_meses, p_acusado_id, v_domicilio, p_unidad_id)
    RETURNING id INTO v_condena_id;
    RETURN v_condena_id;
END;
$$;


ALTER FUNCTION public.sp_dictar_condena(p_acusado_id integer, p_fecha_inicio date, p_duracion_meses integer, p_unidad_id integer, p_domiciliaria boolean) OWNER TO propietario_sistema;

--
-- Name: sp_liberar_condenas_cumplidas(); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.sp_liberar_condenas_cumplidas() RETURNS integer
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_cantidad INTEGER;
BEGIN
    UPDATE Condena
    SET fechaBajaLibertad = CURRENT_DATE
    WHERE fechaBajaLibertad IS NULL
      AND fechaInicio + duracionMeses * INTERVAL '1 month' < CURRENT_DATE;
    GET DIAGNOSTICS v_cantidad = ROW_COUNT;
    RETURN v_cantidad;
END;
$$;


ALTER FUNCTION public.sp_liberar_condenas_cumplidas() OWNER TO propietario_sistema;

--
-- Name: sp_resolver_causa(integer, date); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.sp_resolver_causa(p_causa integer, p_fecha date) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_causa RECORD;
    v_pendientes TEXT;
BEGIN
    IF p_causa IS NULL OR p_fecha IS NULL THEN
        RAISE EXCEPTION 'La causa y la fecha son obligatorias';
    END IF;
    SELECT * INTO v_causa
    FROM CausaJudicial
    WHERE numeroInternoRegistro = p_causa;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La causa % no existe', p_causa;
    END IF;
    IF v_causa.fechaResolucion IS NOT NULL THEN
        RAISE EXCEPTION 'La causa % ya fue resuelta', p_causa;
    END IF;
    IF p_fecha < v_causa.fechaAlta THEN
        RAISE EXCEPTION 'La fecha de resolución no puede ser anterior al alta de la causa (%)', v_causa.fechaAlta;
    END IF;
    SELECT STRING_AGG(persona_dni::TEXT, ', ') INTO v_pendientes
    FROM Acusado
    WHERE causa_id = p_causa
      AND estadoActual IN ('INDAGADO', 'PROCESADO');
    IF v_pendientes IS NOT NULL THEN
        RAISE EXCEPTION 'La causa tiene acusados pendientes (DNI: %)', v_pendientes;
    END IF;
    UPDATE CausaJudicial
    SET fechaResolucion = p_fecha
    WHERE numeroInternoRegistro = p_causa;
END;
$$;


ALTER FUNCTION public.sp_resolver_causa(p_causa integer, p_fecha date) OWNER TO propietario_sistema;

--
-- Name: sp_trasladar_condenados(integer, integer, character varying); Type: FUNCTION; Schema: public; Owner: propietario_sistema
--

CREATE FUNCTION public.sp_trasladar_condenados(p_unidad_origen integer, p_unidad_destino integer, p_razon character varying) RETURNS integer
    LANGUAGE plpgsql
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
    v_cantidad INTEGER;
BEGIN
    IF p_unidad_origen = p_unidad_destino THEN
        RAISE EXCEPTION 'La unidad de origen y la de destino deben ser distintas';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM UnidadCarcelaria WHERE id = p_unidad_destino) THEN
        RAISE EXCEPTION 'La unidad de destino % no existe', p_unidad_destino;
    END IF;
    INSERT INTO CambioCondena (tipoCambio, razon, condena_id, unidadCarcelaria_id)
    SELECT 'CAMBIO_UNIDAD_CARCELARIA', p_razon, c.id, p_unidad_destino
    FROM Condena c
    WHERE c.unidadCarcelaria_id = p_unidad_origen
      AND c.fechaBajaLibertad IS NULL;
    GET DIAGNOSTICS v_cantidad = ROW_COUNT;
    RETURN v_cantidad;
END;
$$;


ALTER FUNCTION public.sp_trasladar_condenados(p_unidad_origen integer, p_unidad_destino integer, p_razon character varying) OWNER TO propietario_sistema;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: acusado; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.acusado (
    id integer NOT NULL,
    estadoactual public.estado_acusado DEFAULT 'INDAGADO'::character varying NOT NULL,
    persona_dni public.dni NOT NULL,
    causa_id integer NOT NULL
);


ALTER TABLE public.acusado OWNER TO propietario_sistema;

--
-- Name: acusado_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.acusado ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.acusado_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: cambiocondena; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.cambiocondena (
    id integer NOT NULL,
    fechacambio date DEFAULT CURRENT_DATE NOT NULL,
    tipocambio public.tipo_cambio_condena NOT NULL,
    razon public.razon NOT NULL,
    condena_id integer NOT NULL,
    mesesvariacion integer,
    unidadcarcelaria_id integer,
    CONSTRAINT cambiocondena_check CHECK (((((tipocambio)::text = ANY ((ARRAY['EXTENSION_CONDENA'::character varying, 'REDUCCION_CONDENA'::character varying])::text[])) AND (mesesvariacion IS NOT NULL) AND (mesesvariacion > 0)) OR (((tipocambio)::text = ANY ((ARRAY['CAMBIO_UNIDAD_CARCELARIA'::character varying, 'PRISION_DOMICILIARIA'::character varying])::text[])) AND (mesesvariacion IS NULL)))),
    CONSTRAINT cambiocondena_check1 CHECK (((((tipocambio)::text = 'CAMBIO_UNIDAD_CARCELARIA'::text) AND (unidadcarcelaria_id IS NOT NULL)) OR (((tipocambio)::text <> 'CAMBIO_UNIDAD_CARCELARIA'::text) AND (unidadcarcelaria_id IS NULL))))
);


ALTER TABLE public.cambiocondena OWNER TO propietario_sistema;

--
-- Name: cambiocondena_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.cambiocondena ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.cambiocondena_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: causajudicial; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.causajudicial (
    numerointernoregistro integer NOT NULL,
    fechaalta date NOT NULL,
    fecharesolucion date,
    secretaria_id integer NOT NULL,
    fiscalia_id integer NOT NULL,
    juez_dni public.dni NOT NULL,
    secretario_dni public.dni NOT NULL,
    CONSTRAINT causajudicial_check CHECK (((fecharesolucion IS NULL) OR (fecharesolucion >= fechaalta)))
);


ALTER TABLE public.causajudicial OWNER TO propietario_sistema;

--
-- Name: condena; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.condena (
    id integer NOT NULL,
    fechainicio date NOT NULL,
    duracionmeses public.duracion_meses NOT NULL,
    fechabajalibertad date,
    acusado_id integer NOT NULL,
    domicilio_id integer,
    unidadcarcelaria_id integer,
    CONSTRAINT condena_check CHECK (((domicilio_id IS NULL) <> (unidadcarcelaria_id IS NULL))),
    CONSTRAINT condena_check1 CHECK (((fechabajalibertad IS NULL) OR (fechabajalibertad > (fechainicio + ((duracionmeses)::double precision * '1 mon'::interval)))))
);


ALTER TABLE public.condena OWNER TO propietario_sistema;

--
-- Name: condena_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.condena ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.condena_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: domicilio; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.domicilio (
    id integer NOT NULL,
    direccion public.direccion NOT NULL
);


ALTER TABLE public.domicilio OWNER TO propietario_sistema;

--
-- Name: domicilio_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.domicilio ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.domicilio_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: fiscalia; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.fiscalia (
    id integer NOT NULL,
    nombre public.nombre NOT NULL
);


ALTER TABLE public.fiscalia OWNER TO propietario_sistema;

--
-- Name: fiscalia_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.fiscalia ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.fiscalia_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: nacionalidad; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.nacionalidad (
    id integer NOT NULL,
    nombre public.nombre NOT NULL
);


ALTER TABLE public.nacionalidad OWNER TO propietario_sistema;

--
-- Name: nacionalidad_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.nacionalidad ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.nacionalidad_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: persona; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.persona (
    dni public.dni NOT NULL,
    nombres public.nombre NOT NULL,
    apellidos public.nombre NOT NULL,
    fechanacimiento date NOT NULL,
    estadocivil public.estado_civil NOT NULL,
    niveleducacion public.nivel_educacion NOT NULL,
    nacionalidad_id integer NOT NULL,
    profesion_id integer
);


ALTER TABLE public.persona OWNER TO propietario_sistema;

--
-- Name: profesion; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.profesion (
    id integer NOT NULL,
    nombre public.nombre NOT NULL
);


ALTER TABLE public.profesion OWNER TO propietario_sistema;

--
-- Name: profesion_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.profesion ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.profesion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: propiedaddomicilio; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.propiedaddomicilio (
    id integer NOT NULL,
    persona_dni public.dni NOT NULL,
    domicilio_id integer NOT NULL,
    fechadesde date NOT NULL,
    fechahasta date,
    esprincipal boolean DEFAULT false NOT NULL,
    CONSTRAINT propiedaddomicilio_check CHECK (((fechahasta IS NULL) OR (fechahasta >= fechadesde)))
);


ALTER TABLE public.propiedaddomicilio OWNER TO propietario_sistema;

--
-- Name: propiedaddomicilio_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.propiedaddomicilio ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.propiedaddomicilio_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: relacionfamiliar; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.relacionfamiliar (
    id integer NOT NULL,
    tipo public.tipo_parentesco NOT NULL,
    persona_dni public.dni NOT NULL,
    familiar_dni public.dni NOT NULL,
    CONSTRAINT relacionfamiliar_check CHECK (((familiar_dni)::integer <> (persona_dni)::integer))
);


ALTER TABLE public.relacionfamiliar OWNER TO propietario_sistema;

--
-- Name: relacionfamiliar_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.relacionfamiliar ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.relacionfamiliar_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: secretaria; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.secretaria (
    id integer NOT NULL,
    nombre public.nombre NOT NULL
);


ALTER TABLE public.secretaria OWNER TO propietario_sistema;

--
-- Name: secretaria_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.secretaria ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.secretaria_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: unidadcarcelaria; Type: TABLE; Schema: public; Owner: propietario_sistema
--

CREATE TABLE public.unidadcarcelaria (
    id integer NOT NULL,
    nombre public.nombre NOT NULL,
    domicilio_id integer NOT NULL
);


ALTER TABLE public.unidadcarcelaria OWNER TO propietario_sistema;

--
-- Name: unidadcarcelaria_id_seq; Type: SEQUENCE; Schema: public; Owner: propietario_sistema
--

ALTER TABLE public.unidadcarcelaria ALTER COLUMN id ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.unidadcarcelaria_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vw_causas_estado; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_causas_estado AS
 SELECT c.numerointernoregistro,
    c.fechaalta,
    c.fecharesolucion,
    c.secretaria_id,
    s.nombre AS secretaria,
    f.nombre AS fiscalia,
    c.juez_dni,
    (((j.nombres)::text || ' '::text) || (j.apellidos)::text) AS juez,
    c.secretario_dni,
    (((se.nombres)::text || ' '::text) || (se.apellidos)::text) AS secretario,
        CASE
            WHEN (c.fecharesolucion IS NULL) THEN 'VIGENTE'::text
            ELSE 'CERRADA'::text
        END AS estado
   FROM ((((public.causajudicial c
     JOIN public.secretaria s ON ((s.id = c.secretaria_id)))
     JOIN public.fiscalia f ON ((f.id = c.fiscalia_id)))
     JOIN public.persona j ON (((j.dni)::integer = (c.juez_dni)::integer)))
     JOIN public.persona se ON (((se.dni)::integer = (c.secretario_dni)::integer)));


ALTER VIEW public.vw_causas_estado OWNER TO propietario_sistema;

--
-- Name: vw_condenas_detalle; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_condenas_detalle AS
 SELECT co.id AS condena_id,
    co.acusado_id,
    p.dni,
    p.nombres,
    p.apellidos,
    a.causa_id AS numerointernoregistro,
    c.secretaria_id,
    co.fechainicio,
    co.duracionmeses,
    ((co.fechainicio + ((co.duracionmeses)::double precision * '1 mon'::interval)))::date AS fechafin,
    co.fechabajalibertad,
    co.domicilio_id,
    co.unidadcarcelaria_id,
    COALESCE((u.nombre)::character varying, (d.direccion)::character varying) AS lugar,
        CASE
            WHEN (co.fechabajalibertad IS NOT NULL) THEN 'DADA DE BAJA'::text
            WHEN (co.fechainicio > CURRENT_DATE) THEN 'PENDIENTE'::text
            WHEN (((co.fechainicio + ((co.duracionmeses)::double precision * '1 mon'::interval)))::date < CURRENT_DATE) THEN 'VENCIDA'::text
            ELSE 'VIGENTE'::text
        END AS situacion
   FROM (((((public.condena co
     JOIN public.acusado a ON ((a.id = co.acusado_id)))
     JOIN public.persona p ON (((p.dni)::integer = (a.persona_dni)::integer)))
     JOIN public.causajudicial c ON ((c.numerointernoregistro = a.causa_id)))
     LEFT JOIN public.unidadcarcelaria u ON ((u.id = co.unidadcarcelaria_id)))
     LEFT JOIN public.domicilio d ON ((d.id = co.domicilio_id)));


ALTER VIEW public.vw_condenas_detalle OWNER TO propietario_sistema;

--
-- Name: vw_domicilio_principal; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_domicilio_principal AS
 SELECT pd.persona_dni,
    pd.domicilio_id,
    d.direccion,
    pd.fechadesde
   FROM (public.propiedaddomicilio pd
     JOIN public.domicilio d ON ((d.id = pd.domicilio_id)))
  WHERE ((pd.esprincipal = true) AND (pd.fechahasta IS NULL));


ALTER VIEW public.vw_domicilio_principal OWNER TO propietario_sistema;

--
-- Name: vw_involucrados_causa; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_involucrados_causa AS
 SELECT a.causa_id AS numerointernoregistro,
    p.dni,
    p.nombres,
    p.apellidos,
    'ACUSADO'::text AS rol,
    a.estadoactual
   FROM (public.acusado a
     JOIN public.persona p ON (((p.dni)::integer = (a.persona_dni)::integer)))
UNION ALL
 SELECT c.numerointernoregistro,
    p.dni,
    p.nombres,
    p.apellidos,
    'JUEZ'::text AS rol,
    NULL::character varying AS estadoactual
   FROM (public.causajudicial c
     JOIN public.persona p ON (((p.dni)::integer = (c.juez_dni)::integer)))
UNION ALL
 SELECT c.numerointernoregistro,
    p.dni,
    p.nombres,
    p.apellidos,
    'SECRETARIO'::text AS rol,
    NULL::character varying AS estadoactual
   FROM (public.causajudicial c
     JOIN public.persona p ON (((p.dni)::integer = (c.secretario_dni)::integer)));


ALTER VIEW public.vw_involucrados_causa OWNER TO propietario_sistema;

--
-- Name: vw_relaciones_familiares; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_relaciones_familiares AS
 SELECT id,
    persona_dni,
    familiar_dni,
    tipo
   FROM public.relacionfamiliar r;


ALTER VIEW public.vw_relaciones_familiares OWNER TO propietario_sistema;

--
-- Name: vw_resumen_cambios_condena; Type: VIEW; Schema: public; Owner: propietario_sistema
--

CREATE VIEW public.vw_resumen_cambios_condena AS
 SELECT co.id AS condena_id,
    count(cc.id) FILTER (WHERE ((cc.tipocambio)::text = 'EXTENSION_CONDENA'::text)) AS extensiones,
    count(cc.id) FILTER (WHERE ((cc.tipocambio)::text = 'REDUCCION_CONDENA'::text)) AS reducciones,
    count(cc.id) FILTER (WHERE ((cc.tipocambio)::text = 'CAMBIO_UNIDAD_CARCELARIA'::text)) AS traslados,
    count(cc.id) FILTER (WHERE ((cc.tipocambio)::text = 'PRISION_DOMICILIARIA'::text)) AS pasos_domiciliaria,
    count(cc.id) AS total_cambios
   FROM (public.condena co
     LEFT JOIN public.cambiocondena cc ON ((cc.condena_id = co.id)))
  GROUP BY co.id;


ALTER VIEW public.vw_resumen_cambios_condena OWNER TO propietario_sistema;

--
-- Data for Name: acusado; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.acusado (id, estadoactual, persona_dni, causa_id) FROM stdin;
122	INDAGADO	30000162	1002
125	INDAGADO	30000165	1005
128	INDAGADO	30000168	1008
131	INDAGADO	30000171	1011
134	INDAGADO	30000174	1014
137	INDAGADO	30000177	1017
140	INDAGADO	30000180	1020
143	INDAGADO	30000183	1023
146	INDAGADO	30000186	1026
149	INDAGADO	30000189	1029
152	INDAGADO	30000192	1032
155	INDAGADO	30000195	1035
158	INDAGADO	30000198	1038
161	INDAGADO	30000201	1041
164	INDAGADO	30000204	1044
167	INDAGADO	30000207	1047
170	INDAGADO	30000210	1050
173	INDAGADO	30000213	1053
176	INDAGADO	30000216	1056
179	INDAGADO	30000219	1059
182	INDAGADO	30000222	1062
185	INDAGADO	30000225	1065
188	INDAGADO	30000228	1068
123	PROCESADO	30000163	1003
126	PROCESADO	30000166	1006
129	PROCESADO	30000169	1009
132	PROCESADO	30000172	1012
135	PROCESADO	30000175	1015
138	PROCESADO	30000178	1018
141	PROCESADO	30000181	1021
144	PROCESADO	30000184	1024
147	PROCESADO	30000187	1027
150	PROCESADO	30000190	1030
153	PROCESADO	30000193	1033
156	PROCESADO	30000196	1036
159	PROCESADO	30000199	1039
162	PROCESADO	30000202	1042
165	PROCESADO	30000205	1045
168	PROCESADO	30000208	1048
171	PROCESADO	30000211	1051
174	PROCESADO	30000214	1054
177	PROCESADO	30000217	1057
180	PROCESADO	30000220	1060
183	PROCESADO	30000223	1063
186	PROCESADO	30000226	1066
189	PROCESADO	30000229	1069
194	PROCESADO	30000044	1074
195	PROCESADO	30000045	1075
196	PROCESADO	30000046	1076
197	PROCESADO	30000047	1077
198	PROCESADO	30000048	1078
199	PROCESADO	30000049	1079
200	PROCESADO	30000050	1080
121	SOBRESEIDO	30000161	1001
124	SOBRESEIDO	30000164	1004
127	SOBRESEIDO	30000167	1007
130	SOBRESEIDO	30000170	1010
133	SOBRESEIDO	30000173	1013
136	SOBRESEIDO	30000176	1016
139	SOBRESEIDO	30000179	1019
142	SOBRESEIDO	30000182	1022
145	SOBRESEIDO	30000185	1025
148	SOBRESEIDO	30000188	1028
151	SOBRESEIDO	30000191	1031
154	SOBRESEIDO	30000194	1034
157	SOBRESEIDO	30000197	1037
160	SOBRESEIDO	30000200	1040
163	SOBRESEIDO	30000203	1043
166	SOBRESEIDO	30000206	1046
169	SOBRESEIDO	30000209	1049
172	SOBRESEIDO	30000212	1052
175	SOBRESEIDO	30000215	1055
178	SOBRESEIDO	30000218	1058
181	SOBRESEIDO	30000221	1061
184	SOBRESEIDO	30000224	1064
187	SOBRESEIDO	30000227	1067
190	SOBRESEIDO	30000230	1070
191	SOBRESEIDO	30000041	1071
192	SOBRESEIDO	30000042	1072
193	SOBRESEIDO	30000043	1073
1	CONDENADO	30000041	1001
2	CONDENADO	30000042	1002
3	CONDENADO	30000043	1003
4	CONDENADO	30000044	1004
5	CONDENADO	30000045	1005
6	CONDENADO	30000046	1006
7	CONDENADO	30000047	1007
8	CONDENADO	30000048	1008
9	CONDENADO	30000049	1009
10	CONDENADO	30000050	1010
11	CONDENADO	30000051	1011
12	CONDENADO	30000052	1012
13	CONDENADO	30000053	1013
14	CONDENADO	30000054	1014
15	CONDENADO	30000055	1015
16	CONDENADO	30000056	1016
17	CONDENADO	30000057	1017
18	CONDENADO	30000058	1018
19	CONDENADO	30000059	1019
20	CONDENADO	30000060	1020
21	CONDENADO	30000061	1021
22	CONDENADO	30000062	1022
23	CONDENADO	30000063	1023
24	CONDENADO	30000064	1024
25	CONDENADO	30000065	1025
26	CONDENADO	30000066	1026
27	CONDENADO	30000067	1027
28	CONDENADO	30000068	1028
29	CONDENADO	30000069	1029
30	CONDENADO	30000070	1030
31	CONDENADO	30000071	1031
32	CONDENADO	30000072	1032
33	CONDENADO	30000073	1033
34	CONDENADO	30000074	1034
35	CONDENADO	30000075	1035
36	CONDENADO	30000076	1036
37	CONDENADO	30000077	1037
38	CONDENADO	30000078	1038
39	CONDENADO	30000079	1039
40	CONDENADO	30000080	1040
41	CONDENADO	30000081	1041
42	CONDENADO	30000082	1042
43	CONDENADO	30000083	1043
44	CONDENADO	30000084	1044
45	CONDENADO	30000085	1045
46	CONDENADO	30000086	1046
47	CONDENADO	30000087	1047
48	CONDENADO	30000088	1048
49	CONDENADO	30000089	1049
50	CONDENADO	30000090	1050
51	CONDENADO	30000091	1051
52	CONDENADO	30000092	1052
53	CONDENADO	30000093	1053
54	CONDENADO	30000094	1054
55	CONDENADO	30000095	1055
56	CONDENADO	30000096	1056
57	CONDENADO	30000097	1057
58	CONDENADO	30000098	1058
59	CONDENADO	30000099	1059
60	CONDENADO	30000100	1060
61	CONDENADO	30000101	1061
62	CONDENADO	30000102	1062
63	CONDENADO	30000103	1063
64	CONDENADO	30000104	1064
65	CONDENADO	30000105	1065
66	CONDENADO	30000106	1066
67	CONDENADO	30000107	1067
68	CONDENADO	30000108	1068
69	CONDENADO	30000109	1069
70	CONDENADO	30000110	1070
71	CONDENADO	30000111	1071
72	CONDENADO	30000112	1072
73	CONDENADO	30000113	1073
74	CONDENADO	30000114	1074
75	CONDENADO	30000115	1075
76	CONDENADO	30000116	1076
77	CONDENADO	30000117	1077
78	CONDENADO	30000118	1078
79	CONDENADO	30000119	1079
80	CONDENADO	30000120	1080
81	CONDENADO	30000121	1081
82	CONDENADO	30000122	1082
83	CONDENADO	30000123	1083
84	CONDENADO	30000124	1084
85	CONDENADO	30000125	1085
86	CONDENADO	30000126	1086
87	CONDENADO	30000127	1087
88	CONDENADO	30000128	1088
89	CONDENADO	30000129	1089
90	CONDENADO	30000130	1090
91	CONDENADO	30000131	1091
92	CONDENADO	30000132	1092
93	CONDENADO	30000133	1093
94	CONDENADO	30000134	1094
95	CONDENADO	30000135	1095
96	CONDENADO	30000136	1096
97	CONDENADO	30000137	1097
98	CONDENADO	30000138	1098
99	CONDENADO	30000139	1099
100	CONDENADO	30000140	1100
101	CONDENADO	30000141	1101
102	CONDENADO	30000142	1102
103	CONDENADO	30000143	1103
104	CONDENADO	30000144	1104
105	CONDENADO	30000145	1105
106	CONDENADO	30000146	1106
107	CONDENADO	30000147	1107
108	CONDENADO	30000148	1108
109	CONDENADO	30000149	1109
110	CONDENADO	30000150	1110
111	CONDENADO	30000151	1111
112	CONDENADO	30000152	1112
113	CONDENADO	30000153	1113
114	CONDENADO	30000154	1114
115	CONDENADO	30000155	1115
116	CONDENADO	30000156	1116
117	CONDENADO	30000157	1117
118	CONDENADO	30000158	1118
119	CONDENADO	30000159	1119
120	CONDENADO	30000160	1120
\.


--
-- Data for Name: cambiocondena; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.cambiocondena (id, fechacambio, tipocambio, razon, condena_id, mesesvariacion, unidadcarcelaria_id) FROM stdin;
1	2026-11-21	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	101	2	\N
2	2026-11-26	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	101	2	\N
3	2026-11-26	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	101	2	\N
4	2026-11-26	REDUCCION_CONDENA	Buena conducta	101	1	\N
5	2026-11-26	REDUCCION_CONDENA	Buena conducta	101	1	\N
6	2026-11-06	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	102	2	\N
7	2026-11-11	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	102	2	\N
8	2026-11-16	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	102	2	\N
9	2026-11-21	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	102	2	\N
10	2026-11-26	REDUCCION_CONDENA	Buena conducta	102	1	\N
11	2026-11-26	REDUCCION_CONDENA	Buena conducta	102	1	\N
12	2026-10-22	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	103	2	\N
13	2026-10-27	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	103	2	\N
14	2026-11-01	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	103	2	\N
15	2026-11-06	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	103	2	\N
16	2026-11-11	REDUCCION_CONDENA	Buena conducta	103	1	\N
17	2026-11-16	REDUCCION_CONDENA	Buena conducta	103	1	\N
18	2026-11-21	REDUCCION_CONDENA	Buena conducta	103	1	\N
19	2026-10-07	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	104	2	\N
20	2026-10-12	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	104	2	\N
21	2026-10-17	REDUCCION_CONDENA	Buena conducta	104	1	\N
22	2026-10-22	REDUCCION_CONDENA	Buena conducta	104	1	\N
23	2026-09-22	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	105	2	\N
24	2026-09-27	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	105	2	\N
25	2026-10-02	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	105	2	\N
26	2026-10-07	REDUCCION_CONDENA	Buena conducta	105	1	\N
27	2017-09-27	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	30	2	\N
28	2017-10-02	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	30	2	\N
29	2017-10-07	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	30	2	\N
30	2017-10-12	EXTENSION_CONDENA	Nuevo delito cometido durante la condena	30	2	\N
31	2017-10-17	REDUCCION_CONDENA	Buena conducta	30	1	\N
32	2017-10-22	REDUCCION_CONDENA	Buena conducta	30	1	\N
33	2017-05-05	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	20	\N	6
34	2017-07-04	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	20	\N	7
35	2017-09-02	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	20	\N	8
36	2017-11-01	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	20	\N	9
37	2017-05-25	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	21	\N	7
38	2017-07-24	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	21	\N	8
39	2017-09-22	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	21	\N	9
40	2017-11-21	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	21	\N	10
41	2017-06-14	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	22	\N	8
42	2017-08-13	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	22	\N	9
43	2017-10-12	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	22	\N	10
44	2017-12-11	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	22	\N	11
45	2018-02-09	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	22	\N	12
46	2017-07-04	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	23	\N	9
47	2017-09-02	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	23	\N	10
48	2017-11-01	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	23	\N	11
49	2017-07-24	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	24	\N	10
50	2017-09-22	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	24	\N	11
51	2017-11-21	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	24	\N	12
52	2017-08-13	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	25	\N	11
53	2017-10-12	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	25	\N	12
54	2017-12-11	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	25	\N	13
55	2018-02-09	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	25	\N	14
56	2018-04-10	CAMBIO_UNIDAD_CARCELARIA	Traslado por sobrepoblación	25	\N	15
57	2016-03-31	EXTENSION_CONDENA	Incumplimiento de normas del penal	1	1	\N
58	2016-04-20	EXTENSION_CONDENA	Incumplimiento de normas del penal	2	1	\N
59	2016-05-10	EXTENSION_CONDENA	Incumplimiento de normas del penal	3	1	\N
60	2016-05-30	EXTENSION_CONDENA	Incumplimiento de normas del penal	4	1	\N
61	2016-06-19	EXTENSION_CONDENA	Incumplimiento de normas del penal	5	1	\N
62	2016-07-09	EXTENSION_CONDENA	Incumplimiento de normas del penal	6	1	\N
63	2016-07-29	EXTENSION_CONDENA	Incumplimiento de normas del penal	7	1	\N
64	2016-08-18	EXTENSION_CONDENA	Incumplimiento de normas del penal	8	1	\N
65	2016-09-07	EXTENSION_CONDENA	Incumplimiento de normas del penal	9	1	\N
66	2016-09-27	EXTENSION_CONDENA	Incumplimiento de normas del penal	10	1	\N
67	2016-10-17	EXTENSION_CONDENA	Incumplimiento de normas del penal	11	1	\N
68	2016-11-06	EXTENSION_CONDENA	Incumplimiento de normas del penal	12	1	\N
69	2016-11-26	EXTENSION_CONDENA	Incumplimiento de normas del penal	13	1	\N
70	2016-12-16	EXTENSION_CONDENA	Incumplimiento de normas del penal	14	1	\N
71	2017-01-05	EXTENSION_CONDENA	Incumplimiento de normas del penal	15	1	\N
72	2017-01-25	EXTENSION_CONDENA	Incumplimiento de normas del penal	16	1	\N
73	2017-02-14	EXTENSION_CONDENA	Incumplimiento de normas del penal	17	1	\N
74	2017-03-06	EXTENSION_CONDENA	Incumplimiento de normas del penal	18	1	\N
75	2017-03-26	EXTENSION_CONDENA	Incumplimiento de normas del penal	19	1	\N
76	2017-08-13	EXTENSION_CONDENA	Incumplimiento de normas del penal	26	1	\N
77	2017-09-02	EXTENSION_CONDENA	Incumplimiento de normas del penal	27	1	\N
78	2017-09-22	EXTENSION_CONDENA	Incumplimiento de normas del penal	28	1	\N
79	2017-10-12	EXTENSION_CONDENA	Incumplimiento de normas del penal	29	1	\N
80	2017-11-21	EXTENSION_CONDENA	Incumplimiento de normas del penal	31	1	\N
81	2017-12-11	EXTENSION_CONDENA	Incumplimiento de normas del penal	32	1	\N
82	2017-12-31	EXTENSION_CONDENA	Incumplimiento de normas del penal	33	1	\N
83	2018-01-20	EXTENSION_CONDENA	Incumplimiento de normas del penal	34	1	\N
84	2018-02-09	EXTENSION_CONDENA	Incumplimiento de normas del penal	35	1	\N
85	2018-03-01	EXTENSION_CONDENA	Incumplimiento de normas del penal	36	1	\N
86	2018-03-21	EXTENSION_CONDENA	Incumplimiento de normas del penal	37	1	\N
87	2018-04-10	EXTENSION_CONDENA	Incumplimiento de normas del penal	38	1	\N
88	2018-04-30	EXTENSION_CONDENA	Incumplimiento de normas del penal	39	1	\N
89	2018-05-20	EXTENSION_CONDENA	Incumplimiento de normas del penal	40	1	\N
90	2018-06-09	EXTENSION_CONDENA	Incumplimiento de normas del penal	41	1	\N
91	2018-06-29	EXTENSION_CONDENA	Incumplimiento de normas del penal	42	1	\N
92	2018-07-19	EXTENSION_CONDENA	Incumplimiento de normas del penal	43	1	\N
93	2018-08-08	EXTENSION_CONDENA	Incumplimiento de normas del penal	44	1	\N
94	2018-08-28	EXTENSION_CONDENA	Incumplimiento de normas del penal	45	1	\N
95	2018-09-17	EXTENSION_CONDENA	Incumplimiento de normas del penal	46	1	\N
96	2018-10-07	EXTENSION_CONDENA	Incumplimiento de normas del penal	47	1	\N
97	2018-10-27	EXTENSION_CONDENA	Incumplimiento de normas del penal	48	1	\N
98	2018-11-16	EXTENSION_CONDENA	Incumplimiento de normas del penal	49	1	\N
99	2018-12-06	EXTENSION_CONDENA	Incumplimiento de normas del penal	50	1	\N
100	2018-12-26	EXTENSION_CONDENA	Incumplimiento de normas del penal	51	1	\N
101	2019-01-15	EXTENSION_CONDENA	Incumplimiento de normas del penal	52	1	\N
102	2019-02-04	EXTENSION_CONDENA	Incumplimiento de normas del penal	53	1	\N
103	2019-02-24	EXTENSION_CONDENA	Incumplimiento de normas del penal	54	1	\N
104	2019-03-16	EXTENSION_CONDENA	Incumplimiento de normas del penal	55	1	\N
105	2019-04-05	EXTENSION_CONDENA	Incumplimiento de normas del penal	56	1	\N
106	2019-04-25	EXTENSION_CONDENA	Incumplimiento de normas del penal	57	1	\N
107	2019-05-15	EXTENSION_CONDENA	Incumplimiento de normas del penal	58	1	\N
108	2019-06-04	EXTENSION_CONDENA	Incumplimiento de normas del penal	59	1	\N
109	2019-06-24	EXTENSION_CONDENA	Incumplimiento de normas del penal	60	1	\N
110	2019-07-14	EXTENSION_CONDENA	Incumplimiento de normas del penal	61	1	\N
111	2019-08-03	EXTENSION_CONDENA	Incumplimiento de normas del penal	62	1	\N
112	2019-08-23	EXTENSION_CONDENA	Incumplimiento de normas del penal	63	1	\N
113	2019-09-12	EXTENSION_CONDENA	Incumplimiento de normas del penal	64	1	\N
114	2019-10-02	EXTENSION_CONDENA	Incumplimiento de normas del penal	65	1	\N
115	2019-10-22	EXTENSION_CONDENA	Incumplimiento de normas del penal	66	1	\N
116	2019-11-11	EXTENSION_CONDENA	Incumplimiento de normas del penal	67	1	\N
117	2019-12-01	EXTENSION_CONDENA	Incumplimiento de normas del penal	68	1	\N
118	2019-12-21	EXTENSION_CONDENA	Incumplimiento de normas del penal	69	1	\N
119	2020-01-10	EXTENSION_CONDENA	Incumplimiento de normas del penal	70	1	\N
120	2020-01-30	EXTENSION_CONDENA	Incumplimiento de normas del penal	71	1	\N
121	2020-02-19	EXTENSION_CONDENA	Incumplimiento de normas del penal	72	1	\N
122	2020-03-10	EXTENSION_CONDENA	Incumplimiento de normas del penal	73	1	\N
123	2020-03-30	EXTENSION_CONDENA	Incumplimiento de normas del penal	74	1	\N
124	2020-04-19	EXTENSION_CONDENA	Incumplimiento de normas del penal	75	1	\N
125	2021-01-04	EXTENSION_CONDENA	Incumplimiento de normas del penal	88	1	\N
126	2021-01-24	EXTENSION_CONDENA	Incumplimiento de normas del penal	89	1	\N
127	2021-02-13	EXTENSION_CONDENA	Incumplimiento de normas del penal	90	1	\N
128	2021-03-05	EXTENSION_CONDENA	Incumplimiento de normas del penal	91	1	\N
129	2021-03-25	EXTENSION_CONDENA	Incumplimiento de normas del penal	92	1	\N
130	2021-04-14	EXTENSION_CONDENA	Incumplimiento de normas del penal	93	1	\N
131	2021-05-04	EXTENSION_CONDENA	Incumplimiento de normas del penal	94	1	\N
132	2021-05-24	EXTENSION_CONDENA	Incumplimiento de normas del penal	95	1	\N
133	2021-06-13	EXTENSION_CONDENA	Incumplimiento de normas del penal	96	1	\N
134	2021-07-03	EXTENSION_CONDENA	Incumplimiento de normas del penal	97	1	\N
135	2021-07-23	EXTENSION_CONDENA	Incumplimiento de normas del penal	98	1	\N
136	2021-08-12	EXTENSION_CONDENA	Incumplimiento de normas del penal	99	1	\N
137	2021-09-01	EXTENSION_CONDENA	Incumplimiento de normas del penal	100	1	\N
138	2026-10-12	EXTENSION_CONDENA	Incumplimiento de normas del penal	106	1	\N
139	2026-09-27	EXTENSION_CONDENA	Incumplimiento de normas del penal	107	1	\N
140	2026-09-12	EXTENSION_CONDENA	Incumplimiento de normas del penal	108	1	\N
141	2026-08-28	EXTENSION_CONDENA	Incumplimiento de normas del penal	109	1	\N
142	2026-08-13	EXTENSION_CONDENA	Incumplimiento de normas del penal	110	1	\N
143	2026-05-21	EXTENSION_CONDENA	Incumplimiento de normas del penal	111	1	\N
144	2026-05-01	EXTENSION_CONDENA	Incumplimiento de normas del penal	112	1	\N
145	2026-04-11	EXTENSION_CONDENA	Incumplimiento de normas del penal	113	1	\N
146	2022-06-08	EXTENSION_CONDENA	Incumplimiento de normas del penal	114	1	\N
147	2022-06-28	EXTENSION_CONDENA	Incumplimiento de normas del penal	115	1	\N
148	2022-07-18	EXTENSION_CONDENA	Incumplimiento de normas del penal	116	1	\N
149	2022-08-07	EXTENSION_CONDENA	Incumplimiento de normas del penal	117	1	\N
150	2022-08-27	EXTENSION_CONDENA	Incumplimiento de normas del penal	118	1	\N
151	2022-09-16	EXTENSION_CONDENA	Incumplimiento de normas del penal	119	1	\N
152	2022-10-06	EXTENSION_CONDENA	Incumplimiento de normas del penal	120	1	\N
153	2016-05-10	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	1	\N	2
154	2016-05-30	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	2	\N	3
155	2016-06-19	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	3	\N	4
156	2016-07-09	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	4	\N	5
157	2016-07-29	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	5	\N	6
158	2016-08-18	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	6	\N	7
159	2016-09-07	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	7	\N	8
160	2016-09-27	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	8	\N	9
161	2016-10-17	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	9	\N	10
162	2016-11-06	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	10	\N	11
163	2016-11-26	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	11	\N	12
164	2016-12-16	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	12	\N	13
165	2017-01-05	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	13	\N	14
166	2017-01-25	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	14	\N	15
167	2017-02-14	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	15	\N	1
168	2017-03-06	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	16	\N	2
169	2017-03-26	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	17	\N	3
170	2017-04-15	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	18	\N	4
171	2017-05-05	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	19	\N	5
172	2017-09-22	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	26	\N	12
173	2017-10-12	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	27	\N	13
174	2017-11-01	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	28	\N	14
175	2017-11-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	29	\N	15
176	2017-12-31	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	31	\N	2
177	2018-01-20	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	32	\N	3
178	2018-02-09	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	33	\N	4
179	2018-03-01	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	34	\N	5
180	2018-03-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	35	\N	6
181	2018-04-10	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	36	\N	7
182	2018-04-30	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	37	\N	8
183	2018-05-20	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	38	\N	9
184	2018-06-09	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	39	\N	10
185	2018-06-29	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	40	\N	11
186	2018-07-19	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	41	\N	12
187	2018-08-08	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	42	\N	13
188	2018-08-28	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	43	\N	14
189	2018-09-17	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	44	\N	15
190	2018-10-07	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	45	\N	1
191	2018-10-27	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	46	\N	2
192	2018-11-16	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	47	\N	3
193	2018-12-06	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	48	\N	4
194	2018-12-26	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	49	\N	5
195	2019-01-15	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	50	\N	6
196	2019-02-04	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	51	\N	7
197	2019-02-24	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	52	\N	8
198	2019-03-16	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	53	\N	9
199	2019-04-05	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	54	\N	10
200	2019-04-25	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	55	\N	11
201	2019-05-15	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	56	\N	12
202	2019-06-04	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	57	\N	13
203	2019-06-24	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	58	\N	14
204	2019-07-14	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	59	\N	15
205	2019-08-03	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	60	\N	1
206	2019-08-23	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	61	\N	2
207	2019-09-12	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	62	\N	3
208	2019-10-02	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	63	\N	4
209	2019-10-22	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	64	\N	5
210	2019-11-11	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	65	\N	6
211	2019-12-01	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	66	\N	7
212	2019-12-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	67	\N	8
213	2020-01-10	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	68	\N	9
214	2020-01-30	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	69	\N	10
215	2020-02-19	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	70	\N	11
216	2020-03-10	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	71	\N	12
217	2020-03-30	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	72	\N	13
218	2020-04-19	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	73	\N	14
219	2020-05-09	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	74	\N	15
220	2020-05-29	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	75	\N	1
221	2021-02-13	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	88	\N	14
222	2021-03-05	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	89	\N	15
223	2021-03-25	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	90	\N	1
224	2021-04-14	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	91	\N	2
225	2021-05-04	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	92	\N	3
226	2021-05-24	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	93	\N	4
227	2021-06-13	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	94	\N	5
228	2021-07-03	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	95	\N	6
229	2021-07-23	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	96	\N	7
230	2021-08-12	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	97	\N	8
231	2021-09-01	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	98	\N	9
232	2021-09-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	99	\N	10
233	2021-10-11	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	100	\N	11
234	2026-11-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	106	\N	2
235	2026-11-06	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	107	\N	3
236	2026-10-22	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	108	\N	4
237	2026-10-07	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	109	\N	5
238	2026-09-22	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	110	\N	6
239	2026-06-30	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	111	\N	7
240	2026-06-10	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	112	\N	8
241	2026-05-21	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	113	\N	9
242	2022-07-18	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	114	\N	10
243	2022-08-07	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	115	\N	11
244	2022-08-27	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	116	\N	12
245	2022-09-16	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	117	\N	13
246	2022-10-06	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	118	\N	14
247	2022-10-26	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	119	\N	15
248	2022-11-15	CAMBIO_UNIDAD_CARCELARIA	Acercamiento familiar	120	\N	1
249	2016-06-19	REDUCCION_CONDENA	Estudios completados en el penal	1	1	\N
250	2016-07-09	REDUCCION_CONDENA	Estudios completados en el penal	2	1	\N
\.


--
-- Data for Name: causajudicial; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.causajudicial (numerointernoregistro, fechaalta, fecharesolucion, secretaria_id, fiscalia_id, juez_dni, secretario_dni) FROM stdin;
1001	2016-01-21	\N	2	1	30000001	30000021
1002	2016-02-10	\N	3	2	30000002	30000022
1003	2016-03-01	\N	4	3	30000003	30000023
1004	2016-03-21	\N	5	4	30000004	30000024
1005	2016-04-10	\N	6	5	30000005	30000025
1006	2016-04-30	\N	7	6	30000006	30000026
1007	2016-05-20	\N	8	7	30000007	30000027
1008	2016-06-09	\N	9	8	30000008	30000028
1009	2016-06-29	\N	10	9	30000009	30000029
1010	2016-07-19	\N	11	10	30000010	30000030
1011	2016-08-08	\N	12	11	30000011	30000031
1012	2016-08-28	\N	13	12	30000012	30000032
1013	2016-09-17	\N	14	13	30000013	30000033
1014	2016-10-07	\N	15	14	30000014	30000034
1015	2016-10-27	\N	2	15	30000015	30000035
1016	2016-11-16	\N	3	1	30000016	30000036
1017	2016-12-06	\N	4	2	30000017	30000037
1018	2016-12-26	\N	5	3	30000018	30000038
1019	2017-01-15	\N	6	4	30000019	30000039
1020	2017-02-04	\N	7	5	30000020	30000040
1021	2017-02-24	\N	8	6	30000001	30000021
1022	2017-03-16	\N	9	7	30000002	30000022
1023	2017-04-05	\N	10	8	30000003	30000023
1024	2017-04-25	\N	11	9	30000004	30000024
1025	2017-05-15	\N	12	10	30000005	30000025
1026	2017-06-04	\N	13	11	30000006	30000026
1027	2017-06-24	\N	14	12	30000007	30000027
1028	2017-07-14	\N	15	13	30000008	30000028
1029	2017-08-03	\N	2	14	30000009	30000029
1030	2017-08-23	\N	3	15	30000010	30000030
1031	2017-09-12	\N	4	1	30000011	30000031
1032	2017-10-02	\N	5	2	30000012	30000032
1033	2017-10-22	\N	6	3	30000013	30000033
1034	2017-11-11	\N	7	4	30000014	30000034
1035	2017-12-01	\N	8	5	30000015	30000035
1036	2017-12-21	\N	9	6	30000016	30000036
1037	2018-01-10	\N	10	7	30000017	30000037
1038	2018-01-30	\N	11	8	30000018	30000038
1039	2018-02-19	\N	12	9	30000019	30000039
1040	2018-03-11	\N	13	10	30000020	30000040
1041	2018-03-31	\N	14	11	30000001	30000021
1042	2018-04-20	\N	15	12	30000002	30000022
1043	2018-05-10	\N	2	13	30000003	30000023
1044	2018-05-30	\N	3	14	30000004	30000024
1045	2018-06-19	\N	4	15	30000005	30000025
1046	2018-07-09	\N	5	1	30000006	30000026
1047	2018-07-29	\N	6	2	30000007	30000027
1048	2018-08-18	\N	7	3	30000008	30000028
1049	2018-09-07	\N	8	4	30000009	30000029
1050	2018-09-27	\N	9	5	30000010	30000030
1051	2018-10-17	\N	10	6	30000011	30000031
1052	2018-11-06	\N	11	7	30000012	30000032
1053	2018-11-26	\N	12	8	30000013	30000033
1054	2018-12-16	\N	13	9	30000014	30000034
1055	2019-01-05	\N	14	10	30000015	30000035
1056	2019-01-25	\N	15	11	30000016	30000036
1057	2019-02-14	\N	2	12	30000017	30000037
1058	2019-03-06	\N	3	13	30000018	30000038
1059	2019-03-26	\N	4	14	30000019	30000039
1060	2019-04-15	\N	5	15	30000020	30000040
1061	2019-05-05	\N	6	1	30000001	30000021
1062	2019-05-25	\N	7	2	30000002	30000022
1063	2019-06-14	\N	8	3	30000003	30000023
1064	2019-07-04	\N	9	4	30000004	30000024
1065	2019-07-24	\N	10	5	30000005	30000025
1066	2019-08-13	\N	11	6	30000006	30000026
1067	2019-09-02	\N	12	7	30000007	30000027
1068	2019-09-22	\N	13	8	30000008	30000028
1069	2019-10-12	\N	14	9	30000009	30000029
1070	2019-11-01	\N	15	10	30000010	30000030
1071	2019-11-21	\N	2	11	30000011	30000031
1072	2019-12-11	\N	3	12	30000012	30000032
1073	2019-12-31	\N	4	13	30000013	30000033
1074	2020-01-20	\N	5	14	30000014	30000034
1075	2020-02-09	\N	6	15	30000015	30000035
1076	2020-02-29	\N	7	1	30000016	30000036
1077	2020-03-20	\N	8	2	30000017	30000037
1078	2020-04-09	\N	9	3	30000018	30000038
1079	2020-04-29	\N	10	4	30000019	30000039
1080	2020-05-19	\N	11	5	30000020	30000040
1101	2026-11-11	\N	1	11	30000001	30000021
1102	2026-10-27	\N	1	12	30000002	30000022
1103	2026-10-12	\N	1	13	30000003	30000023
1104	2026-09-27	\N	1	14	30000004	30000024
1105	2026-09-12	\N	1	15	30000005	30000025
1106	2026-08-28	\N	1	1	30000006	30000026
1111	2026-04-06	\N	1	6	30000011	30000031
1112	2026-03-17	\N	1	7	30000012	30000032
1113	2026-02-25	\N	1	8	30000013	30000033
1107	2026-08-13	2026-11-24	1	2	30000007	30000027
1108	2026-07-29	2026-11-24	1	3	30000008	30000028
1109	2026-07-14	2026-11-24	1	4	30000009	30000029
1110	2026-06-29	2026-11-24	1	5	30000010	30000030
1120	2022-07-28	2023-09-01	9	15	30000020	30000040
1100	2021-06-23	2022-07-28	3	10	30000020	30000040
1086	2020-09-16	2021-10-21	3	11	30000006	30000026
1084	2020-08-07	2021-09-11	15	9	30000004	30000024
1085	2020-08-27	2021-10-01	2	10	30000005	30000025
1098	2021-05-14	2022-06-18	15	8	30000018	30000038
1095	2021-03-15	2022-04-19	12	5	30000015	30000035
1091	2020-12-25	2022-01-29	8	1	30000011	30000031
1092	2021-01-14	2022-02-18	9	2	30000012	30000032
1081	2020-06-08	2021-07-13	12	6	30000001	30000021
1093	2021-02-03	2022-03-10	10	3	30000013	30000033
1089	2020-11-15	2021-12-20	6	14	30000009	30000029
1116	2022-05-09	2023-06-13	5	11	30000016	30000036
1099	2021-06-03	2022-07-08	2	9	30000019	30000039
1087	2020-10-06	2021-11-10	4	12	30000007	30000027
1117	2022-05-29	2023-07-03	6	12	30000017	30000037
1094	2021-02-23	2022-03-30	11	4	30000014	30000034
1088	2020-10-26	2021-11-30	5	13	30000008	30000028
1082	2020-06-28	2021-08-02	13	7	30000002	30000022
1115	2022-04-19	2023-05-24	4	10	30000015	30000035
1114	2022-03-30	2023-05-04	3	9	30000014	30000034
1119	2022-07-08	2023-08-12	8	14	30000019	30000039
1097	2021-04-24	2022-05-29	14	7	30000017	30000037
1096	2021-04-04	2022-05-09	13	6	30000016	30000036
1083	2020-07-18	2021-08-22	14	8	30000003	30000023
1090	2020-12-05	2022-01-09	7	15	30000010	30000030
1118	2022-06-18	2023-07-23	7	13	30000018	30000038
\.


--
-- Data for Name: condena; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.condena (id, fechainicio, duracionmeses, fechabajalibertad, acusado_id, domicilio_id, unidadcarcelaria_id) FROM stdin;
76	2020-03-30	240	\N	76	91	\N
77	2020-04-19	240	\N	77	92	\N
78	2020-05-09	240	\N	78	93	\N
79	2020-05-29	240	\N	79	94	\N
80	2020-06-18	240	\N	80	95	\N
81	2020-07-08	240	\N	81	96	\N
82	2020-07-28	240	\N	82	97	\N
83	2020-08-17	240	\N	83	98	\N
86	2020-10-16	12	\N	86	101	\N
87	2026-12-26	24	\N	87	102	\N
101	2026-11-16	64	\N	101	\N	11
102	2026-11-01	66	\N	102	\N	12
103	2026-10-17	65	\N	103	\N	13
104	2026-10-02	62	\N	104	\N	14
105	2026-09-17	65	\N	105	\N	15
30	2017-09-22	126	\N	30	\N	15
21	2017-03-26	24	\N	21	\N	10
22	2017-04-15	24	\N	22	\N	12
23	2017-05-05	24	\N	23	\N	11
24	2017-05-25	24	\N	24	\N	12
25	2017-06-14	240	\N	25	\N	15
3	2016-03-31	241	\N	3	\N	4
5	2016-05-10	61	\N	5	\N	6
7	2016-06-19	241	\N	7	\N	8
9	2016-07-29	61	\N	9	\N	10
11	2016-09-07	241	\N	11	\N	12
13	2016-10-17	61	\N	13	\N	14
14	2016-11-06	121	\N	14	\N	15
15	2016-11-26	241	\N	15	\N	1
17	2017-01-05	61	\N	17	\N	3
18	2017-01-25	121	\N	18	\N	4
19	2017-02-14	241	\N	19	\N	5
26	2017-07-04	121	\N	26	\N	12
27	2017-07-24	241	\N	27	\N	13
29	2017-09-02	61	\N	29	\N	15
31	2017-10-12	241	\N	31	\N	2
33	2017-11-21	61	\N	33	\N	4
34	2017-12-11	121	\N	34	\N	5
35	2017-12-31	241	\N	35	\N	6
37	2018-02-09	61	\N	37	\N	8
38	2018-03-01	121	\N	38	\N	9
39	2018-03-21	241	\N	39	\N	10
41	2018-04-30	61	\N	41	\N	12
42	2018-05-20	121	\N	42	\N	13
43	2018-06-09	241	\N	43	\N	14
45	2018-07-19	61	\N	45	\N	1
46	2018-08-08	121	\N	46	\N	2
47	2018-08-28	241	\N	47	\N	3
49	2018-10-07	61	\N	49	\N	5
50	2018-10-27	121	\N	50	\N	6
51	2018-11-16	241	\N	51	\N	7
53	2018-12-26	61	\N	53	\N	9
54	2019-01-15	121	\N	54	\N	10
55	2019-02-04	241	\N	55	\N	11
57	2019-03-16	61	\N	57	\N	13
58	2019-04-05	121	\N	58	\N	14
59	2019-04-25	241	\N	59	\N	15
61	2019-06-04	61	\N	61	\N	2
62	2019-06-24	121	\N	62	\N	3
63	2019-07-14	241	\N	63	\N	4
65	2019-08-23	61	\N	65	\N	6
66	2019-09-12	121	\N	66	\N	7
67	2019-10-02	241	\N	67	\N	8
69	2019-11-11	61	\N	69	\N	10
70	2019-12-01	121	\N	70	\N	11
71	2019-12-21	241	\N	71	\N	12
73	2020-01-30	61	\N	73	\N	14
74	2020-02-19	121	\N	74	\N	15
75	2020-03-10	241	\N	75	\N	1
89	2020-12-15	61	\N	89	\N	15
90	2021-01-04	121	\N	90	\N	1
91	2021-01-24	241	\N	91	\N	2
93	2021-03-05	61	\N	93	\N	4
94	2021-03-25	121	\N	94	\N	5
95	2021-04-14	241	\N	95	\N	6
97	2021-05-24	61	\N	97	\N	8
98	2021-06-13	121	\N	98	\N	9
99	2021-07-03	241	\N	99	\N	10
106	2026-09-02	61	\N	106	\N	2
107	2026-08-18	61	\N	107	\N	3
108	2026-08-03	61	\N	108	\N	4
109	2026-07-19	61	\N	109	\N	5
110	2026-07-04	61	\N	110	\N	6
111	2026-04-11	61	\N	111	\N	7
112	2026-03-22	61	\N	112	\N	8
113	2026-03-02	61	\N	113	\N	9
114	2022-04-29	121	\N	114	\N	10
115	2022-05-19	241	\N	115	\N	11
117	2022-06-28	61	\N	117	\N	13
118	2022-07-18	121	\N	118	\N	14
119	2022-08-07	241	\N	119	\N	15
1	2016-02-20	60	\N	1	\N	2
20	2017-03-06	24	2019-03-16	20	\N	9
84	2020-09-06	12	2021-09-16	84	99	\N
85	2020-09-26	12	2021-10-06	85	100	\N
4	2016-04-20	25	2018-05-30	4	\N	5
6	2016-05-30	121	2026-07-10	6	\N	7
8	2016-07-09	25	2018-08-19	8	\N	9
10	2016-08-18	121	2026-09-28	10	\N	11
12	2016-09-27	25	2018-11-06	12	\N	13
16	2016-12-16	25	2019-01-26	16	\N	2
28	2017-08-13	25	2019-09-23	28	\N	14
32	2017-11-01	25	2019-12-11	32	\N	3
36	2018-01-20	25	2020-03-01	36	\N	7
40	2018-04-10	25	2020-05-20	40	\N	11
44	2018-06-29	25	2020-08-08	44	\N	15
48	2018-09-17	25	2020-10-27	48	\N	4
52	2018-12-06	25	2021-01-16	52	\N	8
56	2019-02-24	25	2021-04-03	56	\N	12
60	2019-05-15	25	2021-06-25	60	\N	1
64	2019-08-03	25	2021-09-13	64	\N	5
68	2019-10-22	25	2021-12-02	68	\N	9
72	2020-01-10	25	2022-02-20	72	\N	13
88	2020-11-25	25	2023-01-04	88	\N	14
92	2021-02-13	25	2023-03-23	92	\N	3
96	2021-05-04	25	2023-06-14	96	\N	7
100	2021-07-23	25	2023-09-02	100	\N	11
116	2022-06-08	25	2024-07-18	116	\N	12
120	2022-08-27	25	2024-10-07	120	\N	1
2	2016-03-11	120	2026-03-21	2	\N	3
\.


--
-- Data for Name: domicilio; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.domicilio (id, direccion) FROM stdin;
1	Ruta Provincial 11 Km 7
2	Ruta Provincial 12 Km 14
3	Ruta Provincial 13 Km 21
4	Ruta Provincial 14 Km 28
5	Ruta Provincial 15 Km 35
6	Ruta Provincial 16 Km 42
7	Ruta Provincial 17 Km 49
8	Ruta Provincial 18 Km 56
9	Ruta Provincial 19 Km 63
10	Ruta Provincial 20 Km 70
11	Ruta Provincial 21 Km 77
12	Ruta Provincial 22 Km 84
13	Ruta Provincial 23 Km 91
14	Ruta Provincial 24 Km 98
15	Ruta Provincial 25 Km 105
16	Mitre 308
17	Urquiza 321
18	Sarmiento 334
19	Moreno 347
20	Alem 360
21	España 373
22	Galarza 386
23	Rocamora 399
24	San Martín 412
25	Belgrano 425
26	Rivadavia 438
27	25 de Mayo 451
28	Mitre 464
29	Urquiza 477
30	Sarmiento 490
31	Moreno 503
32	Alem 516
33	España 529
34	Galarza 542
35	Rocamora 555
36	San Martín 568
37	Belgrano 581
38	Rivadavia 594
39	25 de Mayo 607
40	Mitre 620
41	Urquiza 633
42	Sarmiento 646
43	Moreno 659
44	Alem 672
45	España 685
46	Galarza 698
47	Rocamora 711
48	San Martín 724
49	Belgrano 737
50	Rivadavia 750
51	25 de Mayo 763
52	Mitre 776
53	Urquiza 789
54	Sarmiento 802
55	Moreno 815
56	Alem 828
57	España 841
58	Galarza 854
59	Rocamora 867
60	San Martín 880
61	Belgrano 893
62	Rivadavia 906
63	25 de Mayo 919
64	Mitre 932
65	Urquiza 945
66	Sarmiento 958
67	Moreno 971
68	Alem 984
69	España 997
70	Galarza 1010
71	Rocamora 1023
72	San Martín 1036
73	Belgrano 1049
74	Rivadavia 1062
75	25 de Mayo 1075
76	Mitre 1088
77	Urquiza 1101
78	Sarmiento 1114
79	Moreno 1127
80	Alem 1140
81	España 1153
82	Galarza 1166
83	Rocamora 1179
84	San Martín 1192
85	Belgrano 1205
86	Rivadavia 1218
87	25 de Mayo 1231
88	Mitre 1244
89	Urquiza 1257
90	Sarmiento 1270
91	Moreno 1283
92	Alem 1296
93	España 1309
94	Galarza 1322
95	Rocamora 1335
96	San Martín 1348
97	Belgrano 1361
98	Rivadavia 1374
99	25 de Mayo 1387
100	Mitre 1400
101	Urquiza 1413
102	Sarmiento 1426
103	Moreno 1439
104	Alem 1452
105	España 1465
106	Galarza 1478
107	Rocamora 1491
108	San Martín 1504
109	Belgrano 1517
110	Rivadavia 1530
111	25 de Mayo 1543
112	Mitre 1556
113	Urquiza 1569
114	Sarmiento 1582
115	Moreno 1595
116	Alem 1608
117	España 1621
118	Galarza 1634
119	Rocamora 1647
120	San Martín 1660
121	Belgrano 1673
122	Rivadavia 1686
123	25 de Mayo 1699
124	Mitre 1712
125	Urquiza 1725
126	Sarmiento 1738
127	Moreno 1751
128	Alem 1764
129	España 1777
130	Galarza 1790
131	Rocamora 1803
132	San Martín 1816
133	Belgrano 1829
134	Rivadavia 1842
135	25 de Mayo 1855
136	Mitre 1868
137	Urquiza 1881
138	Sarmiento 1894
139	Moreno 1907
140	Alem 1920
141	España 1933
142	Galarza 1946
143	Rocamora 1959
144	San Martín 1972
145	Belgrano 1985
146	Rivadavia 1998
147	25 de Mayo 2011
148	Mitre 2024
149	Urquiza 2037
150	Sarmiento 2050
151	Moreno 2063
152	Alem 2076
153	España 2089
154	Galarza 2102
155	Rocamora 2115
156	San Martín 2128
157	Belgrano 2141
158	Rivadavia 2154
159	25 de Mayo 2167
160	Mitre 2180
161	Urquiza 2193
162	Sarmiento 2206
163	Moreno 2219
164	Alem 2232
165	España 2245
166	Galarza 2258
167	Rocamora 2271
168	San Martín 2284
169	Belgrano 2297
170	Rivadavia 2310
171	25 de Mayo 2323
172	Mitre 2336
173	Urquiza 2349
174	Sarmiento 2362
175	Moreno 2375
176	Alem 2388
177	España 2401
178	Galarza 2414
179	Rocamora 2427
180	San Martín 2440
181	Belgrano 2453
182	Rivadavia 2466
183	25 de Mayo 2479
184	Mitre 2492
185	Urquiza 2505
186	Sarmiento 2518
187	Moreno 2531
188	Alem 2544
189	España 2557
190	Galarza 2570
191	Rocamora 2583
192	San Martín 2596
193	Belgrano 2609
194	Rivadavia 2622
195	25 de Mayo 2635
196	Mitre 2648
197	Urquiza 2661
198	Sarmiento 2674
199	Moreno 2687
200	Alem 2700
\.


--
-- Data for Name: fiscalia; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.fiscalia (id, nombre) FROM stdin;
1	Fiscalía de Instrucción N° 1
2	Fiscalía de Instrucción N° 2
3	Fiscalía de Instrucción N° 3
4	Fiscalía de Instrucción N° 4
5	Fiscalía de Instrucción N° 5
6	Fiscalía de Instrucción N° 6
7	Fiscalía de Instrucción N° 7
8	Fiscalía de Instrucción N° 8
9	Fiscalía de Instrucción N° 9
10	Fiscalía de Instrucción N° 10
11	Fiscalía de Instrucción N° 11
12	Fiscalía de Instrucción N° 12
13	Fiscalía de Instrucción N° 13
14	Fiscalía de Instrucción N° 14
15	Fiscalía de Instrucción N° 15
\.


--
-- Data for Name: nacionalidad; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.nacionalidad (id, nombre) FROM stdin;
1	Argentina
2	Uruguaya
3	Paraguaya
4	Brasileña
5	Chilena
6	Boliviana
7	Peruana
8	Colombiana
9	Venezolana
10	Ecuatoriana
11	Mexicana
12	Española
13	Italiana
14	Estadounidense
15	China
\.


--
-- Data for Name: persona; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.persona (dni, nombres, apellidos, fechanacimiento, estadocivil, niveleducacion, nacionalidad_id, profesion_id) FROM stdin;
30000001	María	Pérez	1955-09-17	CASADO	UNIVERSITARIO	1	1
30000002	Carlos	Ruiz	1956-04-04	DIVORCIADO	UNIVERSITARIO	1	1
30000003	Ana	Suárez	1956-10-21	VIUDO	UNIVERSITARIO	1	1
30000004	Luis	Fernández	1957-05-09	CONVIVIENTE	UNIVERSITARIO	1	1
30000005	Laura	Romero	1957-11-25	SOLTERO	UNIVERSITARIO	1	1
30000006	Jorge	Benítez	1958-06-13	CASADO	UNIVERSITARIO	1	1
30000007	Sofía	Gutiérrez	1958-12-30	DIVORCIADO	UNIVERSITARIO	1	1
30000008	Pedro	Martínez	1959-07-18	VIUDO	UNIVERSITARIO	1	1
30000009	Lucía	Torres	1960-02-03	CONVIVIENTE	UNIVERSITARIO	1	1
30000010	Diego	Herrera	1960-08-21	SOLTERO	UNIVERSITARIO	1	1
30000011	Paula	Gómez	1961-03-09	CASADO	UNIVERSITARIO	1	1
30000012	Martín	Sánchez	1961-09-25	DIVORCIADO	UNIVERSITARIO	1	1
30000013	Valeria	Flores	1962-04-13	VIUDO	UNIVERSITARIO	1	1
30000014	Pablo	Giménez	1962-10-30	CONVIVIENTE	UNIVERSITARIO	1	1
30000015	Carolina	Díaz	1963-05-18	SOLTERO	UNIVERSITARIO	1	1
30000016	Andrés	Álvarez	1963-12-04	CASADO	UNIVERSITARIO	1	1
30000017	Gabriela	Medina	1964-06-21	DIVORCIADO	UNIVERSITARIO	1	1
30000018	Hugo	Rodríguez	1965-01-07	VIUDO	UNIVERSITARIO	1	1
30000019	Romina	García	1965-07-26	CONVIVIENTE	UNIVERSITARIO	1	1
30000020	Juan	Ramírez	1966-02-11	SOLTERO	UNIVERSITARIO	1	1
30000021	María	Aguirre	1965-06-30	CASADO	UNIVERSITARIO	1	1
30000022	Carlos	López	1965-12-27	DIVORCIADO	UNIVERSITARIO	1	1
30000023	Ana	Sosa	1966-06-25	VIUDO	UNIVERSITARIO	1	1
30000024	Luis	Acosta	1966-12-22	CONVIVIENTE	UNIVERSITARIO	1	1
30000025	Laura	González	1967-06-20	SOLTERO	UNIVERSITARIO	1	1
30000026	Jorge	Pérez	1967-12-17	CASADO	UNIVERSITARIO	1	1
30000027	Sofía	Ruiz	1968-06-14	DIVORCIADO	UNIVERSITARIO	1	1
30000028	Pedro	Suárez	1968-12-11	VIUDO	UNIVERSITARIO	1	1
30000029	Lucía	Fernández	1969-06-09	CONVIVIENTE	UNIVERSITARIO	1	1
30000030	Diego	Romero	1969-12-06	SOLTERO	UNIVERSITARIO	1	1
30000031	Paula	Benítez	1970-06-04	CASADO	UNIVERSITARIO	1	1
30000032	Martín	Gutiérrez	1970-12-01	DIVORCIADO	UNIVERSITARIO	1	1
30000033	Valeria	Martínez	1971-05-30	VIUDO	UNIVERSITARIO	1	1
30000034	Pablo	Torres	1971-11-26	CONVIVIENTE	UNIVERSITARIO	1	1
30000035	Carolina	Herrera	1972-05-24	SOLTERO	UNIVERSITARIO	1	1
30000036	Andrés	Gómez	1972-11-20	CASADO	UNIVERSITARIO	1	1
30000037	Gabriela	Sánchez	1973-05-19	DIVORCIADO	UNIVERSITARIO	1	1
30000038	Hugo	Flores	1973-11-15	VIUDO	UNIVERSITARIO	1	1
30000039	Romina	Giménez	1974-05-14	CONVIVIENTE	UNIVERSITARIO	1	1
30000040	Juan	Díaz	1974-11-10	SOLTERO	UNIVERSITARIO	1	1
30000041	María	Álvarez	1955-01-01	CASADO	PRIMARIO	1	2
30000042	Carlos	Medina	1955-02-15	DIVORCIADO	SECUNDARIO	1	\N
30000043	Ana	Rodríguez	1955-04-01	VIUDO	TERCIARIO	1	4
30000044	Luis	García	1955-05-16	CONVIVIENTE	UNIVERSITARIO	15	5
30000045	Laura	Ramírez	1955-06-30	SOLTERO	SIN_INSTRUCCION	1	6
30000046	Jorge	Aguirre	1955-08-14	CASADO	PRIMARIO	1	7
30000047	Sofía	López	1955-09-28	DIVORCIADO	SECUNDARIO	1	8
30000048	Pedro	Sosa	1955-11-12	VIUDO	TERCIARIO	4	\N
30000049	Lucía	Acosta	1955-12-27	CONVIVIENTE	UNIVERSITARIO	1	10
30000050	Diego	González	1956-02-10	SOLTERO	SIN_INSTRUCCION	1	11
30000051	Paula	Pérez	1956-03-26	CASADO	PRIMARIO	1	12
30000052	Martín	Ruiz	1956-05-10	DIVORCIADO	SECUNDARIO	8	13
30000053	Valeria	Suárez	1956-06-24	VIUDO	TERCIARIO	1	14
30000054	Pablo	Fernández	1956-08-08	CONVIVIENTE	UNIVERSITARIO	1	\N
30000055	Carolina	Romero	1956-09-22	SOLTERO	SIN_INSTRUCCION	1	16
30000056	Andrés	Benítez	1956-11-06	CASADO	PRIMARIO	12	17
30000057	Gabriela	Gutiérrez	1956-12-21	DIVORCIADO	SECUNDARIO	1	18
30000058	Hugo	Martínez	1957-02-04	VIUDO	TERCIARIO	1	19
30000059	Romina	Torres	1957-03-21	CONVIVIENTE	UNIVERSITARIO	1	20
30000060	Juan	Herrera	1957-05-05	SOLTERO	SIN_INSTRUCCION	1	\N
30000061	María	Gómez	1957-06-19	CASADO	PRIMARIO	1	2
30000062	Carlos	Sánchez	1957-08-03	DIVORCIADO	SECUNDARIO	1	3
30000063	Ana	Flores	1957-09-17	VIUDO	TERCIARIO	1	4
30000064	Luis	Giménez	1957-11-01	CONVIVIENTE	UNIVERSITARIO	5	5
30000065	Laura	Díaz	1957-12-16	SOLTERO	SIN_INSTRUCCION	1	6
30000066	Jorge	Álvarez	1958-01-30	CASADO	PRIMARIO	1	\N
30000067	Sofía	Medina	1958-03-16	DIVORCIADO	SECUNDARIO	1	8
30000068	Pedro	Rodríguez	1958-04-30	VIUDO	TERCIARIO	9	9
30000069	Lucía	García	1958-06-14	CONVIVIENTE	UNIVERSITARIO	1	10
30000070	Diego	Ramírez	1958-07-29	SOLTERO	SIN_INSTRUCCION	1	11
30000071	Paula	Aguirre	1958-09-12	CASADO	PRIMARIO	1	12
30000072	Martín	López	1958-10-27	DIVORCIADO	SECUNDARIO	13	\N
30000073	Valeria	Sosa	1958-12-11	VIUDO	TERCIARIO	1	14
30000074	Pablo	Acosta	1959-01-25	CONVIVIENTE	UNIVERSITARIO	1	15
30000075	Carolina	González	1959-03-11	SOLTERO	SIN_INSTRUCCION	1	16
30000076	Andrés	Pérez	1959-04-25	CASADO	PRIMARIO	2	17
30000077	Gabriela	Ruiz	1959-06-09	DIVORCIADO	SECUNDARIO	1	18
30000078	Hugo	Suárez	1959-07-24	VIUDO	TERCIARIO	1	\N
30000079	Romina	Fernández	1959-09-07	CONVIVIENTE	UNIVERSITARIO	1	20
30000080	Juan	Romero	1959-10-22	SOLTERO	SIN_INSTRUCCION	6	1
30000081	María	Benítez	1959-12-06	CASADO	PRIMARIO	1	2
30000082	Carlos	Gutiérrez	1960-01-20	DIVORCIADO	SECUNDARIO	1	3
30000083	Ana	Martínez	1960-03-05	VIUDO	TERCIARIO	1	4
30000084	Luis	Torres	1960-04-19	CONVIVIENTE	UNIVERSITARIO	10	\N
30000085	Laura	Herrera	1960-06-03	SOLTERO	SIN_INSTRUCCION	1	6
30000086	Jorge	Gómez	1960-07-18	CASADO	PRIMARIO	1	7
30000087	Sofía	Sánchez	1960-09-01	DIVORCIADO	SECUNDARIO	1	8
30000088	Pedro	Flores	1960-10-16	VIUDO	TERCIARIO	14	9
30000089	Lucía	Giménez	1960-11-30	CONVIVIENTE	UNIVERSITARIO	1	10
30000090	Diego	Díaz	1961-01-14	SOLTERO	SIN_INSTRUCCION	1	\N
30000091	Paula	Álvarez	1961-02-28	CASADO	PRIMARIO	1	12
30000092	Martín	Medina	1961-04-14	DIVORCIADO	SECUNDARIO	3	13
30000093	Valeria	Rodríguez	1961-05-29	VIUDO	TERCIARIO	1	14
30000094	Pablo	García	1961-07-13	CONVIVIENTE	UNIVERSITARIO	1	15
30000095	Carolina	Ramírez	1961-08-27	SOLTERO	SIN_INSTRUCCION	1	16
30000096	Andrés	Aguirre	1961-10-11	CASADO	PRIMARIO	7	\N
30000097	Gabriela	López	1961-11-25	DIVORCIADO	SECUNDARIO	1	18
30000098	Hugo	Sosa	1962-01-09	VIUDO	TERCIARIO	1	19
30000099	Romina	Acosta	1962-02-23	CONVIVIENTE	UNIVERSITARIO	1	20
30000100	Juan	González	1962-04-09	SOLTERO	SIN_INSTRUCCION	11	1
30000101	María	Pérez	1962-05-24	CASADO	PRIMARIO	1	2
30000102	Carlos	Ruiz	1962-07-08	DIVORCIADO	SECUNDARIO	1	\N
30000103	Ana	Suárez	1962-08-22	VIUDO	TERCIARIO	1	4
30000104	Luis	Fernández	1962-10-06	CONVIVIENTE	UNIVERSITARIO	15	5
30000105	Laura	Romero	1962-11-20	SOLTERO	SIN_INSTRUCCION	1	6
30000106	Jorge	Benítez	1963-01-04	CASADO	PRIMARIO	1	7
30000107	Sofía	Gutiérrez	1963-02-18	DIVORCIADO	SECUNDARIO	1	8
30000108	Pedro	Martínez	1963-04-04	VIUDO	TERCIARIO	4	\N
30000109	Lucía	Torres	1963-05-19	CONVIVIENTE	UNIVERSITARIO	1	10
30000110	Diego	Herrera	1963-07-03	SOLTERO	SIN_INSTRUCCION	1	11
30000111	Paula	Gómez	1963-08-17	CASADO	PRIMARIO	1	12
30000112	Martín	Sánchez	1963-10-01	DIVORCIADO	SECUNDARIO	8	13
30000113	Valeria	Flores	1963-11-15	VIUDO	TERCIARIO	1	14
30000114	Pablo	Giménez	1963-12-30	CONVIVIENTE	UNIVERSITARIO	1	\N
30000115	Carolina	Díaz	1964-02-13	SOLTERO	SIN_INSTRUCCION	1	16
30000116	Andrés	Álvarez	1964-03-29	CASADO	PRIMARIO	12	17
30000117	Gabriela	Medina	1964-05-13	DIVORCIADO	SECUNDARIO	1	18
30000118	Hugo	Rodríguez	1964-06-27	VIUDO	TERCIARIO	1	19
30000119	Romina	García	1964-08-11	CONVIVIENTE	UNIVERSITARIO	1	20
30000120	Juan	Ramírez	1964-09-25	SOLTERO	SIN_INSTRUCCION	1	\N
30000121	María	Aguirre	1964-11-09	CASADO	PRIMARIO	1	2
30000122	Carlos	López	1964-12-24	DIVORCIADO	SECUNDARIO	1	3
30000123	Ana	Sosa	1965-02-07	VIUDO	TERCIARIO	1	4
30000124	Luis	Acosta	1965-03-24	CONVIVIENTE	UNIVERSITARIO	5	5
30000125	Laura	González	1965-05-08	SOLTERO	SIN_INSTRUCCION	1	6
30000126	Jorge	Pérez	1965-06-22	CASADO	PRIMARIO	1	\N
30000127	Sofía	Ruiz	1965-08-06	DIVORCIADO	SECUNDARIO	1	8
30000128	Pedro	Suárez	1965-09-20	VIUDO	TERCIARIO	9	9
30000129	Lucía	Fernández	1965-11-04	CONVIVIENTE	UNIVERSITARIO	1	10
30000130	Diego	Romero	1965-12-19	SOLTERO	SIN_INSTRUCCION	1	11
30000131	Paula	Benítez	1966-02-02	CASADO	PRIMARIO	1	12
30000132	Martín	Gutiérrez	1966-03-19	DIVORCIADO	SECUNDARIO	13	\N
30000133	Valeria	Martínez	1966-05-03	VIUDO	TERCIARIO	1	14
30000134	Pablo	Torres	1966-06-17	CONVIVIENTE	UNIVERSITARIO	1	15
30000135	Carolina	Herrera	1966-08-01	SOLTERO	SIN_INSTRUCCION	1	16
30000136	Andrés	Gómez	1966-09-15	CASADO	PRIMARIO	2	17
30000137	Gabriela	Sánchez	1966-10-30	DIVORCIADO	SECUNDARIO	1	18
30000138	Hugo	Flores	1966-12-14	VIUDO	TERCIARIO	1	\N
30000139	Romina	Giménez	1967-01-28	CONVIVIENTE	UNIVERSITARIO	1	20
30000140	Juan	Díaz	1967-03-14	SOLTERO	SIN_INSTRUCCION	6	1
30000141	María	Álvarez	1967-04-28	CASADO	PRIMARIO	1	2
30000142	Carlos	Medina	1967-06-12	DIVORCIADO	SECUNDARIO	1	3
30000143	Ana	Rodríguez	1967-07-27	VIUDO	TERCIARIO	1	4
30000144	Luis	García	1967-09-10	CONVIVIENTE	UNIVERSITARIO	10	\N
30000145	Laura	Ramírez	1967-10-25	SOLTERO	SIN_INSTRUCCION	1	6
30000146	Jorge	Aguirre	1967-12-09	CASADO	PRIMARIO	1	7
30000147	Sofía	López	1968-01-23	DIVORCIADO	SECUNDARIO	1	8
30000148	Pedro	Sosa	1968-03-08	VIUDO	TERCIARIO	14	9
30000149	Lucía	Acosta	1968-04-22	CONVIVIENTE	UNIVERSITARIO	1	10
30000150	Diego	González	1968-06-06	SOLTERO	SIN_INSTRUCCION	1	\N
30000151	Paula	Pérez	1968-07-21	CASADO	PRIMARIO	1	12
30000152	Martín	Ruiz	1968-09-04	DIVORCIADO	SECUNDARIO	3	13
30000153	Valeria	Suárez	1968-10-19	VIUDO	TERCIARIO	1	14
30000154	Pablo	Fernández	1968-12-03	CONVIVIENTE	UNIVERSITARIO	1	15
30000155	Carolina	Romero	1969-01-17	SOLTERO	SIN_INSTRUCCION	1	16
30000156	Andrés	Benítez	1969-03-03	CASADO	PRIMARIO	7	\N
30000157	Gabriela	Gutiérrez	1969-04-17	DIVORCIADO	SECUNDARIO	1	18
30000158	Hugo	Martínez	1969-06-01	VIUDO	TERCIARIO	1	19
30000159	Romina	Torres	1969-07-16	CONVIVIENTE	UNIVERSITARIO	1	20
30000160	Juan	Herrera	1969-08-30	SOLTERO	SIN_INSTRUCCION	11	1
30000161	María	Gómez	1969-10-14	CASADO	PRIMARIO	1	2
30000162	Carlos	Sánchez	1969-11-28	DIVORCIADO	SECUNDARIO	1	\N
30000163	Ana	Flores	1970-01-12	VIUDO	TERCIARIO	1	4
30000164	Luis	Giménez	1970-02-26	CONVIVIENTE	UNIVERSITARIO	15	5
30000165	Laura	Díaz	1970-04-12	SOLTERO	SIN_INSTRUCCION	1	6
30000166	Jorge	Álvarez	1970-05-27	CASADO	PRIMARIO	1	7
30000167	Sofía	Medina	1970-07-11	DIVORCIADO	SECUNDARIO	1	8
30000168	Pedro	Rodríguez	1970-08-25	VIUDO	TERCIARIO	4	\N
30000169	Lucía	García	1970-10-09	CONVIVIENTE	UNIVERSITARIO	1	10
30000170	Diego	Ramírez	1970-11-23	SOLTERO	SIN_INSTRUCCION	1	11
30000171	Paula	Aguirre	1971-01-07	CASADO	PRIMARIO	1	12
30000172	Martín	López	1971-02-21	DIVORCIADO	SECUNDARIO	8	13
30000173	Valeria	Sosa	1971-04-07	VIUDO	TERCIARIO	1	14
30000174	Pablo	Acosta	1971-05-22	CONVIVIENTE	UNIVERSITARIO	1	\N
30000175	Carolina	González	1971-07-06	SOLTERO	SIN_INSTRUCCION	1	16
30000176	Andrés	Pérez	1971-08-20	CASADO	PRIMARIO	12	17
30000177	Gabriela	Ruiz	1971-10-04	DIVORCIADO	SECUNDARIO	1	18
30000178	Hugo	Suárez	1971-11-18	VIUDO	TERCIARIO	1	19
30000179	Romina	Fernández	1972-01-02	CONVIVIENTE	UNIVERSITARIO	1	20
30000180	Juan	Romero	1972-02-16	SOLTERO	SIN_INSTRUCCION	1	\N
30000181	María	Benítez	1972-04-01	CASADO	PRIMARIO	1	2
30000182	Carlos	Gutiérrez	1972-05-16	DIVORCIADO	SECUNDARIO	1	3
30000183	Ana	Martínez	1972-06-30	VIUDO	TERCIARIO	1	4
30000184	Luis	Torres	1972-08-14	CONVIVIENTE	UNIVERSITARIO	5	5
30000185	Laura	Herrera	1972-09-28	SOLTERO	SIN_INSTRUCCION	1	6
30000186	Jorge	Gómez	1972-11-12	CASADO	PRIMARIO	1	\N
30000187	Sofía	Sánchez	1972-12-27	DIVORCIADO	SECUNDARIO	1	8
30000188	Pedro	Flores	1973-02-10	VIUDO	TERCIARIO	9	9
30000189	Lucía	Giménez	1973-03-27	CONVIVIENTE	UNIVERSITARIO	1	10
30000190	Diego	Díaz	1973-05-11	SOLTERO	SIN_INSTRUCCION	1	11
30000191	Paula	Álvarez	1973-06-25	CASADO	PRIMARIO	1	12
30000192	Martín	Medina	1973-08-09	DIVORCIADO	SECUNDARIO	13	\N
30000193	Valeria	Rodríguez	1973-09-23	VIUDO	TERCIARIO	1	14
30000194	Pablo	García	1973-11-07	CONVIVIENTE	UNIVERSITARIO	1	15
30000195	Carolina	Ramírez	1973-12-22	SOLTERO	SIN_INSTRUCCION	1	16
30000196	Andrés	Aguirre	1974-02-05	CASADO	PRIMARIO	2	17
30000197	Gabriela	López	1974-03-22	DIVORCIADO	SECUNDARIO	1	18
30000198	Hugo	Sosa	1974-05-06	VIUDO	TERCIARIO	1	\N
30000199	Romina	Acosta	1974-06-20	CONVIVIENTE	UNIVERSITARIO	1	20
30000200	Juan	González	1974-08-04	SOLTERO	SIN_INSTRUCCION	6	1
30000201	María	Pérez	1974-09-18	CASADO	PRIMARIO	1	2
30000202	Carlos	Ruiz	1974-11-02	DIVORCIADO	SECUNDARIO	1	3
30000203	Ana	Suárez	1974-12-17	VIUDO	TERCIARIO	1	4
30000204	Luis	Fernández	1975-01-31	CONVIVIENTE	UNIVERSITARIO	10	\N
30000205	Laura	Romero	1975-03-17	SOLTERO	SIN_INSTRUCCION	1	6
30000206	Jorge	Benítez	1975-05-01	CASADO	PRIMARIO	1	7
30000207	Sofía	Gutiérrez	1975-06-15	DIVORCIADO	SECUNDARIO	1	8
30000208	Pedro	Martínez	1975-07-30	VIUDO	TERCIARIO	14	9
30000209	Lucía	Torres	1975-09-13	CONVIVIENTE	UNIVERSITARIO	1	10
30000210	Diego	Herrera	1975-10-28	SOLTERO	SIN_INSTRUCCION	1	\N
30000211	Paula	Gómez	1975-12-12	CASADO	PRIMARIO	1	12
30000212	Martín	Sánchez	1976-01-26	DIVORCIADO	SECUNDARIO	3	13
30000213	Valeria	Flores	1976-03-11	VIUDO	TERCIARIO	1	14
30000214	Pablo	Giménez	1976-04-25	CONVIVIENTE	UNIVERSITARIO	1	15
30000215	Carolina	Díaz	1976-06-09	SOLTERO	SIN_INSTRUCCION	1	16
30000216	Andrés	Álvarez	1976-07-24	CASADO	PRIMARIO	7	\N
30000217	Gabriela	Medina	1976-09-07	DIVORCIADO	SECUNDARIO	1	18
30000218	Hugo	Rodríguez	1976-10-22	VIUDO	TERCIARIO	1	19
30000219	Romina	García	1976-12-06	CONVIVIENTE	UNIVERSITARIO	1	20
30000220	Juan	Ramírez	1977-01-20	SOLTERO	SIN_INSTRUCCION	11	1
30000221	María	Aguirre	1977-03-06	CASADO	PRIMARIO	1	2
30000222	Carlos	López	1977-04-20	DIVORCIADO	SECUNDARIO	1	\N
30000223	Ana	Sosa	1977-06-04	VIUDO	TERCIARIO	1	4
30000224	Luis	Acosta	1977-07-19	CONVIVIENTE	UNIVERSITARIO	15	5
30000225	Laura	González	1977-09-02	SOLTERO	SIN_INSTRUCCION	1	6
30000226	Jorge	Pérez	1977-10-17	CASADO	PRIMARIO	1	7
30000227	Sofía	Ruiz	1977-12-01	DIVORCIADO	SECUNDARIO	1	8
30000228	Pedro	Suárez	1978-01-15	VIUDO	TERCIARIO	4	\N
30000229	Lucía	Fernández	1978-03-01	CONVIVIENTE	UNIVERSITARIO	1	10
30000230	Diego	Romero	1978-04-15	SOLTERO	SIN_INSTRUCCION	1	11
30000231	Paula	Benítez	1978-05-30	CASADO	PRIMARIO	1	12
30000232	Martín	Gutiérrez	1978-07-14	DIVORCIADO	SECUNDARIO	8	13
30000233	Valeria	Martínez	1978-08-28	VIUDO	TERCIARIO	1	14
30000234	Pablo	Torres	1978-10-12	CONVIVIENTE	UNIVERSITARIO	1	\N
30000235	Carolina	Herrera	1978-11-26	SOLTERO	SIN_INSTRUCCION	1	16
30000236	Andrés	Gómez	1979-01-10	CASADO	PRIMARIO	12	17
30000237	Gabriela	Sánchez	1979-02-24	DIVORCIADO	SECUNDARIO	1	18
30000238	Hugo	Flores	1979-04-10	VIUDO	TERCIARIO	1	19
30000239	Romina	Giménez	1979-05-25	CONVIVIENTE	UNIVERSITARIO	1	20
30000240	Juan	Díaz	1979-07-09	SOLTERO	SIN_INSTRUCCION	1	\N
30000241	María	Álvarez	1979-08-23	CASADO	PRIMARIO	1	2
30000242	Carlos	Medina	1979-10-07	DIVORCIADO	SECUNDARIO	1	3
30000243	Ana	Rodríguez	1979-11-21	VIUDO	TERCIARIO	1	4
30000244	Luis	García	1980-01-05	CONVIVIENTE	UNIVERSITARIO	5	5
30000245	Laura	Ramírez	1980-02-19	SOLTERO	SIN_INSTRUCCION	1	6
30000246	Jorge	Aguirre	1980-04-04	CASADO	PRIMARIO	1	\N
30000247	Sofía	López	1980-05-19	DIVORCIADO	SECUNDARIO	1	8
30000248	Pedro	Sosa	1980-07-03	VIUDO	TERCIARIO	9	9
30000249	Lucía	Acosta	1980-08-17	CONVIVIENTE	UNIVERSITARIO	1	10
30000250	Diego	González	1980-10-01	SOLTERO	SIN_INSTRUCCION	1	11
30000251	Paula	Pérez	1980-11-15	CASADO	PRIMARIO	1	12
30000252	Martín	Ruiz	1980-12-30	DIVORCIADO	SECUNDARIO	13	\N
30000253	Valeria	Suárez	1981-02-13	VIUDO	TERCIARIO	1	14
30000254	Pablo	Fernández	1981-03-30	CONVIVIENTE	UNIVERSITARIO	1	15
30000255	Carolina	Romero	1981-05-14	SOLTERO	SIN_INSTRUCCION	1	16
30000256	Andrés	Benítez	1981-06-28	CASADO	PRIMARIO	2	17
30000257	Gabriela	Gutiérrez	1981-08-12	DIVORCIADO	SECUNDARIO	1	18
30000258	Hugo	Martínez	1981-09-26	VIUDO	TERCIARIO	1	\N
30000259	Romina	Torres	1981-11-10	CONVIVIENTE	UNIVERSITARIO	1	20
30000260	Juan	Herrera	1981-12-25	SOLTERO	SIN_INSTRUCCION	6	1
30000261	María	Gómez	1982-02-08	CASADO	PRIMARIO	1	2
30000262	Carlos	Sánchez	1982-03-25	DIVORCIADO	SECUNDARIO	1	3
30000263	Ana	Flores	1982-05-09	VIUDO	TERCIARIO	1	4
30000264	Luis	Giménez	1982-06-23	CONVIVIENTE	UNIVERSITARIO	10	\N
30000265	Laura	Díaz	1982-08-07	SOLTERO	SIN_INSTRUCCION	1	6
30000266	Jorge	Álvarez	1982-09-21	CASADO	PRIMARIO	1	7
30000267	Sofía	Medina	1982-11-05	DIVORCIADO	SECUNDARIO	1	8
30000268	Pedro	Rodríguez	1982-12-20	VIUDO	TERCIARIO	14	9
30000269	Lucía	García	1983-02-03	CONVIVIENTE	UNIVERSITARIO	1	10
30000270	Diego	Ramírez	1983-03-20	SOLTERO	SIN_INSTRUCCION	1	\N
30000271	Paula	Aguirre	1983-05-04	CASADO	PRIMARIO	1	12
30000272	Martín	López	1983-06-18	DIVORCIADO	SECUNDARIO	3	13
30000273	Valeria	Sosa	1983-08-02	VIUDO	TERCIARIO	1	14
30000274	Pablo	Acosta	1983-09-16	CONVIVIENTE	UNIVERSITARIO	1	15
30000275	Carolina	González	1983-10-31	SOLTERO	SIN_INSTRUCCION	1	16
30000276	Andrés	Pérez	1983-12-15	CASADO	PRIMARIO	7	\N
30000277	Gabriela	Ruiz	1984-01-29	DIVORCIADO	SECUNDARIO	1	18
30000278	Hugo	Suárez	1984-03-14	VIUDO	TERCIARIO	1	19
30000279	Romina	Fernández	1984-04-28	CONVIVIENTE	UNIVERSITARIO	1	20
30000280	Juan	Romero	1984-06-12	SOLTERO	SIN_INSTRUCCION	11	1
30000281	María	Benítez	1984-07-27	CASADO	PRIMARIO	1	2
30000282	Carlos	Gutiérrez	1984-09-10	DIVORCIADO	SECUNDARIO	1	\N
30000283	Ana	Martínez	1984-10-25	VIUDO	TERCIARIO	1	4
30000284	Luis	Torres	1984-12-09	CONVIVIENTE	UNIVERSITARIO	15	5
30000285	Laura	Herrera	1985-01-23	SOLTERO	SIN_INSTRUCCION	1	6
30000286	Jorge	Gómez	1985-03-09	CASADO	PRIMARIO	1	7
30000287	Sofía	Sánchez	1985-04-23	DIVORCIADO	SECUNDARIO	1	8
30000288	Pedro	Flores	1985-06-07	VIUDO	TERCIARIO	4	\N
30000289	Lucía	Giménez	1985-07-22	CONVIVIENTE	UNIVERSITARIO	1	10
30000290	Diego	Díaz	1985-09-05	SOLTERO	SIN_INSTRUCCION	1	11
30000291	Paula	Álvarez	1985-10-20	CASADO	PRIMARIO	1	12
30000292	Martín	Medina	1985-12-04	DIVORCIADO	SECUNDARIO	8	13
30000293	Valeria	Rodríguez	1986-01-18	VIUDO	TERCIARIO	1	14
30000294	Pablo	García	1986-03-04	CONVIVIENTE	UNIVERSITARIO	1	\N
30000295	Carolina	Ramírez	1986-04-18	SOLTERO	SIN_INSTRUCCION	1	16
30000296	Andrés	Aguirre	1986-06-02	CASADO	PRIMARIO	12	17
30000297	Gabriela	López	1986-07-17	DIVORCIADO	SECUNDARIO	1	18
30000298	Hugo	Sosa	1986-08-31	VIUDO	TERCIARIO	1	19
30000299	Romina	Acosta	1986-10-15	CONVIVIENTE	UNIVERSITARIO	1	20
30000300	Juan	González	1986-11-29	SOLTERO	SIN_INSTRUCCION	1	\N
\.


--
-- Data for Name: profesion; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.profesion (id, nombre) FROM stdin;
1	Abogado
2	Comerciante
3	Docente
4	Albañil
5	Electricista
6	Médico
7	Enfermero
8	Contador
9	Mecánico
10	Chofer
11	Programador
12	Carpintero
13	Plomero
14	Empleado administrativo
15	Agricultor
16	Cocinero
17	Vendedor
18	Policía
19	Arquitecto
20	Estudiante
\.


--
-- Data for Name: propiedaddomicilio; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.propiedaddomicilio (id, persona_dni, domicilio_id, fechadesde, fechahasta, esprincipal) FROM stdin;
76	30000116	91	2010-04-27	\N	t
77	30000117	92	2010-04-28	\N	t
78	30000118	93	2010-04-29	\N	t
79	30000119	94	2010-04-30	\N	t
80	30000120	95	2010-05-01	\N	t
81	30000121	96	2010-05-02	\N	t
82	30000122	97	2010-05-03	\N	t
83	30000123	98	2010-05-04	\N	t
84	30000124	99	2010-05-05	\N	t
85	30000125	100	2010-05-06	\N	t
86	30000126	101	2010-05-07	\N	t
87	30000127	102	2010-05-08	\N	t
88	30000128	103	2010-05-09	\N	t
89	30000129	104	2010-05-10	\N	t
90	30000130	105	2010-05-11	\N	t
91	30000131	106	2010-05-12	\N	t
92	30000132	107	2010-05-13	\N	t
93	30000133	108	2010-05-14	\N	t
94	30000134	109	2010-05-15	\N	t
95	30000135	110	2010-05-16	\N	t
96	30000136	111	2010-05-17	\N	t
97	30000137	112	2010-05-18	\N	t
98	30000138	113	2010-05-19	\N	t
99	30000139	114	2010-05-20	\N	t
100	30000140	115	2010-05-21	\N	t
101	30000141	116	2010-05-22	\N	t
102	30000142	117	2010-05-23	\N	t
103	30000143	118	2010-05-24	\N	t
104	30000144	119	2010-05-25	\N	t
105	30000145	120	2010-05-26	\N	t
106	30000146	121	2010-05-27	\N	t
107	30000147	122	2010-05-28	\N	t
108	30000148	123	2010-05-29	\N	t
109	30000149	124	2010-05-30	\N	t
110	30000150	125	2010-05-31	\N	t
111	30000151	126	2010-06-01	\N	t
112	30000152	127	2010-06-02	\N	t
113	30000153	128	2010-06-03	\N	t
114	30000154	129	2010-06-04	\N	t
115	30000155	130	2010-06-05	\N	t
116	30000156	131	2010-06-06	\N	t
117	30000157	132	2010-06-07	\N	t
118	30000158	133	2010-06-08	\N	t
119	30000159	134	2010-06-09	\N	t
120	30000160	135	2010-06-10	\N	t
121	30000161	136	2010-06-11	\N	t
122	30000162	137	2010-06-12	\N	t
123	30000163	138	2010-06-13	\N	t
124	30000164	139	2010-06-14	\N	t
125	30000165	140	2010-06-15	\N	t
126	30000166	141	2010-06-16	\N	t
127	30000167	142	2010-06-17	\N	t
128	30000168	143	2010-06-18	\N	t
129	30000169	144	2010-06-19	\N	t
130	30000170	145	2010-06-20	\N	t
131	30000171	146	2010-06-21	\N	t
132	30000172	147	2010-06-22	\N	t
133	30000173	148	2010-06-23	\N	t
134	30000174	149	2010-06-24	\N	t
135	30000175	150	2010-06-25	\N	t
136	30000176	151	2010-06-26	\N	t
137	30000177	152	2010-06-27	\N	t
138	30000178	153	2010-06-28	\N	t
139	30000179	154	2010-06-29	\N	t
140	30000180	155	2010-06-30	\N	t
141	30000181	156	2010-07-01	\N	t
142	30000182	157	2010-07-02	\N	t
143	30000183	158	2010-07-03	\N	t
144	30000184	159	2010-07-04	\N	t
145	30000185	160	2010-07-05	\N	t
146	30000186	161	2010-07-06	\N	t
147	30000187	162	2010-07-07	\N	t
148	30000188	163	2010-07-08	\N	t
149	30000189	164	2010-07-09	\N	t
150	30000190	165	2010-07-10	\N	t
151	30000191	166	2010-07-11	\N	t
152	30000192	167	2010-07-12	\N	t
153	30000193	168	2010-07-13	\N	t
154	30000194	169	2010-07-14	\N	t
155	30000195	170	2010-07-15	\N	t
156	30000196	171	2010-07-16	\N	t
157	30000197	172	2010-07-17	\N	t
158	30000198	173	2010-07-18	\N	t
159	30000199	174	2010-07-19	\N	t
160	30000200	175	2010-07-20	\N	t
161	30000201	176	2010-07-21	\N	t
162	30000202	177	2010-07-22	\N	t
163	30000203	178	2010-07-23	\N	t
164	30000204	179	2010-07-24	\N	t
165	30000205	180	2010-07-25	\N	t
166	30000206	181	2010-07-26	\N	t
167	30000207	182	2010-07-27	\N	t
168	30000208	183	2010-07-28	\N	t
169	30000209	184	2010-07-29	\N	t
170	30000210	185	2010-07-30	\N	t
171	30000211	186	2010-07-31	\N	t
172	30000212	187	2010-08-01	\N	t
173	30000213	188	2010-08-02	\N	t
174	30000214	189	2010-08-03	\N	t
175	30000215	190	2010-08-04	\N	t
176	30000216	191	2010-08-05	\N	t
177	30000217	192	2010-08-06	\N	t
178	30000218	193	2010-08-07	\N	t
179	30000219	194	2010-08-08	\N	t
180	30000220	195	2010-08-09	\N	t
181	30000221	196	2010-08-10	\N	t
182	30000222	197	2010-08-11	\N	t
183	30000223	198	2010-08-12	\N	t
184	30000224	199	2010-08-13	\N	t
185	30000225	200	2010-08-14	\N	t
1	30000041	16	2010-02-11	2022-03-01	t
186	30000226	16	2022-03-01	\N	t
2	30000042	17	2010-02-12	2022-03-04	t
187	30000227	17	2022-03-04	\N	t
3	30000043	18	2010-02-13	2022-03-07	t
188	30000228	18	2022-03-07	\N	t
4	30000044	19	2010-02-14	2022-03-10	t
189	30000229	19	2022-03-10	\N	t
5	30000045	20	2010-02-15	2022-03-13	t
190	30000230	20	2022-03-13	\N	t
6	30000046	21	2010-02-16	2022-03-16	t
191	30000231	21	2022-03-16	\N	t
7	30000047	22	2010-02-17	2022-03-19	t
192	30000232	22	2022-03-19	\N	t
8	30000048	23	2010-02-18	2022-03-22	t
193	30000233	23	2022-03-22	\N	t
9	30000049	24	2010-02-19	2022-03-25	t
194	30000234	24	2022-03-25	\N	t
10	30000050	25	2010-02-20	2022-03-28	t
195	30000235	25	2022-03-28	\N	t
11	30000051	26	2010-02-21	2022-03-31	t
196	30000236	26	2022-03-31	\N	t
12	30000052	27	2010-02-22	2022-04-03	t
197	30000237	27	2022-04-03	\N	t
13	30000053	28	2010-02-23	2022-04-06	t
198	30000238	28	2022-04-06	\N	t
14	30000054	29	2010-02-24	2022-04-09	t
199	30000239	29	2022-04-09	\N	t
15	30000055	30	2010-02-25	2022-04-12	t
200	30000240	30	2022-04-12	\N	t
16	30000056	31	2010-02-26	2022-04-15	t
201	30000241	31	2022-04-15	\N	t
17	30000057	32	2010-02-27	2022-04-18	t
202	30000242	32	2022-04-18	\N	t
18	30000058	33	2010-02-28	2022-04-21	t
203	30000243	33	2022-04-21	\N	t
19	30000059	34	2010-03-01	2022-04-24	t
204	30000244	34	2022-04-24	\N	t
20	30000060	35	2010-03-02	2022-04-27	t
205	30000245	35	2022-04-27	\N	t
21	30000061	36	2010-03-03	2022-04-30	t
206	30000246	36	2022-04-30	\N	t
22	30000062	37	2010-03-04	2022-05-03	t
207	30000247	37	2022-05-03	\N	t
23	30000063	38	2010-03-05	2022-05-06	t
208	30000248	38	2022-05-06	\N	t
24	30000064	39	2010-03-06	2022-05-09	t
209	30000249	39	2022-05-09	\N	t
25	30000065	40	2010-03-07	2022-05-12	t
210	30000250	40	2022-05-12	\N	t
26	30000066	41	2010-03-08	2022-05-15	t
211	30000251	41	2022-05-15	\N	t
27	30000067	42	2010-03-09	2022-05-18	t
212	30000252	42	2022-05-18	\N	t
28	30000068	43	2010-03-10	2022-05-21	t
213	30000253	43	2022-05-21	\N	t
29	30000069	44	2010-03-11	2022-05-24	t
214	30000254	44	2022-05-24	\N	t
30	30000070	45	2010-03-12	2022-05-27	t
215	30000255	45	2022-05-27	\N	t
31	30000071	46	2010-03-13	2022-05-30	t
216	30000256	46	2022-05-30	\N	t
32	30000072	47	2010-03-14	2022-06-02	t
217	30000257	47	2022-06-02	\N	t
33	30000073	48	2010-03-15	2022-06-05	t
218	30000258	48	2022-06-05	\N	t
34	30000074	49	2010-03-16	2022-06-08	t
219	30000259	49	2022-06-08	\N	t
35	30000075	50	2010-03-17	2022-06-11	t
220	30000260	50	2022-06-11	\N	t
36	30000076	51	2010-03-18	2022-06-14	t
221	30000261	51	2022-06-14	\N	t
37	30000077	52	2010-03-19	2022-06-17	t
222	30000262	52	2022-06-17	\N	t
38	30000078	53	2010-03-20	2022-06-20	t
223	30000263	53	2022-06-20	\N	t
39	30000079	54	2010-03-21	2022-06-23	t
224	30000264	54	2022-06-23	\N	t
40	30000080	55	2010-03-22	2022-06-26	t
225	30000265	55	2022-06-26	\N	t
41	30000081	56	2010-03-23	2022-06-29	t
226	30000266	56	2022-06-29	\N	t
42	30000082	57	2010-03-24	2022-07-02	t
227	30000267	57	2022-07-02	\N	t
43	30000083	58	2010-03-25	2022-07-05	t
228	30000268	58	2022-07-05	\N	t
44	30000084	59	2010-03-26	2022-07-08	t
229	30000269	59	2022-07-08	\N	t
45	30000085	60	2010-03-27	2022-07-11	t
230	30000270	60	2022-07-11	\N	t
46	30000086	61	2010-03-28	2022-07-14	t
231	30000271	61	2022-07-14	\N	t
47	30000087	62	2010-03-29	2022-07-17	t
232	30000272	62	2022-07-17	\N	t
48	30000088	63	2010-03-30	2022-07-20	t
233	30000273	63	2022-07-20	\N	t
49	30000089	64	2010-03-31	2022-07-23	t
234	30000274	64	2022-07-23	\N	t
50	30000090	65	2010-04-01	2022-07-26	t
235	30000275	65	2022-07-26	\N	t
51	30000091	66	2010-04-02	2022-07-29	t
236	30000276	66	2022-07-29	\N	t
52	30000092	67	2010-04-03	2022-08-01	t
237	30000277	67	2022-08-01	\N	t
53	30000093	68	2010-04-04	2022-08-04	t
238	30000278	68	2022-08-04	\N	t
54	30000094	69	2010-04-05	2022-08-07	t
239	30000279	69	2022-08-07	\N	t
55	30000095	70	2010-04-06	2022-08-10	t
240	30000280	70	2022-08-10	\N	t
56	30000096	71	2010-04-07	2022-08-13	t
241	30000281	71	2022-08-13	\N	t
57	30000097	72	2010-04-08	2022-08-16	t
242	30000282	72	2022-08-16	\N	t
58	30000098	73	2010-04-09	2022-08-19	t
243	30000283	73	2022-08-19	\N	t
59	30000099	74	2010-04-10	2022-08-22	t
244	30000284	74	2022-08-22	\N	t
60	30000100	75	2010-04-11	2022-08-25	t
245	30000285	75	2022-08-25	\N	t
61	30000101	76	2010-04-12	2022-08-28	t
246	30000286	76	2022-08-28	\N	t
62	30000102	77	2010-04-13	2022-08-31	t
247	30000287	77	2022-08-31	\N	t
63	30000103	78	2010-04-14	2022-09-03	t
248	30000288	78	2022-09-03	\N	t
64	30000104	79	2010-04-15	2022-09-06	t
249	30000289	79	2022-09-06	\N	t
65	30000105	80	2010-04-16	2022-09-09	t
250	30000290	80	2022-09-09	\N	t
66	30000106	81	2010-04-17	2022-09-12	t
251	30000291	81	2022-09-12	\N	t
67	30000107	82	2010-04-18	2022-09-15	t
252	30000292	82	2022-09-15	\N	t
68	30000108	83	2010-04-19	2022-09-18	t
253	30000293	83	2022-09-18	\N	t
69	30000109	84	2010-04-20	2022-09-21	t
254	30000294	84	2022-09-21	\N	t
70	30000110	85	2010-04-21	2022-09-24	t
255	30000295	85	2022-09-24	\N	t
71	30000111	86	2010-04-22	2022-09-27	t
256	30000296	86	2022-09-27	\N	t
72	30000112	87	2010-04-23	2022-09-30	t
257	30000297	87	2022-09-30	\N	t
73	30000113	88	2010-04-24	2022-10-03	t
258	30000298	88	2022-10-03	\N	t
74	30000114	89	2010-04-25	2022-10-06	t
259	30000299	89	2022-10-06	\N	t
75	30000115	90	2010-04-26	2022-10-09	t
260	30000300	90	2022-10-09	\N	t
\.


--
-- Data for Name: relacionfamiliar; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.relacionfamiliar (id, tipo, persona_dni, familiar_dni) FROM stdin;
1	PADRE	30000210	30000090
2	HERMANO	30000091	30000211
3	HIJO	30000092	30000212
4	HERMANO	30000093	30000013
5	HERMANO	30000231	30000232
6	PADRE	30000232	30000233
7	MADRE	30000233	30000234
8	HIJO	30000234	30000235
9	HERMANO	30000235	30000236
10	PADRE	30000236	30000237
11	MADRE	30000237	30000238
12	HIJO	30000238	30000239
13	HERMANO	30000239	30000240
14	PADRE	30000240	30000241
15	MADRE	30000241	30000242
16	HIJO	30000242	30000243
17	HERMANO	30000243	30000244
18	PADRE	30000244	30000245
19	MADRE	30000245	30000246
20	HIJO	30000246	30000247
21	HERMANO	30000247	30000248
22	PADRE	30000248	30000249
23	MADRE	30000249	30000250
24	HIJO	30000250	30000251
25	HERMANO	30000251	30000252
26	PADRE	30000252	30000253
27	MADRE	30000253	30000254
28	HIJO	30000254	30000255
29	HERMANO	30000255	30000256
30	PADRE	30000256	30000257
31	MADRE	30000257	30000258
32	HIJO	30000258	30000259
33	HERMANO	30000259	30000260
34	PADRE	30000260	30000261
35	MADRE	30000261	30000262
36	HIJO	30000262	30000263
37	HERMANO	30000263	30000264
38	PADRE	30000264	30000265
39	MADRE	30000265	30000266
40	HIJO	30000266	30000267
41	HERMANO	30000267	30000268
42	PADRE	30000268	30000269
43	MADRE	30000269	30000270
44	HIJO	30000270	30000271
45	HERMANO	30000271	30000272
46	PADRE	30000272	30000273
47	MADRE	30000273	30000274
48	HIJO	30000274	30000275
49	HERMANO	30000275	30000276
50	PADRE	30000276	30000277
51	MADRE	30000277	30000278
52	HIJO	30000278	30000279
53	HERMANO	30000279	30000280
54	PADRE	30000280	30000281
55	MADRE	30000281	30000282
56	HIJO	30000282	30000283
57	HERMANO	30000283	30000284
58	PADRE	30000284	30000285
59	MADRE	30000285	30000286
60	HIJO	30000286	30000287
61	HERMANO	30000287	30000288
62	PADRE	30000288	30000289
63	MADRE	30000289	30000290
64	HIJO	30000290	30000291
65	HERMANO	30000291	30000292
66	PADRE	30000292	30000293
67	MADRE	30000293	30000294
68	HIJO	30000294	30000295
69	HERMANO	30000295	30000296
70	PADRE	30000296	30000297
71	MADRE	30000297	30000298
72	HIJO	30000298	30000299
73	HERMANO	30000299	30000300
74	PADRE	30000300	30000231
75	MADRE	30000231	30000235
76	HIJO	30000232	30000236
77	HERMANO	30000233	30000237
78	PADRE	30000234	30000238
79	MADRE	30000235	30000239
80	HIJO	30000236	30000240
81	HERMANO	30000237	30000241
82	PADRE	30000238	30000242
83	MADRE	30000239	30000243
84	HIJO	30000240	30000244
85	HERMANO	30000241	30000245
86	PADRE	30000242	30000246
87	MADRE	30000243	30000247
88	HIJO	30000244	30000248
89	HERMANO	30000245	30000249
90	PADRE	30000246	30000250
91	MADRE	30000247	30000251
92	HIJO	30000248	30000252
93	HERMANO	30000249	30000253
94	PADRE	30000250	30000254
95	MADRE	30000251	30000255
96	HIJO	30000252	30000256
97	HERMANO	30000253	30000257
98	PADRE	30000254	30000258
99	MADRE	30000255	30000259
100	HIJO	30000256	30000260
101	HERMANO	30000257	30000261
102	PADRE	30000258	30000262
103	MADRE	30000259	30000263
104	HIJO	30000260	30000264
105	HERMANO	30000261	30000265
106	PADRE	30000262	30000266
107	MADRE	30000263	30000267
108	HIJO	30000264	30000268
109	HERMANO	30000265	30000269
110	PADRE	30000266	30000270
111	MADRE	30000267	30000271
112	HIJO	30000268	30000272
113	HERMANO	30000269	30000273
114	PADRE	30000270	30000274
115	MADRE	30000271	30000275
116	HIJO	30000272	30000276
117	HERMANO	30000273	30000277
118	PADRE	30000274	30000278
119	MADRE	30000275	30000279
120	HIJO	30000276	30000280
121	HERMANO	30000277	30000281
122	PADRE	30000278	30000282
123	MADRE	30000279	30000283
124	HIJO	30000280	30000284
125	HERMANO	30000281	30000285
126	PADRE	30000282	30000286
127	MADRE	30000283	30000287
128	HIJO	30000284	30000288
129	HERMANO	30000285	30000289
130	PADRE	30000286	30000290
131	MADRE	30000287	30000291
132	HIJO	30000288	30000292
133	HERMANO	30000289	30000293
134	PADRE	30000290	30000294
135	MADRE	30000291	30000295
136	HIJO	30000292	30000296
137	HERMANO	30000293	30000297
138	PADRE	30000294	30000298
139	MADRE	30000295	30000299
140	HIJO	30000296	30000300
141	HERMANO	30000297	30000231
142	PADRE	30000298	30000232
143	MADRE	30000299	30000233
144	HIJO	30000300	30000234
145	HERMANO	30000231	30000238
146	PADRE	30000232	30000239
147	MADRE	30000233	30000240
148	HIJO	30000234	30000241
149	HERMANO	30000235	30000242
150	PADRE	30000236	30000243
\.


--
-- Data for Name: secretaria; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.secretaria (id, nombre) FROM stdin;
1	Secretaría Penal N° 1
2	Secretaría Penal N° 2
3	Secretaría Penal N° 3
4	Secretaría Penal N° 4
5	Secretaría Penal N° 5
6	Secretaría Penal N° 6
7	Secretaría Penal N° 7
8	Secretaría Penal N° 8
9	Secretaría Penal N° 9
10	Secretaría Penal N° 10
11	Secretaría Penal N° 11
12	Secretaría Penal N° 12
13	Secretaría Penal N° 13
14	Secretaría Penal N° 14
15	Secretaría Penal N° 15
\.


--
-- Data for Name: unidadcarcelaria; Type: TABLE DATA; Schema: public; Owner: propietario_sistema
--

COPY public.unidadcarcelaria (id, nombre, domicilio_id) FROM stdin;
1	Unidad Penal N° 1	1
2	Unidad Penal N° 2	2
3	Unidad Penal N° 3	3
4	Unidad Penal N° 4	4
5	Unidad Penal N° 5	5
6	Unidad Penal N° 6	6
7	Unidad Penal N° 7	7
8	Unidad Penal N° 8	8
9	Unidad Penal N° 9	9
10	Unidad Penal N° 10	10
11	Unidad Penal N° 11	11
12	Unidad Penal N° 12	12
13	Unidad Penal N° 13	13
14	Unidad Penal N° 14	14
15	Unidad Penal N° 15	15
\.


--
-- Name: acusado_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.acusado_id_seq', 202, true);


--
-- Name: cambiocondena_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.cambiocondena_id_seq', 265, true);


--
-- Name: condena_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.condena_id_seq', 126, true);


--
-- Name: domicilio_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.domicilio_id_seq', 202, true);


--
-- Name: fiscalia_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.fiscalia_id_seq', 15, true);


--
-- Name: nacionalidad_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.nacionalidad_id_seq', 15, true);


--
-- Name: profesion_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.profesion_id_seq', 20, true);


--
-- Name: propiedaddomicilio_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.propiedaddomicilio_id_seq', 265, true);


--
-- Name: relacionfamiliar_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.relacionfamiliar_id_seq', 151, true);


--
-- Name: secretaria_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.secretaria_id_seq', 15, true);


--
-- Name: unidadcarcelaria_id_seq; Type: SEQUENCE SET; Schema: public; Owner: propietario_sistema
--

SELECT pg_catalog.setval('public.unidadcarcelaria_id_seq', 15, true);


--
-- Name: acusado acusado_persona_dni_causa_id_key; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.acusado
    ADD CONSTRAINT acusado_persona_dni_causa_id_key UNIQUE (persona_dni, causa_id);


--
-- Name: acusado acusado_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.acusado
    ADD CONSTRAINT acusado_pkey PRIMARY KEY (id);


--
-- Name: cambiocondena cambiocondena_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.cambiocondena
    ADD CONSTRAINT cambiocondena_pkey PRIMARY KEY (id);


--
-- Name: causajudicial causajudicial_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.causajudicial
    ADD CONSTRAINT causajudicial_pkey PRIMARY KEY (numerointernoregistro);


--
-- Name: condena condena_acusado_id_key; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.condena
    ADD CONSTRAINT condena_acusado_id_key UNIQUE (acusado_id);


--
-- Name: condena condena_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.condena
    ADD CONSTRAINT condena_pkey PRIMARY KEY (id);


--
-- Name: domicilio domicilio_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.domicilio
    ADD CONSTRAINT domicilio_pkey PRIMARY KEY (id);


--
-- Name: fiscalia fiscalia_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.fiscalia
    ADD CONSTRAINT fiscalia_pkey PRIMARY KEY (id);


--
-- Name: nacionalidad nacionalidad_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.nacionalidad
    ADD CONSTRAINT nacionalidad_pkey PRIMARY KEY (id);


--
-- Name: persona persona_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_pkey PRIMARY KEY (dni);


--
-- Name: profesion profesion_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.profesion
    ADD CONSTRAINT profesion_pkey PRIMARY KEY (id);


--
-- Name: propiedaddomicilio propiedaddomicilio_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.propiedaddomicilio
    ADD CONSTRAINT propiedaddomicilio_pkey PRIMARY KEY (id);


--
-- Name: relacionfamiliar relacionfamiliar_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.relacionfamiliar
    ADD CONSTRAINT relacionfamiliar_pkey PRIMARY KEY (id);


--
-- Name: secretaria secretaria_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.secretaria
    ADD CONSTRAINT secretaria_pkey PRIMARY KEY (id);


--
-- Name: unidadcarcelaria unidadcarcelaria_domicilio_id_key; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.unidadcarcelaria
    ADD CONSTRAINT unidadcarcelaria_domicilio_id_key UNIQUE (domicilio_id);


--
-- Name: unidadcarcelaria unidadcarcelaria_pkey; Type: CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.unidadcarcelaria
    ADD CONSTRAINT unidadcarcelaria_pkey PRIMARY KEY (id);


--
-- Name: acusado trg_acusado_estado; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_acusado_estado BEFORE UPDATE ON public.acusado FOR EACH ROW EXECUTE FUNCTION public.fn_validar_acusado_estado();


--
-- Name: cambiocondena trg_cambio_aplicar; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_cambio_aplicar AFTER INSERT ON public.cambiocondena FOR EACH ROW EXECUTE FUNCTION public.fn_aplicar_cambio_condena();


--
-- Name: cambiocondena trg_cambio_validacion; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_cambio_validacion BEFORE INSERT ON public.cambiocondena FOR EACH ROW EXECUTE FUNCTION public.fn_validar_cambio_condena();


--
-- Name: condena trg_condena_domiciliaria; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_condena_domiciliaria BEFORE INSERT ON public.condena FOR EACH ROW EXECUTE FUNCTION public.fn_validar_condena_domiciliaria();


--
-- Name: condena trg_condena_no_delete; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_condena_no_delete BEFORE DELETE ON public.condena FOR EACH ROW EXECUTE FUNCTION public.fn_validar_condena_no_delete();


--
-- Name: condena trg_condena_solo_condenado; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_condena_solo_condenado BEFORE INSERT ON public.condena FOR EACH ROW EXECUTE FUNCTION public.fn_validar_condena_solo_condenado();


--
-- Name: condena trg_condena_update; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_condena_update BEFORE UPDATE ON public.condena FOR EACH ROW EXECUTE FUNCTION public.fn_validar_condena_update();


--
-- Name: persona trg_persona_fecha; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_persona_fecha BEFORE INSERT OR UPDATE ON public.persona FOR EACH ROW EXECUTE FUNCTION public.fn_validar_fecha_nacimiento();


--
-- Name: propiedaddomicilio trg_propiedad_principal; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_propiedad_principal BEFORE INSERT OR UPDATE ON public.propiedaddomicilio FOR EACH ROW EXECUTE FUNCTION public.fn_validar_propiedad_principal();


--
-- Name: propiedaddomicilio trg_propiedad_rotacion; Type: TRIGGER; Schema: public; Owner: propietario_sistema
--

CREATE TRIGGER trg_propiedad_rotacion BEFORE INSERT ON public.propiedaddomicilio FOR EACH ROW EXECUTE FUNCTION public.fn_validar_propiedad_rotacion();


--
-- Name: acusado acusado_causa_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.acusado
    ADD CONSTRAINT acusado_causa_id_fkey FOREIGN KEY (causa_id) REFERENCES public.causajudicial(numerointernoregistro) ON DELETE RESTRICT;


--
-- Name: acusado acusado_persona_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.acusado
    ADD CONSTRAINT acusado_persona_dni_fkey FOREIGN KEY (persona_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: cambiocondena cambiocondena_condena_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.cambiocondena
    ADD CONSTRAINT cambiocondena_condena_id_fkey FOREIGN KEY (condena_id) REFERENCES public.condena(id) ON DELETE RESTRICT;


--
-- Name: cambiocondena cambiocondena_unidadcarcelaria_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.cambiocondena
    ADD CONSTRAINT cambiocondena_unidadcarcelaria_id_fkey FOREIGN KEY (unidadcarcelaria_id) REFERENCES public.unidadcarcelaria(id) ON DELETE RESTRICT;


--
-- Name: causajudicial causajudicial_fiscalia_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.causajudicial
    ADD CONSTRAINT causajudicial_fiscalia_id_fkey FOREIGN KEY (fiscalia_id) REFERENCES public.fiscalia(id) ON DELETE RESTRICT;


--
-- Name: causajudicial causajudicial_juez_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.causajudicial
    ADD CONSTRAINT causajudicial_juez_dni_fkey FOREIGN KEY (juez_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: causajudicial causajudicial_secretaria_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.causajudicial
    ADD CONSTRAINT causajudicial_secretaria_id_fkey FOREIGN KEY (secretaria_id) REFERENCES public.secretaria(id) ON DELETE RESTRICT;


--
-- Name: causajudicial causajudicial_secretario_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.causajudicial
    ADD CONSTRAINT causajudicial_secretario_dni_fkey FOREIGN KEY (secretario_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: condena condena_acusado_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.condena
    ADD CONSTRAINT condena_acusado_id_fkey FOREIGN KEY (acusado_id) REFERENCES public.acusado(id) ON DELETE RESTRICT;


--
-- Name: condena condena_domicilio_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.condena
    ADD CONSTRAINT condena_domicilio_id_fkey FOREIGN KEY (domicilio_id) REFERENCES public.domicilio(id) ON DELETE RESTRICT;


--
-- Name: condena condena_unidadcarcelaria_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.condena
    ADD CONSTRAINT condena_unidadcarcelaria_id_fkey FOREIGN KEY (unidadcarcelaria_id) REFERENCES public.unidadcarcelaria(id) ON DELETE RESTRICT;


--
-- Name: persona persona_nacionalidad_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_nacionalidad_id_fkey FOREIGN KEY (nacionalidad_id) REFERENCES public.nacionalidad(id) ON DELETE RESTRICT;


--
-- Name: persona persona_profesion_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.persona
    ADD CONSTRAINT persona_profesion_id_fkey FOREIGN KEY (profesion_id) REFERENCES public.profesion(id) ON DELETE RESTRICT;


--
-- Name: propiedaddomicilio propiedaddomicilio_domicilio_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.propiedaddomicilio
    ADD CONSTRAINT propiedaddomicilio_domicilio_id_fkey FOREIGN KEY (domicilio_id) REFERENCES public.domicilio(id) ON DELETE RESTRICT;


--
-- Name: propiedaddomicilio propiedaddomicilio_persona_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.propiedaddomicilio
    ADD CONSTRAINT propiedaddomicilio_persona_dni_fkey FOREIGN KEY (persona_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: relacionfamiliar relacionfamiliar_familiar_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.relacionfamiliar
    ADD CONSTRAINT relacionfamiliar_familiar_dni_fkey FOREIGN KEY (familiar_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: relacionfamiliar relacionfamiliar_persona_dni_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.relacionfamiliar
    ADD CONSTRAINT relacionfamiliar_persona_dni_fkey FOREIGN KEY (persona_dni) REFERENCES public.persona(dni) ON DELETE RESTRICT;


--
-- Name: unidadcarcelaria unidadcarcelaria_domicilio_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: propietario_sistema
--

ALTER TABLE ONLY public.unidadcarcelaria
    ADD CONSTRAINT unidadcarcelaria_domicilio_id_fkey FOREIGN KEY (domicilio_id) REFERENCES public.domicilio(id) ON DELETE RESTRICT;


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT USAGE ON SCHEMA public TO rol_secretaria;
GRANT USAGE ON SCHEMA public TO rol_juzgado;
GRANT USAGE ON SCHEMA public TO rol_consulta;


--
-- Name: FUNCTION fn_aplicar_cambio_condena(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_aplicar_cambio_condena() FROM PUBLIC;


--
-- Name: FUNCTION fn_cantidad_prision_domiciliaria(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_cantidad_prision_domiciliaria() FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_cantidad_prision_domiciliaria() TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_cantidad_prision_domiciliaria() TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_cantidad_prision_domiciliaria() TO rol_consulta;


--
-- Name: FUNCTION fn_causas_con_familiares(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_causas_con_familiares() FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_causas_con_familiares() TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_causas_con_familiares() TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_causas_con_familiares() TO rol_consulta;


--
-- Name: FUNCTION fn_causas_secretaria(p_secretaria_id integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_causas_secretaria(p_secretaria_id integer) TO rol_consulta;


--
-- Name: FUNCTION fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer) TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_condenados_con_cambios(p_secretaria_id integer, p_minimo integer) TO rol_consulta;


--
-- Name: FUNCTION fn_condenados_y_sobreseidos(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_condenados_y_sobreseidos() FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_condenados_y_sobreseidos() TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_condenados_y_sobreseidos() TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_condenados_y_sobreseidos() TO rol_consulta;


--
-- Name: FUNCTION fn_condenas_vencidas_con_traslados(p_minimo integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer) TO rol_juzgado;
GRANT ALL ON FUNCTION public.fn_condenas_vencidas_con_traslados(p_minimo integer) TO rol_consulta;


--
-- Name: FUNCTION fn_domicilio_principal(p_dni integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_domicilio_principal(p_dni integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_domicilio_principal(p_dni integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_domicilio_principal(p_dni integer) TO rol_juzgado;


--
-- Name: FUNCTION fn_edad(p_dni integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_edad(p_dni integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_edad(p_dni integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_edad(p_dni integer) TO rol_juzgado;


--
-- Name: FUNCTION fn_fecha_fin_condena(p_condena_id integer); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_fecha_fin_condena(p_condena_id integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.fn_fecha_fin_condena(p_condena_id integer) TO rol_secretaria;
GRANT ALL ON FUNCTION public.fn_fecha_fin_condena(p_condena_id integer) TO rol_juzgado;


--
-- Name: FUNCTION fn_validar_acusado_estado(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_acusado_estado() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_cambio_condena(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_cambio_condena() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_condena_domiciliaria(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_condena_domiciliaria() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_condena_no_delete(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_condena_no_delete() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_condena_solo_condenado(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_condena_solo_condenado() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_condena_update(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_condena_update() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_fecha_nacimiento(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_fecha_nacimiento() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_propiedad_principal(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_propiedad_principal() FROM PUBLIC;


--
-- Name: FUNCTION fn_validar_propiedad_rotacion(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.fn_validar_propiedad_rotacion() FROM PUBLIC;


--
-- Name: FUNCTION sp_dictar_condena(p_acusado_id integer, p_fecha_inicio date, p_duracion_meses integer, p_unidad_id integer, p_domiciliaria boolean); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.sp_dictar_condena(p_acusado_id integer, p_fecha_inicio date, p_duracion_meses integer, p_unidad_id integer, p_domiciliaria boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION public.sp_dictar_condena(p_acusado_id integer, p_fecha_inicio date, p_duracion_meses integer, p_unidad_id integer, p_domiciliaria boolean) TO rol_juzgado;


--
-- Name: FUNCTION sp_liberar_condenas_cumplidas(); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.sp_liberar_condenas_cumplidas() FROM PUBLIC;
GRANT ALL ON FUNCTION public.sp_liberar_condenas_cumplidas() TO rol_juzgado;


--
-- Name: FUNCTION sp_resolver_causa(p_causa integer, p_fecha date); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.sp_resolver_causa(p_causa integer, p_fecha date) FROM PUBLIC;
GRANT ALL ON FUNCTION public.sp_resolver_causa(p_causa integer, p_fecha date) TO rol_juzgado;


--
-- Name: FUNCTION sp_trasladar_condenados(p_unidad_origen integer, p_unidad_destino integer, p_razon character varying); Type: ACL; Schema: public; Owner: propietario_sistema
--

REVOKE ALL ON FUNCTION public.sp_trasladar_condenados(p_unidad_origen integer, p_unidad_destino integer, p_razon character varying) FROM PUBLIC;
GRANT ALL ON FUNCTION public.sp_trasladar_condenados(p_unidad_origen integer, p_unidad_destino integer, p_razon character varying) TO rol_juzgado;


--
-- Name: TABLE acusado; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT ON TABLE public.acusado TO rol_secretaria;
GRANT SELECT ON TABLE public.acusado TO rol_juzgado;


--
-- Name: COLUMN acusado.estadoactual; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT UPDATE(estadoactual) ON TABLE public.acusado TO rol_juzgado;


--
-- Name: TABLE cambiocondena; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.cambiocondena TO rol_secretaria;
GRANT SELECT,INSERT ON TABLE public.cambiocondena TO rol_juzgado;


--
-- Name: TABLE causajudicial; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT ON TABLE public.causajudicial TO rol_secretaria;
GRANT SELECT ON TABLE public.causajudicial TO rol_juzgado;


--
-- Name: TABLE condena; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.condena TO rol_secretaria;
GRANT SELECT ON TABLE public.condena TO rol_juzgado;


--
-- Name: COLUMN condena.fechabajalibertad; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT UPDATE(fechabajalibertad) ON TABLE public.condena TO rol_juzgado;


--
-- Name: TABLE domicilio; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT,UPDATE ON TABLE public.domicilio TO rol_secretaria;
GRANT SELECT ON TABLE public.domicilio TO rol_juzgado;


--
-- Name: TABLE fiscalia; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.fiscalia TO rol_secretaria;
GRANT SELECT ON TABLE public.fiscalia TO rol_juzgado;


--
-- Name: TABLE nacionalidad; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.nacionalidad TO rol_secretaria;
GRANT SELECT ON TABLE public.nacionalidad TO rol_juzgado;


--
-- Name: TABLE persona; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT,UPDATE ON TABLE public.persona TO rol_secretaria;
GRANT SELECT ON TABLE public.persona TO rol_juzgado;


--
-- Name: TABLE profesion; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.profesion TO rol_secretaria;
GRANT SELECT ON TABLE public.profesion TO rol_juzgado;


--
-- Name: TABLE propiedaddomicilio; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT ON TABLE public.propiedaddomicilio TO rol_secretaria;
GRANT SELECT ON TABLE public.propiedaddomicilio TO rol_juzgado;


--
-- Name: TABLE relacionfamiliar; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT,INSERT,UPDATE ON TABLE public.relacionfamiliar TO rol_secretaria;
GRANT SELECT ON TABLE public.relacionfamiliar TO rol_juzgado;


--
-- Name: TABLE secretaria; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.secretaria TO rol_secretaria;
GRANT SELECT ON TABLE public.secretaria TO rol_juzgado;


--
-- Name: TABLE unidadcarcelaria; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.unidadcarcelaria TO rol_secretaria;
GRANT SELECT ON TABLE public.unidadcarcelaria TO rol_juzgado;


--
-- Name: TABLE vw_causas_estado; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_causas_estado TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_causas_estado TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_causas_estado TO rol_consulta;


--
-- Name: TABLE vw_condenas_detalle; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_condenas_detalle TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_condenas_detalle TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_condenas_detalle TO rol_consulta;


--
-- Name: TABLE vw_domicilio_principal; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_domicilio_principal TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_domicilio_principal TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_domicilio_principal TO rol_consulta;


--
-- Name: TABLE vw_involucrados_causa; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_involucrados_causa TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_involucrados_causa TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_involucrados_causa TO rol_consulta;


--
-- Name: TABLE vw_relaciones_familiares; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_relaciones_familiares TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_relaciones_familiares TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_relaciones_familiares TO rol_consulta;


--
-- Name: TABLE vw_resumen_cambios_condena; Type: ACL; Schema: public; Owner: propietario_sistema
--

GRANT SELECT ON TABLE public.vw_resumen_cambios_condena TO rol_secretaria;
GRANT SELECT ON TABLE public.vw_resumen_cambios_condena TO rol_juzgado;
GRANT SELECT ON TABLE public.vw_resumen_cambios_condena TO rol_consulta;


--
-- PostgreSQL database dump complete
--

\unrestrict Sdae8phcYXVxcTRJSac2aZsCPusMVRefjd5KMdpQ21L93Yecf32pWLXdQ9o8KAX


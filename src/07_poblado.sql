-- TPFI Base de Datos - Sistema de Justicia
-- 07_poblado.sql
-- Correr con el superusuario. Los triggers estan activos, asi que el poblado tambien los prueba.
-- Persona n -> DNI 30000000 + n (1-20 jueces, 21-40 secretarios, 41-300 civiles)
-- Causa c   -> numeroInternoRegistro 1000 + c
-- Acusado k -> id k

BEGIN;

-- Catalogos
INSERT INTO Nacionalidad (nombre) VALUES
('Argentina'), ('Uruguaya'), ('Paraguaya'), ('Brasileña'), ('Chilena'),
('Boliviana'), ('Peruana'), ('Colombiana'), ('Venezolana'), ('Ecuatoriana'),
('Mexicana'), ('Española'), ('Italiana'), ('Estadounidense'), ('China');

INSERT INTO Profesion (nombre) VALUES
('Abogado'), ('Comerciante'), ('Docente'), ('Albañil'), ('Electricista'),
('Médico'), ('Enfermero'), ('Contador'), ('Mecánico'), ('Chofer'),
('Programador'), ('Carpintero'), ('Plomero'), ('Empleado administrativo'), ('Agricultor'),
('Cocinero'), ('Vendedor'), ('Policía'), ('Arquitecto'), ('Estudiante');

INSERT INTO Secretaria (nombre)
SELECT 'Secretaría Penal N° ' || s FROM generate_series(1, 15) s;

INSERT INTO Fiscalia (nombre)
SELECT 'Fiscalía de Instrucción N° ' || f FROM generate_series(1, 15) f;

-- Domicilios: 1-15 sedes de las unidades carcelarias, 16-200 viviendas
INSERT INTO Domicilio (direccion)
SELECT 'Ruta Provincial ' || (10 + d) || ' Km ' || (d * 7) FROM generate_series(1, 15) d;

INSERT INTO Domicilio (direccion)
SELECT (ARRAY['San Martín', 'Belgrano', 'Rivadavia', '25 de Mayo', 'Mitre', 'Urquiza',
              'Sarmiento', 'Moreno', 'Alem', 'España', 'Galarza', 'Rocamora'])[1 + d % 12]
       || ' ' || (100 + d * 13)
FROM generate_series(16, 200) d;

INSERT INTO UnidadCarcelaria (nombre, domicilio_id)
SELECT 'Unidad Penal N° ' || u, u FROM generate_series(1, 15) u;

-- Personas
INSERT INTO Persona (dni, nombres, apellidos, fechaNacimiento, estadoCivil, nivelEducacion, nacionalidad_id, profesion_id)
SELECT 30000000 + n,
       (ARRAY['Juan', 'María', 'Carlos', 'Ana', 'Luis', 'Laura', 'Jorge', 'Sofía', 'Pedro', 'Lucía',
              'Diego', 'Paula', 'Martín', 'Valeria', 'Pablo', 'Carolina', 'Andrés', 'Gabriela', 'Hugo', 'Romina'])[1 + n % 20],
       (ARRAY['González', 'Rodríguez', 'Gómez', 'Fernández', 'López', 'Díaz', 'Martínez', 'Pérez', 'García',
              'Sánchez', 'Romero', 'Sosa', 'Álvarez', 'Torres', 'Ruiz', 'Ramírez', 'Flores', 'Benítez', 'Acosta',
              'Medina', 'Herrera', 'Suárez', 'Aguirre', 'Giménez', 'Gutiérrez'])[1 + (n * 7) % 25],
       CASE
           WHEN n <= 20 THEN DATE '1955-03-01' + n * 200
           WHEN n <= 40 THEN DATE '1965-01-01' + (n - 20) * 180
           ELSE DATE '1955-01-01' + (n - 41) * 45
       END,
       (ARRAY['SOLTERO', 'CASADO', 'DIVORCIADO', 'VIUDO', 'CONVIVIENTE'])[1 + n % 5],
       CASE WHEN n <= 40 THEN 'UNIVERSITARIO'
            ELSE (ARRAY['SIN_INSTRUCCION', 'PRIMARIO', 'SECUNDARIO', 'TERCIARIO', 'UNIVERSITARIO'])[1 + n % 5]
       END,
       CASE WHEN n <= 40 OR n % 4 <> 0 THEN 1 ELSE 1 + n % 15 END,
       CASE WHEN n <= 40 THEN 1 WHEN n % 6 = 0 THEN NULL ELSE 1 + n % 20 END
FROM generate_series(1, 300) n;

-- Relaciones familiares para la consulta C (familiares en la misma causa)
INSERT INTO RelacionFamiliar (tipo, persona_dni, familiar_dni) VALUES
('PADRE',   30000210, 30000090),  -- padre e hijo acusados en la causa 1050
('HERMANO', 30000091, 30000211),  -- hermanos acusados en la causa 1051
('HIJO',    30000092, 30000212),  -- padre e hijo acusados en la causa 1052
('HERMANO', 30000093, 30000013);  -- el juez de la causa 1053 es hermano del acusado

-- Resto de las relaciones: entre personas que no participan de ninguna causa (231 a 300)
INSERT INTO RelacionFamiliar (tipo, persona_dni, familiar_dni)
SELECT (ARRAY['HERMANO', 'PADRE', 'MADRE', 'HIJO'])[1 + i % 4],
       30000231 + i % 70,
       30000231 + (i % 70 + 1 + 3 * (i / 70)) % 70
FROM generate_series(0, 145) i;

-- Propiedad de domicilios: personas 41-225 duenas de las viviendas 16-200
INSERT INTO PropiedadDomicilio (persona_dni, domicilio_id, fechaDesde, esPrincipal)
SELECT 30000000 + n, n - 25, DATE '2010-01-01' + n, TRUE
FROM generate_series(41, 225) n;

-- Personas 226-300 compran las viviendas 16-90 (trg_propiedad_rotacion cierra el periodo anterior)
INSERT INTO PropiedadDomicilio (persona_dni, domicilio_id, fechaDesde, esPrincipal)
SELECT 30000000 + n, n - 210, DATE '2022-03-01' + (n - 226) * 3, TRUE
FROM generate_series(226, 300) n;

-- Causas: 1101-1113 son de la secretaria 1 (consulta A):
-- 1101-1110 con alta en los ultimos 6 meses, 1111-1113 con alta de hace mas de 7 meses
INSERT INTO CausaJudicial (numeroInternoRegistro, fechaAlta, secretaria_id, fiscalia_id, juez_dni, secretario_dni)
SELECT 1000 + c,
       CASE
           WHEN c BETWEEN 101 AND 110 THEN CURRENT_DATE - (c - 100) * 15
           WHEN c BETWEEN 111 AND 113 THEN (CURRENT_DATE - INTERVAL '7 months')::DATE - (c - 110) * 20
           ELSE DATE '2016-01-01' + c * 20
       END,
       CASE WHEN c BETWEEN 101 AND 113 THEN 1 ELSE 2 + (c - 1) % 14 END,
       1 + (c - 1) % 15,
       30000001 + (c - 1) % 20,
       30000021 + (c - 1) % 20
FROM generate_series(1, 120) c;

-- Acusados:
--   1-120: primer acusado de cada causa (personas 41-160)
--   121-190: segundo acusado de las causas 1001-1070 (personas 161-230)
--   191-200: segundo acusado de las causas 1071-1080 (personas 41-50, que ya estan en otra causa)
INSERT INTO Acusado (persona_dni, causa_id)
SELECT 30000000 + CASE WHEN k <= 190 THEN 40 + k ELSE 40 + (k - 190) END,
       1000 + CASE WHEN k <= 120 THEN k ELSE k - 120 END
FROM generate_series(1, 200) k;

-- Cambios de estado (los valida trg_acusado_estado)
UPDATE Acusado SET estadoActual = 'PROCESADO'
WHERE id <= 120 OR id >= 191 OR id % 3 <> 2;

-- Sobreseidos. 191-193 son las personas 41-43, que tambien quedan condenadas (consulta E)
UPDATE Acusado SET estadoActual = 'SOBRESEIDO'
WHERE (id BETWEEN 121 AND 190 AND id % 3 = 1) OR id BETWEEN 191 AND 193;

-- Condenas de los acusados 1-120, con sp_dictar_condena.
-- 1076-1087 son domiciliarias (consulta D): 1076-1083 vigentes, 1084-1085 se dan de baja,
-- 1086 vencida sin baja y 1087 empieza en el futuro
DO $$
DECLARE
    c INTEGER;
    v_alta DATE;
    v_inicio DATE;
    v_duracion INTEGER;
BEGIN
    FOR c IN 1..120 LOOP
        SELECT fechaAlta INTO v_alta FROM CausaJudicial WHERE numeroInternoRegistro = 1000 + c;
        v_inicio := v_alta + 30;
        v_duracion := CASE c % 4 WHEN 0 THEN 24 WHEN 1 THEN 60 WHEN 2 THEN 120 ELSE 240 END;
        IF c BETWEEN 101 AND 113 THEN
            v_inicio := v_alta + 5;
            v_duracion := 60;
        ELSIF c BETWEEN 20 AND 24 THEN
            v_duracion := 24;
        ELSIF c = 25 OR c BETWEEN 76 AND 83 THEN
            v_duracion := 240;
        ELSIF c = 30 THEN
            v_duracion := 120;
        ELSIF c BETWEEN 84 AND 86 THEN
            v_duracion := 12;
        ELSIF c = 87 THEN
            v_inicio := CURRENT_DATE + 30;
            v_duracion := 24;
        END IF;
        PERFORM sp_dictar_condena(c, v_inicio, v_duracion, 1 + (c - 1) % 15, c BETWEEN 76 AND 87);
    END LOOP;
END $$;

-- Cambios de condena (250 en total; los aplica trg_cambio_aplicar)

-- Consulta B: extensiones y reducciones.
-- Secretaria 1: 1101 (5), 1102 (6), 1103 (7), 1104 (4), 1105 (4). Otra secretaria: 1030 (6)
INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, mesesVariacion)
SELECT LEAST(co.fechaInicio + i * 5, CURRENT_DATE), 'EXTENSION_CONDENA',
       'Nuevo delito cometido durante la condena', co.id, 2
FROM (VALUES (101, 3), (102, 4), (103, 4), (104, 2), (105, 3), (30, 4)) AS x(c, cant)
JOIN Condena co ON co.acusado_id = x.c
CROSS JOIN generate_series(1, x.cant) i;

INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, mesesVariacion)
SELECT LEAST(co.fechaInicio + 30 + i * 5, CURRENT_DATE), 'REDUCCION_CONDENA',
       'Buena conducta', co.id, 1
FROM (VALUES (101, 2), (102, 2), (103, 3), (104, 2), (105, 1), (30, 2)) AS x(c, cant)
JOIN Condena co ON co.acusado_id = x.c
CROSS JOIN generate_series(1, x.cant) i;

-- Consulta F: traslados. Vencidas: 1020 (4), 1021 (4), 1022 (5), 1023 (3), 1024 (3). Vigente: 1025 (5)
INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, unidadCarcelaria_id)
SELECT co.fechaInicio + i * 60, 'CAMBIO_UNIDAD_CARCELARIA', 'Traslado por sobrepoblación',
       co.id, 1 + (co.unidadCarcelaria_id - 1 + i) % 15
FROM (VALUES (20, 4), (21, 4), (22, 5), (23, 3), (24, 3), (25, 5)) AS x(c, cant)
JOIN Condena co ON co.acusado_id = x.c
CROSS JOIN generate_series(1, x.cant) i;

-- Resto de las condenas en unidad carcelaria: una extension y un traslado cada una
INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, mesesVariacion)
SELECT LEAST(fechaInicio + 40, CURRENT_DATE), 'EXTENSION_CONDENA', 'Incumplimiento de normas del penal', id, 1
FROM Condena
WHERE acusado_id NOT IN (20, 21, 22, 23, 24, 25, 30, 101, 102, 103, 104, 105)
  AND acusado_id NOT BETWEEN 76 AND 87;

INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, unidadCarcelaria_id)
SELECT LEAST(fechaInicio + 80, CURRENT_DATE), 'CAMBIO_UNIDAD_CARCELARIA', 'Acercamiento familiar',
       id, 1 + unidadCarcelaria_id % 15
FROM Condena
WHERE acusado_id NOT IN (20, 21, 22, 23, 24, 25, 30, 101, 102, 103, 104, 105)
  AND acusado_id NOT BETWEEN 76 AND 87;

-- Dos reducciones mas para llegar a 250 cambios
INSERT INTO CambioCondena (fechaCambio, tipoCambio, razon, condena_id, mesesVariacion)
SELECT LEAST(fechaInicio + 120, CURRENT_DATE), 'REDUCCION_CONDENA', 'Estudios completados en el penal', id, 1
FROM Condena
WHERE acusado_id IN (1, 2);

-- Bajas de condenas cumplidas: las domiciliarias 1084 y 1085, la 1020 y la mitad de las demas vencidas.
-- Quedan sin baja la domiciliaria 1086 y otras vencidas, para probar sp_liberar_condenas_cumplidas
UPDATE Condena
SET fechaBajaLibertad = (fechaInicio + duracionMeses * INTERVAL '1 month')::DATE + 10
WHERE (fechaInicio + duracionMeses * INTERVAL '1 month')::DATE < CURRENT_DATE - 30
  AND (acusado_id IN (20, 84, 85)
       OR (acusado_id % 2 = 0
           AND acusado_id NOT IN (21, 22, 23, 24, 86)
           AND acusado_id NOT BETWEEN 76 AND 87));

-- Causas resueltas: 1107-1110 cerradas de la secretaria 1 (consulta A); 1081-1100 y 1114-1120 viejas
SELECT sp_resolver_causa(1000 + c, CURRENT_DATE - 2)
FROM generate_series(107, 110) c;

SELECT sp_resolver_causa(numeroInternoRegistro, fechaAlta + 400)
FROM CausaJudicial
WHERE numeroInternoRegistro BETWEEN 1081 AND 1100
   OR numeroInternoRegistro BETWEEN 1114 AND 1120;

COMMIT;

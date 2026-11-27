-- TPFI Base de Datos - Sistema de Justicia
-- 01_creacion.sql
-- Correr conectado a la base justicia. Borra todo y crea las tablas de cero.

BEGIN;

DROP SCHEMA public CASCADE;
CREATE SCHEMA public;

-- Dueño de las tablas (se crea una sola vez)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'propietario_sistema') THEN
        CREATE ROLE propietario_sistema NOLOGIN;
    END IF;
END $$;
GRANT USAGE, CREATE ON SCHEMA public TO propietario_sistema;

-- Todo lo que se crea desde aca queda a nombre de propietario_sistema
SET LOCAL ROLE propietario_sistema;

-- Dominios
CREATE DOMAIN dni AS INTEGER CHECK (VALUE > 0);
CREATE DOMAIN nombre AS VARCHAR(100) CHECK (TRIM(VALUE) <> '');
CREATE DOMAIN direccion AS VARCHAR(200) CHECK (TRIM(VALUE) <> '');
CREATE DOMAIN razon AS VARCHAR(255) CHECK (TRIM(VALUE) <> '');
CREATE DOMAIN duracion_meses AS INTEGER CHECK (VALUE > 0);

CREATE DOMAIN estado_acusado AS VARCHAR(20)
    CHECK (VALUE IN ('INDAGADO', 'PROCESADO', 'CONDENADO', 'SOBRESEIDO'));
CREATE DOMAIN nivel_educacion AS VARCHAR(20)
    CHECK (VALUE IN ('SIN_INSTRUCCION', 'PRIMARIO', 'SECUNDARIO', 'TERCIARIO', 'UNIVERSITARIO'));
CREATE DOMAIN estado_civil AS VARCHAR(20)
    CHECK (VALUE IN ('SOLTERO', 'CASADO', 'DIVORCIADO', 'VIUDO', 'CONVIVIENTE'));
CREATE DOMAIN tipo_parentesco AS VARCHAR(20)
    CHECK (VALUE IN ('MADRE', 'PADRE', 'HERMANO', 'HIJO'));
CREATE DOMAIN tipo_cambio_condena AS VARCHAR(30)
    CHECK (VALUE IN ('EXTENSION_CONDENA', 'REDUCCION_CONDENA',
                     'CAMBIO_UNIDAD_CARCELARIA', 'PRISION_DOMICILIARIA'));

-- Tablas
CREATE TABLE Nacionalidad (
    id SERIAL,
    nombre nombre NOT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE Profesion (
    id SERIAL,
    nombre nombre NOT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE Secretaria (
    id SERIAL,
    nombre nombre NOT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE Fiscalia (
    id SERIAL,
    nombre nombre NOT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE Domicilio (
    id SERIAL,
    direccion direccion NOT NULL,
    PRIMARY KEY (id)
);

CREATE TABLE UnidadCarcelaria (
    id SERIAL,
    nombre nombre NOT NULL,
    domicilio_id INTEGER NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (domicilio_id),
    FOREIGN KEY (domicilio_id) REFERENCES Domicilio(id)
);

CREATE TABLE Persona (
    dni dni NOT NULL,
    nombres nombre NOT NULL,
    apellidos nombre NOT NULL,
    fechaNacimiento DATE NOT NULL,
    estadoCivil estado_civil NOT NULL,
    nivelEducacion nivel_educacion NOT NULL,
    nacionalidad_id INTEGER NOT NULL,
    profesion_id INTEGER,
    PRIMARY KEY (dni),
    FOREIGN KEY (nacionalidad_id) REFERENCES Nacionalidad(id),
    FOREIGN KEY (profesion_id) REFERENCES Profesion(id)
);

CREATE TABLE RelacionFamiliar (
    id SERIAL,
    tipo tipo_parentesco NOT NULL,
    persona_dni dni NOT NULL,
    familiar_dni dni NOT NULL,
    PRIMARY KEY (id),
    CHECK (familiar_dni <> persona_dni),
    FOREIGN KEY (persona_dni) REFERENCES Persona(dni),
    FOREIGN KEY (familiar_dni) REFERENCES Persona(dni)
);

CREATE TABLE PropiedadDomicilio (
    id SERIAL,
    persona_dni dni NOT NULL,
    domicilio_id INTEGER NOT NULL,
    fechaDesde DATE NOT NULL,
    fechaHasta DATE,
    esPrincipal BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (id),
    CHECK (fechaHasta IS NULL OR fechaHasta >= fechaDesde),
    FOREIGN KEY (persona_dni) REFERENCES Persona(dni),
    FOREIGN KEY (domicilio_id) REFERENCES Domicilio(id)
);

CREATE TABLE CausaJudicial (
    numeroInternoRegistro INTEGER NOT NULL,
    fechaAlta DATE NOT NULL,
    fechaResolucion DATE,
    secretaria_id INTEGER NOT NULL,
    fiscalia_id INTEGER NOT NULL,
    juez_dni dni NOT NULL,
    secretario_dni dni NOT NULL,
    PRIMARY KEY (numeroInternoRegistro),
    CHECK (fechaResolucion IS NULL OR fechaResolucion >= fechaAlta),
    FOREIGN KEY (secretaria_id) REFERENCES Secretaria(id),
    FOREIGN KEY (fiscalia_id) REFERENCES Fiscalia(id),
    FOREIGN KEY (juez_dni) REFERENCES Persona(dni),
    FOREIGN KEY (secretario_dni) REFERENCES Persona(dni)
);

CREATE TABLE Acusado (
    id SERIAL,
    estadoActual estado_acusado NOT NULL DEFAULT 'INDAGADO',
    persona_dni dni NOT NULL,
    causa_id INTEGER NOT NULL,
    PRIMARY KEY (id),
    UNIQUE (persona_dni, causa_id),
    FOREIGN KEY (persona_dni) REFERENCES Persona(dni),
    FOREIGN KEY (causa_id) REFERENCES CausaJudicial(numeroInternoRegistro)
);

CREATE TABLE Condena (
    id SERIAL,
    fechaInicio DATE NOT NULL,
    duracionMeses duracion_meses NOT NULL,
    fechaBajaLibertad DATE,
    acusado_id INTEGER NOT NULL,
    domicilio_id INTEGER,
    unidadCarcelaria_id INTEGER,
    PRIMARY KEY (id),
    UNIQUE (acusado_id),
    -- exactamente uno de los dos lugares de cumplimiento
    CHECK ((domicilio_id IS NULL) <> (unidadCarcelaria_id IS NULL)),
    CHECK (fechaBajaLibertad IS NULL
           OR fechaBajaLibertad > fechaInicio + duracionMeses * INTERVAL '1 month'),
    FOREIGN KEY (acusado_id) REFERENCES Acusado(id),
    FOREIGN KEY (domicilio_id) REFERENCES Domicilio(id),
    FOREIGN KEY (unidadCarcelaria_id) REFERENCES UnidadCarcelaria(id)
);

CREATE TABLE CambioCondena (
    id SERIAL,
    fechaCambio DATE NOT NULL DEFAULT CURRENT_DATE,
    tipoCambio tipo_cambio_condena NOT NULL,
    razon razon NOT NULL,
    condena_id INTEGER NOT NULL,
    mesesVariacion INTEGER,
    unidadCarcelaria_id INTEGER,
    PRIMARY KEY (id),
    -- meses solo en extensiones y reducciones
    CHECK (
        (tipoCambio IN ('EXTENSION_CONDENA', 'REDUCCION_CONDENA')
            AND mesesVariacion IS NOT NULL AND mesesVariacion > 0)
        OR (tipoCambio IN ('CAMBIO_UNIDAD_CARCELARIA', 'PRISION_DOMICILIARIA')
            AND mesesVariacion IS NULL)
    ),
    -- unidad de destino solo en cambios de unidad
    CHECK (
        (tipoCambio = 'CAMBIO_UNIDAD_CARCELARIA' AND unidadCarcelaria_id IS NOT NULL)
        OR (tipoCambio <> 'CAMBIO_UNIDAD_CARCELARIA' AND unidadCarcelaria_id IS NULL)
    ),
    FOREIGN KEY (condena_id) REFERENCES Condena(id),
    FOREIGN KEY (unidadCarcelaria_id) REFERENCES UnidadCarcelaria(id)
);

COMMIT;

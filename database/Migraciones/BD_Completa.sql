-- =====================================================================
-- 1. EXTENSIONES
-- =====================================================================
CREATE EXTENSION IF NOT EXISTS pgcrypto;


-- =====================================================================
-- 2. CATÁLOGOS BASE
-- =====================================================================
CREATE TABLE IF NOT EXISTS roles (
    id      SERIAL PRIMARY KEY,
    nom_rol VARCHAR(100) NOT NULL UNIQUE
);

INSERT INTO roles (nom_rol) VALUES
    ('Administrador'),
    ('Receptor'),
    ('Perito'),
    ('Consulta')
ON CONFLICT (nom_rol) DO NOTHING;

CREATE TABLE IF NOT EXISTS acciones (
    id         SERIAL PRIMARY KEY,
    nom_accion VARCHAR(100) NOT NULL UNIQUE
);

INSERT INTO acciones (nom_accion) VALUES
    ('Inicio de sesión'),
    ('Cierre de sesión'),
    ('Crear petición'),
    ('Actualizar petición'),
    ('Crear usuario'),
    ('Actualizar usuario'),
    ('Ver contraseña'),
    ('Firma de recepción')
ON CONFLICT (nom_accion) DO NOTHING;

CREATE TABLE IF NOT EXISTS materias (
    id     SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL UNIQUE,
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

COMMENT ON TABLE materias IS 'Catálogo de materias/especialidades periciales';

INSERT INTO materias (nombre) VALUES
    ('Odontología forense y social'),
    ('Antropología'),
    ('Incendios y explosivos'),
    ('Traducción'),
    ('Química'),
    ('Genética'),
    ('Balística'),
    ('Psicología'),
    ('Valuación'),
    ('Arquitectura'),
    ('Mecánica identificativa'),
    ('Tránsito terrestre'),
    ('Criminalística (diversos y homicidios)'),
    ('Lofoscopía'),
    ('Fotografía'),
    ('Informática'),
    ('Grafoscopía'),
    ('Criminalística de laboratorio'),
    ('Zootecnia y Agronomía'),
    ('Contabilidad'),
    ('Identificación humana'),
    ('Antropología social'),
    ('Retrato hablado'),
    ('Mecánica identificativa de bienes asegurados')
ON CONFLICT (nombre) DO NOTHING;

CREATE TABLE IF NOT EXISTS llamados (
    id            SERIAL PRIMARY KEY,
    codigo        VARCHAR(10) NOT NULL UNIQUE,
    es_automatico BOOLEAN NOT NULL DEFAULT TRUE
);

COMMENT ON TABLE llamados IS 'Catálogo de tipos de llamado; define el prefijo del numero_llamado';

INSERT INTO llamados (codigo, es_automatico) VALUES
    ('FM',   TRUE),
    ('FMT',  TRUE),
    ('FMM',  TRUE),
    ('FMBA', TRUE),
    ('FMG',  FALSE),
    ('SUIP', TRUE),
    ('FMAP', FALSE)
ON CONFLICT (codigo) DO NOTHING;

CREATE TABLE IF NOT EXISTS llamado_materias (
    llamado_id INTEGER NOT NULL REFERENCES llamados(id) ON DELETE CASCADE,
    materia_id INTEGER NOT NULL REFERENCES materias(id) ON DELETE CASCADE,
    PRIMARY KEY (llamado_id, materia_id)
);

INSERT INTO llamado_materias (llamado_id, materia_id)
SELECT l.id, m.id
  FROM (VALUES
    ('FM',   'Criminalística (diversos y homicidios)'),
    ('FM',   'Química'),
    ('FM',   'Odontología forense y social'),
    ('FM',   'Incendios y explosivos'),
    ('FM',   'Antropología'),
    ('FM',   'Traducción'),
    ('FM',   'Valuación'),
    ('FM',   'Arquitectura'),
    ('FM',   'Psicología'),
    ('FM',   'Lofoscopía'),
    ('FM',   'Fotografía'),
    ('FM',   'Informática'),
    ('FM',   'Contabilidad'),
    ('FM',   'Grafoscopía'),
    ('FM',   'Balística'),
    ('FM',   'Criminalística de laboratorio'),
    ('FM',   'Identificación humana'),
    ('FM',   'Antropología social'),
    ('FM',   'Retrato hablado'),
    ('FMG',  'Genética'),
    ('FMM',  'Mecánica identificativa'),
    ('FMT',  'Tránsito terrestre'),
    ('FMBA', 'Mecánica identificativa de bienes asegurados')
  ) AS v(codigo, materia)
  JOIN llamados l ON l.codigo = v.codigo
  JOIN materias m ON m.nombre = v.materia
ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS contador_llamados (
    llamado_id    INTEGER NOT NULL REFERENCES llamados(id),
    anio          CHAR(2) NOT NULL,
    ultimo_numero INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (llamado_id, anio)
);

CREATE TABLE IF NOT EXISTS carpetas (
    id             SERIAL PRIMARY KEY,
    numero_carpeta VARCHAR(50) NOT NULL UNIQUE,
    activo         BOOLEAN NOT NULL DEFAULT TRUE
);


-- =====================================================================
-- 3. USUARIOS Y AUTENTICACIÓN
-- =====================================================================
CREATE TABLE IF NOT EXISTS usuarios (
    id               SERIAL PRIMARY KEY,
    nombre           VARCHAR(150) NOT NULL,
    correo           VARCHAR(150) UNIQUE NOT NULL,
    rol_id           INTEGER NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
    materia_id       INTEGER REFERENCES materias(id),

    -- Autenticación y control de acceso
    password_hash    TEXT,
    password_cifrada TEXT,
    verificado       BOOLEAN NOT NULL DEFAULT FALSE,
    token_hash       TEXT,
    token_expira     TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS verificaciones_correo (
    id         SERIAL PRIMARY KEY,
    correo     VARCHAR(150) NOT NULL,
    token_hash TEXT NOT NULL,
    token_expira TIMESTAMPTZ NOT NULL,
    verificado BOOLEAN NOT NULL DEFAULT FALSE,
    creado_en  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Semilla de usuario administrador de prueba (opcional para entorno local/pruebas)
INSERT INTO usuarios (nombre, correo, rol_id, password_hash, verificado)
SELECT 'Prueba Admin', 'admin@test.com', r.id, crypt('1234', gen_salt('bf', 10)), TRUE
  FROM roles r
 WHERE r.nom_rol = 'Administrador'
ON CONFLICT (correo) DO NOTHING;


-- =====================================================================
-- 4. PETICIONES, ENTREGAS Y NOTIFICACIONES
-- =====================================================================
CREATE TABLE IF NOT EXISTS peticiones (
    id                          BIGSERIAL PRIMARY KEY,
    llamado_id                  INTEGER NOT NULL REFERENCES llamados(id),
    numero_llamado              VARCHAR(30) NOT NULL UNIQUE,
    fecha_recibido              DATE NOT NULL DEFAULT CURRENT_DATE,
    hora_recibido               TIME NOT NULL DEFAULT CURRENT_TIME,
    receptor_id                 INTEGER NOT NULL REFERENCES usuarios(id),
    nombre_ministerio_publico VARCHAR(150) NOT NULL,
    con_detenido                BOOLEAN NOT NULL DEFAULT FALSE,
    materia_id                  INTEGER NOT NULL REFERENCES materias(id),
    numero_carpeta              VARCHAR(50) NOT NULL,
    descripcion_solicitud       TEXT NOT NULL,
    perito_id                   INTEGER REFERENCES usuarios(id),
    entrega_dictamen            BOOLEAN DEFAULT FALSE,
    entrega_informe             BOOLEAN DEFAULT FALSE,
    entrega_requerimiento       BOOLEAN DEFAULT FALSE,
    quien_recibe_id             INTEGER REFERENCES usuarios(id),
    firmado_en                  TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_peticiones_materia  ON peticiones(materia_id);
CREATE INDEX IF NOT EXISTS idx_peticiones_llamado  ON peticiones(llamado_id);
CREATE INDEX IF NOT EXISTS idx_peticiones_fecha    ON peticiones(fecha_recibido);
CREATE INDEX IF NOT EXISTS idx_peticiones_carpeta  ON peticiones(numero_carpeta);

-- Una entrega por petición (subir de nuevo reemplaza)
CREATE TABLE IF NOT EXISTS entregas (
    id             SERIAL PRIMARY KEY,
    peticion_id    INTEGER NOT NULL UNIQUE REFERENCES peticiones(id) ON DELETE CASCADE,
    tipo           TEXT NOT NULL CHECK (tipo IN ('dictamen', 'informe', 'requerimiento')),
    archivo_nombre TEXT NOT NULL,
    archivo_ruta   TEXT NOT NULL,
    subido_por     INTEGER NOT NULL REFERENCES usuarios(id),
    subido_en      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notificaciones (
    id        SERIAL PRIMARY KEY,
    us_id     INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    pet_id    BIGINT REFERENCES peticiones(id) ON DELETE CASCADE,
    tipo      VARCHAR(30) NOT NULL,
    mensaje   TEXT NOT NULL,
    leida     BOOLEAN NOT NULL DEFAULT FALSE,
    creada_en TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notificaciones_usuario
    ON notificaciones (us_id, leida, creada_en DESC);


-- =====================================================================
-- 5. BITÁCORA Y TRAZABILIDAD
-- =====================================================================
CREATE TABLE IF NOT EXISTS bitacora (
    id         SERIAL PRIMARY KEY,
    us_id      INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
    acc_id     INTEGER NOT NULL REFERENCES acciones(id) ON DELETE RESTRICT,
    pet_id     BIGINT REFERENCES peticiones(id) ON DELETE SET NULL,
    fecha_hora TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_bitacora_usuario_fecha
    ON bitacora(us_id, fecha_hora DESC);


-- =====================================================================
-- 6. FUNCIONES, TRIGGERS Y VISTAS
-- =====================================================================
CREATE OR REPLACE FUNCTION fn_generar_numero_llamado()
RETURNS TRIGGER AS $$
DECLARE
    v_codigo     VARCHAR(10);
    v_automatico BOOLEAN;
    v_anio       CHAR(2);
    v_siguiente  INTEGER;
BEGIN
    SELECT codigo, es_automatico
      INTO v_codigo, v_automatico
      FROM llamados
     WHERE id = NEW.llamado_id;

    IF v_codigo IS NULL THEN
        RAISE EXCEPTION 'llamado_id % no existe en el catálogo de llamados', NEW.llamado_id;
    END IF;

    v_anio := to_char(CURRENT_DATE, 'YY');

    IF v_automatico THEN
        INSERT INTO contador_llamados (llamado_id, anio, ultimo_numero)
        VALUES (NEW.llamado_id, v_anio, 1)
        ON CONFLICT (llamado_id, anio)
        DO UPDATE SET ultimo_numero = contador_llamados.ultimo_numero + 1
        RETURNING ultimo_numero INTO v_siguiente;

        NEW.numero_llamado := v_codigo || LPAD(v_siguiente::TEXT, 3, '0') || '/' || v_anio;
    ELSE
        IF NEW.numero_llamado IS NULL OR btrim(NEW.numero_llamado) = '' THEN
            RAISE EXCEPTION 'Para el llamado %, numero_llamado debe capturarse manualmente', v_codigo;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_generar_numero_llamado ON peticiones;

CREATE TRIGGER trg_generar_numero_llamado
    BEFORE INSERT ON peticiones
    FOR EACH ROW
    EXECUTE FUNCTION fn_generar_numero_llamado();

CREATE OR REPLACE VIEW vw_peticiones AS
SELECT
    p.id,
    p.numero_llamado,
    l.codigo AS tipo_llamado,
    p.fecha_recibido,
    p.hora_recibido,
    p.receptor_id,
    u_rec.nombre AS nombre_receptor,
    p.nombre_ministerio_publico,
    p.con_detenido,
    CASE WHEN p.con_detenido THEN 'CON DETENIDO' ELSE 'SIN DETENIDO' END AS estatus_detenido,
    p.materia_id,
    m.nombre AS materia,
    p.numero_carpeta,
    p.descripcion_solicitud,
    p.llamado_id,
    p.perito_id,
    u_per.nombre AS nombre_perito,
    p.entrega_dictamen,
    p.entrega_informe,
    p.entrega_requerimiento,
    p.quien_recibe_id,
    u_ent.nombre AS nombre_quien_recibe,
    p.firmado_en
FROM peticiones p
JOIN llamados l ON l.id = p.llamado_id
JOIN materias m ON m.id = p.materia_id
JOIN usuarios u_rec ON u_rec.id = p.receptor_id
LEFT JOIN usuarios u_per ON u_per.id = p.perito_id
LEFT JOIN usuarios u_ent ON u_ent.id = p.quien_recibe_id;


-- =====================================================================
-- 7. CONSULTAS PARA EVIDENCIAS (DESPLIEGUE Y VALIDACIÓN)
-- =====================================================================
-- Listar todas las tablas y vistas en esquema public
SELECT table_name, table_type
  FROM information_schema.tables
 WHERE table_schema = 'public'
 ORDER BY table_type, table_name;

-- Ver triggers y vistas creadas
SELECT trigger_name, event_object_table, action_timing, event_manipulation
  FROM information_schema.triggers
 WHERE trigger_schema = 'public';

SELECT table_name AS vista_name
  FROM information_schema.views
 WHERE table_schema = 'public';

-- Conteo de materias por llamado
SELECT l.codigo, COUNT(lm.materia_id) AS materias
  FROM llamados l
  LEFT JOIN llamado_materias lm ON lm.llamado_id = l.id
 GROUP BY l.codigo
 ORDER BY l.codigo;
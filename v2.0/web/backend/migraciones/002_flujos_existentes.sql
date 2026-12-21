-- Complemento del modelo escolar para los flujos de la app ya publicados.
-- Aplicar después de 001_modelo_escolar.sql.

ALTER TABLE `sesiones_actividad`
  ADD UNIQUE KEY `sesion_por_alumno_y_version`
    (`id_espacio`, `id_sesion_actividad`, `id_alumno`, `id_version_actividad`);

CREATE TABLE `asignaciones_actividad` (
  `id_asignacion` varchar(32) NOT NULL,
  `id_espacio` varchar(50) NOT NULL,
  `id_alumno` varchar(50) NOT NULL,
  `id_cuenta_responsable` varchar(50) NOT NULL,
  `id_version_actividad` varchar(50) NOT NULL,
  `id_solicitud_cliente` varchar(64) NOT NULL,
  `rondas_esperadas` smallint unsigned NOT NULL,
  `rondas_completadas` smallint unsigned NOT NULL DEFAULT 0,
  `segundos_transcurridos` int unsigned NOT NULL DEFAULT 0,
  `contexto_demografico` json NOT NULL,
  `creada_en` datetime(6) NOT NULL,
  `iniciada_en` datetime(6),
  `actualizada_en` datetime(6),
  `entregada_en` datetime(6),
  `completada_en` datetime(6),
  `id_sesion_actividad` varchar(50),
  `id_resultado_api` int UNIQUE,
  PRIMARY KEY (`id_asignacion`),
  UNIQUE KEY `solicitud_por_responsable` (`id_espacio`, `id_cuenta_responsable`, `id_solicitud_cliente`),
  UNIQUE KEY `sesion_por_asignacion` (`id_espacio`, `id_sesion_actividad`),
  KEY `asignaciones_por_alumno` (`id_espacio`, `id_alumno`, `creada_en`, `id_asignacion`),
  FOREIGN KEY (`id_espacio`, `id_alumno`) REFERENCES `alumnos` (`id_espacio`, `id_alumno`) ON DELETE CASCADE,
  FOREIGN KEY (`id_espacio`, `id_cuenta_responsable`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`),
  FOREIGN KEY (`id_version_actividad`) REFERENCES `versiones_actividad` (`id_version_actividad`),
  FOREIGN KEY (`id_resultado_api`) REFERENCES `resultados_cribado` (`id_resultado_api`) ON DELETE SET NULL,
  FOREIGN KEY (`id_espacio`, `id_sesion_actividad`, `id_alumno`, `id_version_actividad`)
    REFERENCES `sesiones_actividad` (`id_espacio`, `id_sesion_actividad`, `id_alumno`, `id_version_actividad`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `rondas_asignacion` (
  `id_asignacion` varchar(32) NOT NULL,
  `numero_ronda` smallint unsigned NOT NULL,
  `metricas` json NOT NULL,
  PRIMARY KEY (`id_asignacion`, `numero_ronda`),
  FOREIGN KEY (`id_asignacion`) REFERENCES `asignaciones_actividad` (`id_asignacion`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `codigos_acceso_alumno` (
  `huella_codigo` char(64) NOT NULL,
  `id_asignacion` varchar(32) NOT NULL,
  `vence_en` datetime(6) NOT NULL,
  `cerrado_en` datetime(6),
  PRIMARY KEY (`huella_codigo`),
  KEY `codigos_por_asignacion` (`id_asignacion`),
  KEY `codigos_por_vencimiento` (`vence_en`),
  FOREIGN KEY (`id_asignacion`) REFERENCES `asignaciones_actividad` (`id_asignacion`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `sesiones_acceso_alumno` (
  `id_asignacion` varchar(32) NOT NULL,
  `huella_sesion` char(64) NOT NULL,
  `vence_en` datetime(6) NOT NULL,
  `solicitudes_voz` smallint unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`id_asignacion`),
  UNIQUE KEY `huella_sesion_alumno` (`huella_sesion`),
  FOREIGN KEY (`id_asignacion`) REFERENCES `asignaciones_actividad` (`id_asignacion`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `limites_codigo_alumno` (
  `ambito` varchar(80) NOT NULL,
  `ventana` bigint NOT NULL,
  `intentos` int unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`ambito`, `ventana`),
  KEY `limites_por_ventana` (`ventana`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `publicaciones_apk` (
  `id_publicacion` varchar(32) NOT NULL,
  `codigo_version` int,
  `nombre_version` varchar(100),
  `tamano_bytes` bigint NOT NULL,
  `sha256` char(64),
  `notas` text NOT NULL,
  `estado` varchar(20) NOT NULL,
  `creada_en` datetime(6) NOT NULL,
  `carga_vence_en` datetime(6) NOT NULL,
  `publicada_en` datetime(6),
  PRIMARY KEY (`id_publicacion`),
  UNIQUE KEY `codigo_version_apk` (`codigo_version`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `canales_apk` (
  `nombre` varchar(32) NOT NULL,
  `codigo_version` int NOT NULL,
  PRIMARY KEY (`nombre`),
  FOREIGN KEY (`codigo_version`) REFERENCES `publicaciones_apk` (`codigo_version`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

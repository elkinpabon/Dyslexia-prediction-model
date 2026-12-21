-- Esquema vigente de DyslexiaApp: 27 tablas para TiDB / MySQL.

CREATE TABLE `cuentas` (
  `id_cuenta` varchar(50) PRIMARY KEY NOT NULL,
  `nombre_visible` varchar(100) NOT NULL,
  `edad_declarada` tinyint unsigned COMMENT 'Compatibilidad con el perfil adulto existente',
  `genero` varchar(10) NOT NULL DEFAULT 'Unknown',
  `espanol_materno` boolean DEFAULT true,
  `otro_idioma` boolean DEFAULT false,
  `usuario` varchar(64),
  `usuario_normalizado` varchar(128) UNIQUE,
  `correo` varchar(254),
  `correo_normalizado` varchar(254) UNIQUE,
  `resumen_contrasena` varchar(512),
  `correo_verificado_en` datetime(6),
  `estado` varchar(20) NOT NULL COMMENT 'activa, inactiva, cerrada',
  `creado_en` datetime(6) NOT NULL,
  `actualizado_en` datetime(6) NOT NULL
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `sesiones_acceso` (
  `id_sesion_acceso` varchar(32) PRIMARY KEY NOT NULL,
  `id_cuenta` varchar(50) NOT NULL,
  `huella_acceso` char(64) UNIQUE NOT NULL,
  `huella_renovacion` char(64) UNIQUE NOT NULL,
  `acceso_vence_en` datetime(6) NOT NULL,
  `renovacion_vence_en` datetime(6) NOT NULL,
  `revocada_en` datetime(6),
  `creada_en` datetime(6) NOT NULL,
  KEY `sesiones_acceso_indice_0` (`id_cuenta`),
  FOREIGN KEY (`id_cuenta`) REFERENCES `cuentas` (`id_cuenta`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `recuperaciones_contrasena` (
  `id_recuperacion` varchar(32) PRIMARY KEY NOT NULL,
  `id_cuenta` varchar(50) NOT NULL,
  `huella_codigo` char(64) UNIQUE NOT NULL,
  `vence_en` datetime(6) NOT NULL,
  `usada_en` datetime(6),
  KEY `recuperaciones_contrasena_indice_1` (`id_cuenta`),
  FOREIGN KEY (`id_cuenta`) REFERENCES `cuentas` (`id_cuenta`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `espacios` (
  `id_espacio` varchar(50) PRIMARY KEY NOT NULL,
  `tipo` varchar(16) NOT NULL COMMENT 'personal o escolar',
  `nombre` varchar(120) NOT NULL,
  `estado` varchar(20) NOT NULL,
  `creado_en` datetime(6) NOT NULL
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `membresias_espacio` (
  `id_espacio` varchar(50) NOT NULL,
  `id_cuenta` varchar(50) NOT NULL,
  `rol` varchar(24) NOT NULL COMMENT 'responsable, docente, gestor o especialista',
  `iniciada_en` datetime(6) NOT NULL,
  `desactivada_en` datetime(6),
  PRIMARY KEY (`id_espacio`, `id_cuenta`),
  KEY `membresias_espacio_indice_2` (`id_cuenta`, `desactivada_en`),
  FOREIGN KEY (`id_cuenta`) REFERENCES `cuentas` (`id_cuenta`),
  FOREIGN KEY (`id_espacio`) REFERENCES `espacios` (`id_espacio`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `alumnos` (
  `id_espacio` varchar(50) NOT NULL,
  `id_alumno` varchar(50) NOT NULL,
  `id_titular_app` varchar(50),
  `id_dispositivo` varchar(128),
  `nombre_uso` varchar(100) NOT NULL,
  `fecha_nacimiento` date COMMENT 'Usar fecha exacta o edad declarada, nunca ambas',
  `edad_declarada` tinyint unsigned,
  `edad_declarada_el` date,
  `genero_informado` varchar(16),
  `espanol_lengua_materna` boolean NOT NULL DEFAULT true,
  `habla_otro_idioma` boolean NOT NULL DEFAULT false,
  `consentimiento_historico` boolean NOT NULL DEFAULT false,
  `notas` text,
  `estado` varchar(20) NOT NULL,
  `creado_en` datetime(6) NOT NULL,
  `actualizado_en` datetime(6) NOT NULL,
  PRIMARY KEY (`id_espacio`, `id_alumno`),
  UNIQUE KEY `identificador_alumno` (`id_alumno`),
  UNIQUE KEY `dispositivo_por_titular` (`id_titular_app`, `id_dispositivo`),
  FOREIGN KEY (`id_espacio`) REFERENCES `espacios` (`id_espacio`),
  CONSTRAINT `titular_del_perfil` FOREIGN KEY (`id_titular_app`) REFERENCES `cuentas` (`id_cuenta`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `aulas` (
  `id_espacio` varchar(50) NOT NULL,
  `id_aula` varchar(50) NOT NULL,
  `nombre` varchar(100) NOT NULL,
  `periodo_escolar` varchar(30) NOT NULL,
  `creada_en` datetime(6) NOT NULL,
  `archivada_en` datetime(6),
  PRIMARY KEY (`id_espacio`, `id_aula`),
  UNIQUE KEY `identificador_aula` (`id_aula`),
  UNIQUE KEY `aulas_indice_3` (`id_espacio`, `periodo_escolar`, `nombre`),
  FOREIGN KEY (`id_espacio`) REFERENCES `espacios` (`id_espacio`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `matriculas_aula` (
  `id_espacio` varchar(50) NOT NULL,
  `id_aula` varchar(50) NOT NULL,
  `id_alumno` varchar(50) NOT NULL,
  `iniciada_en` datetime(6) NOT NULL,
  `finalizada_en` datetime(6),
  PRIMARY KEY (`id_espacio`, `id_aula`, `id_alumno`, `iniciada_en`),
  KEY `matriculas_aula_indice_4` (`id_espacio`, `id_alumno`, `finalizada_en`),
  FOREIGN KEY (`id_espacio`, `id_aula`) REFERENCES `aulas` (`id_espacio`, `id_aula`) ON DELETE CASCADE,
  FOREIGN KEY (`id_espacio`, `id_alumno`) REFERENCES `alumnos` (`id_espacio`, `id_alumno`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `permisos_alumno` (
  `id_espacio` varchar(50) NOT NULL,
  `id_alumno` varchar(50) NOT NULL,
  `id_cuenta` varchar(50) NOT NULL,
  `permiso` varchar(24) NOT NULL COMMENT 'gestionar_perfil, aplicar_actividad o ver_resultados',
  `asignado_por_cuenta` varchar(50) NOT NULL,
  `otorgado_en` datetime(6) NOT NULL,
  `vence_en` datetime(6),
  `revocado_en` datetime(6),
  PRIMARY KEY (`id_espacio`, `id_alumno`, `id_cuenta`, `permiso`),
  KEY `permisos_alumno_indice_5` (`id_espacio`, `id_cuenta`, `permiso`, `id_alumno`),
  FOREIGN KEY (`id_espacio`, `id_alumno`) REFERENCES `alumnos` (`id_espacio`, `id_alumno`),
  FOREIGN KEY (`id_espacio`, `id_cuenta`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`),
  FOREIGN KEY (`id_espacio`, `asignado_por_cuenta`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `versiones_documento_legal` (
  `id_version_documento` varchar(50) PRIMARY KEY NOT NULL,
  `tipo_documento` varchar(24) NOT NULL COMMENT 'terminos_uso o aviso_privacidad',
  `version` varchar(32) NOT NULL,
  `titulo` varchar(160) NOT NULL,
  `texto_publicado` text NOT NULL,
  `publicado_en` datetime(6) NOT NULL,
  UNIQUE KEY `versiones_documento_legal_indice_6` (`tipo_documento`, `version`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `aceptaciones_terminos` (
  `id_cuenta` varchar(50) NOT NULL,
  `id_version_documento` varchar(50) NOT NULL,
  `aceptado_en` datetime(6) NOT NULL,
  PRIMARY KEY (`id_cuenta`, `id_version_documento`),
  FOREIGN KEY (`id_cuenta`) REFERENCES `cuentas` (`id_cuenta`),
  FOREIGN KEY (`id_version_documento`) REFERENCES `versiones_documento_legal` (`id_version_documento`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `autorizaciones_alumno` (
  `id_espacio` varchar(50) NOT NULL,
  `id_alumno` varchar(50) NOT NULL,
  `id_autorizacion` varchar(50) NOT NULL,
  `id_version_aviso` varchar(50) NOT NULL,
  `registrado_por_cuenta` varchar(50) NOT NULL,
  `finalidad` varchar(24) NOT NULL COMMENT 'practica o cribado',
  `tipo_representante` varchar(32) NOT NULL,
  `referencia_evidencia` varchar(160),
  `concedida_en` datetime(6) NOT NULL,
  `registrada_en` datetime(6) NOT NULL,
  `vence_en` datetime(6),
  `revocada_en` datetime(6),
  `revocada_por_cuenta` varchar(50),
  PRIMARY KEY (`id_espacio`, `id_alumno`, `id_autorizacion`),
  KEY `autorizaciones_alumno_indice_7` (`id_espacio`, `id_alumno`, `finalidad`, `revocada_en`, `vence_en`),
  FOREIGN KEY (`id_espacio`, `id_alumno`) REFERENCES `alumnos` (`id_espacio`, `id_alumno`),
  FOREIGN KEY (`id_espacio`, `registrado_por_cuenta`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`),
  FOREIGN KEY (`id_espacio`, `revocada_por_cuenta`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`),
  FOREIGN KEY (`id_version_aviso`) REFERENCES `versiones_documento_legal` (`id_version_documento`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `versiones_actividad` (
  `id_version_actividad` varchar(50) PRIMARY KEY NOT NULL,
  `codigo_actividad` varchar(50) NOT NULL,
  `version` varchar(32) NOT NULL,
  `tipo_actividad` varchar(16) NOT NULL COMMENT 'practica o cribado',
  `nombre` varchar(120) NOT NULL,
  `rondas_esperadas` smallint unsigned NOT NULL,
  `publicado_en` datetime(6) NOT NULL,
  UNIQUE KEY `versiones_actividad_indice_8` (`codigo_actividad`, `version`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `tareas_version_actividad` (
  `id_version_actividad` varchar(50) NOT NULL,
  `numero_tarea` smallint unsigned NOT NULL,
  `codigo_tarea` varchar(50) NOT NULL,
  `tipo_tarea` varchar(32) NOT NULL,
  `configuracion` json COMMENT 'Configuración del protocolo, sin datos del alumno',
  PRIMARY KEY (`id_version_actividad`, `numero_tarea`),
  FOREIGN KEY (`id_version_actividad`) REFERENCES `versiones_actividad` (`id_version_actividad`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `sesiones_actividad` (
  `id_espacio` varchar(50) NOT NULL,
  `id_sesion_actividad` varchar(50) NOT NULL,
  `id_alumno` varchar(50) COMMENT 'Nulo solo para registros administrativos sin perfil',
  `id_version_actividad` varchar(50) NOT NULL,
  `supervisada_por_cuenta` varchar(50) NOT NULL,
  `id_autorizacion` varchar(50) COMMENT 'Nulo si no consta en la tabla de autorizaciones',
  `id_intento_dispositivo` varchar(128) NOT NULL,
  `origen` varchar(16) NOT NULL COMMENT 'movil, asignada, administrativo o historico',
  `edad_durante_actividad` tinyint unsigned,
  `genero_durante_actividad` varchar(16),
  `espanol_materno_durante_actividad` boolean,
  `otro_idioma_durante_actividad` boolean,
  `iniciada_en` datetime(6),
  `finalizada_en` datetime(6) NOT NULL,
  `recibida_en` datetime(6) NOT NULL,
  `duracion_ms` int unsigned,
  PRIMARY KEY (`id_espacio`, `id_sesion_actividad`),
  UNIQUE KEY `sesiones_actividad_indice_9` (`id_espacio`, `id_intento_dispositivo`),
  UNIQUE KEY `sesiones_actividad_indice_10` (`id_espacio`, `id_sesion_actividad`, `id_version_actividad`),
  UNIQUE KEY `sesion_por_alumno_y_version` (`id_espacio`, `id_sesion_actividad`, `id_alumno`, `id_version_actividad`),
  KEY `sesiones_actividad_indice_11` (`id_espacio`, `id_alumno`, `finalizada_en`, `id_sesion_actividad`),
  FOREIGN KEY (`id_espacio`, `id_alumno`) REFERENCES `alumnos` (`id_espacio`, `id_alumno`) ON DELETE CASCADE,
  FOREIGN KEY (`id_espacio`, `supervisada_por_cuenta`) REFERENCES `membresias_espacio` (`id_espacio`, `id_cuenta`) ON DELETE CASCADE,
  FOREIGN KEY (`id_espacio`, `id_alumno`, `id_autorizacion`) REFERENCES `autorizaciones_alumno` (`id_espacio`, `id_alumno`, `id_autorizacion`),
  FOREIGN KEY (`id_version_actividad`) REFERENCES `versiones_actividad` (`id_version_actividad`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `rondas_sesion` (
  `id_ronda_api` int NOT NULL AUTO_INCREMENT,
  `id_espacio` varchar(50) NOT NULL,
  `id_sesion_actividad` varchar(50) NOT NULL,
  `numero_ronda` smallint unsigned NOT NULL,
  `id_version_actividad` varchar(50) NOT NULL,
  `numero_tarea` smallint unsigned,
  `toques` int unsigned NOT NULL,
  `aciertos` int unsigned NOT NULL,
  `errores` int unsigned NOT NULL,
  `puntuacion` double,
  `numero_intentos` smallint unsigned,
  `duracion_ms` int unsigned,
  `duracion_segundos` double,
  `reaccion_media_ms` int unsigned,
  `registrada_en` datetime(6),
  PRIMARY KEY (`id_espacio`, `id_sesion_actividad`, `numero_ronda`),
  UNIQUE KEY `identificador_ronda_api` (`id_ronda_api`),
  FOREIGN KEY (`id_espacio`, `id_sesion_actividad`, `id_version_actividad`) REFERENCES `sesiones_actividad` (`id_espacio`, `id_sesion_actividad`, `id_version_actividad`) ON DELETE CASCADE,
  FOREIGN KEY (`id_version_actividad`, `numero_tarea`) REFERENCES `tareas_version_actividad` (`id_version_actividad`, `numero_tarea`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `trabajos_cribado` (
  `id_espacio` varchar(50) NOT NULL,
  `id_sesion_actividad` varchar(50) NOT NULL,
  `estado` varchar(24) NOT NULL COMMENT 'pendiente, en_proceso, completado, fallido o cancelado',
  `intentos_tecnicos` int unsigned NOT NULL DEFAULT 0,
  `proximo_intento_en` datetime(6),
  `reserva_vence_en` datetime(6),
  `codigo_ultimo_error` varchar(64),
  `creado_en` datetime(6) NOT NULL,
  `actualizado_en` datetime(6) NOT NULL,
  PRIMARY KEY (`id_espacio`, `id_sesion_actividad`),
  KEY `trabajos_cribado_indice_12` (`estado`, `proximo_intento_en`),
  FOREIGN KEY (`id_espacio`, `id_sesion_actividad`) REFERENCES `sesiones_actividad` (`id_espacio`, `id_sesion_actividad`) ON DELETE CASCADE
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `versiones_modelo` (
  `id_version_modelo` varchar(50) PRIMARY KEY NOT NULL,
  `codigo_modelo` varchar(50) NOT NULL,
  `version` varchar(32) NOT NULL,
  `referencia_artefacto` varchar(255) NOT NULL,
  `publicado_en` datetime(6) NOT NULL,
  UNIQUE KEY `versiones_modelo_indice_13` (`codigo_modelo`, `version`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `resultados_cribado` (
  `id_resultado_api` int NOT NULL AUTO_INCREMENT,
  `id_espacio` varchar(50) NOT NULL,
  `id_sesion_actividad` varchar(50) NOT NULL,
  `id_version_modelo` varchar(50) NOT NULL,
  `puntuacion_riesgo` decimal(12,9) NOT NULL COMMENT 'Escala de 0 a 1',
  `umbral_aplicado` decimal(12,9) COMMENT 'Nulo para históricos sin umbral verificable',
  `alerta_orientativa` boolean NOT NULL,
  `nivel_riesgo` varchar(16) NOT NULL COMMENT 'bajo, medio o alto',
  `recomendacion_emitida` text,
  `version_recomendacion` varchar(32),
  `evaluado_en` datetime(6) NOT NULL,
  `id_actividad` varchar(50) NOT NULL,
  `nombre_actividad` varchar(100) NOT NULL,
  `confianza` double NOT NULL,
  `duracion_segundos` int,
  `total_toques` int,
  `total_aciertos` int,
  `total_errores` int,
  `detalles` json,
  `creado_en` datetime(6) NOT NULL,
  PRIMARY KEY (`id_espacio`, `id_sesion_actividad`),
  UNIQUE KEY `identificador_resultado_api` (`id_resultado_api`),
  FOREIGN KEY (`id_espacio`, `id_sesion_actividad`) REFERENCES `sesiones_actividad` (`id_espacio`, `id_sesion_actividad`) ON DELETE CASCADE,
  FOREIGN KEY (`id_version_modelo`) REFERENCES `versiones_modelo` (`id_version_modelo`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE `eventos_auditoria` (
  `id_evento` bigint PRIMARY KEY NOT NULL AUTO_INCREMENT,
  `id_espacio` varchar(50) NOT NULL,
  `id_cuenta_actor` varchar(50) COMMENT 'Nulo para tareas automáticas sin actor humano',
  `accion` varchar(64) NOT NULL,
  `tipo_objeto` varchar(40) NOT NULL,
  `id_objeto` varchar(128) NOT NULL COMMENT 'Referencia de auditoría; permanece tras el borrado del objeto',
  `resultado_accion` varchar(20) NOT NULL,
  `ocurrido_en` datetime(6) NOT NULL,
  KEY `eventos_auditoria_indice_14` (`id_espacio`, `ocurrido_en`, `id_evento`),
  FOREIGN KEY (`id_espacio`) REFERENCES `espacios` (`id_espacio`),
  FOREIGN KEY (`id_cuenta_actor`) REFERENCES `cuentas` (`id_cuenta`)
) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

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

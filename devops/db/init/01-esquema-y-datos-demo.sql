-- Esquema de la base dbgestor + datos de demostracion para el entorno local.
-- (Los datos reales NO se versionan: contienen informacion personal.)
-- MariaDB ejecuta este archivo automaticamente la primera vez que arranca.

CREATE TABLE IF NOT EXISTS usuario (
  id_usuario         INT NOT NULL AUTO_INCREMENT,
  nombre             VARCHAR(100),
  correo_electronico VARCHAR(100),
  contrasena         VARCHAR(100),
  rol                VARCHAR(100),
  imagen_usuario     VARCHAR(100),
  PRIMARY KEY (id_usuario)
);

CREATE TABLE IF NOT EXISTS proyectos (
  id_proyecto        INT NOT NULL AUTO_INCREMENT,
  nombre             VARCHAR(100),
  descripcion        VARCHAR(100),
  fecha_inicio       DATE,
  fecha_finalizacion DATE,
  estado_proyecto    VARCHAR(100),
  fondo              VARCHAR(100),
  PRIMARY KEY (id_proyecto)
);

CREATE TABLE IF NOT EXISTS tareas (
  id_tarea          INT NOT NULL AUTO_INCREMENT,
  nombre            VARCHAR(100),
  descripcion       VARCHAR(100),
  fecha_vencimiento DATE,
  estado            VARCHAR(255),
  lista             VARCHAR(255),
  id_proyecto       INT,
  PRIMARY KEY (id_tarea)
);

CREATE TABLE IF NOT EXISTS comentarios (
  id_comentario    INT NOT NULL AUTO_INCREMENT,
  texto_comentario VARCHAR(250),
  fecha_hora       DATETIME,
  id_usuario       VARCHAR(100),
  id_tarea         INT,
  PRIMARY KEY (id_comentario)
);

CREATE TABLE IF NOT EXISTS asignaciones (
  id_asignacion    INT NOT NULL AUTO_INCREMENT,
  id_usuario       INT,
  id_tarea         INT,
  fecha_asignacion DATE,
  PRIMARY KEY (id_asignacion)
);

-- Secuencia que usa Hibernate (GenerationType.AUTO). Con llave primaria
-- porque MySQL administrado (Aiven) exige PK en todas las tablas.
CREATE TABLE IF NOT EXISTS hibernate_sequence (
  next_val BIGINT NOT NULL,
  PRIMARY KEY (next_val)
);
INSERT INTO hibernate_sequence VALUES (100);

-- Datos de demostracion
INSERT INTO usuario VALUES
  (1, 'Usuario Demo', 'demo@gestor.local', 'demo1234', 'Estudiante', '#70FAB7');

INSERT INTO proyectos VALUES
  (1, 'Proyecto Demo', 'Proyecto de ejemplo para el entorno local', '2026-11-01', '2026-12-15', 'En proceso', '/Images/animacion1.gif');

INSERT INTO tareas VALUES
  (1, 'Configurar pipeline', 'Jenkinsfile con pruebas y SAST', '2026-12-01', 'success', 'terminado', 1),
  (2, 'Monitoreo', 'Prometheus + Grafana', '2026-12-03', 'warning', 'encurso', 1),
  (3, 'Prueba de carga', 'Escenario k6', '2026-12-04', 'danger', 'pendientes', 1);

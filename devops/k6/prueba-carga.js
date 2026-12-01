// =====================================================================
// Prueba de carga controlada con k6 - Gestor de Proyectos
//
// Escenario: usuarios que entran al login, inician sesion y consultan
// proyectos/tareas (flujo real de la app), con carga escalonada y LIMITADA.
//
// Variables de entorno:
//   API_URL   URL del Backend   (default: https://apigestor.onrender.com)
//   WEB_URL   URL del Frontend  (default: https://gestor-cliente-762y.onrender.com)
//   PERFIL    carga | humo | estres   (default: carga)
//   K6_USER / K6_PASS  cuenta de prueba para el login (opcional)
//
// Solo se ejecuta contra servicios propios (Render/Aiven de este proyecto).
// =====================================================================
import http from 'k6/http';
import { check, group, sleep } from 'k6';
import { Trend, Rate } from 'k6/metrics';
import { textSummary } from 'https://jslib.k6.io/k6-summary/0.1.0/index.js';

const API = __ENV.API_URL || 'https://apigestor.onrender.com';
const WEB = __ENV.WEB_URL || 'https://gestor-cliente-762y.onrender.com';
const PERFIL = __ENV.PERFIL || 'carga';

// Metricas propias por operacion de negocio
const tLogin = new Trend('t_login', true);
const tProyectos = new Trend('t_listar_proyectos', true);
const tTareas = new Trend('t_listar_tareas', true);
const tPagina = new Trend('t_pagina_login', true);
const loginOk = new Rate('login_exitoso');

const perfiles = {
  // Verificacion rapida (la usa Jenkins despues de desplegar)
  humo: { executor: 'constant-vus', vus: 1, duration: '20s' },
  // Carga normal esperada: sube a 10 y 20 usuarios concurrentes
  carga: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { duration: '30s', target: 10 },
      { duration: '1m', target: 10 },
      { duration: '30s', target: 20 },
      { duration: '1m', target: 20 },
      { duration: '30s', target: 0 },
    ],
    gracefulRampDown: '10s',
  },
  // Estres acotado: busca el punto de degradacion SIN pasar de 40 VUs
  estres: {
    executor: 'ramping-vus',
    startVUs: 0,
    stages: [
      { duration: '1m', target: 20 },
      { duration: '1m', target: 40 },
      { duration: '1m', target: 40 },
      { duration: '30s', target: 0 },
    ],
  },
};

// Criterios de aceptacion (si no se cumplen, k6 termina con error).
// - humo: verifica que TODO FUNCIONE tras un despliegue (sin errores); la
//   latencia solo se acota de forma amplia porque el servicio acaba de
//   arrancar (JVM sin calentar, conexiones TLS nuevas).
// - carga / estres: ademas exigen el objetivo de rendimiento (SLO).
const umbrales = {
  humo: {
    http_req_failed: ['rate<0.01'],
    checks: ['rate>0.99'],
    http_req_duration: ['p(95)<5000'],
  },
  rendimiento: {
    http_req_failed: ['rate<0.01'],                 // menos de 1% de errores
    http_req_duration: ['p(95)<1500', 'p(99)<3000'], // latencia aceptable
    checks: ['rate>0.99'],
    t_listar_proyectos: ['p(95)<1500'],
  },
};

export const options = {
  scenarios: { [PERFIL]: perfiles[PERFIL] },
  thresholds: PERFIL === 'humo' ? umbrales.humo : umbrales.rendimiento,
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
  userAgent: 'k6-prueba-carga-gestor/1.0',
};

const json = { headers: { 'Content-Type': 'application/json' } };

// Antes de la prueba: despertar los servicios (Render gratuito se duerme)
export function setup() {
  for (const url of [`${API}/actuator/health`, `${WEB}/actuator/health`]) {
    const r = http.get(url, { timeout: '90s' });
    if (r.status !== 200) throw new Error(`Servicio no disponible: ${url} (${r.status})`);
  }
}

export default function () {
  group('Frontend: pagina de login', () => {
    const r = http.get(`${WEB}/login`, { tags: { operacion: 'pagina_login' } });
    tPagina.add(r.timings.duration);
    check(r, { 'login.html responde 200': (x) => x.status === 200 });
  });

  if (__ENV.K6_USER && __ENV.K6_PASS) {
    group('API: iniciar sesion', () => {
      const body = JSON.stringify({ correo_electronico: __ENV.K6_USER, contrasena: __ENV.K6_PASS });
      const r = http.post(`${API}/getUsuarioLogin`, body, { ...json, tags: { operacion: 'login' } });
      tLogin.add(r.timings.duration);
      const ok = check(r, {
        'login responde 200': (x) => x.status === 200,
        'login valido': (x) => x.status === 200 && x.json('nombre') !== '000',
      });
      loginOk.add(ok);
    });
  }

  group('API: listar proyectos', () => {
    const r = http.post(`${API}/buscarProyectos`, null, { tags: { operacion: 'listar_proyectos' } });
    tProyectos.add(r.timings.duration);
    check(r, {
      'proyectos 200': (x) => x.status === 200,
      'proyectos es lista': (x) => x.status === 200 && Array.isArray(x.json()),
    });
  });

  group('API: listar tareas', () => {
    const r = http.post(`${API}/buscarTareas`, null, { tags: { operacion: 'listar_tareas' } });
    tTareas.add(r.timings.duration);
    check(r, { 'tareas 200': (x) => x.status === 200 });
  });

  sleep(1 + Math.random() * 2); // tiempo de "pensar" de un usuario real
}

// Reportes: resumen en consola + JSON + texto para el informe
export function handleSummary(data) {
  const salida = __ENV.REPORT_DIR || '/reportes';
  return {
    stdout: textSummary(data, { indent: ' ', enableColors: true }),
    [`${salida}/resumen-${PERFIL}.json`]: JSON.stringify(data, null, 2),
    [`${salida}/resumen-${PERFIL}.txt`]: textSummary(data, { indent: ' ', enableColors: false }),
  };
}

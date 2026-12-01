# Evaluación del rendimiento — prueba de carga con k6

**Fecha:** 2026-12-01 · **Herramienta:** k6 0.55 (Docker) · **Script:** `prueba-carga.js` · **Perfil:** `carga`

## 1. Escenario

| Parámetro | Valor |
|---|---|
| Flujo por usuario virtual | Abrir `/login` (Frontend) → iniciar sesión (solo local) → listar proyectos → listar tareas → pausa de 1–3 s |
| Carga | Rampa 0→10 VUs (30 s), 10 VUs (1 min), 10→20 VUs (30 s), 20 VUs (1 min), 20→0 (30 s) = 3 min 30 s |
| Límites | Máximo 20 usuarios concurrentes; solo operaciones de lectura en la nube (no altera datos reales) |
| Criterios de aceptación | `http_req_failed < 1 %`, `p95 < 1.5 s`, `p99 < 3 s`, `checks > 99 %` |
| Entornos | **Nube:** Render (plan gratuito, 0.1 vCPU / 512 MB) + Aiven MySQL · **Local:** Docker Compose + MariaDB |
| Ética | Solo servicios propios, con límites de VUs y duración |

## 2. Resultados

| Métrica | Nube (Render + Aiven) | Local (Docker) |
|---|---|---|
| Peticiones totales | 2 162 | 5 430 |
| **Throughput** | **10.1 req/s** | 25.6 req/s |
| Latencia promedio | 590 ms | 3.8 ms |
| Latencia mediana | 609 ms | 3.6 ms |
| **Latencia p95** | **1.15 s** ✅ | 5.8 ms ✅ |
| Latencia p99 | 1.68 s ✅ | 8.1 ms ✅ |
| Latencia máxima | 7.83 s | 275 ms |
| **Tasa de error** | **0.13 %** (3 de 2 162) ✅ | 0 % ✅ |
| Checks exitosos | 99.82 % ✅ | 100 % ✅ |
| p95 página de login (Frontend) | 126 ms | 4.2 ms |
| p95 listar proyectos (API + BD) | 1.19 s | 6.1 ms |
| Login exitoso | — (no se usan credenciales reales) | 100 % |

**Todos los umbrales se cumplieron en ambos entornos.**

## 3. Análisis (correlacionando k6 con Prometheus)

1. **El código es eficiente:** en local, el mismo flujo responde en ~4 ms con 20 usuarios.
2. **El cuello de botella en la nube es la CPU, no la base de datos.** Métricas de Prometheus durante la prueba:
   - Tiempo en el repositorio JPA (`spring_data_repository_invocations`): `findAll` ≈ **88 ms**
     (red Render ↔ Aiven + SSL).
   - Tiempo total de `/buscarProyectos` dentro del servidor (`http_server_requests`): ≈ **698 ms**.
   - CPU del proceso (`process_cpu_usage`): máximo **99 %** en el Backend y **91 %** en el Frontend.
   - Los ~600 ms restantes son espera de CPU: el plan gratuito de Render da 0.1 vCPU, que se satura
     al serializar JSON y procesar con Hibernate. La alerta `CPUAlta` del tablero lo refleja.
3. **Los 3 errores fueron `502` del proxy de Render**, no de la aplicación: el Backend registró
   **0 respuestas 5xx** en `http_server_requests`. Son reinicios o saturación momentánea del
   balanceador del plan gratuito.
4. **El throughput** de la nube es menor porque cada usuario virtual espera más cada respuesta
   (modelo cerrado: más latencia significa menos iteraciones por segundo).
5. **La latencia máxima (7.8 s)** coincide con picos de CPU y con el arranque en frío del plan gratuito.

## 4. Conclusiones y recomendaciones

- La aplicación **soporta 20 usuarios concurrentes en la nube cumpliendo p95 < 1.5 s y < 1 % de
  errores**, aunque cerca del límite de CPU del plan gratuito.
- Mejoras posibles, de mayor a menor impacto:
  1. Plan de Render con más CPU (≥ 0.5 vCPU), o escalado horizontal (`num_instances` en Terraform).
  2. Paginación en `buscarProyectos` / `buscarTareas` (hoy devuelven la tabla completa).
  3. Ubicar la BD de Aiven en la misma región que Render (Oregon) para bajar los ~88 ms de red.
  4. Caché de lecturas frecuentes (Spring Cache).
- No se ejecutó la prueba de estrés contra la nube para no agotar las horas del plan gratuito ni
  afectar el servicio; el perfil `estres` (máximo 40 VUs) está listo en el script.

## 5. Evidencias

- `reportes/consola-carga-nube.txt`, `reportes/resumen-carga.txt`, `reportes/reporte-k6.html` (nube)
- `reportes/local/consola-carga-local.txt` (local)
- Tablero de Grafana, fila "Prueba de carga (k6)" (métricas enviadas por *remote write* a Prometheus)

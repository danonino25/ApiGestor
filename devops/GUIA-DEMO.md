# Guía paso a paso: preparar y demostrar el circuito DevOps

> Cada bloque gris es **un comando**: cópialo, pégalo en PowerShell y presiona **Enter**.
> Sigue las fases en orden. Las fases 1 a 5 se hacen **una sola vez**; la fase 6 es el día de la demo.

---

## FASE 0 — Encender Docker y abrir la terminal

1. Presiona la tecla **Windows**, escribe **Docker Desktop** y ábrelo.
2. Espera a que abajo a la izquierda diga **"Engine running"** (en verde). Puede tardar 1 minuto.
3. Presiona **Windows**, escribe **PowerShell** y ábrelo. Esta es tu "terminal".
4. Actualiza los dos proyectos con lo último de GitHub:

```powershell
cd C:\Users\Danita\admin-proyectos\Ejercicio5MyAPIGestor
```
```powershell
git pull
```
```powershell
cd C:\Users\Danita\admin-proyectos\Ejercicio5Cliente
```
```powershell
git pull
```

---

## FASE 1 — SonarQube (análisis de calidad)

1. Enciende SonarQube, que ya tienes como contenedor de Docker:

```powershell
docker start sonarqube
```

2. Espera 1–2 minutos y abre en el navegador **http://localhost:9000**. Inicia sesión con tu usuario de SonarQube.
3. **Crea un token nuevo** (el anterior estuvo escrito en texto plano en Jenkins, así que hay que reemplazarlo):
   - Arriba a la derecha, clic en tu avatar → **My Account** → pestaña **Security**.
   - En *Generate Tokens*: nombre `jenkins`, tipo **Global Analysis Token** → **Generate**.
   - **Copia el token** (empieza con `squ_`). Solo se muestra una vez; pégalo temporalmente en el Bloc de notas.
   - En esa misma lista, **Revoke** el token viejo.

---

## FASE 2 — Jenkins (pipeline CI/CD)

### 2.1 Encender Jenkins
1. Abre **otra** ventana de PowerShell (Jenkins se queda corriendo en ella; **no la cierres**).
2. Ejecuta:

```powershell
java -jar "C:\Users\Danita\Documents\UTNG\10mo Cuatri\Gestion\Unidad 2\jenkins.war" --httpPort=8080
```

3. Espera a ver el mensaje **"Jenkins is fully up and running"**.
4. Abre **http://localhost:8080** e inicia sesión con tu usuario de Jenkins.

### 2.2 Guardar los 3 secretos en Jenkins (una sola vez)
Primero consigue los dos *Deploy Hooks* de Render:
- **dashboard.render.com** → servicio **apigestor** → **Settings** → baja hasta **Deploy Hook** → **Copy**. Pégalo en el Bloc de notas.
- Lo mismo con el servicio **gestor-cliente**.

Ahora en Jenkins: **Manage Jenkins** (Administrar Jenkins) → **Credentials** → **System** → **Global credentials (unrestricted)** → **+ Add Credentials**. Crea **tres**, todas con *Kind* = **Secret text**:

| ID (escríbelo exacto) | Secret (lo que pegas) |
|---|---|
| `sonar-token` | El token `squ_...` de la fase 1 |
| `render-deploy-hook-api` | El Deploy Hook de **apigestor** |
| `render-deploy-hook-web` | El Deploy Hook de **gestor-cliente** |

Después borra el Bloc de notas sin guardar.

### 2.3 Ejecutar los pipelines
1. En Jenkins abre **ApiGestor-Pipeline** → **Build Now** (Construir ahora).
   - La primera vez puede tardar ~10 min (descarga imágenes de Docker).
   - Para ver las etapas: clic en el número del build (#10, #11…) → **Pipeline Overview**.
   - Todas deben quedar en **verde**. Si alguna sale en rojo: abre esa etapa, copia el log y mándamelo.
2. Cuando termine, haz lo mismo con **Ejercicio5Cliente-Pipeline**.
3. Desde el segundo build aparece **Build with Parameters**: ahí puedes desmarcar `DESPLEGAR` (para no desplegar) o marcar `PRUEBA_CARGA` (para correr k6 completo).
4. Revisa en **http://localhost:9000** que los dos proyectos digan **Quality Gate: Passed**.

---

## FASE 3 — Monitoreo (Grafana, Prometheus, alertas, logs, trazas)

1. En PowerShell:

```powershell
cd C:\Users\Danita\admin-proyectos\Ejercicio5MyAPIGestor\devops
```
```powershell
docker compose --env-file .env up -d
```

2. Espera 1–2 minutos. Ver que todo esté arriba:

```powershell
docker compose --env-file .env ps
```

3. La contraseña de Grafana está en el archivo `.env`. Para verla:

```powershell
notepad .env
```
   (Es el valor de `GRAFANA_ADMIN_PASSWORD`. No lo cambies ni lo subas a ningún lado.)

4. Abre en el navegador:

| Qué | URL | Usuario |
|---|---|---|
| **Grafana** (tablero principal) | http://localhost:3000 | `admin` / la contraseña de `.env` |
| Prometheus (objetivos y alertas) | http://localhost:9090 → *Status → Targets* y *Alerts* | — |
| Alertmanager | http://localhost:9093 | — |
| **Jaeger** (trazas) | http://localhost:16686 | — |
| App local (copia para pruebas) | http://localhost:8082 | `demo@gestor.local` / `demo1234` |

---

## FASE 4 — Terraform (infraestructura como código)

> Esta fase la hacemos **juntos**: tú ejecutas y me pegas la salida; yo reviso antes de aplicar.

### 4.1 Conseguir 2 tokens (son secretos: no los mandes por chat)
- **Render:** foto de perfil (arriba a la derecha) → **Account Settings** → **API Keys** → **Create API Key** → copia.
- **Aiven:** console.aiven.io → ícono de usuario (arriba a la derecha) → **Tokens** → **Generate token** → copia.

### 4.2 Mandarme estos datos (NO son secretos)
1. **Workspace ID de Render** (`tea-...` o `usr-...`): selector *My Workspace* (arriba a la izquierda) → **Settings**.
2. **ID de apigestor** (`srv-...`): ábrelo en Render; está en la URL `dashboard.render.com/web/srv-...`.
3. **ID de gestor-cliente** (`srv-...`): igual.
4. En Aiven, servicio MySQL → **Overview**: **nombre del proyecto**, **nombre del servicio**, **Cloud** y **Plan**.

Con eso te preparo el archivo `terraform.tfvars`.

### 4.3 Ejecutar
```powershell
cd C:\Users\Danita\admin-proyectos\Ejercicio5MyAPIGestor\devops\terraform
```
```powershell
.\tf.ps1 init
```
```powershell
.\tf.ps1 plan
```
- Te pedirá **RENDER_API_KEY**, **RENDER_OWNER_ID** y **AIVEN_TOKEN**: pégalos (no se ve lo que escribes; es normal).
- **Copia toda la salida del `plan` y mándamela.** Los secretos salen como `(sensitive value)`.
- Solo cuando yo confirme que está bien:

```powershell
.\tf.ps1 apply
```
   (escribe `yes` cuando lo pida) y después:
```powershell
.\tf.ps1 token
```

---

## FASE 5 — Ensayo general (un día antes)
Haz completa la **fase 6** una vez para comprobar que todo responde.

---

## FASE 6 — El día de la demo (viernes 4 de diciembre)

### 6.1 Antes de entrar (15 minutos antes)
1. Abrir **Docker Desktop** y esperar "Engine running".
2. Encender todo:
```powershell
docker start sonarqube
```
```powershell
cd C:\Users\Danita\admin-proyectos\Ejercicio5MyAPIGestor\devops
```
```powershell
docker compose --env-file .env up -d
```
3. En otra PowerShell, Jenkins:
```powershell
java -jar "C:\Users\Danita\Documents\UTNG\10mo Cuatri\Gestion\Unidad 2\jenkins.war" --httpPort=8080
```
4. Despertar la nube abriendo en el navegador (puede tardar 1 minuto cada una):
   - https://apigestor.onrender.com/actuator/health → debe decir `"status":"UP"`
   - https://gestor-cliente-762y.onrender.com/login
5. Dejar abiertas estas pestañas: GitHub (repo ApiGestor), Jenkins, SonarQube, la app en Render, Grafana, Jaeger, Prometheus.

### 6.2 Guion de la demostración (≈ 10–12 min)

| # | Qué muestras | Qué dices |
|---|---|---|
| 1 | GitHub → `devops/README.md` (diagrama) | "Este es el circuito: código → pipeline → nube → monitoreo → retroalimentación." |
| 2 | `devops/terraform/` y en PowerShell `.\tf.ps1 plan` → **"No changes"** | "La infraestructura está definida como código; el plan confirma que la nube coincide con el código." |
| 3 | Jenkins → **Build Now** en ApiGestor-Pipeline; abrir *Pipeline Overview* | "Compila, prueba, mide cobertura, pasa por SonarQube y Semgrep; si algo falla, no se despliega." |
| 4 | Mientras corre: SonarQube → proyecto **ApiGestor** → *Quality Gate Passed*, cobertura | "Calidad y cobertura > 80 % como compuerta." |
| 5 | La app en Render: iniciar sesión, crear un proyecto, editar una tarea | "Frontend, backend y BD en la nube, integrados." |
| 6 | Grafana: disponibilidad, throughput, latencia p95, CPU, memoria, logs | "Monitoreo de la nube y del entorno local." |
| 7 | **Alerta en vivo** (ver 6.3) | "Si un servicio cae, la alerta se dispara en ~1 minuto." |
| 8 | Jaeger: servicio `gestor-cliente` → *Find Traces* → abrir una traza | "Traza distribuida: Frontend → Backend → JPA → SQL, con tiempos." |
| 9 | Prueba de carga en vivo (ver 6.4) y `devops/k6/RESULTADOS.md` | "p95 1.15 s y 0.13 % de errores con 20 usuarios; el cuello de botella es la CPU del plan gratuito." |
| 10 | `devops/BITACORA.md` | "Estas fueron las incidencias reales y cómo las resolví." |
| 11 | Jenkins: el build terminó en verde y desplegó | "Se cerró el ciclo." |

### 6.3 Alerta en vivo
```powershell
docker compose --env-file .env stop backend
```
Espera ~1 minuto → en Grafana (panel **Alertas activas**) o en http://localhost:9090/alerts aparece **ServicioCaido** en rojo. Para restaurar:
```powershell
docker compose --env-file .env start backend
```

### 6.4 Prueba de carga en vivo
Rápida (20 segundos, 1 usuario):
```powershell
docker compose --env-file .env run --rm -e PERFIL=humo k6
```
Completa (3.5 minutos, hasta 20 usuarios; mientras corre, muestra la fila **Prueba de carga (k6)** en Grafana):
```powershell
docker compose --env-file .env run --rm k6
```

### 6.5 Al terminar (para no gastar las horas gratis de Render)
```powershell
docker compose --env-file .env down
```
```powershell
docker stop sonarqube
```
Y en la ventana de Jenkins presiona **Ctrl + C**.

---

## Si algo falla
| Síntoma | Solución |
|---|---|
| `docker: command not found` o error de conexión | Docker Desktop no está abierto o no dice "Engine running" |
| La app en Render tarda o da 502 | Estaba dormida: espera 1 minuto y recarga |
| Etapa **SonarQube** en rojo en Jenkins | ¿Está encendido `docker start sonarqube`? ¿La credencial se llama exactamente `sonar-token`? |
| Etapa **Despliegue** en rojo | Revisa las credenciales `render-deploy-hook-api` / `-web` |
| Grafana sin datos de la nube | Despierta los servicios de Render (paso 6.1.4) y espera 1 minuto |
| Cualquier otra cosa | Copia el mensaje de error y mándamelo |

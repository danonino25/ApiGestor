// =====================================================================
// Pipeline CI/CD - Backend ApiGestor (Jenkins, agente Windows)
//
// Commit en GitHub -> Jenkins (pollSCM) -> compilacion -> pruebas + cobertura
// -> SonarQube (Quality Gate) -> Semgrep (SAST) -> imagen Docker
// -> validacion de IaC y monitoreo -> despliegue en Render -> verificacion
// -> pruebas de humo con k6.
//
// Credenciales (Jenkins > Manage > Credentials, tipo "Secret text"):
//   sonar-token             token de SonarQube
//   render-deploy-hook-api  Deploy Hook del servicio apigestor en Render
// =====================================================================
pipeline {
    agent any

    tools {
        maven 'Maven-3.9'
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '20'))
        timeout(time: 60, unit: 'MINUTES')
        disableConcurrentBuilds()
    }

    // Revisa GitHub cada 5 minutos (Jenkins es local y no recibe webhooks)
    triggers {
        pollSCM('H/5 * * * *')
    }

    parameters {
        booleanParam(name: 'DESPLEGAR', defaultValue: true, description: 'Desplegar en Render si todas las etapas pasan')
        booleanParam(name: 'PRUEBA_CARGA', defaultValue: false, description: 'Ejecutar la prueba de carga k6 completa (unos 4 minutos)')
    }

    environment {
        SONAR_HOST_URL = 'http://localhost:9000'
        SONAR_PROJECT  = 'ApiGestor'
        PUBLIC_URL     = 'https://apigestor.onrender.com'
        WEB_URL        = 'https://gestor-cliente-762y.onrender.com'
        IMAGE          = "apigestor:${env.BUILD_NUMBER}"
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                bat 'git log -1 --pretty=format:"%%h %%an: %%s"'
            }
        }

        stage('Compilacion') {
            steps {
                bat 'mvn -B -ntp clean compile'
            }
        }

        stage('Pruebas unitarias y cobertura') {
            steps {
                // verify = pruebas (Surefire) + reporte JaCoCo + compuerta de 80% de cobertura
                bat 'mvn -B -ntp verify'
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'target/surefire-reports/*.xml'
                    archiveArtifacts allowEmptyArchive: true, artifacts: 'target/site/jacoco/**'
                }
            }
        }

        stage('Calidad - SonarQube') {
            steps {
                withCredentials([string(credentialsId: 'sonar-token', variable: 'SONAR_TOKEN')]) {
                    // qualitygate.wait=true: el pipeline falla si el Quality Gate no pasa
                    bat 'mvn -B -ntp sonar:sonar -Dsonar.projectKey=%SONAR_PROJECT% -Dsonar.projectName=%SONAR_PROJECT% -Dsonar.host.url=%SONAR_HOST_URL% -Dsonar.login=%SONAR_TOKEN% -Dsonar.coverage.jacoco.xmlReportPaths=target/site/jacoco/jacoco.xml -Dsonar.exclusions=**/target/**,devops/** -Dsonar.qualitygate.wait=true -Dsonar.qualitygate.timeout=300'
                }
            }
        }

        stage('Seguridad - SAST Semgrep') {
            steps {
                bat 'docker run --rm -v "%WORKSPACE%:/src" -w /src semgrep/semgrep:1.99.0 semgrep scan --config p/java --config p/secrets --config p/owasp-top-ten --exclude target --exclude .terraform --metrics=off --json-output=semgrep.json --sarif-output=semgrep.sarif'
                // Compuerta: falla si hay hallazgos de severidad ERROR
                powershell '''
                    $r = (Get-Content semgrep.json -Raw | ConvertFrom-Json).results
                    $err = @($r | Where-Object { $_.extra.severity -eq "ERROR" }).Count
                    Write-Host "Semgrep: $(@($r).Count) hallazgos en total, $err de severidad ERROR"
                    if ($err -gt 0) { exit 1 }
                '''
            }
        }

        stage('Imagen Docker') {
            steps {
                // Misma imagen multi-stage que construye Render
                bat 'docker build -t %IMAGE% .'
            }
        }

        stage('Validar IaC y monitoreo') {
            steps {
                dir('devops/terraform') {
                    bat 'docker run --rm -v "%CD%:/w" -w /w hashicorp/terraform:1.10 init -backend=false -input=false -no-color'
                    bat 'docker run --rm -v "%CD%:/w" -w /w hashicorp/terraform:1.10 fmt -check -recursive'
                    bat 'docker run --rm -v "%CD%:/w" -w /w hashicorp/terraform:1.10 validate -no-color'
                }
                dir('devops/monitoring/prometheus') {
                    // El token real no se versiona (.gitignore); para validar la sintaxis basta un archivo vacio
                    bat 'if not exist secrets mkdir secrets & if not exist secrets\\metrics_token type nul > secrets\\metrics_token'
                    bat 'docker run --rm --entrypoint promtool -v "%CD%:/etc/prometheus" prom/prometheus:v3.1.0 check config /etc/prometheus/prometheus.yml'
                }
            }
        }

        stage('Despliegue en Render') {
            when { expression { params.DESPLEGAR } }
            steps {
                script {
                    // Si Render ya sirve este commit (auto-deploy al hacer push), no se
                    // dispara un segundo despliegue que reiniciaria el servicio a mitad
                    // de las pruebas de humo.
                    def yaDesplegado = powershell(returnStatus: true, script: '''
                        $commit = (git rev-parse HEAD).Trim()
                        try { $nube = (Invoke-RestMethod "$env:PUBLIC_URL/actuator/info" -TimeoutSec 90).app.commit } catch { $nube = $null }
                        Write-Host "Commit en la nube: $nube | commit del pipeline: $commit"
                        if ($nube -eq $commit) { exit 0 } else { exit 1 }
                    ''') == 0
                    if (yaDesplegado) {
                        echo 'Render ya sirve este commit: no se lanza otro despliegue.'
                    } else {
                        withCredentials([string(credentialsId: 'render-deploy-hook-api', variable: 'DEPLOY_HOOK')]) {
                            powershell 'Invoke-RestMethod -Method Post -Uri $env:DEPLOY_HOOK | Out-Null; Write-Host "Despliegue solicitado a Render"'
                        }
                    }
                }
                // Espera a que la nube sirva exactamente este commit y quede estable
                powershell '''
                    $commit = (git rev-parse HEAD).Trim()
                    $limite = (Get-Date).AddMinutes(20)
                    do {
                        try { $info = Invoke-RestMethod "$env:PUBLIC_URL/actuator/info" -TimeoutSec 90 } catch { $info = $null }
                        $nube = $info.app.commit
                        Write-Host "Commit en la nube: $nube | esperado: $commit"
                        if ($nube -ne $commit) { Start-Sleep -Seconds 20 }
                    } until ($nube -eq $commit -or (Get-Date) -gt $limite)
                    if ($nube -ne $commit) { throw "La version $commit no quedo desplegada en 20 minutos" }
                    # Estabilidad: 3 verificaciones de salud seguidas, con 10 s entre cada una
                    for ($i = 1; $i -le 3; $i++) {
                        $h = Invoke-RestMethod "$env:PUBLIC_URL/actuator/health" -TimeoutSec 90
                        Write-Host "Health ($i/3): $($h.status)"
                        if ($h.status -ne "UP") { throw "El servicio no esta saludable" }
                        if ($i -lt 3) { Start-Sleep -Seconds 10 }
                    }
                '''
            }
        }

        stage('Pruebas de humo (k6)') {
            when { expression { params.DESPLEGAR } }
            steps {
                bat 'docker run --rm -v "%WORKSPACE%\\devops\\k6:/scripts" -e PERFIL=humo -e API_URL=%PUBLIC_URL% -e WEB_URL=%WEB_URL% -e REPORT_DIR=/scripts/reportes grafana/k6:0.55.0 run /scripts/prueba-carga.js'
            }
        }

        stage('Prueba de carga (k6)') {
            when { expression { params.PRUEBA_CARGA } }
            steps {
                bat 'docker run --rm -v "%WORKSPACE%\\devops\\k6:/scripts" -e PERFIL=carga -e API_URL=%PUBLIC_URL% -e WEB_URL=%WEB_URL% -e REPORT_DIR=/scripts/reportes grafana/k6:0.55.0 run /scripts/prueba-carga.js'
            }
        }
    }

    post {
        always {
            archiveArtifacts allowEmptyArchive: true, artifacts: 'semgrep.json, semgrep.sarif, devops/k6/reportes/*'
        }
        success {
            echo "Pipeline OK: ${env.IMAGE} probado, analizado y desplegado en ${env.PUBLIC_URL}"
        }
        failure {
            echo 'Pipeline FALLIDO: revisar la etapa marcada en rojo; no se desplego nada roto.'
        }
    }
}

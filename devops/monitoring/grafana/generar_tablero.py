import json,sys
P={"type":"prometheus","uid":"prometheus"}; L={"type":"loki","uid":"loki"}
F='env=~"$env", application=~"$app"'
panels=[]; y=0; pid=0
def nid():
    global pid; pid+=1; return pid
def row(title):
    global y
    panels.append({"type":"row","title":title,"id":nid(),"collapsed":False,"gridPos":{"h":1,"w":24,"x":0,"y":y},"panels":[]}); y+=1
def panel(title,typ,targets,x,w,h,unit=None,desc="",opts=None,field=None,ds=P):
    p={"id":nid(),"title":title,"type":typ,"description":desc,"datasource":ds,"gridPos":{"h":h,"w":w,"x":x,"y":y},
       "targets":[dict(t,refId=chr(65+i),datasource=ds) for i,t in enumerate(targets)],
       "fieldConfig":{"defaults":dict({"unit":unit} if unit else {},**(field or {})),"overrides":[]},"options":opts or {}}
    panels.append(p)
def T(expr,legend=""): return {"expr":expr,"legendFormat":legend}
th=lambda steps:{"thresholds":{"mode":"absolute","steps":steps}}

row("Disponibilidad")
panel("Estado del servicio (sondeo HTTP)","stat",[T('probe_success{env=~"$env"}',"{{instance}}")],0,12,5,
      desc="1 = responde 200, 0 = caido. Blackbox Exporter cada 30 s.",
      field=dict(th([{"color":"red","value":None},{"color":"green","value":1}]),mappings=[{"type":"value","options":{"0":{"text":"CAIDO"},"1":{"text":"ARRIBA"}}}]),
      opts={"colorMode":"background","graphMode":"none","textMode":"value_and_name","reduceOptions":{"calcs":["lastNotNull"]}})
panel("Disponibilidad en el periodo","stat",[T('avg_over_time(probe_success{env=~"$env"}[$__range])',"{{instance}}")],12,6,5,"percentunit",
      desc="Porcentaje del tiempo en que el servicio respondio.",
      field=dict(th([{"color":"red","value":None},{"color":"orange","value":0.95},{"color":"green","value":0.99}]),decimals=2),
      opts={"colorMode":"value","graphMode":"none","reduceOptions":{"calcs":["lastNotNull"]}})
panel("Tiempo de respuesta del sondeo","timeseries",[T('probe_duration_seconds{env=~"$env"}',"{{instance}}")],18,6,5,"s")
y+=5

row("Trafico, errores y latencia (HTTP)")
NA='uri!~"/actuator.*"'
panel("Throughput (peticiones/s)","timeseries",[T(f'sum by (application, env) (rate(http_server_requests_seconds_count{{{F}, {NA}}}[1m]))',"{{application}} ({{env}})")],0,8,8,"reqps")
panel("Tasa de errores 5xx","timeseries",[T(f'sum by (application, env) (rate(http_server_requests_seconds_count{{{F}, {NA}, status=~"5.."}}[5m])) / sum by (application, env) (rate(http_server_requests_seconds_count{{{F}, {NA}}}[5m]))',"{{application}} ({{env}})")],8,8,8,"percentunit",
      field=dict(th([{"color":"green","value":None},{"color":"red","value":0.05}]),custom={"thresholdsStyle":{"mode":"line"}}))
panel("Latencia p50 / p95 / p99","timeseries",[
      T(f'histogram_quantile(0.50, sum by (le, application) (rate(http_server_requests_seconds_bucket{{{F}, {NA}}}[5m])))',"p50 {{application}}"),
      T(f'histogram_quantile(0.95, sum by (le, application) (rate(http_server_requests_seconds_bucket{{{F}, {NA}}}[5m])))',"p95 {{application}}"),
      T(f'histogram_quantile(0.99, sum by (le, application) (rate(http_server_requests_seconds_bucket{{{F}, {NA}}}[5m])))',"p99 {{application}}")],16,8,8,"s",
      field=dict(th([{"color":"green","value":None},{"color":"red","value":1}]),custom={"thresholdsStyle":{"mode":"line"}}))
y+=8
panel("Endpoints mas usados","table",[dict(T(f'sort_desc(sum by (application, method, uri, status) (increase(http_server_requests_seconds_count{{{F}, {NA}}}[$__range])))'),format="table",instant=True)],0,12,8,
      opts={"showHeader":True},field={"custom":{"align":"auto"}})
panel("Respuestas por codigo HTTP","timeseries",[T(f'sum by (status) (rate(http_server_requests_seconds_count{{{F}, {NA}}}[1m]))',"{{status}}")],12,12,8,"reqps")
y+=8

row("Recursos: CPU y memoria (JVM)")
panel("CPU del proceso","timeseries",[T(f'process_cpu_usage{{{F}}}',"{{application}} ({{env}})")],0,8,8,"percentunit",field={"max":1,"min":0})
panel("Memoria heap usada vs maxima","timeseries",[
      T(f'sum by (application, env) (jvm_memory_used_bytes{{{F}, area="heap"}})',"usada {{application}} ({{env}})"),
      T(f'sum by (application, env) (jvm_memory_max_bytes{{{F}, area="heap"}} > 0)',"maxima {{application}} ({{env}})")],8,8,8,"bytes")
panel("Memoria no-heap","timeseries",[T(f'sum by (application, env) (jvm_memory_used_bytes{{{F}, area="nonheap"}})',"{{application}} ({{env}})")],16,8,8,"bytes")
y+=8
panel("Hilos JVM","timeseries",[T(f'jvm_threads_live_threads{{{F}}}',"{{application}} ({{env}})")],0,8,7)
panel("Pausas del recolector de basura (GC)","timeseries",[T(f'sum by (application, env) (rate(jvm_gc_pause_seconds_sum{{{F}}}[5m]))',"{{application}} ({{env}})")],8,8,7,"s")
panel("Pool de conexiones a BD (HikariCP)","timeseries",[
      T(f'hikaricp_connections_active{{{F}}}',"activas ({{env}})"),
      T(f'hikaricp_connections_idle{{{F}}}',"libres ({{env}})"),
      T(f'hikaricp_connections_pending{{{F}}}',"en espera ({{env}})")],16,8,7)
y+=7

row("Prueba de carga (k6)")
panel("Usuarios virtuales (VUs)","timeseries",[T('k6_vus',"VUs")],0,6,8)
panel("Throughput k6 (peticiones/s)","timeseries",[T('sum(rate(k6_http_reqs_total[30s]))',"req/s")],6,6,8,"reqps")
panel("Latencia k6 p95 / promedio","timeseries",[T('k6_http_req_duration_p95',"p95"),T('k6_http_req_duration_avg',"promedio")],12,6,8,"s")
panel("Tasa de fallos k6","timeseries",[T('k6_http_req_failed_rate',"fallos")],18,6,8,"percentunit")
y+=8

row("Logs y alertas")
panel("Alertas activas (Prometheus)","table",[dict(T('ALERTS{alertstate=~"firing|pending"}'),format="table",instant=True)],0,8,10,
      desc="Reglas de alert.rules.yml que estan disparadas (firing) o por dispararse (pending).",
      opts={"showHeader":True},field={"custom":{"align":"auto"}})
panel("Logs de la aplicacion (entorno local)","logs",[{"expr":'{env="local", servicio=~"backend|frontend"} |~ "$busqueda"'}],8,16,10,ds=L,
      opts={"showTime":True,"wrapLogMessage":True,"sortOrder":"Descending","enableLogDetails":True})
y+=10
panel("Errores en logs por minuto","timeseries",[{"expr":'sum by (servicio) (count_over_time({env="local", level="ERROR"}[1m]))',"legendFormat":"{{servicio}}"}],0,24,6,ds=L)


dash={"uid":"gestor-observabilidad","title":"Gestor de Proyectos - Observabilidad","tags":["devops","spring-boot"],
 "timezone":"browser","schemaVersion":39,"version":1,"refresh":"30s","time":{"from":"now-1h","to":"now"},
 "templating":{"list":[
   {"name":"env","label":"Entorno","type":"custom","query":"cloud,local","current":{"text":"All","value":"$__all"},"includeAll":True,"multi":True,"allValue":".*"},
   {"name":"app","label":"Aplicacion","type":"query","datasource":P,"query":{"query":"label_values(jvm_info, application)","refId":"A"},"definition":"label_values(jvm_info, application)","includeAll":True,"multi":True,"allValue":".*","refresh":2,"current":{"text":"All","value":"$__all"}},
   {"name":"busqueda","label":"Buscar en logs","type":"textbox","query":"","current":{"text":"","value":""}}]},
 "annotations":{"list":[]},"panels":panels}
json.dump(dash,open(sys.argv[1],"w",encoding="utf8"),indent=2,ensure_ascii=False)
print(len(panels),"paneles")

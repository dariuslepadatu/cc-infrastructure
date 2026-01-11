

---

# Task Management

Această aplicație este un **sistem de task management (similar Jira)**, construit pe o arhitectură de microservicii și rulat într-un cluster Kubernetes. Aplicația permite autentificarea utilizatorilor, gestionarea task-urilor și procesarea evenimentelor asincrone, folosind o infrastructură complet orchestrată și observabilă.

---

## Servicii aplicație

* **Identity Service** – gestionează autentificarea și autorizarea utilizatorilor, fiind integrat cu Keycloak și folosit de celelalte servicii pentru controlul accesului
* **Business Logic** – componenta centrală a aplicației; gestionează task-urile și regulile de business, salvează și actualizează task-urile în baza de date PostgreSQL, comunică sincron (HTTP) cu celelalte servicii și produce evenimente Kafka la crearea sau modificarea task-urilor
* **Consumer** – procesează evenimentele asincrone generate de aplicație; consumă mesaje Kafka, le parsează și le persistă într-o bază de date PostgreSQL, fiind folosit pentru tracking-ul modificărilor de task-uri (creare, actualizare etc.)
* **Frontend** – interfața web a aplicației, care permite autentificarea utilizatorilor și gestionarea task-urilor

---

## Servicii de infrastructură

* **Keycloak** – autentificare și autorizare centralizată
* **PostgreSQL** – bază de date relațională cu stocare persistentă
* **pgAdmin** – interfață web pentru administrarea bazei de date
* **Kafka** – sistem de mesagerie pentru comunicare asincronă
* **Kafka UI** – interfață grafică pentru vizualizarea topic-urilor și mesajelor Kafka
* **Prometheus** – colectare metrici din cluster și aplicații
* **Grafana** – dashboard-uri pentru metrici și starea aplicației
* **Loki + Promtail** – colectare și vizualizare centralizată a logurilor
* **Portainer** – administrarea resurselor Kubernetes (pods, servicii, volume)

---

## Infrastructură și Helm

* Aplicația și infrastructura sunt instalate printr-un **singur chart Helm**
* Configurația este centralizată în `values.yaml` (imagini, porturi, resurse, replici, autoscaling)
* Microserviciile sunt generate automat din configurație comună, fiecare serviciu având create Deployment, Service, ConfigMap și, unde e activat, ServiceMonitor
* Infrastructura include bază de date cu stocare persistentă, interfață de administrare a bazei de date, utilitar grafic pentru administrarea clusterului și un sistem complet de monitorizare
* Este disponibil un **mecanism de autoscaling CPU-based**, care scalează automat serviciile configurate în funcție de consumul de resurse

---

## Rulare și acces

### Construirea imaginilor Docker

Fiecare microserviciu are propriul Dockerfile, iar imaginile pot fi construite local:

```bash
docker build -t <nume-imagine> .
```

---

### Instalarea aplicației în Kubernetes

Aplicația se instalează sau se actualizează în cluster folosind Helm:

```bash
helm upgrade --install cc ./helm/cc-stack -n cc --create-namespace
```

---

### Accesarea serviciilor

* **Frontend** – interfața principală a aplicației (task management)
* **Grafana** – vizualizarea metricilor și a stării aplicației
* **pgAdmin** – administrarea bazei de date PostgreSQL
* **Portainer** – vizualizarea și administrarea resurselor din cluster

Serviciile sunt expuse prin NodePort și pot fi accesate din browser folosind IP-ul clusterului și porturile configurate.

---

## Monitorizare și observabilitate

* Grafana afișează metrici precum CPU, memorie, număr de pod-uri și uptime
* Prometheus colectează metrici din aplicații și cluster
* Logurile aplicației sunt colectate centralizat și pot fi analizate prin Loki

---


## Capturi de ecran

### Frontend – Task Management
Capturile de mai jos demonstrează fluxul complet de utilizare al aplicației, de la autentificare până la gestionarea task-urilor.

#### Frontend – înregistrare utilizator
![Frontend – register](screenshots/frontend-register.png)

#### Frontend – autentificare utilizator
![Frontend – login](screenshots/frontend-login.png)

#### Frontend – dashboard aplicație
![Frontend – dashboard](screenshots/frontend-dashboard.png)

#### Frontend – creare task
![Frontend – create task](screenshots/frontend-create-task.png)

#### Frontend – dashboard cu task creat
![Frontend – dashboard with task](screenshots/frontend-dashboard-with-task.png)

---

### Bază de date – PostgreSQL (pgAdmin)
Aceste capturi demonstrează persistența datelor și salvarea informațiilor din cadrul aplicației.

#### pgAdmin – task-uri salvate în baza de date
![pgAdmin – tasks table](screenshots/pgadmin-tasks-table.png)

#### pgAdmin – evenimente procesate (task events)
![pgAdmin – task events](screenshots/pgadmin-task_events-table.png)

---

### Kafka – comunicare asincronă
Captura de mai jos prezintă evenimentele Kafka generate de Business Logic și consumate de Consumer pentru procesare și stocare.
#### Kafka UI – evenimente generate la crearea și modificarea task-urilor
![Kafka – task events](screenshots/kafka-task-events.png)

---

### Monitorizare și observabilitate (Grafana)
Dashboard-urile Grafana afișează metrici la nivel de aplicație și cluster.

#### Grafana – overview aplicație (metrici și loguri)
![Grafana – overview](screenshots/grafana-dashboard-overview1.png)

#### Grafana – metrici aplicație (CPU, memorie)
![Grafana – application metrics](screenshots/grafana-dashboard-overview2.png)

#### Grafana – resurse Kubernetes (namespace)
![Grafana – Kubernetes resources](screenshots/grafana-kubernetes-resources.png)

#### Grafana – Alertmanager overview
![Grafana – Alertmanager](screenshots/grafana-alertmanager-overview.png)

---

### Administrare cluster – Portainer
Capturile de mai jos demonstrează rularea aplicației în clusterul Kubernetes.

#### Portainer – overview cluster
![Portainer – cluster](screenshots/portainer-cluster.png)

#### Portainer – overview resurse aplicație
![Portainer – overview](screenshots/portainer-overview.png)



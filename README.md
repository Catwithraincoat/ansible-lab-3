# Лабораторная работа № 3. Ansible

Ansible устанавливает Java и разворачивает приложение из второй лабораторной на одном сервере, а на другом настраивает nginx как обратный прокси. Все три контейнера работают в общей сети Docker Compose.

```text
                              master
                           SSH │   │ SSH
                    ┌──────────┘   └─────────────┐
                    ▼                            ▼
127.0.0.1:8080 → nginx:80 ─── GET /health ──→ app:8080
```

## Запуск

Нужны Git, Docker с плагином Compose, поддерживающим `up --wait`, и curl. При первой сборке и установке пакетов нужен доступ к Docker Hub, Maven Central и зеркалам Debian. Ansible, Maven и Java на компьютере устанавливать не требуется.

```sh
git clone --branch lab-3 https://github.com/Catwithraincoat/ansible-lab-3.git
cd ansible-lab-3
docker compose up --build -d --wait
docker compose exec -T master ansible-playbook site.yml
```

Команда `up` готовит мастер и два сервера с SSH, Python и Supervisor. На этом этапе статус `healthy` означает готовность к развертыванию. Java и nginx появятся после запуска плейбука. В конце у обоих серверов должны быть `unreachable=0` и `failed=0`.

Если порт 8080 занят, замените команду `up` на `HTTP_PORT=18080 docker compose up --build -d --wait`. Для проверки с компьютера используйте порт 18080.

## Проверка

```sh
docker compose ps
docker compose exec -T app supervisorctl status
docker compose exec -T nginx supervisorctl status
curl -i http://127.0.0.1:8080/health
```

В списке контейнеров должны быть `master`, `app` и `nginx`. Процессы `spring` и `nginx` должны быть в состоянии `RUNNING`. Наружу опубликован только порт nginx. В ответе ожидаются HTTP 200, заголовок `Server: nginx/…` и JSON от Spring Boot.

```json
{"status":"UP","application":"lab-3"}
```

### Повторный запуск и смена настроек

Сразу повторите команду развертывания. Если конфигурация не менялась, у обоих серверов в `PLAY RECAP` будет `changed=0`.

```sh
docker compose exec -T master ansible-playbook site.yml
```

Для проверки проксирования можно изменить имя приложения и его внутренний порт. Публичный адрес при этом остается прежним.

```sh
docker compose exec -T master ansible-playbook site.yml -e "app_name=demo app_port=9090"
curl -i http://127.0.0.1:8080/health
```

В ответе появится `"application":"demo"`. Чтобы вернуть параметры из [group_vars/all.yml](ansible/group_vars/all.yml), запустите плейбук без `-e`.

## Как устроено развертывание

1. При сборке [образа мастера](docker/master.Dockerfile) Maven собирает исполняемый JAR из [исходников](app/src/main/java/example/health/HealthApplication.java). В образ с Ansible попадают архив `/artifacts/app.tar.gz` и содержимое каталога `ansible/`.
2. При старте мастер создает пару SSH-ключей. В общий том попадает только открытый ключ. Серверы подключают том в режиме чтения. Имена в [списке серверов Ansible](ansible/inventory/hosts.yml) совпадают с именами сервисов в [compose.yaml](compose.yaml).
3. [site.yml](ansible/site.yml) собирает факты о серверах, проверяет версию Debian, права пользователя, имя и порт приложения.
4. [Роль app](ansible/roles/app/tasks/main.yml) устанавливает Java 21, создает пользователя `spring`, распаковывает архив в `/opt/spring-health` и формирует `application.properties`. Supervisor от имени `spring` выполняет [start.sh](ansible/roles/app/files/start.sh). Плейбук ждет HTTP 200 от приложения.
5. [Роль nginx](ansible/roles/nginx/tasks/main.yml) устанавливает nginx и проверяет конфигурацию командой `nginx -t` перед заменой файла. Прокси передает запросы на внутренний порт приложения. В конце мастер запрашивает `http://nginx/health` и сравнивает статус и имя в JSON с ожидаемыми значениями.

[Общие задачи](ansible/tasks/supervisor.yml) регистрируют процессы в Supervisor и запускают их, если они остановлены. При изменении настроек обработчики Ansible перезапускают приложение или перечитывают конфигурацию nginx.

## Диагностика и остановка

```sh
docker compose exec -T master ansible all -m ping
docker compose exec -T nginx nginx -t
docker compose logs --tail 40 app nginx
```

Следующая команда останавливает стенд и удаляет контейнеры, сеть и том с открытым ключом.

```sh
docker compose down -v
```

После изменения исходников или плейбука повторите сборку и запуск. При пересоздании отдельного сервера его SSH-ключ меняется. Если мастер отклонил новый ключ, пересоздайте весь учебный стенд через `docker compose down -v` и повторите обе команды запуска.

## Скриншоты

**Контейнеры и процессы после развертывания**

![Три контейнера и состояние процессов Spring Boot и nginx](screenshots/01-containers.png)

**Ответ приложения через nginx**

![HTTP 200 и JSON с именем приложения](screenshots/02-health.png)

**Повторный запуск плейбука**

![В сводке Ansible на обоих серверах changed=0 и failed=0](screenshots/03-idempotence.png)

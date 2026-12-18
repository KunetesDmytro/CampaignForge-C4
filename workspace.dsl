workspace "CampaignForge" "Модель C4 веб-платформи для ведення кампаній настільних рольових ігор (ЛР № 8)" {

    !impliedRelationships false

    model {
        // Особи - конкретні актори ЛР № 6
        player = person "Гравець" "Створює персонажа, подає заявку, переглядає стан кампанії"
        gm = person "Ведучий" "Веде кампанію, фіксує чекпоінти, веде журнал сесій"
        author = person "Автор сценарію" "Публікує сценарії з чекпоінтами, переглядає статистику"
        admin = person "Адміністратор платформи" "Контролює підписки, модерує сценарії"

        // Зовнішні системи - другорядні актори ЛР № 6
        pay = softwareSystem "Платіжний сервіс" "Проводить оплату підписки й підтверджує результат (ES-01)" "External"
        stt = softwareSystem "Сервіс розпізнавання мови" "Перетворює аудіозапис сесії на текст (ES-02)" "External"

        cf = softwareSystem "CampaignForge" "Ведення кампаній: сценарії, чекпоінти, стан, журнал сесій, підписки" {
            web = container "Веб-застосунок" "Інтерфейс для всіх ролей; показує сповіщення про новий стан кампанії" "TypeScript, React (SPA)" "Browser"
            api = container "CampaignForge API" "Логіка UC-01 - UC-16, автентифікація, права за роллю й тарифом" "Python, FastAPI" {
                group "Шар представлення" {
                    authFilter = component "Фільтр автентифікації" "Перевіряє токен і роль; без токена пропускає лише вхід і реєстрацію" "FastAPI dependency, PyJWT"
                    userCtl = component "Контролер користувачів" "Запити UC-01, UC-13, UC-14" "FastAPI router"
                    scenarioCtl = component "Контролер сценаріїв" "Запити UC-02, UC-03, UC-15" "FastAPI router"
                    campaignCtl = component "Контролер кампаній" "Запити UC-04 - UC-12" "FastAPI router"
                    hookCtl = component "Контролер вебхуків" "Перевіряє підпис і приймає відповіді ES-01, ES-02 та обробника" "FastAPI router"
                }
                group "Шар застосунку й домену" {
                    userMgr = component "Керування користувачами" "Вхід, підписки, аудит (UC-01, UC-13, UC-14)" "Python-модуль"
                    scenarioMgr = component "Керування сценаріями" "Публікація, статистика, модерація (UC-02, UC-03, UC-15)" "Python-модуль"
                    campaignMgr = component "Керування кампаніями" "Склад, стан, журнал, нотатки (UC-04 - UC-06, UC-08, UC-10, UC-12)" "Python-модуль"
                    checkpointMgr = component "Керування чекпоінтами" "Перевіряє, застосовує й скасовує чекпоінти (UC-07, UC-09)" "Python-модуль"
                    draftMgr = component "Керування чернетками" "Перевіряє запис, створює чернетку журналу (UC-11)" "Python-модуль"
                    accessSvc = component "Сервіс доступу" "Перевіряє ліміти тарифу, рахує хвилини аудіо (UC-16)" "Python-модуль"
                }
                group "Шар інфраструктури" {
                    payAdapter = component "Адаптер оплати" "Реалізує ІПлатіжнийСервіс (Adapter)" "Python, httpx"
                    repos = component "Репозиторії MySQL" "Реалізують інтерфейси ІРепозиторій... (Repository)" "SQLAlchemy"
                    notifier = component "Центр сповіщень" "Реалізує ІСповіщення: надсилає події у відкриті вікна" "FastAPI WebSocket"
                    sttAdapter = component "Адаптер розпізнавання" "Реалізує ІРозпізнаванняМови (Adapter)" "Python, httpx"
                }
            }
            queue = container "Черга завдань" "Завдання на передачу аудіозаписів" "Redis Streams" "Queue"
            worker = container "Обробник аудіозаписів" "Передає аудіозаписи на розпізнавання, повторює спроби після збою" "Python (фоновий процес)"
            db = container "База даних campaignforge" "19 таблиць ЛР № 4" "MySQL 8" "Database"
            audio = container "Сховище аудіозаписів" "Тимчасові файли; видаляються після створення чернетки, найпізніше за 24 години" "S3-сумісне об'єктне сховище" "Storage"
        }

        // Рівень 1 - системний контекст (без технологій)
        player -> cf "Подає заявку на участь, переглядає стан кампанії"
        gm -> cf "Фіксує чекпоінти, веде журнал, завантажує аудіозапис сесії"
        author -> cf "Публікує сценарії, переглядає статистику"
        admin -> cf "Перевіряє підписки, модерує сценарії"
        cf -> pay "Передає запит на оплату або скасування підписки"
        pay -> cf "Підтверджує результат оплати"
        cf -> stt "Передає аудіозапис сесії"
        stt -> cf "Повертає розпізнаний текст"

        // Рівень 2 - контейнери
        player -> web "Подає заявку, переглядає стан кампанії" "HTTPS"
        gm -> web "Фіксує чекпоінти, веде журнал, завантажує аудіо" "HTTPS"
        author -> web "Публікує сценарії, переглядає статистику" "HTTPS"
        admin -> web "Перевіряє підписки, модерує сценарії" "HTTPS"
        web -> api "Викликає API з токеном доступу" "JSON/HTTPS"
        web -> pay "Перенаправляє користувача на сторінку оплати" "HTTPS"
        api -> web "Надсилає новий стан і сповіщення" "WebSocket/TLS" "Async"
        api -> db "Читає й записує дані" "SQL/TCP"
        api -> pay "Створює платіж або скасовує підписку" "JSON/HTTPS"
        pay -> api "Підтверджує оплату (вебхук)" "JSON/HTTPS" "Async"
        api -> stt "Перевіряє стан сервісу" "JSON/HTTPS"
        stt -> api "Повертає розпізнаний текст (вебхук)" "JSON/HTTPS" "Async"
        api -> audio "Зберігає й видаляє аудіозапис" "S3 API/HTTPS"
        api -> queue "Ставить завдання на передачу запису" "Redis/TCP" "Async"
        worker -> queue "Отримує завдання" "Redis/TCP" "Async"
        worker -> audio "Читає аудіозапис" "S3 API/HTTPS"
        worker -> stt "Передає аудіозапис і адресу відповіді" "HTTPS"
        worker -> api "Повідомляє про невдалу передачу" "JSON/HTTP" "Async"

        // Рівень 3 - компоненти CampaignForge API
        web -> authFilter "Надсилає запити з токеном" "JSON/HTTPS"
        pay -> hookCtl "Підтверджує оплату" "JSON/HTTPS" "Async"
        stt -> hookCtl "Повертає розпізнаний текст" "JSON/HTTPS" "Async"
        worker -> hookCtl "Повідомляє про невдалу передачу" "JSON/HTTP" "Async"
        authFilter -> userCtl "Передає перевірений запит"
        authFilter -> scenarioCtl "Передає перевірений запит"
        authFilter -> campaignCtl "Передає перевірений запит"
        userCtl -> userMgr "Викликає вхід і дії з підпискою"
        scenarioCtl -> scenarioMgr "Викликає публікацію й модерацію"
        campaignCtl -> campaignMgr "Викликає дії з кампанією й журналом"
        campaignCtl -> checkpointMgr "Викликає підготовку й застосування змін"
        campaignCtl -> draftMgr "Викликає перевірку запису й передачу"
        hookCtl -> userMgr "Передає результат оплати"
        hookCtl -> draftMgr "Передає текст або помилку"
        campaignMgr -> accessSvc "Перевіряє ліміт кампаній"
        draftMgr -> accessSvc "Перевіряє Premium, враховує хвилини"
        userMgr -> payAdapter "Замовляє оплату через ІПлатіжнийСервіс"
        userMgr -> repos "Читає й зберігає користувачів і підписки"
        scenarioMgr -> repos "Читає й зберігає сценарії"
        campaignMgr -> repos "Читає й зберігає кампанії та сесії"
        checkpointMgr -> repos "Зберігає зміни, історію та знімок"
        draftMgr -> repos "Зберігає чернетку"
        accessSvc -> repos "Читає тариф, зберігає лічильник"
        checkpointMgr -> notifier "Розсилає новий стан через ІСповіщення"
        draftMgr -> notifier "Повідомляє про чернетку через ІСповіщення"
        draftMgr -> sttAdapter "Передає запис через ІРозпізнаванняМови"
        payAdapter -> pay "Створює платіж або скасовує підписку" "JSON/HTTPS"
        repos -> db "Читає й записує дані" "SQL/TCP"
        notifier -> web "Надсилає новий стан і сповіщення" "WebSocket/TLS" "Async"
        sttAdapter -> stt "Перевіряє стан сервісу" "JSON/HTTPS"
        sttAdapter -> audio "Зберігає й видаляє аудіозапис" "S3 API/HTTPS"
        sttAdapter -> queue "Ставить завдання" "Redis/TCP" "Async"

        // Розгортання
        prod = deploymentEnvironment "Production" {
            deploymentNode "Пристрій користувача" "" "ПК або смартфон, веб-браузер" {
                webInst = containerInstance web
            }
            deploymentNode "Хмарний провайдер" "" "Дата-центр у ЄС" {
                deploymentNode "Сервер застосунку" "" "Ubuntu Server 24.04 LTS, Docker Engine" {
                    proxy = infrastructureNode "Зворотний проксі" "Завершує TLS, роздає файли SPA, передає запити до API" "nginx"
                    apiInst = containerInstance api
                    queueInst = containerInstance queue
                    workerInst = containerInstance worker
                }
                deploymentNode "Сервер бази даних" "" "Ubuntu Server 24.04 LTS" {
                    deploymentNode "СКБД" "" "MySQL 8 Community Server" {
                        dbInst = containerInstance db
                    }
                }
                deploymentNode "Об'єктне сховище" "" "S3-сумісний сервіс, строк життя файлів 1 доба" {
                    audioInst = containerInstance audio
                }
            }
            webInst -> proxy "Завантажує SPA, надсилає запити, отримує сповіщення" "HTTPS і WebSocket, порт 443"
            proxy -> apiInst "Передає запити до API" "HTTP і WebSocket, порт 8000"
        }
    }

    views {
        systemContext cf "Context" "Діаграма системного контексту CampaignForge" {
            include *
            autoLayout tb
        }

        container cf "Containers" "Діаграма контейнерів CampaignForge" {
            include *
            autoLayout tb
        }

        component api "Components" "Діаграма компонентів контейнера CampaignForge API" {
            include *
            exclude relationship==web->pay
            exclude relationship==worker->queue
            exclude relationship==worker->audio
            exclude relationship==worker->stt
            autoLayout tb
        }

        dynamic cf "UC11" "Динамічна діаграма UC-11 «Сформувати чернетку журналу»" {
            gm -> web "Запитує чернетку журналу для сесії"
            web -> api "Запитує перевірку доступу до ШІ-асистента"
            api -> db "Читає підписку й тариф ведучого"
            gm -> web "Завантажує аудіозапис сесії"
            web -> api "Надсилає аудіозапис на перевірку й обробку"
            api -> stt "Перевіряє стан сервісу"
            api -> audio "Тимчасово зберігає аудіозапис"
            api -> queue "Ставить завдання на передачу запису"
            worker -> queue "Отримує завдання"
            worker -> audio "Читає аудіозапис"
            worker -> stt "Передає аудіозапис і адресу відповіді"
            stt -> api "Повертає розпізнаний текст"
            api -> db "Зберігає чернетку й лічильник хвилин"
            api -> audio "Видаляє аудіозапис"
            api -> web "Повідомляє ведучого про готову чернетку"
            autoLayout lr
        }

        deployment cf prod "Deployment" "Діаграма розгортання CampaignForge, середовище Production" {
            include *
            exclude relationship==webInst->apiInst
            exclude relationship==apiInst->webInst
            autoLayout lr
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Person" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #1168bd
            }
            element "Container" {
                background #2f7cc4
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Queue" {
                shape Pipe
            }
            element "Storage" {
                shape Folder
            }
            element "Component" {
                background #b7d6f4
                color #000000
            }
            element "Infrastructure Node" {
                background #e5e5e5
                color #000000
            }
            element "External" {
                background #707070
            }
            relationship "Relationship" {
                style solid
            }
            relationship "Async" {
                style dashed
            }
        }
    }
}

# 06. Застосунки на NAS
1. У Container Manager створи Project із `docker/jellyfin.yml`.
2. За бажанням `docker/frigate.yml` (2-3 камери) і `docker/qbittorrent.yml`.
3. Для фото достатньо Synology Photos. Immich лише за бажанням.
4. Клієнти для iPhone і Apple TV: Infuse або Swiftfin.
5. Для Frigate перед запуском створи папки `/volume1/docker/frigate/config` і `/volume1/surveillance/frigate`, візьми заготовку `docker/frigate-config.example.yml`, збережи як `config.yml` у папці конфігу й заміни всі `<…>` на дані своїх камер (пароль камери лише в менеджері паролів). Назви параметрів звір з документацією Frigate твоєї версії. Порт 5080 без логіну: не відкривай його поза домашньою мережею, у Frigate 0.14 і новіших для входу з логіном є порт 8971, він уже відкритий у `docker/frigate.yml`; користуйся ним.
6. qBittorrent до розумного дому не належить: став лише за потреби, зміни пароль WebUI при першому вході, назовні порт не відкривай.

Перевірка: `docker ps` на NAS показує запущений `jellyfin` (і `frigate` чи `qbittorrent`, якщо ставив), Jellyfin бачить фільми з `/volume1/video`, Frigate відкривається з логіном і показує твої камери.

Якщо не вийшло: покажи Claude текст помилки чи скріншот без паролів, токенів і адрес, і не переходь до наступного файлу, поки перевірка не пройде.

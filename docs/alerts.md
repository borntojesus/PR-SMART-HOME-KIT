# Сповіщення: що тебе повідомить, що щось зламалось

Усе нижче налаштовується в `setup/03-home-assistant.md` пункт 7. Тут деталі.

| Подія | Звідки сповіщення | Де налаштувати |
|---|---|---|
| Hyper Backup не вдався | DSM, push або пошта | Панель керування DSM, Сповіщення |
| Диск має помилки S.M.A.R.T. | DSM | те саме |
| Бекап HA старший за 36 годин | HA | `docker/ha-alerts.example.yaml` |
| Немає даних про бекап добу | HA | те саме |
| Світло зникло, заряд ДБЖ | HA | `docker/ha-blackout.example.yaml`, `docs/blackout.md` |

## Як підключити приклад
1. У HA відкрий File editor або Studio Code Server, створи `/config/packages/alerts.yaml` із вмісту `docker/ha-alerts.example.yaml`.
2. У `configuration.yaml` увімкни теку packages (рядок є в коментарі на початку прикладу).
3. Заміни `notify.mobile_app_YOUR_PHONE` на свій сервіс: Developer tools, Actions, пошук `notify.mobile_app`.
4. Перевір сутність часу бекапу: Developer tools, States, пошук `backup`. Якщо імʼя інше, зміни в шаблоні.
5. Перезапусти HA, а потім перевір: Developer tools, Template, значення `sensor.backup_age_hours`.

## Тест
Вимкни віртуалку HA на час більший за інтервал, який ти обрав у DSM, і переконайся, що DSM щось повідомив. Для сповіщення про старий бекап тимчасово постав у автоматизації `above: 1`, дочекайся сповіщення і поверни 36.

## Чого не перевірено
Приклади не запускались у живому HA. Назва сутності бекапу залежить від версії HA.

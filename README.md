# Розумний дім: набір для твого Claude

Готовий план: один NAS Synology DS425+ з Home Assistant у віртуалці, HomePod mini як хаб Apple Home, датчики Matter і Thread, Jellyfin, фото й записи камер на тому ж NAS. Усе зʼєднане приватною мережею Tailscale.

## Як користуватися з Claude (3 кроки)

1. Завантаж репо: на Windows кнопка Code, потім Download ZIP, розпакуй. Або `git clone`.
2. Відкрий теку в Claude Desktop чи Claude Code.
3. Встав стартовий промпт з `prompts/00-start.md`. Claude прочитає `CLAUDE.md` і піде по кроках у `setup/`.

## Що всередині

- `shopping-list.md`: мінімум і максимум, що купувати.
- `setup/`: нумеровані кроки 01-07.
- `docker/`: готові compose-файли.
- `prompts/`: промпти на кожен етап.
- `docs/agent-safety.md`: що агентові не можна ніколи.
- `docs/offline-check.md`: що працює без інтернету, квартальна перевірка.
- `docs/runbook.md`: як перевірити, що дім живий, і як відновити.
- `docs/blackout.md`: що буде, коли зникне світло, і як це перевірити.
- `docs/alerts.md`: сповіщення про бекап, диски й світло.

Ціни орієнтовні (hotline.ua, жовтень 2026), перевіряй перед покупкою.

У файлах `<AGENT_NAME>` це імʼя твого агента: заміни його на своє перед стартом.

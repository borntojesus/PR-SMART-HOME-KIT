# 05. Твій агент `<AGENT_NAME>` і MCP
1. У HA ввімкни інтеграцію Model Context Protocol Server.
2. Створи окремого користувача для агента і довгий токен, збережи в менеджері паролів.
3. Агент на Hetzner підключається до HA по Tailscale.
4. На Windows у Claude Desktop додай той самий MCP через mcp-remote з адресою HA в Tailscale.
5. У NAS окремий користувач для агента: читає фото й кіно, пише лише в папку Вхідні (SMB чи WebDAV).

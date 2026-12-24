# Smart Home Kit: overview

**What.** A free open source kit: plan, compose files and prompts that let an owner build a smart home with Claude walking through `setup/01..07` one step at a time. Core: Synology NAS with Home Assistant in a VM, HomePod mini as Apple Home hub, Tailscale, Jellyfin, optional Frigate, an agent connected to HA through the official MCP server.

**For whom.** Today it is written for a home owner with a budget (base hardware about 123 900 UAH by `shopping-list.md`, arithmetic checked in the research). The research suggests the money is elsewhere: owners with an inverter who want charge, outage schedule and boiler control (assumption: one competitor's public price list, not market size).

**State (2026-12-25).** Documentation only. No code, no tests, no CI. Repo `borntojesus/PR-SMART-HOME-KIT`, `lab.yaml` present. A runbook exists on branch `mac/offload-rel25-pr-smart-home-kit-011631`, not merged. Deep audit: `docs/audits/deep-audit-2026-12-25.md` (20 findings, 6 fixed).

**Open decision.** Research verdict "narrow": free kit as showcase, cheap entry hardware, one paid offer (remote setup for outages). Not yet reflected in the kit.

**Links.**
- Market research: `docs/research/market-2026-12-23.md`
- Audit: `docs/audits/deep-audit-2026-12-25.md`
- Roadmap: `docs/lab/roadmap.md`
- Web Lab page: unknown until the import runs.

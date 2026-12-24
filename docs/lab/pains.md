# Pains

| Pain | Who | Workaround today | How the kit solves it | Gap |
|---|---|---|---|---|
| Hours without power, cannot see battery or schedule | B | Phone apps of the inverter, manual boiler switching | Nothing yet. Research proposes a blackout scenario | Entire scenario missing (roadmap step 3) |
| NAS or HA VM dies on power cut, does not come back | B, C | Owner restarts by hand (assumption) | Only "backup power if you have it" in `setup/01-nas.md:4` | UPS, NUT, VM autostart (audit F4) |
| Setting up Home Assistant takes evenings | A, B, C | Paid remote setup, forums, YouTube | Claude walks step by step with prompts | Steps are 4 to 6 lines each; configs for Frigate missing (F12) |
| Cannot trust an agent with the house | C | Do not connect it | Separate HA user, MCP over Tailscale, Ajax read-only | Non-admin and entity limits only just added; ACLs missing (F5, F7) |
| Lost data after a failure | all | Single disk, no offsite | Mirror, nightly HA backup, offsite Hyper Backup, quarterly restore | Key storage, alerts (F10, F11) |
| High entry cost | B | Cheaper hubs, no NAS | Not solved: base ~123 900 UAH | Cheap tier (HA Green or old mini PC) is a research recommendation, not written |
| Apple ecosystem only | C | Android users skip | Not solved | Assumption: Android owners are a large share; unmeasured |

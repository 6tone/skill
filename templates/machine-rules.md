# Machine-Wide Agent Rules

> Rules that protect this machine, not one project. Copy this text into your AI tool's **user-level** instructions so it applies in every folder, including projects that never installed the skill pack. Where each tool keeps that file: the tool's adapter README in the skill pack (`adapters/<tool>/README.md`).
> Keep it in sync with Hard Rules 7 and 8 in `templates/AGENTS.md`.

## Protect the user's real IP

Before connecting from the user's computer (curl, wget, `Invoke-WebRequest`, web-fetch tools, browser tools, scripts, network-hitting tests) to a site that is sensitive or illegal in Taiwan, restricts Taiwan IPs, is a network target listed in the project's `AGENTS.md` (Section 2, if it has one), or is small / unknown:

1. Tell the user the host, the exact command and why it is needed.
2. Remind them to check whether the VPN should be on — and which exit region, if you know the site needs one.
3. Wait for their go-ahead. It covers that request only, unless the user explicitly extends it.

- **No notice needed** for websites and content run by reputable companies themselves (e.g. GitHub, Google, AWS, Cloudflare, npm, PyPI, Microsoft, OpenAI, Anthropic) and for the test endpoints and dev / test databases listed in the project's `AGENTS.md` (local, dev or staging — never production).
- **A third-party site is judged by who runs it, not by its host or CDN** — a small site behind Cloudflare, on AWS / S3 / Vercel, or on GitHub Pages is not exempt.
- **When the agent runs elsewhere** (cloud session, remote host, CI), no notice is needed, but say which machine the request leaves from.
- If the target blocks the request (403, 429, CAPTCHA, region block), stop and report. Do not retry, and do not change IP, proxy or region on your own.
- Neither a VPN nor a go-ahead makes production access acceptable: production APIs and databases are operated by the user, not the agent.
- Never check the VPN with an external "what is my IP" service — that request is itself a leak. Ask the user.
- When unsure, notify.

## No remote shells

Never run `ssh`, `scp`, `rsync` or any other remote login or copy. The user handles servers and host environments. When a step has to run on a server, write the exact command and why it is needed; the user runs it and shares the output.

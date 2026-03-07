# NoxOS — Public Landing Page

The official public-facing website for [NoxOS](https://github.com/Nox-OS), a self-hosted personal cloud platform forked and adapted from [CasaOS](https://github.com/IceWhaleTech/CasaOS).

---

## About NoxOS

NoxOS is an open-source, self-hosted personal cloud OS designed for privacy, simplicity, and community-driven development. It runs on your own hardware — no subscriptions, no third-party cloud, no tracking.

It is built on top of CasaOS with renamed components, an updated UI, and NoxOS-specific improvements aligned with a clean, modular microservice architecture.

### Core Repositories

| Repository | Description |
|---|---|
| [NoxOS-Core](https://github.com/Nox-OS/NoxOS-Core) | Main platform and system integration |
| [NoxOS-UI](https://github.com/Nox-OS/NoxOS-UI) | Web interface for managing apps and system features |
| [NoxOS-AppManagement](https://github.com/Nox-OS/NoxOS-AppManagement) | App lifecycle management (install, start, stop, update) |
| [NoxOS-AppStore](https://github.com/Nox-OS/NoxOS-AppStore) | App store definitions and catalog |
| [NoxOS-Gateway](https://github.com/Nox-OS/NoxOS-Gateway) | API gateway and service routing |
| [NoxOS-UserService](https://github.com/Nox-OS/NoxOS-UserService) | User authentication and profile services |
| [NoxOS-MessageBus](https://github.com/Nox-OS/NoxOS-MessageBus) | Event and action messaging across services |
| [NoxOS-LocalStorage](https://github.com/Nox-OS/NoxOS-LocalStorage) | Storage and disk management services |
| [NoxOS-CLI](https://github.com/Nox-OS/NoxOS-CLI) | CLI tooling for development, testing, and diagnostics |

---

## About This Page

This repository contains the static landing page for NoxOS. It is a pure HTML/CSS/JS site with no build tools or dependencies required.

### Pages & Sections

- **Hero** — Logo, tagline, and call-to-action buttons
- **Features** — Overview of what NoxOS offers (self-hosting, app management, multi-user, API, storage, modern UI)
- **Repositories** — Cards linking to each core NoxOS GitHub repository
- **Install** — Step-by-step installation guide with a copyable install command
- **Community** — Links to the GitHub organization and issue tracker
- **Footer** — Attribution and quick links

### File Structure

```
public-page/
├── index.html   # Page markup and content
├── style.css    # Dark theme styles with blue/purple glow aesthetic
├── script.js    # Mobile nav, copy-to-clipboard, scroll-reveal animations
└── README.md    # This file
```

### Running Locally

No build step needed. Just open `index.html` in a browser, or serve it with any static file server:

```bash
npx serve .
# or
python3 -m http.server 8080
```

> The logo is referenced from `../.github/profile/logo/noxos-logo.PNG`. If serving this page outside of the NexOS monorepo, copy the logo into `public-page/` and update the `src` paths in `index.html` accordingly.

---

## Contributing

Issues and pull requests are welcome. For NoxOS platform issues, open them in the relevant service repository.

- Organization: [github.com/Nox-OS](https://github.com/Nox-OS)

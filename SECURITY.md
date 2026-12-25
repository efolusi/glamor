# Security policy

## Supported versions

| Version | Supported |
|---|---|
| `main` | Yes. Fixes land here first |
| The newest tag ([releases](https://github.com/efolusi/glamor/tags)) | Yes, for security fixes |
| Older tags | No. Move to the newest tag |

## Reporting a vulnerability

Glamor is a Swift package of tokens and SwiftUI sources, plus HTML preview cards. Apps take it with Swift Package Manager from a tag. It has no hosted backend, no telemetry, and collects no data. Issues still matter: XSS in a preview card that loads CDN scripts, a malicious asset, or a tampered tag or release pipeline.

Report privately via [GitHub private vulnerability reporting](https://github.com/efolusi/glamor/security/advisories/new). If you cannot use GitHub, write to **security@efolusi.com**. Do not open a public issue. Include the file, a reproduction, and impact. We read every report and answer as soon as we can.

## Scope

- `components/`, `assets/`, `tokens.json`
- `Sources/Glamor/`
- `scripts/design-preview.py` (loads React from jsDelivr)
- The tags, the CI workflow (`.github/workflows/checks.yml`) and the release gate (`scripts/release-gate.sh`)

Out of scope: consuming apps, browsers, OS frameworks, or the CDN hosts themselves.

## Repo hygiene

- Do not commit secrets, private keys, or `.env` files.
- Prefer pinned versions (and SRI when practical) for third-party scripts in previews.
- Treat `tokens.json` and token exports as supply-chain surface: a bad edit rethemes every consumer.

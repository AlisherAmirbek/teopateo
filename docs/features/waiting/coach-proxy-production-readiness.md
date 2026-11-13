# Coach Proxy Production Readiness

## Goal

Make the coach backend safe to expose publicly, resistant to cost-draining abuse, and operationally reliable — it is the single dependency behind the headline craving-support feature.

## Background

The coach proxy is a small Python service that keeps the OpenRouter API key off-device and exposes `/v1/coach/reply`. It currently runs as a single-process `ThreadingHTTPServer`, guarded only by a static bearer token shipped inside the app.

## Abuse and Cost Protection

- The shipped bearer token is not a real secret; anyone who extracts it from the app can call the proxy and spend the OpenRouter budget. The proxy README already acknowledges this.
- Wire up App Attest: the `appattest-environment` entitlement is present but `DCAppAttestService` is never called in the client. Attest on the device, verify on the proxy, and reject unattested callers in production.
- Add per-install identity or tokens so an individual abuser can be revoked without rotating one shared secret.
- Set OpenRouter spend caps and budget alerts as a hard backstop regardless of auth.
- Keep and tighten the existing per-IP rate limiting.

## Operational Hardening

- Serve behind a real domain with a managed TLS certificate instead of a raw IP via sslip.io.
- Run under a process supervisor with restart-on-crash (a systemd unit exists) and health checks against `/health`.
- Add structured request logging and alerting on uptime, 5xx, and upstream failures.
- Treat the single VPS as a single point of failure; write a recovery runbook and consider redundancy.

## Secret Management

- Keep `OPENROUTER_API_KEY` only on the server, rotate it on a schedule, and ensure it is never committed or baked into the app.

## Acceptance Criteria

- Production callers must pass App Attest (or equivalent) verification.
- OpenRouter spend caps and alerts are configured.
- The proxy is reachable over a real domain with valid TLS and auto-restart.
- Logging and alerting surface outages and abuse.

## Related

- `privacy-policy-and-data-disclosure` — what coach data is transmitted.
- `in-app-safety-and-medical-disclaimers` — safety of the AI output itself.

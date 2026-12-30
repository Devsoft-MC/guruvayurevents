# ADR 0001: Foundation platform and single-VPS deployment

- **Status:** Accepted
- **Date:** 2026-12-22

## Decision

The application targets .NET 10 LTS and uses a modular-monolith architecture with
separate web and API processes. PostgreSQL is the single transactional database.

Production runs on the confirmed Ubuntu Contabo VPS with Docker Compose. The host
Nginx installation terminates TLS and proxies only to application ports bound on
the loopback interface. PostgreSQL is reachable only on the internal Docker
network. Uploaded media and production backups must be stored off-server.

## Initial deployment topology

| Component | Runtime | Exposure |
|---|---|---|
| Web | ASP.NET Core Blazor Web App | `127.0.0.1:4100` through Nginx |
| API | ASP.NET Core API | `127.0.0.1:4101` through `/api` |
| Database | PostgreSQL 18 | Internal Docker network only |
| Reverse proxy | Host Nginx | Public ports 80 and 443 |

## Consequences

- Docker Compose is sufficient for this single-host deployment; Kubernetes is not
  introduced.
- Deployments are reproducible between development, CI and production.
- The database volume is persistent but is not a backup. An off-server backup and
  restore procedure is required before production launch.
- VPS capacity and existing host services must be audited before the first deploy.


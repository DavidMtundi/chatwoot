# Deploying to Dokploy

`docker-compose.dokploy.yaml` runs the web app, background worker, Postgres and Redis. It builds the app from this repository with `docker/Dockerfile`.

## Server

Use at least 4 GB of RAM (8 GB is more comfortable, because the image is compiled on the server) and 40 GB of disk. Ports 80 and 443 must be open. Point a DNS `A` record for your domain at the server before you add the domain in Dokploy, so the HTTPS certificate can be issued.

## Setup

1. In Dokploy, create a project and add a service of type **Compose** (not Application).
2. Connect this repository, choose the branch, and set **Compose Path** to `./docker-compose.dokploy.yaml`.
3. Paste `.env.dokploy.example` into the **Environment** tab. Fill in every empty value; generate each secret separately with `openssl rand -hex 32`.
4. In the **Domains** tab, add your domain for service `rails`, container port `3000`, with HTTPS enabled.
5. Deploy. The first build is the slowest because it compiles all Ruby gems.
6. Open the domain straight away and create the administrator. Until you do, **anyone who opens the address can claim it**.

Each deploy migrates the database before the web server starts. The worker starts once the web server is healthy.

## Backups

Conversations are in the `postgres_data` volume and attachments in `storage_data`. Schedule a dump of the database from the server:

```bash
docker exec "$(docker ps -qf label=com.docker.compose.service=postgres -f label=com.docker.compose.project=<app-name>)" pg_dump -U chatwoot -Fc chatwoot_production > chatwoot.dump
```

`<app-name>` is the service's app name in Dokploy. Back up `storage_data` with Dokploy's Volume Backups, and store the Environment values separately: a database backup is not fully usable without the encryption keys.

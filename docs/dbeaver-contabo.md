# Connect DBeaver to PostgreSQL on Contabo

These settings are for the Guruvayur Events PostgreSQL database. The project’s Docker Compose configuration keeps PostgreSQL on an internal network. Use DBeaver’s SSH tunnel to reach the running database container through Contabo. The VPS address and SSH settings below come from the project’s `.env`. The live deployment and credentials have yet to be verified.

## 1. Find the PostgreSQL container address

From your Mac, sign in to Contabo using your existing SSH credentials.

```sh
ssh -p 22 root@169.58.72.123
```

On the VPS, list the running database container.

```sh
docker ps --filter label=com.docker.compose.project=guruvayurevents \
  --filter label=com.docker.compose.service=database
```

Replace `CONTAINER_ID` with the ID shown above and copy the IPv4 address printed by this command.

```sh
docker inspect --format '{{range .NetworkSettings.Networks}}{{println .IPAddress}}{{end}}' CONTAINER_ID
```

If the list is empty, confirm that the Guruvayur Events database is deployed and running on Contabo. Look up the container IP again if the container is recreated and the connection stops working. [Docker internal networking](https://docs.docker.com/reference/cli/docker/network/create/#network-internal-mode).

## 2. Enter the DBeaver settings

Create a **PostgreSQL** connection in **Host** mode and fill in the **Main** tab. The database name and username shown are Compose defaults. Use the deployed values if they differ.

| Main field | Value |
| --- | --- |
| Host | PostgreSQL container IPv4 from step 1 |
| Port | `5432` |
| Database | `guruvayurevents` (`POSTGRES_DB`) |
| Username | `guruvayurevents` (`POSTGRES_USER`) |
| Password | The deployed PostgreSQL password (`POSTGRES_PASSWORD`) from the production deployment environment or secret store |

In **SSH**, enable **Use SSH Tunnel**.

| SSH field | Value |
| --- | --- |
| Host/IP | `169.58.72.123` |
| Port | `22` |
| User name | `root` |
| Authentication | Select **Public Key** and choose your existing Contabo SSH private key, or select the authentication method you already use for that VPS |

Use **Test tunnel configuration** to check SSH, then **Test Connection** to check PostgreSQL. When prompted to trust the SSH host, verify its fingerprint against a trusted record. [DBeaver SSH configuration](https://dbeaver.com/docs/dbeaver/SSH-Configuration/), [DBeaver PostgreSQL settings](https://dbeaver.com/docs/dbeaver/Database-driver-PostgreSQL/).

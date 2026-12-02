# Run DII Digital Library from your laptop (same Wi-Fi)

This setup runs the Flutter website, FastAPI backend, and PostgreSQL in Docker on your laptop. Other devices on the same trusted Wi-Fi can open the laptop's LAN URL. The laptop must remain powered on, awake, and connected.

## Requirements

- Linux laptop (the supplied scripts use Bash), Docker Engine, and Docker Compose v2.
- Flutter SDK available on the laptop to build the web frontend.
- The project folder and `backend/.env` configured.

## First-time setup

1. Install Docker Engine + Compose plugin and Flutter on the laptop.
2. In `backend/.env`, set a unique long `JWT_SECRET` (at least 32 random bytes). Keep API keys private. Do not use the example `change-me` secret.
3. Run `./deployment-lan/start-lan-server.sh` from the project root.
4. On first run the script creates `.env.lan` with a generated PostgreSQL password. It binds the website to port 5050 and API to port 8004.
5. Open the printed `http://LAPTOP-LAN-IP:5050` address on the laptop and another device on the same Wi-Fi.
6. Allow inbound TCP ports 5050 and 8004 through the laptop firewall only on the private/trusted network profile.

## Start and stop

- Start/build: `./deployment-lan/start-lan-server.sh`
- Stop services without deleting data: `./deployment-lan/stop-lan-server.sh`
- Database backup: `./deployment-lan/backup-database.sh`
- View logs: `docker compose --env-file .env.lan -f docker-compose.lan.yml logs -f`

PostgreSQL data is stored in the persistent Docker volume `dii_lan_pgdata`. `docker compose down` does not delete it. Never use `docker compose down -v` unless you intentionally want to erase the database.

## Important: preserve the current live database

The Docker deployment creates a separate PostgreSQL database on first run. It does not automatically copy the existing development database or its books/users. Before switching your teacher demonstration to the Docker URL, export the existing database and import it into the Docker database. Use the existing database connection details from your private backend `.env`; do not share that file or its passwords. On a machine with PostgreSQL client tools, use `pg_dump` to create a custom-format backup of the current `dii_library` database, then restore it into the `dii_lan_db` container after its first start. Check the restored book, user, roster and borrowing counts before using the new URL. Keep the original database untouched until those checks pass.

## Network and security limits

- This is a LAN demonstration server, not a public internet hosting service. Do not port-forward 5050/8004 on your router or expose it directly to the internet.
- Anyone on the same network who can reach the URL can load the sign-in page; authenticated roles and permissions still apply inside the app.
- Keep `.env`, `.env.lan`, database backups and API keys private. Do not send them to teachers or commit them to Git.
- Use a trusted Wi-Fi network. For access outside campus/home Wi-Fi, use a properly configured VPN or deploy to a secured cloud/VPS with HTTPS, firewalling and backups.
- Laptop sleep, shutdown, Wi-Fi changes or firewall rules can interrupt access. The LAN IP may change; rerun setup and update `DII_CORS_ORIGINS` in `.env.lan` if it does.

## Ports

| Service | Laptop port | Purpose |
|---|---:|---|
| Flutter web | 5050 | Student/staff website |
| FastAPI | 8004 | Application API |
| PostgreSQL | Not published | Private Docker network only |

The existing `docker-compose.yml` is not changed; this laptop/LAN setup uses `docker-compose.lan.yml`.

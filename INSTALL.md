# CryptoForensics 1.2.0 installation guide

Docker sets up the local demo on Windows, macOS or Linux. The first build needs internet access. You can explore the fictional cases without a Bitcoin provider or API key.

**Use fictional data only.** The demo lets anyone with access choose an administrator role. Keep it on your computer. Never enter real customer records, confidential evidence, wallet recovery phrases or private keys.

## 1. Install Docker

- **Windows** — Install [Docker Desktop for Windows](https://docs.docker.com/desktop/setup/install/windows-install/). Use Linux containers. Enable WSL 2 if prompted, restart if requested, and open Docker Desktop.
- **macOS** — Install [Docker Desktop for Mac](https://docs.docker.com/desktop/setup/install/mac-install/) for your processor and open it.
- **Linux** — Install [Docker Engine](https://docs.docker.com/engine/install/) and the [Docker Compose plugin](https://docs.docker.com/compose/install/linux/). Start the Docker service.

Wait for the Docker engine to start. Open PowerShell on Windows or Terminal on macOS or Linux. Run these commands one at a time.

```sh
docker version
docker compose version
```

The first command should show both Client and Server. The second should print a Compose version.

## 2. Extract the application

Download **CryptoForensics-1.2.0-All-in-One.zip** and extract it into a new folder. On Windows, right-click the ZIP and choose **Extract All**. On macOS, double-click it. On Linux, use your archive manager.

Open the extracted **CryptoForensics** folder. Run the remaining commands in the folder that contains **compose.yaml**, **Dockerfile** and this guide.

- **Windows** — In that folder, type `powershell` in the File Explorer address bar and press Enter.
- **macOS or Linux** — Type `cd` and a space in Terminal, drag in the folder, then press Enter.

## 3. Start the app

```sh
docker compose up --build -d
docker compose ps -a
```

Allow several minutes for the first build. The `setup` service prepares the database and loads three fictional cases. **Exited (0)** means setup succeeded. The `web`, `worker`, `maintenance`, `postgres` and `redis` services should stay running.

## 4. Open the dashboard

Visit [http://localhost:3000/](http://localhost:3000/) on the same computer. A fresh demo session opens the administrator dashboard. For manual sign-in, visit [http://localhost:3000/login](http://localhost:3000/login).

| Demo role | Email | Password |
| --- | --- | --- |
| Administrator | `administrator@demo.test` | `ForensicsDemo!26` |
| Reviewer | `reviewer@demo.test` | `ForensicsDemo!26` |

To switch roles, sign out, choose a **Demo role** and select **Enter demo workspace**.

## 5. Verify the installation

1. Open [http://localhost:3000/health](http://localhost:3000/health). Expect version `1.2.0` and status `ok`.
2. Open [http://localhost:3000/ready](http://localhost:3000/ready). Status `ready` confirms the app can reach PostgreSQL and Redis.
3. Open **Cases → Blackridge Logistics → Fund tracing**. Choose **Trace funds → Start trace**. Wait for **Completed**, then open **View paths**. This tests the background worker too.
4. To try account review, go to **Attribution → Add training record** and choose the **8.25 BTC** output. Sign out, enter as **Reviewer**, return to that case and open **Attribution → Inspect record → View account details**. All identities in this exercise are fictional.

## Stop and restart

Run these commands from the same folder. Stopping the services preserves the Docker volumes.

| Task | Command |
| --- | --- |
| Stop the app | `docker compose stop` |
| Start it again | `docker compose up -d` |
| Check all services | `docker compose ps -a` |
| Read the last 80 log lines per service | `docker compose logs --tail=80 setup web worker` |

**Avoid `docker compose down -v`.** The volume-removal flag can delete your local database, queue and evidence.

## Troubleshooting

| Symptom | What to do |
| --- | --- |
| Docker command missing | Install Docker, reopen your terminal and repeat step 1. |
| Cannot connect to Docker | Start Docker Desktop or the Docker service. Wait until `docker version` shows the Server section. |
| No configuration file found | Open the extracted folder containing `compose.yaml` and repeat step 3. |
| Port 3000 is already allocated | In `compose.yaml`, change `127.0.0.1:3000:3000` to `127.0.0.1:3001:3000`. Run `docker compose up -d` and visit [http://localhost:3001/](http://localhost:3001/). Use port 3001 for the checks too. |
| Setup exits with a nonzero code | Run `docker compose logs --tail=80 setup postgres redis`. Resolve the reported error and repeat step 3. |
| Dashboard opens but traces stay queued | Check `/ready`, then run `docker compose logs --tail=80 worker redis`. If a service stopped, run `docker compose up -d`. |

## Private deployment

The supplied Compose file runs a local demo. A private installation for real investigations requires separate infrastructure, individual accounts and access controls. See `SECURITY.md` and `docs/ACCOUNT_EVIDENCE.md` in the ZIP. Real account matching requires an authorized institution to supply a compatible signed record. The application has no live customer directory.

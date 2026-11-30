# ai-sandbox-container

Claude Code als Remote-Control-Server in einem abgeschotteten Docker-Container (Windows 11, Docker Desktop).

```
claude.ai / Laptop  <-->  api.anthropic.com  <--  proxy (Allowlist)  <--  claude
                                                  Netz "egress"           Netz "sandbox" (intern)
```

- `claude` hat keine Route nach außen, nur den Weg über `proxy`.
- Keine veröffentlichten Ports, keine Ordner vom Windows-Rechner.
- Root-Dateisystem schreibgeschützt, keine Capabilities, Benutzer ohne root.
- Von außen kommt nur `secrets/git_token.txt` hinein (schreibgeschützt).

## Einrichtung

Voraussetzungen: Docker Desktop mit Engine 28 oder neuer, claude.ai-Abo.

**1. GitHub-Token** anlegen (Settings > Developer settings > Fine-grained tokens):
nur die benötigten Repos, Berechtigung **Contents: Read-only**, mit Ablaufdatum.

**2. Token ablegen und bauen** (PowerShell, in diesem Ordner):

```powershell
mkdir secrets
Set-Content -NoNewline secrets\git_token.txt (Read-Host "GitHub-Token")
docker compose build
```

**3. Bei Claude anmelden** (URL im Browser öffnen, Code einfügen):

```powershell
docker compose run --rm claude claude auth login
```

**4. Einmalige Rückfragen bestätigen** (Verzeichnis vertrauen, Remote Control aktivieren),
sobald "Connected" erscheint mit Ctrl+C beenden:

```powershell
docker compose run --rm claude claude remote-control --name winbox
```

**5. Starten:**

```powershell
docker compose up -d
docker compose logs -f claude
```

## Benutzen

- Browser oder Handy: claude.ai/code, Session `winbox`.
- Aus einer Laptop-Session: `/remote-control`, dann `/list-agents`, dann z. B.
  "Bitte winbox, `https://github.com/ORG/REPO` zu klonen, die Tests auszuführen und das Ergebnis zu melden."
- Nachrichten **von** winbox an andere Sessions musst du in der winbox-Session bestätigen
  (`isolatePeerMachines`).
- Nur per HTTPS klonen. Pushen geht mit dem Read-only-Token nicht; Änderungen kommen als Diff
  zurück oder per `docker compose cp claude:/home/dev/work/REPO .`

## Pflege

| Was | Wie |
|---|---|
| Login-Ablauf prüfen | `docker compose exec claude claude auth status --text` |
| Neu anmelden | Schritt 3, danach `docker compose restart claude` |
| Blockierte Ziele sehen | `docker compose logs proxy \| Select-String DENIED` |
| Ziel freigeben | `proxy/allowlist.txt` ändern, `docker compose up -d --build proxy` |
| Claude aktualisieren | Version und Prüfsumme in `claude/Dockerfile` ändern, `docker compose up -d --build` |
| Alles löschen (inkl. Login) | `docker compose down -v` |

Paketquellen sind absichtlich nicht freigegeben. Beispiele für die Allowlist:
`registry.npmjs.org`, `pypi.org` und `files.pythonhosted.org`, `repo.maven.apache.org`.
Compiler und Laufzeiten gehören ins `claude/Dockerfile`, zur Laufzeit lässt sich nichts
systemweit installieren.

Das Heimverzeichnis ist schreibgeschützt. Schreiben können Tools nur nach `/home/dev/work`,
`/home/dev/.cache` (im RAM, nach Neustart leer), `/home/dev/.claude` und `/tmp`. Manche
Paketmanager brauchen deshalb eine Variable wie `npm_config_cache=/home/dev/.cache/npm`.

## Windows-Host

- Standby im Netzbetrieb abschalten.
- Docker Desktop: "Start Docker Desktop when you sign in". Nach einem Neustart musst du angemeldet sein.
- Mehr RAM mit WSL2-Backend: `%UserProfile%\.wslconfig`, Abschnitt `[wsl2]`, `memory=...`,
  danach `wsl --shutdown`.

## Restrisiken

- Claude und alles, was Claude ausführt, kann den Git-Token und den Claude-Login lesen.
- Erlaubte Ziele taugen auch zum Datenabfluss: Mit einem fremden Token ließe sich z. B. nach
  `github.com` pushen. Dein Read-only-Token verhindert das nicht.
- Der Proxy prüft nur den Hostnamen, nicht den Inhalt.
- Container teilen sich den Kernel der Docker-VM. Das ist keine VM-Grenze je Container.
- Transkripte der Remote-Control-Session liegen auf Anthropic-Servern.

## Teststand

Mit Podman unter Linux geprüft (30.11.2026): Images bauen, Allowlist, kein direkter Netzzugang,
Schreibschutz, Git-Zugangsdaten (Dummy-Token).

Noch **nicht** geprüft: Docker Desktop unter Windows, `compose.yaml` als Ganzes, Anmeldung und
eine echte Remote-Control-Verbindung.

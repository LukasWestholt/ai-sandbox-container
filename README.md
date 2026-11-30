# ai-sandbox-container

Claude Code als per Remote Control erreichbare Session auf einem Windows-11-Rechner, abgeschottet
mit [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`).

```
claude.ai / Laptop  <-->  api.anthropic.com  <--  sbx-Proxy auf dem Host  <--  Mini-VM mit Claude
                                                  (Netzregeln, Secrets)
```

- Jede Sandbox ist eine eigene VM mit eigenem Kernel.
- Kein Ordner vom Windows-Rechner wird eingebunden.
- GitHub-Token und Claude-Login bleiben auf dem Host. Der Proxy setzt sie in Anfragen ein.
- Ausgehend ist alles gesperrt, was keine Regel erlaubt.

> **Noch nicht auf Windows getestet.** Siehe [Teststand](#teststand).

## Einrichtung

Voraussetzungen: Windows 11 (x86-64), Docker-Konto, claude.ai-Abo. Docker Desktop ist nicht nötig.

**1. Einmalig, PowerShell als Administrator** (danach ggf. neu starten):

```powershell
Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -All
```

**2. `sbx` installieren** (neues, normales Terminal danach öffnen):

```powershell
winget install -h Docker.sbx
sbx login
```

**3. GitHub-Token** anlegen (Settings > Developer settings > Fine-grained tokens):
nur die benötigten Repos, Berechtigung **Contents: Read-only**, mit Ablaufdatum.

**4. Sandbox einrichten** (in diesem Ordner):

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Memory 24g
```

`-Memory` und `-Cpus` sind optional. Ohne Angabe gibt es alle CPUs und die Hälfte des RAM,
höchstens 32 GB. `-Name` ändert den Namen (Standard `winbox`).

**5. Starten und anmelden:**

```powershell
sbx run --name winbox -- --remote-control winbox
```

In der Session `/login` ausführen. Falls Remote Control danach nicht aktiv ist: `/remote-control`.

**6. Optional, nach erfolgreichem Login:** verhindern, dass die Sandbox Links im Windows-Browser
öffnet (gilt für alle Sandboxes):

```powershell
sbx settings set browser.enabled false
```

## Benutzen

- Browser oder Handy: claude.ai/code, Session `winbox`.
- Aus einer Laptop-Session: `/remote-control`, dann `/list-agents`, dann z. B.
  "Bitte winbox, `https://github.com/ORG/REPO` zu klonen, die Tests auszuführen und das Ergebnis zu melden."
- Nur per HTTPS klonen. Pushen geht mit dem Read-only-Token nicht; Ergebnisse kommen als Diff
  zurück oder per `sbx cp winbox:/home/agent/workspace/REPO .`
- Das Terminal mit `sbx run` offen lassen und den Windows-Standby abschalten.

Claude läuft in der Sandbox **ohne Rückfragen** (`--dangerously-skip-permissions`, Vorgabe von
`sbx`). Nachrichten von einer Session mit Rückfragen musst du deshalb voraussichtlich in winbox
bestätigen.

**Auf dem Laptop:** die Session nicht ohne Rückfragen laufen lassen und in
`~/.claude/settings.json` `"isolatePeerMachines": true` setzen. winbox kann dir Nachrichten schicken.

## Pflege

| Was | Wie |
|---|---|
| Aktive Regeln | `sbx policy ls winbox --wide` |
| Blockierte Ziele | `sbx policy log winbox` |
| Ziel freigeben | `HOST:443` in `allowlist.txt` ergänzen, `setup.ps1` erneut ausführen |
| Freigabe zurücknehmen | `sbx policy rm network --sandbox winbox --resource HOST:443` |
| SSH-Sperre prüfen | `sbx exec winbox ssh-add -l` darf keine Keys anzeigen |
| Token ersetzen | `sbx secret set github --sandbox winbox -f` |
| Anhalten | `sbx stop winbox` |
| Alles löschen | `sbx rm winbox`, `sbx secret rm github --sandbox winbox` |

Fragt `sbx` nach der Freigabe eines unbekannten Ziels, gib nur frei, was du erwartest.

In der Sandbox hat Claude `sudo` und einen eigenen Docker-Daemon. Installierte Pakete bleiben bis
`sbx rm` erhalten. Paketquellen wie `registry.npmjs.org:443`, `pypi.org:443` und
`files.pythonhosted.org:443` oder `repo.maven.apache.org:443` musst du dafür freigeben.

Immer mit Port eintragen: Ein Hostname ohne Port erlaubt
[jeden Port](https://docs.docker.com/ai/governance/reference/network-rules/#hostname-patterns),
also auch SSH. Zusammen mit einem weitergereichten SSH-Agent ließe sich so am Read-only-Token vorbei
pushen. `setup.ps1` schaltet die Weiterleitung deshalb zusätzlich ab; lass sie aus.

## Restrisiken

- Die Claude-Vorlage von `sbx` bringt **eigene Netzregeln** mit, die zusätzlich zu `allowlist.txt`
  gelten. Prüfe die tatsächlich erlaubten Ziele mit `sbx policy ls winbox --wide`.
- Claude kann Token und Login nicht lesen, aber **benutzen**, solange die Sandbox läuft.
- Erlaubte Ziele taugen auch zum Datenabfluss.
- Einstellungen innerhalb der Sandbox sind keine Grenze, denn Claude hat dort `sudo`. Wirksam ist
  nur, was auf dem Host durchgesetzt wird.
- Transkripte der Remote-Control-Session liegen auf Anthropic-Servern.
- `sbx` ändert sich schnell. Remote Control war dort schon einmal
  [nach einem Update defekt](https://github.com/docker/sbx-releases/issues/664).

## Bekannte Probleme

- Reiner Servermodus (`claude remote-control`): die
  [Behebung](https://github.com/docker/sbx-releases/issues/483) ist weniger klar bestätigt, daher
  hier die interaktive Variante.
- [Session-MCP liefert 403](https://github.com/docker/sbx-releases/issues/917) (Stand 30.11.2026 offen).

## Teststand

Stand 30.11.2026: Die Befehle stammen aus der Dokumentation von Docker. `setup.ps1` wurde nur mit
PowerShell 7 unter Linux und einer Attrappe statt `sbx` durchgespielt.

**Nicht** geprüft: echtes `sbx`, Windows PowerShell 5.1, Anmeldung, GitHub-Token, Netzregeln,
Remote Control und Nachrichten zwischen Sessions.

## Frühere Variante

Der selbstgebaute Aufbau mit Docker Compose und Squid-Proxy steht im Commit `2fa69e2`.

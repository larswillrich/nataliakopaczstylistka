# Natalia Kopacz – Personal Men's Stylist (Website)

Einseitige, statische Website für das Angebot **Personal Men's Styling** von Natalia Kopacz in Warschau (Stationär und Online). Die Seite ist zweisprachig (**Polnisch** als Standard, **Russisch** über den Umschalter) und wird als schlankes Docker-Image mit nginx ausgeliefert.

## Funktionen

- **Hero-Bereich** mit Kernbotschaft und Call-to-Action
- **Über mich** mit Arbeitsfotos und Werdegang
- **Leistungen** als vier aufklappbare Karten (Basis-Shopping, Express-Shopping, Garderobenreview, Event-Styling), jeweils mit Ablauf in drei Schritten
- **Galerie „Vorher / Nachher“** mit Vergleichs-Schieberegler, Bildwechsel per Miniaturen und Umschalter zwischen zwei Cases
- **Stimmen** (Kundenzitate), **Warum mich** (fünf Leitprinzipien) und **FAQ**
- **Kontakt** über WhatsApp, Instagram und E-Mail
- **Responsive Layout** mit mobiler Navigation, dezenten Einblend-Animationen und Sprachumschalter PL / RU
- Lazy Loading der Bilder, Sicherheits-Header und Content-Security-Policy im Webserver

## Tech-Stack

| Bereich | Technik |
| --- | --- |
| Frontend | Statisches HTML5, CSS und Vanilla JavaScript (keine Build-Tools, keine Frameworks) |
| Schriften | Google Fonts (Cormorant Garamond, Italiana, Inter) |
| Webserver | nginx 1.27 (Alpine) |
| Container | Docker, Multi-Plattform-Build (`linux/amd64`, `linux/arm64`) |
| Hosting | Docker Compose mit Traefik als Reverse Proxy (inkl. TLS) auf einem Hostinger-VPS |
| CI/CD | GitHub Actions, Images werden nach GitHub Container Registry (GHCR) gepusht |

## Projektstruktur

```
.
├── website/                     # Die eigentliche Seite
│   ├── index.html               # Startseite (Polnisch als Standard, Fallback-Texte)
│   ├── natalia-kopacz.html      # Ältere gespeicherte Kopie der Startseite (wird mit ausgeliefert)
│   └── assets/
│       ├── i18n.js              # Übersetzungen PL / RU und Sprachumschaltung
│       ├── logo.png
│       ├── css2                 # Lokal gespeicherte Google-Fonts-Definition
│       └── *.jpg                # Fotos (Galerie, Porträts)
├── nginx.conf                   # nginx-Konfiguration (Caching, Gzip, Sicherheits-Header)
├── nginx/security-headers.conf  # Gemeinsame Sicherheits-Header inkl. Content-Security-Policy
├── Dockerfile                   # Image: nginx + statische Dateien
├── docker-compose.yml           # Betrieb auf dem Server mit Traefik-Routing
├── .github/workflows/
│   └── docker-publish.yml       # Build und Push des Images nach GHCR
├── .dockerignore / .gitignore
└── 3_Leistungen/ … 6_Kontakt/   # Quellmaterial (Texte, Originalfotos und -videos), nicht Teil des Images
```

Die Ordner `3_Leistungen` bis `6_Kontakt` enthalten Entwurfstexte, Rohmaterial und Originalaufnahmen. Sie sind über `.dockerignore` vom Image ausgeschlossen. `website.zip` und `buildZip.md` beschreiben den früheren Upload als ZIP-Datei bei einem anderen Hoster und sind für den aktuellen Docker-Betrieb nicht mehr nötig.

## Voraussetzungen

- **Docker** (mit Buildx für Multi-Plattform-Builds), optional
- Alternativ jeder einfache statische Webserver, z. B. Python 3
- Für das Deployment: Zugriff auf den Hostinger-MCP-Server (Claude-Code-Plugin `hostinger`) und `gh` (GitHub CLI), wenn der Workflow über die Kommandozeile überwacht werden soll

## Lokal starten

**Mit Docker (entspricht der Produktionsumgebung):**

```bash
docker build -t nataliakopacz-web .
docker run --rm -p 8080:80 nataliakopacz-web
# dann im Browser: http://localhost:8080
```

**Ohne Docker (nur statische Dateien):**

```bash
python3 -m http.server 8000 --directory website
# dann im Browser: http://localhost:8000
```

Die Sprache wird im Browser (`localStorage`, Schlüssel `nk-lang`) gespeichert.

## Deployment

Die Anwendung läuft auf dem Hostinger-VPS als Docker-Compose-Projekt **`stylistkanataliakopacz`** (VM-ID `1248025`). Deployt wird über den Hostinger-MCP-Server, nicht über die Hostinger-Weboberfläche.

Bei jeder Änderung gilt diese Reihenfolge:

1. **Bauen und pushen.** Änderungen committen und auf `main` pushen. Der Workflow `docker-publish.yml` baut `ghcr.io/larswillrich/nataliakopaczstylistka` für `linux/amd64` und `linux/arm64` und pusht `:latest` sowie einen Commit-Tag. Er läuft auch bei Tags `v*.*.*` und manuell (`workflow_dispatch`).
2. **Auf den fertigen Build warten.** Erst deployen, wenn der Lauf erfolgreich war:
   `gh run list --workflow docker-publish.yml --limit 1` und `gh run watch <run-id> --exit-status`. Bei einem Fehler wird nicht deployt.
3. **Deployen.** Über den MCP-Server die Operation `vps_docker_update` mit `virtualMachineId: 1248025` und `projectName: "stylistkanataliakopacz"` ausführen. Sie zieht die neuen `:latest`-Images und erstellt die Container neu. Daten-Volumes bleiben erhalten.
4. **Prüfen.** Mit `vps_docker_list` bzw. `vps_docker_containers` kontrollieren, dass die Container laufen. Bei Problemen `vps_docker_logs` lesen und die Seite im Browser aufrufen.

## Konfiguration

Die Anwendung benötigt **keine Umgebungsvariablen** und **keine Geheimnisse**. Anpassbar sind:

| Was | Wo |
| --- | --- |
| Domain (Traefik-Host-Regel) | `docker-compose.yml`, Label `traefik.http.routers.*.rule` |
| Inhalte, Texte, Kontaktlinks | `website/index.html` (Polnisch) und `website/assets/i18n.js` (Polnisch und Russisch) |
| Caching, Gzip, Sicherheits-Header | `nginx.conf` und `nginx/security-headers.conf` |
| Content-Security-Policy | `nginx/security-headers.conf` (erlaubt `'self'`, Google Fonts und Inline-Skripte/-Styles) |

Der GHCR-Login im Workflow läuft über das automatische `GITHUB_TOKEN`. Es sind keine Zugangsdaten im Repository hinterlegt.

## Bekannte Einschränkungen

- `natalia-kopacz.html` ist eine gespeicherte Kopie der Startseite und wird parallel ausgeliefert. Der Inhalt sollte mit `index.html` abgeglichen oder die Datei entfernt werden.
- Die Fotos sind teils sehr groß (einzelne Dateien über 4 MB). Eine Komprimierung auf Web-Größe würde die Ladezeit deutlich verbessern.
- In der Galerie zeigt der Tab „Grzegorz“ die Dateien `assets/kamil-*.jpg` und der Tab „Kamil“ die Dateien `assets/grzegorz-*.jpg`. Die Zuordnung von Namen und Fotos sollte inhaltlich geprüft werden.

## Lizenz

Es ist keine Open-Source-Lizenz hinterlegt. Texte, Fotos und Markenangaben sind nicht zur freien Weiterverwendung freigegeben, ohne ausdrückliche Genehmigung der Inhaberin gelten alle Rechte vorbehalten.

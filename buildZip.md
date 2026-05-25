# Build des Website-Zips für host-my-page.com Upload

## Problem

Der Upload-Scanner von host-my-page.com lehnt Zips mit der Meldung
**"Upload failed — ZIP contains symbolic links"** ab, sobald in den
Central-Directory-Einträgen das Feld `external_attr` nicht-leere Bits
hat. macOS-Tools (`zip`, Python's `zipfile`) schreiben standardmäßig
Unix-Mode-Bits (z. B. `0x01800000` für `0o600`) hinein — dadurch wirkt
der Modus für den Scanner mehrdeutig (kein klarer „regular file"-Marker
`0x8000`, könnte als Symlink-Modus `0xA000` interpretiert werden).

Lösung: Zip mit DOS-Host-Marker bauen **und** `external_attr` in allen
Central-Directory-Headern auf `0x00000000` patchen.

## Voraussetzungen für die Inhalte

1. **Texte müssen sowohl in `index.html` als auch in `i18n.js` aktuell sein.**
   Bei der Default-Sprache Polnisch wird `apply()` in `i18n.js` **nicht**
   aufgerufen (siehe Ende der Datei) — der Browser zeigt direkt den
   HTML-Fallback aus `index.html`. Wer nur `i18n.js` ändert, sieht beim
   ersten Laden noch die alten Texte.

2. **ASCII-only Dateinamen.** Keine Sonderzeichen wie `—`, `·`, polnische
   Diakritika in Pfaden. Sonderzeichen können zu Encoding-Problemen
   führen, die manche Scanner ebenfalls als Verstoß werten.

3. **Keine macOS-Metadaten.** Vor dem Bauen löschen / weglassen:
   - `.DS_Store`
   - `__MACOSX/`-Einträge
   - AppleDouble-Resource-Forks (`._*`)
   - Extended Attributes (`xattr -rc <ordner>`)

## Ziel-Struktur im Zip

```
website.zip
├── index.html              ← Einstiegsseite (mit aktuellen Fallback-Texten)
├── i18n.js                 ← Sprach-Strings (für Sprachwechsel zur Laufzeit)
└── assets/
    ├── grzegorz-1.jpg
    ├── grzegorz-2.jpg
    ├── kamil-1.jpg … kamil-5.jpg
    └── natalia-working-1.jpg, natalia-working-2.jpg
```

`index.html` referenziert `i18n.js` im Root und `assets/*.jpg` für Bilder.

## Build-Skript

Voraussetzung: ein Staging-Ordner mit der oben skizzierten Struktur,
z. B. unter `/tmp/website-upload/`.

```bash
# 1. Staging vorbereiten (einmalig oder bei Datei-Änderungen)
rm -rf /tmp/website-upload && mkdir -p /tmp/website-upload/assets
cp <projekt>/website/index.html                                /tmp/website-upload/
cp "<projekt>/website/<asset-folder>/i18n.js"                  /tmp/website-upload/
cp "<projekt>/website/<asset-folder>/"*.jpg                    /tmp/website-upload/assets/

# 2. Extended Attributes strippen (sicherheitshalber)
xattr -rc /tmp/website-upload/

# 3. Zip bauen + external_attr patchen
rm -f <projekt>/website.zip
python3 - <<'PY'
import os, zipfile, time
src = "/tmp/website-upload"
out = "<projekt>/website.zip"

# Schritt A: Zip mit DOS-Host-Marker schreiben
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(src):
        dirs.sort(); files.sort()
        for f in files:
            full = os.path.join(root, f)
            arc = os.path.relpath(full, src)
            mtime = time.localtime(os.path.getmtime(full))
            zi = zipfile.ZipInfo(filename=arc, date_time=mtime[:6])
            zi.create_system = 0       # 0 = MS-DOS/FAT (nicht Unix!)
            zi.create_version = 20
            zi.extract_version = 20
            zi.compress_type = zipfile.ZIP_DEFLATED
            with open(full, "rb") as fh:
                z.writestr(zi, fh.read())

# Schritt B: In jedem Central-Directory-Header (Signatur PK\x01\x02)
# das external_attr-Feld (4 Bytes ab Offset 38) auf 0x00000000 setzen.
# Python's writestr setzt sonst automatisch 0o600 << 16 = 0x01800000.
with open(out, "rb") as f:
    raw = f.read()
sig = b"PK\x01\x02"
i = patched = 0
while True:
    i = raw.find(sig, i)
    if i < 0: break
    raw = raw[:i+38] + b"\x00\x00\x00\x00" + raw[i+42:]
    patched += 1
    i += 4
with open(out, "wb") as f:
    f.write(raw)
print(f"patched {patched} central directory entries")
PY
```

## Verifizieren

Das fertige Zip sollte beim `unzip -Z` so aussehen:

```
-rw----     2.0 fat    35351 b- defN ... i18n.js
-rw----     2.0 fat    54247 b- defN ... index.html
-rw----     2.0 fat   ...... b- defN ... assets/grzegorz-1.jpg
...
```

Wichtige Marker (alle müssen stimmen):
- **`2.0 fat`** — Host-System DOS/FAT, nicht `unx`
- **`-rw----`** (führendes `-`) — eindeutiger „regular file"-Typ, kein `?`
- **`external_attr = 0x00000000`** — per Python prüfen:
  ```bash
  python3 -c "
  import zipfile
  with zipfile.ZipFile('website.zip') as z:
      for i in z.infolist()[:3]:
          print(f'{i.filename}: cs={i.create_system} ext_attr=0x{i.external_attr:08x}')
  "
  ```
  Erwartet: `cs=0 ext_attr=0x00000000` für jeden Eintrag.

## Was NICHT funktioniert (gelernt durch Trial & Error)

| Versuch | Ergebnis |
|---------|----------|
| `zip -r website.zip website` (macOS-Standard) | ❌ `unx` Host + Unix-Mode-Bits |
| `zip -r -X --exclude .DS_Store …` | ❌ Immer noch `unx`-Modus |
| `ditto -c -k --norsrc --noextattr --noqtn …` | ❌ Fügt `__MACOSX/`-Einträge hinzu |
| Python mit `create_system = 0` ohne Patch | ❌ writestr überschreibt `external_attr` auf `0x01800000` |
| Python mit `external_attr = 0` vor writestr | ❌ Python setzt es trotzdem auf Default |
| **Python + Binär-Patch der CDH** | ✅ Funktioniert |

## Hintergrund: Warum `external_attr` der Auslöser ist

Im ZIP-Format kodieren die oberen 16 Bits von `external_attr` den
Unix-Dateimodus (wenn Host = Unix). Der Dateityp steht in den obersten
4 Bits:

| Modus-Wert | Bedeutung |
|------------|-----------|
| `0x8000` | Regular file |
| `0x4000` | Directory |
| `0xA000` | **Symbolic link** |
| `0x0000` | Kein Typ (mehrdeutig) |

Python's Default `0o600 << 16 = 0x01800000` hat oben kein klares Typ-Bit
gesetzt. Strenge Scanner wie der von host-my-page.com werten alles, was
nicht eindeutig „regular file" ist, als potentiellen Symlink. Wenn
`external_attr = 0` und Host = DOS, gibt es keine Unix-Mode-Info → der
Scanner überspringt den Symlink-Check komplett.

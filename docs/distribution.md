# Windows distribution

`scripts/build_distribution.ps1` builds a folder that runs on a machine without Python:

```
aurelm_gui.exe, DLLs, data/     the Flutter release build
python/                         an embedded CPython with requirements-dist.txt installed
app/bot  app/pipeline  app/database
```

```powershell
./scripts/build_distribution.ps1              # the folder, in dist/aurelm-windows
./scripts/build_distribution.ps1 -Zip         # and an archive
./scripts/build_distribution.ps1 -Installer   # and Aurelm-Setup-<version>.exe (needs Inno Setup)
```

The script checks its result: the embedded interpreter must import the dependencies and the
application, and create the schema of an empty database. The workflow `build-gui-windows.yml` also
installs, starts and uninstalls the setup program.

The installer is per user, asks for no administrator rights and is not signed: Windows will warn
about an unknown publisher. Uninstalling leaves the game database and the stored secrets.

## Embedded Python

With a `python312._pth` file next to `python.exe`, Python ignores `PYTHONPATH` and the current
folder. The script adds `..\app` to it; without that line, `python -m bot` finds nothing.

## Settings of a build

Four optional addresses are chosen when the app is compiled (`gui/lib/core/constants/service_endpoints.dart`).
All are empty by default, which disables what they serve.

```powershell
flutter build windows --release --dart-define=AURELM_UPDATE_URL=https://example.org/latest.json
```

| Define | Effect |
|---|---|
| `AURELM_UPDATE_URL` | checks this manifest at startup and offers newer versions |
| `AURELM_ENROLLMENT_URL` | the first screen asks for an activation code |
| `AURELM_LLM_BASE_URL`, `AURELM_LLM_MODEL` | chat service used when the user sets none |
| `AURELM_SOURCE_URL` | link in "À propos" |

The script accepts `-SkipFlutterBuild` to reuse a build made with these defines.

### Update manifest

```json
{"version": "0.3.0",
 "url": "https://example.org/Aurelm-Setup-0.3.0.exe",
 "sha256": "<64 hexadecimal characters>",
 "notes": "one line shown in the app",
 "published": "2031-02-05T10:00:00Z"}
```

Publish the setup file first and the manifest last. The app compares versions as numbers, checks
the SHA-256 before it runs anything, and treats a missing hash or an unreachable server as "no
update".

### Activation codes

The app calls `POST <AURELM_ENROLLMENT_URL>/api/enrollment/redeem` with a one-time code and stores
the key it receives. No server for this is distributed here; the exchange is in
`gui/lib/services/enrollment_service.dart`.

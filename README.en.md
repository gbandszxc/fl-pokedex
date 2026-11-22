# Fl-PokeDex

[简体中文](README.md) · English

A fully offline Pokédex. Once installed, it works without an account, a server, or an internet connection. Even in airplane mode, you can look up profiles, base stats, abilities, evolution trees, forms, moves, and game-specific Pokédex entries for over 1,000 Pokémon.

- Built with Flutter and Material 3, with responsive layouts for phones, tablets, and desktops.
- The SQLite database and local artwork ship with the app. Only the update feature makes network requests at runtime.
- The app silently checks for updates once at startup. To check manually, use the option below the version number in Settings. When an update is available, the app selects the package for your operating system and architecture, displays download progress and speed in a dialog, and hands the completed download to the system installer. The updater reads GitHub release pages directly.
- Simplified Chinese is the primary language. Search by Chinese, English, or Japanese name or by Pokédex number, and combine multiple filters.
- Primary platforms are Android, Windows, and macOS.

## Build from source

```bash
# 1. Generate offline data (one-time setup, requires internet access)
export PYTHONUTF8=1
uv run tools/data_builder/build_all.py

# 2. Run the app
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows          # Or use -d <android device>

# 3. Run tests, including offline operation and the update workflow
flutter test
```

## Development commands

The repository provides `dev.ps1` for PowerShell 5.1 and 7 and `dev.sh` for Bash, including Git Bash on Windows. Both support the same commands and arguments and can be called from any directory. Run either script without arguments or with `-h`, `--help`, or `help` to see usage. `frontend` is an alias for `run` and launches the native Flutter app.

```powershell
.\dev.ps1                         # Show help without launching or installing anything
.\dev.ps1 setup                   # Fetch Flutter dependencies
.\dev.ps1 doctor                  # Check the toolchain
.\dev.ps1 devices                 # List devices
.\dev.ps1 run                     # Debug on the host desktop by default
.\dev.ps1 frontend windows        # Run the native app with hot reload
.\dev.ps1 run 127.0.0.1:7555       # Run on a connected Android device
.\dev.ps1 run windows -- --verbose
.\dev.ps1 build                   # Build release APKs by default
.\dev.ps1 build apk debug
.\dev.ps1 build windows release
.\dev.ps1 build msi               # Build Windows release and package it as an MSI
.\dev.ps1 logs windows            # Stream Flutter logs, stop with Ctrl+C
.\dev.ps1 generate                # Run build_runner
.\dev.ps1 analyze
.\dev.ps1 test
.\dev.ps1 check                   # Run tests after analysis passes
.\dev.ps1 clean                   # Clean Flutter build artifacts
.\dev.ps1 data                    # Rebuild the full dataset, may require internet access
.\dev.ps1 verify-data             # Validate the existing offline data
```

In Bash, replace `.\dev.ps1` with `bash ./dev.sh` and keep the same arguments. `build` supports `apk`, `windows`, `macos`, `linux`, and `msi` in `release` or `debug` mode. Desktop builds require the corresponding host OS. MSI packaging requires a Windows release build.

- Android produces three APKs (`arm64-v8a`, `armeabi-v7a`, and `x86_64`) in `build/app/outputs/apk/<mode>/`.
- The Windows executable is at `build/windows/x64/runner/<Release|Debug>/Fl-PokeDex.exe`. MSI packages are in `build/windows/msi/`.

On Windows, the script uses `D:\Develop\Java\jdk-21.0.7+6`, `D:\pub-cache`, and `D:\Develop\Tools\nuget` when those paths exist. It sets the Gradle cache to `.gradle` in the user directory. Environment changes apply only to the script invocation. Data commands set `PYTHONUTF8=1` automatically.

`run`, `frontend`, and `logs` accept extra Flutter options after the device argument, with or without a `--` separator. The wrapper controls device selection and debug mode. While the app runs, press `r` to hot reload, `R` to hot restart, or `q` to quit. Run builds, code generation, cleanup, and tests sequentially to avoid contention over Flutter build artifacts.

To connect to an Android emulator, run `adb connect 127.0.0.1:7555`. After reinstalling with a replacement database, run `adb -s <device> shell pm clear com.github.gbandszxc.fl_pokedex` to clear app data, including favorites.

The script returns `0` on success, `2` for usage errors, and `1` for environment errors. If a tool fails, the script stops and returns that tool's exit code.

## Project documentation and credits

See [architecture](docs/architecture.md), the [data contract](docs/data-contract.md), and the [design system](DESIGN.md) for project details. [Third-party notices](THIRD_PARTY_NOTICES.md) list data and artwork sources and their licenses.

Pokémon names and artwork belong to their respective rights holders, including Nintendo, Creatures Inc., and GAME FREAK inc. Fl-PokeDex is a non-commercial fan tool with original app UI and code.

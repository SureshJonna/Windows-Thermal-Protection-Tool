# Changelog

## v4.3 (2026-12-15)
- Added `v4.3/thermal-guard.ps1`: upgraded intervention threshold from **80 °C / 68 °C** to **85 °C / 72 °C** (normal Balanced speed remains **100% AC / 90% DC**).
- Added dual-sensor reading using `Win32_PerfFormattedData_Counters_ThermalZoneInformation` first (works with or without elevation), with `MSAcpi_ThermalZoneTemperature` fallback + `nvidia-smi` GPU temperature.
- Added `v4.3/show-dashboard.ps1` & `v4.3/launch-dashboard.ps1`: adaptive, resizable, maximizable dark-mode live dashboard with large readable fonts, auto-detected hardware model names (Motherboard, CPU, RAM speed/part, GPU), instant Close button, 4s auto-refresh, and author signature (*Developed by Suresh Jonnalagadda*).
- Added `v4.3/install-tasks.ps1`: zero-touch Task Scheduler setup with **Wake-from-Sleep** re-application (`UXTU --tctl-temp=85`, Event ID `1`) and **auto-restart** on failure (3x, no timeout).
- Documented Lenovo `82K2` EC firmware fan-control limitation (`Fn + Q` modes only).

## Documentation update (2026-12-09)
- Identified the actual tested laptop configuration as Lenovo IdeaPad Gaming 3 15ACH6, Windows 11 Pro, Ryzen 7 5800H, and NVIDIA GTX 1650, with UXTU + PawnIO used for the Ryzen 80 °C hardware cap.
- Distinguished the user's tested UXTU + PawnIO setup from the optional status of those components for other users.
- Clarified that the tool manages heat generation through CPU performance limits and selected background-workload management; it does not directly control fan speed.
- Explained that reduced workload may allow the built-in firmware fan controller to reduce fan speed, but this response is not guaranteed.
- Clarified that 80 °C is the configured Windows protection intervention threshold, not a universal danger threshold or guaranteed maximum temperature.
- Distinguished the optional UXTU Ryzen temperature limit from the Windows-based protection response.
- Added notes about hardware, sensor, firmware, and cooling-system dependencies. No application code or runtime behaviour changed in this documentation-only update.


## v4.2 (2026-12-06)
- Added an **always-on-top loading splash screen** with a live progress bar (`0% - 100%`) so users see immediate feedback while thermal protection initializes.
- Added proper degree Celsius symbol (`°C`) across all temperature readings, thresholds, and alerts.

## v4.1 (2026-12-06)
- Added pre-check for **UXTU and PawnIO**: displays *"UXTU and PawnIO are already installed"* with a **Next >** button when both are present, and only prompts to install missing components.
- Updated Dashboard to clearly state *"Your PC is being protected from heating"* and *"You can close this window - thermal protection keeps running silently in the background and will not let the temperature go above 80 C."*
- Fixed Dashboard GroupBox `&` mnemonic and footer URL wrapping.

## v4.0 (2026-12-06)
- Compiled a standalone native Windows executable (`v4/Windows_Thermal_Protection_v4.exe`) — **no installation required**, just double-click once to run silently in the background.
- Added a **Live Thermal Dashboard** GUI showing System Thermal Zone & NVIDIA GPU temperatures, Normal vs. Cooling status, Power Plan & CPU Max Throttle %, UXTU/PawnIO status, Startup Task status, and recent activity logs.
- Fixed VBScript `800A0414` (`Cannot use parentheses when calling a Sub`) compilation error in `v3.1` and `v3.2` `.vbs` files.
- Renamed repository to `Windows-Thermal-Protection-Tool`.

## v3.2 (2026-12-06)
- Added `SCHEME_CURRENT` fallback for OEM Windows PCs that hide the standard Balanced power plan GUID.
- Added automatic cleanup of duplicate `/monitor` instances when re-run.
- Updated `README.md` to explicitly cover heat-related **Blue Screen of Death (BSOD)** and sudden shutdown prevention.

## v3.1 (2026-12-06)
- Added a friendly pre-UAC **Yes/No** prompt explaining why Administrator permission is needed, plus a clear notice if UAC is declined (`v3.1/Windows_Thermal_Protection_v3.1.vbs`).

## v3.0 (2026-12-06)
- Added automatic **UXTU + PawnIO** setup option on AMD Ryzen PCs (`v3/Windows_Thermal_Protection_v3.vbs`) with a guided fallback pop-up if manual/Admin steps are needed.
- Added **Credits & Third-Party Tools** section acknowledging **JamesCJ60** (UXTU) and **namazso** (PawnIO).

## v2.0 (2026-12-06)
- Added optional, interactive **Yes/No UXTU auto-installer** (`v2/Windows_Thermal_Protection_v2.vbs`) for AMD Ryzen PCs, clearly explaining the benefit of UXTU + Windows Thermal Protection together and the Windows-only alternative if skipped.
- Graceful offline/error fallback: if UXTU download fails or is skipped, Windows Thermal Protection still runs automatically.
- Organized versions into `v1/` and `v2/` subfolders.

## v1.0 (2026-12-06)
- Bundled thermal guard, optional UXTU 80 °C cap, and silent startup registration into a single standalone file (`v1/Windows_Thermal_Protection_v1.vbs`) with zero hardcoded paths.

# Windows Thermal Protection Tool

**Automated thermal protection for Windows 10/11 PCs (desktops, laptops, and Windows tablets) that helps manage heat under heavy workloads while keeping designated AI and work apps running.**

- **Author:** Suresh Jonnalagadda
- **Platform:** Windows 10 / Windows 11 (64-bit)
- **Tested On:** Lenovo IdeaPad Gaming 3 15ACH6 — Windows 11 Pro (64-bit), **AMD Ryzen 7 5800H** CPU + **NVIDIA GeForce GTX 1650** GPU, with **UXTU + PawnIO** configured for the Ryzen **85 °C** hardware cap (v4.3; previously 80 °C in v4.2)
- **License:** All Rights Reserved (Personal Use Only)

---

## Who This Tool Is For (and Who It Is Not For)
- **Who it IS for:**
  - Windows 10/11 PC users (laptops, desktops, and Windows tablets—especially **AMD Ryzen + NVIDIA** systems) whose PC overheats or suddenly shuts down under heavy load.
  - Users running **local AI tools, coding, or video/rendering workloads** who want automatic heat management that reduces selected background workload while protecting designated AI/work apps.
  - Anyone who wants **one-click, set-and-forget protection** without needing to manually monitor temperatures.
- **Who it is NOT for:**
  - **macOS or Linux** users.
  - **Intel-only or AMD-GPU-only** systems (not tested on those).
  - PCs with **physical cooling damage** (broken fans, clogged vents, or dried thermal paste).
---

## Tested Hardware & Compatibility
Please check this before downloading so you know whether it fits your system:
- **User-tested configuration:** Lenovo IdeaPad Gaming 3 15ACH6, Windows 11 Pro, **AMD Ryzen 7 5800H**, **NVIDIA GeForce GTX 1650**, with **UXTU + PawnIO** used for the Ryzen 80 °C hardware cap.
- **General compatibility note:** UXTU + PawnIO are optional for other users. The core Windows protection features do not require them; the Ryzen hardware-cap feature does.
- **General Windows 10/11 PCs (Desktops / Laptops / Tablets):** The core Windows Thermal Guard (ACPI thermal-zone monitoring + Windows CPU maximum-performance limiting + selected background-app cleanup) uses built-in Windows tools (`powercfg`, `WMI`).
- **What Is Hardware-Specific:**
  - **UXTU 80 °C hardware cap (`--tctl-temp=80`)** is for **AMD Ryzen** processors only (automatically skipped if UXTU is not installed).
  - **GPU temperature reading (`nvidia-smi`)** is for **NVIDIA** GPUs only (automatically skipped if no NVIDIA GPU/driver is present).
- **Not Tested / Not Supported:**
  - Not tested on **Intel-only** or **AMD-GPU-only** systems.
  - Does **not** work on **macOS** or **Linux**.
  - Does **not** fix hardware cooling failures (broken fans, dried thermal paste, or blocked vents).

---

## Background & What Problem This Tool Fixes
During heavy workloads (local AI models, video processing, or background updaters), a Windows PC's CPU and GPU temperatures can rise. Excessive heat may contribute to performance throttling, instability, or unexpected shutdowns. Actual temperatures depend on the hardware, workload, cooling condition, and firmware.

**Windows Thermal Protection** was built to help manage heat generation during demanding workloads while avoiding the closure or throttling of designated AI and work apps:
1. **Optional Ryzen 85 °C Cap (UXTU, v4.3):** If **Universal x86 Tuning Utility (UXTU)** is installed (or placed in a `UXTU\` subfolder), it applies `--tctl-temp=85` at login and after waking from sleep (`v4.3/install-tasks.ps1`).
2. **Continuous Dual-Sensor Guard:** Checks Windows Thermal Zone (`Win32_PerfFormattedData_Counters_ThermalZoneInformation`, with `MSAcpi_ThermalZoneTemperature` fallback) and NVIDIA GPU temperatures every **30 seconds**.
3. **Thermal Protection Mode (≥ 85 °C in v4.3):** Switches to the **Balanced** power plan, sets Windows maximum CPU performance to **60%** (55% on battery), closes selected background applications (`qBittorrent`, `IDMan`, `Discord`, `Spotify`, `OneDrive`, `Teams`, `Steam`, etc.), lowers CPU priority for selected heavy non-AI processes (while protecting designated AI/work apps), and shows a tray alert.
4. **Automatic Recovery (≤ 72 °C in v4.3):** Restores normal **Balanced** CPU speed (100% AC / 90% battery) once the PC cools down.

### Thermal-Management Philosophy

Windows Thermal Protection manages heat primarily by reducing heat generation—not by directly controlling the laptop's fans.

- **Workload and power management:** At the configured 80 °C trigger, the tool limits Windows maximum CPU performance, closes selected background applications, and lowers the priority of selected heavy non-AI processes. Designated AI and work applications are protected according to the tool's process rules.
- **Built-in cooling remains in control:** The laptop or PC firmware continues to manage its own fans. Reducing CPU workload and power can reduce heat generation; the built-in fan controller may respond by changing fan speed. The tool does **not** directly set fan speed, and a lower fan speed is not guaranteed.
- **80 °C is an intervention threshold:** It is the tool's configured point for applying its Windows protection actions. It is not a declaration that 80 °C is inherently dangerous or that every CPU/GPU has the same safe operating range.
- **Recovery:** When the monitored temperature reaches 68 °C or below, the tool restores the configured Windows CPU performance limits.
- **No temperature guarantee:** Temperatures depend on the processor, GPU, workload, ambient conditions, cooling hardware, firmware, and sensor availability. The tool cannot guarantee a maximum temperature or prevent every thermal shutdown.

The optional UXTU temperature limit is a separate hardware-tuning feature for supported AMD Ryzen systems. It should not be confused with direct fan control.

### UXTU vs. Windows Thermal Protection (How They Work Together)
- **In the tested setup:** This laptop was tested with **UXTU + PawnIO** alongside Windows Thermal Protection. UXTU + PawnIO provide the Ryzen hardware temperature cap; Windows Thermal Protection separately monitors temperatures and manages Windows CPU performance and selected background workloads.
- **For other users — Windows Thermal Protection alone (No UXTU needed):** Uses Windows ACPI thermal-zone monitoring and, where the required sensors and Windows controls are available, applies CPU performance limiting and selected background-workload management at ≥ 80 °C. Hardware compatibility beyond the tested configuration has not been verified.
- **For other supported AMD Ryzen users — UXTU + Windows Thermal Protection together (optional):** UXTU can apply its configured Ryzen temperature limit when supported and correctly installed. This is separate from the Windows Thermal Protection response. The Windows tool continues to provide its own monitoring and workload-management response. Results depend on hardware, firmware, UXTU/PawnIO support, and configuration.
- In **v3.1**, if UXTU or PawnIO is not installed on an AMD Ryzen PC, a **Yes/No pop-up** explains this choice and lets you auto-download UXTU with one click—or click **No** to use Windows Thermal Protection alone.
---

## How It Works

```mermaid
flowchart TD
    A["Double-click Windows_Thermal_Protection.vbs"] --> B["Registers & starts silent logon task"]
    B --> C["Applies UXTU 80 C cap (if AMD Ryzen + UXTU present)"]
    C --> D["Checks CPU + NVIDIA GPU temps every 30s"]
    D -- "Temp >= 80 C" --> E["Limit CPU performance, manage selected background tasks, alert user"]
    D -- "Temp <= 68 C" --> F["Restore 100% AC / 90% DC Balanced mode"]
    E --> D
    F --> D
```

---

## How to Use
**No installation required** — it is a standalone `.exe` file. Just double-click once and it keeps protecting your PC in the background.
1. Download **`Windows_Thermal_Protection_v4.2.zip`** from the **[Releases](https://github.com/SureshJonna/Windows-Thermal-Protection-Tool/releases)** page and extract **`Windows_Thermal_Protection_v4.2.exe`**.
2. *(Optional, for AMD Ryzen 80 °C hardware cap)* On first run on an AMD Ryzen PC, the tool checks if **[Universal x86 Tuning Utility (UXTU)](https://amdaputuningutility.com/)** and **PawnIO** are already installed—if they are, it shows a confirmation and **Next >** button; if missing, you can click **Yes** to auto-download or **No** to use Windows Thermal Protection alone.
3. Double-click **`Windows_Thermal_Protection_v4.2.exe`** and click **Yes** on the Administrator (UAC) prompt. A top-most loading splash screen with a progress bar appears while protection initializes.
4. The **Live Thermal Dashboard** opens showing live temperatures (`°C`), showing live temperatures (`°C`), Normal vs. Cooling status, Power Plan & CPU Max Speed %, UXTU/PawnIO status, Startup Task status, and recent logs. You can close the dashboard at any time—protection keeps running silently in the background. The dashboard status does not guarantee that the PC will remain below a particular temperature.

---

## Edge Cases & Limitations
- **Zero hardcoded paths:** Uses `$PSScriptRoot`, so it works from any folder on any Windows 10/11 PC.
- **Protected AI & work apps:** Processes such as `ollama`, `python`, `node`, `LM Studio`, `AnythingLLM`, `Claude`, `ChatGPT`, `Topaz`, and `ProcessLasso` are never closed or throttled.
- **No UXTU or NVIDIA GPU:** If UXTU or `nvidia-smi` is missing, the corresponding optional feature is skipped. Windows-based protection can continue using the available ACPI sensors and Windows power settings.
- **Custom OEM power plans:** Falls back to `SCHEME_CURRENT` if the standard Balanced power plan GUID is hidden by the PC manufacturer.
- **Duplicate monitor protection:** Re-running the tool automatically stops any older background monitor instance before starting a fresh one.
- **Requires Administrator rights:** Needed to modify Windows power plans (`powercfg`) and register the logon Task Scheduler job.

---

## What Happens After You Run It (Background Task & Startup)
- **You only need to run it once:** You do **not** need to double-click the file every time you turn on your PC.
- **No Windows Service is installed:** It does **not** create a permanent Windows Service. Instead, it registers a lightweight **Windows Task Scheduler** task named **`Windows-Thermal-Protection`** that starts silently when you sign in (`AtLogOn`) and checks temperatures every 30 seconds.
- **How to stop or remove it anytime:** Open **Task Scheduler**, right-click **`Windows-Thermal-Protection`**, and choose **Disable** or **Delete**.
---

## Dependencies, Download Links & Alternatives
Nothing extra is required to run the core Windows Thermal Guard, but optional tools unlock extra hardware-level protection:

| Dependency | Required? | Download Link | What Happens If Not Installed (Alternative) |
| :--- | :--- | :--- | :--- |
| **Universal x86 Tuning Utility (UXTU)** | Optional *(AMD Ryzen only)* | [UXTU Releases (GitHub)](https://github.com/JamesCJ60/Universal-x86-Tuning-Utility/releases) | Skipped automatically. The tool can still apply its Windows-based CPU performance limit and selected background-workload actions at ≥ 80 °C, using the sensors and controls available on the PC. |
| **PawnIO Driver** | Optional *(only if UXTU prompts for it)* | [PawnIO Setup (GitHub)](https://github.com/namazso/PawnIO.Setup/releases) | UXTU cannot apply Ryzen hardware limits; the tool falls back to **Windows Power-Plan throttling** automatically. |
| **NVIDIA Graphics Driver (`nvidia-smi`)** | Optional *(NVIDIA GPUs only)* | [NVIDIA Driver Downloads](https://www.nvidia.com/Download/index.aspx) | Skipped automatically. The tool continues using the available Windows ACPI thermal-zone readings; available monitoring may differ by PC. |
| **PowerShell, `wscript`, `powercfg`, Task Scheduler** | Built-in *(Windows 10/11)* | Already included in Windows | No installation needed. |

---

## Credits & Third-Party Tools
- **Windows Thermal Protection** — Created by **Suresh Jonnalagadda**
- **Universal x86 Tuning Utility (UXTU)** — Created by **[JamesCJ60](https://github.com/JamesCJ60/Universal-x86-Tuning-Utility)**
- **PawnIO Driver** — Created by **[namazso](https://github.com/namazso/PawnIO.Setup)**

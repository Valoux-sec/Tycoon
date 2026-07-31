# AGENTS.md

Guide for AI agents working on this project.

## Project

Electronics Repair Tycoon — Unity tycoon game where customers bring broken devices to a shop and hired technicians repair them on workbenches.

- Unity **6000.5.6f1**, URP **17.5.0** (`com.unity.render-pipelines.universal`)
- `com.unity.ugui` 2.5.0, Input System 1.20.0
- C# scripts under `Assets/Scripts`, namespaces `ElectronicsRepairTycoon.*`
- Main playable scene: `Assets/Scenes/Main.unity` (also `Assets/test.unity`, `Assets/Scenes/SampleScene.unity`)
- Save file: `C:\Users\valou\AppData\LocalLow\DefaultCompany\Tycoon\savegame.json`

The user communicates in French — reply in French unless told otherwise.

## How to verify

There is no CLI test/lint setup. Verification is done by entering Play Mode in the Unity Editor from `Main.unity` and checking the Console. The Unity editor log is at `Logs/Editor.log` (recent Play Mode sessions at the end of the file).

## Environment notes (Windows / PowerShell)

- `rg` is NOT available — use `Select-String` for content search, and the Glob/Grep tools.
- `git status` treats some `.cs` files (e.g. `DonutProgressIndicator.cs`, `UIManager.cs`) as LF→CRLF changed; this is a line-ending artifact, not a real modification.
- Unity may load `Temp/__Backupscenes/0.backup` in the editor instead of the scene file on disk — changes to `Main.unity` may not take effect until the editor reimports/reloads. If scene edits "don't stick", delete the backup file and reopen the scene.

## Architecture / key files

- `Assets/Scripts/Managers/GameManager.cs` — singleton, `Start()` calls `SaveManager.LoadGame()`.
- `Assets/Scripts/Save/SaveManager.cs` — loads all `ISaveable` components via `FindObjectsByType<MonoBehaviour>()`. **Load order is NOT guaranteed** (see pitfalls).
- `Assets/Scripts/Managers/CustomerManager.cs` — customer queue; `LoadState` fires `OnCustomerQueueChanged` (drives client visual spawning).
- `Assets/Scripts/Managers/EmployeeManager.cs` — hired employees + bench assignments (`assignments` dict). `LoadState` reconstructs a minimal `EmployeeData` if the template is missing from the pool (employees/assignments must never be silently lost). `IsAnyTechnicianAvailable()` checks unlocked benches with an assigned, hired employee.
- `Assets/Scripts/Managers/TimeManager.cs` — central tick source.
- `Assets/Scripts/Systems/WorkshopVisualBridge.cs` — syncs `CustomerManager`/`EmployeeManager` to 2D visuals (`SyncClientsWithManager`, `SyncTechniciansWithManager`).
- `Assets/Scripts/Systems/ClientVisual.cs` — customer character; walks to queue/counter, sits on seats. Static `CustomersAtCounter` set gates job auto-assignment.
- `Assets/Scripts/Systems/TechnicianVisual.cs` — technician character; resolves its bench freshly via `EmployeeManager.GetBenchAssignedToEmployee` (never cache a hard-coded bench list), drives the `DonutProgressIndicator`.
- `Assets/Scripts/Systems/DonutProgressIndicator.cs` — world-space radial progress donut. Colors: `bgColor` gray = not-yet-loaded arc, `fillColor` green = loaded arc. No center icon/emoji (center icon was removed; do not re-add).
- `Assets/Scripts/Buildings/Building.cs` — workbench. `Update()` calls `TryAutomateJobSelection()` (line ~73): assigns a job only when the bench has an assigned employee AND the customer is in `ClientVisual.CustomersAtCounter`.
- `Assets/Scripts/Systems/IsometricSetup.cs` — creates benches at runtime (`CreateBench`), calls `ProductionSystem.Instance.FindActiveBuildings()` after creating them.
- `Assets/Scripts/Systems/ShopVisuals.cs` — also creates `Building` components at runtime for purchased workbenches.
- `Assets/Scripts/Systems/WorkshopDemoController.cs` — auto-hires the first candidate after a delay; checks by employee **ID** (reference comparison breaks after save load).
- `Assets/Scripts/UI/UIManager.cs` — HUD; `EnsureBenchResolved()` resolves the runtime bench with `FindAnyObjectByType<Building>()` (do NOT use `FindFirstObjectByType`).

## Known pitfalls (learned the hard way)

1. **Save-load race**: `SaveManager.LoadGame()` calls `LoadState` in `FindObjectsByType` order (undefined). `CustomerManager.LoadState` fires `OnCustomerQueueChanged` immediately, which spawns client visuals. Client visuals must NOT be turned away when the technician isn't loaded yet — clients should go to the counter and wait (job auto-assigns later via `TryAutomateJobSelection`). Turning a client away only removes the visual, leaving a ghost customer ("1 client waiting" with no visible client and no job).
2. **Runtime-created benches**: benches (`bench_1`, `bench_main`) are created by code, not by the scene on disk. A stale `Building` component on a scene `RepairBench` GameObject, or a stale `Temp/__Backupscenes` backup, produces duplicate/ghost benches. Save files may reference bench IDs that no longer exist — treat the job as lost and let auto-assign recreate it.
3. **Runtime benches need registration**: `WorkshopVisualBridge` and `WorkshopEffects` only subscribe to `OnRepairCompleted` in their `Start()`. Any bench created at runtime (IsometricSetup `CreateBench`, ShopVisuals `OnWorkbenchAdded`) MUST call `bridge.RegisterBench(b)` / `effects.RegisterBench(b)` or its completions won't advance the client queue and no payout FX will show (tech idles while queued clients wait). Also call `ProductionSystem.Instance.FindActiveBuildings()` so `ClientVisual.IsTechnicianBusy` and UI see the new bench.
4. **`FindFirstObjectByType` is obsolete** (CS0618) in this Unity version — use `FindAnyObjectByType`.
5. **Reference vs ID equality**: after save load, an employee rebuilt from state is a different reference than the pool candidate. Always compare employees/benches by ID, never by reference.
6. **Technician bench fallback is free_agent-only**: a hired employee with NO bench assignment must stay idle. If `TechnicianVisual` (or the bridge) falls back to `benches[0]`, two technicians end up subscribed to the same bench and both "work" the same job, and the `assignedBenchId != lastAssignedBenchId` check flip-flops every frame (log spam grows the Editor.log by tens of MB). An unassigned tech picks up its bench automatically when `EnsureAllHiredEmployeesAssigned` grants one (e.g. after buying a new bench) via the Update re-resolve.
7. **Hiring requires an available bench**: `ProgressionManager.CanHireTechnician` blocks hiring when `GetHiredTechnicianCount() >= GetWorkbenchCount()` (counts live `EmployeeManager` employees). `bench_1` is auto-owned at start via `EnsureStartingWorkbench()`. Roles with `promoteFromId` set (e.g. `tech_senior` ← `tech_intern`) are promotion-only and never hireable; promoting mutates the intern's `EmployeeData` in place (role id unchanged) and is tracked by `promotedTechnicianIds`. Edge scroll is disabled (`CameraController.edgeScroll = false`).

## Code conventions

- No code comments unless the user asks.
- Match existing style (namespaces, private fields `camelCase`, `[SerializeField]` headers, regions).
- Only commit/push when explicitly asked.
- Debug tracing uses `[Dbg][Tag]` prefixes and logs only on **transitions** (never per-frame):
  - `[Dbg][Client]` ClientVisual — spawn, queue, counter/seat, leaving, destroy.
  - `[Dbg][Queue]` WorkshopLayout — seat/queue occupancy changes.
  - `[Dbg][Spawn]` CustomerManager — spawn attempts, blocks, patience departures.
  - `[Dbg][Bridge]` WorkshopVisualBridge — client/tech spawns, queue advance.
  - `[Dbg][Repair]` Building — AssignJob, CancelRepair, CompleteRepair.
  - `[Dbg][Tech]` TechnicianVisual — bench resolution, state changes, donut show/hide, job tracking.
  - `[Dbg][Donut]` DonutProgressIndicator — Show/Complete/HideInstantly + 25% milestones.
  - `[Dbg][Anim]` CharacterAnimator3D — every animation state change (any character).

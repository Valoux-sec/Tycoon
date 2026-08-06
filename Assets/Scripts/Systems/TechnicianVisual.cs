using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public enum TechVisualState
    {
        Idle,
        Walking,
        Repairing,
        AtCounter
    }

    public class TechnicianVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.5f;
        [SerializeField] private Building targetBench;
        [SerializeField] private GameObject benchDeviceModel;

        private TechVisualState currentState = TechVisualState.Idle;
        private Vector3 targetDestination;
        private Vector3 idlePosition;
        private CharacterAnimator3D animator;
        private Transform benchDeviceIconParent;
        private string lastAssignedBenchId;

        // Unique employee id + personal offset so each tech stands at a different spot near their bench.
        private string employeeId;
        private Vector3 benchOffset = Vector3.zero;

        // ── Donut progress ring (new reusable component) ────────────
        private DonutProgressIndicator donut;
        private Building progressSubscribedBench;

        // ── Cancel / job tracking ───────────────────────────────────
        private string trackedJobId;        // id of the job currently driving the donut
        private Building fallbackBench;     // cached free-agent fallback

        public TechVisualState CurrentState => currentState;
        public string EmployeeId => employeeId;

        // True for the placeholder tech that runs the shop before employees are hired.
        private bool IsFreeAgent => string.IsNullOrEmpty(employeeId) || employeeId == "free_agent";

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        /// <summary>Forces a bench assignment at spawn (avoids one-frame fallback walk).</summary>
        public void SetTargetBench(Building bench)
        {
            targetBench = bench;
            idlePosition = GetBenchStandPosition(bench);
            idlePosition.y = 0f;
            targetDestination = idlePosition;
            lastAssignedBenchId = bench.BuildingId;
        }

        /// <summary>
        /// Called by WorkshopVisualBridge after spawning. Links this visual to an employee
        /// and sets a unique offset so multiple techs don't stand on the same spot.
        /// </summary>
        public void Initialize(string empId, Vector3 offset)
        {
            employeeId = empId;
            benchOffset = offset;
        }

        public void RefreshAssignment()
        {
            if (IsFreeAgent || EmployeeManager.Instance == null)
            {
                TrySubscribeToBench();
                return;
            }

            string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
            targetBench = null;
            lastAssignedBenchId = assignedBenchId;
            trackedJobId = null;
            TrySubscribeToBench();
            if (targetBench == null)
                SetState(TechVisualState.Idle);
        }

        private void Start()
        {
            // Preserve idle position if already set by SetTargetBench at spawn time.
            if (lastAssignedBenchId == null)
            {
                idlePosition = transform.position;
                targetDestination = idlePosition;
            }

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            // Create the new reusable donut indicator
            donut = gameObject.AddComponent<DonutProgressIndicator>();

            // Subscribe to bench events immediately (resolve bench in first Update).
            // This avoids the Update/Tick race where TimeManager.Update runs before us.
            TrySubscribeToBench();
        }

        /// <summary>
        /// Finds the bench this technician should be assigned to and subscribes to its
        /// progress events. Also performs a catch‑up so the donut is correct even if
        /// progress events were already fired before we subscribed.
        /// </summary>
        private void TrySubscribeToBench()
        {
            // Resolve assigned bench. Use a fresh scene scan instead of
            // ProductionSystem's cached list: that list is captured in Start() and may
            // predate runtime-created benches (e.g. IsometricSetup.CreateBench), which
            // would make the technician watch the wrong bench and never see ActiveJob.
            Building bench = null;
            if (!IsFreeAgent && EmployeeManager.Instance != null)
            {
                string assignedId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (!string.IsNullOrEmpty(assignedId))
                {
                    var allBenches = FindObjectsByType<Building>();
                    if (allBenches != null)
                    {
                        foreach (var b in allBenches)
                        {
                            if (b != null && b.BuildingId == assignedId) { bench = b; break; }
                        }
                    }
                    if (bench == null && (targetBench != null || progressSubscribedBench != null))
                        Debug.Log($"[Dbg][Tech] {employeeId}: assigned bench '{assignedId}' NOT found in scene ({allBenches.Length} benches found)");
                }
                else if (targetBench != null || progressSubscribedBench != null)
                {
                    // Transition only: a hired employee without an assignment waits
                    // idle instead of stealing another technician's bench.
                    Debug.Log($"[Dbg][Tech] {employeeId}: no bench assigned in EmployeeManager");
                }
            }

            // Only the free_agent placeholder may fall back to any bench. A hired
            // employee without an assignment must stay idle: falling back to
            // benches[0] makes two technicians work the same job and triggers a
            // per-frame re-subscribe loop (log spam).
            if (bench == null && IsFreeAgent)
            {
                if (fallbackBench != null)
                {
                    bench = fallbackBench;
                }
                else
                {
                    var benches = FindObjectsByType<Building>();
                    if (benches != null && benches.Length > 0)
                    {
                        bench = benches[0];
                        fallbackBench = bench;
                    }
                }
            }

            if (bench == null)
            {
                if (progressSubscribedBench != null)
                {
                    progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
                    progressSubscribedBench = null;
                }
                trackedJobId = null;
                if (donut != null && donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding donut (no bench)");
                    donut.HideInstantly();
                }
                targetBench = null;
                return;
            }

            targetBench = bench;
            Vector3 newIdle = GetBenchStandPosition(bench);
            newIdle.y = 0f;
            idlePosition = newIdle;
            if (!string.IsNullOrEmpty(bench.BuildingId))
                lastAssignedBenchId = bench.BuildingId;
            Debug.Log($"[Dbg][Tech] {employeeId} subscribed to bench {bench.BuildingId} (hasJob={bench.ActiveJob != null})");

            // Subscribe / re‑subscribe
            if (bench != progressSubscribedBench)
            {
                if (progressSubscribedBench != null)
                {
                    // The technician no longer works the old bench: release its presence
                    // flag so a leftover job there cannot keep ticking.
                    progressSubscribedBench.SetTechnicianPresent(false);
                    progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
                }

                progressSubscribedBench = bench;

                if (progressSubscribedBench != null)
                {
                    progressSubscribedBench.OnRepairProgressChanged += OnProgressChanged;
                }
            }
        }

        private void Update()
        {
            // ── 1. Keep bench subscription in sync (only when assignment changes) ──
            if (!IsFreeAgent && EmployeeManager.Instance != null)
            {
                string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (assignedBenchId != lastAssignedBenchId)
                {
                    lastAssignedBenchId = assignedBenchId;
                    targetBench = null; // force re-resolve
                    trackedJobId = null; // bench changed; force re-detection of active job
                    TrySubscribeToBench();
                }
            }

            // If no bench found yet, try once more (e.g. ProductionSystem not ready during Start)
            if (targetBench == null)
            {
                if (IsFreeAgent || lastAssignedBenchId != null)
                {
                    TrySubscribeToBench();
                    if (targetBench == null) return;
                }
                else
                {
                    // Hired employee without a bench assignment: wait idle until one is granted.
                    SetState(TechVisualState.Idle);
                    return;
                }
            }

            // ── 2. Reception (intake / checkout) when no cashier is hired ──
            // Without a cashier the technician acts as cashier: he walks to the counter
            // to take the next customer in charge (intake) and later to collect payment
            // (checkout). While at the counter his bench stays idle — TryAutomateJobSelection
            // is gated on CashierManager.IsEmployeeBusy so no new job claims him away.
            bool receptionMode = CashierManager.Instance != null && !CashierManager.Instance.IsIntakeRequired();
            bool inIntake = receptionMode && CashierManager.Instance.IsEmployeeInIntake(employeeId);
            bool inCheckout = receptionMode && CashierManager.Instance.IsEmployeeInCheckout(employeeId);
            bool checkoutStandby = receptionMode && !inIntake && !inCheckout
                && targetBench != null && targetBench.CompletedJob != null;

            if (inIntake || inCheckout || checkoutStandby)
            {
                // The technician is away from the bench: the repair timer must pause.
                if (targetBench != null)
                    targetBench.SetTechnicianPresent(false);

                targetDestination = GetCounterStandPosition();
                targetDestination.y = 0f;
                float receptionStep = speed * Time.deltaTime;
                transform.position = Vector3.MoveTowards(transform.position, targetDestination, receptionStep);

                Vector3 receptionOffset = transform.position - targetDestination;
                receptionOffset.y = 0f;
                float distanceToCounter = receptionOffset.magnitude;

                // Reception timers only start once the technician is physically at the
                // counter — until then the donut stays hidden.
                if (distanceToCounter <= 0.2f && (inIntake || inCheckout))
                    CashierManager.Instance.MarkEmployeeReady(employeeId);

                bool receptionStarted = false;
                if (inIntake)
                    receptionStarted = CashierManager.Instance.IsEmployeeIntakeStarted(employeeId);
                else if (inCheckout)
                    receptionStarted = CashierManager.Instance.IsEmployeeCheckoutStarted(employeeId);

                if (inIntake)
                    UpdateReceptionDonut(receptionStarted, CashierManager.Instance.GetEmployeeIntakeProgress(employeeId));
                else if (inCheckout)
                    UpdateReceptionDonut(receptionStarted, CashierManager.Instance.GetEmployeeCheckoutProgress(employeeId));
                else
                    UpdateReceptionDonut(false, 0f);

                if (distanceToCounter > 0.2f)
                    SetState(TechVisualState.Walking);
                else if (inIntake || inCheckout)
                    SetState(TechVisualState.AtCounter);
                else
                    SetState(TechVisualState.Idle);

                UpdateBenchDevice();
                return;
            }

            // ── 3. Movement & state logic ──
            bool isRepairing = targetBench.ActiveJob != null;
            string currentJobId = isRepairing ? targetBench.ActiveJob.jobId : null;

            trackedJobId = currentJobId;

            // Keep the device icon synced with the assigned bench.
            if (benchDeviceIconParent == null || !benchDeviceIconParent.IsChildOf(targetBench.transform))
            {
                // Clean up old device model when switching benches.
                if (benchDeviceModel != null)
                {
                    Destroy(benchDeviceModel);
                    benchDeviceModel = null;
                }
                benchDeviceIconParent = targetBench.transform.Find("ActiveDeviceIcon");
            }

            // Each technician walks to their own bench (plus a personal offset) instead of a shared waypoint.
            idlePosition.y = 0f;
            if (isRepairing)
            {
                targetDestination = GetBenchStandPosition(targetBench);
                targetDestination.y = 0f;
            }
            else
            {
                targetDestination = idlePosition;
            }

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            Vector3 horizontalOffset = transform.position - targetDestination;
            horizontalOffset.y = 0f;
            float distanceToTarget = horizontalOffset.magnitude;

            if (isRepairing && distanceToTarget <= 0.2f)
            {
                Vector3 pos = GetBenchStandPosition(targetBench);
                pos.y = 0f;
                idlePosition = pos;
                SetState(TechVisualState.Repairing);
            }
            else if (distanceToTarget > 0.2f)
            {
                SetState(TechVisualState.Walking);
            }
            else
            {
                SetState(TechVisualState.Idle);
            }

            // ── 4. Bench presence & donut ──
            // The technician is "present" at the bench only when he is physically there
            // (or idle at it with no job to walk to). While he walks to or away from the
            // bench the repair timer pauses and the donut stays hidden; it catches up with
            // the current job progress as soon as he arrives.
            bool isAtBench = distanceToTarget <= 0.2f;
            targetBench.SetTechnicianPresent(isAtBench);

            if (currentJobId != null)
            {
                if (isAtBench && donut != null && !donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} showing repair donut (arrived at bench, job {currentJobId})");
                    donut.Show();
                    SyncDonutWithCurrentJob();
                }
                else if (!isAtBench && donut != null && donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding repair donut (walking)");
                    donut.HideInstantly();
                }
            }
            else if (donut != null && donut.IsShown && !donut.IsCompleting)
            {
                Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding repair donut (job ended)");
                donut.HideInstantly();
            }

            UpdateBenchDevice();
        }

        /// <summary>
        /// After subscribing (or re‑subscribing) to a bench, reads its current job state
        /// and syncs the donut directly (without routing through OnProgressChanged,
        /// which would fail for partially‑complete jobs since it only shows the donut
        /// when pct &lt; 0.01f).
        /// This handles:
        ///   - First‑frame race between TimeManager.Update and TechnicianVisual.Update
        ///   - Save/Load (no fresh AssignJob event fires, but we catch up)
        ///   - Bench reassignment mid‑repair
        /// </summary>
        private void SyncDonutWithCurrentJob()
        {
            if (donut == null || targetBench == null) return;

            var job = targetBench.ActiveJob;
            if (job != null)
            {
                trackedJobId = job.jobId; // keep the tracker in sync when catching up
                float elapsed = job.baseRepairTime - job.remainingRepairTime;
                float pct = Mathf.Clamp01(elapsed / Mathf.Max(job.baseRepairTime, 0.001f));

                // Make sure donut is visible before setting progress
                if (!donut.IsShown)
                    donut.Show();

                if (pct >= 1f)
                    donut.Complete();
                else
                    donut.SetProgress(pct);
            }
            else
            {
                // No job — hide the donut just in case
                trackedJobId = null;
                if (donut.IsShown)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding donut (sync, no job)");
                    donut.HideInstantly();
                }
            }
        }

        private void SetState(TechVisualState newState)
        {
            bool stateChanged = currentState != newState;
            currentState = newState;
            if (stateChanged)
                Debug.Log($"[Dbg][Tech] {employeeId} state -> {newState}");

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            if (animator != null)
            {
                CharAnimState animatorState = CharAnimState.Idle;
                switch (newState)
                {
                    case TechVisualState.Idle:
                        animatorState = CharAnimState.Idle;
                        break;
                    case TechVisualState.Walking:
                        animatorState = CharAnimState.Walk;
                        break;
                    case TechVisualState.Repairing:
                        animatorState = CharAnimState.Repair;
                        break;
                    case TechVisualState.AtCounter:
                        animatorState = CharAnimState.Repair;
                        break;
                }

                if (animator.State != animatorState)
                    animator.State = animatorState;
            }

            if (newState == TechVisualState.Idle && donut != null && donut.IsShown && !donut.IsCompleting)
            {
                Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding donut (Idle)");
                donut.HideInstantly();
            }
        }

        // ── Device icon helpers ──────────────────────────────────────

        private Vector3 GetCounterStandPosition()
        {
            if (WorkshopLayout.Instance == null || WorkshopLayout.Instance.counterPoint == null)
                return transform.position;
            Vector3 counterPos = WorkshopLayout.Instance.counterPoint.position;
            counterPos.y = 0f;
            return counterPos + new Vector3(0f, 0f, 1.5f);
        }

        private void UpdateReceptionDonut(bool active, float progress)
        {
            if (donut == null) return;
            if (active)
            {
                if (!donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} showing reception donut");
                    donut.Show();
                }
                if (donut.IsShown)
                    donut.SetProgress(Mathf.Clamp01(progress));
            }
            else
            {
                if (donut.IsShown && !donut.IsCompleting)
                {
                    Debug.Log($"[Dbg][Donut] Tech {employeeId} hiding reception donut");
                    donut.HideInstantly();
                }
            }
        }

        private Vector3 GetBenchStandPosition(Building bench)
        {
            if (bench == null) return transform.position;

            var layout = WorkshopLayout.Instance;
            var workPoint = layout != null ? layout.GetWorkbenchWorkPoint(bench.BuildingId) : null;
            Vector3 accessPosition = workPoint != null
                ? workPoint.position
                : (IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.GetWorkbenchApproachPosition(bench.BuildingId)
                    : bench.transform.position + new Vector3(0f, 0f, -0.9f));
            return accessPosition + benchOffset;
        }

        private void UpdateBenchDevice()
        {
            bool hasJob = targetBench != null && targetBench.ActiveJob != null;

            if (hasJob)
            {
                if (benchDeviceModel == null || !benchDeviceModel.activeInHierarchy)
                {
                    if (benchDeviceIconParent != null)
                    {
                        string cat = "Smartphone";
                        if (CustomerManager.Instance != null)
                        {
                            var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                            if (dev != null)
                                cat = dev.category.ToString();
                        }
                        benchDeviceModel = ModelGenerator.CreateDeviceModel(cat);
                        benchDeviceModel.transform.SetParent(benchDeviceIconParent);
                        benchDeviceModel.transform.localPosition = Vector3.zero;
                        benchDeviceModel.transform.localScale = Vector3.one;
                    }
                }

                if (benchDeviceModel != null && CustomerManager.Instance != null)
                {
                    var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                    if (dev != null)
                    {
                        var renderers = benchDeviceModel.GetComponentsInChildren<MeshRenderer>();
                        Color targetColor = GetCategoryColor(dev.category);
                        foreach (var mr in renderers)
                        {
                            if (mr.sharedMaterial != null && mr.sharedMaterial.color.r < 0.2f && mr.sharedMaterial.color.g < 0.2f && mr.sharedMaterial.color.b < 0.2f)
                                continue;
                            mr.sharedMaterial.color = targetColor;
                        }
                    }
                }
            }
            else
            {
                if (benchDeviceModel != null)
                {
                    Destroy(benchDeviceModel);
                    benchDeviceModel = null;
                }
            }
        }

        private Color GetCategoryColor(DeviceCategory category)
        {
            switch (category)
            {
                case DeviceCategory.Smartphone: return new Color(0.1f, 0.5f, 0.9f);
                case DeviceCategory.Laptop: return new Color(0.05f, 0.4f, 0.85f);
                case DeviceCategory.Console: return new Color(0.0f, 0.7f, 0.4f);
                case DeviceCategory.PC: return new Color(0.6f, 0.3f, 0.8f);
                case DeviceCategory.TV: return new Color(0.9f, 0.2f, 0.2f);
                case DeviceCategory.Drone: return new Color(0.3f, 0.7f, 0.7f);
                case DeviceCategory.Smartwatch: return new Color(0.2f, 0.8f, 0.5f);
                case DeviceCategory.Tablette: return new Color(0.7f, 0.4f, 0.6f);
                default: return new Color(0.2f, 0.6f, 1.0f);
            }
        }

        // ── Progress event handler ───────────────────────────────────

        private void OnProgressChanged(float current, float max)
        {
            if (donut == null || max <= 0.001f) return;

            float pct = Mathf.Clamp01(current / max);

            // ── Job just completed → trigger completion animation ─────
            if (pct >= 1f && !donut.IsCompleting)
            {
                Debug.Log($"[Dbg][Donut] Tech {employeeId} repair donut complete");
                donut.Complete();
                return; // don't overwrite the completion with SetProgress
            }

            // ── Ensure donut is visible during active repair ─────────
            // If a new job started while an old completion animation was still running,
            // interrupt it and show the fresh progress immediately.
            if (pct < 1f && donut.IsCompleting)
            {
                donut.Show();
            }

            if (!donut.IsShown && !donut.IsCompleting)
            {
                donut.Show();
            }

            // ── Update progress ──────────────────────────────────────
            donut.SetProgress(pct);
        }

        private void OnDestroy()
        {
            if (progressSubscribedBench != null)
            {
                progressSubscribedBench.SetTechnicianPresent(false);
                progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
            }

            // Clean up any leftover bench device model
            if (benchDeviceModel != null)
            {
                Destroy(benchDeviceModel);
                benchDeviceModel = null;
            }

            // Remove this technician from OcclusionManager if registered
            if (OcclusionManager.Instance != null)
                OcclusionManager.Instance.UnregisterTarget(transform);
        }
    }
}

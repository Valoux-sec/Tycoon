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
        Repairing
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
        private bool wasRepairing;          // tracks ActiveJob null→non-null transitions
        private bool didCatchUp;            // ensures catch-up runs only once after subscription
        private Building fallbackBench;     // cached free-agent fallback

        public TechVisualState CurrentState => currentState;
        public string EmployeeId => employeeId;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        /// <summary>Forces a bench assignment at spawn (avoids one-frame fallback walk).</summary>
        public void SetTargetBench(Building bench)
        {
            targetBench = bench;
            idlePosition = bench.transform.position + benchOffset;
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
            // Resolve assigned bench
            Building bench = null;
            if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
            {
                string assignedId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (!string.IsNullOrEmpty(assignedId))
                {
                    var allBenches = ProductionSystem.Instance?.GetBuildings();
                    if (allBenches != null)
                    {
                        foreach (var b in allBenches)
                        {
                            if (b != null && b.BuildingId == assignedId) { bench = b; break; }
                        }
                    }
                }
            }

            // Fallback for free agent or unassigned employee
            if (bench == null)
            {
                if (fallbackBench != null && fallbackBench != null)
                {
                    bench = fallbackBench;
                }
                else
                {
                    var benches = ProductionSystem.Instance?.GetBuildings();
                    if (benches != null && benches.Length > 0)
                    {
                        bench = benches[0];
                        fallbackBench = bench;
                    }
                }
            }

            if (bench != null)
            {
                targetBench = bench;
                if (!string.IsNullOrEmpty(bench.BuildingId))
                    lastAssignedBenchId = bench.BuildingId;
            }

            // Subscribe / re‑subscribe
            if (bench != progressSubscribedBench)
            {
                if (progressSubscribedBench != null)
                    progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;

                progressSubscribedBench = bench;

                if (progressSubscribedBench != null)
                {
                    progressSubscribedBench.OnRepairProgressChanged += OnProgressChanged;
                    didCatchUp = false; // trigger catch‑up next Update
                }
            }
        }

        private void Update()
        {
            // ── 1. Keep bench subscription in sync (only when assignment changes) ──
            if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
            {
                string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (assignedBenchId != lastAssignedBenchId)
                {
                    lastAssignedBenchId = assignedBenchId;
                    targetBench = null; // force re‑resolve
                    TrySubscribeToBench();
                }
            }

            // If no bench found yet, try once more (e.g. ProductionSystem not ready during Start)
            if (targetBench == null)
            {
                TrySubscribeToBench();
                if (targetBench == null) return;
            }

            // ── 2. Catch‑up: sync donut with current bench state after subscribing ──
            if (!didCatchUp && progressSubscribedBench != null)
            {
                didCatchUp = true;
                SyncDonutWithCurrentJob();
            }

            // ── 3. Movement & state logic ──
            bool isRepairing = targetBench.ActiveJob != null;

            // Detect cancel: was repairing, now not, and donut wasn't completing
            if (wasRepairing && !isRepairing && donut != null && donut.IsShown && !donut.IsCompleting)
            {
                donut.HideInstantly();
            }

            // Show donut immediately when a repair starts AND tech is at the bench.
            // Don't show while walking — SetState(Walking) would hide it immediately,
            // causing a show/hide loop that resets fillAmount to 0 every frame.
            if (isRepairing && donut != null && !donut.IsShown && !donut.IsCompleting)
            {
                float distToBench = Vector3.Distance(transform.position, targetBench.transform.position + benchOffset);
                if (distToBench <= 0.15f) // tech is at the bench
                {
                    donut.Show();
                    // Set initial icon if we have a job
                    if (targetBench.ActiveJob != null && CustomerManager.Instance != null)
                    {
                        var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                        if (dev != null)
                            donut.SetIcon(GetCategoryEmoji(dev.category));
                    }
                }
            }

            wasRepairing = isRepairing;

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
                targetDestination = targetBench.transform.position + benchOffset;
                targetDestination.y = 0f;
            }
            else
            {
                targetDestination = idlePosition;
            }

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            float distanceToTarget = Vector3.Distance(transform.position, targetDestination);

            if (distanceToTarget > 0.1f)
            {
                SetState(TechVisualState.Walking);
            }
            else if (isRepairing)
            {
                Vector3 pos = targetBench.transform.position + benchOffset;
                pos.y = 0f;
                idlePosition = pos;
                SetState(TechVisualState.Repairing);
            }
            else
            {
                SetState(TechVisualState.Idle);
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
                if (donut.IsShown)
                    donut.HideInstantly();
            }
        }

        private void SetState(TechVisualState newState)
        {
            if (currentState == newState) return;
            currentState = newState;

            if (animator == null) return;

            switch (newState)
            {
                case TechVisualState.Idle:
                    animator.State = CharAnimState.Idle;
                    break;
                case TechVisualState.Walking:
                    animator.State = CharAnimState.Walk;
                    break;
                case TechVisualState.Repairing:
                    animator.State = CharAnimState.Repair;
                    break;
            }

            // Hide donut only when entering Idle (no active repair).
            // Walking during an active repair must NOT hide the donut —
            // that would cause a show/hide loop resetting progress each frame.
            if (newState == TechVisualState.Idle && donut != null && !donut.IsCompleting)
            {
                donut.HideInstantly();
            }
        }

        // ── Device icon helpers ──────────────────────────────────────

        /// <summary>Maps repair job category to a readable emoji for the donut center.</summary>
        private string GetCategoryEmoji(DeviceCategory cat)
        {
            switch (cat)
            {
                case DeviceCategory.Smartphone: return "\uD83D\uDCF1"; // 📱
                case DeviceCategory.Laptop:    return "\uD83D\uDCBB"; // 💻
                case DeviceCategory.Console:   return "\uD83C\uDFAE"; // 🎮
                case DeviceCategory.PC:        return "\uD83D\uDDA5\uFE0F"; // 🖥️
                case DeviceCategory.TV:        return "\uD83D\uDCFA"; // 📺
                case DeviceCategory.Drone:     return "\uD83D\uDE81"; // 🚁
                case DeviceCategory.Smartwatch:return "\u231A";       // ⌚
                case DeviceCategory.Tablette:  return "\uD83D\uDCF1"; // 📱
                default:                      return "\uD83D\uDD27"; // 🔧
            }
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
                        DeviceCategory devCat = DeviceCategory.Smartphone;
                        if (CustomerManager.Instance != null)
                        {
                            var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                            if (dev != null)
                            {
                                cat = dev.category.ToString();
                                devCat = dev.category;
                            }
                        }
                        benchDeviceModel = ModelGenerator.CreateDeviceModel(cat);
                        benchDeviceModel.transform.SetParent(benchDeviceIconParent);
                        benchDeviceModel.transform.localPosition = Vector3.zero;
                        benchDeviceModel.transform.localScale = Vector3.one;

                        // Update donut center icon with the task emoji
                        if (donut != null)
                            donut.SetIcon(GetCategoryEmoji(devCat));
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
                donut.Complete();
                return; // don't overwrite the completion with SetProgress
            }

            // ── Ensure donut is visible during active repair ─────────
            // Show if: new job starting (pct ≈ 0), OR donut not shown yet
            // (handles race where technician subscribed after first tick)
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
                progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;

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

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
        private string currentDeviceCategory;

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
        }

        private void Update()
        {
            // Resolve assigned bench (only re-search when assignment changes or bench is null)
            if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
            {
                string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (assignedBenchId != lastAssignedBenchId || targetBench == null)
                {
                    lastAssignedBenchId = assignedBenchId;
                    targetBench = null;
                    if (!string.IsNullOrEmpty(assignedBenchId))
                    {
                        // Use ProductionSystem cache instead of FindObjectsByType (expensive)
                        var allBenches = ProductionSystem.Instance?.GetBuildings();
                        if (allBenches != null)
                        {
                            foreach (var b in allBenches)
                            {
                                if (b != null && b.BuildingId == assignedBenchId) { targetBench = b; break; }
                            }
                        }
                    }
                }
            }

            // Fallback: if no bench assigned yet (free agent), use ProductionSystem cache
            if (targetBench == null)
            {
                var benches = ProductionSystem.Instance?.GetBuildings();
                if (benches != null && benches.Length > 0)
                    targetBench = benches[0];
            }

            // Keep progress ring subscribed to the right bench
            if (targetBench != progressSubscribedBench)
            {
                if (progressSubscribedBench != null)
                    progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
                progressSubscribedBench = targetBench;
                if (progressSubscribedBench != null)
                {
                    progressSubscribedBench.OnRepairProgressChanged += OnProgressChanged;
                    // Detect the device category for the icon
                    DetectDeviceCategory();
                }
            }

            if (targetBench == null) return;

            bool isRepairing = targetBench.ActiveJob != null;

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
            // Always stay on the ground (y=0).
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

            // When repair ends (no longer repairing), hide and reset the donut
            if (newState != TechVisualState.Repairing && donut != null && !isCompleting)
            {
                donut.HideInstantly();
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
                        if (CustomerManager.Instance != null)
                        {
                            var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                            if (dev != null) cat = dev.category.ToString();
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
                            // Use sharedMaterial: model is unique per bench so no side effects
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

        private void OnProgressChanged(float current, float max)
        {
            if (donut == null) return;

            if (!donut.isActiveAndEnabled || !isShown)
            {
                isShown = true;
                isCompleting = false;
                string icon = DonutProgressIndicator.GetRepairIcon();
                if (!string.IsNullOrEmpty(currentDeviceCategory))
                {
                    // Try to parse the category from the string
                    if (System.Enum.TryParse<DeviceCategory>(currentDeviceCategory, out var cat))
                        icon = DonutProgressIndicator.GetIconForCategory(cat);
                }
                donut.Show(icon);
            }

            if (max > 0.001f)
            {
                float pct = Mathf.Clamp01(current / max);
                donut.SetProgress(pct);

                // If the repair just completed, trigger the completion animation
                if (pct >= 1f && !isCompleting)
                {
                    isCompleting = true;
                    donut.Complete();
                }
            }
        }

        private bool isShown;
        private bool isCompleting;

        private void DetectDeviceCategory()
        {
            // Reset state for new job
            isShown = false;
            isCompleting = false;

            if (targetBench == null || targetBench.ActiveJob == null) return;
            if (CustomerManager.Instance == null) return;

            var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
            if (dev != null)
                currentDeviceCategory = dev.category.ToString();
            else
                currentDeviceCategory = "";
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

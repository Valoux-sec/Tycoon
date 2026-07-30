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

        // Unique employee id + personal offset so each tech stands at a different spot near their bench.
        private string employeeId;
        private Vector3 benchOffset = Vector3.zero;

        public TechVisualState CurrentState => currentState;
        public string EmployeeId => employeeId;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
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
            // Fallback idle position (will be overridden once we know the assigned bench).
            idlePosition = transform.position;
            targetDestination = idlePosition;

            var benchVisual = GameObject.Find("RepairBenchVisual");
            if (benchVisual != null)
                benchDeviceIconParent = benchVisual.transform.Find("ActiveDeviceIcon");

            FindBenchDeviceModel();

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();
        }

        private void FindBenchDeviceModel()
        {
            Transform benchIcon = GameObject.Find("RepairBenchVisual")?.transform.Find("ActiveDeviceIcon");
            if (benchIcon != null && benchIcon.childCount > 0)
                benchDeviceModel = benchIcon.GetChild(0).gameObject;
        }

        private void Update()
        {
            // Dynamically find the bench assigned to this employee.
            if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
            {
                string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (!string.IsNullOrEmpty(assignedBenchId))
                {
                    if (targetBench == null || targetBench.BuildingId != assignedBenchId)
                    {
                        var allBenches = FindObjectsByType<Building>(FindObjectsSortMode.None);
                        foreach (var b in allBenches)
                        {
                            if (b.BuildingId == assignedBenchId) { targetBench = b; break; }
                        }
                    }
                }
            }

            // Fallback: if no bench assigned yet (free agent, or before demo controller runs), grab any bench.
            if (targetBench == null)
                targetBench = FindAnyObjectByType<Building>();

            if (targetBench == null) return;

            bool isRepairing = targetBench.ActiveJob != null;

            // Each technician walks to their own bench (plus a personal offset) instead of a shared waypoint.
            if (isRepairing)
                targetDestination = targetBench.transform.position + benchOffset;
            else
                targetDestination = idlePosition;

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            float distanceToTarget = Vector3.Distance(transform.position, targetDestination);

            if (distanceToTarget > 0.1f)
            {
                SetState(TechVisualState.Walking);
            }
            else if (isRepairing)
            {
                // Once arrived at bench, update idle position so they stay nearby when job finishes.
                idlePosition = targetBench.transform.position + benchOffset;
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
                        foreach (var mr in renderers)
                        {
                            if (mr.sharedMaterial != null && mr.sharedMaterial.color.r < 0.2f && mr.sharedMaterial.color.g < 0.2f && mr.sharedMaterial.color.b < 0.2f)
                                continue;
                            var mat = mr.material;
                            mat.color = GetCategoryColor(dev.category);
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
    }
}

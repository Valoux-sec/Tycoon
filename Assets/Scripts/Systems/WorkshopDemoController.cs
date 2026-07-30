using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopDemoController : MonoBehaviour
    {
        [Header("Demo Settings")]
        [SerializeField] private float initialDelay = 1.0f;
        [SerializeField] private bool autoHireTechnician = true;

        private int retryCount = 0;

        private void Start()
        {
            Invoke(nameof(InitializeDemo), initialDelay);
        }

        private void InitializeDemo()
        {
            if (!autoHireTechnician) return;

            if (EmployeeManager.Instance == null) return;

            var candidates = EmployeeManager.Instance.GetCandidatesPool();
            EmployeeData defaultTech = null;

            if (candidates != null && candidates.Count > 0)
            {
                foreach (var c in candidates)
                {
                    if (c != null)
                    {
                        defaultTech = c;
                        break;
                    }
                }
            }

            if (defaultTech == null)
            {
                retryCount++;
                if (retryCount < 5)
                {
                    Invoke(nameof(InitializeDemo), 0.5f);
                }
                return;
            }

            var bench = FindAnyObjectByType<Building>();
            if (bench == null) return;

            // Hire if not already hired
            var hired = EmployeeManager.Instance.GetHiredEmployees();
            if (!hired.Contains(defaultTech))
            {
                EmployeeManager.Instance.HireEmployee(defaultTech);
            }

            // Assign to bench if not already assigned
            if (string.IsNullOrEmpty(bench.AssignedEmployeeId))
            {
                EmployeeManager.Instance.AssignToBench(defaultTech.id, bench.BuildingId);
                bench.SetAssignedEmployee(defaultTech.id);
                Debug.Log($"Demo: {defaultTech.employeeName} assigned to repair bench.");
            }
        }
    }
}

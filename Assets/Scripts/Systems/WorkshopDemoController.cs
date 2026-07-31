using UnityEngine;
using ElectronicsRepairTycoon.Managers;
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

            // Hire the default tech — auto-assignment to a free bench is handled by EmployeeManager.
            var hired = EmployeeManager.Instance.GetHiredEmployees();
            if (!hired.Exists(e => e != null && e.id == defaultTech.id))
            {
                EmployeeManager.Instance.HireEmployee(defaultTech);
            }
        }
    }
}

using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Tracks hired employees, salary payout intervals, and workspace assignments.
    /// </summary>
    public class EmployeeManager : MonoBehaviour, ITickable, ISaveable
    {
        public static EmployeeManager Instance { get; private set; }

        [Header("Hiring Candidates Pool")]
        [SerializeField] private List<EmployeeData> candidatesPool = new List<EmployeeData>();

        private List<EmployeeData> hiredEmployees = new List<EmployeeData>();
        
        // Maps Employee Id to assigned Bench GameObject/Id
        private Dictionary<string, string> assignments = new Dictionary<string, string>();

        [Header("Salary Settings")]
        [Tooltip("Seconds between salary payments (one game day).")]
        [SerializeField] private float salaryIntervalSeconds = 60f; // One game day
        private float salaryTimer = 0f;

        public event Action OnEmployeesChanged;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);

            // Ensure the candidate pool is never null, even if the serialized field was cleared.
            if (candidatesPool == null)
            {
                candidatesPool = new List<EmployeeData>();
            }
        }

        private void Start()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.RegisterTickable(this);
            }
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.UnregisterTickable(this);
            }
        }

        public bool HireEmployee(EmployeeData employee)
        {
            if (employee == null) return false;
            if (hiredEmployees.Contains(employee)) return false;
            if (hiredEmployees.Exists(e => e.id == employee.id))
            {
                Debug.LogWarning($"Employee with id {employee.id} is already hired.");
                return false;
            }

            hiredEmployees.Add(employee);
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }

            // Auto-assign to the first available bench without an employee.
            AutoAssignToFreeBench(employee);

            OnEmployeesChanged?.Invoke();
            Debug.Log($"Hired employee: {employee.employeeName}");
            return true;
        }

        /// <summary>
        /// Finds an unlocked bench with no assigned employee and assigns the given employee to it.
        /// </summary>
        private void AutoAssignToFreeBench(EmployeeData employee)
        {
            if (employee == null) return;
            var benches = FindObjectsByType<Buildings.Building>();
            foreach (var bench in benches)
            {
                if (!bench.IsUnlocked) continue;
                if (!string.IsNullOrEmpty(bench.AssignedEmployeeId)) continue;
                AssignToBench(employee.id, bench.BuildingId);
                bench.SetAssignedEmployee(employee.id);
                Debug.Log($"Auto-assigned {employee.employeeName} to bench {bench.BuildingId}.");
                return;
            }
        }

        /// <summary>
        /// Clears all hired employees. Used during save load to rebuild from progression data.
        /// </summary>
        public void ClearHiredEmployees()
        {
            hiredEmployees.Clear();
            assignments.Clear();
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(0);
            }
            OnEmployeesChanged?.Invoke();
        }

        public void FireEmployee(EmployeeData employee)
        {
            if (employee == null || !hiredEmployees.Contains(employee)) return;

            hiredEmployees.Remove(employee);
            assignments.Remove(employee.id);

            // Clear any bench that was assigned to this employee to avoid ghost employee bonuses.
            ClearBenchAssignment(employee.id);

            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }
            OnEmployeesChanged?.Invoke();
            Debug.Log($"Fired employee: {employee.employeeName}");
        }

        /// <summary>
        /// Finds any building currently assigned to the given employee and clears it.
        /// </summary>
        private void ClearBenchAssignment(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return;

            var benches = FindObjectsByType<Buildings.Building>();
            foreach (var bench in benches)
            {
                if (bench.AssignedEmployeeId == employeeId)
                {
                    bench.SetAssignedEmployee(null);
                }
            }
        }

        public void AssignToBench(string employeeId, string benchId)
        {
            if (string.IsNullOrEmpty(employeeId)) return;

            // Remove prior assignment for this bench or employee
            string existingEmp = GetEmployeeAssignedToBench(benchId);
            if (!string.IsNullOrEmpty(existingEmp))
            {
                assignments.Remove(existingEmp);
            }

            assignments[employeeId] = benchId;
            OnEmployeesChanged?.Invoke();
        }

        public string GetEmployeeAssignedToBench(string benchId)
        {
            foreach (var pair in assignments)
            {
                if (pair.Value == benchId) return pair.Key;
            }
            return null;
        }

        public string GetBenchAssignedToEmployee(string employeeId)
        {
            if (assignments.TryGetValue(employeeId, out string benchId))
            {
                return benchId;
            }
            return null;
        }

        public List<EmployeeData> GetHiredEmployees() => hiredEmployees;
        public List<EmployeeData> GetCandidatesPool() => candidatesPool;

        public EmployeeData GetEmployeeById(string id)
        {
            var hired = hiredEmployees.Find(e => e.id == id);
            if (hired != null) return hired;
            return candidatesPool?.Find(e => e != null && e.id == id);
        }

        /// <summary>
        /// Periodic tick used to pay employee salaries.
        /// </summary>
        public void Tick(float deltaTime)
        {
            salaryTimer += deltaTime;
            if (salaryTimer >= salaryIntervalSeconds)
            {
                salaryTimer -= salaryIntervalSeconds;
                PaySalaries();
            }
        }

        /// <summary>
        /// Deducts daily wages for all hired employees. Fires employees if the shop cannot pay.
        /// </summary>
        private void PaySalaries()
        {
            if (hiredEmployees.Count == 0) return;

            double totalWages = 0;
            foreach (var emp in hiredEmployees)
            {
                totalWages += emp.dailyWage;
            }

            if (MoneyManager.Instance != null)
            {
                if (!MoneyManager.Instance.TrySpendMoney(totalWages))
                {
                    Debug.LogWarning("Not enough funds to pay salaries! Some employees may leave.");
                    // If we can't pay, fire the most expensive employee to avoid soft-lock.
                    EmployeeData mostExpensive = null;
                    double maxWage = 0;
                    foreach (var emp in hiredEmployees)
                    {
                        if (emp.dailyWage > maxWage)
                        {
                            maxWage = emp.dailyWage;
                            mostExpensive = emp;
                        }
                    }
                    if (mostExpensive != null)
                    {
                        FireEmployee(mostExpensive);
                    }
                    return;
                }
            }

            Debug.Log($"Paid {totalWages}€ in daily salaries to {hiredEmployees.Count} employees.");
        }

        #region ISaveable Implementation

        public void SaveState(SaveData saveData)
        {
            saveData.hiredEmployees.Clear();
            foreach (var emp in hiredEmployees)
            {
                saveData.hiredEmployees.Add(new EmployeeSaveState
                {
                    employeeId = emp.id,
                    employeeName = emp.employeeName,
                    level = emp.level,
                    assignedBenchId = GetBenchAssignedToEmployee(emp.id)
                });
            }
        }

        public void LoadState(SaveData saveData)
        {
            hiredEmployees.Clear();
            assignments.Clear();

            var savedEmps = saveData.hiredEmployees ?? new List<EmployeeSaveState>();
            foreach (var eState in savedEmps)
            {
                if (string.IsNullOrEmpty(eState.employeeId)) continue;

                EmployeeData template = candidatesPool?.Find(candidate => candidate != null && candidate.id == eState.employeeId);

                // If not in the base pool, rebuild the dynamic progression technician
                if (template == null && ProgressionManager.Instance != null && ProgressionManager.Instance.content != null)
                {
                    var def = ProgressionManager.Instance.content.technicianRoles.Find(t => t.id == eState.employeeId);
                    if (def != null)
                    {
                        template = ScriptableObject.CreateInstance<EmployeeData>();
                        template.id = def.id;
                        template.employeeName = def.roleName;
                        template.level = 1;
                        template.dailyWage = def.dailyWage;
                        template.speedMultiplier = def.baseSpeed;
                        template.qualityBonus = def.baseQuality;
                        template.specialization = def.specialization;
                    }
                }

                if (template == null) continue;

                // Always create a runtime copy so saved level/name are honored and the asset isn't mutated.
                EmployeeData data = ScriptableObject.CreateInstance<EmployeeData>();
                data.id = template.id;
                data.employeeName = string.IsNullOrEmpty(eState.employeeName) ? template.employeeName : eState.employeeName;
                data.level = eState.level > 0 ? eState.level : template.level;
                data.dailyWage = template.dailyWage;
                data.speedMultiplier = template.speedMultiplier;
                data.qualityBonus = template.qualityBonus;
                data.specialization = template.specialization;

                hiredEmployees.Add(data);
                if (!string.IsNullOrEmpty(eState.assignedBenchId))
                {
                    assignments[data.id] = eState.assignedBenchId;
                }
            }

            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.SetEmployeesCount(hiredEmployees.Count);
            }
            OnEmployeesChanged?.Invoke();
        }

        #endregion
    }
}

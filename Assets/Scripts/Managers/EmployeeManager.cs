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

        /// <summary>ID of the placeholder technician that runs the shop before anyone is hired.</summary>
        public const string FreeAgentId = "free_agent";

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

            // Auto-assign technicians to the first available bench; cashiers work the
            // reception counter and never occupy a bench.
            if (employee.roleType == EmployeeRoleType.Technician)
            {
                AutoAssignToFreeBench(employee);
            }

            OnEmployeesChanged?.Invoke();
            Debug.Log($"Hired employee: {employee.employeeName} ({employee.id}, role={employee.roleId})");
            return true;
        }

        /// <summary>
        /// Finds an unlocked bench with no assigned employee and assigns the given employee to it.
        /// </summary>
        private void AutoAssignToFreeBench(EmployeeData employee)
        {
            if (employee == null || employee.roleType != EmployeeRoleType.Technician) return;
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var bench in benches)
            {
                if (!bench.IsUnlocked) continue;
                if (!string.IsNullOrEmpty(bench.AssignedEmployeeId) && bench.AssignedEmployeeId != FreeAgentId) continue;
                AssignToBench(employee.id, bench.BuildingId);
                Debug.Log($"Auto-assigned {employee.employeeName} ({employee.id}) to bench {bench.BuildingId}.");
                return;
            }
        }

        /// <summary>
        /// Reassigns any hired employee that lost its bench (empty or stale assignment).
        /// Also repairs the dict vs Building-field desync: when a bench is created at
        /// runtime AFTER save load, LoadState records the assignment in the dict but
        /// cannot set the (not-yet-existing) Building component, so the bench's
        /// AssignedEmployeeId stays empty. Called after save load and after new benches
        /// are created at runtime.
        /// </summary>
        public void EnsureAllHiredEmployeesAssigned()
        {
            if (hiredEmployees == null) return;

            // B3 fix: first clean up benches with orphan assignedEmployeeId (employee not in hiredEmployees).
            // This prevents benches from staying "occupied" by an employee that doesn't exist.
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var bench in benches)
            {
                if (bench == null || !bench.IsUnlocked || string.IsNullOrEmpty(bench.AssignedEmployeeId)) continue;
                if (bench.AssignedEmployeeId == FreeAgentId) continue; // free_agent is special

                bool hasEmployee = hiredEmployees.Exists(e => e != null && e.id == bench.AssignedEmployeeId);
                if (!hasEmployee)
                {
                    Debug.LogWarning($"[B3] EnsureAllHiredEmployeesAssigned: bench {bench.BuildingId} had orphan assignedEmployeeId '{bench.AssignedEmployeeId}' — clearing.");
                    bench.SetAssignedEmployee(null);
                }
            }

            foreach (var emp in hiredEmployees)
            {
                if (emp == null || emp.roleType != EmployeeRoleType.Technician) continue;
                string benchId = GetBenchAssignedToEmployee(emp.id);
                if (IsEmployeeProperlyAssigned(emp.id, benchId)) continue;

                // Reconcile from the Building field: a bench can still reference this employee
                // even when the dict entry is missing (e.g. the save persisted the bench's
                // assignedEmployeeId while the employee's assignedBenchId was empty, or the
                // entry was dropped during the load race). Restore the mapping instead of
                // leaving the bench "occupied" by an employee that cannot be resolved.
                if (TryRestoreAssignmentFromBuilding(emp.id)) continue;

                if (!string.IsNullOrEmpty(benchId))
                    assignments.Remove(emp.id);
                AutoAssignToFreeBench(emp);
            }
        }

        /// <summary>
        /// If an unlocked bench still references the given employee, restore the dict mapping.
        /// </summary>
        private bool TryRestoreAssignmentFromBuilding(string employeeId)
        {
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var b in benches)
            {
                if (b != null && b.IsUnlocked && b.AssignedEmployeeId == employeeId)
                {
                    assignments[employeeId] = b.BuildingId;
                    Debug.Log($"Restored assignment {employeeId} to bench {b.BuildingId} from Building field.");
                    return true;
                }
            }
            return false;
        }

        /// <summary>Returns true if a Building with the given ID exists AND has the employee assigned to it.</summary>
        private bool IsEmployeeProperlyAssigned(string employeeId, string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return false;
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var b in benches)
            {
                if (b != null && b.BuildingId == benchId)
                    return b.AssignedEmployeeId == employeeId;
            }
            return false;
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

            var benches = Buildings.Building.ActiveBuildings;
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

            // 1. Release this employee's previous bench (if any)
            string previousBenchId = GetBenchAssignedToEmployee(employeeId);
            if (!string.IsNullOrEmpty(previousBenchId) && previousBenchId != benchId)
            {
                SetBenchEmployee(previousBenchId, null);
            }

            // 2. Release the target bench from any previous employee
            string existingEmp = GetEmployeeAssignedToBench(benchId);
            if (!string.IsNullOrEmpty(existingEmp) && existingEmp != employeeId)
            {
                assignments.Remove(existingEmp);
                SetBenchEmployee(benchId, null);
            }

            // 3. Assign in the manager
            assignments[employeeId] = benchId;

            // 4. Synchronize the Building component
            SetBenchEmployee(benchId, employeeId);

            OnEmployeesChanged?.Invoke();
        }

        /// <summary>Sets the employee assigned to a bench by BuildingId (or clears it if employeeId is null).</summary>
        private void SetBenchEmployee(string benchId, string employeeId)
        {
            if (string.IsNullOrEmpty(benchId)) return;
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var b in benches)
            {
                if (b.BuildingId == benchId)
                {
                    b.SetAssignedEmployee(employeeId);
                    break;
                }
            }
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

        /// <summary>
        /// Returns true if there is at least one unlocked bench with a currently hired employee assigned.
        /// This is used to decide whether customers are allowed to enter/approach the counter.
        /// </summary>
        public bool IsAnyTechnicianAvailable()
        {
            var benches = Buildings.Building.ActiveBuildings;
            foreach (var bench in benches)
            {
                if (!bench.IsUnlocked)
                    continue;

                // free_agent counts as a technician only while no real employees are hired
                if (bench.AssignedEmployeeId == FreeAgentId)
                    return true;

                if (!string.IsNullOrEmpty(bench.AssignedEmployeeId))
                {
                    var emp = hiredEmployees.Find(e => e.id == bench.AssignedEmployeeId);
                    if (emp != null) return true;
                }

                // Fallback: the manager dict is authoritative even when the Building
                // field is stale (bench created at runtime after LoadState couldn't
                // set it). Trust the dict + actual bench existence.
                string empId = GetEmployeeAssignedToBench(bench.BuildingId);
                if (!string.IsNullOrEmpty(empId) && hiredEmployees.Exists(e => e.id == empId))
                    return true;
            }
            return false;
        }

        public List<EmployeeData> GetHiredEmployees() => hiredEmployees;
        public List<EmployeeData> GetCandidatesPool() => candidatesPool;

        /// <summary>
        /// Replaces the hire candidate pool. Used at bootstrap to restore defaults
        /// when the serialized pool was cleared.
        /// </summary>
        public void SetCandidatesPool(List<EmployeeData> pool)
        {
            candidatesPool = pool ?? new List<EmployeeData>();
        }

        public int GetHiredTechnicianCount()
        {
            if (hiredEmployees == null) return 0;
            int count = 0;
            foreach (var emp in hiredEmployees)
            {
                if (emp != null && emp.roleType == EmployeeRoleType.Technician) count++;
            }
            return count;
        }

        public int GetHiredCashierCount()
        {
            if (hiredEmployees == null) return 0;
            int count = 0;
            foreach (var emp in hiredEmployees)
            {
                if (emp != null && emp.roleType == EmployeeRoleType.Cashier) count++;
            }
            return count;
        }

        public EmployeeData GetEmployeeById(string id)
        {
            var hired = hiredEmployees.Find(e => e.id == id);
            if (hired != null) return hired;
            return candidatesPool?.Find(e => e != null && e.id == id);
        }

        /// <summary>
        /// Resolves the employee id actually assigned to a bench, preferring the manager
        /// dict and falling back to the Building field (runtime benches created after a
        /// save load may only carry the field).
        /// </summary>
        public string ResolveBenchEmployee(Buildings.Building bench)
        {
            if (bench == null) return null;
            string employeeId = GetEmployeeAssignedToBench(bench.BuildingId);
            if (string.IsNullOrEmpty(employeeId)) employeeId = bench.AssignedEmployeeId;
            return employeeId;
        }

        /// <summary>
        /// True when an unlocked bench has an assigned, currently-hired employee. The
        /// free_agent placeholder counts as staffed only while no real employee is hired.
        /// </summary>
        public bool IsBenchStaffed(Buildings.Building bench)
        {
            if (bench == null || !bench.IsUnlocked) return false;
            string employeeId = ResolveBenchEmployee(bench);
            if (string.IsNullOrEmpty(employeeId)) return false;
            if (employeeId == FreeAgentId)
            {
                return hiredEmployees == null || hiredEmployees.Count == 0;
            }
            return hiredEmployees != null && hiredEmployees.Exists(e => e != null && e.id == employeeId);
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

        public int SaveLoadOrder => SaveOrder.Employees;

        public void SaveState(SaveData saveData)
        {
            saveData.hiredEmployees.Clear();
            foreach (var emp in hiredEmployees)
            {
                saveData.hiredEmployees.Add(new EmployeeSaveState
                {
                    employeeId = emp.id,
                    roleId = emp.roleId,
                    employeeName = emp.employeeName,
                    level = emp.level,
                    roleTypeIndex = (int)emp.roleType,
                    assignedBenchId = GetBenchAssignedToEmployee(emp.id),
                    dailyWage = emp.dailyWage,
                    speedMultiplier = emp.speedMultiplier,
                    qualityBonus = emp.qualityBonus,
                    specializationIndex = (int)emp.specialization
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

                string savedRoleId = eState.roleId;
                EmployeeData template = candidatesPool?.Find(candidate => candidate != null && candidate.id == eState.employeeId);

                if (string.IsNullOrEmpty(savedRoleId) && ProgressionManager.Instance != null && ProgressionManager.Instance.content != null)
                {
                    var matchingRole = ProgressionManager.Instance.content.technicianRoles.Find(role =>
                        role.id == eState.employeeId || eState.employeeId.StartsWith(role.id + "_"));
                    if (matchingRole != null)
                        savedRoleId = matchingRole.id;
                }

                // If not in the base pool, rebuild the dynamic progression employee.
                if (template == null && ProgressionManager.Instance != null && ProgressionManager.Instance.content != null)
                {
                    if (!string.IsNullOrEmpty(savedRoleId))
                    {
                        var cDef = ProgressionManager.Instance.content.cashierRoles.Find(c => c.id == savedRoleId);
                        if (cDef != null)
                        {
                            template = ScriptableObject.CreateInstance<EmployeeData>();
                            template.id = cDef.id;
                            template.roleId = cDef.id;
                            template.employeeName = cDef.roleName;
                            template.level = 1;
                            template.dailyWage = cDef.dailyWage;
                            template.speedMultiplier = cDef.intakeSpeed;
                            template.qualityBonus = 1f;
                            template.specialization = DeviceCategory.Smartphone;
                            template.roleType = EmployeeRoleType.Cashier;
                        }
                        else
                        {
                            var tDef = ProgressionManager.Instance.content.technicianRoles.Find(t => t.id == savedRoleId);
                            if (tDef != null)
                            {
                                template = ScriptableObject.CreateInstance<EmployeeData>();
                                template.id = tDef.id;
                                template.roleId = tDef.id;
                                template.employeeName = tDef.roleName;
                                template.level = 1;
                                template.dailyWage = tDef.dailyWage;
                                template.speedMultiplier = tDef.baseSpeed;
                                template.qualityBonus = tDef.baseQuality;
                                template.specialization = tDef.specialization;
                            }
                        }
                    }
                }

                // If no template exists yet (the candidates pool may not be populated if
                // LoadGame runs before data initialization), rebuild a minimal employee from
                // the save state so hired employees and bench assignments are never dropped.
                if (template == null)
                {
                    template = ScriptableObject.CreateInstance<EmployeeData>();
                    template.id = eState.employeeId;
                    template.roleId = savedRoleId;
                    template.employeeName = string.IsNullOrEmpty(eState.employeeName) ? eState.employeeId : eState.employeeName;
                    template.level = Mathf.Max(1, eState.level);
                    template.dailyWage = 40;
                    template.speedMultiplier = 1f;
                    template.qualityBonus = 1f;
                    template.specialization = DeviceCategory.Smartphone;
                    template.roleType = (EmployeeRoleType)Mathf.Clamp(eState.roleTypeIndex, 0, 1);
                }

                // Always create a runtime copy so saved level/name are honored and the asset isn't mutated.
                EmployeeData data = ScriptableObject.CreateInstance<EmployeeData>();
                data.id = eState.employeeId;
                data.roleId = string.IsNullOrEmpty(savedRoleId) ? template.roleId : savedRoleId;
                data.employeeName = string.IsNullOrEmpty(eState.employeeName) ? template.employeeName : eState.employeeName;
                data.level = eState.level > 0 ? eState.level : template.level;
                data.dailyWage = eState.dailyWage > 0 ? eState.dailyWage : template.dailyWage;
                data.speedMultiplier = eState.speedMultiplier > 0 ? eState.speedMultiplier : template.speedMultiplier;
                data.qualityBonus = eState.qualityBonus > 0 ? eState.qualityBonus : template.qualityBonus;
                data.specialization = Enum.IsDefined(typeof(DeviceCategory), eState.specializationIndex)
                    ? (DeviceCategory)eState.specializationIndex
                    : template.specialization;
                bool isCashierRole = ProgressionManager.Instance != null && ProgressionManager.Instance.content != null
                    && ProgressionManager.Instance.content.cashierRoles.Exists(c => c.id == data.roleId);
                data.roleType = isCashierRole
                    ? EmployeeRoleType.Cashier
                    : (EmployeeRoleType)Mathf.Clamp(eState.roleTypeIndex, 0, 1);

                // Legacy employees (old candidate-pool assets) have no roleId and match no
                // role by id. Treat them as the base hireable role so they remain improvable
                // through the promotion chain; this also self-heals the next save.
                if (string.IsNullOrEmpty(data.roleId) && ProgressionManager.Instance != null)
                {
                    var baseRole = ProgressionManager.Instance.GetHireableTechnicianRole();
                    if (baseRole != null) data.roleId = baseRole.id;
                }

                hiredEmployees.Add(data);
                if (!string.IsNullOrEmpty(eState.assignedBenchId))
                {
                    assignments[data.id] = eState.assignedBenchId;
                    SetBenchEmployee(eState.assignedBenchId, data.id);
                }
            }

            // Reconcile with the saved building list: an employee can be referenced by a bench's
            // assignedEmployeeId even when its own assignedBenchId is empty (both sides are
            // persisted independently). Restore the mapping so the employee is never left
            // unassigned while its bench looks occupied.
            var savedBuildings = saveData.buildings ?? new List<BuildingSaveState>();
            foreach (var emp in hiredEmployees)
            {
                if (assignments.ContainsKey(emp.id)) continue;
                var benchState = savedBuildings.Find(b =>
                    b != null && !string.IsNullOrEmpty(b.buildingId) && b.assignedEmployeeId == emp.id);
                if (benchState == null) continue;
                assignments[emp.id] = benchState.buildingId;
                SetBenchEmployee(benchState.buildingId, emp.id);
                Debug.Log($"Restored assignment {emp.employeeName} ({emp.id}) to bench {benchState.buildingId} from saved building data.");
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

using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Save;
using System;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Buildings
{
    /// <summary>
    /// Workstation that accepts and processes individual RepairJobs.
    /// Factors in active tools (upgrades) and assigned technicians (employees).
    /// </summary>
    public class Building : MonoBehaviour, ITickable, ISaveable
    {
        [Header("Data & Configuration")]
        [SerializeField] private BuildingData buildingData;
        [SerializeField] private string buildingId = "bench_main";

        [Header("Runtime State")]
        [SerializeField] private bool isUnlocked = true;

        private RepairJob activeJob = null;
        private string assignedEmployeeId = null;
        private WorkbenchDef workbenchTier = null;

        // Fast lookup of customers whose devices are currently being repaired on any bench.
        private static HashSet<string> customersInRepair = new HashSet<string>();

        // Custom events for UI updates
        public event Action<Building> OnWorkstationStateChanged;
        public event Action<float, float> OnRepairProgressChanged; // current time, max time
        public event Action<Building> OnRepairCompleted;
        public static event Action<Building> OnAnyRepairCompleted;
        public static event Action<Building> OnAnyRepairStarted;

        public BuildingData Data => buildingData;
        public bool IsUnlocked => isUnlocked;
        public RepairJob ActiveJob => activeJob;
        public double LastCompletedPayout { get; private set; }
        public RepairJob PendingQuote => activeJob;
        public string AssignedEmployeeId => assignedEmployeeId;
        public string BuildingId => buildingData != null ? buildingData.id : buildingId;

        /// <summary>Overrides the serialized buildingId at runtime (used when created procedurally).</summary>
        public void SetBuildingId(string id) { buildingId = id; }

        private void Start()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.RegisterTickable(this);
            }
            RefreshWorkbenchTier();
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnWorkbenchUpgraded += OnWorkbenchUpgraded;
                ProgressionManager.Instance.OnProgressionChanged += OnProgressionChanged;
            }
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.UnregisterTickable(this);
            }
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnWorkbenchUpgraded -= OnWorkbenchUpgraded;
                ProgressionManager.Instance.OnProgressionChanged -= OnProgressionChanged;
            }
        }

        private void OnWorkbenchUpgraded(string benchId, int level)
        {
            if (benchId == BuildingId) RefreshWorkbenchTier();
        }

        private void OnProgressionChanged()
        {
            RefreshWorkbenchTier();
        }

        /// <summary>
        /// Re-resolves the bench tier (upgrade ladder level) from ProgressionManager.
        /// Called on Start, after save load, and whenever the bench is upgraded.
        /// </summary>
        public void RefreshWorkbenchTier()
        {
            if (ProgressionManager.Instance != null)
                workbenchTier = ProgressionManager.Instance.GetWorkbenchTier(BuildingId);
        }

        /// <summary>
        /// Logic tick dispatched by TimeManager.
        /// </summary>
        public void Tick(float deltaTime)
        {
            if (!isUnlocked)
            {
                return;
            }

            // If idle, look for a waiting job in the queue automatically
            if (activeJob == null)
            {
                TryAutomateJobSelection();
                if (activeJob == null)
                {
                    return;
                }
            }

            // Calculate total speed multiplier
            float totalSpeedModifier = 1.0f;

            // 1. Upgrade bonuses
            if (UpgradeManager.Instance != null)
            {
                totalSpeedModifier += UpgradeManager.Instance.GetTotalSpeedBonus();
            }

            // 2. Assigned employee bonuses
            if (EmployeeManager.Instance != null && !string.IsNullOrEmpty(assignedEmployeeId))
            {
                var emp = EmployeeManager.Instance.GetEmployeeById(assignedEmployeeId);
                if (emp != null)
                {
                    totalSpeedModifier += (emp.speedMultiplier - 1.0f);
                }
            }

            // 3. Workbench tier bonus (upgraded benches repair faster)
            if (workbenchTier != null)
            {
                totalSpeedModifier += (workbenchTier.speedMultiplier - 1.0f);
            }

            // Clamp speed so a negative or zero multiplier cannot halt or reverse progress.
            totalSpeedModifier = Mathf.Max(0.1f, totalSpeedModifier);

            // Progress the job
            activeJob.remainingRepairTime -= deltaTime * totalSpeedModifier;
            OnRepairProgressChanged?.Invoke(activeJob.baseRepairTime - activeJob.remainingRepairTime, activeJob.baseRepairTime);

            if (activeJob.remainingRepairTime <= 0)
            {
                CompleteRepair();
            }
        }

        /// <summary>
        /// Assigns a waiting repair job to this workbench.
        /// </summary>
        public bool AssignJob(RepairJob job)
        {
            if (activeJob != null || job == null || job.state != RepairState.Waiting) return false;

            if (StockManager.Instance != null && CustomerManager.Instance != null)
            {
                var device = CustomerManager.Instance.FindDeviceDataByName(job.deviceDataId);
                string reservedPartId = job.requiredPartId;
                double stockCost = job.materialCost;
                if (device != null && string.IsNullOrEmpty(reservedPartId)
                    && !StockManager.Instance.TryReserveForCategory(device.category, out reservedPartId, out stockCost))
                {
                    Debug.LogWarning($"[Dbg][Stock] Affectation refusée : aucune pièce disponible pour {device.category}.");
                    return false;
                }
                if (device != null && !string.IsNullOrEmpty(reservedPartId))
                {
                    job.requiredPartId = reservedPartId;
                    job.materialCost = stockCost;
                }
            }

            activeJob = job;
            activeJob.state = RepairState.InProgress;
            if (!string.IsNullOrEmpty(activeJob.customerId))
            {
                customersInRepair.Add(activeJob.customerId);
            }
            OnWorkstationStateChanged?.Invoke(this);
            OnRepairProgressChanged?.Invoke(0, activeJob.baseRepairTime);
            OnAnyRepairStarted?.Invoke(this);
            Debug.Log($"[Dbg][Repair] {BuildingId} AssignJob {job.deviceDataId} (jobId {job.jobId}) for customer {job.customerId}, duration {job.baseRepairTime}s");
            return true;
        }

        /// <summary>
        /// Clears the workbench, returning any active job to waiting state.
        /// Note: does NOT fire OnRepairProgressChanged — that would confuse TechnicianVisual
        /// (which would interpret (0,1) as either a new job or a spurious reset).
        /// Instead, TechnicianVisual detects the cancel by monitoring ActiveJob in Update().
        /// </summary>
        public void CancelRepair()
        {
            if (activeJob == null) return;

            Debug.Log($"[Dbg][Repair] {BuildingId} CancelRepair job {activeJob.jobId} ({activeJob.deviceDataId}) for customer {activeJob.customerId}");
            if (!string.IsNullOrEmpty(activeJob.customerId))
            {
                customersInRepair.Remove(activeJob.customerId);
            }
            if (StockManager.Instance != null && !string.IsNullOrEmpty(activeJob.requiredPartId))
            {
                StockManager.Instance.ReturnReservedPart(activeJob.requiredPartId);
            }

            activeJob.state = RepairState.Waiting;
            activeJob.remainingRepairTime = activeJob.baseRepairTime;
            activeJob = null;

            OnWorkstationStateChanged?.Invoke(this);
            // OnRepairProgressChanged deliberately NOT fired here
        }

        /// <summary>
        /// Completes the assigned repair job, adds payouts, and clears the bench.
        /// </summary>
        private void CompleteRepair()
        {
            if (activeJob == null) return;

            activeJob.state = RepairState.Completed;
            Debug.Log($"[Dbg][Repair] {BuildingId} CompleteRepair job {activeJob.jobId} ({activeJob.deviceDataId}) for customer {activeJob.customerId}");

            // Fetch device details
            DeviceData device = null;
            if (CustomerManager.Instance != null)
            {
                device = CustomerManager.Instance.FindDeviceDataByName(activeJob.deviceDataId);
            }

            double payout = activeJob.quotedPrice > 0d ? activeJob.quotedPrice : activeJob.repairPrice;
            var customer = CustomerManager.Instance != null
                ? CustomerManager.Instance.GetCustomerById(activeJob.customerId)
                : null;
            double baseMaterialCost = 0.0;
            if (device != null)
            {
                baseMaterialCost = Math.Min(device.difficulty * 5.0, payout * 0.5);
            }

            // The accepted quote is already the customer-adjusted billed amount. Legacy jobs
            // have quotedPrice equal to repairPrice and remain compatible.
            double billedPayout = payout;

            // Deduct material cost from the payout rather than requiring upfront funds.
            // Cap the cost so the player always earns a net profit and never gets soft-locked.
            double materialCost = activeJob.materialCost > 0d
                ? activeJob.materialCost
                : baseMaterialCost;
            materialCost = Math.Min(materialCost, billedPayout * 0.5);
            activeJob.materialCost = materialCost;
            double netPayout = billedPayout - materialCost;

            int xpReward = device != null ? device.xpReward : 15;
            float reputationReward = device != null ? device.reputationReward : 1.5f;
            if (customer != null)
            {
                reputationReward *= Mathf.Max(0.1f, customer.reputationRewardMultiplier);
            }

            // Apply aggregate quality multiplier from upgrades and employees
            float qualityModifier = 1.0f;
            if (UpgradeManager.Instance != null)
            {
                qualityModifier += UpgradeManager.Instance.GetTotalQualityBonus();
            }
            if (EmployeeManager.Instance != null && !string.IsNullOrEmpty(assignedEmployeeId))
            {
                var emp = EmployeeManager.Instance.GetEmployeeById(assignedEmployeeId);
                if (emp != null)
                {
                    qualityModifier += (emp.qualityBonus - 1.0f);
                }
            }

            // Bench tier quality bonus (upgraded benches produce better repairs)
            if (workbenchTier != null)
            {
                qualityModifier += (workbenchTier.qualityMultiplier - 1.0f);
            }

            reputationReward *= qualityModifier;

            // Give rewards to Player
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.AddMoney(netPayout);
                MoneyManager.Instance.AddReputation(reputationReward);
                MoneyManager.Instance.AddXP(xpReward);
                MoneyManager.Instance.IncrementRepairsCompleted();

                // Complete the customer relationship
                if (CustomerManager.Instance != null && customer != null)
                {
                    MoneyManager.Instance.IncrementClientsServed();
                    CustomerManager.Instance.RemoveCustomer(customer.id);
                }
            }

            // Report to contract and workshop operations systems
            if (ProgressionManager.Instance != null && device != null)
            {
                ProgressionManager.Instance.ReportRepairForContracts(device.category);
            }
            if (device != null)
            {
                WorkshopOperationsSystem.Instance?.ReportRepairCompleted(
                    device.category,
                    qualityModifier,
                    customer != null ? customer.satisfaction : 1f,
                    activeJob.deviceDataId);
            }

            LastCompletedPayout = netPayout;

            // Notify visual effects before clearing the job
            OnAnyRepairCompleted?.Invoke(this);
            OnRepairCompleted?.Invoke(this);

            // Clear bench
            if (!string.IsNullOrEmpty(activeJob.customerId))
            {
                customersInRepair.Remove(activeJob.customerId);
            }
            activeJob = null;
            OnWorkstationStateChanged?.Invoke(this);
            // Don't fire OnRepairProgressChanged here — it would interrupt the completion
            // animation (green glow + fade) that was just triggered by the final progress event.
            // The next job's AssignJob() will fire its own OnRepairProgressChanged when it starts.
            Debug.Log($"Repair complete! Earned {netPayout}€ (parts cost {materialCost}€), +{reputationReward:F1} Reputation, +{xpReward} XP.");
        }

        /// <summary>
        /// Assigns or updates the employee working on this workbench.
        /// </summary>
        public void SetAssignedEmployee(string employeeId)
        {
            assignedEmployeeId = employeeId;
            OnWorkstationStateChanged?.Invoke(this);
        }

        /// <summary>
        /// Automation helper for assigned employees to pick new jobs automatically.
        /// Only benches with an assigned employee can auto-pick jobs — without this check,
        /// every unstaffed bench would grab a customer, making a single employee look like
        /// they're handling multiple repairs at once.
        /// </summary>
        private void TryAutomateJobSelection()
        {
            if (CustomerManager.Instance == null) return;
            // Only benches with an assigned employee can automatically pick up jobs
            if (string.IsNullOrEmpty(assignedEmployeeId)) return;

            // The assigned employee must actually be hired (or the free-agent placeholder).
            bool hasValidTechnician = assignedEmployeeId == "free_agent" ||
                (EmployeeManager.Instance != null && EmployeeManager.Instance.GetEmployeeById(assignedEmployeeId) != null);
            if (!hasValidTechnician) return;

            // Fast path: no client has physically reached the counter yet, so no job can
            // be claimed by this bench. Avoids scanning the whole queue on every tick.
            if (ClientVisual.CustomersAtCounter.Count == 0)
                return;

            var customers = CustomerManager.Instance.GetActiveCustomers();
            foreach (var cust in customers)
            {
                // Skip customers whose devices are already being repaired on another bench
                if (IsCustomerInRepair(cust.id))
                    continue;

                // Repairs only start once the client has physically reached the counter/waiting area.
                if (!ClientVisual.CustomersAtCounter.Contains(cust.id))
                    continue;

                // Look for an available device they brought
                foreach (var devId in cust.deviceDataIds)
                {
                    // Create and start job
                    DeviceData data = CustomerManager.Instance.FindDeviceDataByName(devId);
                    if (data != null)
                    {
                        RepairJob newJob = new RepairJob(Guid.NewGuid().ToString(), cust.id, data.name, data.baseRepairTime, data.repairPrice);
                        newJob.quotedPrice = data.repairPrice * (customerBudgetMultiplier(cust));
                        newJob.diagnosticSummary = BuildDiagnosticSummary(data);
                        newJob.diagnosticConfidence = Mathf.Clamp01(1f - data.difficulty * 0.06f + (ProgressionManager.Instance != null ? ProgressionManager.Instance.GetTotalQualityBonus() * 0.1f : 0f));
                        newJob.quoteAccepted = true;
                        if (AssignJob(newJob))
                        {
                            Debug.Log($"Employee automatically assigned job {data.deviceName} from {cust.customerName}.");
                            return;
                        }
                    }
                }
            }
        }

        /// <summary>
        /// Returns true if the given customer currently has a device being repaired on any bench.
        /// </summary>
        private static float customerBudgetMultiplier(Customer customer)
        {
            return customer != null ? Mathf.Max(0.1f, customer.budgetMultiplier) : 1f;
        }

        private static string BuildDiagnosticSummary(DeviceData device)
        {
            if (device == null) return "Diagnostic inconnu";
            return $"{device.deviceName} · difficulté {device.difficulty}/10 · {device.baseRepairTime:F0}s estimées";
        }

        public static bool IsCustomerInRepair(string customerId)
        {
            return !string.IsNullOrEmpty(customerId) && customersInRepair.Contains(customerId);
        }

        public static void ResetRepairRegistry()
        {
            customersInRepair.Clear();
        }

        private void ResetRuntimeState()
        {
            activeJob = null;
            assignedEmployeeId = null;
            isUnlocked = true;
            OnWorkstationStateChanged?.Invoke(this);
        }

        #region Save/Load System (ISaveable)

        public int SaveLoadOrder => SaveOrder.Buildings;

        public void SaveState(SaveData saveData)
        {
            string id = BuildingId;

            saveData.buildings.RemoveAll(b => b.buildingId == id);

            var bState = new BuildingSaveState
            {
                buildingId = id,
                level = ProgressionManager.Instance != null ? ProgressionManager.Instance.GetWorkbenchLevel(id) : 1,
                isUnlocked = isUnlocked,
                assignedEmployeeId = assignedEmployeeId,
                hasSavedPosition = true,
                positionX = transform.position.x,
                positionY = transform.position.y,
                positionZ = transform.position.z
            };

            if (activeJob != null)
            {
                bState.activeJobId = activeJob.jobId;
                saveData.activeJobs.RemoveAll(j => j.jobId == activeJob.jobId);
                saveData.activeJobs.Add(new RepairJobSaveState
                {
                    jobId = activeJob.jobId,
                    customerId = activeJob.customerId,
                    deviceDataId = activeJob.deviceDataId,
                    baseRepairTime = activeJob.baseRepairTime,
                    remainingRepairTime = activeJob.remainingRepairTime,
                    repairPrice = activeJob.repairPrice,
                    quotedPrice = activeJob.quotedPrice,
                    materialCost = activeJob.materialCost,
                    requiredPartId = activeJob.requiredPartId,
                    diagnosticSummary = activeJob.diagnosticSummary,
                    diagnosticConfidence = activeJob.diagnosticConfidence,
                    quoteAccepted = activeJob.quoteAccepted,
                    state = (int)activeJob.state
                });
            }

            saveData.buildings.Add(bState);
        }

        public void LoadState(SaveData saveData)
        {
            ResetRuntimeState();

            var buildings = saveData.buildings ?? new List<BuildingSaveState>();
            var activeJobs = saveData.activeJobs ?? new List<RepairJobSaveState>();
            var state = buildings.Find(b => b.buildingId == BuildingId);
            if (state != null)
            {
                isUnlocked = state.isUnlocked;
                assignedEmployeeId = state.assignedEmployeeId;
                if (GetComponent<PersistentWorkbenchVisual>() == null)
                {
                    if (state.hasSavedPosition)
                    {
                        transform.position = new Vector3(state.positionX, state.positionY, state.positionZ);
                    }
                    else
                    {
                        state.hasSavedPosition = true;
                        state.positionX = transform.position.x;
                        state.positionY = transform.position.y;
                        state.positionZ = transform.position.z;
                    }
                }
                if (!string.IsNullOrEmpty(state.activeJobId))
                {
                    var jState = activeJobs.Find(j => j.jobId == state.activeJobId);
                    if (jState != null)
                    {
                        activeJob = new RepairJob(jState.jobId, jState.customerId, jState.deviceDataId, jState.baseRepairTime, jState.repairPrice)
                        {
                            remainingRepairTime = jState.remainingRepairTime,
                            quotedPrice = jState.quotedPrice > 0d ? jState.quotedPrice : jState.repairPrice,
                            materialCost = Math.Max(0d, jState.materialCost),
                            requiredPartId = jState.requiredPartId,
                            diagnosticSummary = string.IsNullOrEmpty(jState.diagnosticSummary) ? "Diagnostic initial en attente" : jState.diagnosticSummary,
                            diagnosticConfidence = jState.diagnosticConfidence > 0f ? jState.diagnosticConfidence : 0.5f,
                            quoteAccepted = jState.quoteAccepted || jState.quotedPrice <= 0d,
                            state = (RepairState)jState.state
                        };
                        if (StockManager.Instance != null && CustomerManager.Instance != null
                            && string.IsNullOrEmpty(activeJob.requiredPartId))
                        {
                            var savedDevice = CustomerManager.Instance.FindDeviceDataByName(activeJob.deviceDataId);
                            if (savedDevice != null && StockManager.Instance.TryReserveForCategory(savedDevice.category, out string restoredPartId, out double restoredCost))
                            {
                                activeJob.requiredPartId = restoredPartId;
                                activeJob.materialCost = restoredCost;
                            }
                            else
                            {
                                activeJob = null;
                            }
                        }
                        if (activeJob != null && !string.IsNullOrEmpty(activeJob.customerId))
                        {
                            customersInRepair.Add(activeJob.customerId);
                        }
                    }
                }
                else
                {
                    activeJob = null;
                }

                // ProgressionManager (order 10) restores workbench levels before Buildings
                // (order 20), so the tier is available here.
                RefreshWorkbenchTier();
                OnWorkstationStateChanged?.Invoke(this);
            }
        }

        #endregion
    }
}


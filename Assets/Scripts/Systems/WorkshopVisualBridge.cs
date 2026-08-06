using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Synchronizes the non-visual manager states (spawning clients, hiring techs) with the 2D visual scene representation.
    /// </summary>
    public class WorkshopVisualBridge : MonoBehaviour
    {
        [Header("Templates / Prefabs")]
        [SerializeField] private GameObject clientVisualTemplate;
        [SerializeField] private GameObject technicianVisualTemplate;
        [SerializeField] private GameObject cashierVisualTemplate;

        private Dictionary<string, ClientVisual> instantiatedClients = new Dictionary<string, ClientVisual>();
        private Dictionary<string, TechnicianVisual> instantiatedTechs = new Dictionary<string, TechnicianVisual>();
        private Dictionary<string, CashierVisual> instantiatedCashiers = new Dictionary<string, CashierVisual>();
        private readonly HashSet<Buildings.Building> registeredBenches = new HashSet<Buildings.Building>();
        private const int MaxResyncAttempts = 40;
        private const float ResyncRetryDelay = 0.25f;
        private bool resyncPending;
        private int resyncAttempts;
        private float resyncRetryTimer;

        private void Start()
        {
            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged += SyncClientsWithManager;
            }

            if (EmployeeManager.Instance != null)
            {
                EmployeeManager.Instance.OnEmployeesChanged += SyncTechniciansWithManager;
                EmployeeManager.Instance.OnEmployeesChanged += SyncCashiersWithManager;
            }

            // Subscribe to repair completion to advance the client queue.
            // Benches created at runtime (purchased workbenches) call RegisterBench() themselves.
            var buildings = FindObjectsByType<Buildings.Building>();
            foreach (var b in buildings)
            {
                RegisterBench(b);
            }

            // Perform initial synchronization
            SyncClientsWithManager();
            SyncTechniciansWithManager();
        }

        /// <summary>
        /// Subscribes a bench to the queue-advance handler. Idempotent, so it is safe to call
        /// both from Start() and from runtime bench-creation sites (IsometricSetup, ShopVisuals).
        /// </summary>
        public void RegisterBench(Buildings.Building bench)
        {
            if (bench == null || registeredBenches.Contains(bench)) return;
            bench.OnRepairCompleted += OnRepairCompleted;
            bench.OnWorkstationStateChanged += OnWorkstationStateChanged;
            registeredBenches.Add(bench);
        }

        public void ResyncAll()
        {
            resyncPending = true;
            resyncAttempts = 0;
            resyncRetryTimer = 0f;
            TryResyncAll();
        }

        private void Update()
        {
            if (!resyncPending) return;
            if (resyncRetryTimer > 0f)
            {
                resyncRetryTimer -= Time.unscaledDeltaTime;
                return;
            }

            TryResyncAll();
        }

        private void TryResyncAll()
        {
            if (CustomerManager.Instance == null || EmployeeManager.Instance == null || WorkshopLayout.Instance == null)
            {
                resyncAttempts++;
                if (resyncAttempts >= MaxResyncAttempts)
                {
                    resyncPending = false;
                    Debug.LogWarning("[Dbg][Bridge] ResyncAll abandoned: workshop dependencies were not ready.");
                }
                else
                {
                    resyncRetryTimer = ResyncRetryDelay;
                }
                return;
            }

            foreach (var bench in FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include))
            {
                RegisterBench(bench);
            }

            SyncClientsWithManager();
            SyncTechniciansWithManager();
            SyncCashiersWithManager();

            foreach (var tech in instantiatedTechs.Values)
            {
                if (tech != null)
                    tech.RefreshAssignment();
            }

            resyncPending = false;
        }

        private void OnDestroy()
        {
            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged -= SyncClientsWithManager;
            }

            if (EmployeeManager.Instance != null)
            {
                EmployeeManager.Instance.OnEmployeesChanged -= SyncTechniciansWithManager;
                EmployeeManager.Instance.OnEmployeesChanged -= SyncCashiersWithManager;
            }

            foreach (var b in registeredBenches)
            {
                if (b != null)
                {
                    b.OnRepairCompleted -= OnRepairCompleted;
                    b.OnWorkstationStateChanged -= OnWorkstationStateChanged;
                }
            }
            registeredBenches.Clear();
        }

        /// <summary>
        /// When a repair completes, advance the first queued client to the counter.
        /// </summary>
        private void OnRepairCompleted(Building bench)
        {
            // Use CustomerManager list for correct arrival order (dictionaries aren't ordered)
            if (CustomerManager.Instance == null) return;
            Debug.Log($"[Dbg][Bridge] OnRepairCompleted bench={bench?.BuildingId}, scanning queue to advance next client");
            AdvanceNextQueuedClient();
        }

        private void OnWorkstationStateChanged(Building bench)
        {
            // When one bench claims a client, immediately feed another staffed idle bench
            // from the queue instead of waiting for the first repair to complete.
            AdvanceQueuedClientsForAvailableBenches();
        }

        private void AdvanceNextQueuedClient()
        {
            if (CustomerManager.Instance == null) return;

            var customers = CustomerManager.Instance.GetActiveCustomers();
            foreach (var cust in customers)
            {
                if (instantiatedClients.TryGetValue(cust.id, out var client) && client != null && client.IsQueued)
                {
                    client.AdvanceToCounter();
                    return;
                }
            }
        }

        private void AdvanceQueuedClientsForAvailableBenches()
        {
            if (CustomerManager.Instance == null || EmployeeManager.Instance == null) return;

            int availableBenches = 0;
            var hired = EmployeeManager.Instance.GetHiredEmployees();
            var benches = FindObjectsByType<Buildings.Building>(FindObjectsInactive.Exclude);
            foreach (var bench in benches)
            {
                if (bench == null || !bench.IsUnlocked || bench.ActiveJob != null) continue;

                string employeeId = EmployeeManager.Instance.GetEmployeeAssignedToBench(bench.BuildingId);
                if (string.IsNullOrEmpty(employeeId))
                    employeeId = bench.AssignedEmployeeId;

                bool staffed = employeeId == "free_agent"
                    ? hired.Count == 0
                    : !string.IsNullOrEmpty(employeeId) && hired.Exists(emp => emp != null && emp.id == employeeId);
                if (staffed) availableBenches++;
            }

            if (availableBenches == 0) return;

            int readyCustomers = 0;
            foreach (var customer in CustomerManager.Instance.GetActiveCustomers())
            {
                // A customer awaiting checkout occupies the counter but is NOT ready for a
                // new repair: they are leaving, not starting a job. Don't count them as a
                // "ready" customer or the queue would stall when a bench frees up.
                if (customer.isCheckoutPending) continue;
                if (!Building.IsCustomerInRepair(customer.id) && ClientVisual.CustomersAtCounter.Contains(customer.id))
                    readyCustomers++;
            }

            int clientsToAdvance = Mathf.Max(0, availableBenches - readyCustomers);
            for (int i = 0; i < clientsToAdvance; i++)
            {
                int before = CountQueuedClients();
                AdvanceNextQueuedClient();
                if (CountQueuedClients() == before) break;
            }
        }

        private int CountQueuedClients()
        {
            int count = 0;
            foreach (var client in instantiatedClients.Values)
            {
                if (client != null && client.IsQueued) count++;
            }
            return count;
        }

        /// <summary>
        /// Instantiates or cleans up 2D Client characters based on active queue in CustomerManager.
        /// </summary>
        private void SyncClientsWithManager()
        {
            if (CustomerManager.Instance == null || WorkshopLayout.Instance == null) return;

            var managerClients = CustomerManager.Instance.GetActiveCustomers();
            HashSet<string> currentActiveIds = new HashSet<string>();

            // 1. Spawn any new clients
            foreach (var mc in managerClients)
            {
                currentActiveIds.Add(mc.id);

                if (!instantiatedClients.ContainsKey(mc.id))
                {
                    SpawnClientVisual(mc);
                }
            }

            // 2. Identify clients that left or were completed, and direct them to leave
            List<string> idsToRemove = new List<string>();
            foreach (var pair in instantiatedClients)
            {
                if (!currentActiveIds.Contains(pair.Key))
                {
                    pair.Value.LeaveShop();
                    idsToRemove.Add(pair.Key);
                }
            }

            // Clean up our local tracking references (the ClientVisual gameObject will destroy itself when it reaches the exit)
            foreach (var id in idsToRemove)
            {
                instantiatedClients.Remove(id);
            }

            // A newly spawned client may have entered the queue while another bench was busy.
            // Re-evaluate immediately so an idle staffed bench can receive it without waiting
            // for a repair completion event.
            AdvanceQueuedClientsForAvailableBenches();
        }

        private void SpawnClientVisual(Customer customer)
        {
            Debug.Log($"[Dbg][Bridge] SpawnClientVisual {customer.customerName} ({customer.id})");
            GameObject clientGO;
            if (clientVisualTemplate != null)
            {
                clientGO = Instantiate(clientVisualTemplate, transform);
            }
            else
            {
                clientGO = new GameObject($"Client_{customer.customerName}", typeof(ClientVisual));
                clientGO.transform.SetParent(transform);

                var model = ModelGenerator.CreateChibiCharacter(false, customer.isFemale);
                model.transform.SetParent(clientGO.transform);
                model.transform.localPosition = Vector3.zero;
                model.transform.localScale = Vector3.one * 1.2f;

                var anim = clientGO.AddComponent<CharacterAnimator3D>();
                anim.Speed = 1f;
                anim.State = CharAnimState.Walk;

                var clientVis = clientGO.GetComponent<ClientVisual>();
                clientVis.SetAnimator(anim);
            }

            ClientVisual visual = clientGO.GetComponent<ClientVisual>();
            var clientSpawnPoint = WorkshopLayout.Instance.GetClientSpawnPoint();
            visual.Initialize(customer.id, clientSpawnPoint != null
                ? clientSpawnPoint.position
                : Vector3.zero);

            clientGO.AddComponent<OcclusionTarget>();

            instantiatedClients.Add(customer.id, visual);
            // OcclusionTarget self-registers with OcclusionManager on Start().
        }

        /// <summary>
        /// Spawns 2D Technician characters based on hired employees list in EmployeeManager.
        /// Each technician gets a unique bench assignment and offset so paths never cross.
        /// </summary>
        private void SyncTechniciansWithManager()
        {
            if (EmployeeManager.Instance == null || WorkshopLayout.Instance == null) return;

            var hired = EmployeeManager.Instance.GetHiredEmployees();
            HashSet<string> currentEmpIds = new HashSet<string>();

            // Sync all hired employees (technicians only — cashiers are handled separately).
            foreach (var emp in hired)
            {
                if (emp == null || emp.roleType == EmployeeRoleType.Cashier) continue;
                currentEmpIds.Add(emp.id);
                if (!instantiatedTechs.ContainsKey(emp.id))
                {
                    Vector3 offset = new Vector3(-0.35f, 0, 0.1f);
                    SpawnTechnicianVisual(emp, offset);
                }
            }

            // If no employees are hired yet, spawn a placeholder free-agent tech.
            if (hired.Count == 0)
            {
                if (!instantiatedTechs.ContainsKey("free_agent"))
                {
                    var placeholderEmp = ScriptableObject.CreateInstance<EmployeeData>();
                    placeholderEmp.id = "free_agent";
                    placeholderEmp.employeeName = "Vous";
                    placeholderEmp.level = 1;
                    placeholderEmp.dailyWage = 0;
                    placeholderEmp.speedMultiplier = 1f;
                    placeholderEmp.qualityBonus = 1f;
                    // Use a proper offset so the tech stands in front of the bench, not inside it
                    Vector3 freeAgentOffset = new Vector3(-0.35f, 0, 0.1f);
                    SpawnTechnicianVisual(placeholderEmp, freeAgentOffset);
                }

                currentEmpIds.Add("free_agent");

                // Re-apply this assignment on every synchronization. A fresh profile resets
                // Building state after WorkshopVisualBridge.Start(), so only assigning when the
                // visual is first created leaves the bench unstaffed and prevents auto-repair.
                var firstBench = FindAnyObjectByType<Buildings.Building>();
                if (firstBench != null && firstBench.AssignedEmployeeId != "free_agent")
                {
                    firstBench.SetAssignedEmployee("free_agent");
                }
            }

            // Remove technicians that were fired / no longer hired.
            var idsToRemove = new List<string>();
            foreach (var pair in instantiatedTechs)
            {
                if (!currentEmpIds.Contains(pair.Key))
                {
                    if (pair.Value != null) Destroy(pair.Value.gameObject);
                    idsToRemove.Add(pair.Key);
                }
            }
            foreach (var id in idsToRemove)
            {
                // Free_agent placeholder: make sure its bench is released for real employees
                if (id == "free_agent")
                {
                    var benches = FindObjectsByType<Buildings.Building>();
                    foreach (var b in benches)
                    {
                        if (b.AssignedEmployeeId == "free_agent")
                            b.SetAssignedEmployee(null);
                    }
                }
                instantiatedTechs.Remove(id);
            }

            AdvanceQueuedClientsForAvailableBenches();
        }

        private void SpawnTechnicianVisual(EmployeeData emp, Vector3 offset)
        {
            Debug.Log($"[Dbg][Bridge] SpawnTechnicianVisual {emp.employeeName} ({emp.id}) offset {offset}");
            GameObject techGO;
            if (technicianVisualTemplate != null)
            {
                techGO = Instantiate(technicianVisualTemplate, transform);
            }
            else
            {
                techGO = new GameObject($"Technician_{emp.employeeName}", typeof(TechnicianVisual));
                techGO.transform.SetParent(transform);

                var model = ModelGenerator.CreateChibiCharacter(true);
                model.transform.SetParent(techGO.transform);
                model.transform.localPosition = Vector3.zero;
                model.transform.localRotation = Quaternion.Euler(0, 180, 0);
                model.transform.localScale = Vector3.one * 1.2f;

                var anim = techGO.AddComponent<CharacterAnimator3D>();
                var techVis = techGO.GetComponent<TechnicianVisual>();
                techVis.SetAnimator(anim);
            }

            var visual = techGO.GetComponent<TechnicianVisual>();
            visual.Initialize(emp.id, offset);

            // Find the bench this employee is actually assigned to, not just any bench.
            Building assignedBench = null;
            string benchId = EmployeeManager.Instance?.GetBenchAssignedToEmployee(emp.id);
            if (!string.IsNullOrEmpty(benchId))
            {
                var allBenches = FindObjectsByType<Buildings.Building>();
                foreach (var b in allBenches)
                {
                    if (b.BuildingId == benchId) { assignedBench = b; break; }
                }
            }
            // Fallback: only the free_agent placeholder may fall back to any bench.
            // A hired employee without a bench assignment must stay idle — pointing
            // him at a random bench makes two technicians work the same job.
            if (assignedBench == null && emp.id == "free_agent")
                assignedBench = FindAnyObjectByType<Buildings.Building>();

            // Pre-set the target bench so the tech doesn't walk to a wrong fallback bench.
            if (assignedBench != null)
                visual.SetTargetBench(assignedBench);
            Debug.Log($"[Dbg][Bridge] {emp.id} resolved assignedBench={(assignedBench != null ? assignedBench.BuildingId : "NULL")} (saved benchId='{benchId}')");

            // Spawn at the editable workshop point. If no point is configured, retain the
            // previous bench-relative fallback for legacy scenes.
            var layout = WorkshopLayout.Instance;
            var technicianSpawnPoint = layout != null ? layout.GetTechnicianSpawnPoint() : null;
            Vector3 spawnPos;
            if (technicianSpawnPoint != null)
            {
                spawnPos = technicianSpawnPoint.position + Vector3.right * instantiatedTechs.Count * 0.8f;
            }
            else if (assignedBench != null)
            {
                spawnPos = (IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.GetWorkbenchApproachPosition(assignedBench.BuildingId)
                    : assignedBench.transform.position + new Vector3(0f, 0f, -0.9f)) + offset + new Vector3(-1.2f, 0, 0f);
            }
            else
            {
                spawnPos = new Vector3(-1f, 0, 1f) + Vector3.right * instantiatedTechs.Count * 0.8f;
            }
            spawnPos.y = 0f;
            techGO.transform.position = spawnPos;

            instantiatedTechs.Add(emp.id, visual);
            techGO.AddComponent<OcclusionTarget>();
            // OcclusionTarget self-registers with OcclusionManager on Start().
        }

        /// <summary>
        /// Spawns or removes cashier visuals based on hired cashiers in EmployeeManager.
        /// Cashiers stand behind the counter; each gets a unique offset so they don't overlap.
        /// </summary>
        private void SyncCashiersWithManager()
        {
            if (EmployeeManager.Instance == null || WorkshopLayout.Instance == null) return;

            var hired = EmployeeManager.Instance.GetHiredEmployees();
            HashSet<string> currentCashierIds = new HashSet<string>();
            int cashierIndex = 0;

            foreach (var emp in hired)
            {
                if (emp == null || emp.roleType != EmployeeRoleType.Cashier) continue;
                currentCashierIds.Add(emp.id);

                if (!instantiatedCashiers.ContainsKey(emp.id))
                {
                    Vector3 offset = new Vector3(-0.55f + cashierIndex * 0.55f, 0f, 1.5f);
                    SpawnCashierVisual(emp, offset);
                }
                cashierIndex++;
            }

            // Remove cashiers that were fired / no longer hired.
            var idsToRemove = new List<string>();
            foreach (var pair in instantiatedCashiers)
            {
                if (!currentCashierIds.Contains(pair.Key))
                {
                    if (pair.Value != null) Destroy(pair.Value.gameObject);
                    idsToRemove.Add(pair.Key);
                }
            }
            foreach (var id in idsToRemove)
            {
                instantiatedCashiers.Remove(id);
            }
        }

        private void SpawnCashierVisual(EmployeeData emp, Vector3 offset)
        {
            Debug.Log($"[Dbg][Bridge] SpawnCashierVisual {emp.employeeName} ({emp.id}) offset {offset}");
            GameObject cashierGO;
            if (cashierVisualTemplate != null)
            {
                cashierGO = Instantiate(cashierVisualTemplate, transform);
            }
            else
            {
                cashierGO = new GameObject($"Cashier_{emp.employeeName}", typeof(CashierVisual));
                cashierGO.transform.SetParent(transform);

                var model = ModelGenerator.CreateChibiCharacter(false, false, true);
                model.transform.SetParent(cashierGO.transform);
                model.transform.localPosition = Vector3.zero;
                model.transform.localRotation = Quaternion.Euler(0, 180, 0);
                model.transform.localScale = Vector3.one * 1.2f;

                var anim = cashierGO.AddComponent<CharacterAnimator3D>();
                var cashierVis = cashierGO.GetComponent<CashierVisual>();
                cashierVis.SetAnimator(anim);
            }

            var visual = cashierGO.GetComponent<CashierVisual>();
            visual.Initialize(emp.id, offset);

            // Spawn near the counter; CashierVisual repositions to the counter every frame.
            var layout = WorkshopLayout.Instance;
            Vector3 spawnPos = layout != null && layout.counterPoint != null
                ? layout.counterPoint.position + new Vector3(0f, 0f, 1.5f)
                : new Vector3(-2f, 0f, 2f);
            spawnPos.y = 0f;
            cashierGO.transform.position = spawnPos;

            instantiatedCashiers.Add(emp.id, visual);
            cashierGO.AddComponent<OcclusionTarget>();
            // OcclusionTarget self-registers with OcclusionManager on Start().
        }

        #region Procedural Sprite fallbacks if none are in assets

        private Sprite CreateProceduralCircleSprite()
        {
            Texture2D tex = new Texture2D(32, 32);
            for (int y = 0; y < 32; y++)
            {
                for (int x = 0; x < 32; x++)
                {
                    float dist = Vector2.Distance(new Vector2(x, y), new Vector2(16, 16));
                    tex.SetPixel(x, y, dist < 14f ? Color.white : Color.clear);
                }
            }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 32, 32), new Vector2(0.5f, 0.5f));
        }

        private Sprite CreateProceduralSquareSprite()
        {
            Texture2D tex = new Texture2D(32, 32);
            for (int y = 0; y < 32; y++)
            {
                for (int x = 0; x < 32; x++)
                {
                    bool inside = (x >= 4 && x <= 27 && y >= 4 && y <= 27);
                    tex.SetPixel(x, y, inside ? Color.white : Color.clear);
                }
            }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 32, 32), new Vector2(0.5f, 0.5f));
        }

        #endregion
    }
}

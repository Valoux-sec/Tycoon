using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Runs the reception loop: intake (taking customers in charge at the counter) and
    /// checkout (collecting payment once a repair is finished).
    ///
    /// While at least one cashier is hired, cashiers handle BOTH the intake and the
    /// checkout, and technicians only repair. Without any cashier, the technicians act
    /// as cashiers themselves: each idle technician runs the intake for a waiting
    /// customer, repairs it on their bench, then runs the checkout so the customer can
    /// pay and leave. Phone calls are only answered by hired cashiers.
    /// </summary>
    public class CashierManager : MonoBehaviour, ITickable
    {
        public static CashierManager Instance { get; private set; }

        [Header("Configuration")]
        [SerializeField] private float baseIntakeDuration = 6f;
        [SerializeField] private float baseCheckoutDuration = 4f;
        [SerializeField] private float basePhoneInterval = 45f;
        [SerializeField] private float minimumPhoneInterval = 30f;

        private class IntakeProcess
        {
            public string customerId;
            public string employeeId;
            public float remaining;
            public float total;
            public bool ready; // worker physically at the counter
        }

        private class CheckoutProcess
        {
            public string customerId;
            public string employeeId;
            public Building bench;
            public float remaining;
            public float total;
            public bool ready; // worker physically at the counter
        }

        private readonly List<IntakeProcess> activeIntakes = new List<IntakeProcess>();
        private readonly List<CheckoutProcess> activeCheckouts = new List<CheckoutProcess>();
        private float phoneTimer = 0f;

        // Shared placeholder for the free-agent technician (avoids per-tick allocation).
        private static EmployeeData cachedFreeAgent;

        public event Action OnIntakeStateChanged;

        public int ActiveIntakeCount => activeIntakes.Count;
        public int ActiveCheckoutCount => activeCheckouts.Count;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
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

        /// <summary>
        /// True while at least one cashier is hired: cashiers take over the reception
        /// (intake + checkout) and technicians only repair. When false, the technicians
        /// handle the reception themselves.
        /// </summary>
        public bool IsIntakeRequired()
        {
            return ProgressionManager.Instance != null && ProgressionManager.Instance.GetHiredCashierCount() > 0;
        }

        public bool IsCustomerInIntake(string customerId)
        {
            if (string.IsNullOrEmpty(customerId)) return false;
            return activeIntakes.Exists(p => p.customerId == customerId);
        }

        /// <summary>True when the given employee is currently processing an intake at the counter.</summary>
        public bool IsEmployeeInIntake(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return false;
            return activeIntakes.Exists(p => p.employeeId == employeeId);
        }

        /// <summary>True when the given employee is currently collecting a payment (checkout).</summary>
        public bool IsEmployeeInCheckout(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return false;
            return activeCheckouts.Exists(p => p.employeeId == employeeId);
        }

        /// <summary>True when the given employee is busy with either intake or checkout.</summary>
        public bool IsEmployeeBusy(string employeeId)
        {
            return IsEmployeeInIntake(employeeId) || IsEmployeeInCheckout(employeeId);
        }

        /// <summary>Returns the intake progress (0..1) for an employee, or 0 when idle.</summary>
        public float GetEmployeeIntakeProgress(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return 0f;
            foreach (var p in activeIntakes)
            {
                if (p.employeeId == employeeId && p.total > 0f)
                    return Mathf.Clamp01(1f - p.remaining / p.total);
            }
            return 0f;
        }

        /// <summary>Returns the checkout progress (0..1) for an employee, or 0 when idle.</summary>
        public float GetEmployeeCheckoutProgress(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return 0f;
            foreach (var p in activeCheckouts)
            {
                if (p.employeeId == employeeId && p.total > 0f)
                    return Mathf.Clamp01(1f - p.remaining / p.total);
            }
            return 0f;
        }

        /// <summary>
        /// Called by the worker visual (cashier or technician) once the employee is
        /// physically at the counter. Timers do not run while the worker is walking.
        /// </summary>
        public void MarkEmployeeReady(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return;
            foreach (var p in activeIntakes)
            {
                if (p.employeeId == employeeId)
                    p.ready = true;
            }
            foreach (var p in activeCheckouts)
            {
                if (p.employeeId == employeeId)
                    p.ready = true;
            }
        }

        /// <summary>True once the worker has reached the counter and the intake timer is running.</summary>
        public bool IsEmployeeIntakeStarted(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return false;
            foreach (var p in activeIntakes)
            {
                if (p.employeeId == employeeId)
                    return p.ready;
            }
            return false;
        }

        /// <summary>True once the worker has reached the counter and the checkout timer is running.</summary>
        public bool IsEmployeeCheckoutStarted(string employeeId)
        {
            if (string.IsNullOrEmpty(employeeId)) return false;
            foreach (var p in activeCheckouts)
            {
                if (p.employeeId == employeeId)
                    return p.ready;
            }
            return false;
        }

        // Legacy accessors kept for compatibility.
        public bool IsCashierBusy(string cashierId) => IsEmployeeInIntake(cashierId);
        public float GetCashierIntakeProgress(string cashierId) => GetEmployeeIntakeProgress(cashierId);

        public void Tick(float deltaTime)
        {
            // Checkout has priority over intake: a customer whose device is fixed must
            // not wait indefinitely while new customers are taken in charge.
            AssignCheckouts();
            AssignIntakes();

            TickActiveIntakes(deltaTime);
            TickActiveCheckouts(deltaTime);

            if (IsIntakeRequired())
                UpdatePhoneCalls(deltaTime);
        }

        // ────────────────────────────── Intake ──────────────────────────────

        private void AssignIntakes()
        {
            if (CustomerManager.Instance == null || EmployeeManager.Instance == null) return;

            var idleEmployees = GetIdleIntakeEmployees();
            if (idleEmployees.Count == 0) return;

            var candidates = GetIntakeCandidates();
            if (candidates.Count == 0) return;

            // Cashiers only start an intake while a waiting seat is free (or a staffed
            // bench is idle as a stall breaker). Technicians doing their own intake are
            // self-limiting: they are already away from the bench, so no extra gate.
            if (IsIntakeRequired())
            {
                bool intakeAllowed = WorkshopLayout.Instance == null
                    || WorkshopLayout.Instance.GetFreeSeatCount() > 0
                    || HasIdleStaffedBench();
                if (!intakeAllowed) return;
            }

            int assigned = 0;
            foreach (var employee in idleEmployees)
            {
                if (assigned >= candidates.Count) break;
                var candidate = candidates[assigned];
                assigned++;
                if (candidate == null) continue;
                StartIntake(employee, candidate);
            }
        }

        private List<Customer> GetIntakeCandidates()
        {
            var result = new List<Customer>();
            foreach (var cust in CustomerManager.Instance.GetActiveCustomers())
            {
                if (cust == null || cust.isInIntake || cust.isIntakeComplete || cust.isCheckoutPending) continue;
                if (Building.IsCustomerInRepair(cust.id)) continue;
                if (!ClientVisual.CustomersAtCounter.Contains(cust.id)) continue;
                result.Add(cust);
            }
            return result;
        }

        private void StartIntake(EmployeeData employee, Customer customer)
        {
            float duration = GetReceptionDuration(baseIntakeDuration, employee);
            customer.isInIntake = true;
            activeIntakes.Add(new IntakeProcess { customerId = customer.id, employeeId = employee.id, remaining = duration, total = duration });
            OnIntakeStateChanged?.Invoke();
            Debug.Log($"[Dbg][Cashier] Intake started for {customer.customerName} ({customer.id}) by {employee.employeeName} ({employee.id}), duration {duration:F1}s");
        }

        private void TickActiveIntakes(float deltaTime)
        {
            for (int i = activeIntakes.Count - 1; i >= 0; i--)
            {
                var proc = activeIntakes[i];
                if (!proc.ready) continue; // worker still walking to the counter
                proc.remaining -= deltaTime;
                if (proc.remaining <= 0f)
                {
                    activeIntakes.RemoveAt(i);
                    CompleteIntake(proc);
                }
            }
        }

        private void CompleteIntake(IntakeProcess proc)
        {
            var customer = CustomerManager.Instance != null ? CustomerManager.Instance.GetCustomerById(proc.customerId) : null;
            if (customer != null)
            {
                customer.isInIntake = false;
                customer.isIntakeComplete = true;
                Debug.Log($"[Dbg][Cashier] Intake complete for {customer.customerName} ({customer.id})");
            }
            OnIntakeStateChanged?.Invoke();
        }

        // ────────────────────────────── Checkout ──────────────────────────────

        private void AssignCheckouts()
        {
            if (CustomerManager.Instance == null || EmployeeManager.Instance == null) return;

            var idleEmployees = GetIdleIntakeEmployees();
            if (idleEmployees.Count == 0) return;

            var candidates = GetCheckoutCandidates();
            if (candidates.Count == 0) return;

            int assigned = 0;
            foreach (var employee in idleEmployees)
            {
                if (assigned >= candidates.Count) break;
                var candidate = candidates[assigned];
                assigned++;
                if (candidate == null) continue;

                var bench = FindBenchWithCompletedJob(candidate.id);
                if (bench == null) continue;
                StartCheckout(employee, candidate, bench);
            }
        }

        private List<Customer> GetCheckoutCandidates()
        {
            var result = new List<Customer>();
            foreach (var cust in CustomerManager.Instance.GetActiveCustomers())
            {
                if (cust == null || !cust.isCheckoutPending) continue;
                if (cust.isInIntake) continue;
                if (activeCheckouts.Exists(c => c.customerId == cust.id)) continue;
                result.Add(cust);
            }
            return result;
        }

        private void StartCheckout(EmployeeData employee, Customer customer, Building bench)
        {
            float duration = GetReceptionDuration(baseCheckoutDuration, employee);
            activeCheckouts.Add(new CheckoutProcess { customerId = customer.id, employeeId = employee.id, bench = bench, remaining = duration, total = duration });
            Debug.Log($"[Dbg][Cashier] Checkout started for {customer.customerName} ({customer.id}) by {employee.employeeName} ({employee.id}), duration {duration:F1}s");
        }

        private void TickActiveCheckouts(float deltaTime)
        {
            for (int i = activeCheckouts.Count - 1; i >= 0; i--)
            {
                var proc = activeCheckouts[i];
                // The checkout only runs once the worker is at the counter AND the
                // customer has physically arrived to pay (walking to the counter for the
                // checkout is a separate movement the timer must not outrun).
                if (!proc.ready) continue;
                if (CustomerManager.Instance == null
                    || !ClientVisual.CustomersAtCounter.Contains(proc.customerId)) continue;
                proc.remaining -= deltaTime;
                if (proc.remaining <= 0f)
                {
                    activeCheckouts.RemoveAt(i);
                    FinishCheckout(proc);
                }
            }
        }

        private void FinishCheckout(CheckoutProcess proc)
        {
            var customer = CustomerManager.Instance != null ? CustomerManager.Instance.GetCustomerById(proc.customerId) : null;
            if (customer != null)
                customer.isCheckoutPending = false;
            if (proc.bench != null)
                proc.bench.CompleteCheckout(proc.customerId);
            Debug.Log($"[Dbg][Cashier] Checkout complete for {proc.customerId}");
        }

        // ────────────────────────────── Helpers ──────────────────────────────

        /// <summary>
        /// Idle employees that can run reception (intake/checkout): hired cashiers when
        /// at least one exists, otherwise technicians whose assigned bench is idle. When
        /// nobody is hired at all, the free-agent placeholder tech runs the shop.
        /// </summary>
        private List<EmployeeData> GetIdleIntakeEmployees()
        {
            var result = new List<EmployeeData>();
            if (EmployeeManager.Instance == null) return result;

            if (IsIntakeRequired())
            {
                foreach (var emp in EmployeeManager.Instance.GetHiredEmployees())
                {
                    if (emp == null || emp.roleType != EmployeeRoleType.Cashier) continue;
                    if (IsEmployeeBusy(emp.id)) continue;
                    result.Add(emp);
                }
                return result;
            }

            var hired = EmployeeManager.Instance.GetHiredEmployees();
            if (hired.Count == 0)
            {
                var freeBench = FindFreeAgentBench();
                if (freeBench != null && freeBench.IsUnlocked && freeBench.ActiveJob == null)
                {
                    if (cachedFreeAgent == null)
                    {
                        cachedFreeAgent = ScriptableObject.CreateInstance<EmployeeData>();
                        cachedFreeAgent.id = "free_agent";
                        cachedFreeAgent.employeeName = "Vous";
                        cachedFreeAgent.level = 1;
                        cachedFreeAgent.dailyWage = 0;
                        cachedFreeAgent.speedMultiplier = 1f;
                        cachedFreeAgent.qualityBonus = 1f;
                    }
                    if (!IsEmployeeBusy("free_agent"))
                        result.Add(cachedFreeAgent);
                }
                return result;
            }

            foreach (var emp in hired)
            {
                if (emp == null || emp.roleType != EmployeeRoleType.Technician) continue;
                if (IsEmployeeBusy(emp.id)) continue;
                string benchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(emp.id);
                if (string.IsNullOrEmpty(benchId)) continue;
                var bench = FindBenchById(benchId);
                if (bench == null || !bench.IsUnlocked || bench.ActiveJob != null) continue;
                result.Add(emp);
            }
            return result;
        }

        private List<EmployeeData> GetIdleCashiers()
        {
            var result = new List<EmployeeData>();
            if (EmployeeManager.Instance == null) return result;
            foreach (var emp in EmployeeManager.Instance.GetHiredEmployees())
            {
                if (emp == null || emp.roleType != EmployeeRoleType.Cashier) continue;
                if (IsEmployeeBusy(emp.id)) continue;
                result.Add(emp);
            }
            return result;
        }

        /// <summary>
        /// True when at least one unlocked bench has an assigned technician and is not
        /// currently repairing. Used to break the full-waiting-room stall: with no free
        /// seat but an idle bench, an intake is allowed so the loop can restart.
        /// </summary>
        private bool HasIdleStaffedBench()
        {
            foreach (var bench in FindObjectsByType<Building>())
            {
                if (bench == null || !bench.IsUnlocked || bench.ActiveJob != null) continue;
                string employeeId = bench.AssignedEmployeeId;
                if (string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
                    employeeId = EmployeeManager.Instance.GetEmployeeAssignedToBench(bench.BuildingId);
                if (employeeId == "free_agent") return true;
                if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null
                    && EmployeeManager.Instance.GetEmployeeById(employeeId) != null) return true;
            }
            return false;
        }

        private float GetReceptionDuration(float baseDuration, EmployeeData employee)
        {
            float speed = Mathf.Max(0.2f, employee != null ? employee.speedMultiplier : 1f);
            float deskMult = IsIntakeRequired() && ProgressionManager.Instance != null
                ? Mathf.Max(0.2f, ProgressionManager.Instance.GetCashDeskIntakeSpeedMultiplier())
                : 1f;
            return baseDuration / (speed * deskMult);
        }

        private Building FindBenchById(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            foreach (var bench in FindObjectsByType<Building>())
            {
                if (bench != null && bench.BuildingId == benchId) return bench;
            }
            return null;
        }

        private Building FindFreeAgentBench()
        {
            foreach (var bench in FindObjectsByType<Building>())
            {
                if (bench != null && bench.AssignedEmployeeId == "free_agent") return bench;
            }
            return null;
        }

        private Building FindBenchWithCompletedJob(string customerId)
        {
            foreach (var bench in FindObjectsByType<Building>())
            {
                if (bench == null || bench.CompletedJob == null) continue;
                if (bench.CompletedJob.customerId == customerId) return bench;
            }
            return null;
        }

        private void UpdatePhoneCalls(float deltaTime)
        {
            int hiredCashiers = ProgressionManager.Instance != null ? ProgressionManager.Instance.GetHiredCashierCount() : 0;
            if (hiredCashiers <= 0) return;

            bool hasCapacity = WorkshopLayout.Instance == null
                || WorkshopLayout.Instance.HasAvailableCustomerCapacity();
            if (!hasCapacity) return;

            phoneTimer -= deltaTime;
            if (phoneTimer > 0f) return;

            float phoneBonus = ProgressionManager.Instance != null ? ProgressionManager.Instance.GetCashDeskPhoneBonus() : 0f;
            float interval = Mathf.Max(
                minimumPhoneInterval,
                basePhoneInterval / Mathf.Max(0.2f, 1f + hiredCashiers * 0.2f + phoneBonus * 2f));
            phoneTimer = interval;

            // A phone call only brings a new customer when an idle cashier answers it.
            // CustomerManager applies the shared arrival cooldown as a second guard.
            if (GetIdleCashiers().Count > 0)
            {
                bool spawned = CustomerManager.Instance != null && CustomerManager.Instance.TrySpawnCustomer();
                if (spawned)
                    Debug.Log($"[Dbg][Cashier] Phone call answered: new customer requested (next call in {interval:F0}s)");
            }
        }
    }
}

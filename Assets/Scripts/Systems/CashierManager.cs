using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Runs the reception loop: hired cashiers take customers in charge at the counter
    /// (intake) before their device can be claimed by a workbench, and answer phone
    /// calls that bring extra customers. Intake is required only while at least one
    /// cashier is hired; without cashiers the shop keeps the legacy direct flow.
    /// </summary>
    public class CashierManager : MonoBehaviour, ITickable
    {
        public static CashierManager Instance { get; private set; }

        [Header("Configuration")]
        [SerializeField] private float baseIntakeDuration = 6f;
        [SerializeField] private float basePhoneInterval = 45f;

        private class IntakeProcess
        {
            public string customerId;
            public string cashierId;
            public float remaining;
            public float total;
        }

        private readonly List<IntakeProcess> activeIntakes = new List<IntakeProcess>();
        private float phoneTimer = 0f;

        public event Action OnIntakeStateChanged;

        public int ActiveIntakeCount => activeIntakes.Count;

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
        /// True while at least one cashier is hired: customers must complete intake
        /// before a bench can claim them.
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

        /// <summary>True when the given cashier is currently processing an intake.</summary>
        public bool IsCashierBusy(string cashierId)
        {
            if (string.IsNullOrEmpty(cashierId)) return false;
            return activeIntakes.Exists(p => p.cashierId == cashierId);
        }

        /// <summary>Returns the intake progress (0..1) for a cashier, or 0 when idle.</summary>
        public float GetCashierIntakeProgress(string cashierId)
        {
            if (string.IsNullOrEmpty(cashierId)) return 0f;
            foreach (var p in activeIntakes)
            {
                if (p.cashierId == cashierId && p.total > 0f)
                    return Mathf.Clamp01(1f - p.remaining / p.total);
            }
            return 0f;
        }

        public void Tick(float deltaTime)
        {
            if (!IsIntakeRequired())
            {
                if (activeIntakes.Count > 0)
                {
                    foreach (var proc in activeIntakes)
                    {
                        var customer = CustomerManager.Instance != null ? CustomerManager.Instance.GetCustomerById(proc.customerId) : null;
                        if (customer != null) customer.isInIntake = false;
                    }
                    activeIntakes.Clear();
                    OnIntakeStateChanged?.Invoke();
                }
                return;
            }

            UpdateIntakes(deltaTime);
            UpdatePhoneCalls(deltaTime);
        }

        private void UpdateIntakes(float deltaTime)
        {
            if (CustomerManager.Instance == null || EmployeeManager.Instance == null) return;

            // Reception only starts an intake while a waiting seat is free — the
            // customer otherwise waits for a seat to free up. As a stall breaker, an
            // intake may still start when every seat is occupied but at least one
            // staffed bench is idle: a full waiting room must never freeze the whole
            // shop (a repaired customer always frees a seat eventually).
            bool intakeAllowed = WorkshopLayout.Instance == null
                || WorkshopLayout.Instance.GetFreeSeatCount() > 0
                || HasIdleStaffedBench();

            // Assign idle cashiers to the next customers at the counter whose intake
            // has not started or completed yet.
            var idleCashiers = GetIdleCashiers();
            if (idleCashiers.Count > 0 && intakeAllowed)
            {
                var candidates = new List<Customer>();
                foreach (var cust in CustomerManager.Instance.GetActiveCustomers())
                {
                    if (cust == null || cust.isInIntake || cust.isIntakeComplete) continue;
                    if (Building.IsCustomerInRepair(cust.id)) continue;
                    if (!ClientVisual.CustomersAtCounter.Contains(cust.id)) continue;
                    candidates.Add(cust);
                }

                int assigned = 0;
                foreach (var cashier in idleCashiers)
                {
                    if (assigned >= candidates.Count) break;
                    var candidate = candidates[assigned];
                    assigned++;
                    if (candidate == null) continue;
                    StartIntake(cashier, candidate);
                }
            }

            // Tick in-progress intakes.
            for (int i = activeIntakes.Count - 1; i >= 0; i--)
            {
                var proc = activeIntakes[i];
                proc.remaining -= deltaTime;
                if (proc.remaining <= 0f)
                {
                    activeIntakes.RemoveAt(i);
                    CompleteIntake(proc);
                }
            }
        }

        private List<EmployeeData> GetIdleCashiers()
        {
            var result = new List<EmployeeData>();
            if (EmployeeManager.Instance == null) return result;
            foreach (var emp in EmployeeManager.Instance.GetHiredEmployees())
            {
                if (emp == null || emp.roleType != EmployeeRoleType.Cashier) continue;
                if (activeIntakes.Exists(p => p.cashierId == emp.id)) continue;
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

        private void StartIntake(EmployeeData cashier, Customer customer)
        {
            float speed = Mathf.Max(0.2f, cashier.speedMultiplier);
            float deskMult = ProgressionManager.Instance != null
                ? Mathf.Max(0.2f, ProgressionManager.Instance.GetCashDeskIntakeSpeedMultiplier())
                : 1f;
            float duration = baseIntakeDuration / (speed * deskMult);

            customer.isInIntake = true;
            activeIntakes.Add(new IntakeProcess { customerId = customer.id, cashierId = cashier.id, remaining = duration, total = duration });
            OnIntakeStateChanged?.Invoke();
            Debug.Log($"[Dbg][Cashier] Intake started for {customer.customerName} ({customer.id}) by {cashier.employeeName} ({cashier.id}), duration {duration:F1}s");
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

        private void UpdatePhoneCalls(float deltaTime)
        {
            int hiredCashiers = ProgressionManager.Instance != null ? ProgressionManager.Instance.GetHiredCashierCount() : 0;
            if (hiredCashiers <= 0) return;

            phoneTimer -= deltaTime;
            if (phoneTimer > 0f) return;

            float phoneBonus = ProgressionManager.Instance != null ? ProgressionManager.Instance.GetCashDeskPhoneBonus() : 0f;
            float interval = basePhoneInterval / Mathf.Max(0.2f, 1f + hiredCashiers * 0.2f + phoneBonus * 2f);
            phoneTimer = interval;

            // A phone call only brings a new customer when an idle cashier answers it
            // AND a waiting seat is free: never spawn extra customers into a full
            // waiting room where intake is paused (they would just lose patience).
            bool hasFreeSeat = WorkshopLayout.Instance == null || WorkshopLayout.Instance.GetFreeSeatCount() > 0;
            if (GetIdleCashiers().Count > 0 && hasFreeSeat)
            {
                CustomerManager.Instance?.TrySpawnCustomer();
                Debug.Log($"[Dbg][Cashier] Phone call answered: new customer requested (next call in {interval:F0}s)");
            }
        }
    }
}

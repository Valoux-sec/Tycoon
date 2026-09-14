using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Generates customers, manages their patience ticking, and handles the queue.
    /// </summary>
    public class CustomerManager : MonoBehaviour, ITickable, ISaveable
    {
        public static CustomerManager Instance { get; private set; }

        [Header("Configuration")]
        [SerializeField] private List<DeviceData> possibleDevices = new List<DeviceData>();

        [Header("Base Spawn (scaled by reputation)")]
        [SerializeField] private float baseSpawnInterval = 12f;
        [SerializeField] private float minSpawnInterval = 8f;
        [SerializeField] private float minimumArrivalGap = 8f;
        [SerializeField] private int baseMaxQueue = 5;
        [SerializeField] private int maxQueuePer10Rep = 1; // +1 slot every 10 reputation

        // Cached reputation-based values (recalculated when reputation changes)
        private float effectiveSpawnInterval = 15f;
        private int effectiveMaxQueue = 5;

        private float spawnTimer = 0f;
        private float arrivalCooldownTimer;
        private List<Customer> activeCustomers = new List<Customer>();
        private Dictionary<string, Customer> activeCustomersById = new Dictionary<string, Customer>();
        
        private string[] maleCustomerNames = {
            "Marc", "Jean", "Pierre", "Luc", "Thomas", "David", "Nicolas", "Antoine"
        };

        private string[] femaleCustomerNames = {
            "Alice", "Sofia", "Chloé", "Emma", "Léa", "Julie", "Sarah", "Manon"
        };

        public event Action OnCustomerQueueChanged;
        public event Action<string, string> OnCustomerLeftByPatience; // customerId, customerName

        public List<DeviceData> GetPossibleDevices() => possibleDevices;

        /// <summary>
        /// Replaces the device pool used to generate customers. Used at bootstrap to
        /// restore defaults when the serialized pool was cleared.
        /// </summary>
        public void SetPossibleDevices(List<DeviceData> devices)
        {
            possibleDevices = devices ?? new List<DeviceData>();
        }

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);

            // Ensure the device pool is never null, even if the serialized field was cleared.
            if (possibleDevices == null)
            {
                possibleDevices = new List<DeviceData>();
            }
        }

        private void Start()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.RegisterTickable(this);
            }

            // Listen to reputation changes so spawn rate adapts in real-time
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnReputationChanged += OnReputationChanged;
            }

            RecalculateFromReputation();
            spawnTimer = effectiveSpawnInterval;
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
            {
                TimeManager.Instance.UnregisterTickable(this);
            }
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnReputationChanged -= OnReputationChanged;
            }
        }

        private void OnReputationChanged(float newReputation)
        {
            RecalculateFromReputation();
        }

        /// <summary>
        /// Recalculates spawn interval and max queue based on current reputation.
        /// Higher reputation = more frequent spawns + larger queue.
        /// </summary>
        private void RecalculateFromReputation()
        {
            float rep = MoneyManager.Instance != null ? MoneyManager.Instance.Reputation : 0f;

            // Spawn interval: decreases linearly with reputation, down to minSpawnInterval
            float t = Mathf.Clamp01(rep / 100f);
            effectiveSpawnInterval = Mathf.Lerp(baseSpawnInterval, minSpawnInterval, t);

            // Max queue: adds slots per reputation threshold
            effectiveMaxQueue = baseMaxQueue + Mathf.FloorToInt(rep / 10f) * maxQueuePer10Rep;
            effectiveMaxQueue = Mathf.Clamp(effectiveMaxQueue, 1, 50);
        }

        /// <summary>
        /// Ticks customer patience and spawns new customers periodically.
        /// </summary>
        public void Tick(float deltaTime)
        {
            arrivalCooldownTimer = Mathf.Max(0f, arrivalCooldownTimer - deltaTime);

            // Spawn timer. Demand and staff bonuses accelerate arrivals, but never
            // below a stable gameplay cadence. While the shop is full, pause the timer
            // instead of accumulating an instant burst when a seat is released.
            bool hasCapacity = WorkshopLayout.Instance == null
                || WorkshopLayout.Instance.HasAvailableCustomerCapacity();
            if (hasCapacity)
            {
                spawnTimer -= deltaTime;
                if (spawnTimer <= 0f)
                {
                    float demandMultiplier = WorkshopOperationsSystem.Instance != null
                        ? Mathf.Max(1f, WorkshopOperationsSystem.Instance.DemandMultiplier)
                        : 1f;

                    // Cashiers answer the phone and keep the counter flowing: each hired
                    // cashier speeds up customer inflow, amplified by the cash desk phone bonus.
                    float cashierMultiplier = 1f;
                    if (ProgressionManager.Instance != null)
                    {
                        int hiredCashiers = ProgressionManager.Instance.GetHiredCashierCount();
                        float phoneBonus = ProgressionManager.Instance.GetCashDeskPhoneBonus();
                        cashierMultiplier = 1f + hiredCashiers * 0.15f + phoneBonus;
                    }

                    float rawInterval = effectiveSpawnInterval / Mathf.Max(1f, demandMultiplier * cashierMultiplier);
                    spawnTimer = Mathf.Max(minimumArrivalGap, rawInterval);
                    TrySpawnCustomer();
                }
            }

            // Patience ticking
            bool changed = false;
            for (int i = activeCustomers.Count - 1; i >= 0; i--)
            {
                var customer = activeCustomers[i];

                // Customers do not lose patience while their device is actively being repaired.
                if (Building.IsCustomerInRepair(customer.id))
                    continue;

                // Customers being processed by a cashier (intake) also keep their patience.
                if (customer.isInIntake)
                    continue;

                // Customers waiting to pay at the counter (checkout) keep their patience too.
                if (customer.isCheckoutPending)
                    continue;

                customer.currentPatience -= deltaTime;
                customer.satisfaction = Mathf.Clamp01(customer.currentPatience / customer.maxPatience);

                if (customer.currentPatience <= 0)
                {
                    // Customer lost patience and left
                    Debug.Log($"[Dbg][Spawn] {customer.customerName} ({customer.id}) lost patience and left the shop, remaining customers={activeCustomers.Count - 1}");
                    if (MoneyManager.Instance != null)
                    {
                        MoneyManager.Instance.AddReputation(-2.0f); // penalty for leaving
                    }
                    WorkshopOperationsSystem.Instance?.ReportCustomerLost();
                    OnCustomerLeftByPatience?.Invoke(customer.id, customer.customerName);
                    activeCustomers.RemoveAt(i);
                    activeCustomersById.Remove(customer.id);
                    changed = true;
                }
            }

            if (changed)
            {
                OnCustomerQueueChanged?.Invoke();
            }
        }

        /// <summary>
        /// Generates a customer with realistic properties and a device.
        /// </summary>
        public bool TrySpawnCustomer()
        {
            if (arrivalCooldownTimer > 0f)
                return false;

            if (activeCustomers.Count >= effectiveMaxQueue)
            {
                Debug.Log($"[Dbg][Spawn] TrySpawnCustomer blocked: queue full ({activeCustomers.Count}/{effectiveMaxQueue})");
                return false;
            }

            if (WorkshopLayout.Instance != null && !WorkshopLayout.Instance.HasAvailableCustomerCapacity())
            {
                Debug.Log($"[Dbg][Spawn] TrySpawnCustomer blocked: workshop capacity full (seats={WorkshopLayout.Instance.GetFreeSeatCount()}, queue={WorkshopLayout.Instance.GetFreeQueueCount()})");
                return false;
            }

            // No technician available yet (or EmployeeManager not ready): customers don't enter the shop.
            if (EmployeeManager.Instance == null || !EmployeeManager.Instance.IsAnyTechnicianAvailable())
            {
                Debug.Log($"[Dbg][Spawn] TrySpawnCustomer blocked: no technician available (EmployeeManager ready={EmployeeManager.Instance != null})");
                return false;
            }

            string id = Guid.NewGuid().ToString();
            bool hasFemaleCustomer = activeCustomers.Exists(customer => customer != null && customer.isFemale);
            bool isFemale = !hasFemaleCustomer || UnityEngine.Random.value < 0.5f;
            string[] namePool = isFemale ? femaleCustomerNames : maleCustomerNames;
            string randomName = namePool[UnityEngine.Random.Range(0, namePool.Length)];
            int level = UnityEngine.Random.Range(1, 5);
            var segment = ProgressionManager.Instance?.GetRandomClientSegment();
            float receptionPatienceBonus = WorkshopOperationsSystem.Instance != null
                ? WorkshopOperationsSystem.Instance.GetReceptionPatienceBonus()
                : 0f;
            float patience = (UnityEngine.Random.Range(45.0f, 90.0f) + receptionPatienceBonus)
                * (segment != null ? Mathf.Max(0.5f, segment.patienceMultiplier) : 1f);

            Customer newCustomer = new Customer(id, randomName, level, patience, isFemale);
            if (segment != null)
            {
                newCustomer.segmentId = segment.id;
                newCustomer.budgetMultiplier = Mathf.Max(0.1f, (float)segment.budgetMultiplier);
                newCustomer.patienceMultiplier = Mathf.Max(0.1f, segment.patienceMultiplier);
                newCustomer.reputationRewardMultiplier = Mathf.Max(0.1f, segment.reputationRewardMultiplier);
            }

            // Add an unlocked random device
            DeviceData targetDevice = GetRandomUnlockedDevice(segment);
            if (targetDevice != null)
            {
                newCustomer.deviceDataIds.Add(targetDevice.name);
                activeCustomers.Add(newCustomer);
                activeCustomersById[id] = newCustomer;
                arrivalCooldownTimer = minimumArrivalGap;
                OnCustomerQueueChanged?.Invoke();
                Debug.Log($"[Dbg][Spawn] {randomName} ({id}) spawned with {targetDevice.deviceName}, activeCustomers={activeCustomers.Count}");
                return true;
            }
            else
            {
                Debug.Log($"[Dbg][Spawn] TrySpawnCustomer: no unlocked device available ({randomName} not spawned)");
                return false;
            }
        }

        /// <summary>
        /// Returns a random device from the pool of unlocked device categories.
        /// Returns null when no devices are unlocked yet.
        /// </summary>
        private DeviceData GetRandomUnlockedDevice(ClientSegmentDef segment)
        {
            if (possibleDevices == null) return null;

            List<DeviceData> unlocked = new List<DeviceData>();
            List<DeviceData> preferred = new List<DeviceData>();
            foreach (var d in possibleDevices)
            {
                if (d == null) continue;
                if (UpgradeManager.Instance != null && !UpgradeManager.Instance.IsCategoryUnlocked(d.category))
                    continue;

                unlocked.Add(d);
                if (segment != null && segment.preferredDeviceCategories != null
                    && Array.IndexOf(segment.preferredDeviceCategories, d.category) >= 0)
                {
                    preferred.Add(d);
                }
                if (WorkshopOperationsSystem.Instance != null
                    && !string.IsNullOrEmpty(WorkshopOperationsSystem.Instance.ActiveMarketEventId)
                    && d.category == WorkshopOperationsSystem.Instance.ActiveEventCategory)
                {
                    preferred.Add(d);
                }
            }

            if (preferred.Count > 0 && UnityEngine.Random.value < 0.75f)
                return preferred[UnityEngine.Random.Range(0, preferred.Count)];
            if (unlocked.Count > 0)
                return unlocked[UnityEngine.Random.Range(0, unlocked.Count)];
            return null;
        }

        public List<Customer> GetActiveCustomers() => activeCustomers;

        public Customer GetCustomerById(string id)
        {
            if (activeCustomersById.TryGetValue(id, out var customer))
                return customer;
            return null;
        }

        public void RemoveCustomer(string id)
        {
            activeCustomers.RemoveAll(c => c.id == id);
            OnCustomerQueueChanged?.Invoke();
        }

        public DeviceData FindDeviceDataByName(string name)
        {
            if (possibleDevices == null || string.IsNullOrEmpty(name)) return null;
            return possibleDevices.Find(d => d != null && d.name == name);
        }

        #region ISaveable Implementation

        public int SaveLoadOrder => SaveOrder.Customers;

        public void SaveState(SaveData saveData)
        {
            saveData.customers.Clear();
            foreach (var c in activeCustomers)
            {
                saveData.customers.Add(ToSaveState(c));
            }
        }

        public void LoadState(SaveData saveData)
        {
            activeCustomers.Clear();
            activeCustomersById.Clear();
            var savedCustomers = saveData.customers ?? new List<CustomerSaveState>();
            foreach (var cState in savedCustomers)
            {
                if (cState == null) continue;
                var customer = ToCustomer(cState);
                activeCustomers.Add(customer);
                activeCustomersById[customer.id] = customer;
            }

            if (activeCustomers.Count > 0 && !activeCustomers.Exists(customer => customer != null && customer.isFemale))
            {
                Customer firstCustomer = activeCustomers[0];
                firstCustomer.isFemale = true;
            }

            OnCustomerQueueChanged?.Invoke();
        }

        private static CustomerSaveState ToSaveState(Customer c)
        {
            return new CustomerSaveState
            {
                id = c.id,
                customerName = c.customerName,
                isFemale = c.isFemale,
                level = c.level,
                maxPatience = c.maxPatience,
                currentPatience = c.currentPatience,
                satisfaction = c.satisfaction,
                segmentId = c.segmentId,
                budgetMultiplier = c.budgetMultiplier,
                patienceMultiplier = c.patienceMultiplier,
                reputationRewardMultiplier = c.reputationRewardMultiplier,
                intakeComplete = c.isIntakeComplete,
                checkoutPending = c.isCheckoutPending,
                deviceDataIds = new List<string>(c.deviceDataIds)
            };
        }

        private static Customer ToCustomer(CustomerSaveState cState)
        {
            float maxPatience = cState.maxPatience > 0f ? cState.maxPatience : 60f;
            Customer c = new Customer(cState.id, cState.customerName, cState.level, maxPatience, cState.isFemale);
            c.currentPatience = Mathf.Clamp(cState.currentPatience > 0f ? cState.currentPatience : maxPatience, 0f, maxPatience);
            c.satisfaction = cState.satisfaction;
            c.segmentId = string.IsNullOrEmpty(cState.segmentId) ? "segment_individuals" : cState.segmentId;
            c.budgetMultiplier = cState.budgetMultiplier > 0f ? cState.budgetMultiplier : 1f;
            c.patienceMultiplier = cState.patienceMultiplier > 0f ? cState.patienceMultiplier : 1f;
            c.reputationRewardMultiplier = cState.reputationRewardMultiplier > 0f ? cState.reputationRewardMultiplier : 1f;
            c.isIntakeComplete = cState.intakeComplete;
            c.isCheckoutPending = cState.checkoutPending;
            c.deviceDataIds = new List<string>(cState.deviceDataIds ?? new List<string>());
            return c;
        }

        #endregion
    }
}

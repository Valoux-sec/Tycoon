using System;
using UnityEngine;
using UnityEngine.InputSystem;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Tracks and manages player currency (Euros), reputation, level, XP, and company metrics.
    /// </summary>
    public class MoneyManager : MonoBehaviour
    {
        public static MoneyManager Instance { get; private set; }

        // Static snapshot of the last known stats. OnApplicationQuit can fire on the
        // save manager AFTER this singleton has already been torn down (Editor play mode
        // exit ordering), making MoneyManager.Instance a stale/null reference. SaveGame()
        // falls back to these values so the save never gets a zeroed stats block while
        // the rest of the progression (ISaveables) is still written correctly.
        private static double savedMoney;
        private static float savedReputation;
        private static int savedLevel;
        private static int savedXP;
        private static int savedWorkshopsCount;
        private static int savedEmployeesCount;
        private static int savedClientsServedCount;
        private static int savedRepairsCompletedCount;

        public static double SavedMoney => savedMoney;
        public static float SavedReputation => savedReputation;
        public static int SavedLevel => savedLevel;
        public static int SavedXP => savedXP;
        public static int SavedWorkshopsCount => savedWorkshopsCount;
        public static int SavedEmployeesCount => savedEmployeesCount;
        public static int SavedClientsServedCount => savedClientsServedCount;
        public static int SavedRepairsCompletedCount => savedRepairsCompletedCount;

        [Header("Initial Player Stats")]
        [SerializeField] private double startingMoney = 750.0;
        [SerializeField] private float startingReputation = 10.0f;
        [SerializeField] private int startingLevel = 1;

        // Current properties
        public double Money { get; private set; }
        public float Reputation { get; private set; }
        public int Level { get; private set; }
        public int XP { get; private set; }
        public int WorkshopsCount { get; private set; } = 1;
        public int EmployeesCount { get; private set; } = 0;
        public int ClientsServesCount { get; private set; } = 0;
        public int RepairsCompletedCount { get; private set; } = 0;

        // Action Events
        public event Action<double> OnMoneyChanged;
        public event Action<float> OnReputationChanged;
        public event Action<int> OnLevelChanged;
        public event Action<int> OnXPChanged;
        public event Action<int> OnWorkshopsCountChanged;
        public event Action<int> OnEmployeesCountChanged;
        public event Action<int> OnClientsServedChanged;
        public event Action<int> OnRepairsCompletedChanged;

        private bool showDebugPanel = false;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);

            // Initialize
            ResetStats();
        }

        private void OnDestroy()
        {
            UpdateSnapshot();
        }

        private void UpdateSnapshot()
        {
            savedMoney = Money;
            savedReputation = Reputation;
            savedLevel = Level;
            savedXP = XP;
            savedWorkshopsCount = WorkshopsCount;
            savedEmployeesCount = EmployeesCount;
            savedClientsServedCount = ClientsServesCount;
            savedRepairsCompletedCount = RepairsCompletedCount;
        }

        /// <summary>
        /// Debug panel — press Backslash (\) to toggle, then click buttons to cheat resources.
        /// </summary>
        private void Update()
        {
            if (Keyboard.current != null && Keyboard.current.backslashKey.wasPressedThisFrame)
            {
                showDebugPanel = !showDebugPanel;
            }
        }

        private void OnGUI()
        {
            if (!showDebugPanel) return;

            int btnW = 140, btnH = 32, x = 12, y = 60;

            GUI.Box(new Rect(8, 8, 160, 260), "💰 DEBUG CHEATS");

            if (GUI.Button(new Rect(x, y, btnW, btnH), "+10 000 €"))
            {
                AddMoney(10000);
                Debug.Log("CHEAT: +10 000 €");
            }
            y += btnH + 4;

            if (GUI.Button(new Rect(x, y, btnW, btnH), "+100 000 €"))
            {
                AddMoney(100000);
                Debug.Log("CHEAT: +100 000 €");
            }
            y += btnH + 4;

            if (GUI.Button(new Rect(x, y, btnW, btnH), "+1 000 000 €"))
            {
                AddMoney(1000000);
                Debug.Log("CHEAT: +1 000 000 €");
            }
            y += btnH + 4;

            GUI.Label(new Rect(x, y, btnW, 20), $"Argent : {Money:F0} €");
            y += 24;
            GUI.Label(new Rect(x, y, btnW, 20), $"Réputation : {Reputation:F1}");
            y += 24;
            GUI.Label(new Rect(x, y, btnW, 20), $"XP : {XP} | Niv. {Level}");
        }

        public void ResetStats()
        {
            Money = startingMoney;
            Reputation = startingReputation;
            Level = startingLevel;
            XP = 0;
            WorkshopsCount = 1;
            EmployeesCount = 0;
            ClientsServesCount = 0;
            RepairsCompletedCount = 0;

            NotifyAll();
        }

        /// <summary>
        /// Load stats from save file.
        /// </summary>
        public void LoadStats(double loadedMoney, float loadedReputation, int loadedLevel, int loadedXP, int workshops, int employees, int clients, int repairs)
        {
            Money = loadedMoney;
            Reputation = loadedReputation;
            Level = loadedLevel;
            XP = loadedXP;
            WorkshopsCount = workshops;
            EmployeesCount = employees;
            ClientsServesCount = clients;
            RepairsCompletedCount = repairs;

            NotifyAll();
        }

        /// <summary>
        /// Adds money to player's balance.
        /// </summary>
        public void AddMoney(double amount)
        {
            if (amount <= 0) return;
            Money += amount;
            UpdateSnapshot();
            OnMoneyChanged?.Invoke(Money);
        }

        /// <summary>
        /// Attempts to spend a given amount. Returns true if successful.
        /// A zero cost is a valid, always-successful transaction (free hires, free suppliers,
        /// rewards) — only a negative amount is rejected.
        /// </summary>
        public bool TrySpendMoney(double amount)
        {
            if (amount < 0) return false;
            if (amount == 0) return true;
            if (Money >= amount)
            {
                Money -= amount;
                UpdateSnapshot();
                OnMoneyChanged?.Invoke(Money);
                return true;
            }
            return false;
        }

        /// <summary>
        /// Adds reputation points, triggering level up check if necessary.
        /// </summary>
        public void AddReputation(float amount)
        {
            if (amount == 0) return;
            Reputation += amount;
            if (Reputation < 0) Reputation = 0;

            UpdateSnapshot();
            OnReputationChanged?.Invoke(Reputation);
        }

        /// <summary>
        /// Adds XP to player. Check for level up.
        /// </summary>
        public void AddXP(int amount)
        {
            if (amount <= 0) return;
            XP += amount;
            UpdateSnapshot();
            OnXPChanged?.Invoke(XP);

            // Simple experience curve: level up every 100 XP
            int newLevel = 1 + (XP / 100);
            if (newLevel != Level)
            {
                Level = newLevel;
                OnLevelChanged?.Invoke(Level);
            }
        }

        public void IncrementRepairsCompleted()
        {
            RepairsCompletedCount++;
            UpdateSnapshot();
            OnRepairsCompletedChanged?.Invoke(RepairsCompletedCount);
        }

        public void IncrementClientsServed()
        {
            ClientsServesCount++;
            UpdateSnapshot();
            OnClientsServedChanged?.Invoke(ClientsServesCount);
        }

        public void SetEmployeesCount(int count)
        {
            EmployeesCount = count;
            UpdateSnapshot();
            OnEmployeesCountChanged?.Invoke(EmployeesCount);
        }

        public void SetWorkshopsCount(int count)
        {
            WorkshopsCount = count;
            UpdateSnapshot();
            OnWorkshopsCountChanged?.Invoke(WorkshopsCount);
        }

        private void NotifyAll()
        {
            UpdateSnapshot();
            OnMoneyChanged?.Invoke(Money);
            OnReputationChanged?.Invoke(Reputation);
            OnLevelChanged?.Invoke(Level);
            OnXPChanged?.Invoke(XP);
            OnWorkshopsCountChanged?.Invoke(WorkshopsCount);
            OnEmployeesCountChanged?.Invoke(EmployeesCount);
            OnClientsServedChanged?.Invoke(ClientsServesCount);
            OnRepairsCompletedChanged?.Invoke(RepairsCompletedCount);
        }
    }
}


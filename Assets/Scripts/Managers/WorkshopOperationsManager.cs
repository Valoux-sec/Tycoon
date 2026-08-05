using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    public class WorkshopOperationsManager : MonoBehaviour, ITickable, ISaveable
    {
        public static WorkshopOperationsManager Instance { get; private set; }

        public event Action OnOperationsChanged;
        public event Action<string> OnReviewReceived;
        public event Action<string> OnWarrantyClaim;
        public event Action<string> OnMarketEventStarted;
        public event Action<string> OnCertificationUnlocked;
        public event Action<string> OnObjectiveCompleted;

        private readonly HashSet<string> certificationIds = new HashSet<string>();
        private readonly HashSet<string> collectionIds = new HashSet<string>();
        private readonly HashSet<string> departmentIds = new HashSet<string>();
        private readonly HashSet<int> repairedCategoryIndices = new HashSet<int>();

        private float workshopSatisfaction = 0.72f;
        private float qualityScore = 0.7f;
        private float averageRating;
        private int reviewsReceived;
        private int successfulRepairs;
        private int warrantyClaims;
        private int returnedDevices;
        private int branches = 1;
        private int objectiveProgress;
        private int objectiveTarget = 5;
        private int objectiveCycle;
        private int pendingWarrantyClaims;
        private float warrantyTimer;
        private float marketingRemainingSeconds;
        private float marketingDemandMultiplier = 1f;
        private float marketEventRemainingSeconds;
        private float eventTimer;
        private float objectiveRemainingSeconds = 300f;
        private string activeMarketEventId;
        private DeviceCategory activeEventCategory;

        public float WorkshopSatisfaction => workshopSatisfaction;
        public float QualityScore => qualityScore;
        public float AverageRating => averageRating;
        public int ReviewsReceived => reviewsReceived;
        public int SuccessfulRepairs => successfulRepairs;
        public int WarrantyClaims => warrantyClaims;
        public int ReturnedDevices => returnedDevices;
        public int Branches => branches;
        public int PendingWarrantyClaims => pendingWarrantyClaims;
        public float MarketingRemainingSeconds => marketingRemainingSeconds;
        public float MarketEventRemainingSeconds => marketEventRemainingSeconds;
        public string ActiveMarketEventId => activeMarketEventId;
        public DeviceCategory ActiveEventCategory => activeEventCategory;
        public int ObjectiveProgress => objectiveProgress;
        public int ObjectiveTarget => objectiveTarget;
        public int ObjectiveCycle => objectiveCycle;

        public float DemandMultiplier
        {
            get
            {
                float eventMultiplier = string.IsNullOrEmpty(activeMarketEventId) ? 1f : 1.35f;
                return marketingDemandMultiplier * eventMultiplier;
            }
        }

        public int SaveLoadOrder => SaveOrder.Operations;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);
            departmentIds.Add("reception");
            departmentIds.Add("repair");
        }

        private void Start()
        {
            if (TimeManager.Instance != null)
                TimeManager.Instance.RegisterTickable(this);
            RefreshUnlocks();
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
                TimeManager.Instance.UnregisterTickable(this);
        }

        public void Tick(float deltaTime)
        {
            bool changed = false;
            if (marketingRemainingSeconds > 0f)
            {
                marketingRemainingSeconds = Mathf.Max(0f, marketingRemainingSeconds - deltaTime);
                if (marketingRemainingSeconds <= 0f)
                {
                    marketingDemandMultiplier = 1f;
                    changed = true;
                }
            }

            if (marketEventRemainingSeconds > 0f)
            {
                marketEventRemainingSeconds = Mathf.Max(0f, marketEventRemainingSeconds - deltaTime);
                if (marketEventRemainingSeconds <= 0f)
                {
                    activeMarketEventId = null;
                    changed = true;
                }
            }
            else
            {
                eventTimer += deltaTime;
                if (eventTimer >= 240f)
                {
                    eventTimer = 0f;
                    StartNextMarketEvent();
                    changed = true;
                }
            }

            if (pendingWarrantyClaims > 0)
            {
                warrantyTimer -= deltaTime;
                if (warrantyTimer <= 0f)
                {
                    ResolveWarrantyClaim();
                    changed = true;
                }
            }

            objectiveRemainingSeconds -= deltaTime;
            if (objectiveRemainingSeconds <= 0f)
            {
                objectiveRemainingSeconds = 300f;
                objectiveProgress = 0;
                objectiveCycle++;
                changed = true;
            }

            if (changed)
                NotifyChanged();
        }

        public void ReportRepairCompleted(DeviceCategory category, float qualityMultiplier, float customerSatisfaction)
        {
            successfulRepairs++;
            repairedCategoryIndices.Add((int)category);
            float normalizedQuality = Mathf.Clamp01(0.45f + (qualityMultiplier - 0.7f) * 0.8f);
            qualityScore = Mathf.Lerp(qualityScore, normalizedQuality, 0.08f);
            float rating = Mathf.Clamp(2.2f + normalizedQuality * 2f + Mathf.Clamp01(customerSatisfaction) * 0.8f, 1f, 5f);
            averageRating = reviewsReceived <= 0
                ? rating
                : (averageRating * reviewsReceived + rating) / (reviewsReceived + 1);
            reviewsReceived++;
            workshopSatisfaction = Mathf.Clamp01(Mathf.Lerp(workshopSatisfaction, rating / 5f, 0.12f));
            objectiveProgress++;

            if (rating < 3.1f)
            {
                pendingWarrantyClaims++;
                if (warrantyTimer <= 0f)
                    warrantyTimer = 45f;
            }
            else if (rating >= 4.5f && MoneyManager.Instance != null)
            {
                MoneyManager.Instance.AddReputation(0.15f);
            }

            if (MoneyManager.Instance != null && rating < 2.5f)
                MoneyManager.Instance.AddReputation(-0.25f);

            RefreshUnlocks();
            EvaluateCollections();
            if (objectiveProgress >= objectiveTarget)
                CompleteObjective();

            OnReviewReceived?.Invoke($"{rating:F1}/5");
            NotifyChanged();
        }

        public void ReportCustomerLost()
        {
            workshopSatisfaction = Mathf.Clamp01(workshopSatisfaction - 0.025f);
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.AddReputation(-0.15f);
            NotifyChanged();
        }

        public void StartNextMarketEvent()
        {
            var events = new[]
            {
                new MarketEvent("event_smartphone_rush", DeviceCategory.Smartphone),
                new MarketEvent("event_console_tournament", DeviceCategory.Console),
                new MarketEvent("event_back_to_school", DeviceCategory.Tablette),
                new MarketEvent("event_business_refresh", DeviceCategory.PC)
            };
            var selected = events[UnityEngine.Random.Range(0, events.Length)];
            activeMarketEventId = selected.id;
            activeEventCategory = selected.category;
            marketEventRemainingSeconds = 120f;
            OnMarketEventStarted?.Invoke(activeMarketEventId);
            NotifyChanged();
        }

        public bool CanStartMarketingCampaign(int level)
        {
            if (marketingRemainingSeconds > 0f || MoneyManager.Instance == null) return false;
            double cost = GetMarketingCost(level);
            return level >= 1 && level <= 2 && MoneyManager.Instance.Money >= cost;
        }

        public bool StartMarketingCampaign(int level)
        {
            if (!CanStartMarketingCampaign(level)) return false;
            if (!MoneyManager.Instance.TrySpendMoney(GetMarketingCost(level))) return false;
            marketingRemainingSeconds = level == 1 ? 180f : 360f;
            marketingDemandMultiplier = level == 1 ? 1.25f : 1.6f;
            NotifyChanged();
            return true;
        }

        public double GetMarketingCost(int level)
        {
            return level == 2 ? 1000d : 250d;
        }

        public bool CanOpenBranch()
        {
            return branches < 5 && MoneyManager.Instance != null && MoneyManager.Instance.Money >= GetBranchCost();
        }

        public double GetBranchCost()
        {
            return 5000d * branches;
        }

        public bool OpenBranch()
        {
            if (!CanOpenBranch()) return false;
            if (!MoneyManager.Instance.TrySpendMoney(GetBranchCost())) return false;
            branches++;
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.SetWorkshopsCount(branches);
            departmentIds.Add("logistics");
            NotifyChanged();
            return true;
        }

        public bool IsDepartmentUnlocked(string departmentId)
        {
            return !string.IsNullOrEmpty(departmentId) && departmentIds.Contains(departmentId);
        }

        public bool HasCertification(string certificationId)
        {
            return certificationIds.Contains(certificationId);
        }

        public bool HasCollection(string collectionId)
        {
            return collectionIds.Contains(collectionId);
        }

        public string GetStatusSummary()
        {
            string eventText = string.IsNullOrEmpty(activeMarketEventId) ? "aucun événement" : activeMarketEventId;
            string marketingText = marketingRemainingSeconds > 0f ? $"marketing {marketingRemainingSeconds:F0}s" : "marketing inactif";
            return $"Satisfaction {workshopSatisfaction * 100f:F0}% · qualité {qualityScore * 100f:F0}% · {averageRating:F1}/5 · {eventText} · {marketingText}";
        }

        private void ResolveWarrantyClaim()
        {
            if (pendingWarrantyClaims <= 0) return;
            pendingWarrantyClaims--;
            warrantyClaims++;
            returnedDevices++;
            workshopSatisfaction = Mathf.Clamp01(workshopSatisfaction - 0.06f);
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.AddReputation(-0.6f);
            warrantyTimer = pendingWarrantyClaims > 0 ? 45f : 0f;
            OnWarrantyClaim?.Invoke("Retour sous garantie");
        }

        private void RefreshUnlocks()
        {
            float reputation = MoneyManager.Instance != null ? MoneyManager.Instance.Reputation : 0f;
            if (reputation >= 10f) departmentIds.Add("quality_control");
            if (reputation >= 20f) departmentIds.Add("marketing");
            if (reputation >= 35f) departmentIds.Add("logistics");
            if (reputation >= 50f) departmentIds.Add("research");

            if (successfulRepairs >= 1) UnlockCertification("cert_first_repair");
            if (successfulRepairs >= 25) UnlockCertification("cert_reliable_workshop");
            if (averageRating >= 4.2f && reviewsReceived >= 10) UnlockCertification("cert_five_star_service");
        }

        private void EvaluateCollections()
        {
            if (successfulRepairs >= 1) collectionIds.Add("collection_first_repair");
            if (successfulRepairs >= 10) collectionIds.Add("collection_ten_repairs");
            if (repairedCategoryIndices.Count >= 4) collectionIds.Add("collection_four_categories");
            if (repairedCategoryIndices.Count >= Enum.GetValues(typeof(DeviceCategory)).Length)
                collectionIds.Add("collection_all_categories");
        }

        private void UnlockCertification(string id)
        {
            if (!certificationIds.Add(id)) return;
            OnCertificationUnlocked?.Invoke(id);
        }

        private void CompleteObjective()
        {
            objectiveProgress = 0;
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.AddMoney(150d);
                MoneyManager.Instance.AddReputation(2f);
            }
            OnObjectiveCompleted?.Invoke($"objective_repairs_{objectiveCycle}");
        }

        private void NotifyChanged()
        {
            OnOperationsChanged?.Invoke();
        }

        public void SaveState(SaveData saveData)
        {
            saveData.workshopSatisfaction = workshopSatisfaction;
            saveData.qualityScore = qualityScore;
            saveData.averageReviewRating = averageRating;
            saveData.reviewsReceived = reviewsReceived;
            saveData.successfulRepairs = successfulRepairs;
            saveData.warrantyClaims = warrantyClaims;
            saveData.returnedDevices = returnedDevices;
            saveData.workshopBranches = branches;
            saveData.objectiveProgress = objectiveProgress;
            saveData.objectiveTarget = objectiveTarget;
            saveData.objectiveCycle = objectiveCycle;
            saveData.objectiveRemainingSeconds = objectiveRemainingSeconds;
            saveData.pendingWarrantyClaims = pendingWarrantyClaims;
            saveData.warrantyTimer = warrantyTimer;
            saveData.activeMarketingRemainingSeconds = marketingRemainingSeconds;
            saveData.marketingDemandMultiplier = marketingDemandMultiplier;
            saveData.activeMarketEventId = activeMarketEventId;
            saveData.activeEventCategoryIndex = (int)activeEventCategory;
            saveData.activeMarketEventRemainingSeconds = marketEventRemainingSeconds;
            saveData.certificationIds = new List<string>(certificationIds);
            saveData.collectionIds = new List<string>(collectionIds);
            saveData.departmentIds = new List<string>(departmentIds);
            saveData.repairedCategoryIndices = new List<int>(repairedCategoryIndices);
        }

        public void LoadState(SaveData saveData)
        {
            workshopSatisfaction = saveData.workshopSatisfaction > 0f ? Mathf.Clamp01(saveData.workshopSatisfaction) : 0.72f;
            qualityScore = saveData.qualityScore > 0f ? Mathf.Clamp01(saveData.qualityScore) : 0.7f;
            averageRating = Mathf.Clamp(saveData.averageReviewRating, 0f, 5f);
            reviewsReceived = Mathf.Max(0, saveData.reviewsReceived);
            successfulRepairs = Mathf.Max(0, saveData.successfulRepairs);
            warrantyClaims = Mathf.Max(0, saveData.warrantyClaims);
            returnedDevices = Mathf.Max(0, saveData.returnedDevices);
            branches = Mathf.Clamp(saveData.workshopBranches <= 0 ? 1 : saveData.workshopBranches, 1, 5);
            objectiveProgress = Mathf.Max(0, saveData.objectiveProgress);
            objectiveTarget = Mathf.Max(1, saveData.objectiveTarget <= 0 ? 5 : saveData.objectiveTarget);
            objectiveCycle = Mathf.Max(0, saveData.objectiveCycle);
            objectiveRemainingSeconds = saveData.objectiveRemainingSeconds > 0f
                ? saveData.objectiveRemainingSeconds
                : 300f;
            pendingWarrantyClaims = Mathf.Max(0, saveData.pendingWarrantyClaims);
            warrantyTimer = Mathf.Max(0f, saveData.warrantyTimer);
            marketingRemainingSeconds = Mathf.Max(0f, saveData.activeMarketingRemainingSeconds);
            marketingDemandMultiplier = marketingRemainingSeconds > 0f ? Mathf.Max(1f, saveData.marketingDemandMultiplier) : 1f;
            marketEventRemainingSeconds = Mathf.Max(0f, saveData.activeMarketEventRemainingSeconds);
            activeMarketEventId = marketEventRemainingSeconds > 0f ? saveData.activeMarketEventId : null;
            activeEventCategory = (DeviceCategory)Mathf.Clamp(saveData.activeEventCategoryIndex, 0, Enum.GetValues(typeof(DeviceCategory)).Length - 1);
            certificationIds.Clear();
            collectionIds.Clear();
            departmentIds.Clear();
            repairedCategoryIndices.Clear();
            AddRange(certificationIds, saveData.certificationIds);
            AddRange(collectionIds, saveData.collectionIds);
            AddRange(departmentIds, saveData.departmentIds);
            if (departmentIds.Count == 0)
            {
                departmentIds.Add("reception");
                departmentIds.Add("repair");
            }
            if (saveData.repairedCategoryIndices != null)
            {
                foreach (int category in saveData.repairedCategoryIndices)
                    repairedCategoryIndices.Add(category);
            }
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.SetWorkshopsCount(branches);
            RefreshUnlocks();
            NotifyChanged();
        }

        private static void AddRange(HashSet<string> target, List<string> values)
        {
            if (values == null) return;
            foreach (var value in values)
            {
                if (!string.IsNullOrEmpty(value)) target.Add(value);
            }
        }

        private readonly struct MarketEvent
        {
            public readonly string id;
            public readonly DeviceCategory category;

            public MarketEvent(string id, DeviceCategory category)
            {
                this.id = id;
                this.category = category;
            }
        }
    }
}

using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopOperationsSystem : MonoBehaviour, ITickable, ISaveable
    {
        public static WorkshopOperationsSystem Instance { get; private set; }

        public event Action OnOperationsChanged;
        public event Action<string> OnReviewReceived;
        public event Action<string> OnWarrantyClaim;
        public event Action<string> OnMarketEventStarted;
        public event Action<string> OnCertificationUnlocked;
        public event Action<string> OnObjectiveCompleted;
        public event Action<string> OnMilestoneUnlocked;
        public event Action<string> OnBadgeUnlocked;
        public event Action<string> OnOfflineSummaryReady;

        private readonly HashSet<string> certificationIds = new HashSet<string>();
        private readonly HashSet<string> collectionIds = new HashSet<string>();
        private readonly HashSet<string> departmentIds = new HashSet<string>();
        private readonly HashSet<int> repairedCategoryIndices = new HashSet<int>();
        private readonly HashSet<string> milestoneIds = new HashSet<string>();
        private readonly HashSet<string> badgeIds = new HashSet<string>();
        private readonly HashSet<string> encyclopediaDeviceIds = new HashSet<string>();
        private readonly List<ReviewEntry> reviewHistory = new List<ReviewEntry>();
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
        private int prestigeLevel;
        private int prestigePoints;
        private int wordOfMouthCount;
        private float wordOfMouthRemainingSeconds;
        private string lastReviewText;
        private string lastReviewRating;
        private int offlineRepairs;
        private int offlineClients;
        private double offlineMoney;
        private float offlineReputation;
        private int offlineContracts;
        private int offlineXP;
        private float offlineElapsedSeconds;
        private int offlineStaffedBenches;
        private int offlineEstimatedParts;

        public string ActiveMarketEventId => activeMarketEventId;
        public DeviceCategory ActiveEventCategory => activeEventCategory;
        public int PrestigeLevel => prestigeLevel;
        public int MilestoneCount => milestoneIds.Count;
        public int BadgeCount => badgeIds.Count;

        public float DemandMultiplier
        {
            get
            {
                float eventMultiplier = string.IsNullOrEmpty(activeMarketEventId) ? 1f : 1.35f;
                float wordOfMouthMultiplier = 1f + Mathf.Min(0.45f, wordOfMouthCount * 0.08f);
                float prestigeMultiplier = 1f + prestigeLevel * 0.06f;
                return marketingDemandMultiplier * eventMultiplier * wordOfMouthMultiplier * prestigeMultiplier;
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
            if (wordOfMouthRemainingSeconds > 0f)
            {
                wordOfMouthRemainingSeconds = Mathf.Max(0f, wordOfMouthRemainingSeconds - deltaTime);
                if (wordOfMouthRemainingSeconds <= 0f)
                {
                    wordOfMouthCount = 0;
                    changed = true;
                }
            }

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

        public void ReportRepairCompleted(DeviceCategory category, float qualityMultiplier, float customerSatisfaction, string deviceId = null)
        {
            successfulRepairs++;
            if (!string.IsNullOrEmpty(deviceId))
                encyclopediaDeviceIds.Add(deviceId);
            repairedCategoryIndices.Add((int)category);
            float normalizedQuality = Mathf.Clamp01(0.45f + (qualityMultiplier - 0.7f) * 0.8f);
            qualityScore = Mathf.Lerp(qualityScore, normalizedQuality, 0.08f);
            float receptionBonus = GetReceptionSatisfactionBonus();
            customerSatisfaction = Mathf.Clamp01(customerSatisfaction + receptionBonus);
            float rating = Mathf.Clamp(2.2f + normalizedQuality * 2f + Mathf.Clamp01(customerSatisfaction) * 0.8f, 1f, 5f);
            string reviewTone = rating >= 4.5f ? "Excellent travail, je recommande vivement cet atelier." :
                rating >= 3.5f ? "Réparation correcte et accueil agréable." :
                "La réparation a pris trop longtemps, je reste déçu.";
            lastReviewRating = $"{rating:F1}/5";
            lastReviewText = reviewTone;
            reviewHistory.Insert(0, new ReviewEntry
            {
                rating = rating,
                ratingLabel = lastReviewRating,
                text = reviewTone,
                category = category.ToString(),
                deviceId = deviceId
            });
            if (reviewHistory.Count > 50)
                reviewHistory.RemoveAt(reviewHistory.Count - 1);
            averageRating = reviewsReceived <= 0
                ? rating
                : (averageRating * reviewsReceived + rating) / (reviewsReceived + 1);
            reviewsReceived++;
            workshopSatisfaction = Mathf.Clamp01(Mathf.Lerp(workshopSatisfaction, rating / 5f, 0.12f));
            objectiveProgress++;
            if (rating >= 4.2f)
            {
                wordOfMouthCount++;
                wordOfMouthRemainingSeconds = 90f;
            }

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

            EvaluateMilestones();
            OnReviewReceived?.Invoke($"{rating:F1}/5 · {reviewTone}");
            NotifyChanged();
        }

        public void RecordOfflineProgress(int repairs, int clients, double money, float reputation, int contracts,
            int xp = 0, float elapsedSeconds = 0f, int staffedBenches = 0, int estimatedParts = 0)
        {
            offlineRepairs = Mathf.Max(0, repairs);
            offlineClients = Mathf.Max(0, clients);
            offlineMoney = Math.Max(0d, money);
            offlineReputation = Mathf.Max(0f, reputation);
            offlineContracts = Mathf.Max(0, contracts);
            offlineXP = Mathf.Max(0, xp);
            offlineElapsedSeconds = Mathf.Max(0f, elapsedSeconds);
            offlineStaffedBenches = Mathf.Max(0, staffedBenches);
            offlineEstimatedParts = Mathf.Max(0, estimatedParts);
            OnOfflineSummaryReady?.Invoke(GetOfflineSummary());
            NotifyChanged();
        }

        public string GetOfflineSummary()
        {
            if (offlineRepairs <= 0) return "Aucune activité hors ligne enregistrée.";
            string duration = offlineElapsedSeconds >= 3600f
                ? $"{offlineElapsedSeconds / 3600f:F1} h"
                : $"{offlineElapsedSeconds / 60f:F0} min";
            return $"{duration} · {offlineStaffedBenches} établi(s) · {offlineRepairs} réparation(s) · {offlineClients} client(s) · +{offlineMoney:F0} € · +{offlineReputation:F1} rép. · +{offlineXP} XP · ~{offlineEstimatedParts} pièce(s)";
        }

        public float GetReceptionPatienceBonus()
        {
            var progression = ProgressionManager.Instance;
            if (progression?.content?.receptionUpgrades == null) return 0f;
            float bonus = 0f;
            foreach (var reception in progression.content.receptionUpgrades)
            {
                if (reception != null && progression.IsPurchased(reception.id))
                    bonus += reception.patienceBonus;
            }
            return Mathf.Clamp(bonus, 0f, 120f);
        }

        private float GetReceptionSatisfactionBonus()
        {
            var progression = ProgressionManager.Instance;
            if (progression?.content == null) return 0f;
            float bonus = 0f;
            foreach (var reception in progression.content.receptionUpgrades)
            {
                if (reception != null && progression.IsPurchased(reception.id))
                    bonus += reception.satisfactionBonus;
            }
            foreach (var decoration in progression.content.decorations)
            {
                if (decoration != null && progression.IsPurchased(decoration.id))
                    bonus += decoration.satisfactionBonus;
            }
            return Mathf.Clamp(bonus, 0f, 0.5f);
        }

        public void ReportCustomerLost()
        {
            workshopSatisfaction = Mathf.Clamp01(workshopSatisfaction - 0.025f);
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.AddReputation(-0.15f);
            NotifyChanged();
        }

        private void StartNextMarketEvent()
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

        private void EvaluateMilestones()
        {
            if (successfulRepairs >= 1) UnlockMilestone("milestone_first_repair");
            if (successfulRepairs >= 10) UnlockMilestone("milestone_ten_repairs");
            if (successfulRepairs >= 50) UnlockMilestone("milestone_fifty_repairs");
            if (averageRating >= 4.5f && reviewsReceived >= 10) UnlockMilestone("milestone_five_star");
            if (encyclopediaDeviceIds.Count >= 5) UnlockMilestone("milestone_five_devices");
            if (wordOfMouthCount >= 3) UnlockBadge("badge_word_of_mouth");
        }

        private void UnlockMilestone(string id)
        {
            if (!milestoneIds.Add(id)) return;
            OnMilestoneUnlocked?.Invoke(id);
        }

        private void UnlockBadge(string id)
        {
            if (!badgeIds.Add(id)) return;
            OnBadgeUnlocked?.Invoke(id);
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
            saveData.milestoneIds = new List<string>(milestoneIds);
            saveData.badgeIds = new List<string>(badgeIds);
            saveData.encyclopediaDeviceIds = new List<string>(encyclopediaDeviceIds);
            saveData.prestigeLevel = prestigeLevel;
            saveData.prestigePoints = prestigePoints;
            saveData.wordOfMouthCount = wordOfMouthCount;
            saveData.wordOfMouthRemainingSeconds = wordOfMouthRemainingSeconds;
            saveData.lastReviewText = lastReviewText;
            saveData.lastReviewRating = lastReviewRating;
            saveData.reviewHistory = new List<ReviewSaveState>();
            foreach (var review in reviewHistory)
            {
                saveData.reviewHistory.Add(new ReviewSaveState
                {
                    rating = review.rating,
                    ratingLabel = review.ratingLabel,
                    text = review.text,
                    category = review.category,
                    deviceId = review.deviceId
                });
            }
            saveData.offlineRepairs = offlineRepairs;
            saveData.offlineClients = offlineClients;
            saveData.offlineMoney = offlineMoney;
            saveData.offlineReputation = offlineReputation;
            saveData.offlineContracts = offlineContracts;
            saveData.offlineXP = offlineXP;
            saveData.offlineElapsedSeconds = offlineElapsedSeconds;
            saveData.offlineStaffedBenches = offlineStaffedBenches;
            saveData.offlineEstimatedParts = offlineEstimatedParts;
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
            milestoneIds.Clear();
            badgeIds.Clear();
            encyclopediaDeviceIds.Clear();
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
            AddRange(milestoneIds, saveData.milestoneIds);
            AddRange(badgeIds, saveData.badgeIds);
            AddRange(encyclopediaDeviceIds, saveData.encyclopediaDeviceIds);
            prestigeLevel = Mathf.Clamp(saveData.prestigeLevel, 0, 5);
            prestigePoints = Mathf.Max(0, saveData.prestigePoints);
            wordOfMouthCount = Mathf.Max(0, saveData.wordOfMouthCount);
            wordOfMouthRemainingSeconds = Mathf.Max(0f, saveData.wordOfMouthRemainingSeconds);
            lastReviewText = saveData.lastReviewText;
            lastReviewRating = saveData.lastReviewRating;
            reviewHistory.Clear();
            if (saveData.reviewHistory != null)
            {
                foreach (var review in saveData.reviewHistory)
                {
                    if (review == null) continue;
                    reviewHistory.Add(new ReviewEntry
                    {
                        rating = Mathf.Clamp(review.rating, 0f, 5f),
                        ratingLabel = review.ratingLabel,
                        text = review.text,
                        category = review.category,
                        deviceId = review.deviceId
                    });
                }
            }
            offlineRepairs = Mathf.Max(0, saveData.offlineRepairs);
            offlineClients = Mathf.Max(0, saveData.offlineClients);
            offlineMoney = Math.Max(0d, saveData.offlineMoney);
            offlineReputation = Mathf.Max(0f, saveData.offlineReputation);
            offlineContracts = Mathf.Max(0, saveData.offlineContracts);
            offlineXP = Mathf.Max(0, saveData.offlineXP);
            offlineElapsedSeconds = Mathf.Max(0f, saveData.offlineElapsedSeconds);
            offlineStaffedBenches = Mathf.Max(0, saveData.offlineStaffedBenches);
            offlineEstimatedParts = Mathf.Max(0, saveData.offlineEstimatedParts);
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.SetWorkshopsCount(branches);
            RefreshUnlocks();
            EvaluateCollections();
            EvaluateMilestones();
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

        public struct ReviewEntry
        {
            public float rating;
            public string ratingLabel;
            public string text;
            public string category;
            public string deviceId;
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

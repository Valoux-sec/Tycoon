using System;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Save
{
    [Serializable]
    public class SaveData
    {
        // Version history (steps are applied in SaveManager.MigrateToCurrent):
        //  1 → 2 : initial schema
        //  2 → 3 : workshop operations block (satisfaction, quality, marketing, objectives, certs)
        //  3 → 4 : review history + offline session counters
        //  4 → 5 : cashier system (hired/promoted cashier ids, cash desk level, roleTypeIndex)
        //  5 → 6 : weather mask (WeatherController)
        //  6 → 7 : fixed thematic shop rooms
        public const int CurrentVersion = 7;
        public int saveVersion = CurrentVersion;
        public int weatherMask;

        // Player core stats
        public double money;
        public float reputation;
        public int level;
        public int xp;
        public int workshopsCount;
        public int employeesCount;
        public int clientsServedCount;
        public int repairsCompletedCount;
        public long lastSaveUtcTicks;

        // Upgrades
        public List<string> purchasedUpgradeIds = new List<string>();

        // Device availability granted by progression (training / machines / research)
        public List<int> unlockedCategoryIndices = new List<int>();
        public List<string> unlockedDeviceIds = new List<string>();

        // Customer System
        public List<CustomerSaveState> customers = new List<CustomerSaveState>();
        public List<string> customerQueueIds = new List<string>();

        // Repair Jobs
        public List<RepairJobSaveState> activeJobs = new List<RepairJobSaveState>();

        // Employees
        public List<EmployeeSaveState> hiredEmployees = new List<EmployeeSaveState>();

        // Building states (e.g. level of each building)
        public List<BuildingSaveState> buildings = new List<BuildingSaveState>();

        // Progression system (ProgressionManager)
        public List<string> progressionPurchasedIds = new List<string>();
        public int shopLevelIndex = 0;
        public List<string> unlockedRoomIds = new List<string>();
        public List<RoomProgressSaveState> roomProgress = new List<RoomProgressSaveState>();
        public List<WorkbenchSaveState> workbenchLevels = new List<WorkbenchSaveState>();
        public List<string> purchasedWorkbenchIds = new List<string>(); // legacy, migrated on load
        public List<string> hiredTechnicianIds = new List<string>();
        public List<string> promotedTechnicianIds = new List<string>();
        public List<string> hiredCashierIds = new List<string>();
        public List<string> promotedCashierIds = new List<string>();
        public int cashDeskLevelIndex = 0;
        public List<string> completedTrainingIds = new List<string>();
        public List<string> completedResearchIds = new List<string>();
        public List<string> activeContractIds = new List<string>();
        public List<string> completedContractIds = new List<string>();
        public List<string> contractProgressKeys = new List<string>();
        public List<int> contractProgressValues = new List<int>();
        public List<float> activeContractRemainingSeconds = new List<float>();

        // Workshop operations: quality, reviews, warranty, marketing and long-term goals
        public float workshopSatisfaction = 0.72f;
        public float qualityScore = 0.7f;
        public float averageReviewRating;
        public int reviewsReceived;
        public int successfulRepairs;
        public int warrantyClaims;
        public int returnedDevices;
        public int workshopBranches = 1;
        public int objectiveProgress;
        public int objectiveTarget = 5;
        public int objectiveCycle;
        public float objectiveRemainingSeconds = 300f;
        public int pendingWarrantyClaims;
        public float warrantyTimer;
        public float activeMarketingRemainingSeconds;
        public float marketingDemandMultiplier = 1f;
        public string activeMarketEventId;
        public int activeEventCategoryIndex;
        public float activeMarketEventRemainingSeconds;
        public List<string> certificationIds = new List<string>();
        public List<string> collectionIds = new List<string>();
        public List<string> departmentIds = new List<string>();
        public List<int> repairedCategoryIndices = new List<int>();
        public List<string> milestoneIds = new List<string>();
        public List<string> badgeIds = new List<string>();
        public List<string> encyclopediaDeviceIds = new List<string>();
        public int prestigeLevel;
        public int prestigePoints;
        public int wordOfMouthCount;
        public float wordOfMouthRemainingSeconds;
        public string lastReviewText;
        public string lastReviewRating;
        public List<ReviewSaveState> reviewHistory = new List<ReviewSaveState>();
        public int offlineRepairs;
        public int offlineClients;
        public double offlineMoney;
        public float offlineReputation;
        public int offlineContracts;
        public int offlineXP;
        public float offlineElapsedSeconds;
        public int offlineStaffedBenches;
        public int offlineEstimatedParts;
    }

    [Serializable]
    public class ReviewSaveState
    {
        public float rating;
        public string ratingLabel;
        public string text;
        public string category;
        public string deviceId;
    }

    [Serializable]
    public class RoomProgressSaveState
    {
        public string roomId;
        public List<string> purchasedItemIds = new List<string>();
    }

    [Serializable]
    public class WorkbenchSaveState
    {
        public string benchId; // slot id, e.g. "bench_1"
        public int level;      // tier index, 0 = Basique
    }

    [Serializable]
    public class BuildingSaveState
    {
        public string buildingId;
        public int level;
        public bool isUnlocked;
        public string assignedEmployeeId; // ID of the employee assigned to this bench
        public string activeJobId; // ID of the active repair job on this bench
        public string checkoutJobId; // ID of the completed job awaiting checkout on this bench
        public bool hasSavedPosition;
        public float positionX;
        public float positionY;
        public float positionZ;
    }

    [Serializable]
    public class CustomerSaveState
    {
        public string id;
        public string customerName;
        public bool isFemale;
        public int level;
        public float maxPatience;
        public float currentPatience;
        public float satisfaction;
        public string segmentId;
        public float budgetMultiplier = 1f;
        public float patienceMultiplier = 1f;
        public float reputationRewardMultiplier = 1f;
        public bool intakeComplete;
        public bool checkoutPending;
        public List<string> deviceDataIds = new List<string>();
    }

    [Serializable]
    public class RepairJobSaveState
    {
        public string jobId;
        public string customerId;
        public string deviceDataId;
        public float baseRepairTime;
        public float remainingRepairTime;
        public double repairPrice;
        public double quotedPrice;
        public double materialCost;
        public string requiredPartId;
        public string diagnosticSummary;
        public float diagnosticConfidence;
        public bool quoteAccepted;
        public int state; // Maps to RepairState enum
    }

    [Serializable]
    public class EmployeeSaveState
    {
        public string employeeId;
        public string roleId;
        public string employeeName;
        public int level;
        public int roleTypeIndex; // 0 = Technician, 1 = Cashier
        public string assignedBenchId; // ID of the bench they are working on, if any
        public double dailyWage;
        public float speedMultiplier;
        public float qualityBonus;
        public int specializationIndex;
    }
}


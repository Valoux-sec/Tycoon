using System;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Save
{
    [Serializable]
    public class SaveData
    {
        public const int CurrentVersion = 2;
        public int saveVersion = CurrentVersion;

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
        public List<WorkbenchSaveState> workbenchLevels = new List<WorkbenchSaveState>();
        public List<string> purchasedWorkbenchIds = new List<string>(); // legacy, migrated on load
        public List<string> hiredTechnicianIds = new List<string>();
        public List<string> promotedTechnicianIds = new List<string>();
        public List<string> completedTrainingIds = new List<string>();
        public List<string> activatedSupplierIds = new List<string>();
        public List<string> completedResearchIds = new List<string>();
        public List<string> activeContractIds = new List<string>();
        public List<string> completedContractIds = new List<string>();
        public List<string> contractProgressKeys = new List<string>();
        public List<int> contractProgressValues = new List<int>();
        public List<float> activeContractRemainingSeconds = new List<float>();

        // Parts inventory and deliveries
        public List<string> partStockKeys = new List<string>();
        public List<int> partStockValues = new List<int>();
        public List<string> pendingPartOrderIds = new List<string>();
        public List<int> pendingPartOrderQuantities = new List<int>();
        public List<float> pendingPartOrderRemainingSeconds = new List<float>();
        public bool stockInitialized;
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
        public string assignedBenchId; // ID of the bench they are working on, if any
        public double dailyWage;
        public float speedMultiplier;
        public float qualityBonus;
        public int specializationIndex;
    }
}


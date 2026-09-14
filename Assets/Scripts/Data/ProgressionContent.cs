using System;
using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    #region Shop Evolution

    [Serializable]
    public class ShopLevelDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public int reputationRequired;
        public int maxWorkbenches;
        public int maxTechnicians;
        public int maxCashiers;
        public int waitingSeatCount = 3;
        public Color wallColor = new Color(0.52f, 0.58f, 0.64f, 1f);
        public Color floorColor = new Color(0.2f, 0.2f, 0.22f);
        public Vector3 cameraPosition = new Vector3(0, 10, 0);
        public float cameraSize = 7.5f;
        public VisualChange[] visualChanges;
    }

    [Serializable]
    public class RoomBuildItemDef
    {
        public string id;
        public string displayName;
        public string description;
        public double cost;
        public string effect;
        public string visualPrefabType;
        public Vector3 localPosition;
        public Vector3 localScale = Vector3.one;
        public Color color = Color.white;
    }

    [Serializable]
    public class RoomDefinition
    {
        public string id;
        public string displayName;
        public string description;
        public string theme;
        public bool isExteriorModule;
        public Vector3 position;
        public Vector3 size = new Vector3(14f, 3f, 8f);
        public int unlockShopLevel;
        public double unlockCost;
        public int reputationRequired;
        public string requiredRoomId;
        public int requiredRoomLevel;
        public string[] requiredTrainingIds;
        public GameObject prefab;
        public Vector3 entryPoint;
        public Vector3 exitPoint;
        public string[] gameplaySlots;
        public List<RoomBuildItemDef> constructionItems = new List<RoomBuildItemDef>();
        public Color floorColor = new Color(0.2f, 0.2f, 0.22f);
        public Color wallColor = new Color(0.52f, 0.58f, 0.64f, 1f);
        public Color accentColor = new Color(0.2f, 0.6f, 0.8f);
    }

    [Serializable]
    public class VisualChange
    {
        public string targetName;
        public Vector3 newPosition;
        public Vector3 newScale = Vector3.one;
        public Color newColor = Color.white;
        public bool createIfMissing;
        public string prefabType;
    }

    #endregion

    #region Workbenches

    /// <summary>
    /// A tier (level) of the workbench upgrade ladder: Basique → Standard → Pro →
    /// Premium → Expert → Diagnostic. Bench slots (see WorkbenchSlotDef) each start at
    /// tier 0 (Basique) and are upgraded individually; the list index IS the tier level.
    /// </summary>
    [Serializable]
    public class WorkbenchDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float speedMultiplier = 1f;
        public float qualityMultiplier = 1f;
        public Color tierColor = new Color(0.55f, 0.5f, 0.42f);
        public string[] requiredUpgradeIds;
    }

    /// <summary>
    /// A physical bench slot in the shop. Buying a bench always occupies the next free
    /// slot with a Basique workbench; each slot is then upgraded independently.
    /// </summary>
    [Serializable]
    public class WorkbenchSlotDef
    {
        public string id;
        public Vector3 placementPosition;
        public bool placementPositionIsLocal;
    }

    #endregion

    #region Employees (roles)

    /// <summary>
    /// Shared promotion-chain fields for technician and cashier roles. Both chains use
    /// the same hire/promote/level-up mechanics: only the role without promoteFromId is
    /// hireable, other roles are reached by promoting an employee one step at a time.
    /// </summary>
    [Serializable]
    public class EmployeeRoleDefBase
    {
        public string id;
        public string roleName;
        public string description;
        public double hiringCost;
        public double dailyWage;
        public string promoteFromId;
        public double promotionCost;
        public double promotionDailyWage;
        public double levelUpCostBase = 300;
        public double levelUpCostStep = 100;
        public double levelUpWageIncrease = 5;
        public int maxLevel = 10;
    }

    [Serializable]
    public class TechnicianRoleDef : EmployeeRoleDefBase
    {
        public float baseSpeed;
        public float baseQuality;
        public DeviceCategory specialization;
        public int minLevel;
        public float experienceMultiplier = 1f;
        public float levelUpSpeedStep = 0.1f;
        public float levelUpQualityStep = 0.1f;
    }

    #endregion

    #region Cashier & Cash Desk

    /// <summary>
    /// A level of the cash desk upgrade ladder (Basic → Modern → High Performance).
    /// The list index IS the cash desk level. The effective cashier capacity is the
    /// minimum of the cash desk level's maxCashiers and the current shop level's
    /// maxCashiers.
    /// </summary>
    [Serializable]
    public class CashDeskLevelDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public int reputationRequired;
        public int maxCashiers;
        public float intakeSpeedMultiplier = 1f;
        public float phoneBonus;
    }

    /// <summary>
    /// A role in the cashier promotion chain (Hôte d'Accueil → Réceptionniste →
    /// Chef de l'Accueil). Only the role WITHOUT promoteFromId is directly hireable.
    /// </summary>
    [Serializable]
    public class CashierRoleDef : EmployeeRoleDefBase
    {
        public float intakeSpeed = 1f;
        public float phoneBonus;
        public float levelUpIntakeStep = 0.05f;
    }

    #endregion

    #region Training

    [Serializable]
    public class TrainingDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float durationDays;
        public float speedBonus;
        public float qualityBonus;
        public DeviceCategory unlocksCategory;
        public bool unlocksNewDevices;
        public string[] deviceIdsToUnlock;
        public string[] requiredTrainingIds;
    }

    #endregion

    #region Tools

    [Serializable]
    public class ToolDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float speedBonus;
        public float qualityBonus;
        public string[] requiredUpgradeIds;
        public string visualPrefabType;
        public Vector3 shelfPosition;
        public Vector3 shelfScale = Vector3.one;
    }

    #endregion

    #region Machines

    [Serializable]
    public class MachineDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public DeviceCategory[] unlocksDeviceCategories;
        public float speedBonus;
        public float qualityBonus;
        public string[] requiredUpgradeIds;
        public string visualPrefabType;
        public Vector3 placementPosition;
        public Vector3 placementScale = Vector3.one;
    }

    #endregion

    #region Reception

    [Serializable]
    public class ReceptionDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float satisfactionBonus;
        public float reputationBonus;
        public float patienceBonus;
        public string[] requiredUpgradeIds;
        public string visualPrefabType;
        public Vector3 placementPosition;
        public Vector3 placementScale = Vector3.one;
    }

    #endregion

    #region Client Segments

    [Serializable]
    public class ClientSegmentDef
    {
        public string id;
        public string name;
        public string description;
        public int reputationRequired;
        public double budgetMultiplier;
        public float patienceMultiplier;
        public float reputationRewardMultiplier;
        public DeviceCategory[] preferredDeviceCategories;
    }

    #endregion

    #region Contracts

    [Serializable]
    public class ContractDef
    {
        public string id;
        public string title;
        public string description;
        public int requiredRepairs;
        public DeviceCategory requiredCategory;
        public bool anyCategory;
        public double financialReward;
        public float reputationReward;
        public float timeLimitSeconds;
        public float reputationRequired;
        public string[] requiredUpgradeIds;
    }

    #endregion

    #region Decorations

    [Serializable]
    public class DecorationDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float reputationBonus;
        public float satisfactionBonus;
        public string visualPrefabType;
        public Vector3 placementPosition;
        public Vector3 placementScale = Vector3.one;
    }

    #endregion

    #region Automation

    [Serializable]
    public class AutomationDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public string automationType;
        public float effectValue;
        public string[] requiredUpgradeIds;
    }

    #endregion

    #region Research

    [Serializable]
    public class ResearchDef
    {
        public string id;
        public string name;
        public string description;
        public double cost;
        public float durationSeconds;
        public float speedBonus;
        public float qualityBonus;
        public float costReduction;
        public DeviceCategory[] unlocksDeviceCategories;
        public string[] unlocksContractIds;
        public string[] requiredResearchIds;
    }

    #endregion

    #region Progression Content Container

    [CreateAssetMenu(fileName = "ProgressionContent", menuName = "Tycoon/Progression Content", order = 100)]
    public class ProgressionContent : ScriptableObject
    {
        public List<ShopLevelDef> shopLevels = new List<ShopLevelDef>();
        public List<RoomDefinition> rooms = new List<RoomDefinition>();
        public List<WorkbenchDef> workbenchTiers = new List<WorkbenchDef>();
        public List<WorkbenchSlotDef> workbenchSlots = new List<WorkbenchSlotDef>();
        public double newWorkbenchCost = 800;
        public List<TechnicianRoleDef> technicianRoles = new List<TechnicianRoleDef>();
        public List<CashierRoleDef> cashierRoles = new List<CashierRoleDef>();
        public List<CashDeskLevelDef> cashDeskLevels = new List<CashDeskLevelDef>();
        public List<TrainingDef> trainingCourses = new List<TrainingDef>();
        public List<ToolDef> tools = new List<ToolDef>();
        public List<MachineDef> machines = new List<MachineDef>();
        public List<ReceptionDef> receptionUpgrades = new List<ReceptionDef>();
        public List<ClientSegmentDef> clientSegments = new List<ClientSegmentDef>();
        public List<ContractDef> contracts = new List<ContractDef>();
        public List<DecorationDef> decorations = new List<DecorationDef>();
        public List<AutomationDef> automationUpgrades = new List<AutomationDef>();
        public List<ResearchDef> researchProjects = new List<ResearchDef>();

        public void EnsureRoomDefaults()
        {
            if (rooms == null) rooms = new List<RoomDefinition>();
            foreach (var room in rooms)
            {
                if (room == null || (room.constructionItems != null && room.constructionItems.Count > 0)) continue;
                room.constructionItems = CreateDefaultRoomBuildItems(room.id);
            }
        }

        public static ProgressionContent CreateDefault()
        {
            var content = ScriptableObject.CreateInstance<ProgressionContent>();
            content.shopLevels = CreateDefaultShopLevels();
            content.rooms = CreateDefaultRooms();
            content.workbenchTiers = CreateDefaultWorkbenchTiers();
            content.workbenchSlots = CreateDefaultWorkbenchSlots();
            content.technicianRoles = CreateDefaultTechnicianRoles();
            content.cashierRoles = CreateDefaultCashierRoles();
            content.cashDeskLevels = CreateDefaultCashDeskLevels();
            content.trainingCourses = CreateDefaultTrainingCourses();
            content.tools = CreateDefaultTools();
            content.machines = CreateDefaultMachines();
            content.receptionUpgrades = CreateDefaultReceptionUpgrades();
            content.clientSegments = CreateDefaultClientSegments();
            content.contracts = CreateDefaultContracts();
            content.decorations = CreateDefaultDecorations();
            content.automationUpgrades = CreateDefaultAutomation();
            content.researchProjects = CreateDefaultResearch();
            return content;
        }

        private static List<ShopLevelDef> CreateDefaultShopLevels()
        {
            return new List<ShopLevelDef>
            {
                new ShopLevelDef { id = "shop_garage", name = "Garage", description = "Un petit garage au fond d'une ruelle. L'odeur de renfermé et les ampoules qui clignotent donnent le ton.", cost = 0, reputationRequired = 0, maxWorkbenches = 1, maxTechnicians = 1, maxCashiers = 1, waitingSeatCount = 3, cameraSize = 8f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_small_workshop", name = "Petit Atelier", description = "Un vrai local avec de la lumière. On commence à respirer.", cost = 500, reputationRequired = 5, maxWorkbenches = 2, maxTechnicians = 2, maxCashiers = 1, waitingSeatCount = 4, cameraSize = 7.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_modern_workshop", name = "Atelier Moderne", description = "Étagères rangées, bons outils, bonne ambiance.", cost = 2000, reputationRequired = 15, maxWorkbenches = 3, maxTechnicians = 3, maxCashiers = 2, waitingSeatCount = 5, cameraSize = 7f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_big_workshop", name = "Grand Atelier", description = "On commence à avoir de la place. Plusieurs techniciens peuvent travailler en même temps.", cost = 6000, reputationRequired = 30, maxWorkbenches = 4, maxTechnicians = 5, maxCashiers = 2, waitingSeatCount = 6, cameraSize = 6.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_repair_center", name = "Centre de Réparation", description = "Un vrai centre professionnel. Les clients viennent de toute la ville.", cost = 15000, reputationRequired = 50, maxWorkbenches = 6, maxTechnicians = 8, maxCashiers = 3, waitingSeatCount = 8, cameraSize = 6f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_national_center", name = "Centre National", description = "Plusieurs agences, des techniciens partout. On rayonne au niveau national.", cost = 40000, reputationRequired = 80, maxWorkbenches = 8, maxTechnicians = 12, maxCashiers = 3, waitingSeatCount = 10, cameraSize = 5.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
                new ShopLevelDef { id = "shop_headquarters", name = "Siège Social", description = "L'empire de la réparation. Rien ne vous résiste.", cost = 100000, reputationRequired = 120, maxWorkbenches = 12, maxTechnicians = 20, maxCashiers = 4, waitingSeatCount = 12, cameraSize = 5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.52f, 0.58f, 0.64f, 1f) } } },
            };
        }

        public static List<RoomDefinition> CreateDefaultRooms()
        {
            return new List<RoomDefinition>
            {
                new RoomDefinition
                {
                    id = "main_workshop",
                    displayName = "Atelier principal",
                    description = "La pièce de départ où les appareils sont réparés.",
                    theme = "Réparation",
                    position = Vector3.zero,
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 0,
                    entryPoint = new Vector3(0f, 0f, -4.5f),
                    exitPoint = new Vector3(0f, 0f, 4.5f),
                    gameplaySlots = new[] { "bench_1" },
                    constructionItems = CreateDefaultRoomBuildItems("main_workshop"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.2f, 0.6f, 0.8f)
                },
                new RoomDefinition
                {
                    id = "storage",
                    displayName = "Réserve",
                    description = "Un espace de stockage pour les composants et les pièces détachées.",
                    theme = "Stockage",
                    position = new Vector3(17f, 0f, 0f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 1,
                    unlockCost = 1200,
                    reputationRequired = 12,
                    entryPoint = new Vector3(-5.5f, 0f, 0f),
                    exitPoint = new Vector3(-5.5f, 0f, 0f),
                    gameplaySlots = new[] { "bench_2", "bench_3", "bench_4", "bench_5", "bench_6" },
                    constructionItems = CreateDefaultRoomBuildItems("storage"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.85f, 0.58f, 0.25f)
                },
                new RoomDefinition
                {
                    id = "reception",
                    displayName = "Accueil",
                    description = "La zone où les clients sont accueillis et attendent leur appareil.",
                    theme = "Client",
                    position = new Vector3(0f, 0f, 8f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 2,
                    unlockCost = 2200,
                    reputationRequired = 20,
                    requiredRoomId = "storage",
                    requiredRoomLevel = 2,
                    entryPoint = new Vector3(0f, 0f, -3.5f),
                    exitPoint = new Vector3(0f, 0f, -3.5f),
                    constructionItems = CreateDefaultRoomBuildItems("reception"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.25f, 0.75f, 0.85f)
                },
                new RoomDefinition
                {
                    id = "laboratory",
                    displayName = "Laboratoire",
                    description = "Une salle spécialisée pour les diagnostics avancés.",
                    theme = "Technologie avancée",
                    position = new Vector3(17f, 0f, 8f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 3,
                    unlockCost = 6000,
                    reputationRequired = 35,
                    requiredRoomId = "storage",
                    requiredRoomLevel = 3,
                    requiredTrainingIds = new[] { "training_diagnostic" },
                    entryPoint = new Vector3(-5.5f, 0f, 0f),
                    exitPoint = new Vector3(-5.5f, 0f, 0f),
                    gameplaySlots = new[] { "bench_7", "bench_8", "bench_9", "bench_10" },
                    constructionItems = CreateDefaultRoomBuildItems("laboratory"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.3f, 0.8f, 1f)
                },
                new RoomDefinition
                {
                    id = "office",
                    displayName = "Bureau",
                    description = "Un bureau pour gérer l'activité et les contrats du magasin.",
                    theme = "Administration",
                    position = new Vector3(0f, 0f, 16f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 4,
                    unlockCost = 9000,
                    reputationRequired = 50,
                    requiredRoomId = "reception",
                    requiredRoomLevel = 3,
                    entryPoint = new Vector3(0f, 0f, -3.5f),
                    exitPoint = new Vector3(0f, 0f, -3.5f),
                    constructionItems = CreateDefaultRoomBuildItems("office"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.8f, 0.6f, 0.35f)
                },
                new RoomDefinition
                {
                    id = "premium_lab",
                    displayName = "Salle premium",
                    description = "Un espace haut de gamme pour les réparations les plus exigeantes.",
                    theme = "Réparation haut de gamme",
                    position = new Vector3(17f, 0f, 16f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 5,
                    unlockCost = 14000,
                    reputationRequired = 75,
                    requiredRoomId = "laboratory",
                    requiredRoomLevel = 3,
                    entryPoint = new Vector3(-5.5f, 0f, 0f),
                    exitPoint = new Vector3(-5.5f, 0f, 0f),
                    gameplaySlots = new[] { "bench_11", "bench_12" },
                    constructionItems = CreateDefaultRoomBuildItems("premium_lab"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.9f, 0.55f, 0.95f)
                },
                new RoomDefinition
                {
                    id = "break_room",
                    displayName = "Salle de pause",
                    description = "Un espace détente où les techniciens rechargent les batteries.",
                    theme = "Pause",
                    position = new Vector3(17f, 0f, 24f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 6,
                    unlockCost = 12000,
                    reputationRequired = 80,
                    requiredRoomId = "premium_lab",
                    requiredRoomLevel = 3,
                    entryPoint = new Vector3(-5.5f, 0f, 0f),
                    exitPoint = new Vector3(-5.5f, 0f, 0f),
                    constructionItems = CreateDefaultRoomBuildItems("break_room"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.85f, 0.58f, 0.28f)
                },
                new RoomDefinition
                {
                    id = "showroom",
                    displayName = "Salle d'exposition",
                    description = "Une vitrine prestigieuse pour présenter les meilleurs résultats du magasin.",
                    theme = "Prestige",
                    position = new Vector3(0f, 0f, 24f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 6,
                    unlockCost = 20000,
                    reputationRequired = 100,
                    requiredRoomId = "office",
                    requiredRoomLevel = 3,
                    entryPoint = new Vector3(0f, 0f, -3.5f),
                    exitPoint = new Vector3(0f, 0f, -3.5f),
                    constructionItems = CreateDefaultRoomBuildItems("showroom"),
                    floorColor = new Color(0.2f, 0.2f, 0.22f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.95f, 0.75f, 0.3f)
                },
                new RoomDefinition
                {
                    id = "parking_part_1",
                    displayName = "Parking — partie 1",
                    description = "Le premier emplacement de stationnement à côté de l'atelier.",
                    theme = "Parking",
                    isExteriorModule = true,
                    position = new Vector3(-14f, 0f, 0f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 1,
                    unlockCost = 1200,
                    reputationRequired = 10,
                    entryPoint = Vector3.zero,
                    exitPoint = Vector3.zero,
                    constructionItems = CreateDefaultRoomBuildItems("parking_part_1"),
                    floorColor = new Color(0.32f, 0.34f, 0.36f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.25f, 0.7f, 0.9f)
                },
                new RoomDefinition
                {
                    id = "parking_part_2",
                    displayName = "Parking — partie 2",
                    description = "Le second emplacement complète le parking de l'atelier.",
                    theme = "Parking",
                    isExteriorModule = true,
                    position = new Vector3(-14f, 0f, 8f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 2,
                    unlockCost = 1800,
                    reputationRequired = 20,
                    requiredRoomId = "parking_part_1",
                    requiredRoomLevel = 0,
                    entryPoint = Vector3.zero,
                    exitPoint = Vector3.zero,
                    constructionItems = CreateDefaultRoomBuildItems("parking_part_2"),
                    floorColor = new Color(0.32f, 0.34f, 0.36f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.25f, 0.7f, 0.9f)
                },
                new RoomDefinition
                {
                    id = "delivery_zone",
                    displayName = "Zone de livraison",
                    description = "Un espace extérieur réservé à la réception des composants et des colis.",
                    theme = "Livraison",
                    isExteriorModule = true,
                    position = new Vector3(-14f, 0f, 16f),
                    size = new Vector3(14f, 3f, 8f),
                    unlockShopLevel = 2,
                    unlockCost = 2500,
                    reputationRequired = 25,
                    entryPoint = Vector3.zero,
                    exitPoint = Vector3.zero,
                    constructionItems = CreateDefaultRoomBuildItems("delivery_zone"),
                    floorColor = new Color(0.35f, 0.37f, 0.4f),
                    wallColor = new Color(0.52f, 0.58f, 0.64f, 1f),
                    accentColor = new Color(0.95f, 0.62f, 0.18f)
                }
            };
        }

        private static List<RoomBuildItemDef> CreateDefaultRoomBuildItems(string roomId)
        {
            switch (roomId)
            {
                case "parking_part_1":
                case "parking_part_2":
                case "delivery_zone":
                    return new List<RoomBuildItemDef>();
                case "storage":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "storage_shelves", displayName = "Étagères de stockage", description = "Range les pièces détachées et augmente la capacité de réserve.", cost = 450, effect = "+10 capacité de composants", visualPrefabType = "shelf", localPosition = new Vector3(-4f, 0f, 0f), localScale = new Vector3(1.2f, 1.2f, 1.2f), color = new Color(0.8f, 0.52f, 0.2f) },
                        new RoomBuildItemDef { id = "storage_boxes", displayName = "Cartons de composants", description = "Un premier stock de pièces détachées.", cost = 300, effect = "+5 capacité de composants", visualPrefabType = "box", localPosition = new Vector3(-1.8f, 0f, -2f), localScale = Vector3.one, color = new Color(0.64f, 0.42f, 0.2f) },
                        new RoomBuildItemDef { id = "storage_worktable", displayName = "Table de préparation", description = "Prépare les commandes plus efficacement.", cost = 900, effect = "+5 % efficacité logistique", visualPrefabType = "table", localPosition = new Vector3(2f, 0f, 1.8f), localScale = Vector3.one, color = new Color(0.35f, 0.4f, 0.48f) },
                        new RoomBuildItemDef { id = "storage_inventory", displayName = "Armoire d'inventaire", description = "Centralise le suivi des composants.", cost = 1600, effect = "+10 capacité de composants", visualPrefabType = "cabinet", localPosition = new Vector3(4.5f, 0f, -1.8f), localScale = Vector3.one, color = new Color(0.25f, 0.35f, 0.45f) }
                    };
                case "reception":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "reception_counter", displayName = "Comptoir d'accueil", description = "Le point central de la prise en charge client.", cost = 1000, effect = "+1 poste d'accueil", visualPrefabType = "counter", localPosition = new Vector3(0f, 0f, 1.5f), localScale = new Vector3(1.4f, 1f, 1f), color = new Color(0.18f, 0.42f, 0.58f) },
                        new RoomBuildItemDef { id = "reception_seats", displayName = "Zone d'attente", description = "Des sièges confortables pour les clients.", cost = 650, effect = "+2 places d'attente", visualPrefabType = "chair", localPosition = new Vector3(-2.2f, 0f, -1.6f), localScale = Vector3.one, color = new Color(0.3f, 0.35f, 0.42f) },
                        new RoomBuildItemDef { id = "reception_register", displayName = "Caisse", description = "Accélère la gestion des paiements.", cost = 1200, effect = "+10 % vitesse de réception", visualPrefabType = "monitor", localPosition = new Vector3(2.2f, 0f, 1.1f), localScale = Vector3.one, color = new Color(0.15f, 0.7f, 0.65f) },
                        new RoomBuildItemDef { id = "reception_decor", displayName = "Décoration d'accueil", description = "Une ambiance plus chaleureuse pour les clients.", cost = 500, effect = "+2 réputation", visualPrefabType = "plant", localPosition = new Vector3(5f, 0f, -2.4f), localScale = Vector3.one, color = new Color(0.2f, 0.65f, 0.3f) }
                    };
                case "laboratory":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "lab_diagnostic", displayName = "Poste de diagnostic", description = "Analyse les appareils complexes.", cost = 2200, effect = "+15 % qualité de réparation", visualPrefabType = "machine", localPosition = new Vector3(-2.5f, 0f, 0f), localScale = new Vector3(1.2f, 1.2f, 1.2f), color = new Color(0.18f, 0.58f, 0.82f) },
                        new RoomBuildItemDef { id = "lab_oscilloscope", displayName = "Oscilloscope", description = "Permet de détecter les signaux défaillants.", cost = 1800, effect = "+10 % vitesse de diagnostic", visualPrefabType = "monitor", localPosition = new Vector3(1f, 0f, 1.5f), localScale = Vector3.one, color = new Color(0.2f, 0.75f, 0.95f) },
                        new RoomBuildItemDef { id = "lab_cleanroom", displayName = "Zone propre", description = "Un espace protégé pour les réparations sensibles.", cost = 3500, effect = "+10 % qualité de réparation", visualPrefabType = "table", localPosition = new Vector3(3.8f, 0f, -1.5f), localScale = Vector3.one, color = new Color(0.6f, 0.72f, 0.82f) }
                    };
                case "office":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "office_desk", displayName = "Bureau administratif", description = "Un espace dédié à la gestion du magasin.", cost = 1200, effect = "+5 % revenus des contrats", visualPrefabType = "table", localPosition = new Vector3(0f, 0f, 0f), localScale = new Vector3(1.2f, 1.2f, 1.2f), color = new Color(0.5f, 0.3f, 0.18f) },
                        new RoomBuildItemDef { id = "office_computer", displayName = "Ordinateur de gestion", description = "Centralise les rapports et les objectifs.", cost = 1800, effect = "+5 % XP", visualPrefabType = "monitor", localPosition = new Vector3(0f, 0f, 1f), localScale = Vector3.one, color = new Color(0.15f, 0.55f, 0.82f) },
                        new RoomBuildItemDef { id = "office_decor", displayName = "Décoration administrative", description = "Donne du prestige au bureau.", cost = 800, effect = "+3 réputation", visualPrefabType = "plant", localPosition = new Vector3(4.5f, 0f, -2.4f), localScale = Vector3.one, color = new Color(0.2f, 0.65f, 0.3f) }
                    };
                case "premium_lab":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "premium_bench", displayName = "Établi premium", description = "Une station haut de gamme pour les appareils délicats.", cost = 5000, effect = "+20 % qualité de réparation", visualPrefabType = "bench", localPosition = new Vector3(0f, 0f, 0f), localScale = Vector3.one, color = new Color(0.72f, 0.42f, 0.85f) },
                        new RoomBuildItemDef { id = "premium_microscope", displayName = "Microscope professionnel", description = "Travaille sur les composants les plus fins.", cost = 4200, effect = "+15 % précision", visualPrefabType = "monitor", localPosition = new Vector3(2.5f, 0f, 1.5f), localScale = Vector3.one, color = new Color(0.72f, 0.52f, 0.95f) },
                        new RoomBuildItemDef { id = "premium_decor", displayName = "Finition premium", description = "Une présentation à la hauteur des clients exigeants.", cost = 2500, effect = "+5 réputation", visualPrefabType = "plant", localPosition = new Vector3(-4.5f, 0f, -2.4f), localScale = Vector3.one, color = new Color(0.7f, 0.32f, 0.85f) }
                    };
                case "break_room":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "break_sofa", displayName = "Canapé de repos", description = "Un canapé pour que les techniciens se détendent.", cost = 900, effect = "+5 % satisfaction", visualPrefabType = "table", localPosition = new Vector3(-2.5f, 0f, -2f), localScale = new Vector3(1.8f, 0.6f, 1f), color = new Color(0.5f, 0.32f, 0.2f) },
                        new RoomBuildItemDef { id = "break_table", displayName = "Table de pause", description = "Un coin repas pour les pauses.", cost = 600, effect = "+5 % satisfaction", visualPrefabType = "table", localPosition = new Vector3(2f, 0f, 1f), localScale = new Vector3(1.2f, 1f, 1.2f), color = new Color(0.45f, 0.38f, 0.28f) },
                        new RoomBuildItemDef { id = "break_coffee", displayName = "Machine à café", description = "Un bon café remonte le moral des équipes.", cost = 800, effect = "+10 % moral des employés", visualPrefabType = "cabinet", localPosition = new Vector3(0f, 0f, -1.8f), localScale = Vector3.one, color = new Color(0.35f, 0.24f, 0.18f) },
                        new RoomBuildItemDef { id = "break_plant", displayName = "Plante détente", description = "Un peu de verdure pour décompresser.", cost = 400, effect = "+3 réputation", visualPrefabType = "plant", localPosition = new Vector3(5f, 0f, 2.4f), localScale = Vector3.one, color = new Color(0.25f, 0.65f, 0.35f) }
                    };
                case "showroom":
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "showcase_pedestal", displayName = "Présentoir principal", description = "Expose les meilleures réparations du magasin.", cost = 3000, effect = "+5 réputation", visualPrefabType = "table", localPosition = new Vector3(0f, 0f, 0f), localScale = new Vector3(1.3f, 1.3f, 1.3f), color = new Color(0.75f, 0.55f, 0.18f) },
                        new RoomBuildItemDef { id = "showcase_lighting", displayName = "Éclairage d'exposition", description = "Met en valeur les appareils réparés.", cost = 2200, effect = "+5 % satisfaction", visualPrefabType = "light", localPosition = new Vector3(0f, 0f, 2f), localScale = Vector3.one, color = new Color(1f, 0.78f, 0.35f) },
                        new RoomBuildItemDef { id = "showcase_plants", displayName = "Décoration prestige", description = "Une finition élégante pour la vitrine.", cost = 1800, effect = "+8 réputation", visualPrefabType = "plant", localPosition = new Vector3(4.5f, 0f, -2.4f), localScale = Vector3.one, color = new Color(0.25f, 0.7f, 0.38f) }
                    };
                default:
                    return new List<RoomBuildItemDef>
                    {
                        new RoomBuildItemDef { id = "workbench", displayName = "Établi de réparation", description = "Le premier poste de travail de l'atelier.", cost = 0, effect = "+1 poste de réparation", visualPrefabType = "bench", localPosition = new Vector3(3.5f, 0f, 0.8f), localScale = Vector3.one, color = new Color(0.35f, 0.42f, 0.5f) },
                        new RoomBuildItemDef { id = "chair", displayName = "Chaise technicien", description = "Un siège confortable pour travailler efficacement.", cost = 250, effect = "+2 % vitesse de réparation", visualPrefabType = "chair", localPosition = new Vector3(3.5f, 0f, -0.9f), localScale = Vector3.one, color = new Color(0.3f, 0.34f, 0.4f) },
                        new RoomBuildItemDef { id = "tool_cabinet", displayName = "Armoire à outils", description = "Les outils restent rangés et accessibles.", cost = 600, effect = "+5 % qualité", visualPrefabType = "cabinet", localPosition = new Vector3(-4.5f, 0f, 2.5f), localScale = Vector3.one, color = new Color(0.25f, 0.35f, 0.45f) },
                        new RoomBuildItemDef { id = "computer", displayName = "Ordinateur de diagnostic", description = "Aide à identifier les pannes plus rapidement.", cost = 900, effect = "+5 % vitesse de diagnostic", visualPrefabType = "monitor", localPosition = new Vector3(-2.5f, 0f, 2.5f), localScale = Vector3.one, color = new Color(0.12f, 0.5f, 0.82f) },
                        new RoomBuildItemDef { id = "machine", displayName = "Machine de diagnostic", description = "Un équipement avancé pour les réparations complexes.", cost = 2500, effect = "+15 % efficacité", visualPrefabType = "machine", localPosition = new Vector3(0f, 0f, 2.5f), localScale = Vector3.one, color = new Color(0.18f, 0.58f, 0.82f) },
                        new RoomBuildItemDef { id = "shelf", displayName = "Étagère", description = "Stocke les composants du quotidien.", cost = 450, effect = "+5 capacité", visualPrefabType = "shelf", localPosition = new Vector3(5f, 0f, 2.7f), localScale = Vector3.one, color = new Color(0.72f, 0.48f, 0.22f) },
                        new RoomBuildItemDef { id = "plant", displayName = "Décoration végétale", description = "Un atelier plus agréable pour tous.", cost = 300, effect = "+1 réputation", visualPrefabType = "plant", localPosition = new Vector3(-5.2f, 0f, -2.5f), localScale = Vector3.one, color = new Color(0.2f, 0.65f, 0.3f) }
                    };
            }
        }

        private static List<WorkbenchDef> CreateDefaultWorkbenchTiers()
        {
            return new List<WorkbenchDef>
            {
                new WorkbenchDef { id = "tier_basic", name = "Établi Basique", description = "Un établi fonctionnel, un peu bancal mais on fait avec.", cost = 0, speedMultiplier = 1f, qualityMultiplier = 1f, tierColor = new Color(0.55f, 0.5f, 0.42f) },
                new WorkbenchDef { id = "tier_standard", name = "Établi Standard", description = "Un établi solide avec un bon plan de travail.", cost = 800, speedMultiplier = 1.05f, qualityMultiplier = 1.02f, tierColor = new Color(0.35f, 0.65f, 0.45f) },
                new WorkbenchDef { id = "tier_pro", name = "Établi Pro", description = "Plan de travail large, éclairage intégré, prises multiples.", cost = 2500, speedMultiplier = 1.1f, qualityMultiplier = 1.05f, tierColor = new Color(0.25f, 0.55f, 0.85f) },
                new WorkbenchDef { id = "tier_premium", name = "Établi Premium", description = "Station de travail professionnelle avec tapis ESD et loupe binoculaire.", cost = 5000, speedMultiplier = 1.2f, qualityMultiplier = 1.1f, tierColor = new Color(0.55f, 0.35f, 0.85f) },
                new WorkbenchDef { id = "tier_expert", name = "Établi Expert", description = "Établi haut de gamme avec extraction de fumée et bras articulé.", cost = 10000, speedMultiplier = 1.25f, qualityMultiplier = 1.15f, tierColor = new Color(0.9f, 0.6f, 0.2f) },
                new WorkbenchDef { id = "tier_diagnostic", name = "Station de Diagnostic", description = "Établi dédié au diagnostic avec équipement de test avancé.", cost = 15000, speedMultiplier = 1.3f, qualityMultiplier = 1.2f, tierColor = new Color(0.2f, 0.75f, 0.7f) },
            };
        }

        private static List<WorkbenchSlotDef> CreateDefaultWorkbenchSlots()
        {
            return new List<WorkbenchSlotDef>
            {
                new WorkbenchSlotDef { id = "bench_1", placementPosition = new Vector3(0f, 0, 0.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_2", placementPosition = new Vector3(3.5f, 0, 0.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_3", placementPosition = new Vector3(5.5f, 0, 2.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_4", placementPosition = new Vector3(5.5f, 0, -2.5f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_5", placementPosition = new Vector3(1.5f, 0, 2.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_6", placementPosition = new Vector3(1.5f, 0, -2.5f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_7", placementPosition = new Vector3(3.5f, 0, 0.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_8", placementPosition = new Vector3(5.5f, 0, 0.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_9", placementPosition = new Vector3(3.5f, 0, 3f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_10", placementPosition = new Vector3(5.5f, 0, 3f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_11", placementPosition = new Vector3(3.5f, 0, 0.8f), placementPositionIsLocal = true },
                new WorkbenchSlotDef { id = "bench_12", placementPosition = new Vector3(5.5f, 0, 0.8f), placementPositionIsLocal = true },
            };
        }

        private static List<TechnicianRoleDef> CreateDefaultTechnicianRoles()
        {
            // Promotion chain: Stagiaire → Technicien → Technicien Junior → Technicien Senior.
            // Only the role WITHOUT promoteFromId is directly hireable; every other role is
            // reached by promoting an existing employee (promoteFromId = previous role).
            return new List<TechnicianRoleDef>
            {
                new TechnicianRoleDef { id = "tech_intern", roleName = "Stagiaire", description = "Apprend sur le tas. Lent mais ne coûte pas cher.", hiringCost = 0, dailyWage = 15, baseSpeed = 0.7f, baseQuality = 0.8f, specialization = DeviceCategory.Smartphone, minLevel = 0, experienceMultiplier = 1.5f },
                new TechnicianRoleDef { id = "tech_regular", roleName = "Technicien", description = "Un stagiaire confirmé, polyvalent et fiable.", hiringCost = 0, dailyWage = 25, baseSpeed = 0.9f, baseQuality = 0.95f, specialization = DeviceCategory.Smartphone, minLevel = 3, experienceMultiplier = 1f, promoteFromId = "tech_intern", promotionCost = 500, promotionDailyWage = 25 },
                new TechnicianRoleDef { id = "tech_junior", roleName = "Technicien Junior", description = "Les bases sont acquises. Travaille correctement.", hiringCost = 0, dailyWage = 40, baseSpeed = 1.05f, baseQuality = 1.05f, specialization = DeviceCategory.Smartphone, minLevel = 6, experienceMultiplier = 0.9f, promoteFromId = "tech_regular", promotionCost = 1500, promotionDailyWage = 40 },
                new TechnicianRoleDef { id = "tech_senior", roleName = "Technicien Senior", description = "Un expert confirmé, rapide et précis.", hiringCost = 0, dailyWage = 60, baseSpeed = 1.2f, baseQuality = 1.15f, specialization = DeviceCategory.Smartphone, minLevel = 9, experienceMultiplier = 0.8f, promoteFromId = "tech_junior", promotionCost = 3000, promotionDailyWage = 60 },
            };
        }

        private static List<CashierRoleDef> CreateDefaultCashierRoles()
        {
            // Promotion chain: Hôte d'Accueil → Réceptionniste → Chef de l'Accueil.
            // Only the role WITHOUT promoteFromId is directly hireable.
            return new List<CashierRoleDef>
            {
                new CashierRoleDef { id = "cashier_starter", roleName = "Hôte d'Accueil", description = "Accueille les clients et prend les appareils en charge.", hiringCost = 0, dailyWage = 15, intakeSpeed = 1f, phoneBonus = 0f },
                new CashierRoleDef { id = "cashier_regular", roleName = "Réceptionniste", description = "Gère la réception plus vite et répond mieux au téléphone.", hiringCost = 0, dailyWage = 25, intakeSpeed = 1.2f, phoneBonus = 0.1f, promoteFromId = "cashier_starter", promotionCost = 400, promotionDailyWage = 25 },
                new CashierRoleDef { id = "cashier_senior", roleName = "Chef de l'Accueil", description = "Un as de l'accueil. Prise en charge éclair.", hiringCost = 0, dailyWage = 40, intakeSpeed = 1.4f, phoneBonus = 0.2f, promoteFromId = "cashier_regular", promotionCost = 1500, promotionDailyWage = 40 },
            };
        }

        private static List<CashDeskLevelDef> CreateDefaultCashDeskLevels()
        {
            return new List<CashDeskLevelDef>
            {
                new CashDeskLevelDef { id = "desk_basic", name = "Caisse Basique", description = "Un simple comptoir d'accueil avec une chaise.", cost = 0, reputationRequired = 0, maxCashiers = 1, intakeSpeedMultiplier = 1f, phoneBonus = 0f },
                new CashDeskLevelDef { id = "desk_modern", name = "Caisse Moderne", description = "Un poste d'accueil équipé. Traite la file plus vite.", cost = 500, reputationRequired = 5, maxCashiers = 2, intakeSpeedMultiplier = 1.15f, phoneBonus = 0.1f },
                new CashDeskLevelDef { id = "desk_advanced", name = "Caisse Haute Performance", description = "Plusieurs caissiers, prise en charge express.", cost = 2500, reputationRequired = 20, maxCashiers = 4, intakeSpeedMultiplier = 1.3f, phoneBonus = 0.2f },
            };
        }

        private static List<TrainingDef> CreateDefaultTrainingCourses()
        {
            return new List<TrainingDef>
            {
                new TrainingDef { id = "training_android", name = "Formation Smartphones Android", description = "Maîtrisez la réparation des smartphones Android.", cost = 400, durationDays = 3, speedBonus = 0.1f, qualityBonus = 0.1f, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "PhoneScreen", "PhoneBattery" } },
                new TrainingDef { id = "training_apple", name = "Formation Apple", description = "Déverrouillez la réparation des écrans et batteries Apple.", cost = 1200, durationDays = 5, speedBonus = 0.15f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.Tablette, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "TabletScreen" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_console", name = "Formation Console", description = "Soudez, dessoudez, réparez toutes les consoles.", cost = 1500, durationDays = 5, speedBonus = 0.1f, qualityBonus = 0.2f, unlocksCategory = DeviceCategory.Console, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "ConsoleDisk" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_pc", name = "Formation PC", description = "Diagnostic et réparation de PC fixes et portables.", cost = 2000, durationDays = 7, speedBonus = 0.15f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.PC, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "LaptopMotherboard", "PCDiagnostics" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_soldering", name = "Formation Soudure", description = "Maîtrisez la micro-soudure et le reballing BGA.", cost = 3000, durationDays = 10, speedBonus = 0.1f, qualityBonus = 0.3f, unlocksNewDevices = false, requiredTrainingIds = new[] { "training_console" } },
                new TrainingDef { id = "training_diagnostic", name = "Formation Diagnostic", description = "Techniques avancées de diagnostic électronique.", cost = 2500, durationDays = 7, speedBonus = 0.2f, qualityBonus = 0.1f, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "PCDiagnostics" }, requiredTrainingIds = new[] { "training_pc" } },
                new TrainingDef { id = "training_tv", name = "Formation TV et Écrans", description = "Réparation de TV, moniteurs et grands écrans.", cost = 3500, durationDays = 8, speedBonus = 0.1f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.TV, unlocksNewDevices = true, requiredTrainingIds = new[] { "training_soldering" } },
                new TrainingDef { id = "training_drone", name = "Formation Drone", description = "Calibration de gyroscopes, réparation de moteurs.", cost = 4000, durationDays = 8, speedBonus = 0.15f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.Drone, unlocksNewDevices = true, requiredTrainingIds = new[] { "training_diagnostic" } },
                new TrainingDef { id = "training_watch", name = "Formation Smartwatch", description = "Micro-réparation de montres connectées.", cost = 3000, durationDays = 6, speedBonus = 0.2f, qualityBonus = 0.2f, unlocksCategory = DeviceCategory.Smartwatch, unlocksNewDevices = true, requiredTrainingIds = new[] { "training_soldering" } },
            };
        }

        private static List<ToolDef> CreateDefaultTools()
        {
            return new List<ToolDef>
            {
                new ToolDef { id = "tool_screwdriver", name = "Tournevis Professionnel", description = "Set de 50 embouts de précision. Indispensable.", cost = 50, speedBonus = 0.05f, qualityBonus = 0.02f, visualPrefabType = "Screwdriver", shelfPosition = new Vector3(2.8f, 1.87f, 3.6f) },
                new ToolDef { id = "tool_precision", name = "Kit de Précision", description = "Pincettes, loupes, tapis magnétique.", cost = 120, speedBonus = 0.05f, qualityBonus = 0.08f, visualPrefabType = "Toolbox", shelfPosition = new Vector3(3.6f, 1.82f, 3.6f) },
                new ToolDef { id = "tool_multimeter", name = "Multimètre", description = "Multimètre numérique haute précision.", cost = 80, speedBonus = 0.08f, qualityBonus = 0.05f, requiredUpgradeIds = new[] { "tool_screwdriver" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(4.3f, 1.82f, 3.6f) },
                new ToolDef { id = "tool_thermal", name = "Caméra Thermique", description = "Repérez les courts-circuits et les points chauds.", cost = 350, speedBonus = 0.15f, qualityBonus = 0.1f, requiredUpgradeIds = new[] { "tool_multimeter" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(2.8f, 2.07f, 3.6f) },
                new ToolDef { id = "tool_microscope", name = "Microscope Digital", description = "Zoom 200x pour souder les plus petits composants.", cost = 500, speedBonus = 0.1f, qualityBonus = 0.2f, requiredUpgradeIds = new[] { "tool_precision" }, visualPrefabType = "Monitor", shelfPosition = new Vector3(3.6f, 2.07f, 3.6f) },
                new ToolDef { id = "tool_soldering", name = "Station de Soudure", description = "Station de soudure à température réglable.", cost = 200, speedBonus = 0.1f, qualityBonus = 0.1f, requiredUpgradeIds = new[] { "tool_screwdriver" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(4.3f, 2.07f, 3.6f) },
                new ToolDef { id = "tool_bga", name = "Station BGA", description = "Station de reballing BGA professionnelle.", cost = 1200, speedBonus = 0.15f, qualityBonus = 0.2f, requiredUpgradeIds = new[] { "tool_soldering", "tool_microscope" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(2.8f, 2.32f, 3.6f) },
                new ToolDef { id = "tool_laser", name = "Machine Laser", description = "Découpe et gravure de précision au laser.", cost = 3000, speedBonus = 0.2f, qualityBonus = 0.15f, requiredUpgradeIds = new[] { "tool_bga" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(3.6f, 2.32f, 3.6f) },
                new ToolDef { id = "tool_3dprinter", name = "Imprimante 3D", description = "Imprimez vos propres pièces de rechange.", cost = 2500, speedBonus = 0.1f, qualityBonus = 0.25f, requiredUpgradeIds = new[] { "tool_bga" }, visualPrefabType = "Toolbox", shelfPosition = new Vector3(4.3f, 2.32f, 3.6f) },
            };
        }

        private static List<MachineDef> CreateDefaultMachines()
        {
            return new List<MachineDef>
            {
                new MachineDef { id = "machine_cleaning", name = "Machine de Nettoyage", description = "Nettoyage par ultrasons pour cartes électroniques.", cost = 800, speedBonus = 0.1f, qualityBonus = 0.1f, placementPosition = new Vector3(6, 0.4f, 2), placementScale = new Vector3(0.6f, 0.5f, 0.4f) },
                new MachineDef { id = "machine_battery", name = "Testeur de Batterie", description = "Teste et analyse les batteries lithium.", cost = 600, speedBonus = 0.08f, qualityBonus = 0.12f, unlocksDeviceCategories = new[] { DeviceCategory.Smartwatch }, placementPosition = new Vector3(6.5f, 0.4f, 1), placementScale = new Vector3(0.4f, 0.4f, 0.4f) },
                new MachineDef { id = "machine_calibration", name = "Machine de Calibrage", description = "Calibre les écrans et les capteurs.", cost = 1500, speedBonus = 0.12f, qualityBonus = 0.15f, unlocksDeviceCategories = new[] { DeviceCategory.TV }, placementPosition = new Vector3(6, 0.4f, -1), placementScale = new Vector3(0.6f, 0.6f, 0.4f) },
                new MachineDef { id = "machine_data_recovery", name = "Récupération de Données", description = "Récupérez les données des disques défaillants.", cost = 4000, speedBonus = 0.1f, qualityBonus = 0.2f, placementPosition = new Vector3(-4, 0.4f, 3), placementScale = new Vector3(0.6f, 0.5f, 0.4f) },
                new MachineDef { id = "machine_screen_test", name = "Testeur d'Écran", description = "Teste la qualité et la réactivité des écrans.", cost = 2000, speedBonus = 0.15f, qualityBonus = 0.15f, placementPosition = new Vector3(-4, 0.4f, -2.5f), placementScale = new Vector3(0.5f, 0.5f, 0.4f) },
                new MachineDef { id = "machine_robot", name = "Robot de Diagnostic", description = "Robot IA de diagnostic automatique.", cost = 10000, speedBonus = 0.25f, qualityBonus = 0.2f, placementPosition = new Vector3(-6, 0.4f, 0), placementScale = new Vector3(0.7f, 0.8f, 0.5f) },
            };
        }

        private static List<ReceptionDef> CreateDefaultReceptionUpgrades()
        {
            return new List<ReceptionDef>
            {
                new ReceptionDef { id = "reception_modern", name = "Comptoir Moderne", description = "Un comptoir d'accueil propre et professionnel.", cost = 300, satisfactionBonus = 0.05f, patienceBonus = 5, placementPosition = new Vector3(-3, 0.5f, 1) },
                new ReceptionDef { id = "reception_sofas", name = "Fauteuils d'Attente", description = "Des fauteuils confortables pour vos clients.", cost = 200, satisfactionBonus = 0.08f, patienceBonus = 10, placementPosition = new Vector3(-4.5f, 0.2f, -2) },
                new ReceptionDef { id = "reception_vending", name = "Distributeur", description = "Distributeur de boissons et snacks.", cost = 400, satisfactionBonus = 0.1f, patienceBonus = 15, placementPosition = new Vector3(-1, 0.4f, 3) },
                new ReceptionDef { id = "reception_coffee", name = "Machine à Café", description = "Un bon café pour les clients qui attendent.", cost = 250, satisfactionBonus = 0.12f, reputationBonus = 0.02f, patienceBonus = 20, placementPosition = new Vector3(0, 0.4f, 3) },
                new ReceptionDef { id = "reception_tv", name = "Télévision", description = "Une télé pour divertir les clients.", cost = 500, satisfactionBonus = 0.1f, patienceBonus = 25, placementPosition = new Vector3(-2, 1.5f, -3) },
                new ReceptionDef { id = "reception_plants", name = "Plantes Vertes", description = "Des plantes pour un cadre agréable.", cost = 150, satisfactionBonus = 0.05f, reputationBonus = 0.05f, placementPosition = new Vector3(6, 0, -3) },
                new ReceptionDef { id = "reception_decor", name = "Décoration Murale", description = "Tableaux et déco pour les murs.", cost = 300, reputationBonus = 0.08f, satisfactionBonus = 0.05f, placementPosition = new Vector3(0, 2f, 4) },
                new ReceptionDef { id = "reception_neon", name = "Enseigne Néon", description = "Une belle enseigne lumineuse pour attirer le regard.", cost = 600, reputationBonus = 0.15f, satisfactionBonus = 0.05f, placementPosition = new Vector3(-7, 2.5f, 2) },
            };
        }

        private static List<ClientSegmentDef> CreateDefaultClientSegments()
        {
            return new List<ClientSegmentDef>
            {
                new ClientSegmentDef { id = "segment_individuals", name = "Particuliers", description = "Des gens du quartier qui ont cassé leur téléphone.", reputationRequired = 0, budgetMultiplier = 1f, patienceMultiplier = 1f, reputationRewardMultiplier = 1f },
                new ClientSegmentDef { id = "segment_students", name = "Étudiants", description = "Étudiants fauchés mais nombreux. Ils rapportent de l'expérience.", reputationRequired = 5, budgetMultiplier = 0.7f, patienceMultiplier = 1.5f, reputationRewardMultiplier = 0.8f },
                new ClientSegmentDef { id = "segment_gamers", name = "Gamers", description = "Prêts à payer cher pour réparer leur setup.", reputationRequired = 15, budgetMultiplier = 1.8f, patienceMultiplier = 0.6f, reputationRewardMultiplier = 1.2f, preferredDeviceCategories = new[] { DeviceCategory.Console, DeviceCategory.PC } },
                new ClientSegmentDef { id = "segment_influencers", name = "Influenceurs", description = "Ils ont besoin de leur matériel TOUT DE SUITE.", reputationRequired = 30, budgetMultiplier = 2.5f, patienceMultiplier = 0.3f, reputationRewardMultiplier = 2f, preferredDeviceCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette } },
                new ClientSegmentDef { id = "segment_business", name = "Entreprises", description = "Contrats réguliers pour l'entretien du parc informatique.", reputationRequired = 50, budgetMultiplier = 3f, patienceMultiplier = 2f, reputationRewardMultiplier = 1.5f, preferredDeviceCategories = new[] { DeviceCategory.PC, DeviceCategory.Laptop } },
                new ClientSegmentDef { id = "segment_schools", name = "Écoles", description = "Forfaits de réparation pour établissements scolaires.", reputationRequired = 40, budgetMultiplier = 1.2f, patienceMultiplier = 3f, reputationRewardMultiplier = 1.3f, preferredDeviceCategories = new[] { DeviceCategory.Tablette, DeviceCategory.Laptop } },
                new ClientSegmentDef { id = "segment_admin", name = "Administrations", description = "Marchés publics lucratifs.", reputationRequired = 75, budgetMultiplier = 4f, patienceMultiplier = 2.5f, reputationRewardMultiplier = 2f, preferredDeviceCategories = new[] { DeviceCategory.PC, DeviceCategory.Laptop, DeviceCategory.TV } },
                new ClientSegmentDef { id = "segment_hospitals", name = "Hôpitaux", description = "Équipement médical de précision. Exige une expertise extrême.", reputationRequired = 100, budgetMultiplier = 5f, patienceMultiplier = 1.5f, reputationRewardMultiplier = 3f, preferredDeviceCategories = new[] { DeviceCategory.PC, DeviceCategory.TV, DeviceCategory.Drone } },
            };
        }

        private static List<ContractDef> CreateDefaultContracts()
        {
            return new List<ContractDef>
            {
                new ContractDef { id = "contract_start", title = "Premières Réparations", description = "Réparer 15 smartphones pour faire vos preuves.", requiredRepairs = 15, financialReward = 750, reputationReward = 10f, timeLimitSeconds = 600f, reputationRequired = 0f },
                new ContractDef { id = "contract_tablets", title = "Vague de Tablettes", description = "Une école vous confie 20 tablettes à réparer.", requiredRepairs = 20, requiredCategory = DeviceCategory.Tablette, financialReward = 2000, reputationReward = 20f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_apple" }, reputationRequired = 10f },
                new ContractDef { id = "contract_gamers", title = "Sauvez le Tournoi", description = "Un tournoi e-sport compte sur vous pour réparer 10 consoles.", requiredRepairs = 10, requiredCategory = DeviceCategory.Console, financialReward = 3000, reputationReward = 25f, timeLimitSeconds = 600f, requiredUpgradeIds = new[] { "training_console" }, reputationRequired = 15f },
                new ContractDef { id = "contract_business_pcs", title = "Parc Informatique", description = "Une PME vous engage pour réparer 25 PC.", requiredRepairs = 25, requiredCategory = DeviceCategory.PC, financialReward = 6000, reputationReward = 35f, timeLimitSeconds = 1200f, requiredUpgradeIds = new[] { "training_pc" }, reputationRequired = 25f },
                new ContractDef { id = "contract_macs", title = "Apple Corps", description = "Réparer 10 MacBook pour une startup branchée.", requiredRepairs = 10, requiredCategory = DeviceCategory.Laptop, financialReward = 5000, reputationReward = 30f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_apple", "tool_bga" }, reputationRequired = 30f },
                new ContractDef { id = "contract_tvs", title = "Écrans Géants", description = "Un hôtel vous confie 5 TV à réparer.", requiredRepairs = 5, requiredCategory = DeviceCategory.TV, financialReward = 4500, reputationReward = 25f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_tv" }, reputationRequired = 35f },
                new ContractDef { id = "contract_drones", title = "Flotte de Drones", description = "Une entreprise de livraison vous confie 15 drones.", requiredRepairs = 15, requiredCategory = DeviceCategory.Drone, financialReward = 8000, reputationReward = 40f, timeLimitSeconds = 1200f, requiredUpgradeIds = new[] { "training_drone", "machine_calibration" }, reputationRequired = 50f },
                new ContractDef { id = "contract_prestige", title = "Contrat Prestige", description = "Réparer 50 appareils de toutes catégories. Le défi ultime.", requiredRepairs = 50, anyCategory = true, financialReward = 25000, reputationReward = 100f, timeLimitSeconds = 1800f, requiredUpgradeIds = new[] { "research_ai_diagnostics" }, reputationRequired = 100f },
            };
        }

        private static List<DecorationDef> CreateDefaultDecorations()
        {
            return new List<DecorationDef>
            {
                new DecorationDef { id = "deco_painting_1", name = "Tableau Abstrait", description = "Une touche d'art dans l'atelier.", cost = 200, reputationBonus = 0.03f, satisfactionBonus = 0.02f, placementPosition = new Vector3(0, 2f, -3.9f) },
                new DecorationDef { id = "deco_painting_2", name = "Poster Vintage", description = "Un poster rétro des années 80.", cost = 150, reputationBonus = 0.02f, satisfactionBonus = 0.03f, placementPosition = new Vector3(0, 2f, 3.9f) },
                new DecorationDef { id = "deco_plant_3", name = "Plante d'Intérieur", description = "Un peu de vert dans l'atelier.", cost = 100, reputationBonus = 0.02f, satisfactionBonus = 0.02f, placementPosition = new Vector3(-5, 0, -3) },
                new DecorationDef { id = "deco_sofa", name = "Canapé d'Accueil", description = "Un vrai canapé pour les clients.", cost = 400, reputationBonus = 0.05f, satisfactionBonus = 0.08f, placementPosition = new Vector3(-2, 0.2f, -3) },
                new DecorationDef { id = "deco_neon_sign", name = "Enseigne Lumineuse", description = "Votre logo en néon. Classe.", cost = 600, reputationBonus = 0.1f, satisfactionBonus = 0.03f, placementPosition = new Vector3(-7, 2.5f, 3) },
                new DecorationDef { id = "deco_clock", name = "Horloge Murale", description = "Une belle horloge industrielle.", cost = 180, reputationBonus = 0.03f, satisfactionBonus = 0.02f, placementPosition = new Vector3(-7.02f, 2.2f, 2f) },
                new DecorationDef { id = "deco_lighting", name = "Éclairage LED", description = "Bandou LED pour un éclairage d'ambiance.", cost = 350, reputationBonus = 0.04f, satisfactionBonus = 0.06f, placementPosition = new Vector3(0, 2.8f, 0) },
                new DecorationDef { id = "deco_logo", name = "Logo Enseigne", description = "Votre logo fièrement affiché.", cost = 500, reputationBonus = 0.08f, satisfactionBonus = 0.02f, placementPosition = new Vector3(7, 2.5f, 0) },
            };
        }

        private static List<AutomationDef> CreateDefaultAutomation()
        {
            return new List<AutomationDef>
            {
                new AutomationDef { id = "auto_diagnostic", name = "Diagnostic Automatique", description = "Les appareils sont diagnostiqués automatiquement à l'arrivée.", cost = 1000, automationType = "auto_diagnostic", effectValue = 1f, requiredUpgradeIds = new[] { "machine_robot" } },
                new AutomationDef { id = "auto_billing", name = "Facturation Automatique", description = "Les clients sont facturés automatiquement en fin de réparation.", cost = 500, automationType = "auto_billing", effectValue = 1f },
                new AutomationDef { id = "auto_cleaning", name = "Robot de Nettoyage", description = "Un robot nettoie l'atelier chaque nuit.", cost = 800, automationType = "auto_cleaning", effectValue = 0.05f },
                new AutomationDef { id = "auto_ai", name = "Assistant IA", description = "Un assistant IA aide les techniciens au diagnostic.", cost = 5000, automationType = "auto_ai", effectValue = 0.15f, requiredUpgradeIds = new[] { "machine_robot", "research_ai_diagnostics" } },
                new AutomationDef { id = "auto_scheduling", name = "Gestion des Rendez-vous", description = "Planification automatique des rendez-vous clients.", cost = 1200, automationType = "auto_scheduling", effectValue = 1f },
            };
        }

        private static List<ResearchDef> CreateDefaultResearch()
        {
            return new List<ResearchDef>
            {
                new ResearchDef { id = "research_soldering_tech", name = "Nouvelles Techniques de Soudure", description = "Développement de techniques de soudure avancées.", cost = 2000, durationSeconds = 60, speedBonus = 0.1f, qualityBonus = 0.05f },
                new ResearchDef { id = "research_diagnostic_ai", name = "Diagnostic par IA", description = "IA pour diagnostiquer les pannes plus rapidement.", cost = 5000, durationSeconds = 120, speedBonus = 0.15f, costReduction = 0.1f, requiredResearchIds = new[] { "research_soldering_tech" } },
                new ResearchDef { id = "research_materials", name = "Matériaux Avancés", description = "Recherche de nouveaux matériaux pour des réparations plus durables.", cost = 3000, durationSeconds = 90, qualityBonus = 0.15f, requiredResearchIds = new[] { "research_soldering_tech" } },
                new ResearchDef { id = "research_console_architecture", name = "Architecture Console", description = "Compréhension approfondie de l'architecture des consoles.", cost = 4000, durationSeconds = 100, speedBonus = 0.1f, qualityBonus = 0.1f, unlocksDeviceCategories = new[] { DeviceCategory.Console }, requiredResearchIds = new[] { "research_soldering_tech" } },
                new ResearchDef { id = "research_data_recovery", name = "Récupération de Données", description = "Techniques avancées de récupération de données.", cost = 6000, durationSeconds = 150, speedBonus = 0.05f, qualityBonus = 0.2f, unlocksDeviceCategories = new[] { DeviceCategory.PC }, requiredResearchIds = new[] { "research_materials" } },
                new ResearchDef { id = "research_wireless", name = "Technologies Sans Fil", description = "Maîtrise des technologies sans fil (Bluetooth, Wi-Fi, NFC).", cost = 3500, durationSeconds = 80, speedBonus = 0.08f, qualityBonus = 0.08f, unlocksDeviceCategories = new[] { DeviceCategory.Smartwatch }, requiredResearchIds = new[] { "research_soldering_tech" } },
                new ResearchDef { id = "research_ai_diagnostics", name = "Diagnostics IA Avancés", description = "Système de diagnostic IA de nouvelle génération.", cost = 15000, durationSeconds = 300, speedBonus = 0.2f, qualityBonus = 0.15f, costReduction = 0.15f, requiredResearchIds = new[] { "research_diagnostic_ai" } },
                new ResearchDef { id = "research_nanotech", name = "Nanotechnologies", description = "Applications des nanotechnologies à la réparation.", cost = 50000, durationSeconds = 600, qualityBonus = 0.3f, speedBonus = 0.1f, requiredResearchIds = new[] { "research_ai_diagnostics", "research_materials" } },
            };
        }
    }

    #endregion
}

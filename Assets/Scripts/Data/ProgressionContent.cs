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
        public int maxStockSize;
        public Color wallColor = new Color(0.27f, 0.26f, 0.25f);
        public Color floorColor = new Color(0.2f, 0.2f, 0.22f);
        public Vector3 buildingSize = new Vector3(14, 3, 8);
        public Vector3 cameraPosition = new Vector3(0, 10, 0);
        public float cameraSize = 7.5f;
        public VisualChange[] visualChanges;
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
    }

    #endregion

    #region Technicians

    [Serializable]
    public class TechnicianRoleDef
    {
        public string id;
        public string roleName;
        public string description;
        public double hiringCost;
        public double dailyWage;
        public float baseSpeed;
        public float baseQuality;
        public DeviceCategory specialization;
        public int minLevel;
        public float experienceMultiplier = 1f;
        public string promoteFromId;
        public double promotionCost;
        public double promotionDailyWage;
        public float levelUpSpeedStep = 0.1f;
        public float levelUpQualityStep = 0.1f;
        public double levelUpCostBase = 300;
        public double levelUpCostStep = 100;
        public double levelUpWageIncrease = 5;
        public int maxLevel = 10;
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

    #region Parts

    [Serializable]
    public class PartDef
    {
        public string id;
        public string name;
        public string description;
        public DeviceCategory deviceCategory;
        public double baseCost;
        public int maxStock;
        public bool availableFromStart;
        public int reputationRequired;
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
        public double financialReward;
        public float reputationReward;
        public float timeLimitSeconds;
        public string[] requiredUpgradeIds;
    }

    #endregion

    #region Suppliers

    [Serializable]
    public class SupplierDef
    {
        public string id;
        public string name;
        public string description;
        public double activationCost;
        public int reputationRequired;
        public float discountMultiplier = 1f;
        public float deliveryTimeMultiplier = 1f;
        public DeviceCategory[] suppliedCategories;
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
        public List<WorkbenchDef> workbenchTiers = new List<WorkbenchDef>();
        public List<WorkbenchSlotDef> workbenchSlots = new List<WorkbenchSlotDef>();
        public double newWorkbenchCost = 800;
        public List<TechnicianRoleDef> technicianRoles = new List<TechnicianRoleDef>();
        public List<TrainingDef> trainingCourses = new List<TrainingDef>();
        public List<ToolDef> tools = new List<ToolDef>();
        public List<MachineDef> machines = new List<MachineDef>();
        public List<ReceptionDef> receptionUpgrades = new List<ReceptionDef>();
        public List<PartDef> parts = new List<PartDef>();
        public List<ClientSegmentDef> clientSegments = new List<ClientSegmentDef>();
        public List<ContractDef> contracts = new List<ContractDef>();
        public List<SupplierDef> suppliers = new List<SupplierDef>();
        public List<DecorationDef> decorations = new List<DecorationDef>();
        public List<AutomationDef> automationUpgrades = new List<AutomationDef>();
        public List<ResearchDef> researchProjects = new List<ResearchDef>();

        public static ProgressionContent CreateDefault()
        {
            var content = ScriptableObject.CreateInstance<ProgressionContent>();
            content.shopLevels = CreateDefaultShopLevels();
            content.workbenchTiers = CreateDefaultWorkbenchTiers();
            content.workbenchSlots = CreateDefaultWorkbenchSlots();
            content.technicianRoles = CreateDefaultTechnicianRoles();
            content.trainingCourses = CreateDefaultTrainingCourses();
            content.tools = CreateDefaultTools();
            content.machines = CreateDefaultMachines();
            content.receptionUpgrades = CreateDefaultReceptionUpgrades();
            content.parts = CreateDefaultParts();
            content.clientSegments = CreateDefaultClientSegments();
            content.contracts = CreateDefaultContracts();
            content.suppliers = CreateDefaultSuppliers();
            content.decorations = CreateDefaultDecorations();
            content.automationUpgrades = CreateDefaultAutomation();
            content.researchProjects = CreateDefaultResearch();
            return content;
        }

        private static List<ShopLevelDef> CreateDefaultShopLevels()
        {
            return new List<ShopLevelDef>
            {
                new ShopLevelDef { id = "shop_garage", name = "Garage", description = "Un petit garage au fond d'une ruelle. L'odeur de renfermé et les ampoules qui clignotent donnent le ton.", cost = 0, reputationRequired = 0, maxWorkbenches = 1, maxTechnicians = 1, maxStockSize = 10, buildingSize = new Vector3(12, 2.5f, 7), cameraSize = 8f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.35f, 0.3f, 0.25f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.18f, 0.18f, 0.2f) } } },
                new ShopLevelDef { id = "shop_small_workshop", name = "Petit Atelier", description = "Un vrai local avec de la lumière. On commence à respirer.", cost = 500, reputationRequired = 5, maxWorkbenches = 2, maxTechnicians = 2, maxStockSize = 25, buildingSize = new Vector3(14, 3, 8), cameraSize = 7.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.3f, 0.35f, 0.35f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.22f, 0.22f, 0.25f) } } },
                new ShopLevelDef { id = "shop_modern_workshop", name = "Atelier Moderne", description = "Étagères rangées, bons outils, bonne ambiance.", cost = 2000, reputationRequired = 15, maxWorkbenches = 3, maxTechnicians = 3, maxStockSize = 50, buildingSize = new Vector3(16, 3.5f, 9), cameraSize = 7f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.25f, 0.4f, 0.45f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.25f, 0.25f, 0.28f) } } },
                new ShopLevelDef { id = "shop_big_workshop", name = "Grand Atelier", description = "On commence à avoir de la place. Plusieurs techniciens peuvent travailler en même temps.", cost = 6000, reputationRequired = 30, maxWorkbenches = 4, maxTechnicians = 5, maxStockSize = 100, buildingSize = new Vector3(18, 3.5f, 10), cameraSize = 6.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.2f, 0.45f, 0.5f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.28f, 0.28f, 0.3f) } } },
                new ShopLevelDef { id = "shop_repair_center", name = "Centre de Réparation", description = "Un vrai centre professionnel. Les clients viennent de toute la ville.", cost = 15000, reputationRequired = 50, maxWorkbenches = 6, maxTechnicians = 8, maxStockSize = 200, buildingSize = new Vector3(20, 4, 11), cameraSize = 6f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.18f, 0.5f, 0.55f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.3f, 0.3f, 0.33f) } } },
                new ShopLevelDef { id = "shop_national_center", name = "Centre National", description = "Plusieurs agences, des techniciens partout. On rayonne au niveau national.", cost = 40000, reputationRequired = 80, maxWorkbenches = 8, maxTechnicians = 12, maxStockSize = 500, buildingSize = new Vector3(22, 4.5f, 12), cameraSize = 5.5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.15f, 0.55f, 0.6f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.33f, 0.33f, 0.35f) } } },
                new ShopLevelDef { id = "shop_headquarters", name = "Siège Social", description = "L'empire de la réparation. Rien ne vous résiste.", cost = 100000, reputationRequired = 120, maxWorkbenches = 12, maxTechnicians = 20, maxStockSize = 1000, buildingSize = new Vector3(24, 5, 14), cameraSize = 5f, visualChanges = new[] { new VisualChange { targetName = "Wall_Left", newColor = new Color(0.12f, 0.6f, 0.65f) }, new VisualChange { targetName = "Floor3D", newColor = new Color(0.35f, 0.35f, 0.38f) } } },
            };
        }

        private static List<WorkbenchDef> CreateDefaultWorkbenchTiers()
        {
            return new List<WorkbenchDef>
            {
                new WorkbenchDef { id = "tier_basic", name = "Établi Basique", description = "Un établi fonctionnel, un peu bancal mais on fait avec.", cost = 0, speedMultiplier = 1f, qualityMultiplier = 1f, tierColor = new Color(0.55f, 0.5f, 0.42f) },
                new WorkbenchDef { id = "tier_standard", name = "Établi Standard", description = "Un établi solide avec un bon plan de travail.", cost = 800, speedMultiplier = 1f, qualityMultiplier = 1f, tierColor = new Color(0.35f, 0.65f, 0.45f) },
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
                new WorkbenchSlotDef { id = "bench_1", placementPosition = new Vector3(3.5f, 0, 0.8f) },
                new WorkbenchSlotDef { id = "bench_2", placementPosition = new Vector3(1f, 0, 2.8f) },
                new WorkbenchSlotDef { id = "bench_3", placementPosition = new Vector3(4f, 0, -2.5f) },
                new WorkbenchSlotDef { id = "bench_4", placementPosition = new Vector3(1f, 0, -3.2f) },
                new WorkbenchSlotDef { id = "bench_5", placementPosition = new Vector3(-4.5f, 0, 3.2f) },
                new WorkbenchSlotDef { id = "bench_6", placementPosition = new Vector3(-5.3f, 0, -3.2f) },
            };
        }

        private static List<TechnicianRoleDef> CreateDefaultTechnicianRoles()
        {
            return new List<TechnicianRoleDef>
            {
                new TechnicianRoleDef { id = "tech_intern", roleName = "Stagiaire", description = "Apprend sur le tas. Lent mais ne coûte pas cher.", hiringCost = 0, dailyWage = 15, baseSpeed = 0.7f, baseQuality = 0.8f, specialization = DeviceCategory.Smartphone, minLevel = 0, experienceMultiplier = 1.5f },
                new TechnicianRoleDef { id = "tech_junior", roleName = "Technicien Junior", description = "Les bases sont acquises. Travaille correctement.", hiringCost = 300, dailyWage = 35, baseSpeed = 0.9f, baseQuality = 0.9f, specialization = DeviceCategory.Smartphone, minLevel = 2, experienceMultiplier = 1.2f },
                new TechnicianRoleDef { id = "tech_regular", roleName = "Technicien", description = "Un technicien polyvalent et fiable.", hiringCost = 800, dailyWage = 55, baseSpeed = 1f, baseQuality = 1f, specialization = DeviceCategory.Smartphone, minLevel = 4, experienceMultiplier = 1f },
                new TechnicianRoleDef { id = "tech_senior", roleName = "Technicien Senior", description = "Promotion d'un stagiaire confirmé. Rapide et précis.", hiringCost = 2000, dailyWage = 80, baseSpeed = 1.2f, baseQuality = 1.15f, specialization = DeviceCategory.Smartphone, minLevel = 7, experienceMultiplier = 0.8f, promoteFromId = "tech_intern", promotionCost = 2000, promotionDailyWage = 40 },
                new TechnicianRoleDef { id = "tech_apple", roleName = "Expert Apple", description = "Spécialiste des produits Apple. Les répare les yeux fermés.", hiringCost = 5000, dailyWage = 120, baseSpeed = 1.3f, baseQuality = 1.4f, specialization = DeviceCategory.Tablette, minLevel = 10, experienceMultiplier = 0.7f },
                new TechnicianRoleDef { id = "tech_console", roleName = "Expert Console", description = "King du déssoudage BGA et des réparations de console.", hiringCost = 5000, dailyWage = 110, baseSpeed = 1.3f, baseQuality = 1.3f, specialization = DeviceCategory.Console, minLevel = 10, experienceMultiplier = 0.7f },
                new TechnicianRoleDef { id = "tech_pc", roleName = "Expert PC", description = "Diagnostic PC, Mac, serveurs. Il connaît tout.", hiringCost = 6000, dailyWage = 130, baseSpeed = 1.4f, baseQuality = 1.3f, specialization = DeviceCategory.PC, minLevel = 12, experienceMultiplier = 0.7f },
                new TechnicianRoleDef { id = "tech_micro", roleName = "Expert Micro-soudure", description = "Soude des composants de la taille d'un grain de riz. Précision chirurgicale.", hiringCost = 8000, dailyWage = 150, baseSpeed = 1.1f, baseQuality = 1.8f, specialization = DeviceCategory.Drone, minLevel = 15, experienceMultiplier = 0.6f },
            };
        }

        private static List<TrainingDef> CreateDefaultTrainingCourses()
        {
            return new List<TrainingDef>
            {
                new TrainingDef { id = "training_android", name = "Formation Smartphones Android", description = "Maîtrisez la réparation des smartphones Android.", cost = 400, durationDays = 3, speedBonus = 0.1f, qualityBonus = 0.1f, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "PhoneScreen", "PhoneBattery" } },
                new TrainingDef { id = "training_apple", name = "Formation Apple", description = "Déverrouillez les réparations iPhone et iPad.", cost = 1200, durationDays = 5, speedBonus = 0.15f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.Tablette, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "iPadScreen", "iPhoneBattery" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_console", name = "Formation Console", description = "Soudez, dessoudez, réparez toutes les consoles.", cost = 1500, durationDays = 5, speedBonus = 0.1f, qualityBonus = 0.2f, unlocksCategory = DeviceCategory.Console, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "ConsoleDisk" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_pc", name = "Formation PC", description = "Diagnostic et réparation de PC fixes et portables.", cost = 2000, durationDays = 7, speedBonus = 0.15f, qualityBonus = 0.15f, unlocksCategory = DeviceCategory.PC, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "LaptopMotherboard", "PCDiagnostics" }, requiredTrainingIds = new[] { "training_android" } },
                new TrainingDef { id = "training_soldering", name = "Formation Soudure", description = "Maîtrisez la micro-soudure et le reballing BGA.", cost = 3000, durationDays = 10, speedBonus = 0.1f, qualityBonus = 0.3f, unlocksNewDevices = true, deviceIdsToUnlock = new[] { "ConsoleDisk" }, requiredTrainingIds = new[] { "training_console" } },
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

        private static List<PartDef> CreateDefaultParts()
        {
            return new List<PartDef>
            {
                new PartDef { id = "part_screen_small", name = "Écran Smartphone", description = "Écran de remplacement pour smartphone.", deviceCategory = DeviceCategory.Smartphone, baseCost = 25, maxStock = 20, availableFromStart = true },
                new PartDef { id = "part_battery_small", name = "Batterie Smartphone", description = "Batterie lithium standard.", deviceCategory = DeviceCategory.Smartphone, baseCost = 15, maxStock = 30, availableFromStart = true },
                new PartDef { id = "part_screen_large", name = "Écran Tablette", description = "Écran pour tablette 10 pouces.", deviceCategory = DeviceCategory.Tablette, baseCost = 45, maxStock = 10, reputationRequired = 10 },
                new PartDef { id = "part_battery_large", name = "Batterie Tablette", description = "Batterie haute capacité.", deviceCategory = DeviceCategory.Tablette, baseCost = 35, maxStock = 15, reputationRequired = 10 },
                new PartDef { id = "part_connector", name = "Connecteur", description = "Nappes et connecteurs divers.", deviceCategory = DeviceCategory.Smartphone, baseCost = 8, maxStock = 50, availableFromStart = true },
                new PartDef { id = "part_camera", name = "Appareil Photo", description = "Module caméra de remplacement.", deviceCategory = DeviceCategory.Smartphone, baseCost = 30, maxStock = 10, reputationRequired = 5 },
                new PartDef { id = "part_motherboard", name = "Carte Mère", description = "Carte mère universelle.", deviceCategory = DeviceCategory.PC, baseCost = 80, maxStock = 5, reputationRequired = 25 },
                new PartDef { id = "part_fan", name = "Ventilateur", description = "Ventilateur de refroidissement.", deviceCategory = DeviceCategory.PC, baseCost = 12, maxStock = 20, reputationRequired = 15 },
                new PartDef { id = "part_ssd", name = "SSD", description = "Disque SSD 256 Go.", deviceCategory = DeviceCategory.Laptop, baseCost = 50, maxStock = 10, reputationRequired = 20 },
                new PartDef { id = "part_ram", name = "Barrette RAM", description = "RAM DDR4 8 Go.", deviceCategory = DeviceCategory.PC, baseCost = 35, maxStock = 15, reputationRequired = 15 },
                new PartDef { id = "part_console_drive", name = "Lecteur Console", description = "Lecteur disque pour console.", deviceCategory = DeviceCategory.Console, baseCost = 40, maxStock = 8, reputationRequired = 20 },
                new PartDef { id = "part_drone_motor", name = "Moteur Drone", description = "Moteur brushless pour drone.", deviceCategory = DeviceCategory.Drone, baseCost = 25, maxStock = 6, reputationRequired = 35 },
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
                new ContractDef { id = "contract_start", title = "Premières Réparations", description = "Réparer 15 smartphones pour faire vos preuves.", requiredRepairs = 15, financialReward = 750, reputationReward = 10f, timeLimitSeconds = 600f },
                new ContractDef { id = "contract_tablets", title = "Vague de Tablettes", description = "Une école vous confie 20 tablettes à réparer.", requiredRepairs = 20, requiredCategory = DeviceCategory.Tablette, financialReward = 2000, reputationReward = 20f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_apple" } },
                new ContractDef { id = "contract_gamers", title = "Sauvez le Tournoi", description = "Un tournoi e-sport compte sur vous pour réparer 10 consoles.", requiredRepairs = 10, requiredCategory = DeviceCategory.Console, financialReward = 3000, reputationReward = 25f, timeLimitSeconds = 600f, requiredUpgradeIds = new[] { "training_console" } },
                new ContractDef { id = "contract_business_pcs", title = "Parc Informatique", description = "Une PME vous engage pour réparer 25 PC.", requiredRepairs = 25, requiredCategory = DeviceCategory.PC, financialReward = 6000, reputationReward = 35f, timeLimitSeconds = 1200f, requiredUpgradeIds = new[] { "training_pc" } },
                new ContractDef { id = "contract_macs", title = "Apple Corps", description = "Réparer 10 MacBook pour une startup branchée.", requiredRepairs = 10, requiredCategory = DeviceCategory.Laptop, financialReward = 5000, reputationReward = 30f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_apple", "tool_bga" } },
                new ContractDef { id = "contract_tvs", title = "Écrans Géants", description = "Un hôtel vous confie 5 TV à réparer.", requiredRepairs = 5, requiredCategory = DeviceCategory.TV, financialReward = 4500, reputationReward = 25f, timeLimitSeconds = 900f, requiredUpgradeIds = new[] { "training_tv" } },
                new ContractDef { id = "contract_drones", title = "Flotte de Drones", description = "Une entreprise de livraison vous confie 15 drones.", requiredRepairs = 15, requiredCategory = DeviceCategory.Drone, financialReward = 8000, reputationReward = 40f, timeLimitSeconds = 1200f, requiredUpgradeIds = new[] { "training_drone", "machine_calibration" } },
                new ContractDef { id = "contract_prestige", title = "Contrat Prestige", description = "Réparer 50 appareils de toutes catégories. Le défi ultime.", requiredRepairs = 50, financialReward = 25000, reputationReward = 100f, timeLimitSeconds = 1800f, requiredUpgradeIds = new[] { "research_ai_diagnostics" } },
            };
        }

        private static List<SupplierDef> CreateDefaultSuppliers()
        {
            return new List<SupplierDef>
            {
                new SupplierDef { id = "supplier_budget", name = "Discount Pièces", description = "Pièces bas de gamme, prix bas.", activationCost = 0, discountMultiplier = 0.7f, deliveryTimeMultiplier = 2f, suppliedCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette } },
                new SupplierDef { id = "supplier_standard", name = "TechParts Pro", description = "Bon rapport qualité-prix, délais corrects.", activationCost = 200, reputationRequired = 5, discountMultiplier = 1f, deliveryTimeMultiplier = 1f, suppliedCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette, DeviceCategory.Console, DeviceCategory.PC } },
                new SupplierDef { id = "supplier_premium", name = "Premium Components", description = "Pièces de haute qualité, livraison rapide.", activationCost = 1000, reputationRequired = 25, discountMultiplier = 1.3f, deliveryTimeMultiplier = 0.5f, suppliedCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette, DeviceCategory.Console, DeviceCategory.PC, DeviceCategory.Laptop, DeviceCategory.TV } },
                new SupplierDef { id = "supplier_official_apple", name = "Apple Official", description = "Pièces Apple certifiées. Qualité garantie.", activationCost = 3000, reputationRequired = 50, discountMultiplier = 2f, deliveryTimeMultiplier = 0.7f, suppliedCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette, DeviceCategory.Laptop } },
                new SupplierDef { id = "supplier_official_samsung", name = "Samsung Parts", description = "Pièces Samsung d'origine.", activationCost = 2500, reputationRequired = 40, discountMultiplier = 1.8f, deliveryTimeMultiplier = 0.7f, suppliedCategories = new[] { DeviceCategory.Smartphone, DeviceCategory.Tablette, DeviceCategory.TV } },
                new SupplierDef { id = "supplier_official_sony", name = "Sony Pro", description = "Pièces Sony pour consoles et électronique.", activationCost = 3000, reputationRequired = 45, discountMultiplier = 1.9f, deliveryTimeMultiplier = 0.6f, suppliedCategories = new[] { DeviceCategory.Console, DeviceCategory.TV } },
                new SupplierDef { id = "supplier_official_dell", name = "Dell Enterprise", description = "Pièces Dell pour PC professionnels et serveurs.", activationCost = 4000, reputationRequired = 60, discountMultiplier = 2.2f, deliveryTimeMultiplier = 0.5f, suppliedCategories = new[] { DeviceCategory.PC, DeviceCategory.Laptop } },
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
                new AutomationDef { id = "auto_parts", name = "Commande Automatique", description = "Les pièces sont commandées automatiquement quand le stock est bas.", cost = 1500, automationType = "auto_parts", effectValue = 1f, requiredUpgradeIds = new[] { "supplier_standard" } },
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

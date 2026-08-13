using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem.UI;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.UI;
using ElectronicsRepairTycoon.UI.Inspection;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopSceneBootstrap : MonoBehaviour
    {
        private bool initialized = false;

        private void Awake()
        {
            FixInputModule();
            AssignProceduralSpriteFallbacks();
        }

        private void Start()
        {
            EnsureInitialized();
        }

        /// <summary>
        /// Explicit, idempotent boot sequence. Called by GameManager.Start() BEFORE
        /// SaveManager.LoadGame() so every ISaveable (ProgressionManager, the runtime
        /// Building components...) already exists when LoadState is dispatched.
        /// Order: data pools -> progression managers -> 3D environment and benches -> UI -> occlusion.
        /// </summary>
        public void EnsureInitialized()
        {
            if (initialized) return;
            initialized = true;

            InitializeData();
            SetupProgression();
            Enable3D();
            SetupRoomModules();
            SetupRoomProgressionUI();
            SetupExteriorVisuals();
            SetupTopBarHUD();
            SetupCashier();
            SetupWeather();
            SetupFeedback();
            SetupProgressionVisuals();
            SetupOcclusion();
        }

        public void InitializeData()
        {
            EnsureScriptableObjectReferences();
            EnsureDemoController();
        }

        public void Enable3D()
        {
            var iso = GetComponent<IsometricSetup>();
            if (iso == null)
            {
                iso = gameObject.AddComponent<IsometricSetup>();
            }
            // RunSetup covers camera, lighting, waypoint conversion and the 3D environment
            // in the correct order, and is idempotent.
            iso.RunSetup();
        }

        private void SetupRoomModules()
        {
            var rooms = GetComponent<RoomModuleController>();
            if (rooms == null)
                rooms = gameObject.AddComponent<RoomModuleController>();
            rooms.Initialize();
        }

        private void SetupRoomProgressionUI()
        {
            if (FindAnyObjectByType<RoomHUDController>() == null)
            {
                var roomUi = new GameObject("RoomProgressionUI");
                roomUi.transform.SetParent(transform);
                roomUi.AddComponent<RoomHUDController>();
                roomUi.AddComponent<RoomInteractionController>();
            }
        }

        private void SetupExteriorVisuals()
        {
            var exterior = GetComponent<ElectronicsRepairTycoon.Systems.Exterior.ExteriorEnvironmentController>();
            if (exterior == null)
                exterior = gameObject.AddComponent<ElectronicsRepairTycoon.Systems.Exterior.ExteriorEnvironmentController>();

            exterior.EnsureBuilt();
        }

        private void SetupTopBarHUD()
        {
            if (FindAnyObjectByType<TopBarHUD>() != null) return;
            var hudGo = new GameObject("TopBarHUD");
            hudGo.transform.SetParent(transform);
            hudGo.AddComponent<TopBarHUD>();
        }

        private void SetupProgression()
        {
            if (FindAnyObjectByType<ProgressionManager>() == null)
            {
                var pmGo = new GameObject("ProgressionManager");
                pmGo.transform.SetParent(transform);
                var pm = pmGo.AddComponent<ProgressionManager>();
                pm.content = ProgressionContent.CreateDefault();
            }

            if (FindAnyObjectByType<ShopVisuals>() == null)
            {
                var svGo = new GameObject("ShopVisuals");
                svGo.transform.SetParent(transform);
                svGo.AddComponent<ShopVisuals>();
            }

            if (FindAnyObjectByType<WorkshopOperationsSystem>() == null)
            {
                var operationsGo = new GameObject("WorkshopOperationsSystem");
                operationsGo.AddComponent<WorkshopOperationsSystem>();
            }
        }

        private void FixInputModule()
        {
            var es = FindAnyObjectByType<EventSystem>();
            if (es == null) return;

            var oldModule = es.GetComponent<StandaloneInputModule>();
            if (oldModule == null) return;

            Destroy(oldModule);
            es.gameObject.AddComponent<InputSystemUIInputModule>();
            Debug.Log("Replaced StandaloneInputModule with InputSystemUIInputModule.");
        }

        private void AssignProceduralSpriteFallbacks()
        {
            var targets = new Dictionary<string, Color>
            {
                { "Floor", new Color(0.25f, 0.25f, 0.27f) },
                { "Rug", new Color(0.4f, 0.15f, 0.15f) },
                { "LeftWall", new Color(0.35f, 0.33f, 0.3f) },
                { "RightWall", new Color(0.35f, 0.33f, 0.3f) },
                { "TopWall", new Color(0.35f, 0.33f, 0.3f) },
                { "BottomWall", new Color(0.35f, 0.33f, 0.3f) },
                { "EntranceDoor", new Color(0.5f, 0.35f, 0.2f) },
                { "ExitDoor", new Color(0.5f, 0.35f, 0.2f) },
                { "CounterDesk", new Color(0.45f, 0.3f, 0.18f) },
                { "RepairBenchVisual", new Color(0.3f, 0.35f, 0.4f) },
                { "DeviceShelf", new Color(0.4f, 0.3f, 0.2f) },
                { "CashRegister", new Color(0.6f, 0.55f, 0.4f) },
                { "Seat_1", new Color(0.3f, 0.3f, 0.35f) },
                { "Seat_2", new Color(0.3f, 0.3f, 0.35f) },
                { "Seat_3", new Color(0.3f, 0.3f, 0.35f) },
                { "Plant_1", new Color(0.2f, 0.5f, 0.2f) },
                { "Plant_2", new Color(0.2f, 0.5f, 0.2f) },
            };

            foreach (var kvp in targets)
            {
                var go = GameObject.Find(kvp.Key);
                if (go == null) continue;

                var sr = go.GetComponent<SpriteRenderer>();
                if (sr == null) continue;
                if (sr.sprite != null) continue;

                sr.sprite = CreateSolidSprite(16, 16, Color.white);
                sr.color = kvp.Value;
                sr.sortingLayerName = "Default";
            }
        }

        private Sprite CreateSolidSprite(int width, int height, Color color)
        {
            Texture2D tex = new Texture2D(width, height);
            for (int y = 0; y < height; y++)
                for (int x = 0; x < width; x++)
                    tex.SetPixel(x, y, color);
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, width, height), new Vector2(0.5f, 0.5f));
        }

        private void EnsureScriptableObjectReferences()
        {
            if (CustomerManager.Instance != null
                && IsNullOrAllNull(CustomerManager.Instance.GetPossibleDevices()))
            {
                CustomerManager.Instance.SetPossibleDevices(CreateDefaultDevices());
            }

            if (EmployeeManager.Instance != null
                && IsNullOrAllNull(EmployeeManager.Instance.GetCandidatesPool()))
            {
                EmployeeManager.Instance.SetCandidatesPool(CreateDefaultEmployees());
            }

            if (UpgradeManager.Instance != null
                && IsNullOrAllNull(UpgradeManager.Instance.GetAllUpgrades()))
            {
                UpgradeManager.Instance.SetAllUpgrades(CreateDefaultUpgrades());
            }
        }

        private static bool IsNullOrAllNull(List<DeviceData> list)
        {
            if (list == null || list.Count == 0) return true;
            foreach (var item in list)
                if (item != null) return false;
            return true;
        }

        private static bool IsNullOrAllNull(List<EmployeeData> list)
        {
            if (list == null || list.Count == 0) return true;
            foreach (var item in list)
                if (item != null) return false;
            return true;
        }

        private static bool IsNullOrAllNull(List<UpgradeData> list)
        {
            if (list == null || list.Count == 0) return true;
            foreach (var item in list)
                if (item != null) return false;
            return true;
        }

        private List<DeviceData> CreateDefaultDevices()
        {
            return new List<DeviceData>
            {
                CreateDevice("PhoneScreen", "AMOLED Screen Change", DeviceCategory.Smartphone, "Samsung", 3, 12f, 120, 25, 2.5f),
                CreateDevice("PhoneBattery", "Lithium Battery Swap", DeviceCategory.Smartphone, "Apple", 2, 8f, 65, 15, 1.5f),
                CreateDevice("LaptopMotherboard", "Motherboard Repair", DeviceCategory.Laptop, "Dell", 5, 20f, 200, 40, 4f),
                CreateDevice("ConsoleDisk", "Disk Drive Replacement", DeviceCategory.Console, "Sony", 4, 15f, 90, 20, 2f),
                CreateDevice("PCDiagnostics", "Full Diagnostics", DeviceCategory.PC, "Custom", 3, 10f, 80, 18, 1.8f),
                CreateDevice("TabletScreen", "Screen Digitizer", DeviceCategory.Tablette, "Lenovo", 3, 14f, 110, 22, 2.0f),
                CreateDevice("TVPower", "Power Supply Unit", DeviceCategory.TV, "LG", 6, 25f, 150, 35, 3.5f),
                CreateDevice("DroneMotor", "Motor Calibration", DeviceCategory.Drone, "DJI", 5, 18f, 130, 28, 2.8f),
                CreateDevice("WatchBattery", "Smartwatch Battery", DeviceCategory.Smartwatch, "Apple", 2, 6f, 50, 12, 1.2f),
            };
        }

        private DeviceData CreateDevice(string name, string deviceName, DeviceCategory category, string brand, int difficulty, float repairTime, double price, int xp, float rep)
        {
            var d = ScriptableObject.CreateInstance<DeviceData>();
            d.name = name;
            d.deviceName = deviceName;
            d.category = category;
            d.brand = brand;
            d.difficulty = difficulty;
            d.baseRepairTime = repairTime;
            d.repairPrice = price;
            d.xpReward = xp;
            d.reputationReward = rep;
            return d;
        }

        private List<EmployeeData> CreateDefaultEmployees()
        {
            return new List<EmployeeData>
            {
                CreateEmployee("employee_alex", "Alexandre", 1, 40, 1.15f, 1.05f, DeviceCategory.Smartphone),
                CreateEmployee("employee_sarah", "Sarah", 2, 55, 1.2f, 1.1f, DeviceCategory.Laptop),
                CreateEmployee("employee_marc", "Marc", 3, 65, 1.25f, 1.15f, DeviceCategory.Console),
                CreateEmployee("employee_leila", "Leila", 4, 80, 1.3f, 1.2f, DeviceCategory.PC),
            };
        }

        private EmployeeData CreateEmployee(string id, string name, int level, double wage, float speed, float quality, DeviceCategory spec)
        {
            var e = ScriptableObject.CreateInstance<EmployeeData>();
            e.id = id;
            e.employeeName = name;
            e.level = level;
            e.dailyWage = wage;
            e.speedMultiplier = speed;
            e.qualityBonus = quality;
            e.specialization = spec;
            return e;
        }

        private List<UpgradeData> CreateDefaultUpgrades()
        {
            return new List<UpgradeData>
            {
                // --- Basic speed/quality upgrades ---
                CreateUpgrade("upgrade_screwdriver", "Pro Screwdriver Set", "Precision disassembly kit.", 50, 0.10f, 0.05f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_multimeter", "Fluke Digital Multimeter", "High precision analyzer.", 80, 0.05f, 0.20f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_soldering", "Soldering Station", "Professional rework station.", 130, 0.15f, 0.10f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_worklight", "LED Workbench Light", "Bright even lighting for faster work.", 100, 0.08f, 0.05f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_magnifier", "Zoom Headset Magnifier", "See every micro-solder clearly.", 110, 0.0f, 0.25f, false, DeviceCategory.Smartphone),

                // --- Category unlocks ---
                CreateUpgrade("unlock_laptop", "Laptop Repair Kit", "Specialized tools for opening laptops.", 200, 0.05f, 0.05f, true, DeviceCategory.Laptop),
                CreateUpgrade("unlock_pc", "PC Diagnostic Bench", "Desktop testing station with PSU tester.", 350, 0.10f, 0.05f, true, DeviceCategory.PC),
                CreateUpgrade("unlock_tv", "TV Backlight Kit", "Large screen handling equipment.", 500, 0.05f, 0.10f, true, DeviceCategory.TV),
                CreateUpgrade("unlock_drone", "Drone Calibration Rig", "Precision gyro and motor calibrator.", 400, 0.10f, 0.10f, true, DeviceCategory.Drone),
                CreateUpgrade("unlock_watch", "Micro-Soldering Station", "Ultra-fine tip for smartwatch repairs.", 300, 0.05f, 0.15f, true, DeviceCategory.Smartwatch),

                // --- Mid-tier upgrades ---
                CreateUpgrade("upgrade_oscilloscope", "Digital Oscilloscope", "Debug signal issues on any board.", 250, 0.12f, 0.10f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_heatgun", "Hot Air Rework Station", "Desolder and reball with precision.", 280, 0.10f, 0.15f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_ultrasonic", "Ultrasonic Cleaner", "Deep clean corroded PCBs.", 320, 0.0f, 0.30f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_software", "Advanced Diagnostic Software", "Auto-detects faulty components.", 220, 0.15f, 0.05f, false, DeviceCategory.Smartphone),

                // --- High-end upgrades ---
                CreateUpgrade("upgrade_esd", "ESD Safe Workstation", "Anti-static mat, wristband, and flooring.", 450, 0.0f, 0.20f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_3dprinter", "3D Printer for Parts", "Print custom brackets and housings.", 600, 0.15f, 0.10f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_infrared", "Thermal Imaging Camera", "Find shorts and hot spots instantly.", 550, 0.10f, 0.15f, false, DeviceCategory.Smartphone),
                CreateUpgrade("upgrade_lab", "Full Electronics Lab", "Complete bench with dual PSU, AWG, logic analyzer.", 1000, 0.20f, 0.20f, false, DeviceCategory.Smartphone),
            };
        }

        private UpgradeData CreateUpgrade(string id, string name, string desc, double cost, float speed, float quality, bool unlocks, DeviceCategory cat)
        {
            var u = ScriptableObject.CreateInstance<UpgradeData>();
            u.id = id;
            u.upgradeName = name;
            u.description = desc;
            u.cost = cost;
            u.speedMultiplierBonus = speed;
            u.qualityBonus = quality;
            u.unlocksCategory = unlocks;
            u.categoryToUnlock = cat;
            return u;
        }

        private void SetupWeather()
        {
            if (FindAnyObjectByType<WeatherController>() != null) return;
            var weatherGo = new GameObject("WeatherController");
            weatherGo.transform.SetParent(transform);
            var weather = weatherGo.AddComponent<WeatherController>();
            weather.Initialize();
        }

        private void SetupFeedback()
        {
            if (FindAnyObjectByType<WorkshopFeedback>() == null)
            {
                var feedbackGo = new GameObject("WorkshopFeedback");
                feedbackGo.transform.SetParent(transform);
                feedbackGo.AddComponent<WorkshopFeedback>();
            }
        }

        private void SetupCashier()
        {
            if (FindAnyObjectByType<CashierManager>() == null)
            {
                var cashierGo = new GameObject("CashierManager");
                cashierGo.transform.SetParent(transform);
                cashierGo.AddComponent<CashierManager>();
            }
        }

        private void SetupProgressionVisuals()
        {
            if (FindAnyObjectByType<WorkshopProgressionVisuals>() != null) return;
            var visualsGo = new GameObject("WorkshopProgressionVisuals");
            visualsGo.transform.SetParent(transform);
            visualsGo.AddComponent<WorkshopProgressionVisuals>();
        }

        private void SetupOcclusion()
        {
            if (FindAnyObjectByType<OcclusionManager>() == null)
            {
                var occGo = new GameObject("OcclusionManager");
                occGo.AddComponent<OcclusionManager>();
            }
        }

        private void EnsureDemoController()
        {
            if (GetComponent<WorkshopDemoController>() == null)
            {
                gameObject.AddComponent<WorkshopDemoController>();
            }
        }
    }
}

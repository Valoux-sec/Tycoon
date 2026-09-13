using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering.Universal;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Utils;
using static ElectronicsRepairTycoon.Utils.ModelGenerator;

namespace ElectronicsRepairTycoon.Systems
{
    public class IsometricSetup : MonoBehaviour
    {
        public static IsometricSetup Instance { get; private set; }

        public static bool AddOnlyBake;

        [Header("Camera")]
        [SerializeField] private float orthoSize = 10.5f;
        [SerializeField] private float tiltAngle = 35f;
        [SerializeField] private float rotateAngle = -45f;
        [SerializeField] private float cameraHeight = 10f;
        [SerializeField] private Vector3 cameraFocus = Vector3.zero;

        private const string FillLightName = "FillLight";
        public const float BaseRoomWidth = 14f;
        public const float BaseRoomDepth = 8f;
        public const float WallHeight = 3f;
        public const float WallThickness = 0.3f;
        private const float WorkbenchWidth = 2.8f;
        private const float WorkbenchDepth = 1f;
        private const float WorkbenchClearance = 0.3f;
        private const float WorkbenchFrontZ = 0.2f;
        private const float WorkbenchBackMargin = 0.4f;
        private const float WorkbenchAccessOffset = 0.9f;
        private const float WorkbenchHorizontalOffset = 0.5f;

        private float RightInteriorX => BaseRoomWidth * 0.5f;
        private float BackInteriorZ => BaseRoomDepth * 0.5f;

        private bool environmentCreated = false;
        private bool setupDone = false;
        private readonly Dictionary<Renderer, Material> generatedEditorMaterials = new Dictionary<Renderer, Material>();

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        private void OnDestroy()
        {
            generatedEditorMaterials.Clear();
            if (Instance == this)
                Instance = null;
        }

        private void Start()
        {
            RunSetup();
        }

        /// <summary>
        /// Full idempotent setup. Waypoints are converted BEFORE the 3D environment is built,
        /// so furniture is created against the final positions.
        /// </summary>
        public void RunSetup()
        {
            if (setupDone) return;
            setupDone = true;

            SetupCamera();
            SetupLighting();
            ConvertTo3DPositions();
            Create3DEnvironment();
        }

        public void SetupCamera()
        {
            var cam = Camera.main;
            if (cam == null) return;

            cam.orthographic = true;
            cam.orthographicSize = CalculateCameraSize();
            cam.transform.rotation = Quaternion.Euler(tiltAngle, rotateAngle, 0);
            cam.transform.position = CameraController.FramePosition(GetRoomCenter(), tiltAngle, rotateAngle, cameraHeight);
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 200f;

            var camData = cam.GetComponent<UniversalAdditionalCameraData>();
            if (camData == null)
                camData = cam.gameObject.AddComponent<UniversalAdditionalCameraData>();
            camData.renderShadows = true;
            // SMAA désactivé : il cause du shimmering (effet "vagues") en vue isométrique
            // quand la caméra bouge, car les bords des objets changent de sous-pixel à chaque frame.
            camData.antialiasing = UnityEngine.Rendering.Universal.AntialiasingMode.None;

            if (cam.GetComponent<CameraController>() == null)
                cam.gameObject.AddComponent<CameraController>();
        }

        public void SetupLighting()
        {
            // Resolve the main light explicitly, skipping our own fill light. Using
            // FindAnyObjectByType<Light>() would eventually return the FillLight created below
            // and promote it to main light, making lighting depend on call order.
            var main = FindMainLight();
            if (main != null)
            {
                main.type = LightType.Directional;
                main.transform.rotation = Quaternion.Euler(45, -45, 0);
                main.intensity = 1.4f;
                main.color = new Color(1f, 0.957f, 0.839f);
                main.shadows = LightShadows.Soft;
                main.shadowStrength = 0.7f;
            }

            var fill = transform.Find(FillLightName);
            if (fill == null)
            {
                var fillObject = new GameObject(FillLightName);
                fillObject.transform.SetParent(transform);
                fill = fillObject.transform;
            }

            var fillLight = fill.GetComponent<Light>();
            if (fillLight == null)
                fillLight = fill.gameObject.AddComponent<Light>();
            fillLight.type = LightType.Directional;
            fillLight.transform.rotation = Quaternion.Euler(20, 135, 0);
            fillLight.intensity = 0.5f;
            fillLight.color = new Color(0.6f, 0.7f, 1f);
            fillLight.shadows = LightShadows.None;

            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.32f, 0.35f, 0.4f);
            RenderSettings.reflectionIntensity = 1.1f;

            var timeOfDay = GetComponent<TimeOfDayController>();
            if (timeOfDay == null)
                timeOfDay = gameObject.AddComponent<TimeOfDayController>();
            timeOfDay.RefreshLights();
        }

        private Light FindMainLight()
        {
            Light fallback = null;
            foreach (var light in FindObjectsByType<Light>(FindObjectsInactive.Include))
            {
                if (light == null || light.gameObject.name == FillLightName) continue;
                if (light.type == LightType.Directional) return light;
                if (fallback == null) fallback = light;
            }
            return fallback;
        }

        private void ConvertTo3DPositions()
        {
            MoveObject("Floor", Vector3.zero, new Vector3(BaseRoomWidth, 1f, BaseRoomDepth));
            MoveObject("LeftWall", new Vector3(-BaseRoomWidth * 0.5f - WallThickness * 0.5f, WallHeight * 0.5f, 0), new Vector3(WallThickness, WallHeight, BaseRoomDepth + WallThickness * 2f));
            MoveObject("RightWall", new Vector3(BaseRoomWidth * 0.5f + WallThickness * 0.5f, WallHeight * 0.5f, 0), new Vector3(WallThickness, WallHeight, BaseRoomDepth + WallThickness * 2f));
            MoveObject("TopWall", new Vector3(0f, WallHeight * 0.5f, BaseRoomDepth * 0.5f + WallThickness * 0.5f), new Vector3(BaseRoomWidth, WallHeight, WallThickness));
            MoveObject("BottomWall", new Vector3(0f, WallHeight * 0.5f, -BaseRoomDepth * 0.5f - WallThickness * 0.5f), new Vector3(BaseRoomWidth, WallHeight, WallThickness));

            MoveObject("EntranceDoor", new Vector3(0, 1.1f, -BaseRoomDepth * 0.5f - WallThickness * 0.5f), new Vector3(1.2f, 2.2f, 0.12f));
            MoveObject("ExitDoor", new Vector3(0f, 1.1f, BaseRoomDepth * 0.5f + WallThickness * 0.5f), new Vector3(1.2f, 2.2f, 0.12f));

            MoveObject("CounterDesk", new Vector3(-3, 0, 1), Vector3.one);
            MoveObject("CashRegister", new Vector3(-3, 0.39f, 1.15f), Vector3.one);
            MoveObject("RepairBenchVisual", GetWorkbenchPosition("bench_1"), Vector3.one);

            MoveObject("Seat_1", new Vector3(-4.5f, 0, -2), Vector3.one);
            MoveObject("Seat_2", new Vector3(-3, 0, -2), Vector3.one);
            MoveObject("Seat_3", new Vector3(-1.5f, 0, -2), Vector3.one);

            MoveObject("Plant_1", new Vector3(6f, 0, -3f), Vector3.one);
            MoveObject("Plant_2", new Vector3(-6f, 0, 3.2f), Vector3.one);
            MoveObject("Rug", new Vector3(-1, 0.02f, -2), new Vector3(3, 0.04f, 2));
        }

        private GameObject FindCanonicalWorkshopObject(string name)
        {
            if (name == "Floor")
            {
                var environment = GameObject.Find("WorkshopEnvironment");
                var floor = environment != null ? environment.transform.Find(name) : null;
                return floor != null ? floor.gameObject : null;
            }

            if (name == "LeftWall" || name == "RightWall" || name == "TopWall" || name == "BottomWall")
            {
                var environment = GameObject.Find("WorkshopEnvironment");
                var wall = environment != null ? environment.transform.Find(name) : null;
                return wall != null ? wall.gameObject : null;
            }

            if (name.StartsWith("Seat_") && int.TryParse(name.Substring("Seat_".Length), out var seatNumber))
            {
                var layout = FindAnyObjectByType<WorkshopLayout>();
                int seatIndex = seatNumber - 1;
                if (layout?.waitingSeats != null
                    && seatIndex >= 0
                    && seatIndex < layout.waitingSeats.Length
                    && layout.waitingSeats[seatIndex] != null)
                {
                    return layout.waitingSeats[seatIndex].gameObject;
                }
            }

            if (name.StartsWith("Seat_"))
            {
                var environment = GameObject.Find("WorkshopEnvironment");
                var seat = environment != null ? environment.transform.Find(name) : null;
                return seat != null ? seat.gameObject : null;
            }

            return GameObject.Find(name);
        }

        private void MoveObject(string name, Vector3 position, Vector3 scale)
        {
            var go = FindCanonicalWorkshopObject(name);
            if (go == null) return;
            if (go.GetComponent<PersistentWorkshopObject>() == null)
            {
                go.transform.position = position;
                go.transform.localScale = scale;
            }

            if (name == "LeftWall" || name == "RightWall" || name == "TopWall" || name == "BottomWall")
            {
                go.SetActive(false);
                return;
            }

            var sr = go.GetComponent<SpriteRenderer>();
            if (sr != null) sr.enabled = false;
        }

        public void Create3DEnvironment()
        {
            // Prevent double-creation when called from both IsometricSetup.Start()
            // and WorkshopSceneBootstrap.Enable3D().
            if (environmentCreated) return;
            environmentCreated = true;

            ConvertTo3DPositions();
            ConfigureDefaultWorkshopPoints();

            if (IsBakedScene())
            {
                // Scène cuite (Final/Main après « Tools/Final Scene ») : tout le contenu
                // statique (sol, murs, mobilier, décor) est déjà sérialisé et marqué
                // PersistentWorkshopObject. Le runtime ne le recrée jamais : seules les
                // pièces fonctionnelles sont (re)configurées (Building de bench_1, bridges,
                // effets, sièges d'attente supplémentaires).
                CreateBench();
                InitEffects();
            }
            else
            {
                CreateFloor();
                CreateWalls();
                CreateFurniture();
                CreateExtraDecor();
                InitEffects();
            }

            var pm = ProgressionManager.Instance;
            int seatCount = pm?.CurrentShopLevel?.waitingSeatCount ?? 3;
            EnsureWaitingSeatCount(seatCount);
        }

        private void CreateExtraDecor()
        {
            // Scène cuite : tout le décor statique (mobilier VNB, outils d'établi) est
            // déjà sérialisé. Le runtime ne doit jamais le recréer, même après suppression
            // manuelle d'un objet dans la scène.
            if (IsBakedScene()) return;

            var firstBenchObject = FindWorkbench("bench_1");
            if (firstBenchObject != null)
                EnsureBenchToolDecor(firstBenchObject.transform);
            EnsureVNBDecor(transform);
        }

        /// <summary>
        /// Détecte une scène cuite (Main/Final après « Tools/Final Scene ») : la racine
        /// extérieure porte alors un PersistentWorkshopObject. En scène cuite, le runtime
        /// garde le décor statique tel qu'il est dans la scène (suppressions conservées).
        /// </summary>
        private static bool IsBakedScene()
        {
            var exterior = FindByNameIncludingInactive("ExteriorVisualEnvironment");
            return exterior != null && exterior.GetComponent<PersistentWorkshopObject>() != null;
        }

        /// <summary>
        /// Outils procéduraux posés sur l'établi de réparation (coordonnées locales au bench).
        /// Partagé avec le bake de Final (FinalSceneBaker) : idempotent par nom unique,
        /// un outil déjà présent n'est jamais recréé.
        /// </summary>
        public static void EnsureBenchToolDecor(Transform bench)
        {
            if (bench == null) return;

            PlaceBenchTool(bench, () => CreateToolbox(),       "BenchTool_Toolbox",       new Vector3(0.8f, 0f, 1.25f));
            PlaceBenchTool(bench, () => CreateBox(),           "BenchTool_Box_1",         new Vector3(1.4f, 0f, 1.8f));
            PlaceBenchTool(bench, () => CreateBox(),           "BenchTool_Box_2",         new Vector3(1.1f, 0.3f, 1.8f));
            PlaceBenchTool(bench, () => CreateScrewdriver(),   "BenchTool_Screwdriver_1", new Vector3(-0.8f, 0.44f, 0.5f));
            PlaceBenchTool(bench, () => CreateScrewdriver(),   "BenchTool_Screwdriver_2", new Vector3(0.4f, 0.44f, 0.7f));
            PlaceBenchTool(bench, () => CreatePartsBin(),      "BenchTool_PartsBin",      new Vector3(1.1f, 0.39f, 0.4f));
            PlaceBenchTool(bench, () => CreateExtensionCord(), "BenchTool_ExtensionCord", new Vector3(1.8f, 0.01f, 1.5f));
        }

        private static void PlaceBenchTool(Transform bench, System.Func<GameObject> create, string name, Vector3 localPosition)
        {
            if (bench == null || bench.Find(name) != null) return;
            var tool = create();
            if (tool == null) return;
            tool.name = name;
            tool.transform.SetParent(bench, false);
            tool.transform.localPosition = localPosition;
        }

        /// <summary>
        /// Mobilier VNB décoratif posé dans l'atelier (positions world).
        /// Partagé avec le bake de Final (FinalSceneBaker) : idempotent par nom unique.
        /// </summary>
        public static void EnsureVNBDecor(Transform parent)
        {
            if (parent == null) return;

            // --- Corbeilles ---
            PlaceVNBPrefab(parent, "VNB/Deco/trash_bin",       new Vector3(6.2f,  0f, -2.5f));
            PlaceVNBPrefab(parent, "VNB/Deco/small_trash_bin", new Vector3(-6.5f, 0f,  3.5f), Quaternion.Euler(0, 135, 0));

            // --- Comptoir : ordinateur ancien + accessoires de bureau ---
            PlaceVNBPrefab(parent, "VNB/Office/computer_old",   new Vector3(-3.2f, 0.39f,  1.42f));
            PlaceVNBPrefab(parent, "VNB/Office/pencil_holder",  new Vector3(-2.0f, 0.39f,  1.08f));
            PlaceVNBPrefab(parent, "VNB/Office/phone",          new Vector3(-4.1f, 0.39f,  1.08f));
            PlaceVNBPrefab(parent, "VNB/Deco/sticky_note_a",   new Vector3(-2.5f, 0.41f,  0.72f), Quaternion.Euler(0, 30, 0));
            PlaceVNBPrefab(parent, "VNB/Deco/marker",          new Vector3(-2.2f, 0.40f,  1.15f), Quaternion.Euler(0, -20, 0));

            // --- Lampadaires d'ambiance ---
            PlaceVNBPrefab(parent, "VNB/Furniture/lamp", new Vector3(0f, 0f,  3.5f));
            PlaceVNBPrefab(parent, "VNB/Furniture/lamp", new Vector3(0f, 0f, -3.5f));

            // --- Tapis : un sous l'espace d'attente, un au centre ---
            PlaceVNBPrefab(parent, "VNB/Deco/rug_a", new Vector3(-3f, 0f, -2f));
            PlaceVNBPrefab(parent, "VNB/Deco/rug_b", new Vector3( 2f, 0f,  1.5f));

            // --- Décorations murales (mur gauche) ---
            PlaceVNBPrefab(parent, "VNB/Office/clock",
                new Vector3(-6.85f, 2.2f, 2.0f),
                Quaternion.Euler(90f, 90f, 0f));
            PlaceVNBPrefab(parent, "VNB/Deco/big_painting",
                new Vector3(-6.85f, 1.8f, -0.5f),
                Quaternion.Euler(0f, 90f, 0f));
            PlaceVNBPrefab(parent, "VNB/Deco/small_painting",
                new Vector3(-6.85f, 1.5f,  1.2f),
                Quaternion.Euler(0f, 90f, 0f));
            PlaceVNBPrefab(parent, "VNB/Deco/small_painting_2",
                new Vector3(-6.85f, 1.5f, -1.8f),
                Quaternion.Euler(0f, 90f, 0f));

            // --- Mobilier rangement (mur droit) ---
            PlaceVNBPrefab(parent, "VNB/Furniture/file_cabinet_small",
                new Vector3(5.5f, 0f, -3.2f), Quaternion.Euler(0, -90, 0));
            PlaceVNBPrefab(parent, "VNB/Furniture/file_cabinet_medium",
                new Vector3(5.5f, 0f, -1.6f), Quaternion.Euler(0, -90, 0));
            PlaceVNBPrefab(parent, "VNB/Furniture/shelf_alternative_1",
                new Vector3(5.5f, 0f,  0.2f), Quaternion.Euler(0, -90, 0));

            // --- Accessoires sur l'étagère ---
            PlaceVNBPrefab(parent, "VNB/Deco/briefcaase",       new Vector3(5.0f, 0.82f, -1.5f));
            PlaceVNBPrefab(parent, "VNB/Deco/briefcaase_2",     new Vector3(5.0f, 0.82f,  0.3f), Quaternion.Euler(0, 20, 0));
            PlaceVNBPrefab(parent, "VNB/Deco/pile_of_books",    new Vector3(5.0f, 1.55f, -1.6f));
            PlaceVNBPrefab(parent, "VNB/Deco/book_1",           new Vector3(5.0f, 1.55f,  0.1f));
            PlaceVNBPrefab(parent, "VNB/Deco/book_2",           new Vector3(5.0f, 1.55f,  0.3f));

            // --- Petite plante dans le coin zone d'attente ---
            PlaceVNBPrefab(parent, "VNB/Deco/nature_deco_1_small", new Vector3(-5.8f, 0f, -1.0f));

            // --- Ventilateur dans la zone réparation ---
            PlaceVNBPrefab(parent, "VNB/Deco/fan_small", new Vector3(3.5f, 0f, 3.2f));
        }

        private void PlaceDecor(GameObject obj, Vector3 position)
        {
            obj.transform.SetParent(transform, true);
            obj.transform.position = position;
        }

        /// <summary>
        /// Instancie un prefab VNB depuis Resources/ et le place sous <paramref name="parent"/>.
        /// Idempotent par nom unique (prefab + position arrondie à 1 décimale) : plusieurs
        /// instances du même prefab à des positions différentes sont toutes conservées.
        /// </summary>
        public static GameObject PlaceVNBPrefab(Transform parent, string resourcePath, Vector3 position, Quaternion? rotation = null)
        {
            if (parent == null) return null;
            string prefabName = System.IO.Path.GetFileName(resourcePath);
            // Clé unique : prefab + position arrondie à 1 décimale (évite les doublons float)
            string posKey = $"{Mathf.RoundToInt(position.x * 10)}_{Mathf.RoundToInt(position.y * 10)}_{Mathf.RoundToInt(position.z * 10)}";
            string uniqueName = $"VNBDecor_{prefabName}_{posKey}";

            // Idempotence : évite la duplication au re-run de RunSetup / Create3DEnvironment
            var existing = parent.Find(uniqueName);
            if (existing != null) return existing.gameObject;

            var prefab = Resources.Load<GameObject>(resourcePath);
            if (prefab == null)
            {
                Debug.LogWarning($"[VNBDecor] Prefab introuvable : {resourcePath}");
                return null;
            }

            var go = Object.Instantiate(prefab);
            go.name = uniqueName;
            go.transform.SetParent(parent, true);
            go.transform.position = position;
            go.transform.rotation = rotation ?? Quaternion.identity;
            return go;
        }

        private void InitEffects()
        {
            if (FindAnyObjectByType<WorkshopEffects>() == null)
            {
                var fx = new GameObject("WorkshopEffects");
                fx.AddComponent<WorkshopEffects>();
            }
        }

        private void ConfigureDefaultWorkshopPoints()
        {
            var layout = FindAnyObjectByType<WorkshopLayout>();
            if (layout == null) return;

            SetDefaultWorkshopPoint(layout.entrancePoint, new Vector3(0f, 0f, -BaseRoomDepth * 0.5f - 0.5f));
            SetDefaultWorkshopPoint(layout.counterPoint, new Vector3(-3f, 0f, 0.2f));
            SetDefaultWorkshopPoint(layout.exitPoint, new Vector3(0f, 0f, BaseRoomDepth * 0.5f + 0.5f));
            SetDefaultWorkshopPoint(layout.repairBenchPoint, GetWorkbenchPosition("bench_1") + new Vector3(0f, 0f, -WorkbenchAccessOffset));

            if (layout.waitingSeats != null && layout.waitingSeats.Length >= 3)
            {
                SetDefaultWorkshopPoint(layout.waitingSeats[0], new Vector3(-4.5f, 0f, -2f));
                SetDefaultWorkshopPoint(layout.waitingSeats[1], new Vector3(-3f, 0f, -2f));
                SetDefaultWorkshopPoint(layout.waitingSeats[2], new Vector3(-1.5f, 0f, -2f));
            }
        }

        private void SetDefaultWorkshopPoint(Transform point, Vector3 position)
        {
            if (point == null) return;
            var marker = point.GetComponent<WorkshopPointMarker>();
            if (marker != null && marker.IsInitialized) return;
            point.position = position;
        }

        private void CreateFloor()
        {
            var floor = GameObject.Find("Floor3D");
            if (floor == null)
            {
                floor = GameObject.CreatePrimitive(PrimitiveType.Cube);
                floor.name = "Floor3D";
            }
            else if (floor.GetComponent<MeshFilter>() == null || floor.GetComponent<MeshRenderer>() == null)
            {
                RemoveExistingMesh("Floor3D");
                floor = GameObject.CreatePrimitive(PrimitiveType.Cube);
                floor.name = "Floor3D";
            }

            if (floor.GetComponent<PersistentWorkshopObject>() == null)
            {
                floor.transform.position = GetRoomCenter() + Vector3.down * 0.05f;
                floor.transform.localScale = new Vector3(BaseRoomWidth, 0.1f, BaseRoomDepth);
                var floorRenderer = floor.GetComponent<MeshRenderer>();
                if (floorRenderer.sharedMaterial == null)
                {
                    var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                    mat.color = new Color(0.2f, 0.2f, 0.22f);
                    mat.SetFloat("_Smoothness", 0.3f);
                    floorRenderer.sharedMaterial = mat;
                }
            }

            var grid = GameObject.Find("FloorGrid");
            if (grid == null)
                grid = GameObject.CreatePrimitive(PrimitiveType.Quad);
            grid.name = "FloorGrid";

            if (grid.GetComponent<PersistentWorkshopObject>() != null)
                return;

            grid.transform.position = GetRoomCenter() + Vector3.up * 0.01f;
            grid.transform.localScale = new Vector3(BaseRoomWidth, BaseRoomDepth, 1);
            grid.transform.rotation = Quaternion.Euler(90, 0, 0);
            var gridRenderer = grid.GetComponent<MeshRenderer>();
            if (gridRenderer.sharedMaterial == null)
            {
                var gridMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                gridMat.color = new Color(0.15f, 0.15f, 0.17f);
                gridMat.mainTextureScale = new Vector2(BaseRoomWidth, BaseRoomDepth);
                gridRenderer.sharedMaterial = gridMat;
            }
        }

        private void CreateWalls()
        {
            float wallY = WallHeight * 0.5f;
            float leftWallX = -BaseRoomWidth * 0.5f - WallThickness * 0.5f;
            float rightWallX = BaseRoomWidth * 0.5f + WallThickness * 0.5f;
            float wallZ = BaseRoomDepth * 0.5f + WallThickness * 0.5f;
            float bottomWallZ = -BaseRoomDepth * 0.5f - WallThickness * 0.5f;
            float sideLength = BaseRoomDepth + WallThickness * 2f;
            float roomCenterX = 0f;

            float roomCenterZ = 0f;
            CreateWallBox("Wall_Left", new Vector3(leftWallX, wallY, roomCenterZ), new Vector3(WallThickness, WallHeight, sideLength));
            CreateWallBox("Wall_Right", new Vector3(rightWallX, wallY, roomCenterZ), new Vector3(WallThickness, WallHeight, sideLength));
            CreateWallBox("Wall_Top", new Vector3(roomCenterX, wallY, wallZ), new Vector3(BaseRoomWidth, WallHeight, WallThickness));
            CreateWallBox("Wall_Bottom", new Vector3(roomCenterX, wallY, bottomWallZ), new Vector3(BaseRoomWidth, WallHeight, WallThickness));
            CreateWallTrim("Wall_Left");
            CreateWallTrim("Wall_Right");
            CreateWallTrim("Wall_Top");
            CreateWallTrim("Wall_Bottom");

            float baseboardY = 0.08f;
            float baseboardThickness = WallThickness + 0.05f;
            CreateWallBox("Baseboard_Left", new Vector3(leftWallX, baseboardY, roomCenterZ), new Vector3(baseboardThickness, 0.15f, sideLength + 0.1f));
            CreateWallBox("Baseboard_Right", new Vector3(rightWallX, baseboardY, roomCenterZ), new Vector3(baseboardThickness, 0.15f, sideLength + 0.1f));
            CreateWallBox("Baseboard_Top", new Vector3(roomCenterX, baseboardY, wallZ), new Vector3(BaseRoomWidth + 0.1f, 0.15f, baseboardThickness));
            CreateWallBox("Baseboard_Bottom", new Vector3(roomCenterX, baseboardY, bottomWallZ), new Vector3(BaseRoomWidth + 0.1f, 0.15f, baseboardThickness));
        }

        private void CreateWallBox(string name, Vector3 pos, Vector3 scale)
        {
            if (!AddOnlyBake)
                DestroyDuplicateNamedObjects(name);
            var wall = FindByNameIncludingInactive(name);
            if (wall == null)
            {
                wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
                wall.name = name;
            }

            if (wall.GetComponent<PersistentWorkshopObject>() != null)
                return;

            wall.transform.position = pos;
            wall.transform.localScale = scale;

            var renderer = wall.GetComponent<MeshRenderer>();
            if (renderer == null)
                renderer = wall.AddComponent<MeshRenderer>();
            var wallColor = name.StartsWith("Baseboard")
                ? RoomModuleController.UnifiedBaseboardColor
                : RoomModuleController.UnifiedWallColor;
            var occludable = wall.GetComponent<OccludableObject>();
            if (occludable != null)
                occludable.SetBaseColor(wallColor);
            if (occludable == null || !Application.isPlaying)
                ApplyRendererMaterialOverrides(renderer, wallColor, name.StartsWith("Baseboard") ? 0.35f : 0.28f);

            if (!name.StartsWith("Baseboard") && occludable == null)
                wall.AddComponent<OccludableObject>();
        }

        private void ApplyRendererMaterialOverrides(Renderer renderer, Color color, float smoothness)
        {
            if (renderer == null) return;
            var sourceMaterial = renderer.sharedMaterial;
            if (sourceMaterial == null) return;

            if (!Application.isPlaying)
            {
                string generatedName = renderer.gameObject.name + "_GeneratedMaterial";
                if (!generatedEditorMaterials.TryGetValue(renderer, out var material)
                    || material == null
                    || sourceMaterial != material)
                {
                    material = sourceMaterial.name == generatedName
                        ? sourceMaterial
                        : new Material(sourceMaterial);
                    material.name = generatedName;
                    renderer.sharedMaterial = material;
                    generatedEditorMaterials[renderer] = material;
                }

                material.color = color;
                if (material.HasProperty("_BaseColor"))
                    material.SetColor("_BaseColor", color);
                if (material.HasProperty("_Color"))
                    material.SetColor("_Color", color);
                if (material.HasProperty("_Smoothness"))
                    material.SetFloat("_Smoothness", smoothness);
                return;
            }

            var propertyBlock = new MaterialPropertyBlock();
            renderer.GetPropertyBlock(propertyBlock);
            if (sourceMaterial.HasProperty("_BaseColor"))
                propertyBlock.SetColor("_BaseColor", color);
            if (sourceMaterial.HasProperty("_Color"))
                propertyBlock.SetColor("_Color", color);
            if (sourceMaterial.HasProperty("_Smoothness"))
                propertyBlock.SetFloat("_Smoothness", smoothness);
            renderer.SetPropertyBlock(propertyBlock);
        }

        private void CreateWallTrim(string wallName)
        {
            var wall = GameObject.Find(wallName);
            if (wall == null || wall.transform.Find("WallTrim") != null) return;

            var trim = GameObject.CreatePrimitive(PrimitiveType.Cube);
            trim.name = "WallTrim";
            trim.transform.SetParent(wall.transform, false);
            trim.transform.localPosition = new Vector3(0f, 0.5f - 0.06f / WallHeight, 0f);
            trim.transform.localScale = new Vector3(1.02f, 0.12f / WallHeight, 1.02f);
            var renderer = trim.GetComponent<Renderer>();
            renderer.sharedMaterial = NewMat(RoomModuleController.WallTrimColor, 0.42f);
            var collider = trim.GetComponent<Collider>();
            if (collider != null)
                collider.enabled = false;
        }

        private static void DestroyForCurrentMode(Object target)
        {
            if (target == null) return;
            if (Application.isPlaying)
                Object.Destroy(target);
            else
                Object.DestroyImmediate(target);
        }

        private void RemoveExistingMesh(string name)
        {
            var go = GameObject.Find(name);
            if (go == null) return;
            var mr = go.GetComponent<MeshRenderer>();
            if (mr != null) DestroyForCurrentMode(mr);
            var mf = go.GetComponent<MeshFilter>();
            if (mf != null) DestroyForCurrentMode(mf);
            var collider = go.GetComponent<Collider>();
            if (collider != null) DestroyForCurrentMode(collider);
        }

        public bool TryGetWorkbenchPosition(string benchId, out Vector3 position)
        {
            position = GetWorkbenchPosition(benchId);
            return position != Vector3.zero && !IsWorkbenchPositionOccupied(position, benchId);
        }

        public void RestoreSavedWorkbenchPositions()
        {
            var data = SaveManager.LastLoadedData;
            if (data == null || data.buildings == null) return;

            foreach (var bench in FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include))
            {
                if (bench == null) continue;
                if (bench.GetComponent<PersistentWorkbenchVisual>() != null) continue;
                var state = data.buildings.Find(saved => saved != null && saved.buildingId == bench.BuildingId);
                if (state == null || !state.hasSavedPosition) continue;
                bench.transform.position = new Vector3(state.positionX, state.positionY, state.positionZ);
            }

            RefreshWorkbenchApproachWaypoints();
        }

        private void RefreshWorkbenchApproachWaypoints()
        {
            var layout = WorkshopLayout.Instance;
            if (layout == null) return;

            foreach (var bench in FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include))
            {
                if (bench == null) continue;
                var roomWorkPoint = RoomModuleController.Instance?.GetWorkbenchWorkPoint(bench.BuildingId);
                if (roomWorkPoint != null)
                    continue;

                Vector3 approach = bench.transform.position + new Vector3(0f, 0f, -WorkbenchAccessOffset);
                layout.EnsureWorkbenchWorkPoint(bench.BuildingId, approach);
            }
        }

        public Vector3 GetWorkbenchPosition(string benchId)
        {
            var pm = ProgressionManager.Instance;
            var slots = pm?.content?.workbenchSlots;
            if (slots == null || slots.Count == 0)
                return Vector3.zero;

            int slotIndex = -1;
            WorkbenchSlotDef slot = null;
            for (int i = 0; i < slots.Count; i++)
            {
                if (slots[i] != null && slots[i].id == benchId)
                {
                    slotIndex = i;
                    slot = slots[i];
                    break;
                }
            }

            if (slotIndex < 0 || slot == null)
                return Vector3.zero;

            var tracked = ResolveWorkbenchTransform(benchId);
            if (tracked != null)
            {
                var resolvedPosition = tracked.position;
                if (pm.IsWorkbenchOwned(benchId) || !IsWorkbenchPositionOccupied(resolvedPosition, benchId))
                    return resolvedPosition;
            }

            if (RoomModuleController.Instance != null
                && RoomModuleController.Instance.TryGetWorkbenchPosition(benchId, out var roomPosition)
                && !IsWorkbenchPositionOccupied(roomPosition, benchId))
                return roomPosition;

            if (slot.placementPosition != Vector3.zero
                && !IsWorkbenchPositionOccupied(slot.placementPosition, benchId))
                return slot.placementPosition;

            int layoutCount = Mathf.Clamp(pm.GetMaxWorkbenches(), 1, slots.Count);
            int columns = Mathf.Min(GetWorkbenchColumnCount(), layoutCount);

            float columnSpacing = WorkbenchWidth + WorkbenchClearance;
            float rightCenter = RightInteriorX - WorkbenchClearance - WorkbenchWidth * 0.5f;
            float minimumCenter = 0.2f + WorkbenchWidth * 0.5f;
            float availableWidth = Mathf.Max(0f, rightCenter - WorkbenchHorizontalOffset - minimumCenter);
            int maximumPhysicalColumns = Mathf.Max(1, Mathf.FloorToInt(availableWidth / columnSpacing) + 1);
            columns = Mathf.Min(columns, maximumPhysicalColumns);

            float frontCenter = WorkbenchFrontZ;
            float backCenter = Mathf.Max(frontCenter, BackInteriorZ - WorkbenchDepth * 0.5f - WorkbenchAccessOffset - WorkbenchBackMargin);
            float rowSpacing = WorkbenchDepth + WorkbenchAccessOffset + WorkbenchClearance;
            int maximumPhysicalRows = Mathf.Max(1, Mathf.FloorToInt((backCenter - frontCenter) / rowSpacing) + 1);
            while (Mathf.CeilToInt(layoutCount / (float)columns) > maximumPhysicalRows && columns < layoutCount && columns < maximumPhysicalColumns)
                columns++;

            int row = slotIndex / columns;
            int column = slotIndex % columns;

            var desiredPosition = GetWorkbenchGridPosition(column, row, columns, rightCenter, columnSpacing, frontCenter, rowSpacing, slot.placementPosition.y);
            if (!IsWorkbenchPositionOccupied(desiredPosition, benchId))
                return desiredPosition;

            int candidateCount = columns * maximumPhysicalRows;
            for (int candidateIndex = 0; candidateIndex < candidateCount; candidateIndex++)
            {
                int candidateRow = candidateIndex / columns;
                int candidateColumn = candidateIndex % columns;
                var candidatePosition = GetWorkbenchGridPosition(candidateColumn, candidateRow, columns, rightCenter, columnSpacing, frontCenter, rowSpacing, slot.placementPosition.y);
                if (!IsWorkbenchPositionOccupied(candidatePosition, benchId))
                    return candidatePosition;
            }

            return Vector3.zero;
        }

        public Vector3 GetWorkbenchApproachPosition(string benchId)
        {
            var layout = FindAnyObjectByType<WorkshopLayout>();
            var workPoint = layout != null ? layout.GetWorkbenchWorkPoint(benchId) : null;
            if (workPoint != null)
                return workPoint.position;

            return GetWorkbenchPosition(benchId) + new Vector3(0f, 0f, -WorkbenchAccessOffset);
        }

        private Vector3 GetWorkbenchGridPosition(int column, int row, int columns, float rightCenter, float columnSpacing, float frontCenter, float rowSpacing, float y)
        {
            float x = rightCenter - (columns - 1 - column) * columnSpacing - WorkbenchHorizontalOffset;
            float z = frontCenter + row * rowSpacing;
            return new Vector3(x, y, z);
        }

        private bool IsWorkbenchPositionOccupied(Vector3 position, string ignoredBenchId)
        {
            var shelf = GameObject.Find("DeviceShelf");
            if (shelf != null && IsFurnitureOccupied(position, shelf.transform, 1.3f, 0.2f))
                return true;

            var trash = GameObject.Find("Trash");
            if (trash != null && IsFurnitureOccupied(position, trash.transform, 0.35f, 0.35f))
                return true;

            foreach (var bench in FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include))
            {
                if (bench == null || bench.BuildingId == ignoredBenchId) continue;
                if (IsFurnitureOccupied(position, bench.transform, WorkbenchWidth * 0.5f, WorkbenchDepth * 0.5f))
                    return true;
            }
            return false;
        }

        private bool IsFurnitureOccupied(Vector3 position, Transform furniture, float halfWidth, float halfDepth)
        {
            if (furniture == null) return false;
            float horizontalDistance = Mathf.Abs(furniture.position.x - position.x);
            float depthDistance = Mathf.Abs(furniture.position.z - position.z);
            return horizontalDistance < WorkbenchWidth * 0.5f + halfWidth + WorkbenchClearance
                && depthDistance < WorkbenchDepth * 0.5f + halfDepth + WorkbenchClearance;
        }

        private Buildings.Building FindWorkbench(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            foreach (var bench in FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include))
            {
                if (bench != null && bench.BuildingId == benchId)
                    return bench;
            }
            return null;
        }

        private PersistentWorkbenchVisual FindPersistentWorkbenchVisual(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            foreach (var visual in FindObjectsByType<PersistentWorkbenchVisual>(FindObjectsInactive.Include))
            {
                if (visual != null && visual.BenchId == benchId)
                    return visual;
            }
            return null;
        }

        public Transform ResolveWorkbenchTransform(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            var persistentVisual = FindPersistentWorkbenchVisual(benchId);
            if (persistentVisual != null)
                return persistentVisual.transform;
            var bench = FindWorkbench(benchId);
            return bench != null ? bench.transform : null;
        }

        private int GetWorkbenchColumnCount()
        {
            return 2;
        }

        private Bounds GetPresentationBounds()
        {
            if (RoomModuleController.Instance != null)
                return RoomModuleController.Instance.GetUnlockedBounds();
            return new Bounds(Vector3.zero, new Vector3(BaseRoomWidth, 0.1f, BaseRoomDepth));
        }

        private Vector3 GetRoomCenter()
        {
            return GetPresentationBounds().center;
        }

        private float CalculateCameraSize()
        {
            var bounds = GetPresentationBounds();
            float widthWithDecor = bounds.size.x + 14f;
            float depthWithDecor = bounds.size.z + 10f;
            float horizontalExtent = Mathf.Max(BaseRoomWidth + 14f, widthWithDecor);
            float depthExtent = Mathf.Max(BaseRoomDepth + 10f, depthWithDecor);
            float extentRatio = Mathf.Max(horizontalExtent / (BaseRoomWidth + 14f), depthExtent / (BaseRoomDepth + 10f));
            return Mathf.Max(10.5f, orthoSize * extentRatio);
        }

        public void RefreshCameraForRooms()
        {
            if (!environmentCreated) return;
            ApplyCameraFraming();
        }

        private void ApplyCameraFraming()
        {
            var cam = Camera.main;
            if (cam == null) return;
            cam.orthographic = true;
            cam.orthographicSize = CalculateCameraSize();
            cam.transform.position = CameraController.FramePosition(GetRoomCenter(), tiltAngle, rotateAngle, cameraHeight);

            var controller = cam.GetComponent<CameraController>();
            if (controller != null)
                controller.FocusOn(GetRoomCenter(), CalculateCameraSize());
        }

        private void CreateFurniture()
        {
            CreateBench();
            CreateCounter();
            CreateRegister();
            CreateSeats();
            CreateDecorations();
        }

        private void CreateBench()
        {
            var parent = GameObject.Find("RepairBenchVisual");
            if (parent == null) return;

            WorkbenchSpawner.EnsureBenchGeometry(parent);

            // Attach the functional Building component so techs walk to this bench, not a duplicate.
            var building = WorkbenchSpawner.EnsureBuildingComponent(parent, "bench_1");
            WorkbenchSpawner.RestoreSavedBuildingState(building);
            RefreshWorkbenchApproachWaypoints();
            building.RefreshWorkbenchTier();

            // bench_1 starts at the Basique tier; its work surface color reflects the tier.
            var tier = ProgressionManager.Instance?.GetWorkbenchTier("bench_1");
            if (tier != null) UpgradeVisualConfig.ApplyWorkbenchVisual(parent, tier.id, tier.tierColor);

            if (EmployeeManager.Instance != null)
                EmployeeManager.Instance.EnsureAllHiredEmployeesAssigned();

            WorkbenchSpawner.RegisterBenchSystems(building);
        }

        private void CreateCounter()
        {
            var parent = GameObject.Find("CounterDesk");
            if (parent == null) return;

            var counter = parent.transform.Find("CounterModel");
            if (counter != null) return;

            var counterObject = new GameObject("CounterModel");
            counterObject.transform.SetParent(parent.transform);
            counterObject.transform.localPosition = Vector3.zero;
            counter = counterObject.transform;

            var woodMat = NewMat(new Color(0.55f, 0.4f, 0.27f), 0.5f);
            var darkWood = NewMat(new Color(0.38f, 0.28f, 0.18f), 0.3f);
            var metalMat = NewMat(new Color(0.6f, 0.6f, 0.65f), 0.7f);

            // Top
            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(counter.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.3f, 0.08f, 0.9f);
            top.GetComponent<MeshRenderer>().sharedMaterial = woodMat;

            // Front panel
            var front = GameObject.CreatePrimitive(PrimitiveType.Cube);
            front.transform.SetParent(counter.transform);
            front.transform.localPosition = new Vector3(0, 0.18f, 0.4f);
            front.transform.localScale = new Vector3(2.1f, 0.28f, 0.05f);
            front.GetComponent<MeshRenderer>().sharedMaterial = darkWood;

            // Side panels
            for (int s = -1; s <= 1; s += 2)
            {
                var side = GameObject.CreatePrimitive(PrimitiveType.Cube);
                side.transform.SetParent(counter.transform);
                side.transform.localPosition = new Vector3(s * 1.1f, 0.18f, 0);
                side.transform.localScale = new Vector3(0.06f, 0.28f, 0.8f);
                side.GetComponent<MeshRenderer>().sharedMaterial = darkWood;
            }

            // Back panel
            var back = GameObject.CreatePrimitive(PrimitiveType.Cube);
            back.transform.SetParent(counter.transform);
            back.transform.localPosition = new Vector3(0, 0.18f, -0.4f);
            back.transform.localScale = new Vector3(2.1f, 0.28f, 0.05f);
            back.GetComponent<MeshRenderer>().sharedMaterial = darkWood;

            // Shelf under counter
            var shelf = GameObject.CreatePrimitive(PrimitiveType.Cube);
            shelf.transform.SetParent(counter.transform);
            shelf.transform.localPosition = new Vector3(0, 0.12f, 0);
            shelf.transform.localScale = new Vector3(2.05f, 0.03f, 0.7f);
            shelf.            GetComponent<MeshRenderer>().sharedMaterial = NewMat(new Color(0.5f, 0.35f, 0.22f), 0.4f);

            // Handle on front
            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(counter.transform);
            handle.transform.localPosition = new Vector3(0, 0.22f, 0.43f);
            handle.transform.localScale = new Vector3(0.25f, 0.01f, 0.25f);
            handle.GetComponent<MeshRenderer>().sharedMaterial = metalMat;
        }

        private void CreateRegister()
        {
            var parent = GameObject.Find("CashRegister");
            if (parent == null) return;

            // Base unit
            if (parent.transform.Find("RegisterModel") != null) return;

            var registerRoot = new GameObject("RegisterModel");
            registerRoot.transform.SetParent(parent.transform);
            registerRoot.transform.localPosition = Vector3.zero;

            var reg = GameObject.CreatePrimitive(PrimitiveType.Cube);
            reg.transform.SetParent(registerRoot.transform);
            reg.transform.localPosition = new Vector3(0, 0.2f, 0);
            reg.transform.localScale = new Vector3(0.7f, 0.4f, 0.6f);
            reg.            GetComponent<MeshRenderer>().sharedMaterial = NewMat(new Color(0.18f, 0.18f, 0.2f), 0.5f);

            // Screen
            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(registerRoot.transform);
            screen.transform.localPosition = new Vector3(0, 0.4f, -0.25f);
            screen.transform.localScale = new Vector3(0.4f, 0.22f, 0.04f);
            screen.            GetComponent<MeshRenderer>().sharedMaterial = NewMat(new Color(0.2f, 0.5f, 0.9f), 0.8f);

            // Keypad buttons (3x4 grid of small colored cubes)
            var btnColors = new[] {
                new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f),
                new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f),
                new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f), new Color(0.3f,0.3f,0.33f),
                new Color(0.3f,0.3f,0.33f), new Color(0.9f,0.2f,0.1f), new Color(0.1f,0.6f,0.2f)
            };
            for (int r = 0; r < 4; r++)
            {
                for (int c = 0; c < 3; c++)
                {
                    var key = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    key.transform.SetParent(registerRoot.transform);
                    key.transform.localPosition = new Vector3((c-1)*0.12f, 0.35f - r*0.07f, 0.28f);
                    key.transform.localScale = new Vector3(0.08f, 0.04f, 0.04f);
                    key.            GetComponent<MeshRenderer>().sharedMaterial = NewMat(btnColors[r*3+c], 0.3f);
                }
            }

            // Cash drawer slot
            var slot = GameObject.CreatePrimitive(PrimitiveType.Cube);
            slot.transform.SetParent(registerRoot.transform);
            slot.transform.localPosition = new Vector3(0, 0.25f, 0.3f);
            slot.transform.localScale = new Vector3(0.5f, 0.02f, 0.02f);
            slot.            GetComponent<MeshRenderer>().sharedMaterial = NewMat(new Color(0.05f, 0.05f, 0.06f), 0.8f);
        }

        private void CreateSeats()
        {
            for (int i = 1; i <= 3; i++)
            {
                var go = FindCanonicalWorkshopObject($"Seat_{i}");
                if (go == null || go.transform.Find("Chair3D") != null) continue;
                var seat = ModelGenerator.CreateChair(0.5f);
                seat.transform.SetParent(go.transform);
                seat.transform.localPosition = Vector3.zero;
                seat.transform.localScale = Vector3.one;
            }
        }

        private const int SeatsPerRow = 7;

        private Vector3 GetSeatPosition(int index)
        {
            int row = index / SeatsPerRow;
            int column = index % SeatsPerRow;
            return new Vector3(-4.5f + column * 1.5f, 0f, -2f - row * 1.2f);
        }

        /// <summary>
        /// Ensures the workshop has at least <paramref name="count"/> waiting seats. The first
        /// three are the scene seats (Seat_1..3); the extra ones are created at runtime as
        /// Seat_4..N with a chair model, placed in a second row further toward the entrance.
        /// </summary>
        public void EnsureWaitingSeatCount(int count)
        {
            var layout = FindAnyObjectByType<WorkshopLayout>();
            if (layout == null || count <= 0) return;

            int current = layout.waitingSeats != null ? layout.waitingSeats.Length : 0;
            if (current >= count) return;

            for (int i = current; i < count; i++)
            {
                var go = GameObject.Find($"Seat_{i + 1}");
                if (go == null)
                {
                    go = new GameObject($"Seat_{i + 1}");
                    go.transform.SetParent(layout.transform, true);
                }
                if (go.transform.Find("Chair3D") == null)
                {
                    var chair = ModelGenerator.CreateChair(0.5f);
                    chair.name = "Chair3D";
                    chair.transform.SetParent(go.transform);
                    chair.transform.localPosition = Vector3.zero;
                    chair.transform.localScale = Vector3.one;
                }
                go.transform.position = GetSeatPosition(i);
                layout.AddWaitingSeat(go.transform);
            }

            Debug.Log($"[Dbg][Queue] Waiting seats extended to {count} ({layout.waitingSeats.Length})");
        }

        private void CreateDecorations()
        {
            // Scène cuite : la plante VNB est déjà sérialisée sous Plant_1/Plant_2
            // et une suppression manuelle dans la scène doit être conservée.
            if (IsBakedScene()) return;
            EnsureWorkshopPlants();
        }

        /// <summary>
        /// Plantes décoratives VNB posées sur Plant_1/Plant_2. Partagé avec le bake de
        /// Final (FinalSceneBaker) : idempotent, une plante déjà présente n'est pas recréée.
        /// </summary>
        public static void EnsureWorkshopPlants()
        {
            // Plant_1 (grande) → bigger_bamboo_deco VNB
            // Plant_2 (petite) → nature_deco_plant VNB
            string[] plantPrefabs = { "VNB/Deco/bigger_bamboo_deco", "VNB/Deco/nature_deco_plant" };
            for (int i = 1; i <= 2; i++)
            {
                var go = GameObject.Find($"Plant_{i}");
                if (go == null) continue;

                // Supprimer l'ancienne plante procédurale si elle existe
                var oldPlant = go.transform.Find("Plant");
                if (oldPlant != null)
                    Object.Destroy(oldPlant.gameObject);

                // Vérifier si la plante VNB est déjà instanciée
                if (go.transform.Find("PlantVNB") != null) continue;

                var prefab = Resources.Load<GameObject>(plantPrefabs[i - 1]);
                if (prefab == null)
                {
                    Debug.LogWarning($"[VNBDecor] Plante introuvable : {plantPrefabs[i - 1]}");
                    // Fallback procédural
                    var fallback = ModelGenerator.CreatePlant(i == 1 ? 1.2f : 0.8f);
                    fallback.name = "Plant";
                    fallback.transform.SetParent(go.transform);
                    fallback.transform.localPosition = Vector3.zero;
                    continue;
                }

                var plant = Object.Instantiate(prefab);
                plant.name = "PlantVNB";
                plant.transform.SetParent(go.transform);
                plant.transform.localPosition = Vector3.zero;
                plant.transform.localRotation = Quaternion.identity;
            }
        }

        public void CreateEditorPreview()
        {
            ConvertTo3DPositions();
            CreateFloor();
            CreateWalls();
            CreateEditorBenchVisual();

            var environment = GameObject.Find("WorkshopEnvironment");
            if (environment == null) environment = gameObject;
            var content = ProgressionContent.CreateDefault();
            CreateEditorWorkbenchSlots(environment.transform, content);
            CreateBenchTierShowcase(content);
            CreateEditorWorkshopPoints(content);
            CreateCounter();
            CreateRegister();
            CreateSeats();
            EnsureVNBDecor(transform);
            CreateEditorFunctionalVisuals(environment.transform, content);
            MarkPersistentSceneObjects();
#if UNITY_EDITOR
            DestroyImmediate(content);
#else
            Destroy(content);
#endif
        }

        private void MarkPersistentSceneObjects()
        {
            string[] names =
            {
                "CounterDesk", "DeviceShelf", "CashRegister", "Seat_1", "Seat_2", "Seat_3",
                "RepairBenchVisual", "Floor3D", "FloorGrid",
                "Wall_Left", "Wall_Right", "Wall_Top", "Wall_Bottom",
                "Baseboard_Left", "Baseboard_Right", "Baseboard_Top", "Baseboard_Bottom"
            };

            foreach (var name in names)
            {
                var go = FindByNameIncludingInactive(name);
                if (go != null && go.GetComponent<PersistentWorkshopObject>() == null)
                    go.AddComponent<PersistentWorkshopObject>();
            }
        }

        private void CreateEditorBenchVisual()
        {
            var parent = GameObject.Find("RepairBenchVisual");
            if (parent == null) return;

            if (parent.transform.Find("BenchModel") == null)
                CreateDetailedBench(parent);
            if (parent.transform.Find("ActiveDeviceIcon") == null)
            {
                var icon = new GameObject("ActiveDeviceIcon");
                icon.transform.SetParent(parent.transform);
                icon.transform.localPosition = new Vector3(0, 0.45f, 0);
            }
        }

        private void CreateEditorWorkbenchSlots(Transform parent, ProgressionContent content)
        {
            string[] ids = { "bench_1", "bench_2", "bench_3", "bench_4", "bench_5", "bench_6", "bench_7", "bench_8", "bench_9", "bench_10", "bench_11", "bench_12" };
            for (int i = 0; i < ids.Length; i++)
            {
                var existing = FindWorkbench(ids[i]);
                GameObject root = existing != null ? existing.gameObject : null;
                if (root == null && ids[i] == "bench_1")
                    root = GameObject.Find("RepairBenchVisual");
                if (root == null)
                    root = GameObject.Find($"Workbench_{ids[i]}");
                bool created = root == null;
                if (created)
                {
                    root = new GameObject($"Workbench_{ids[i]}");
                    root.transform.SetParent(parent, true);
                    root.transform.position = GetEditorWorkbenchPosition(i, content);
                }

                if (created || !AddOnlyBake)
                {
                    root.transform.position = GetEditorWorkbenchPosition(i, content);
                    root.transform.localScale = Vector3.one;
                }

                var marker = root.GetComponent<PersistentWorkbenchVisual>();
                if (marker == null) marker = root.AddComponent<PersistentWorkbenchVisual>();
                marker.SetBenchId(ids[i]);

                if (root.transform.Find("BenchModel") == null)
                    CreateDetailedBench(root);
                if (root.transform.Find("ActiveDeviceIcon") == null)
                {
                    var icon = new GameObject("ActiveDeviceIcon");
                    icon.transform.SetParent(root.transform);
                    icon.transform.localPosition = new Vector3(0, 0.45f, 0);
                }

                if (content != null && content.workbenchTiers.Count > 0)
                    ModelGenerator.ApplyBenchTierColor(root, content.workbenchTiers[content.workbenchTiers.Count - 1].tierColor);
            }
        }

        private Vector3 GetEditorWorkbenchPosition(int slotIndex, ProgressionContent content)
        {
            string benchId = $"bench_{slotIndex + 1}";
            var slot = content.workbenchSlots.Find(candidate => candidate != null && candidate.id == benchId);
            RoomDefinition room = null;
            foreach (var candidate in content.rooms)
            {
                if (candidate == null || candidate.gameplaySlots == null) continue;
                foreach (var roomSlot in candidate.gameplaySlots)
                {
                    if (roomSlot == benchId)
                    {
                        room = candidate;
                        break;
                    }
                }
                if (room != null) break;
            }

            return room != null && slot != null
                ? room.position + slot.placementPosition
                : new Vector3(3.5f, 0f, 0.8f);
        }

        private void CreateBenchTierShowcase(ProgressionContent content)
        {
            if (content == null || content.workbenchTiers == null || content.workbenchTiers.Count == 0) return;

            var showcaseRoot = transform.Find("BenchTierShowcase");
            if (showcaseRoot == null)
            {
                var rootObject = new GameObject("BenchTierShowcase");
                showcaseRoot = rootObject.transform;
                showcaseRoot.SetParent(transform, false);
                showcaseRoot.localPosition = Vector3.zero;
                showcaseRoot.localRotation = Quaternion.identity;
                showcaseRoot.localScale = Vector3.one;
            }

            const float showcaseX = 28f;
            const float spacingZ = 4f;

            var platform = showcaseRoot.Find("ShowcasePlatform");
            if (platform == null)
            {
                var platformObject = GameObject.CreatePrimitive(PrimitiveType.Cube);
                platformObject.name = "ShowcasePlatform";
                platform = platformObject.transform;
                platform.SetParent(showcaseRoot, false);
                var collider = platformObject.GetComponent<Collider>();
                if (collider != null) collider.enabled = false;
                float platformDepth = Mathf.Max(4f, (content.workbenchTiers.Count - 1) * spacingZ + 4f);
                platform.localPosition = new Vector3(showcaseX, -0.06f, (content.workbenchTiers.Count - 1) * spacingZ * 0.5f);
                platform.localScale = new Vector3(5f, 0.12f, platformDepth);
                var platformRenderer = platformObject.GetComponent<MeshRenderer>();
                if (platformRenderer != null)
                    platformRenderer.sharedMaterial = ModelGenerator.NewMat(new Color(0.2f, 0.22f, 0.26f), 0.25f);
            }

            float z = 0f;
            for (int i = 0; i < content.workbenchTiers.Count; i++)
            {
                var tier = content.workbenchTiers[i];
                if (tier == null) continue;

                string benchName = "BenchTier_" + (i + 1);
                var bench = showcaseRoot.Find(benchName);
                if (bench == null)
                {
                    var benchObject = new GameObject(benchName);
                    bench = benchObject.transform;
                    bench.SetParent(showcaseRoot, false);
                    CreateDetailedBench(bench.gameObject);
                    bench.localPosition = new Vector3(showcaseX, 0f, z);
                    bench.localRotation = Quaternion.identity;
                    bench.localScale = Vector3.one;
                    ModelGenerator.ApplyBenchTierColor(bench.gameObject, tier.tierColor);
                }

                var pad = bench.Find("TierPad");
                if (pad != null)
                    DestroyForCurrentMode(pad.gameObject);

                var labelTransform = bench.Find("TierLabel");
                if (labelTransform == null)
                {
                    var labelObject = new GameObject("TierLabel", typeof(TMPro.TextMeshPro));
                    labelTransform = labelObject.transform;
                    labelTransform.SetParent(bench, false);
                    labelTransform.localPosition = new Vector3(0f, 0.9f, 0f);
                    labelTransform.localRotation = Quaternion.Euler(90f, 0f, 0f);
                    var label = labelObject.GetComponent<TMPro.TextMeshPro>();
                    label.text = "Niveau " + (i + 1);
                    label.fontSize = 2.2f;
                    label.alignment = TMPro.TextAlignmentOptions.Center;
                    label.color = Color.white;
                    var font = Resources.Load<TMPro.TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
                    if (font != null) label.font = font;
                }

                z += spacingZ;
            }

            Debug.Log("[Dbg][Bake] Showcase des niveaux d'établi créé : " + content.workbenchTiers.Count + " établis à X=" + showcaseX);
        }

        private void CreateEditorWorkshopPoints(ProgressionContent content)
        {
            var layout = FindAnyObjectByType<WorkshopLayout>();
            if (layout == null) return;

            layout.clientSpawnPoint = EnsureEditorPoint(layout.transform, "ClientSpawnPoint", new Vector3(0f, 0f, -4.5f));
            layout.clientExitPoint = EnsureEditorPoint(layout.transform, "ClientExitPoint", new Vector3(0f, 0f, 10.5f));
            layout.technicianSpawnPoint = EnsureEditorPoint(layout.transform, "TechnicianSpawnPoint", new Vector3(-1f, 0f, 1f));

            InitializeEditorPoint(layout.entrancePoint, new Vector3(0f, 0f, -4.5f));
            InitializeEditorPoint(layout.counterPoint, new Vector3(-3f, 0f, 0.2f));
            InitializeEditorPoint(layout.exitPoint, new Vector3(0f, 0f, 10.5f));
            InitializeEditorPoint(layout.repairBenchPoint, GetEditorWorkbenchPosition(0, content) + new Vector3(0f, 0f, -WorkbenchAccessOffset));

            if (layout.waitingSeats != null)
            {
                for (int i = 0; i < layout.waitingSeats.Length; i++)
                {
                    if (layout.waitingSeats[i] != null)
                        InitializeEditorPoint(layout.waitingSeats[i], layout.waitingSeats[i].position);
                }
            }

            if (layout.queuePositions == null || layout.queuePositions.Length == 0)
            {
                layout.queuePositions = new Transform[5];
                for (int i = 0; i < layout.queuePositions.Length; i++)
                {
                    layout.queuePositions[i] = EnsureEditorPoint(
                        layout.transform,
                        $"QueuePos_{i}",
                        new Vector3(-3f, 0f, 0.2f - 1.2f - i * 0.8f));
                }
            }
            else
            {
                for (int i = 0; i < layout.queuePositions.Length; i++)
                {
                    if (layout.queuePositions[i] != null)
                        AddPointMarker(layout.queuePositions[i]);
                }
            }

            string[] benchIds = { "bench_1", "bench_2", "bench_3", "bench_4", "bench_5", "bench_6", "bench_7", "bench_8", "bench_9", "bench_10", "bench_11", "bench_12" };
            for (int i = 0; i < benchIds.Length; i++)
            {
                if (benchIds[i] == "bench_1" && layout.repairBenchPoint != null)
                    continue;

                Vector3 workPosition = GetEditorWorkbenchPosition(i, content) + new Vector3(0f, 0f, -WorkbenchAccessOffset);
                EnsureEditorPoint(layout.transform, $"BenchWorkPoint_{benchIds[i]}", workPosition);
            }
        }

        private Transform EnsureEditorPoint(Transform parent, string pointName, Vector3 position)
        {
            var existing = parent.Find(pointName);
            if (existing == null)
            {
                var point = new GameObject(pointName);
                point.transform.SetParent(parent, true);
                point.transform.position = position;
                existing = point.transform;
            }

            AddPointMarker(existing);
            return existing;
        }

        private void AddPointMarker(Transform point)
        {
            if (point == null) return;
            var marker = point.GetComponent<WorkshopPointMarker>();
            if (marker == null) marker = point.gameObject.AddComponent<WorkshopPointMarker>();
            marker.MarkInitialized();
        }

        private void InitializeEditorPoint(Transform point, Vector3 defaultPosition)
        {
            if (point == null) return;
            if (point.GetComponent<WorkshopPointMarker>() == null)
                point.position = defaultPosition;
            AddPointMarker(point);
        }

        private void CreateEditorFunctionalVisuals(Transform parent, ProgressionContent content)
        {
            var visuals = parent.Find("WorkshopFunctionalVisuals");
            if (visuals == null)
            {
                var go = new GameObject("WorkshopFunctionalVisuals");
                go.transform.SetParent(parent, true);
                visuals = go.transform;
            }

            foreach (var machine in content.machines)
            {
                if (FindPersistentVisual($"Machine_{machine.id}") == null)
                    WorkshopVisualFactory.CreateMachineVisual(machine, visuals);
            }
            foreach (var reception in content.receptionUpgrades)
            {
                if (FindPersistentVisual($"Reception_{reception.id}") == null)
                    WorkshopVisualFactory.CreateReceptionVisual(reception, visuals);
            }
            foreach (var tool in content.tools)
            {
                if (FindPersistentVisual($"Tool_{tool.id}") == null)
                    WorkshopVisualFactory.CreateToolVisual(tool, visuals);
            }
        }

        private GameObject FindPersistentVisual(string objectName)
        {
            return FindByNameIncludingInactive(objectName);
        }

        public static GameObject FindByNameIncludingInactive(string name)
        {
            foreach (var transform in FindObjectsByType<Transform>(FindObjectsInactive.Include))
            {
                if (transform != null && transform.name == name)
                    return transform.gameObject;
            }
            return null;
        }

        public static void DestroyDuplicateNamedObjects(string name)
        {
            if (string.IsNullOrEmpty(name)) return;
            var matches = new List<GameObject>();
            foreach (var transform in FindObjectsByType<Transform>(FindObjectsInactive.Include))
            {
                if (transform != null && transform.name == name)
                    matches.Add(transform.gameObject);
            }
            for (int i = 1; i < matches.Count; i++)
            {
                if (matches[i] != null)
                    DestroyForCurrentMode(matches[i]);
            }
        }
    }
}

using UnityEngine;
using UnityEngine.Rendering.Universal;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Utils;
using static ElectronicsRepairTycoon.Utils.ModelGenerator;

namespace ElectronicsRepairTycoon.Systems
{
    public class IsometricSetup : MonoBehaviour
    {
        [Header("Camera")]
        [SerializeField] private float orthoSize = 7.5f;
        [SerializeField] private float tiltAngle = 35f;
        [SerializeField] private float rotateAngle = -45f;
        [SerializeField] private float cameraHeight = 10f;
        [SerializeField] private Vector3 cameraFocus = Vector3.zero;

        private const string FillLightName = "FillLight";
        private const float RoomWidth = 14f;
        private const float RoomDepth = 8f;
        private const float WallHeight = 3f;
        private const float WallThickness = 0.3f;
        private const float RoomHalfWidth = RoomWidth * 0.5f;
        private const float RoomHalfDepth = RoomDepth * 0.5f;

        private bool environmentCreated = false;
        private bool setupDone = false;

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
            cam.orthographicSize = orthoSize;
            cam.transform.rotation = Quaternion.Euler(tiltAngle, rotateAngle, 0);
            cam.transform.position = CameraController.FramePosition(cameraFocus, tiltAngle, rotateAngle, cameraHeight);
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 60f;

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
            RenderSettings.ambientLight = new Color(0.25f, 0.27f, 0.3f);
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
            MoveObject("Floor", Vector3.zero, new Vector3(RoomWidth, 1f, RoomDepth));
            MoveObject("LeftWall", new Vector3(-RoomHalfWidth - WallThickness * 0.5f, WallHeight * 0.5f, 0), new Vector3(WallThickness, WallHeight, RoomDepth + WallThickness * 2f));
            MoveObject("RightWall", new Vector3(RoomHalfWidth + WallThickness * 0.5f, WallHeight * 0.5f, 0), new Vector3(WallThickness, WallHeight, RoomDepth + WallThickness * 2f));
            MoveObject("TopWall", new Vector3(0, WallHeight * 0.5f, RoomHalfDepth + WallThickness * 0.5f), new Vector3(RoomWidth, WallHeight, WallThickness));
            MoveObject("BottomWall", new Vector3(0, WallHeight * 0.5f, -RoomHalfDepth - WallThickness * 0.5f), new Vector3(RoomWidth, WallHeight, WallThickness));

            MoveObject("EntranceDoor", new Vector3(0, 1.1f, -RoomHalfDepth - WallThickness * 0.5f), new Vector3(1.2f, 2.2f, 0.12f));
            MoveObject("ExitDoor", new Vector3(0, 1.1f, RoomHalfDepth + WallThickness * 0.5f), new Vector3(1.2f, 2.2f, 0.12f));

            MoveObject("CounterDesk", new Vector3(-3, 0, 1), Vector3.one);
            MoveObject("CashRegister", new Vector3(-3, 0.39f, 1.15f), Vector3.one);
            MoveObject("RepairBenchVisual", new Vector3(3.5f, 0, 0.8f), Vector3.one);
            MoveObject("DeviceShelf", new Vector3(3.5f, 1.5f, 3.8f), Vector3.one);

            MoveObject("Seat_1", new Vector3(-4.5f, 0, -2), Vector3.one);
            MoveObject("Seat_2", new Vector3(-3, 0, -2), Vector3.one);
            MoveObject("Seat_3", new Vector3(-1.5f, 0, -2), Vector3.one);

            MoveObject("Plant_1", new Vector3(6, 0, -3), Vector3.one);
            MoveObject("Plant_2", new Vector3(-6, 0, 3.2f), Vector3.one);
            MoveObject("Rug", new Vector3(-1, 0.02f, -2), new Vector3(3, 0.04f, 2));
        }

        private void MoveObject(string name, Vector3 position, Vector3 scale)
        {
            var go = GameObject.Find(name);
            if (go == null) return;
            go.transform.position = position;
            go.transform.localScale = scale;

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
            ConvertTo3DPositions();

            // Prevent double-creation when called from both IsometricSetup.Start()
            // and WorkshopSceneBootstrap.Enable3D().
            if (environmentCreated) return;
            environmentCreated = true;

            var layout = FindAnyObjectByType<WorkshopLayout>();
            if (layout != null)
            {
                MoveWaypoint(layout.entrancePoint, new Vector3(0, 0, -4.5f));
                MoveWaypoint(layout.counterPoint, new Vector3(-3, 0, 0.2f));
                MoveWaypoint(layout.exitPoint, new Vector3(0, 0, 4.2f));
                MoveWaypoint(layout.repairBenchPoint, new Vector3(3.5f, 0, 0.8f));

                if (layout.waitingSeats != null && layout.waitingSeats.Length >= 3)
                {
                    MoveWaypoint(layout.waitingSeats[0], new Vector3(-4.5f, 0, -2));
                    MoveWaypoint(layout.waitingSeats[1], new Vector3(-3, 0, -2));
                    MoveWaypoint(layout.waitingSeats[2], new Vector3(-1.5f, 0, -2));
                }
            }

            CreateFloor();
            CreateWalls();
            CreateFurniture();
            CreateExtraDecor();
            InitEffects();
        }

        private void CreateExtraDecor()
        {
            // --- Workbench area (right side) ---
            PlaceDecor(CreateToolbox(), new Vector3(5.0f, 0f, 1.5f));
            PlaceDecor(CreateBox(), new Vector3(5.3f, 0f, 2.2f));
            PlaceDecor(CreateBox(), new Vector3(5.0f, 0.3f, 2.2f));
            PlaceDecor(CreateTrash(), new Vector3(6.0f, 0.01f, 0));
            PlaceDecor(CreateScrewdriver(), new Vector3(3.0f, 0.44f, 0.5f));
            PlaceDecor(CreateScrewdriver(), new Vector3(4.0f, 0.44f, 1.0f));
            PlaceDecor(CreatePartsBin(), new Vector3(4.7f, 0.39f, 1.2f));
            PlaceDecor(CreateExtensionCord(), new Vector3(5.7f, 0.01f, 2.5f));

            // --- Counter area (left side) ---
            PlaceDecor(CreateMonitor(), new Vector3(-3.2f, 0.39f, 1.42f));
            PlaceDecor(CreateMug(), new Vector3(-2.5f, 0.43f, 1.3f));

            // --- Floor props ---
            PlaceDecor(CreateLamp(), new Vector3(0, 0, 3.5f));
            PlaceDecor(CreateLamp(), new Vector3(0, 0, -3.5f));
            PlaceDecor(CreateRug(), new Vector3(-3f, 0.015f, -2f));

            // --- Wall decorations ---
            var clock = CreateWallClock();
            clock.transform.SetParent(transform, true);
            clock.transform.position = new Vector3(-7.02f, 2.2f, 2f);
            clock.transform.rotation = Quaternion.Euler(0, 0, -90);

            var poster = CreatePoster();
            poster.transform.SetParent(transform, true);
            poster.transform.position = new Vector3(-7.02f, 1.35f, -0.5f);
            poster.transform.rotation = Quaternion.Euler(0, 90, 0);

            // Floor items
            PlaceDecor(CreateBox(), new Vector3(-5f, 0f, -3f));
            PlaceDecor(CreatePartsBin(), new Vector3(2.7f, 0.05f, -2.5f));
        }

        private void PlaceDecor(GameObject obj, Vector3 position)
        {
            obj.transform.SetParent(transform, true);
            obj.transform.position = position;
        }

        private void InitEffects()
        {
            if (FindAnyObjectByType<WorkshopEffects>() == null)
            {
                var fx = new GameObject("WorkshopEffects");
                fx.AddComponent<WorkshopEffects>();
            }
        }

        private void MoveWaypoint(Transform t, Vector3 pos)
        {
            if (t != null) t.position = pos;
        }

        private void CreateFloor()
        {
            RemoveExistingMesh("Floor");
            var floor = GameObject.CreatePrimitive(PrimitiveType.Cube);
            floor.name = "Floor3D";
            floor.transform.position = new Vector3(0, -0.05f, 0);
            floor.transform.localScale = new Vector3(RoomWidth, 0.1f, RoomDepth);
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.2f, 0.2f, 0.22f);
            mat.SetFloat("_Smoothness", 0.3f);
            floor.GetComponent<MeshRenderer>().material = mat;

            var grid = GameObject.CreatePrimitive(PrimitiveType.Quad);
            grid.name = "FloorGrid";
            grid.transform.position = new Vector3(0, 0.01f, 0);
            grid.transform.localScale = new Vector3(14, 8, 1);
            grid.transform.rotation = Quaternion.Euler(90, 0, 0);
            var gridMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            gridMat.color = new Color(0.15f, 0.15f, 0.17f);
            gridMat.mainTextureScale = new Vector2(14, 8);
            grid.GetComponent<MeshRenderer>().material = gridMat;
        }

        private void CreateWalls()
        {
            float wallY = WallHeight * 0.5f;
            float wallX = RoomHalfWidth + WallThickness * 0.5f;
            float wallZ = RoomHalfDepth + WallThickness * 0.5f;
            float sideLength = RoomDepth + WallThickness * 2f;

            CreateWallBox("Wall_Left", new Vector3(-wallX, wallY, 0), new Vector3(WallThickness, WallHeight, sideLength));
            CreateWallBox("Wall_Right", new Vector3(wallX, wallY, 0), new Vector3(WallThickness, WallHeight, sideLength));
            CreateWallBox("Wall_Top", new Vector3(0, wallY, wallZ), new Vector3(RoomWidth, WallHeight, WallThickness));
            CreateWallBox("Wall_Bottom", new Vector3(0, wallY, -wallZ), new Vector3(RoomWidth, WallHeight, WallThickness));

            float baseboardY = 0.08f;
            float baseboardThickness = WallThickness + 0.05f;
            CreateWallBox("Baseboard_Left", new Vector3(-wallX, baseboardY, 0), new Vector3(baseboardThickness, 0.15f, sideLength + 0.1f));
            CreateWallBox("Baseboard_Right", new Vector3(wallX, baseboardY, 0), new Vector3(baseboardThickness, 0.15f, sideLength + 0.1f));
            CreateWallBox("Baseboard_Top", new Vector3(0, baseboardY, wallZ), new Vector3(RoomWidth + 0.1f, 0.15f, baseboardThickness));
            CreateWallBox("Baseboard_Bottom", new Vector3(0, baseboardY, -wallZ), new Vector3(RoomWidth + 0.1f, 0.15f, baseboardThickness));
        }

        private void CreateWallBox(string name, Vector3 pos, Vector3 scale)
        {
            var wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
            wall.name = name;
            wall.transform.position = pos;
            wall.transform.localScale = scale;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = name.StartsWith("Baseboard") ? new Color(0.15f, 0.15f, 0.17f) : new Color(0.27f, 0.26f, 0.25f);
            mat.SetFloat("_Smoothness", 0.2f);
            wall.GetComponent<MeshRenderer>().material = mat;

            // All walls (including Wall_Bottom) use the occlusion system: the wall stays
            // a solid Lit material but fades when it blocks the view of a character.
            if (!name.StartsWith("Baseboard"))
            {
                wall.AddComponent<OccludableObject>();
            }
        }

        private void RemoveExistingMesh(string name)
        {
            var go = GameObject.Find(name);
            if (go == null) return;
            var mr = go.GetComponent<MeshRenderer>();
            if (mr != null) Destroy(mr);
            var mf = go.GetComponent<MeshFilter>();
            if (mf != null) Destroy(mf);
        }

        private void CreateFurniture()
        {
            CreateBench();
            CreateCounter();
            CreateShelves();
            CreateRegister();
            CreateSeats();
            CreateDecorations();
        }

        private void CreateBench()
        {
            var parent = GameObject.Find("RepairBenchVisual");
            if (parent == null) return;

            CreateDetailedBench(parent);

            var deviceIcon = new GameObject("ActiveDeviceIcon");
            deviceIcon.transform.SetParent(parent.transform);
            deviceIcon.transform.localPosition = new Vector3(0, 0.45f, 0);

            // Attach the functional Building component so techs walk to this bench, not a duplicate.
            var building = parent.GetComponent<Buildings.Building>();
            if (building == null)
            {
                building = parent.AddComponent<Buildings.Building>();
            }
            building.SetBuildingId("bench_1");
            building.RefreshWorkbenchTier();

            // bench_1 starts at the Basique tier; its work surface color reflects the tier.
            var tier = ProgressionManager.Instance?.GetWorkbenchTier("bench_1");
            if (tier != null) ModelGenerator.ApplyBenchTierColor(parent, tier.tierColor);

            // Make ProductionSystem aware of this runtime-created bench. Its cached list
            // is captured in Start() and would otherwise miss this bench, leaving
            // technicians / UI watching a stale (wrong) bench.
            if (ProductionSystem.Instance != null)
                ProductionSystem.Instance.FindActiveBuildings();

            if (EmployeeManager.Instance != null)
                EmployeeManager.Instance.EnsureAllHiredEmployeesAssigned();

            var bridge = FindAnyObjectByType<WorkshopVisualBridge>();
            if (bridge != null)
                bridge.RegisterBench(building);

            var effects = FindAnyObjectByType<WorkshopEffects>();
            if (effects != null)
                effects.RegisterBench(building);
        }

        private void CreateCounter()
        {
            var parent = GameObject.Find("CounterDesk");
            if (parent == null) return;

            var counter = new GameObject("CounterModel");
            counter.transform.SetParent(parent.transform);
            counter.transform.localPosition = Vector3.zero;

            var woodMat = NewMat(new Color(0.55f, 0.4f, 0.27f), 0.5f);
            var darkWood = NewMat(new Color(0.38f, 0.28f, 0.18f), 0.3f);
            var metalMat = NewMat(new Color(0.6f, 0.6f, 0.65f), 0.7f);

            // Top
            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(counter.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.3f, 0.08f, 0.9f);
            top.GetComponent<MeshRenderer>().material = woodMat;

            // Front panel
            var front = GameObject.CreatePrimitive(PrimitiveType.Cube);
            front.transform.SetParent(counter.transform);
            front.transform.localPosition = new Vector3(0, 0.18f, 0.4f);
            front.transform.localScale = new Vector3(2.1f, 0.28f, 0.05f);
            front.GetComponent<MeshRenderer>().material = darkWood;

            // Side panels
            for (int s = -1; s <= 1; s += 2)
            {
                var side = GameObject.CreatePrimitive(PrimitiveType.Cube);
                side.transform.SetParent(counter.transform);
                side.transform.localPosition = new Vector3(s * 1.1f, 0.18f, 0);
                side.transform.localScale = new Vector3(0.06f, 0.28f, 0.8f);
                side.GetComponent<MeshRenderer>().material = darkWood;
            }

            // Back panel
            var back = GameObject.CreatePrimitive(PrimitiveType.Cube);
            back.transform.SetParent(counter.transform);
            back.transform.localPosition = new Vector3(0, 0.18f, -0.4f);
            back.transform.localScale = new Vector3(2.1f, 0.28f, 0.05f);
            back.GetComponent<MeshRenderer>().material = darkWood;

            // Shelf under counter
            var shelf = GameObject.CreatePrimitive(PrimitiveType.Cube);
            shelf.transform.SetParent(counter.transform);
            shelf.transform.localPosition = new Vector3(0, 0.12f, 0);
            shelf.transform.localScale = new Vector3(2.05f, 0.03f, 0.7f);
            shelf.GetComponent<MeshRenderer>().material = NewMat(new Color(0.5f, 0.35f, 0.22f), 0.4f);

            // Handle on front
            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(counter.transform);
            handle.transform.localPosition = new Vector3(0, 0.22f, 0.43f);
            handle.transform.localScale = new Vector3(0.25f, 0.01f, 0.25f);
            handle.GetComponent<MeshRenderer>().material = metalMat;
        }

        private void CreateShelves()
        {
            var parent = GameObject.Find("DeviceShelf");
            if (parent == null) return;

            parent.AddComponent<OccludableObject>();

            var shelf = new GameObject("ShelfModel");
            shelf.transform.SetParent(parent.transform);
            shelf.transform.localPosition = new Vector3(0, 0.3f, 0);

            var woodPlank = NewMat(new Color(0.42f, 0.33f, 0.2f), 0.4f);
            var woodSide = NewMat(new Color(0.35f, 0.28f, 0.18f), 0.3f);

            // Back panel
            var backPanel = GameObject.CreatePrimitive(PrimitiveType.Cube);
            backPanel.transform.SetParent(shelf.transform);
            backPanel.transform.localPosition = new Vector3(0, 0.25f, 0.2f);
            backPanel.transform.localScale = new Vector3(2.6f, 0.52f, 0.03f);
            backPanel.GetComponent<MeshRenderer>().material = NewMat(new Color(0.4f, 0.3f, 0.18f), 0.2f);

            // 3 shelves
            for (int i = 0; i < 3; i++)
            {
                var plank = GameObject.CreatePrimitive(PrimitiveType.Cube);
                plank.transform.SetParent(shelf.transform);
                plank.transform.localPosition = new Vector3(0, i * 0.25f, 0);
                plank.transform.localScale = new Vector3(2.6f, 0.04f, 0.35f);
                plank.GetComponent<MeshRenderer>().material = woodPlank;
            }

            // Side panels
            for (int s = -1; s <= 1; s += 2)
            {
                var side = GameObject.CreatePrimitive(PrimitiveType.Cube);
                side.transform.SetParent(shelf.transform);
                side.transform.localPosition = new Vector3(s * 1.3f, 0.25f, 0);
                side.transform.localScale = new Vector3(0.04f, 0.52f, 0.4f);
                side.GetComponent<MeshRenderer>().material = woodSide;
            }

            // Small items on shelves
            var shelfItems = new (Vector3 pos, float scale, Color color)[] {
                (new Vector3(-0.6f, 0.16f, 0), 0.08f, new Color(0.8f,0.2f,0.1f)),
                (new Vector3(0.2f, 0.16f, 0), 0.06f, new Color(0.1f,0.5f,0.8f)),
                (new Vector3(0.8f, 0.16f, 0), 0.07f, new Color(0.2f,0.7f,0.2f)),
                (new Vector3(-0.3f, 0.41f, 0), 0.09f, new Color(0.7f,0.5f,0.1f)),
                (new Vector3(0.5f, 0.41f, 0), 0.06f, new Color(0.3f,0.3f,0.3f)),
            };
            foreach (var item in shelfItems)
            {
                var cube = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                cube.transform.SetParent(shelf.transform);
                cube.transform.localPosition = item.pos;
                cube.transform.localScale = new Vector3(item.scale, item.scale*0.5f, item.scale);
                cube.GetComponent<MeshRenderer>().material = NewMat(item.color, 0.4f);
            }
        }

        private void CreateRegister()
        {
            var parent = GameObject.Find("CashRegister");
            if (parent == null) return;

            // Base unit
            var reg = GameObject.CreatePrimitive(PrimitiveType.Cube);
            reg.transform.SetParent(parent.transform);
            reg.transform.localPosition = new Vector3(0, 0.2f, 0);
            reg.transform.localScale = new Vector3(0.7f, 0.4f, 0.6f);
            reg.GetComponent<MeshRenderer>().material = NewMat(new Color(0.18f, 0.18f, 0.2f), 0.5f);

            // Screen
            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(parent.transform);
            screen.transform.localPosition = new Vector3(0, 0.4f, -0.25f);
            screen.transform.localScale = new Vector3(0.4f, 0.22f, 0.04f);
            screen.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.5f, 0.9f), 0.8f);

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
                    key.transform.SetParent(parent.transform);
                    key.transform.localPosition = new Vector3((c-1)*0.12f, 0.35f - r*0.07f, 0.28f);
                    key.transform.localScale = new Vector3(0.08f, 0.04f, 0.04f);
                    key.GetComponent<MeshRenderer>().material = NewMat(btnColors[r*3+c], 0.3f);
                }
            }

            // Cash drawer slot
            var slot = GameObject.CreatePrimitive(PrimitiveType.Cube);
            slot.transform.SetParent(parent.transform);
            slot.transform.localPosition = new Vector3(0, 0.25f, 0.3f);
            slot.transform.localScale = new Vector3(0.5f, 0.02f, 0.02f);
            slot.GetComponent<MeshRenderer>().material = NewMat(new Color(0.05f, 0.05f, 0.06f), 0.8f);
        }

        private void CreateSeats()
        {
            for (int i = 1; i <= 3; i++)
            {
                var go = GameObject.Find($"Seat_{i}");
                if (go == null) continue;
                var seat = ModelGenerator.CreateChair(0.5f);
                seat.transform.SetParent(go.transform);
                seat.transform.localPosition = Vector3.zero;
                seat.transform.localScale = Vector3.one;
            }
        }

        private void CreateDecorations()
        {
            for (int i = 1; i <= 2; i++)
            {
                var go = GameObject.Find($"Plant_{i}");
                if (go == null) continue;
                var plant = ModelGenerator.CreatePlant(i == 1 ? 1.2f : 0.8f);
                plant.transform.SetParent(go.transform);
                plant.transform.localPosition = Vector3.zero;
            }
        }
    }
}

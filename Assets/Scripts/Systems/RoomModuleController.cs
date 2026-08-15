using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class RoomModuleController : MonoBehaviour
    {
        public static RoomModuleController Instance { get; private set; }

        public static bool AddOnlyBake;

        private const float DoorWidth = 2.2f;
        private const float WallThickness = 0.3f;
        private const float WallHeight = 3f;
        private const float BaseboardHeight = 0.15f;
        private const float BaseboardThickness = 0.35f;
        private const float WallTrimHeight = 0.12f;
        private const float CorridorWidth = 3f;
        private const string RoomsRootName = "ShopRooms";
        private const string WallsGroupName = "Walls";

        public static readonly Color UnifiedWallColor = new Color(0.52f, 0.58f, 0.64f, 1f);
        public static readonly Color UnifiedBaseboardColor = new Color(0.07f, 0.1f, 0.13f, 1f);
        public static readonly Color WallTrimColor = new Color(0.72f, 0.78f, 0.83f, 1f);
        public static readonly Color AsphaltColor = new Color(0.18f, 0.2f, 0.22f, 1f);

        private readonly Dictionary<string, Transform> roomRoots = new Dictionary<string, Transform>();
        private readonly Dictionary<string, Transform> workbenchSlotPoints = new Dictionary<string, Transform>();
        private readonly Dictionary<string, Transform> workbenchWorkPoints = new Dictionary<string, Transform>();
        private readonly Dictionary<Renderer, Material> generatedMaterials = new Dictionary<Renderer, Material>();
        private ProgressionManager progression;
        private List<RoomDefinition> roomDefinitions = new List<RoomDefinition>();
        private List<WorkbenchSlotDef> workbenchSlots = new List<WorkbenchSlotDef>();
        private bool initialized;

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
            UnsubscribeProgression();
            ReleaseAllGeneratedMaterials();
            if (Instance == this)
                Instance = null;
        }

        private void UnsubscribeProgression()
        {
            if (progression == null) return;
            progression.OnRoomsChanged -= ApplyRooms;
            progression.OnRoomProgressChanged -= ApplyRoomBuilds;
            progression.OnShopLevelChanged -= OnShopLevelChanged;
        }

        public void Initialize()
        {
            if (initialized) return;
            initialized = true;
            progression = ProgressionManager.Instance;
            if (progression != null)
            {
                progression.OnRoomsChanged += ApplyRooms;
                progression.OnRoomProgressChanged += ApplyRoomBuilds;
                progression.OnShopLevelChanged += OnShopLevelChanged;
            }
            ApplyRooms();
        }

        private void Start()
        {
            Initialize();
        }

        private void OnShopLevelChanged(int levelIndex)
        {
            ApplyRooms();
        }

        private void ApplyRooms()
        {
            if (progression == null)
                progression = ProgressionManager.Instance;
            if (progression?.content?.rooms == null) return;

            var rooms = progression.content.rooms;
            roomDefinitions = rooms;
            workbenchSlots = progression.content.workbenchSlots ?? new List<WorkbenchSlotDef>();
            RemoveLegacyWorkbenchPoints();
            DestroyLegacyUnprefixedWalls();
            foreach (var slotId in workbenchWorkPoints.Keys)
                WorkshopLayout.Instance?.RegisterWorkbenchWorkPoint(slotId, null);
            workbenchSlotPoints.Clear();
            workbenchWorkPoints.Clear();
            var activeIds = new HashSet<string>();
            foreach (var definition in rooms)
            {
                if (definition == null || string.IsNullOrEmpty(definition.id)) continue;
                bool unlocked = progression.IsRoomUnlocked(definition.id);
                if (definition.id == "main_workshop") unlocked = true;
                activeIds.Add(definition.id);

                var root = EnsureRoomRoot(definition);
                root.gameObject.SetActive(true);
                var module = root.GetComponent<RoomModule>();
                if (module == null)
                {
                    module = root.gameObject.AddComponent<RoomModule>();
                    module.MarkRuntimeGenerated();
                }
                module.Configure(definition.id, definition.theme, definition.size, definition.unlockShopLevel, unlocked);

                if (module.IsSceneAuthoritative)
                {
                    RemoveRoomPreview(root);
                    CleanupSceneGeometryDuplicates(module);
                    ApplySceneRoomReferences(module, definition);
                }
                else if (definition.id == "main_workshop")
                {
                    BindMainRoom(root);
                    EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                    EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                }
                else if (unlocked)
                {
                    RemoveRoomPreview(root);
                    EnsureRoomGeometry(root, definition);
                }
                else
                {
                    SetRoomBuildContentActive(root, false);
                    EnsureRoomPreview(root, definition);
                }

                EnsureRoomInteractionSurface(root, definition);
                EnsureWorkbenchSlotPoints(root, definition);
                EnsureConstructionSlots(root, definition);
                EnsureFallbackRoomPoints(root, definition);
                if (unlocked)
                    ApplyRoomBuilds(definition.id);
            }

            var staleIds = new List<string>();
            foreach (var pair in roomRoots)
            {
                if (!activeIds.Contains(pair.Key) && pair.Value != null)
                    staleIds.Add(pair.Key);
            }
            foreach (var id in staleIds)
            {
                if (roomRoots.TryGetValue(id, out var root) && root != null)
                    DestroyGeneratedObject(root.gameObject);
                roomRoots.Remove(id);
            }

            BindPersistentWorkbenchVisuals();
            EnsureCorridor();
            RefreshMainBoundaryVisibility();
            ApplyUnifiedWallColor();
            IsometricSetup.Instance?.RefreshCameraForRooms();
        }

        private void SetRoomBuildContentActive(Transform root, bool active)
        {
            if (root == null) return;
            var geometry = root.Find("RoomGeometry");
            if (geometry != null) geometry.gameObject.SetActive(active);
            var prefab = root.Find("RoomPrefab");
            if (prefab != null) prefab.gameObject.SetActive(active);
            var contents = root.Find("RoomContents");
            if (contents != null) contents.gameObject.SetActive(active);
            var outdoorGeometry = root.Find("OutdoorGeometry");
            if (outdoorGeometry != null) outdoorGeometry.gameObject.SetActive(active);
        }

        private void ApplySceneRoomReferences(RoomModule module, RoomDefinition definition)
        {
            if (module == null || definition == null) return;
            var layout = WorkshopLayout.Instance;
            if (layout == null || definition.id != "main_workshop") return;

            if (module.Entrance != null) layout.entrancePoint = module.Entrance;
            if (module.Exit != null)
            {
                layout.exitPoint = module.Exit;
                layout.clientExitPoint = module.Exit;
            }
        }

        private void CleanupSceneGeometryDuplicates(RoomModule module)
        {
            if (module == null) return;

            var geometry = module.transform.Find("RoomGeometry");
            if (geometry != null)
            {
                KeepFirstChildNamed(geometry, "Walls");
                KeepFirstChildNamed(geometry, "ThemeDecor");
            }

            if (module.RoomId != "main_workshop") return;
            KeepFirstChildNamed(module.transform, "Wall_Right");
            KeepFirstChildNamed(module.transform, "Wall_Top");
        }

        private void KeepFirstChildNamed(Transform parent, string childName)
        {
            if (parent == null || string.IsNullOrEmpty(childName)) return;

            Transform kept = null;
            Transform inactiveCandidate = null;
            var duplicates = new List<GameObject>();
            for (int i = 0; i < parent.childCount; i++)
            {
                var child = parent.GetChild(i);
                if (child == null || child.name != childName) continue;
                if (child.gameObject.activeSelf && kept == null)
                {
                    kept = child;
                    continue;
                }
                if (inactiveCandidate == null)
                {
                    inactiveCandidate = child;
                    continue;
                }
                duplicates.Add(child.gameObject);
            }

            if (kept == null)
            {
                kept = inactiveCandidate;
                inactiveCandidate = null;
            }

            if (inactiveCandidate != null)
                duplicates.Add(inactiveCandidate.gameObject);

            foreach (var duplicate in duplicates)
                DestroyGeneratedObject(duplicate);
        }

        private void DestroyGeneratedObject(GameObject target)
        {
            if (target == null) return;
            ReleaseGeneratedMaterialsUnder(target.transform);
            DestroyForCurrentMode(target);
        }

        private void ReleaseGeneratedMaterialsUnder(Transform root)
        {
            if (root == null) return;
            var materials = new HashSet<Material>();
            foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
            {
                if (renderer == null || !generatedMaterials.TryGetValue(renderer, out var material)) continue;
                generatedMaterials.Remove(renderer);
                if (material != null) materials.Add(material);
            }

            foreach (var material in materials)
                DestroyForCurrentMode(material);
        }

        private void ReleaseAllGeneratedMaterials()
        {
            var materials = new HashSet<Material>(generatedMaterials.Values);
            generatedMaterials.Clear();
            foreach (var material in materials)
                DestroyForCurrentMode(material);
        }

        private static void DestroyForCurrentMode(Object target)
        {
            if (target == null) return;
            if (Application.isPlaying)
                Object.Destroy(target);
            else
                Object.DestroyImmediate(target);
        }

        private void RemoveRoomPreview(Transform root)
        {
            var preview = root != null ? root.Find("RoomPreview") : null;
            if (preview != null)
                DestroyGeneratedObject(preview.gameObject);
        }

        private void EnsureRoomInteractionSurface(Transform root, RoomDefinition definition)
        {
            if (root == null || definition == null) return;
            var anchor = root.GetComponent<RoomInteractionAnchor>();
            if (anchor == null) anchor = root.gameObject.AddComponent<RoomInteractionAnchor>();
            anchor.SetRoomId(definition.id);

            var module = root.GetComponent<RoomModule>();
            module?.ResolveSceneReferences();
            if (module != null && module.InteractionZone != null)
            {
                if (string.Equals(module.InteractionZone.name, "RoomInteractionSurface", System.StringComparison.OrdinalIgnoreCase))
                    module.InteractionZone.gameObject.name = "InteractionZone";
                return;
            }

            var surface = root.Find("InteractionZone");
            if (surface == null)
                surface = root.Find("RoomInteractionSurface");
            if (surface == null)
            {
                var surfaceObject = new GameObject("InteractionZone");
                surfaceObject.transform.SetParent(root, false);
                surface = surfaceObject.transform;
                var createdSurfaceCollider = surfaceObject.AddComponent<BoxCollider>();
                createdSurfaceCollider.isTrigger = true;
            }
            else if (string.Equals(surface.name, "RoomInteractionSurface", System.StringComparison.OrdinalIgnoreCase))
            {
                surface.name = "InteractionZone";
            }
            surface.localPosition = new Vector3(0f, 0.12f, 0f);
            surface.localRotation = Quaternion.identity;
            surface.localScale = Vector3.one;
            var surfaceCollider = surface.GetComponent<BoxCollider>();
            if (surfaceCollider == null)
                surfaceCollider = surface.gameObject.AddComponent<BoxCollider>();
            surfaceCollider.isTrigger = true;
            surfaceCollider.center = Vector3.zero;
            surfaceCollider.size = new Vector3(definition.size.x, 0.2f, definition.size.z);
            module.ResolveSceneReferences();
        }

        private void EnsureRoomPreview(Transform root, RoomDefinition definition)
        {
            if (root == null || definition == null) return;
            var preview = root.Find("RoomPreview");
            if (preview == null)
            {
                var previewObject = new GameObject("RoomPreview");
                previewObject.transform.SetParent(root, false);
                preview = previewObject.transform;
                CreatePreviewPiece(preview, "PreviewFloor", new Vector3(0f, 0.01f, 0f), new Vector3(definition.size.x, 0.04f, definition.size.z), definition.accentColor);
                float halfWidth = definition.size.x * 0.5f;
                float halfDepth = definition.size.z * 0.5f;
                CreatePreviewPiece(preview, "PreviewNorth", new Vector3(0f, 0.04f, halfDepth), new Vector3(definition.size.x, 0.08f, 0.08f), definition.accentColor);
                CreatePreviewPiece(preview, "PreviewSouth", new Vector3(0f, 0.04f, -halfDepth), new Vector3(definition.size.x, 0.08f, 0.08f), definition.accentColor);
                CreatePreviewPiece(preview, "PreviewEast", new Vector3(halfWidth, 0.04f, 0f), new Vector3(0.08f, 0.08f, definition.size.z), definition.accentColor);
                CreatePreviewPiece(preview, "PreviewWest", new Vector3(-halfWidth, 0.04f, 0f), new Vector3(0.08f, 0.08f, definition.size.z), definition.accentColor);
            }
            preview.gameObject.SetActive(true);
        }

        private void CreatePreviewPiece(Transform parent, string name, Vector3 position, Vector3 scale, Color color)
        {
            var piece = GameObject.CreatePrimitive(PrimitiveType.Cube);
            piece.name = name;
            piece.transform.SetParent(parent, false);
            piece.transform.localPosition = position;
            piece.transform.localScale = scale;
            SetMaterial(piece.GetComponent<Renderer>(), color, 0.45f);
            var collider = piece.GetComponent<Collider>();
            if (collider != null) collider.enabled = false;
        }

        public void ApplyRoomBuilds(string roomId)
        {
            var room = roomDefinitions.Find(candidate => candidate != null && candidate.id == roomId);
            if (room == null || progression == null || !progression.IsRoomUnlocked(roomId)) return;
            if (!roomRoots.TryGetValue(roomId, out var root) || root == null) return;

            var contents = root.Find("RoomContents");
            if (contents == null)
            {
                var contentsObject = new GameObject("RoomContents");
                contentsObject.transform.SetParent(root, false);
                contents = contentsObject.transform;
            }
            contents.gameObject.SetActive(true);

            foreach (var item in room.constructionItems)
            {
                if (item == null || !progression.IsRoomBuildItemPurchased(roomId, item.id)) continue;
                string objectName = $"RoomBuild_{roomId}_{item.id}";
                if (roomId == "main_workshop" && item.id == "workbench")
                {
                    var legacyDuplicate = FindDescendant(root, objectName);
                    if (legacyDuplicate != null)
                        DestroyGeneratedObject(legacyDuplicate.gameObject);
                    continue;
                }
                if (FindDescendant(root, objectName) != null) continue;
                CreateRoomBuildVisual(root, contents, objectName, item);
            }
        }

        private void CreateRoomBuildVisual(Transform roomRoot, Transform contents, string name, RoomBuildItemDef item)
        {
            var module = roomRoot != null ? roomRoot.GetComponent<RoomModule>() : null;
            module?.ResolveSceneReferences();
            Transform constructionSlot = null;
            if (module != null)
                module.TryGetConstructionSlot(item.id, out constructionSlot);

            var root = new GameObject(name);
            root.transform.SetParent(constructionSlot != null ? constructionSlot : contents, false);
            if (constructionSlot != null)
            {
                root.transform.localPosition = Vector3.zero;
                root.transform.localRotation = Quaternion.identity;
                root.transform.localScale = item.localScale;
            }
            else
            {
                root.transform.localPosition = item.localPosition;
                root.transform.localRotation = Quaternion.identity;
                root.transform.localScale = item.localScale;
            }
            string type = (item.visualPrefabType ?? string.Empty).ToLowerInvariant();
            GameObject model;
            if (type.Contains("bench")) model = ModelGenerator.CreateDetailedBench(root);
            else if (type.Contains("chair")) model = ModelGenerator.CreateChair(1f);
            else if (type.Contains("plant")) model = ModelGenerator.CreatePlant(0.8f);
            else if (type.Contains("monitor")) model = ModelGenerator.CreateMonitor();
            else if (type.Contains("box")) model = ModelGenerator.CreateBox();
            else if (type.Contains("shelf") || type.Contains("cabinet")) model = CreateRoomCabinet(item.color);
            else if (type.Contains("light")) model = CreateRoomLight(item.color);
            else model = CreateRoomFurniture(item.color);
            model.transform.SetParent(root.transform, false);
            model.transform.localPosition = Vector3.zero;
            model.transform.localRotation = Quaternion.identity;
            model.transform.localScale = Vector3.one;
            DisableChildColliders(model);
        }

        private GameObject CreateRoomFurniture(Color color)
        {
            var root = new GameObject("FurnitureModel");
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(root.transform, false);
            cube.transform.localPosition = new Vector3(0f, 0.35f, 0f);
            cube.transform.localScale = new Vector3(1.4f, 0.7f, 0.8f);
            SetMaterial(cube.GetComponent<Renderer>(), color, 0.35f);
            DisableChildColliders(root);
            return root;
        }

        private GameObject CreateRoomCabinet(Color color)
        {
            var root = CreateRoomFurniture(color);
            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(root.transform, false);
            top.transform.localPosition = new Vector3(0f, 0.75f, 0f);
            top.transform.localScale = new Vector3(1.5f, 0.08f, 0.88f);
            SetMaterial(top.GetComponent<Renderer>(), WallTrimColor, 0.4f);
            DisableChildColliders(root);
            return root;
        }

        private GameObject CreateRoomLight(Color color)
        {
            var root = new GameObject("LightModel");
            var light = root.AddComponent<Light>();
            light.type = LightType.Point;
            light.range = 4f;
            light.intensity = 1.2f;
            light.color = color;
            var bulb = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            bulb.transform.SetParent(root.transform, false);
            bulb.transform.localScale = Vector3.one * 0.12f;
            SetMaterial(bulb.GetComponent<Renderer>(), color, 0.8f);
            DisableChildColliders(root);
            return root;
        }

        private static void DisableChildColliders(GameObject root)
        {
            foreach (var collider in root.GetComponentsInChildren<Collider>(true))
                collider.enabled = false;
        }

        private Transform EnsureRoomRoot(RoomDefinition definition)
        {
            if (roomRoots.TryGetValue(definition.id, out var cached) && cached != null)
            {
                var cachedModule = cached.GetComponent<RoomModule>();
                if (cachedModule == null || !cachedModule.IsSceneAuthoritative)
                {
                    cached.localPosition = definition.position;
                    cached.localRotation = Quaternion.identity;
                    cached.localScale = Vector3.one;
                }
                return cached;
            }

            foreach (var sceneModule in FindObjectsByType<RoomModule>(FindObjectsInactive.Include))
            {
                if (sceneModule == null || !sceneModule.IsSceneAuthoritative) continue;
                if (sceneModule.RoomId == definition.id || sceneModule.name == $"Room_{definition.id}")
                {
                    roomRoots[definition.id] = sceneModule.transform;
                    return sceneModule.transform;
                }
            }

            var roomsRoot = transform.Find(RoomsRootName);
            if (roomsRoot == null)
            {
                var rootObject = new GameObject(RoomsRootName);
                roomsRoot = rootObject.transform;
                roomsRoot.SetParent(transform, false);
            }

            var existing = roomsRoot.Find($"Room_{definition.id}");
            Transform roomRoot;
            if (existing != null)
            {
                roomRoot = existing;
            }
            else
            {
                var roomObject = new GameObject($"Room_{definition.id}");
                roomObject.transform.SetParent(roomsRoot, false);
                roomRoot = roomObject.transform;
                var runtimeModule = roomRoot.gameObject.AddComponent<RoomModule>();
                runtimeModule.MarkRuntimeGenerated();
            }

            var module = roomRoot.GetComponent<RoomModule>();
            if (module == null)
            {
                module = roomRoot.gameObject.AddComponent<RoomModule>();
                module.MarkRuntimeGenerated();
            }
            if (!module.IsSceneAuthoritative)
            {
                roomRoot.localPosition = definition.position;
                roomRoot.localRotation = Quaternion.identity;
                roomRoot.localScale = Vector3.one;
            }
            roomRoots[definition.id] = roomRoot;
            return roomRoot;
        }

        private void BindMainRoom(Transform root)
        {
            string[] roomNames = { "Floor3D", "FloorGrid" };
            foreach (var name in roomNames)
            {
                var objectToBind = GameObject.Find(name);
                if (objectToBind == null || objectToBind.transform.IsChildOf(root)) continue;
                objectToBind.transform.SetParent(root, true);
            }

            var wallsRoot = GetOrCreateWallsRoot();
            if (wallsRoot == null) return;
            string[] wallNames =
            {
                "Wall_Left", "Wall_Right", "Wall_Top", "Wall_Bottom",
                "Baseboard_Left", "Baseboard_Right", "Baseboard_Top", "Baseboard_Bottom"
            };
            foreach (var name in wallNames)
            {
                var wall = IsometricSetup.FindByNameIncludingInactive(name);
                if (wall == null || wall.transform.IsChildOf(wallsRoot)) continue;
                wall.transform.SetParent(wallsRoot, true);
            }
        }

        private void EnsureRoomGeometry(Transform root, RoomDefinition definition)
        {
            if (definition.isExteriorModule)
            {
                EnsureExteriorModuleGeometry(root, definition);
                EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                return;
            }

            if (definition.prefab != null)
            {
                if (root.Find("RoomPrefab") == null)
                {
                    var prefabInstance = Instantiate(definition.prefab, root);
                    prefabInstance.name = "RoomPrefab";
                    prefabInstance.transform.localPosition = Vector3.zero;
                    prefabInstance.transform.localRotation = Quaternion.identity;
                    prefabInstance.transform.localScale = Vector3.one;
                }
                root.Find("RoomPrefab")?.gameObject.SetActive(true);
                EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                return;
            }

            var geometry = root.Find("RoomGeometry");
            if (geometry == null)
            {
                var geometryObject = new GameObject("RoomGeometry");
                geometryObject.transform.SetParent(root, false);
                geometry = geometryObject.transform;
            }

            geometry.gameObject.SetActive(true);
            if (!AddOnlyBake)
                DestroyAllChildrenNamed(geometry, "Walls");

            CreateFloor(geometry, definition);
            CreateWalls(GetOrCreateWallsRoot(), definition);
            CreateThemeDecor(geometry, definition);
            EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
            EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
        }

        private void EnsureExteriorModuleGeometry(Transform root, RoomDefinition definition)
        {
            var geometry = root.Find("OutdoorGeometry");
            if (geometry != null)
            {
                geometry.gameObject.SetActive(true);
                return;
            }

            var geometryObject = new GameObject("OutdoorGeometry");
            geometryObject.transform.SetParent(root, false);
            geometry = geometryObject.transform;

            CreateProp(geometry, "OutdoorSurface", new Vector3(0f, -0.05f, 0f),
                new Vector3(definition.size.x, 0.1f, definition.size.z), definition.floorColor);

            if (definition.id == "parking_part_1" || definition.id == "parking_part_2")
            {
                PlaceRoadPackTile(geometry, "Parkinglot Center 1", "ParkingTile_A", new Vector3(-3.75f, 0.01f, 0f));
                PlaceRoadPackTile(geometry, "Parkinglot Center 2", "ParkingTile_B", new Vector3(3.75f, 0.01f, 0f));
                CreateProp(geometry, "ParkingLine_A", new Vector3(-6.6f, 0.025f, 0f),
                    new Vector3(0.06f, 0.025f, 7.5f), Color.white);
                CreateProp(geometry, "ParkingLine_B", new Vector3(-3.3f, 0.025f, 0f),
                    new Vector3(0.06f, 0.025f, 7.5f), Color.white);
                CreateProp(geometry, "ParkingLine_C", new Vector3(0f, 0.025f, 0f),
                    new Vector3(0.06f, 0.025f, 7.5f), Color.white);
                CreateProp(geometry, "ParkingLine_D", new Vector3(3.3f, 0.025f, 0f),
                    new Vector3(0.06f, 0.025f, 7.5f), Color.white);
                CreateProp(geometry, "ParkingLine_E", new Vector3(6.6f, 0.025f, 0f),
                    new Vector3(0.06f, 0.025f, 7.5f), Color.white);
                CreateProp(geometry, "ParkingSignPost", new Vector3(-5f, 0.55f, 2.8f),
                    new Vector3(0.08f, 1.1f, 0.08f), new Color(0.18f, 0.2f, 0.22f));
                CreateProp(geometry, "ParkingSign", new Vector3(-5f, 1.15f, 2.8f),
                    new Vector3(0.65f, 0.42f, 0.08f), definition.accentColor);
                return;
            }

            PlaceRoadPackTile(geometry, "Road Straight 1", "DeliveryRoad_A", new Vector3(-1.25f, 0.01f, 0f), 90f);
            PlaceRoadPackTile(geometry, "Road Straight 1", "DeliveryRoad_B", new Vector3(1.25f, 0.01f, 0f), 90f);
            CreateProp(geometry, "DeliveryDock", new Vector3(0f, 0.14f, 2.5f),
                new Vector3(12.5f, 0.28f, 0.8f), new Color(0.25f, 0.28f, 0.32f));
            CreateProp(geometry, "DeliveryStripe_Left", new Vector3(-6.2f, 0.02f, -0.4f),
                new Vector3(0.1f, 0.03f, 5.5f), definition.accentColor);
            CreateProp(geometry, "DeliveryStripe_Right", new Vector3(6.2f, 0.02f, -0.4f),
                new Vector3(0.1f, 0.03f, 5.5f), definition.accentColor);
            CreateProp(geometry, "DeliveryStripe_Back", new Vector3(0f, 0.02f, -3.2f),
                new Vector3(12.4f, 0.03f, 0.1f), definition.accentColor);
            CreateProp(geometry, "DeliverySignPost", new Vector3(5.5f, 0.65f, 2f),
                new Vector3(0.08f, 1.3f, 0.08f), new Color(0.18f, 0.2f, 0.22f));
            CreateProp(geometry, "DeliverySign", new Vector3(5.5f, 1.35f, 2f),
                new Vector3(1.5f, 0.55f, 0.08f), definition.accentColor);
        }

        private GameObject PlaceRoadPackTile(Transform parent, string resourceName, string instanceName, Vector3 center, float yawDegrees = 0f)
        {
            var prefab = Resources.Load<GameObject>("Prefabs/Exterior/" + resourceName);
            if (prefab == null)
            {
                Debug.LogWarning($"[Dbg][Room] Tuile introuvable dans Resources : {resourceName}");
                return null;
            }

            var pivot = new GameObject(instanceName);
            pivot.transform.SetParent(parent, false);
            pivot.transform.localPosition = center;
            pivot.transform.localRotation = Quaternion.Euler(0f, yawDegrees, 0f);

            var tile = Instantiate(prefab, pivot.transform);
            tile.name = "Tile";

            var meshFilter = tile.GetComponentInChildren<MeshFilter>();
            if (meshFilter != null && meshFilter.sharedMesh != null)
            {
                var meshCenter = meshFilter.sharedMesh.bounds.center;
                var localCenter = meshFilter.transform.localPosition +
                    Vector3.Scale(meshCenter, meshFilter.transform.localScale);
                tile.transform.localPosition = new Vector3(-localCenter.x, 0f, -localCenter.z);
            }

            foreach (var collider in tile.GetComponentsInChildren<Collider>())
                collider.enabled = false;

            var tileRenderer = tile.GetComponentInChildren<Renderer>();
            if (tileRenderer != null)
                SetMaterial(tileRenderer, AsphaltColor, 0.15f);

            return pivot;
        }

        private void CreateFloor(Transform parent, RoomDefinition definition)
        {
            var floor = parent.Find("Floor");
            if (floor == null)
            {
                var floorObject = GameObject.CreatePrimitive(PrimitiveType.Cube);
                floorObject.name = "Floor";
                floorObject.transform.SetParent(parent, false);
                floor = floorObject.transform;
            }
            floor.localPosition = new Vector3(0f, -0.05f, 0f);
            floor.localRotation = Quaternion.identity;
            floor.localScale = new Vector3(definition.size.x, 0.1f, definition.size.z);
            SetMaterial(floor.GetComponent<Renderer>(), definition.floorColor, 0.25f);
        }

        private void CreateWalls(Transform parent, RoomDefinition definition)
        {
            float halfWidth = definition.size.x * 0.5f;
            float halfDepth = definition.size.z * 0.5f;
            Vector3 origin = definition.position;
            string prefix = definition.id + "_";
            bool leftOpen = HasUnlockedNeighbour(definition, Vector3.left) || HasCorridorOpening(definition, Vector3.left);
            bool rightOpen = HasUnlockedNeighbour(definition, Vector3.right) || HasCorridorOpening(definition, Vector3.right);
            bool bottomOpen = HasUnlockedNeighbour(definition, Vector3.back);
            bool topOpen = HasUnlockedNeighbour(definition, Vector3.forward);

            if (!AddOnlyBake)
                DestroyRoomWalls(parent, prefix);

            // Murs latéraux : ne débordent que vers un bord libre. Vers une pièce voisine,
            // le mur s'arrête à la limite (pas de chevauchement = pas de double mur).
            float bottomExtent = bottomOpen ? 0f : WallThickness;
            float topExtent = topOpen ? 0f : WallThickness;
            float sideLength = definition.size.z + bottomExtent + topExtent;
            float sideCenterOffset = (topExtent - bottomExtent) * 0.5f;

            CreateWall(parent, prefix + "LeftWall", origin + new Vector3(-halfWidth - WallThickness * 0.5f, WallHeight * 0.5f, sideCenterOffset), new Vector3(WallThickness, WallHeight, sideLength), leftOpen, true);
            CreateWall(parent, prefix + "RightWall", origin + new Vector3(halfWidth + WallThickness * 0.5f, WallHeight * 0.5f, sideCenterOffset), new Vector3(WallThickness, WallHeight, sideLength), rightOpen, true);
            CreateBaseboard(parent, prefix + "LeftBaseboard", origin + new Vector3(-halfWidth - WallThickness * 0.5f, BaseboardHeight * 0.5f, sideCenterOffset), new Vector3(BaseboardThickness, BaseboardHeight, sideLength), leftOpen, true);
            CreateBaseboard(parent, prefix + "RightBaseboard", origin + new Vector3(halfWidth + WallThickness * 0.5f, BaseboardHeight * 0.5f, sideCenterOffset), new Vector3(BaseboardThickness, BaseboardHeight, sideLength), rightOpen, true);

            // Mur bas : toujours créé (porte si une pièce est en dessous).
            CreateWall(parent, prefix + "BottomWall", origin + new Vector3(0f, WallHeight * 0.5f, -halfDepth - WallThickness * 0.5f), new Vector3(definition.size.x, WallHeight, WallThickness), bottomOpen, false);
            CreateBaseboard(parent, prefix + "BottomBaseboard", origin + new Vector3(0f, BaseboardHeight * 0.5f, -halfDepth - WallThickness * 0.5f), new Vector3(definition.size.x, BaseboardHeight, BaseboardThickness), bottomOpen, false);

            // Mur haut : partagé avec la pièce au-dessus. On ne le crée que s'il n'y a pas
            // de voisin au-dessus (sinon le BottomWall du voisin sert de mur commun, sans double mur).
            if (!topOpen)
            {
                CreateWall(parent, prefix + "TopWall", origin + new Vector3(0f, WallHeight * 0.5f, halfDepth + WallThickness * 0.5f), new Vector3(definition.size.x, WallHeight, WallThickness), false, false);
                CreateBaseboard(parent, prefix + "TopBaseboard", origin + new Vector3(0f, BaseboardHeight * 0.5f, halfDepth + WallThickness * 0.5f), new Vector3(definition.size.x, BaseboardHeight, BaseboardThickness), false, false);
            }
        }

        private void DestroyRoomWalls(Transform parent, string prefix)
        {
            if (parent == null || string.IsNullOrEmpty(prefix)) return;
            var targets = new List<GameObject>();
            for (int i = 0; i < parent.childCount; i++)
            {
                var child = parent.GetChild(i);
                if (child != null && child.name.StartsWith(prefix))
                    targets.Add(child.gameObject);
            }
            foreach (var target in targets)
                DestroyGeneratedObject(target);
        }

        private void CreateWall(Transform parent, string name, Vector3 center, Vector3 fullScale, bool opening, bool vertical)
        {
            if (!opening)
            {
                // Réconciliation ciblée : si l'ancien mur était une porte (_A/_B), on
                // retire les segments et on crée le mur plein — sans reset complet.
                DestroyWallSegmentAndTrim(parent, name + "_A");
                DestroyWallSegmentAndTrim(parent, name + "_B");
                CreateWallSegment(parent, name, center, fullScale);
                return;
            }

            // Inverse : un ancien mur plein devient une porte.
            DestroyWallSegmentAndTrim(parent, name);

            float length = vertical ? fullScale.z : fullScale.x;
            float segmentLength = Mathf.Max(0.1f, (length - DoorWidth) * 0.5f);
            float offset = (DoorWidth + segmentLength) * 0.5f;
            Vector3 first = center;
            Vector3 second = center;
            Vector3 segmentScale;
            if (vertical)
            {
                first.z -= offset;
                second.z += offset;
                segmentScale = new Vector3(fullScale.x, fullScale.y, segmentLength);
            }
            else
            {
                first.x -= offset;
                second.x += offset;
                segmentScale = new Vector3(segmentLength, fullScale.y, fullScale.z);
            }
            CreateWallSegment(parent, name + "_A", first, segmentScale);
            CreateWallSegment(parent, name + "_B", second, segmentScale);
        }

        private void CreateWallSegment(Transform parent, string name, Vector3 position, Vector3 scale)
        {
            if (parent.Find(name) != null) return;

            var wallObject = GameObject.CreatePrimitive(PrimitiveType.Cube);
            wallObject.name = name;
            wallObject.transform.SetParent(parent, false);
            wallObject.transform.localPosition = position;
            wallObject.transform.localScale = scale;
            SetMaterial(wallObject.GetComponent<Renderer>(), UnifiedWallColor, 0.28f);
            if (wallObject.GetComponent<OccludableObject>() == null)
                wallObject.AddComponent<OccludableObject>();

            var trim = GameObject.CreatePrimitive(PrimitiveType.Cube);
            trim.name = name + "_Trim";
            trim.transform.SetParent(parent, false);
            trim.transform.localPosition = position + Vector3.up * (scale.y * 0.5f - WallTrimHeight * 0.5f);
            trim.transform.localScale = new Vector3(scale.x + 0.02f, WallTrimHeight, scale.z + 0.02f);
            SetMaterial(trim.GetComponent<Renderer>(), WallTrimColor, 0.42f);
            var trimCollider = trim.GetComponent<Collider>();
            if (trimCollider != null)
                trimCollider.enabled = false;
        }

        private void CreateBaseboard(Transform parent, string name, Vector3 center, Vector3 fullScale, bool opening, bool vertical)
        {
            if (!opening)
            {
                DestroyWallSegmentAndTrim(parent, name + "_A");
                DestroyWallSegmentAndTrim(parent, name + "_B");
                CreateBaseboardSegment(parent, name, center, fullScale);
                return;
            }

            DestroyWallSegmentAndTrim(parent, name);

            float length = vertical ? fullScale.z : fullScale.x;
            float segmentLength = Mathf.Max(0.1f, (length - DoorWidth) * 0.5f);
            float offset = (DoorWidth + segmentLength) * 0.5f;
            Vector3 first = center;
            Vector3 second = center;
            Vector3 segmentScale;
            if (vertical)
            {
                first.z -= offset;
                second.z += offset;
                segmentScale = new Vector3(fullScale.x, fullScale.y, segmentLength);
            }
            else
            {
                first.x -= offset;
                second.x += offset;
                segmentScale = new Vector3(segmentLength, fullScale.y, fullScale.z);
            }
            CreateBaseboardSegment(parent, name + "_A", first, segmentScale);
            CreateBaseboardSegment(parent, name + "_B", second, segmentScale);
        }

        private void CreateBaseboardSegment(Transform parent, string name, Vector3 position, Vector3 scale)
        {
            if (parent.Find(name) != null) return;

            var baseboard = GameObject.CreatePrimitive(PrimitiveType.Cube);
            baseboard.name = name;
            baseboard.transform.SetParent(parent, false);
            baseboard.transform.localPosition = position;
            baseboard.transform.localScale = scale;
            SetMaterial(baseboard.GetComponent<Renderer>(), UnifiedBaseboardColor, 0.35f);
        }

        private void DestroyWallSegmentAndTrim(Transform parent, string name)
        {
            if (parent == null || string.IsNullOrEmpty(name)) return;
            var wall = parent.Find(name);
            if (wall != null)
                DestroyGeneratedObject(wall.gameObject);
            var trim = parent.Find(name + "_Trim");
            if (trim != null)
                DestroyGeneratedObject(trim.gameObject);
        }

        private void CreateThemeDecor(Transform geometry, RoomDefinition definition)
        {
            var decor = geometry.Find("ThemeDecor");
            if (decor == null)
            {
                decor = new GameObject("ThemeDecor").transform;
                decor.SetParent(geometry, false);
            }

            float halfWidth = definition.size.x * 0.5f;
            float halfDepth = definition.size.z * 0.5f;
            string theme = definition.theme ?? string.Empty;
            if (theme.Contains("Stockage"))
            {
                for (int row = 0; row < 2; row++)
                {
                    CreateProp(decor, "Shelf_" + row, new Vector3(-halfWidth + 2f, 0.9f, -1.4f + row * 2.8f), new Vector3(0.5f, 1.8f, 4.6f), definition.accentColor);
                    CreateProp(decor, "Box_" + row, new Vector3(-halfWidth + 2.8f, 0.35f, -1.2f + row * 2.5f), new Vector3(0.7f, 0.55f, 0.7f), new Color(0.65f, 0.42f, 0.2f));
                }
            }
            else if (theme.Contains("Client"))
            {
                CreateProp(decor, "ReceptionDesk", new Vector3(0f, 0.45f, 1.2f), new Vector3(4.2f, 0.9f, 0.8f), definition.accentColor);
                for (int i = -1; i <= 1; i++)
                    CreateProp(decor, "Seat_" + i, new Vector3(i * 1.5f, 0.25f, -1.5f), new Vector3(0.9f, 0.5f, 0.9f), new Color(0.3f, 0.35f, 0.4f));
            }
            else if (theme.Contains("Technologie"))
            {
                CreateProp(decor, "DiagnosticIsland", new Vector3(0f, 0.55f, 0f), new Vector3(3.6f, 1.1f, 1.5f), definition.accentColor);
                CreateProp(decor, "Screen", new Vector3(0f, 1.35f, 0f), new Vector3(2.2f, 0.8f, 0.08f), new Color(0.1f, 0.65f, 0.9f));
            }
            else if (theme.Contains("Administration"))
            {
                CreateProp(decor, "Desk", new Vector3(0f, 0.45f, 0f), new Vector3(3.2f, 0.9f, 1.5f), definition.accentColor);
                CreateProp(decor, "Chair", new Vector3(0f, 0.35f, -1.2f), new Vector3(0.9f, 0.7f, 0.9f), new Color(0.2f, 0.22f, 0.25f));
            }
            else
            {
                CreateProp(decor, "ThemeIsland", new Vector3(0f, 0.4f, 0f), new Vector3(3.8f, 0.8f, 1.4f), definition.accentColor);
                CreateProp(decor, "ThemeSign", new Vector3(0f, 2.1f, halfDepth - 0.45f), new Vector3(3.2f, 0.55f, 0.08f), definition.accentColor);
            }
        }

        private void EnsureFallbackRoomPoints(Transform roomRoot, RoomDefinition definition)
        {
            if (roomRoot == null || definition == null) return;
            var module = roomRoot.GetComponent<RoomModule>();
            if (module == null || module.IsSceneAuthoritative) return;

            module.ResolveSceneReferences();
            if (module.Entrance == null)
                EnsureRoomPoint(roomRoot, "RoomEntryPoint", definition.entryPoint, true);
            if (module.Exit == null)
                EnsureRoomPoint(roomRoot, "RoomExitPoint", definition.exitPoint, true);
            if (module.CameraFocus == null)
                EnsureRoomPoint(roomRoot, "CameraFocus", Vector3.zero, true);
            module.ResolveSceneReferences();
        }

        private void EnsureConstructionSlots(Transform roomRoot, RoomDefinition definition)
        {
            if (roomRoot == null || definition?.constructionItems == null) return;
            var module = roomRoot.GetComponent<RoomModule>();
            if (module == null) return;
            module.ResolveSceneReferences();

            var slotsRoot = module.ConstructionSlots;
            if (slotsRoot == null)
            {
                var slotsObject = new GameObject("ConstructionSlots");
                slotsObject.transform.SetParent(roomRoot, false);
                slotsRoot = slotsObject.transform;
                module.ResolveSceneReferences();
            }

            foreach (var item in definition.constructionItems)
            {
                if (item == null || string.IsNullOrEmpty(item.id)) continue;
                if (FindDescendant(slotsRoot, $"Slot_{item.id}") != null) continue;
                var slotObject = new GameObject($"Slot_{item.id}");
                slotObject.transform.SetParent(slotsRoot, false);
                slotObject.transform.localPosition = item.localPosition;
                slotObject.transform.localRotation = Quaternion.identity;
                slotObject.transform.localScale = Vector3.one;
            }
        }

        private Vector3 GetSlotLocalPosition(Transform roomRoot, WorkbenchSlotDef slot)
        {
            if (slot == null) return Vector3.zero;
            if (slot.placementPositionIsLocal) return slot.placementPosition;
            return roomRoot.InverseTransformPoint(slot.placementPosition);
        }

        private Transform EnsureRoomPoint(Transform parent, string name, Vector3 position, bool preserveExisting = false)
        {
            if (parent == null) return null;
            var point = parent.Find(name);
            bool created = point == null;
            if (created)
            {
                var pointObject = new GameObject(name);
                pointObject.transform.SetParent(parent, false);
                point = pointObject.transform;
            }
            if (created || !preserveExisting)
                point.localPosition = position;
            point.localRotation = Quaternion.identity;
            point.localScale = Vector3.one;
            return point;
        }

        private void CreateProp(Transform parent, string name, Vector3 position, Vector3 scale, Color color)
        {
            if (parent.Find(name) != null) return;

            var prop = GameObject.CreatePrimitive(PrimitiveType.Cube);
            prop.name = name;
            prop.transform.SetParent(parent, false);
            prop.transform.localPosition = position;
            prop.transform.localScale = scale;
            SetMaterial(prop.GetComponent<Renderer>(), color, 0.35f);
            var collider = prop.GetComponent<Collider>();
            if (collider != null)
                collider.enabled = false;
        }

        private void EnsureWorkbenchSlotPoints(Transform roomRoot, RoomDefinition definition, bool preserveExisting = true)
        {
            if (roomRoot == null || definition == null || definition.gameplaySlots == null)
                return;

            foreach (var slotId in definition.gameplaySlots)
            {
                if (string.IsNullOrEmpty(slotId)) continue;
                var slot = workbenchSlots.Find(candidate => candidate != null && candidate.id == slotId);
                if (slot == null) continue;

                var module = roomRoot.GetComponent<RoomModule>();
                module?.ResolveSceneReferences();
                Transform slotPoint = null;
                Transform workPoint = null;
                bool hasSceneSlot = module != null && module.TryGetWorkbenchSlot(slotId, out slotPoint);
                bool hasSceneWorkPoint = module != null && module.TryGetWorkbenchWorkPoint(slotId, out workPoint);
                Vector3 localPosition = GetSlotLocalPosition(roomRoot, slot);
                if (!hasSceneSlot)
                    slotPoint = EnsureRoomPoint(roomRoot, $"WorkbenchSlot_{slotId}", localPosition, preserveExisting);
                if (!hasSceneWorkPoint)
                    workPoint = EnsureRoomPoint(roomRoot, $"BenchWorkPoint_{slotId}", localPosition + new Vector3(0f, 0f, -0.9f), preserveExisting);
                workbenchSlotPoints[slotId] = slotPoint;
                workbenchWorkPoints[slotId] = workPoint;

                if (definition.id != "main_workshop")
                    WorkshopLayout.Instance?.RegisterWorkbenchWorkPoint(slotId, workPoint);
            }
        }

        public bool TryGetWorkbenchPosition(string benchId, out Vector3 position)
        {
            position = Vector3.zero;
            if (string.IsNullOrEmpty(benchId)) return false;
            if (!workbenchSlotPoints.TryGetValue(benchId, out var point) || point == null)
                return false;
            if (progression != null && !progression.IsRoomUnlockedForSlot(benchId))
                return false;

            position = point.position;
            return true;
        }

        public Transform GetWorkbenchWorkPoint(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            if (!workbenchWorkPoints.TryGetValue(benchId, out var point) || point == null)
                return null;
            if (progression != null && !progression.IsRoomUnlockedForSlot(benchId))
                return null;
            return point;
        }

        private bool HasUnlockedNeighbour(RoomDefinition definition, Vector3 direction)
        {
            if (roomDefinitions == null) return false;
            Vector3 expected = GetRoomWorldPosition(definition) + new Vector3(
                direction.x * definition.size.x,
                0f,
                direction.z * definition.size.z);
            foreach (var candidate in roomDefinitions)
            {
                if (candidate == null || candidate.id == definition.id || candidate.isExteriorModule || !IsRoomDefinitionUnlocked(candidate)) continue;
                if ((GetRoomWorldPosition(candidate) - expected).sqrMagnitude < 0.01f)
                    return true;
            }
            return false;
        }

        private bool IsRoomDefinitionUnlocked(RoomDefinition definition)
        {
            return progression == null || definition.id == "main_workshop" || progression.IsRoomUnlocked(definition.id);
        }

        private RoomDefinition FindRoomDefinition(string roomId)
        {
            if (roomDefinitions == null) return null;
            foreach (var room in roomDefinitions)
            {
                if (room != null && room.id == roomId) return room;
            }
            return null;
        }

        private float GetCorridorLeftEdge()
        {
            var main = FindRoomDefinition("main_workshop");
            return main != null ? main.position.x + main.size.x * 0.5f : IsometricSetup.BaseRoomWidth * 0.5f;
        }

        private bool HasCorridorOpening(RoomDefinition definition, Vector3 direction)
        {
            if (definition == null || definition.isExteriorModule) return false;
            float leftEdge = GetCorridorLeftEdge();
            float rightEdge = leftEdge + CorridorWidth;
            if (direction == Vector3.right)
                return Mathf.Approximately(definition.position.x + definition.size.x * 0.5f, leftEdge);
            if (direction == Vector3.left)
                return Mathf.Approximately(definition.position.x - definition.size.x * 0.5f, rightEdge);
            return false;
        }

        private void GetCorridorZExtent(out float minZ, out float maxZ)
        {
            minZ = float.MaxValue;
            maxZ = float.MinValue;
            if (roomDefinitions != null)
            {
                foreach (var room in roomDefinitions)
                {
                    if (room == null || room.isExteriorModule) continue;
                    minZ = Mathf.Min(minZ, room.position.z - room.size.z * 0.5f);
                    maxZ = Mathf.Max(maxZ, room.position.z + room.size.z * 0.5f);
                }
            }
            if (minZ > maxZ)
            {
                minZ = -IsometricSetup.BaseRoomDepth * 0.5f;
                maxZ = IsometricSetup.BaseRoomDepth * 0.5f;
            }
        }

        private float GetCorridorEastWallTopZ()
        {
            float top = float.MinValue;
            if (roomDefinitions == null) return top;
            foreach (var room in roomDefinitions)
            {
                if (room == null || room.isExteriorModule) continue;
                if (!HasCorridorOpening(room, Vector3.left)) continue;
                top = Mathf.Max(top, room.position.z + room.size.z * 0.5f + WallThickness);
            }
            return top;
        }

        private void EnsureCorridor()
        {
            var roomsRoot = transform.Find(RoomsRootName);
            if (roomsRoot == null) return;

            var corridor = roomsRoot.Find("Corridor");
            if (corridor == null)
            {
                var corridorObject = new GameObject("Corridor");
                corridorObject.transform.SetParent(roomsRoot, false);
                corridor = corridorObject.transform;
            }
            corridor.gameObject.SetActive(true);
            corridor.localPosition = Vector3.zero;
            corridor.localRotation = Quaternion.identity;
            corridor.localScale = Vector3.one;

            float leftEdge = GetCorridorLeftEdge();
            float centerX = leftEdge + CorridorWidth * 0.5f;
            GetCorridorZExtent(out float minZ, out float maxZ);
            float centerZ = (minZ + maxZ) * 0.5f;
            float depth = maxZ - minZ;

            var floorColor = new Color(0.2f, 0.2f, 0.22f);
            EnsureCorridorProp(corridor, "CorridorFloor", new Vector3(centerX, -0.05f, centerZ), new Vector3(CorridorWidth, 0.1f, depth), floorColor);

            var wallsRoot = GetOrCreateWallsRoot();
            MoveLegacyWall(corridor, wallsRoot, "CorridorWall_Front");
            MoveLegacyWall(corridor, wallsRoot, "CorridorWall_Back");
            EnsureCorridorProp(wallsRoot, "CorridorWall_Front", new Vector3(centerX, WallHeight * 0.5f, minZ - WallThickness * 0.5f), new Vector3(CorridorWidth, WallHeight, WallThickness), UnifiedWallColor);
            EnsureCorridorProp(wallsRoot, "CorridorWall_Back", new Vector3(centerX, WallHeight * 0.5f, maxZ + WallThickness * 0.5f), new Vector3(CorridorWidth, WallHeight, WallThickness), UnifiedWallColor);

            // Côté est du couloir : les murs gauches des pièces de droite le bordent,
            // sauf au-dessus de la dernière pièce (le showroom n'a pas de voisin à droite).
            // On ferme ce segment pour éviter un trou vers l'extérieur.
            float eastWallTop = GetCorridorEastWallTopZ();
            if (eastWallTop < maxZ - 0.01f)
            {
                float fromZ = eastWallTop;
                float toZ = maxZ + WallThickness;
                CreateWallSegment(wallsRoot, "CorridorWall_Right",
                    new Vector3(centerX + CorridorWidth * 0.5f - WallThickness * 0.5f, WallHeight * 0.5f, (fromZ + toZ) * 0.5f),
                    new Vector3(WallThickness, WallHeight, toZ - fromZ));
            }
            else
            {
                var staleEastWall = wallsRoot.Find("CorridorWall_Right");
                if (staleEastWall != null)
                    DestroyGeneratedObject(staleEastWall.gameObject);
            }
        }

        private void EnsureCorridorProp(Transform parent, string name, Vector3 position, Vector3 scale, Color color)
        {
            var prop = parent.Find(name);
            if (prop == null)
            {
                prop = GameObject.CreatePrimitive(PrimitiveType.Cube).transform;
                prop.name = name;
                prop.SetParent(parent, false);
            }
            prop.localPosition = position;
            prop.localRotation = Quaternion.identity;
            prop.localScale = scale;
            SetMaterial(prop.GetComponent<Renderer>(), color, 0.3f);
            var collider = prop.GetComponent<Collider>();
            if (collider != null)
                collider.enabled = false;
        }

        private Transform GetOrCreateWallsRoot()
        {
            var roomsRoot = transform.Find(RoomsRootName);
            if (roomsRoot == null) return null;

            var wallsRoot = roomsRoot.Find(WallsGroupName);
            if (wallsRoot == null)
            {
                var wallsObject = new GameObject(WallsGroupName);
                wallsObject.transform.SetParent(roomsRoot, false);
                wallsRoot = wallsObject.transform;
            }
            wallsRoot.localPosition = Vector3.zero;
            wallsRoot.localRotation = Quaternion.identity;
            wallsRoot.localScale = Vector3.one;
            return wallsRoot;
        }

        private void DestroyLegacyUnprefixedWalls()
        {
            var wallsRoot = GetOrCreateWallsRoot();
            if (wallsRoot == null) return;
            var targets = new List<GameObject>();
            for (int i = 0; i < wallsRoot.childCount; i++)
            {
                var child = wallsRoot.GetChild(i);
                if (child != null && IsLegacyUnprefixedWallName(child.name))
                    targets.Add(child.gameObject);
            }
            foreach (var target in targets)
                DestroyGeneratedObject(target);
        }

        private static bool IsLegacyUnprefixedWallName(string name)
        {
            if (string.IsNullOrEmpty(name)) return false;
            return name.StartsWith("LeftWall") || name.StartsWith("RightWall")
                || name.StartsWith("TopWall") || name.StartsWith("BottomWall")
                || name.StartsWith("LeftBaseboard") || name.StartsWith("RightBaseboard")
                || name.StartsWith("TopBaseboard") || name.StartsWith("BottomBaseboard");
        }

        private void MoveLegacyWall(Transform legacyParent, Transform wallsRoot, string name)
        {
            if (legacyParent == null || wallsRoot == null) return;
            var legacy = legacyParent.Find(name);
            if (legacy == null || legacy.IsChildOf(wallsRoot)) return;
            legacy.SetParent(wallsRoot, true);
        }

        private void BindPersistentWorkbenchVisuals()
        {
            var visuals = FindObjectsByType<PersistentWorkbenchVisual>(FindObjectsInactive.Include);
            foreach (var visual in visuals)
            {
                if (visual == null || string.IsNullOrEmpty(visual.BenchId)) continue;
                RoomDefinition targetDefinition = null;
                foreach (var definition in roomDefinitions)
                {
                    if (definition == null || definition.gameplaySlots == null) continue;
                    foreach (var slotId in definition.gameplaySlots)
                    {
                        if (slotId == visual.BenchId)
                        {
                            targetDefinition = definition;
                            break;
                        }
                    }
                    if (targetDefinition != null) break;
                }
                if (targetDefinition == null || !roomRoots.TryGetValue(targetDefinition.id, out var targetRoot) || targetRoot == null)
                    continue;
                if (!visual.transform.IsChildOf(targetRoot))
                    visual.transform.SetParent(targetRoot, true);
                bool unlocked = targetDefinition.id == "main_workshop"
                    || progression == null
                    || progression.IsRoomUnlocked(targetDefinition.id);
                visual.gameObject.SetActive(unlocked);
            }
        }

        private void RefreshMainBoundaryVisibility()
        {
            var main = roomDefinitions?.Find(room => room != null && room.id == "main_workshop");
            if (main == null) return;
            SetMainWallActive("Wall_Left", !HasUnlockedNeighbour(main, Vector3.left));
            SetMainWallActive("Wall_Right", !(HasUnlockedNeighbour(main, Vector3.right) || HasCorridorOpening(main, Vector3.right)));
            SetMainWallActive("Wall_Top", !HasUnlockedNeighbour(main, Vector3.forward));
            SetMainWallActive("Wall_Bottom", !HasUnlockedNeighbour(main, Vector3.back));
        }

        private void SetMainWallActive(string name, bool active)
        {
            var wall = IsometricSetup.FindByNameIncludingInactive(name);
            if (wall != null)
                wall.SetActive(active);
        }

        public void ApplyUnifiedWallColor()
        {
            foreach (var root in roomRoots.Values)
            {
                if (root == null) continue;
                ApplyUnifiedWallColorIn(root);
            }

            var roomsRoot = transform.Find(RoomsRootName);
            var wallsRoot = roomsRoot != null ? roomsRoot.Find(WallsGroupName) : null;
            if (wallsRoot != null)
                ApplyUnifiedWallColorIn(wallsRoot);
        }

        private void ApplyUnifiedWallColorIn(Transform root)
        {
            foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
            {
                if (renderer == null || renderer.transform.name.Contains("Baseboard") || renderer.transform.name.Contains("Trim"))
                    continue;
                if (!renderer.transform.name.Contains("Wall"))
                    continue;

                var occludable = renderer.GetComponentInParent<OccludableObject>();
                if (occludable != null)
                    occludable.SetBaseColor(UnifiedWallColor);
                if (occludable == null || !Application.isPlaying)
                    SetMaterialColor(renderer, UnifiedWallColor);
            }
        }

        private void ConfigureEmission(Renderer renderer, Color emissionColor, float intensity)
        {
            if (renderer == null) return;
            var material = renderer.sharedMaterial;
            if (material == null || !material.HasProperty("_EmissionColor")) return;

            if (!Application.isPlaying)
            {
                material = EnsureGeneratedMaterial(renderer, material.shader);
                material.EnableKeyword("_EMISSION");
                material.SetColor("_EmissionColor", emissionColor);
                if (material.HasProperty("_EmissionIntensity"))
                    material.SetFloat("_EmissionIntensity", intensity);
                return;
            }

            if (!generatedMaterials.TryGetValue(renderer, out var generatedMaterial) || generatedMaterial != material)
                material = EnsureGeneratedMaterial(renderer, material.shader);
            material.EnableKeyword("_EMISSION");
            var propertyBlock = new MaterialPropertyBlock();
            renderer.GetPropertyBlock(propertyBlock);
            propertyBlock.SetColor("_EmissionColor", emissionColor);
            if (material.HasProperty("_EmissionIntensity"))
                propertyBlock.SetFloat("_EmissionIntensity", intensity);
            renderer.SetPropertyBlock(propertyBlock);
        }

        private void SetMaterialColor(Renderer renderer, Color color)
        {
            if (renderer == null) return;
            var sourceMaterial = renderer.sharedMaterial;
            if (sourceMaterial == null) return;

            if (!Application.isPlaying)
            {
                var material = EnsureGeneratedMaterial(renderer, sourceMaterial.shader);
                ApplyMaterialProperties(material, color, null);
                return;
            }

            var propertyBlock = new MaterialPropertyBlock();
            renderer.GetPropertyBlock(propertyBlock);
            if (sourceMaterial.HasProperty("_BaseColor"))
                propertyBlock.SetColor("_BaseColor", color);
            if (sourceMaterial.HasProperty("_Color"))
                propertyBlock.SetColor("_Color", color);
            renderer.SetPropertyBlock(propertyBlock);
        }

        private void SetMaterial(Renderer renderer, Color color, float smoothness)
        {
            if (renderer == null) return;
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) shader = Shader.Find("Standard");
            var material = renderer.sharedMaterial;

            if (!Application.isPlaying)
            {
                material = EnsureGeneratedMaterial(renderer, shader);
                ApplyMaterialProperties(material, color, smoothness);
                return;
            }

            if (material == null || material.shader != shader)
                material = EnsureGeneratedMaterial(renderer, shader);

            var propertyBlock = new MaterialPropertyBlock();
            renderer.GetPropertyBlock(propertyBlock);
            if (material.HasProperty("_BaseColor")) propertyBlock.SetColor("_BaseColor", color);
            if (material.HasProperty("_Color")) propertyBlock.SetColor("_Color", color);
            if (material.HasProperty("_Smoothness")) propertyBlock.SetFloat("_Smoothness", smoothness);
            if (material.HasProperty("_Metallic")) propertyBlock.SetFloat("_Metallic", 0f);
            renderer.SetPropertyBlock(propertyBlock);
        }

        private Material EnsureGeneratedMaterial(Renderer renderer, Shader shader)
        {
            var material = renderer.sharedMaterial;
            if (generatedMaterials.TryGetValue(renderer, out var generatedMaterial)
                && generatedMaterial != null
                && material == generatedMaterial)
                return generatedMaterial;

            if (material == null || (shader != null && material.shader != shader))
                material = new Material(shader);
            else
                material = new Material(material);

            material.name = renderer.gameObject.name + "_GeneratedMaterial";
            renderer.sharedMaterial = material;
            generatedMaterials[renderer] = material;
            return material;
        }

        private static void ApplyMaterialProperties(Material material, Color color, float? smoothness)
        {
            if (material == null) return;
            material.color = color;
            if (material.HasProperty("_BaseColor")) material.SetColor("_BaseColor", color);
            if (material.HasProperty("_Color")) material.SetColor("_Color", color);
            if (smoothness.HasValue && material.HasProperty("_Smoothness"))
                material.SetFloat("_Smoothness", smoothness.Value);
            if (smoothness.HasValue && material.HasProperty("_Metallic"))
                material.SetFloat("_Metallic", 0f);
        }

        private void RemoveLegacyWorkbenchPoints()
        {
            var layout = WorkshopLayout.Instance != null
                ? WorkshopLayout.Instance
                : FindAnyObjectByType<WorkshopLayout>();
            if (layout == null) return;

            var points = layout.GetComponentsInChildren<Transform>(true);
            foreach (var point in points)
            {
                if (point == null || point == layout.transform) continue;
                if (!point.name.StartsWith("BenchWorkPoint_") && !point.name.StartsWith("BenchWaypoint_")) continue;
                if (point == layout.repairBenchPoint) continue;

                string prefix = point.name.StartsWith("BenchWorkPoint_") ? "BenchWorkPoint_" : "BenchWaypoint_";
                layout.RegisterWorkbenchWorkPoint(point.name.Substring(prefix.Length), null);
                point.gameObject.SetActive(false);
                DestroyForCurrentMode(point.gameObject);
            }
        }

        private void DestroyAllChildrenNamed(Transform parent, string childName)
        {
            if (parent == null || string.IsNullOrEmpty(childName)) return;

            var targets = new List<GameObject>();
            for (int i = 0; i < parent.childCount; i++)
            {
                var child = parent.GetChild(i);
                if (child != null && child.name == childName)
                    targets.Add(child.gameObject);
            }

            foreach (var target in targets)
                DestroyGeneratedObject(target);
        }

        public Bounds GetUnlockedBounds()
        {
            Bounds bounds = new Bounds();
            bool hasBounds = false;
            if (roomDefinitions == null) return bounds;
            foreach (var room in roomDefinitions)
            {
                if (room == null) continue;
                bool unlocked = IsRoomDefinitionUnlocked(room);
                bool exteriorPreviewAvailable = room.isExteriorModule
                    && progression != null
                    && progression.IsRoomAvailable(room.id);
                if (!unlocked && !exteriorPreviewAvailable) continue;
                Vector3 size = room.size;
                size.y = Mathf.Max(0.1f, size.y);
                var roomBounds = new Bounds(GetRoomWorldPosition(room), size);
                if (!hasBounds)
                {
                    bounds = roomBounds;
                    hasBounds = true;
                }
                else
                {
                    bounds.Encapsulate(roomBounds);
                }
            }
            return hasBounds
                ? bounds
                : new Bounds(Vector3.zero, new Vector3(IsometricSetup.BaseRoomWidth, 0.1f, IsometricSetup.BaseRoomDepth));
        }

        public Transform GetRoomCameraFocus(string roomId)
        {
            if (string.IsNullOrEmpty(roomId) || !roomRoots.TryGetValue(roomId, out var root) || root == null)
                return null;
            return root.GetComponent<RoomModule>()?.CameraFocus;
        }

        private Vector3 GetRoomWorldPosition(RoomDefinition definition)
        {
            if (definition != null && roomRoots.TryGetValue(definition.id, out var root) && root != null)
                return root.position;
            return definition != null ? transform.TransformPoint(definition.position) : transform.position;
        }

        private static Transform FindDescendant(Transform parent, string objectName)
        {
            if (parent == null || string.IsNullOrEmpty(objectName)) return null;
            foreach (var candidate in parent.GetComponentsInChildren<Transform>(true))
            {
                if (candidate != parent && string.Equals(candidate.name, objectName, System.StringComparison.OrdinalIgnoreCase))
                    return candidate;
            }
            return null;
        }

        public bool IsRoomUnlockedForSlot(string slotId)
        {
            return progression == null || progression.IsRoomUnlockedForSlot(slotId);
        }

        public void CreateEditorPreview()
        {
            var previewContent = ProgressionContent.CreateDefault();
            UnsubscribeProgression();
            progression = null;
            if (!AddOnlyBake)
            {
                RemoveLegacyWorkbenchPoints();
                DestroyLegacyUnprefixedWalls();
            }
            roomDefinitions = previewContent.rooms;
            workbenchSlots = previewContent.workbenchSlots;
            foreach (var slotId in workbenchWorkPoints.Keys)
                WorkshopLayout.Instance?.RegisterWorkbenchWorkPoint(slotId, null);
            workbenchSlotPoints.Clear();
            workbenchWorkPoints.Clear();
            roomRoots.Clear();
            foreach (var definition in roomDefinitions)
            {
                if (definition == null || string.IsNullOrEmpty(definition.id)) continue;
                var root = EnsureRoomRoot(definition);
                if (!AddOnlyBake)
                {
                    root.localPosition = definition.position;
                    root.localRotation = Quaternion.identity;
                    root.localScale = Vector3.one;
                }
            }
            foreach (var definition in roomDefinitions)
            {
                if (definition == null || string.IsNullOrEmpty(definition.id)) continue;
                var root = EnsureRoomRoot(definition);
                root.gameObject.SetActive(true);
                var module = root.GetComponent<RoomModule>();
                if (module == null)
                    module = root.gameObject.AddComponent<RoomModule>();
                module.Configure(definition.id, definition.theme, definition.size, definition.unlockShopLevel, true);
                if (module.CameraFocus == null)
                    EnsureRoomPoint(root, "CameraFocus", Vector3.zero, true);
                module.ResolveSceneReferences();
                module.MarkSceneAuthoritative();
                if (definition.id == "main_workshop")
                {
                    BindMainRoom(root);
                    EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                    EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                }
                else
                    EnsureRoomGeometry(root, definition);
                EnsureRoomInteractionSurface(root, definition);
                EnsureWorkbenchSlotPoints(root, definition, false);
                EnsureConstructionSlots(root, definition);
            }
            BindPersistentWorkbenchVisuals();
            EnsureCorridor();
            RefreshMainBoundaryVisibility();
            ApplyUnifiedWallColor();
        }
    }
}

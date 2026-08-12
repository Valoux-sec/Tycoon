using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class RoomModuleController : MonoBehaviour
    {
        public static RoomModuleController Instance { get; private set; }

        private const float DoorWidth = 2.2f;
        private const float WallThickness = 0.3f;
        private const float WallHeight = 3f;
        private const string RoomsRootName = "ShopRooms";
        private readonly Dictionary<string, Transform> roomRoots = new Dictionary<string, Transform>();
        private readonly Dictionary<string, Transform> workbenchSlotPoints = new Dictionary<string, Transform>();
        private readonly Dictionary<string, Transform> workbenchWorkPoints = new Dictionary<string, Transform>();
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
            if (progression != null)
            {
                progression.OnRoomsChanged -= ApplyRooms;
                progression.OnShopLevelChanged -= OnShopLevelChanged;
            }
            if (Instance == this)
                Instance = null;
        }

        public void Initialize()
        {
            if (initialized) return;
            initialized = true;
            progression = ProgressionManager.Instance;
            if (progression != null)
            {
                progression.OnRoomsChanged += ApplyRooms;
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
                root.gameObject.SetActive(unlocked);
                var module = root.GetComponent<RoomModule>();
                if (module == null)
                    module = root.gameObject.AddComponent<RoomModule>();
                module.Configure(definition.id, definition.theme, definition.size, definition.unlockShopLevel, unlocked);

                if (definition.id == "main_workshop")
                {
                    BindMainRoom(root);
                    EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                    EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                }
                else if (unlocked)
                    EnsureRoomGeometry(root, definition);

                EnsureWorkbenchSlotPoints(root, definition);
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
                    Destroy(root.gameObject);
                roomRoots.Remove(id);
            }

            BindPersistentWorkbenchVisuals();
            RefreshMainBoundaryVisibility();
            IsometricSetup.Instance?.RefreshCameraForRooms();
        }

        private Transform EnsureRoomRoot(RoomDefinition definition)
        {
            if (roomRoots.TryGetValue(definition.id, out var cached) && cached != null)
            {
                cached.localPosition = definition.position;
                cached.localRotation = Quaternion.identity;
                cached.localScale = Vector3.one;
                return cached;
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
                roomRoot.gameObject.AddComponent<RoomModule>();
            }

            roomRoot.localPosition = definition.position;
            roomRoot.localRotation = Quaternion.identity;
            roomRoot.localScale = Vector3.one;
            roomRoots[definition.id] = roomRoot;
            return roomRoot;
        }

        private void BindMainRoom(Transform root)
        {
            string[] names =
            {
                "Floor3D", "FloorGrid", "Wall_Left", "Wall_Right", "Wall_Top", "Wall_Bottom",
                "Baseboard_Left", "Baseboard_Right", "Baseboard_Top", "Baseboard_Bottom"
            };

            foreach (var name in names)
            {
                var objectToBind = GameObject.Find(name);
                if (objectToBind == null || objectToBind.transform.IsChildOf(root)) continue;
                objectToBind.transform.SetParent(root, true);
            }
        }

        private void EnsureRoomGeometry(Transform root, RoomDefinition definition)
        {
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

            var oldWalls = geometry.Find("Walls");
            if (oldWalls != null)
            {
                oldWalls.gameObject.SetActive(false);
                Destroy(oldWalls.gameObject);
            }
            var walls = new GameObject("Walls").transform;
            walls.SetParent(geometry, false);

            CreateFloor(geometry, definition);
            CreateWalls(walls, definition);
            CreateThemeDecor(geometry, definition);
            EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
            EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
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
            bool leftOpen = HasUnlockedNeighbour(definition, Vector3.left);
            bool rightOpen = HasUnlockedNeighbour(definition, Vector3.right);
            bool bottomOpen = HasUnlockedNeighbour(definition, Vector3.back);
            bool topOpen = HasUnlockedNeighbour(definition, Vector3.forward);

            CreateWall(parent, "LeftWall", new Vector3(-halfWidth - WallThickness * 0.5f, WallHeight * 0.5f, 0f), new Vector3(WallThickness, WallHeight, definition.size.z + WallThickness * 2f), leftOpen, true, definition);
            CreateWall(parent, "RightWall", new Vector3(halfWidth + WallThickness * 0.5f, WallHeight * 0.5f, 0f), new Vector3(WallThickness, WallHeight, definition.size.z + WallThickness * 2f), rightOpen, true, definition);
            CreateWall(parent, "BottomWall", new Vector3(0f, WallHeight * 0.5f, -halfDepth - WallThickness * 0.5f), new Vector3(definition.size.x, WallHeight, WallThickness), bottomOpen, false, definition);
            CreateWall(parent, "TopWall", new Vector3(0f, WallHeight * 0.5f, halfDepth + WallThickness * 0.5f), new Vector3(definition.size.x, WallHeight, WallThickness), topOpen, false, definition);
        }

        private void CreateWall(Transform parent, string name, Vector3 center, Vector3 fullScale, bool opening, bool vertical, RoomDefinition definition)
        {
            if (!opening)
            {
                CreateWallSegment(parent, name, center, fullScale, definition.wallColor);
                return;
            }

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
            CreateWallSegment(parent, name + "_A", first, segmentScale, definition.wallColor);
            CreateWallSegment(parent, name + "_B", second, segmentScale, definition.wallColor);
        }

        private void CreateWallSegment(Transform parent, string name, Vector3 position, Vector3 scale, Color color)
        {
            var wallObject = GameObject.CreatePrimitive(PrimitiveType.Cube);
            wallObject.name = name;
            wallObject.transform.SetParent(parent, false);
            wallObject.transform.localPosition = position;
            wallObject.transform.localScale = scale;
            SetMaterial(wallObject.GetComponent<Renderer>(), color, 0.2f);
            if (wallObject.GetComponent<OccludableObject>() == null)
                wallObject.AddComponent<OccludableObject>();
        }

        private void CreateThemeDecor(Transform geometry, RoomDefinition definition)
        {
            var decor = geometry.Find("ThemeDecor");
            if (decor != null)
            {
                decor.gameObject.SetActive(false);
                Destroy(decor.gameObject);
            }
            decor = new GameObject("ThemeDecor").transform;
            decor.SetParent(geometry, false);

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
            var prop = GameObject.CreatePrimitive(PrimitiveType.Cube);
            prop.name = name;
            prop.transform.SetParent(parent, false);
            prop.transform.localPosition = position;
            prop.transform.localScale = scale;
            SetMaterial(prop.GetComponent<Renderer>(), color, 0.35f);
        }

        private void EnsureWorkbenchSlotPoints(Transform roomRoot, RoomDefinition definition)
        {
            if (roomRoot == null || definition == null || definition.gameplaySlots == null)
                return;

            foreach (var slotId in definition.gameplaySlots)
            {
                if (string.IsNullOrEmpty(slotId)) continue;
                var slot = workbenchSlots.Find(candidate => candidate != null && candidate.id == slotId);
                if (slot == null) continue;

                Vector3 localPosition = GetSlotLocalPosition(roomRoot, slot);
                var slotPoint = EnsureRoomPoint(roomRoot, $"WorkbenchSlot_{slotId}", localPosition, true);
                var workPoint = EnsureRoomPoint(roomRoot, $"BenchWorkPoint_{slotId}", localPosition + new Vector3(0f, 0f, -0.9f), true);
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
            Vector3 expected = definition.position + new Vector3(
                direction.x * definition.size.x,
                0f,
                direction.z * definition.size.z);
            foreach (var candidate in roomDefinitions)
            {
                if (candidate == null || candidate.id == definition.id || !IsRoomDefinitionUnlocked(candidate)) continue;
                if ((candidate.position - expected).sqrMagnitude < 0.01f)
                    return true;
            }
            return false;
        }

        private bool IsRoomDefinitionUnlocked(RoomDefinition definition)
        {
            return progression == null || definition.id == "main_workshop" || progression.IsRoomUnlocked(definition.id);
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
            }
        }

        private void RefreshMainBoundaryVisibility()
        {
            var main = roomDefinitions?.Find(room => room != null && room.id == "main_workshop");
            if (main == null) return;
            SetMainWallActive("Wall_Left", !HasUnlockedNeighbour(main, Vector3.left));
            SetMainWallActive("Wall_Right", !HasUnlockedNeighbour(main, Vector3.right));
            SetMainWallActive("Wall_Top", !HasUnlockedNeighbour(main, Vector3.forward));
            SetMainWallActive("Wall_Bottom", !HasUnlockedNeighbour(main, Vector3.back));
        }

        private void SetMainWallActive(string name, bool active)
        {
            var wall = GameObject.Find(name);
            if (wall != null)
                wall.SetActive(active);
        }

        private void SetMaterial(Renderer renderer, Color color, float smoothness)
        {
            if (renderer == null) return;
            var shader = Shader.Find("Universal Render Pipeline/Lit");
            if (shader == null) shader = Shader.Find("Standard");
            var material = new Material(shader);
            material.color = color;
            if (material.HasProperty("_BaseColor")) material.SetColor("_BaseColor", color);
            if (material.HasProperty("_Smoothness")) material.SetFloat("_Smoothness", smoothness);
            renderer.material = material;
        }

        public Bounds GetUnlockedBounds()
        {
            Bounds bounds = new Bounds(Vector3.zero, new Vector3(IsometricSetup.BaseRoomWidth, 0.1f, IsometricSetup.BaseRoomDepth));
            if (roomDefinitions == null) return bounds;
            foreach (var room in roomDefinitions)
            {
                if (room == null || !IsRoomDefinitionUnlocked(room)) continue;
                Vector3 size = room.size;
                size.y = Mathf.Max(0.1f, size.y);
                bounds.Encapsulate(new Bounds(room.position, size));
            }
            return bounds;
        }

        public bool IsRoomUnlockedForSlot(string slotId)
        {
            return progression == null || progression.IsRoomUnlockedForSlot(slotId);
        }

        public void CreateEditorPreview()
        {
            var previewContent = ProgressionContent.CreateDefault();
            progression = null;
            roomDefinitions = previewContent.rooms;
            workbenchSlots = previewContent.workbenchSlots;
            foreach (var slotId in workbenchWorkPoints.Keys)
                WorkshopLayout.Instance?.RegisterWorkbenchWorkPoint(slotId, null);
            workbenchSlotPoints.Clear();
            workbenchWorkPoints.Clear();
            foreach (var definition in roomDefinitions)
            {
                if (definition == null || string.IsNullOrEmpty(definition.id)) continue;
                var root = EnsureRoomRoot(definition);
                root.gameObject.SetActive(true);
                var module = root.GetComponent<RoomModule>();
                if (module == null)
                    module = root.gameObject.AddComponent<RoomModule>();
                module.Configure(definition.id, definition.theme, definition.size, definition.unlockShopLevel, true);
                if (definition.id == "main_workshop")
                {
                    BindMainRoom(root);
                    EnsureRoomPoint(root, "RoomEntryPoint", definition.entryPoint);
                    EnsureRoomPoint(root, "RoomExitPoint", definition.exitPoint);
                }
                else
                    EnsureRoomGeometry(root, definition);
                EnsureWorkbenchSlotPoints(root, definition);
            }
            BindPersistentWorkbenchVisuals();
            RefreshMainBoundaryVisibility();
        }
    }
}

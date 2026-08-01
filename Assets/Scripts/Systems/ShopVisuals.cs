using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.Systems
{
    public class ShopVisuals : MonoBehaviour
    {
        private void Start()
        {
            if (ProgressionManager.Instance != null)
            {
                ApplyShopLevel(ProgressionManager.Instance.CurrentShopLevelIndex);
                ProgressionManager.Instance.OnShopLevelChanged += ApplyShopLevel;
                ProgressionManager.Instance.OnWorkbenchPurchased += OnWorkbenchAdded;
                ProgressionManager.Instance.OnWorkbenchUpgraded += OnWorkbenchUpgraded;
                ProgressionManager.Instance.OnProgressionChanged += RefreshAllVisuals;
            }
        }

        private void OnDestroy()
        {
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnShopLevelChanged -= ApplyShopLevel;
                ProgressionManager.Instance.OnWorkbenchPurchased -= OnWorkbenchAdded;
                ProgressionManager.Instance.OnWorkbenchUpgraded -= OnWorkbenchUpgraded;
                ProgressionManager.Instance.OnProgressionChanged -= RefreshAllVisuals;
            }
        }

        private void ApplyShopLevel(int levelIndex)
        {
            var content = ProgressionManager.Instance?.content;
            if (content == null || levelIndex >= content.shopLevels.Count) return;
            var level = content.shopLevels[levelIndex];

            if (IsometricSetup.Instance != null)
                IsometricSetup.Instance.ApplyRoomSize(level.buildingSize);

            UpdateWallsAndFloor(level);

            foreach (var change in level.visualChanges)
            {
                ApplyVisualChange(change);
            }

            UpdateExistingWorkbenches();
            PlacePurchasedItems();
        }

        private void UpdateWallsAndFloor(ShopLevelDef level)
        {
            SetWallColor("Wall_Left", level.wallColor);
            SetWallColor("Wall_Right", level.wallColor);
            SetWallColor("Wall_Top", level.wallColor);
            SetWallColor("Wall_Bottom", level.wallColor);

            var floor3d = GameObject.Find("Floor3D");
            if (floor3d != null)
            {
                var mr = floor3d.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.floorColor;
            }
        }

        private void SetWallColor(string wallName, Color color)
        {
            var wall = GameObject.Find(wallName);
            if (wall == null) return;

            var occludable = wall.GetComponent<OccludableObject>();
            if (occludable != null)
            {
                occludable.SetBaseColor(color);
                return;
            }

            var renderer = wall.GetComponent<MeshRenderer>();
            if (renderer != null)
                renderer.material.color = color;
        }

        private void ApplyVisualChange(VisualChange change)
        {
            var go = GameObject.Find(change.targetName);
            if (go == null && change.createIfMissing)
            {
                go = new GameObject(change.targetName);
            }
            if (go == null) return;

            if (change.createIfMissing || change.newPosition != Vector3.zero)
                go.transform.position = change.newPosition;
            if (change.createIfMissing || change.newScale != Vector3.one)
                go.transform.localScale = change.newScale;

            var occludable = go.GetComponent<OccludableObject>();
            if (occludable != null)
            {
                occludable.SetBaseColor(change.newColor);
            }
            else
            {
                var mr = go.GetComponent<MeshRenderer>();
                if (mr != null && mr.sharedMaterial != null)
                    mr.sharedMaterial.color = change.newColor;
            }
        }

        private void OnWorkbenchAdded(string benchId)
        {
            // bench_1 is the starting bench — its 3D model is created by IsometricSetup.CreateBench()
            // on RepairBenchVisual. Ensure the Building component exists and has the correct ID.
            if (benchId == "bench_1")
            {
                var existingVisual = GameObject.Find("RepairBenchVisual");
                if (existingVisual != null)
                {
                    var b = existingVisual.GetComponent<Buildings.Building>();
                    if (b == null) b = existingVisual.AddComponent<Buildings.Building>();
                    b.SetBuildingId("bench_1");
                    b.RefreshWorkbenchTier();
                    var startingTier = ProgressionManager.Instance?.GetWorkbenchTier("bench_1");
                    if (startingTier != null) ModelGenerator.ApplyBenchTierColor(existingVisual, startingTier.tierColor);
                }
                return;
            }

            // Guard against duplicates: OnWorkbenchAdded is reachable both from the
            // OnWorkbenchPurchased event and from UpdateExistingWorkbenches(), which runs on
            // every ApplyShopLevel(). Two Building components sharing a BuildingId would make
            // two technicians work the same job.
            if (BenchExists(benchId)) return;

            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;
            var slot = pm.FindSlot(benchId);
            if (slot == null) return;

            var benchGo = FindPersistentWorkbenchVisual(benchId);
            Vector3 benchPosition;
            if (benchGo == null)
            {
                benchGo = new GameObject($"Workbench_{benchId}");
                benchGo.transform.SetParent(transform, true);
                if (IsometricSetup.Instance != null)
                {
                    if (!IsometricSetup.Instance.TryGetWorkbenchPosition(benchId, out benchPosition))
                    {
                        Destroy(benchGo);
                        Debug.LogWarning($"Workbench creation skipped: no free position for {benchId}.");
                        return;
                    }
                }
                else
                {
                    benchPosition = slot.placementPosition;
                }
                benchGo.transform.position = benchPosition;
            }
            else
            {
                benchGo.SetActive(true);
                benchPosition = benchGo.transform.position;
            }

            benchPosition.y = 0f;
            benchGo.transform.position = benchPosition;
            benchGo.transform.localScale = Vector3.one;

            if (benchGo.transform.Find("BenchModel") == null)
                ModelGenerator.CreateDetailedBench(benchGo);

            if (benchGo.transform.Find("ActiveDeviceIcon") == null)
            {
                var deviceIcon = new GameObject("ActiveDeviceIcon");
                deviceIcon.transform.SetParent(benchGo.transform);
                deviceIcon.transform.localPosition = new Vector3(0, 0.45f, 0);
            }

            var building = benchGo.GetComponent<Buildings.Building>();
            if (building == null)
                building = benchGo.AddComponent<Buildings.Building>();
            building.SetBuildingId(benchId);
            building.RefreshWorkbenchTier();
            RestoreSavedBuildingState(building);

            var tier = pm.GetWorkbenchTier(benchId);
            if (tier != null) ModelGenerator.ApplyBenchTierColor(benchGo, tier.tierColor);

            var layout = FindAnyObjectByType<Buildings.WorkshopLayout>();
            if (layout != null)
            {
                Vector3 waypointPosition = IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.GetWorkbenchApproachPosition(benchId)
                    : benchPosition + new Vector3(0f, 0f, -0.9f);
                RegisterBenchWaypoint(benchId, waypointPosition);
            }

            if (EmployeeManager.Instance != null)
                EmployeeManager.Instance.EnsureAllHiredEmployeesAssigned();

            if (ProductionSystem.Instance != null)
                ProductionSystem.Instance.FindActiveBuildings();

            var bridge = FindAnyObjectByType<WorkshopVisualBridge>();
            if (bridge != null)
                bridge.RegisterBench(building);

            var effects = FindAnyObjectByType<WorkshopEffects>();
            if (effects != null)
                effects.RegisterBench(building);

            Debug.Log($"Workbench visual created: {benchId} at {benchPosition}");
        }

        private void RestoreSavedBuildingState(Buildings.Building building)
        {
            var data = SaveManager.LastLoadedData;
            if (building == null || data == null || data.buildings == null) return;

            var state = data.buildings.Find(saved => saved != null && saved.buildingId == building.BuildingId);
            if (state == null) return;
            building.LoadState(data);
        }

        private void OnWorkbenchUpgraded(string benchId, int level)
        {
            var bench = FindBench(benchId);
            if (bench == null) return;
            bench.RefreshWorkbenchTier();
            var tier = ProgressionManager.Instance?.GetWorkbenchTier(benchId);
            if (tier != null) ModelGenerator.ApplyBenchTierColor(bench.gameObject, tier.tierColor);
            Debug.Log($"Workbench visual recolored: {benchId} -> niveau {level} ({(tier != null ? tier.name : "?")})");
        }

        private void RegisterBenchWaypoint(string benchId, Vector3 position)
        {
            var layout = FindAnyObjectByType<Buildings.WorkshopLayout>();
            if (layout == null) return;
            var existing = layout.transform.Find($"BenchWaypoint_{benchId}");
            if (existing != null)
            {
                existing.position = position;
                return;
            }
            var wp = new GameObject($"BenchWaypoint_{benchId}");
            wp.transform.SetParent(layout.transform);
            wp.transform.position = position;
        }

        private void UpdateExistingWorkbenches()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null) return;

            foreach (var visual in FindObjectsByType<PersistentWorkbenchVisual>(FindObjectsInactive.Include))
            {
                if (visual == null || string.IsNullOrEmpty(visual.BenchId)) continue;
                if (!pm.IsWorkbenchOwned(visual.BenchId) && visual.GetComponent<Buildings.Building>() == null)
                    visual.gameObject.SetActive(false);
            }

            foreach (var id in pm.GetPurchasedWorkbenchIds())
            {
                if (!BenchExists(id))
                {
                    OnWorkbenchAdded(id);
                }
                else
                {
                    var bench = FindBench(id);
                    if (bench == null) continue;
                    bench.gameObject.SetActive(true);
                    bench.RefreshWorkbenchTier();
                    var tier = pm.GetWorkbenchTier(id);
                    if (tier != null) ModelGenerator.ApplyBenchTierColor(bench.gameObject, tier.tierColor);
                }
            }
        }

        private static GameObject FindPersistentWorkbenchVisual(string benchId)
        {
            foreach (var visual in FindObjectsByType<PersistentWorkbenchVisual>(FindObjectsInactive.Include))
            {
                if (visual != null && visual.BenchId == benchId)
                    return visual.gameObject;
            }
            return null;
        }

        /// <summary>
        /// Existence check based on the functional BuildingId rather than the GameObject name:
        /// GameObject.Find misses inactive objects and breaks as soon as a bench is renamed.
        /// </summary>
        private static bool BenchExists(string benchId)
        {
            return FindBench(benchId) != null;
        }

        private static Buildings.Building FindBench(string benchId)
        {
            if (string.IsNullOrEmpty(benchId)) return null;
            var benches = FindObjectsByType<Buildings.Building>(FindObjectsInactive.Include);
            foreach (var b in benches)
            {
                if (b != null && b.BuildingId == benchId) return b;
            }
            return null;
        }

        private void PlacePurchasedItems()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null || pm.content == null) return;

            SyncPersistentProgressionVisuals(pm);

            foreach (var deco in pm.content.decorations)
            {
                if (pm.IsPurchased(deco.id))
                {
                    PlaceDecorationVisual(deco);
                }
            }

            foreach (var machine in pm.content.machines)
            {
                if (pm.IsPurchased(machine.id))
                {
                    PlaceMachineVisual(machine);
                }
            }

            foreach (var recep in pm.content.receptionUpgrades)
            {
                if (pm.IsPurchased(recep.id))
                {
                    PlaceReceptionVisual(recep);
                }
            }

            foreach (var tool in pm.content.tools)
            {
                if (pm.IsPurchased(tool.id))
                {
                    PlaceToolVisual(tool);
                }
            }
        }

        private void RefreshAllVisuals()
        {
            UpdateExistingWorkbenches();
            PlacePurchasedItems();
        }

        private void SyncPersistentProgressionVisuals(ProgressionManager pm)
        {
            foreach (var visual in FindObjectsByType<PersistentProgressionVisual>(FindObjectsInactive.Include))
            {
                if (visual == null || string.IsNullOrEmpty(visual.VisualId)) continue;
                visual.gameObject.SetActive(pm.IsPurchased(visual.VisualId));
            }
        }

        private void PlaceDecorationVisual(DecorationDef def)
        {
            var existing = GameObject.Find($"Deco_{def.id}");
            if (existing != null) return;

            if (def.id == "deco_clock" && GameObject.Find("WallClock") != null)
                return;

            var go = new GameObject($"Deco_{def.id}");
            go.transform.SetParent(transform, true);
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;

            var model = CreateDecorationModel(def);
            model.transform.SetParent(go.transform, false);
            model.transform.localPosition = Vector3.zero;
            model.transform.localRotation = Quaternion.identity;
            model.transform.localScale = Vector3.one;
            ApplyWallDecorationRotation(model.transform, def);
        }

        private void ApplyWallDecorationRotation(Transform model, DecorationDef def)
        {
            Vector3 position = def.placementPosition;
            bool onLeftOrRightWall = Mathf.Abs(Mathf.Abs(position.x) - 7f) < 0.75f;
            bool onTopOrBottomWall = Mathf.Abs(Mathf.Abs(position.z) - 4f) < 0.75f;
            if (!onLeftOrRightWall && !onTopOrBottomWall) return;

            string key = string.IsNullOrEmpty(def.visualPrefabType)
                ? def.id.ToLowerInvariant()
                : def.visualPrefabType.ToLowerInvariant();
            bool isClock = key.Contains("clock");

            if (onLeftOrRightWall)
            {
                model.localRotation = isClock
                    ? Quaternion.Euler(0f, 0f, position.x < 0f ? -90f : 90f)
                    : Quaternion.Euler(0f, position.x < 0f ? 90f : -90f, 0f);
            }
            else if (isClock)
            {
                model.localRotation = Quaternion.Euler(position.z < 0f ? 90f : -90f, 0f, 0f);
            }
            else
            {
                model.localRotation = position.z < 0f
                    ? Quaternion.identity
                    : Quaternion.Euler(0f, 180f, 0f);
            }
        }

        private GameObject CreateDecorationModel(DecorationDef def)
        {
            string key = string.IsNullOrEmpty(def.visualPrefabType)
                ? def.id.ToLowerInvariant()
                : def.visualPrefabType.ToLowerInvariant();

            if (key.Contains("plant"))
                return ModelGenerator.CreatePlant(0.8f);
            if (key.Contains("clock"))
                return ModelGenerator.CreateWallClock();
            if (key.Contains("painting") || key.Contains("poster") || key.Contains("logo") || key.Contains("neon"))
                return ModelGenerator.CreatePoster();

            var fallback = new GameObject("DecorationModel");
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(fallback.transform, false);
            cube.transform.localPosition = new Vector3(0, 0.25f, 0);
            cube.transform.localScale = new Vector3(0.8f, 0.5f, 0.12f);
            cube.GetComponent<MeshRenderer>().material = ModelGenerator.NewMat(new Color(0.45f, 0.32f, 0.22f), 0.25f);
            return fallback;
        }

        private void PlaceMachineVisual(MachineDef def)
        {
            var existing = GameObject.Find($"Machine_{def.id}");
            if (existing != null) return;

            var go = new GameObject($"Machine_{def.id}");
            go.transform.SetParent(transform, true);
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;

            var body = GameObject.CreatePrimitive(PrimitiveType.Cube);
            body.transform.SetParent(go.transform);
            body.transform.localPosition = Vector3.zero;
            body.transform.localScale = Vector3.one;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.2f, 0.3f, 0.5f);
            mat.SetFloat("_Smoothness", 0.7f);
            body.GetComponent<MeshRenderer>().material = mat;

            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(go.transform);
            screen.transform.localPosition = new Vector3(0, 0.7f, 0.3f);
            screen.transform.localScale = new Vector3(0.5f, 0.3f, 0.05f);
            var screenMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            screenMat.color = new Color(0.1f, 0.6f, 0.9f);
            screenMat.SetFloat("_Smoothness", 0.9f);
            screen.GetComponent<MeshRenderer>().material = screenMat;
        }

        private void PlaceReceptionVisual(ReceptionDef def)
        {
            var existing = GameObject.Find($"Reception_{def.id}");
            if (existing != null) return;

            var go = new GameObject($"Reception_{def.id}");
            go.transform.SetParent(transform, true);
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;

            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(go.transform);
            cube.transform.localPosition = Vector3.zero;
            cube.transform.localScale = Vector3.one;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(0.5f, 0.4f, 0.3f);
            mat.SetFloat("_Smoothness", 0.5f);
            cube.GetComponent<MeshRenderer>().material = mat;
        }

        private void PlaceToolVisual(ToolDef def)
        {
            var existing = GameObject.Find($"Tool_{def.id}");
            if (existing != null) return;

            var go = new GameObject($"Tool_{def.id}");
            go.transform.SetParent(transform, true);
            go.transform.position = def.shelfPosition;
            go.transform.localScale = def.shelfScale;

            GameObject toolObj;
            string toolType = string.IsNullOrEmpty(def.visualPrefabType)
                ? "toolbox"
                : def.visualPrefabType.ToLowerInvariant();
            if (toolType.Contains("screwdriver"))
                toolObj = ModelGenerator.CreateScrewdriver();
            else if (toolType.Contains("monitor"))
                toolObj = ModelGenerator.CreateMonitor();
            else
                toolObj = ModelGenerator.CreateToolbox();

            toolObj.transform.SetParent(go.transform, false);
            toolObj.transform.localPosition = Vector3.zero;
            toolObj.transform.localRotation = Quaternion.identity;
            toolObj.transform.localScale = Vector3.one;

            var toolRenderer = toolObj.GetComponentInChildren<MeshRenderer>();
            if (toolRenderer != null)
            {
                toolRenderer.material.color = new Color(
                    UnityEngine.Random.Range(0.3f, 0.9f),
                    UnityEngine.Random.Range(0.3f, 0.9f),
                    UnityEngine.Random.Range(0.3f, 0.9f)
                );
            }
        }
    }
}

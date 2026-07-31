using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;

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
                ProgressionManager.Instance.OnProgressionChanged += RefreshAllVisuals;
            }
        }

        private void OnDestroy()
        {
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnShopLevelChanged -= ApplyShopLevel;
                ProgressionManager.Instance.OnWorkbenchPurchased -= OnWorkbenchAdded;
                ProgressionManager.Instance.OnProgressionChanged -= RefreshAllVisuals;
            }
        }

        private void ApplyShopLevel(int levelIndex)
        {
            var content = ProgressionManager.Instance?.content;
            if (content == null || levelIndex >= content.shopLevels.Count) return;
            var level = content.shopLevels[levelIndex];

            UpdateWallsAndFloor(level);

            var cam = Camera.main;
            if (cam != null)
            {
                cam.orthographicSize = level.cameraSize;
            }

            foreach (var change in level.visualChanges)
            {
                ApplyVisualChange(change);
            }

            UpdateExistingWorkbenches();
            PlacePurchasedItems();
        }

        private void UpdateWallsAndFloor(ShopLevelDef level)
        {
            var wallLeft = GameObject.Find("Wall_Left");
            if (wallLeft != null)
            {
                var mr = wallLeft.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.wallColor;
            }
            var wallRight = GameObject.Find("Wall_Right");
            if (wallRight != null)
            {
                var mr = wallRight.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.wallColor;
            }
            var wallTop = GameObject.Find("Wall_Top");
            if (wallTop != null)
            {
                var mr = wallTop.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.wallColor;
            }
            var wallBottom = GameObject.Find("Wall_Bottom");
            if (wallBottom != null)
            {
                var mr = wallBottom.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.wallColor;
            }

            var floor3d = GameObject.Find("Floor3D");
            if (floor3d != null)
            {
                var mr = floor3d.GetComponent<MeshRenderer>();
                if (mr != null) mr.material.color = level.floorColor;
            }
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

            var mr = go.GetComponent<MeshRenderer>();
            if (mr != null && mr.sharedMaterial != null)
            {
                mr.sharedMaterial.color = change.newColor;
            }
        }

        private void OnWorkbenchAdded(string benchId)
        {
            var content = ProgressionManager.Instance?.content;
            if (content == null) return;
            var def = content.workbenches.Find(w => w.id == benchId);
            if (def == null) return;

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
                }
                return;
            }

            var benchGo = new GameObject($"Workbench_{benchId}");
            benchGo.transform.position = new Vector3(def.placementPosition.x, 0f, def.placementPosition.z);
            benchGo.transform.SetParent(transform);

            // Use the same detailed bench model as the main bench, scaled by level.
            float benchScale = 1f + (def.level - 1) * 0.1f;
            ModelGenerator.CreateDetailedBench(benchGo, benchScale);

            var deviceIcon = new GameObject("ActiveDeviceIcon");
            deviceIcon.transform.SetParent(benchGo.transform);
            deviceIcon.transform.localPosition = new Vector3(0, 0.45f, 0);

            var building = benchGo.AddComponent<Buildings.Building>();
            building.SetBuildingId(benchId);
            benchGo.name = $"Bench_{benchId}";

            var layout = FindAnyObjectByType<Buildings.WorkshopLayout>();
            if (layout != null)
            {
                RegisterBenchWaypoint(benchId, def.placementPosition + new Vector3(-1.8f, 0, -0.6f));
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

            Debug.Log($"Workbench visual created: {def.name} at {def.placementPosition}");
        }

        private void RegisterBenchWaypoint(string benchId, Vector3 position)
        {
            var layout = FindAnyObjectByType<Buildings.WorkshopLayout>();
            if (layout == null) return;
            var existing = layout.transform.Find($"BenchWaypoint_{benchId}");
            if (existing != null) return;
            var wp = new GameObject($"BenchWaypoint_{benchId}");
            wp.transform.SetParent(layout.transform);
            wp.transform.position = position;
        }

        private void UpdateExistingWorkbenches()
        {
            var purchased = ProgressionManager.Instance?.GetPurchasedWorkbenches();
            if (purchased == null) return;
            foreach (var bench in purchased)
            {
                // bench_1 lives on RepairBenchVisual, not as a separate Workbench_ GameObject.
                var existing = (bench.id == "bench_1")
                    ? GameObject.Find("RepairBenchVisual")
                    : GameObject.Find($"Workbench_{bench.id}");
                if (existing == null)
                {
                    OnWorkbenchAdded(bench.id);
                }
            }
        }

        private void PlacePurchasedItems()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null) return;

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
            PlacePurchasedItems();
        }

        private void PlaceDecorationVisual(DecorationDef def)
        {
            var existing = GameObject.Find($"Deco_{def.id}");
            if (existing != null) return;

            var go = new GameObject($"Deco_{def.id}");
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;
            go.transform.SetParent(transform);

            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.transform.SetParent(go.transform);
            cube.transform.localPosition = Vector3.zero;
            cube.transform.localScale = Vector3.one;
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(
                UnityEngine.Random.Range(0.3f, 0.9f),
                UnityEngine.Random.Range(0.3f, 0.9f),
                UnityEngine.Random.Range(0.3f, 0.9f)
            );
            mat.SetFloat("_Smoothness", 0.4f);
            cube.GetComponent<MeshRenderer>().material = mat;
        }

        private void PlaceMachineVisual(MachineDef def)
        {
            var existing = GameObject.Find($"Machine_{def.id}");
            if (existing != null) return;

            var go = new GameObject($"Machine_{def.id}");
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;
            go.transform.SetParent(transform);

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
            go.transform.position = def.placementPosition;
            go.transform.localScale = def.placementScale;
            go.transform.SetParent(transform);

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
            go.transform.position = def.shelfPosition;
            go.transform.localScale = def.shelfScale;
            go.transform.SetParent(transform);

            var toolObj = ModelGenerator.CreateToolbox();
            toolObj.transform.SetParent(go.transform);
            toolObj.transform.localPosition = Vector3.zero;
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

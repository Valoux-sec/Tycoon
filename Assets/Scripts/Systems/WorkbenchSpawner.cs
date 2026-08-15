using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Shared workbench creation/configuration used both by the starting bench
    /// (IsometricSetup.CreateBench) and purchased benches (ShopVisuals).
    /// </summary>
    public static class WorkbenchSpawner
    {
        public static void EnsureBenchGeometry(GameObject benchGo)
        {
            if (benchGo.transform.Find("BenchModel") == null)
                ModelGenerator.CreateDetailedBench(benchGo);

            if (benchGo.transform.Find("ActiveDeviceIcon") == null)
            {
                var deviceIcon = new GameObject("ActiveDeviceIcon");
                deviceIcon.transform.SetParent(benchGo.transform);
                deviceIcon.transform.localPosition = new Vector3(0, 0.45f, 0);
            }
        }

        public static Buildings.Building EnsureBuildingComponent(GameObject benchGo, string benchId)
        {
            var building = benchGo.GetComponent<Buildings.Building>();
            if (building == null)
                building = benchGo.AddComponent<Buildings.Building>();
            building.SetBuildingId(benchId);
            return building;
        }

        public static void RestoreSavedBuildingState(Buildings.Building building)
        {
            var data = SaveManager.LastLoadedData;
            if (building == null || data == null || data.buildings == null) return;
            if (data.buildings.Find(saved => saved != null && saved.buildingId == building.BuildingId) != null)
                building.LoadState(data);
        }

        public static void RegisterBenchSystems(Buildings.Building building)
        {
            if (building == null) return;

            var bridge = Object.FindAnyObjectByType<WorkshopVisualBridge>();
            if (bridge != null)
                bridge.RegisterBench(building);

            var effects = Object.FindAnyObjectByType<WorkshopEffects>();
            if (effects != null)
                effects.RegisterBench(building);
        }
    }
}

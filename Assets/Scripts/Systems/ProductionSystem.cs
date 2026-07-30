using UnityEngine;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Handles discovery and central management of workshop building instances.
    /// </summary>
    public class ProductionSystem : MonoBehaviour
    {
        public static ProductionSystem Instance { get; private set; }

        private Building[] activeBuildings;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        private void Start()
        {
            FindActiveBuildings();
        }

        /// <summary>
        /// Scans the scene to list all available workstation buildings.
        /// </summary>
        public void FindActiveBuildings()
        {
            activeBuildings = FindObjectsByType<Building>();
            Debug.Log($"Production system discovered {activeBuildings.Length} active repair bench(es).");
        }

        /// <summary>
        /// Returns all buildings currently managed.
        /// </summary>
        public Building[] GetBuildings()
        {
            return activeBuildings;
        }
    }
}

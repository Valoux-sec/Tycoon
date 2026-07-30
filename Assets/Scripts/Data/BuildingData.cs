using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewBuildingData", menuName = "Tycoon/Building Data", order = 1)]
    public class BuildingData : ScriptableObject
    {
        [Header("Base Settings")]
        public string id;
        public string buildingName;
        public double baseCost = 10.0;
        public double baseProduction = 2.0;
        public float baseProductionTime = 5.0f; // Seconds

        [Header("Upgrade Formula")]
        [Tooltip("Cost multiplier per level (e.g. 1.2 for 20% increase)")]
        public double costMultiplier = 1.2;
        [Tooltip("How much production increases per level (flat base production)")]
        public double productionIncreasePerLevel = 2.0;
        [Tooltip("How much speed increases per level (reproduction cycle time reduction multiplier)")]
        public float speedIncreasePerLevel = 0.1f; // reduces production time by 10% per level

        [Header("Visuals")]
        public Sprite icon;
    }
}

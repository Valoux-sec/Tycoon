using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewModelData", menuName = "Tycoon/Repair Model", order = 3)]
    public class RepairModelData : ScriptableObject
    {
        public string modelId;
        public string modelName;
        public RepairCategoryData category;
        public double baseRepairCost = 5.0; // Material cost
        public double baseRepairReward = 15.0; // Selling price / labor reward
        public float baseRepairTime = 8.0f; // Base duration of repair
    }
}

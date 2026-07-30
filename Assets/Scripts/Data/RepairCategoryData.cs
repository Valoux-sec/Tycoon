using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewCategoryData", menuName = "Tycoon/Repair Category", order = 2)]
    public class RepairCategoryData : ScriptableObject
    {
        public string categoryId;
        public string categoryName;
        public Sprite icon;
    }
}

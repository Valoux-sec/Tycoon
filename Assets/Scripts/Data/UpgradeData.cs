using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewUpgradeData", menuName = "Tycoon/Upgrade Data", order = 9)]
    public class UpgradeData : ScriptableObject
    {
        public string id;
        public string upgradeName;
        [TextArea(3, 5)]
        public string description;
        public double cost;
        public Sprite icon;

        [Header("Bonuses")]
        [Tooltip("Speed multiplier (e.g. 0.2 means +20% faster, or -20% repair duration)")]
        public float speedMultiplierBonus = 0f;
        [Tooltip("Increases repair quality/reputation gain by flat percent (e.g. 0.1 = +10%)")]
        public float qualityBonus = 0f;

        [Header("Category Unlock")]
        public bool unlocksCategory;
        public DeviceCategory categoryToUnlock;
    }
}

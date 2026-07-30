using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    public enum DeviceCategory
    {
        Smartphone,
        Tablette,
        PC,
        Laptop,
        Console,
        TV,
        Drone,
        Smartwatch
    }

    [CreateAssetMenu(fileName = "NewDeviceData", menuName = "Tycoon/Device Data", order = 8)]
    public class DeviceData : ScriptableObject
    {
        public string deviceName;
        public DeviceCategory category;
        public string brand;
        [Range(1, 10)]
        public int difficulty = 1;
        public float baseRepairTime = 5.0f; // in seconds
        public double repairPrice = 50.0; // in euros
        public int xpReward = 10;
        public float reputationReward = 1.0f;
        public Sprite deviceSprite;
    }
}

using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewEmployeeData", menuName = "Tycoon/Employee Data", order = 4)]
    public class EmployeeData : ScriptableObject
    {
        public string id;
        public string roleId;
        public string employeeName;
        public int level = 1;
        public double dailyWage = 45.0; // Daily salary in Euros
        public float speedMultiplier = 1.0f; // Efficacy multiplier
        public float qualityBonus = 1.0f; // Quality multiplier (affects final satisfaction)
        public DeviceCategory specialization;
    }
}


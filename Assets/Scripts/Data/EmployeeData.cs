using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    /// <summary>
    /// The kind of role an employee occupies. Technicians staff workbenches and perform
    /// repairs; cashiers work the reception counter (intake of devices, phone calls,
    /// queue throughput). Hiring capacity is tracked separately for each type.
    /// </summary>
    public enum EmployeeRoleType
    {
        Technician = 0,
        Cashier = 1
    }

    [CreateAssetMenu(fileName = "NewEmployeeData", menuName = "Tycoon/Employee Data", order = 4)]
    public class EmployeeData : ScriptableObject
    {
        public string id;
        public string roleId;
        public EmployeeRoleType roleType = EmployeeRoleType.Technician;
        public string employeeName;
        public int level = 1;
        public double dailyWage = 45.0; // Daily salary in Euros
        public float speedMultiplier = 1.0f; // Efficacy multiplier
        public float qualityBonus = 1.0f; // Quality multiplier (affects final satisfaction)
        public DeviceCategory specialization;
    }
}


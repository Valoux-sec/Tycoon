using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewCustomerData", menuName = "Tycoon/Customer Data", order = 5)]
    public class CustomerData : ScriptableObject
    {
        public string customerName;
        public float patience = 60.0f; // Time in seconds before they leave
        public double budgetMultiplier = 1.0;
        public float reputationReward = 1.0f;
    }
}

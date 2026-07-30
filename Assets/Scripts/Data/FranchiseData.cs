using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewFranchiseData", menuName = "Tycoon/Franchise Data", order = 7)]
    public class FranchiseData : ScriptableObject
    {
        public string franchiseName;
        public double purchaseCost;
        public double passiveIncomeRate;
        public float passiveReputationRate;
    }
}

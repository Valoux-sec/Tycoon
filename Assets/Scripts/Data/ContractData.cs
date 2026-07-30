using UnityEngine;

namespace ElectronicsRepairTycoon.Data
{
    [CreateAssetMenu(fileName = "NewContractData", menuName = "Tycoon/Contract Data", order = 6)]
    public class ContractData : ScriptableObject
    {
        public string contractId;
        public string title;
        [TextArea(3, 5)]
        public string description;
        public int requiredRepairCount = 5; // e.g. 5 successful repairs
        public double financialReward = 250.0;
        public float reputationReward = 10.0f;
        public float timeLimit = 300.0f; // Seconds to complete
    }
}


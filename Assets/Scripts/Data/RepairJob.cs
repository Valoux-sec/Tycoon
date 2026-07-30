using System;

namespace ElectronicsRepairTycoon.Data
{
    public enum RepairState
    {
        Waiting,
        InProgress,
        Completed,
        Cancelled
    }

    [Serializable]
    public class RepairJob
    {
        public string jobId;
        public string customerId; // Linked back to customer
        public string deviceDataId; // Linked back to DeviceData ScriptableObject ID or name
        public float baseRepairTime;
        public float remainingRepairTime;
        public double repairPrice;
        public RepairState state;

        public RepairJob(string jobId, string customerId, string deviceDataId, float baseRepairTime, double price)
        {
            this.jobId = jobId;
            this.customerId = customerId;
            this.deviceDataId = deviceDataId;
            this.baseRepairTime = baseRepairTime;
            this.remainingRepairTime = baseRepairTime;
            this.repairPrice = price;
            this.state = RepairState.Waiting;
        }
    }
}

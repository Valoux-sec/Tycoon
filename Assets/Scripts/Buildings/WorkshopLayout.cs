using UnityEngine;

namespace ElectronicsRepairTycoon.Buildings
{
    /// <summary>
    /// Holds reference coordinates/Transforms for key areas in the workshop.
    /// Used by client and technician characters for 2D movement navigation.
    /// </summary>
    public class WorkshopLayout : MonoBehaviour
    {
        public static WorkshopLayout Instance { get; private set; }

        [Header("Waypoints")]
        public Transform entrancePoint;
        public Transform counterPoint;
        public Transform exitPoint;
        public Transform repairBenchPoint;
        
        [Header("Waiting Seats")]
        public Transform[] waitingSeats;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        /// <summary>
        /// Gets an empty seat position or a fallback near the waiting area.
        /// </summary>
        public Transform GetWaitingSeat(int index)
        {
            if (waitingSeats == null || waitingSeats.Length == 0) return counterPoint;
            return waitingSeats[index % waitingSeats.Length];
        }
    }
}

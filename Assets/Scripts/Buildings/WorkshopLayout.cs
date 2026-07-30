using UnityEngine;
using System.Collections.Generic;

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

        // Track which seat indices are currently occupied
        private HashSet<int> occupiedSeats = new HashSet<int>();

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
        /// Returns the first unoccupied seat's transform, or counterPoint if none available.
        /// Marks the seat as occupied.
        /// </summary>
        public Transform OccupyNextFreeSeat()
        {
            if (waitingSeats == null || waitingSeats.Length == 0)
                return counterPoint;

            for (int i = 0; i < waitingSeats.Length; i++)
            {
                if (!occupiedSeats.Contains(i))
                {
                    occupiedSeats.Add(i);
                    return waitingSeats[i];
                }
            }

            return counterPoint; // fallback
        }

        /// <summary>
        /// Releases a seat index so another client can use it.
        /// </summary>
        public void ReleaseSeat(Transform seat)
        {
            if (waitingSeats == null) return;
            for (int i = 0; i < waitingSeats.Length; i++)
            {
                if (waitingSeats[i] == seat)
                {
                    occupiedSeats.Remove(i);
                    break;
                }
            }
        }

        // Legacy method kept for compatibility — occupiedSeats tracking is the new approach
        public Transform GetWaitingSeat(int index)
        {
            if (waitingSeats == null || waitingSeats.Length == 0) return counterPoint;
            return waitingSeats[index % waitingSeats.Length];
        }
    }
}

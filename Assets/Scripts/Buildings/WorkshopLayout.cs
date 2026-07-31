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

        [Header("Queue Positions (in front of counter)")]
        public Transform[] queuePositions;

        // Track which seat indices are currently occupied
        private HashSet<int> occupiedSeats = new HashSet<int>();
        private HashSet<int> occupiedQueue = new HashSet<int>();

        private bool queueInitialized;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        private void Update()
        {
            // Defer queue creation to first frame so counterPoint has its final position
            // (IsometricSetup.Start moves it AFTER our Awake).
            if (!queueInitialized && (queuePositions == null || queuePositions.Length == 0))
            {
                if (counterPoint == null) return; // not ready yet
                queueInitialized = true;
                AutoCreateQueuePositions();
            }
        }

        /// <summary>
        /// Creates queue positions in front of the counter automatically.
        /// Positions are spaced 0.8 units apart along the negative Z axis (toward entrance).
        /// </summary>
        private void AutoCreateQueuePositions()
        {
            if (counterPoint == null) return; // still not ready

            int queueCount = 5;
            queuePositions = new Transform[queueCount];

            Vector3 basePos = counterPoint.position;

            for (int i = 0; i < queueCount; i++)
            {
                var go = new GameObject($"QueuePos_{i}");
                go.transform.SetParent(transform);
                // Queue in front of counter (negative Z = toward entrance)
                go.transform.position = basePos + new Vector3(0, 0, -1.2f - i * 0.8f);
                queuePositions[i] = go.transform;
            }

            Debug.Log($"[WorkshopLayout] Auto-created {queueCount} queue positions in front of counter at {basePos}.");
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
                    Debug.Log($"[Dbg][Queue] OccupyNextFreeSeat -> index {i} ({waitingSeats[i].name}), occupied now {occupiedSeats.Count}/{waitingSeats.Length}");
                    return waitingSeats[i];
                }
            }

            Debug.Log($"[Dbg][Queue] OccupyNextFreeSeat: no free seat, fallback to counter");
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
                    Debug.Log($"[Dbg][Queue] ReleaseSeat index {i}, occupied now {occupiedSeats.Count}/{waitingSeats.Length}");
                    break;
                }
            }
        }

        /// <summary>Returns the first free queue position, or null if the queue is full.</summary>
        public Transform OccupyNextFreeQueue()
        {
            if (queuePositions == null || queuePositions.Length == 0)
                return null;

            for (int i = 0; i < queuePositions.Length; i++)
            {
                if (!occupiedQueue.Contains(i))
                {
                    occupiedQueue.Add(i);
                    Debug.Log($"[Dbg][Queue] OccupyNextFreeQueue -> index {i}, occupied now {occupiedQueue.Count}/{queuePositions.Length}");
                    return queuePositions[i];
                }
            }

            Debug.Log($"[Dbg][Queue] OccupyNextFreeQueue: queue FULL ({occupiedQueue.Count}/{queuePositions.Length})");
            return null; // queue full
        }

        /// <summary>Releases a queue position.</summary>
        public void ReleaseQueue(Transform pos)
        {
            if (queuePositions == null) return;
            for (int i = 0; i < queuePositions.Length; i++)
            {
                if (queuePositions[i] == pos)
                {
                    occupiedQueue.Remove(i);
                    Debug.Log($"[Dbg][Queue] ReleaseQueue index {i}, occupied now {occupiedQueue.Count}/{queuePositions.Length}");
                    break;
                }
            }
        }

        /// <summary>Reset queue occupancy to the first N positions (call after advancing queue).</summary>
        public void ResetQueueOccupancy(int count)
        {
            occupiedQueue.Clear();
            int limit = Mathf.Min(count, queuePositions != null ? queuePositions.Length : 0);
            for (int i = 0; i < limit; i++)
                occupiedQueue.Add(i);
            Debug.Log($"[Dbg][Queue] ResetQueueOccupancy({count}) -> first {limit} slots occupied");
        }

        // Legacy method kept for compatibility — occupiedSeats tracking is the new approach
        public Transform GetWaitingSeat(int index)
        {
            if (waitingSeats == null || waitingSeats.Length == 0) return counterPoint;
            return waitingSeats[index % waitingSeats.Length];
        }
    }
}

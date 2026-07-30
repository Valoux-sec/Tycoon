using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Distributes delta ticks to registered ITickable objects, controlling the logic tick-rate.
    /// </summary>
    public class TimeManager : MonoBehaviour
    {
        public static TimeManager Instance { get; private set; }

        private List<ITickable> tickables = new List<ITickable>();

        [Header("Speed Settings")]
        [Tooltip("Game time speed multiplier (1.0 = normal, 2.0 = fast, etc.)")]
        public float timeMultiplier = 1.0f;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        private void Update()
        {
            float deltaTime = Time.deltaTime * timeMultiplier;
            
            // Safe iteration over list which might be modified during ticks
            for (int i = tickables.Count - 1; i >= 0; i--)
            {
                if (tickables[i] != null)
                {
                    tickables[i].Tick(deltaTime);
                }
            }
        }

        /// <summary>
        /// Registers a tickable system to receive updates.
        /// </summary>
        public void RegisterTickable(ITickable tickable)
        {
            if (!tickables.Contains(tickable))
            {
                tickables.Add(tickable);
            }
        }

        /// <summary>
        /// Unregisters a tickable system from updates.
        /// </summary>
        public void UnregisterTickable(ITickable tickable)
        {
            tickables.Remove(tickable);
        }
    }
}

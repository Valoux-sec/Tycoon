using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Central access to the scene's main camera. Per-frame code (donut billboard,
    /// inspection taps, occlusion) must use this instead of Camera.main, which
    /// allocates on every lookup.
    /// </summary>
    public static class SceneCamera
    {
        private static Camera cached;

        /// <summary>
        /// The main camera, cached and re-resolved only when the cached reference is
        /// missing or inactive (e.g. swapped by setup or disabled at runtime).
        /// </summary>
        public static Camera Main
        {
            get
            {
                if (cached == null || !cached.gameObject.activeInHierarchy)
                    cached = Camera.main;
                return cached;
            }
        }

        /// <summary>
        /// Clears the cache so the next access re-resolves the main camera.
        /// </summary>
        public static void Invalidate()
        {
            cached = null;
        }
    }
}

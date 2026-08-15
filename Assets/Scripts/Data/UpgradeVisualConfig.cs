using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Data
{
    /// <summary>
    /// Visual override for a single workbench tier, used by the upgrade showcase scene.
    /// The base runtime look stays authoritative (tier.tierColor + drawer); this config
    /// lets the design scene tune the model (color + accessories) per tier without
    /// touching gameplay data.
    /// </summary>
    [Serializable]
    public class WorkbenchVisualOverride
    {
        public string tierId;
        public Color tierColor = new Color(0.55f, 0.5f, 0.42f);
        public bool showDrawer = true;
        public bool showLamp;
        public bool showMonitor;
        public bool showToolShelf;
        public GameObject benchPrefab;
    }

    /// <summary>
    /// Persisted visual preferences for the upgrade showcase (Assets/Resources).
    /// Loaded at runtime by Resources.Load("UpgradeVisualConfig") so the baker and the
    /// showcase window share the same asset.
    /// </summary>
    [CreateAssetMenu(fileName = "UpgradeVisualConfig", menuName = "Tycoon/Upgrade Visual Config", order = 110)]
    public class UpgradeVisualConfig : ScriptableObject
    {
        public List<WorkbenchVisualOverride> workbenchOverrides = new List<WorkbenchVisualOverride>();

        private static UpgradeVisualConfig cached;

        public static UpgradeVisualConfig Load()
        {
            if (cached == null)
                cached = Resources.Load<UpgradeVisualConfig>("UpgradeVisualConfig");
            return cached;
        }

        public static void ClearCache()
        {
            cached = null;
        }

        public WorkbenchVisualOverride GetOrCreateWorkbenchOverride(string tierId)
        {
            var existing = GetWorkbenchOverride(tierId);
            if (existing != null) return existing;

            existing = new WorkbenchVisualOverride { tierId = tierId };
            if (workbenchOverrides == null) workbenchOverrides = new List<WorkbenchVisualOverride>();
            workbenchOverrides.Add(existing);
            return existing;
        }

        public WorkbenchVisualOverride GetWorkbenchOverride(string tierId)
        {
            if (workbenchOverrides == null) return null;
            foreach (var entry in workbenchOverrides)
            {
                if (entry != null && entry.tierId == tierId)
                    return entry;
            }
            return null;
        }

        /// <summary>
        /// Applies the saved visual override to a runtime workbench. When the tier has an
        /// exported benchPrefab (full geometry exported from the upgrade showcase), that
        /// prefab replaces the procedural BenchModel entirely. Otherwise the tier color +
        /// accessory toggles are reapplied on the procedural model, falling back to the
        /// tier's default color + drawer when the config has no entry.
        /// </summary>
        public static void ApplyWorkbenchVisual(GameObject root, string tierId, Color fallbackColor)
        {
            if (root == null) return;

            var config = Load();
            var entry = config != null ? config.GetWorkbenchOverride(tierId) : null;

            if (entry != null && entry.benchPrefab != null)
            {
                ApplyBenchPrefab(root, entry.benchPrefab);
                return;
            }

            var options = ModelGenerator.BenchModelOptions.Default();
            if (entry != null)
            {
                options.topColor = entry.tierColor;
                options.showDrawer = entry.showDrawer;
                options.showLamp = entry.showLamp;
                options.showMonitor = entry.showMonitor;
                options.showToolShelf = entry.showToolShelf;
            }
            else
            {
                options.topColor = fallbackColor;
            }

            ModelGenerator.ApplyBenchOptions(root, options);
        }

        private static void ApplyBenchPrefab(GameObject root, GameObject prefab)
        {
            // Destroy every existing BenchModel child, not just the first Find match.
            // Destroy is deferred to end of frame, so when this runs twice in the same
            // frame (OnWorkbenchUpgraded + OnProgressionChanged both call it), the second
            // call must destroy the freshly-instantiated model too, otherwise models pile up.
            foreach (Transform child in root.transform)
            {
                if (child != null && child.name == "BenchModel")
                    UnityEngine.Object.Destroy(child.gameObject);
            }

            var instance = UnityEngine.Object.Instantiate(prefab, root.transform);
            instance.name = "BenchModel";
            instance.transform.localPosition = Vector3.zero;
            instance.transform.localRotation = Quaternion.identity;
            // localScale is intentionally NOT reset: each tier prefab carries its own
            // hand-tuned scale from the showcase (e.g. a desk squashed to bench proportions).
        }
    }
}

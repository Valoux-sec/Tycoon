using System;
using System.Collections.Generic;
using UnityEngine;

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
    }
}

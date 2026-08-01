using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// A bench action offered by the inspection flow. Purchase = occupy a free slot with a
    /// new Basique workbench; Upgrade = raise an owned bench to its next tier. The tier is
    /// the WorkbenchDef being applied (tier 0 for a purchase, the next tier for an upgrade).
    /// </summary>
    public class InspectionTarget
    {
        public enum Kind { Purchase, Upgrade }

        public Kind kind;
        public string benchId;
        public WorkbenchDef tier;
        public Vector3 position;
        public double cost;
        public string title;
        public string description;
        public string actionLabel;

        public static InspectionTarget ForPurchase(ProgressionManager pm, WorkbenchSlotDef slot)
        {
            if (pm?.content == null || slot == null || pm.content.workbenchTiers == null) return null;
            var tier = pm.content.workbenchTiers.Count > 0 ? pm.content.workbenchTiers[0] : null;
            if (tier == null) return null;
            return new InspectionTarget
            {
                kind = Kind.Purchase,
                benchId = slot.id,
                tier = tier,
                position = IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.GetWorkbenchPosition(slot.id)
                    : slot.placementPosition,
                cost = pm.content.newWorkbenchCost,
                title = $"Nouveau : {tier.name}",
                description = tier.description,
                actionLabel = "ACHETER"
            };
        }

        public static InspectionTarget ForUpgrade(ProgressionManager pm, string benchId, WorkbenchSlotDef slot)
        {
            if (pm == null || slot == null) return null;
            var next = pm.GetNextWorkbenchTier(benchId);
            if (next == null) return null;
            return new InspectionTarget
            {
                kind = Kind.Upgrade,
                benchId = benchId,
                tier = next,
                position = IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.GetWorkbenchPosition(slot.id)
                    : slot.placementPosition,
                cost = next.cost,
                title = $"Améliorer {benchId} → {next.name}",
                description = next.description,
                actionLabel = "AMÉLIORER"
            };
        }
    }
}

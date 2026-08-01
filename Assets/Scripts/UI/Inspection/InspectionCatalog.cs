using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Builds and keeps fresh the world-space ImprovementAnchors for every bench action.
    /// For each slot: an owned bench below max tier gets an upgrade anchor; a free slot gets
    /// a purchase anchor only while the shop still has bench capacity (GetMaxWorkbenches), so
    /// anchors for later rooms do not float outside the current shop.
    /// </summary>
    public class InspectionCatalog : MonoBehaviour
    {
        private readonly Dictionary<string, ImprovementAnchor> anchors = new Dictionary<string, ImprovementAnchor>();

        private void Start()
        {
            Rebuild();
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged += Rebuild;
                ProgressionManager.Instance.OnShopLevelChanged += OnShopLevelChanged;
            }
        }

        private void OnDestroy()
        {
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged -= Rebuild;
                ProgressionManager.Instance.OnShopLevelChanged -= OnShopLevelChanged;
            }
        }

        private void OnShopLevelChanged(int levelIndex)
        {
            Rebuild();
        }

        private void Rebuild()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            var keep = new HashSet<string>();
            foreach (var slot in pm.content.workbenchSlots)
            {
                if (slot == null) continue;
                keep.Add(slot.id);

                InspectionTarget target = null;
                if (pm.IsWorkbenchOwned(slot.id))
                {
                    if (!pm.IsWorkbenchMaxLevel(slot.id))
                        target = InspectionTarget.ForUpgrade(pm, slot.id, slot);
                }
                else if (pm.GetWorkbenchCount() < pm.GetMaxWorkbenches())
                {
                    target = InspectionTarget.ForPurchase(pm, slot);
                }

                if (target != null)
                {
                    if (!anchors.TryGetValue(slot.id, out var anchor))
                    {
                        anchor = CreateAnchor(target);
                        anchors.Add(slot.id, anchor);
                    }
                    else if (anchor != null)
                    {
                        anchor.Setup(target);
                    }
                }
                else
                {
                    RemoveAnchor(slot.id);
                }
            }

            var stale = new List<string>();
            foreach (var id in anchors.Keys)
                if (!keep.Contains(id)) stale.Add(id);
            foreach (var id in stale) RemoveAnchor(id);
        }

        private ImprovementAnchor CreateAnchor(InspectionTarget target)
        {
            var go = new GameObject($"ImprovementAnchor_{target.benchId}");
            go.transform.SetParent(transform);
            var anchor = go.AddComponent<ImprovementAnchor>();
            anchor.Setup(target);

            var collider = go.AddComponent<BoxCollider>();
            collider.center = new Vector3(0, 0.4f, 0);
            collider.size = new Vector3(2.6f, 0.9f, 1.3f);

            CreateMarker(go.transform, target);
            return anchor;
        }

        private static void CreateMarker(Transform parent, InspectionTarget target)
        {
            var disc = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            disc.name = "AnchorMarker";
            disc.transform.SetParent(parent, false);
            disc.transform.localPosition = new Vector3(0, 0.04f, 0);
            disc.transform.localScale = new Vector3(2.3f, 0.01f, 1.15f);

            var capsule = disc.GetComponent<Collider>();
            if (capsule != null) Destroy(capsule);

            var renderer = disc.GetComponent<MeshRenderer>();
            Color c = target.tier != null ? target.tier.tierColor : new Color(0.3f, 0.85f, 1f);
            c.a = 0.35f;
            renderer.material = GhostPreview.CreateGhostMaterial(c);
        }

        private void RemoveAnchor(string id)
        {
            if (!anchors.TryGetValue(id, out var anchor)) return;
            anchors.Remove(id);
            if (anchor != null) Destroy(anchor.gameObject);
        }
    }
}

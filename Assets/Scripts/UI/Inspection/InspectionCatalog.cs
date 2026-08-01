using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Builds and keeps fresh the world-space ImprovementAnchors for every purchasable
    /// improvement. MVP: workbenches only. An anchor is visible when the bench is not yet
    /// purchased AND the shop still has bench capacity (GetMaxWorkbenches), so anchors for
    /// later rooms do not float outside the current shop.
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
            foreach (var bench in pm.content.workbenches)
            {
                keep.Add(bench.id);
                if (ShouldShow(pm, bench))
                {
                    if (!anchors.TryGetValue(bench.id, out var anchor))
                    {
                        anchor = CreateAnchor(bench);
                        anchors.Add(bench.id, anchor);
                    }
                }
                else
                {
                    RemoveAnchor(bench.id);
                }
            }

            var stale = new List<string>();
            foreach (var id in anchors.Keys)
                if (!keep.Contains(id)) stale.Add(id);
            foreach (var id in stale) RemoveAnchor(id);
        }

        private static bool ShouldShow(ProgressionManager pm, WorkbenchDef bench)
        {
            if (pm.IsPurchased(bench.id)) return false;
            if (pm.GetWorkbenchCount() >= pm.GetMaxWorkbenches()) return false;
            return true;
        }

        private ImprovementAnchor CreateAnchor(WorkbenchDef def)
        {
            var go = new GameObject($"ImprovementAnchor_{def.id}");
            go.transform.SetParent(transform);
            var anchor = go.AddComponent<ImprovementAnchor>();
            anchor.Setup(def);

            var collider = go.AddComponent<BoxCollider>();
            collider.center = new Vector3(0, 0.4f, 0);
            collider.size = new Vector3(2.6f, 0.9f, 1.3f);

            CreateMarker(go.transform, def);
            return anchor;
        }

        private static void CreateMarker(Transform parent, WorkbenchDef def)
        {
            var disc = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            disc.name = "AnchorMarker";
            disc.transform.SetParent(parent, false);
            disc.transform.localPosition = new Vector3(0, 0.04f, 0);
            disc.transform.localScale = new Vector3(2.3f, 0.01f, 1.15f);

            var capsule = disc.GetComponent<Collider>();
            if (capsule != null) Destroy(capsule);

            var renderer = disc.GetComponent<MeshRenderer>();
            renderer.material = GhostPreview.CreateGhostMaterial(new Color(0.3f, 0.85f, 1f, 0.35f));
        }

        private void RemoveAnchor(string id)
        {
            if (!anchors.TryGetValue(id, out var anchor)) return;
            anchors.Remove(id);
            if (anchor != null) Destroy(anchor.gameObject);
        }
    }
}

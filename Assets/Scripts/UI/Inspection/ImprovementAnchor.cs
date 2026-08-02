using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// World-space tap target for a bench action (buy a new bench or upgrade an owned one).
    /// Positioned by InspectionCatalog at the slot position and hit-tested by
    /// InspectionInput. The marker child is purely visual; the BoxCollider lives on this
    /// root GameObject.
    /// </summary>
    public class ImprovementAnchor : MonoBehaviour
    {
        public InspectionTarget Target { get; private set; }

        private Transform tracked;
        private Vector3 visualOffset;
        private bool resolvedLogged;

        public void Setup(InspectionTarget target)
        {
            Target = target;
            tracked = IsometricSetup.Instance != null
                ? IsometricSetup.Instance.ResolveWorkbenchTransform(target.benchId)
                : null;
            visualOffset = ResolveVisualOffset();
            transform.position = target.position;
            Debug.Log($"[Dbg][Anchor] Setup {target.benchId} tracked={(tracked != null ? tracked.name : "null")} offset={visualOffset} targetPos={target.position}");
        }

        private void Update()
        {
            if (Target == null) return;

            if (tracked == null && IsometricSetup.Instance != null)
            {
                tracked = IsometricSetup.Instance.ResolveWorkbenchTransform(Target.benchId);
                visualOffset = ResolveVisualOffset();
            }

            if (tracked != null)
            {
                Vector3 p = tracked.position + visualOffset;
                p.y = Target.position.y;
                transform.position = p;
                if (!resolvedLogged)
                {
                    resolvedLogged = true;
                    Debug.Log($"[Dbg][Anchor] {Target.benchId} suit {tracked.name} position={p}");
                }
            }
        }

        private Vector3 ResolveVisualOffset()
        {
            if (tracked == null) return Vector3.zero;
            var model = tracked.Find("BenchModel");
            if (model != null)
                return model.position - tracked.position;
            return Vector3.zero;
        }
    }
}

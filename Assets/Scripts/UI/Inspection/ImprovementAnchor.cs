using UnityEngine;
using ElectronicsRepairTycoon.Data;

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

        public void Setup(InspectionTarget target)
        {
            Target = target;
            transform.position = target.position;
        }
    }
}

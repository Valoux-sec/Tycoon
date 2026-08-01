using UnityEngine;
using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// World-space tap target for an improvement (workbench for now). Positioned by
    /// InspectionCatalog at the WorkbenchDef.placementPosition and hit-tested by
    /// InspectionInput. The marker child is purely visual; the BoxCollider lives on this
    /// root GameObject.
    /// </summary>
    public class ImprovementAnchor : MonoBehaviour
    {
        public WorkbenchDef Def { get; private set; }

        public void Setup(WorkbenchDef def)
        {
            Def = def;
            transform.position = def.placementPosition;
        }
    }
}

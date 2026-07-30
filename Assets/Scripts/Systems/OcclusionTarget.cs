using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public class OcclusionTarget : MonoBehaviour
    {
        private void Start()
        {
            if (OcclusionManager.Instance != null)
                OcclusionManager.Instance.RegisterTarget(transform);
        }

        private void OnDestroy()
        {
            if (OcclusionManager.Instance != null)
                OcclusionManager.Instance.UnregisterTarget(transform);
        }
    }
}

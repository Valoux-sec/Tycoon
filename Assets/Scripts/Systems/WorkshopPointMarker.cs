using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopPointMarker : MonoBehaviour
    {
        [SerializeField] private bool initialized;
        [SerializeField] private Color gizmoColor = new Color(0.2f, 0.8f, 1f, 0.85f);
        [SerializeField] private float gizmoRadius = 0.18f;

        public bool IsInitialized => initialized;

        public void MarkInitialized()
        {
            initialized = true;
        }

        private void OnDrawGizmos()
        {
            Gizmos.color = gizmoColor;
            Gizmos.DrawWireSphere(transform.position, gizmoRadius);
            Gizmos.DrawLine(transform.position, transform.position + transform.forward * gizmoRadius * 2f);
        }
    }
}

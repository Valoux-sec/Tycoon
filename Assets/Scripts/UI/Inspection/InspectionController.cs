using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Central coordinator of the mobile inspection flow: locks the camera on an
    /// improvement anchor, shows the ghost preview and the fixed HUD, then either performs
    /// the bench action (buy a new bench / upgrade an owned bench) or closes back to free
    /// camera mode.
    /// </summary>
    public class InspectionController : MonoBehaviour
    {
        public static InspectionController Instance { get; private set; }
        public bool IsInspecting { get; private set; }
        public InspectionTarget CurrentTarget { get; private set; }

        private CameraController cameraController;
        private GhostPreview ghost;
        private InspectionHUD hud;

        private void Awake()
        {
            Instance = this;
        }

        private void OnDestroy()
        {
            if (Instance == this) Instance = null;
        }

        private void Start()
        {
        }

        public static void EnsureCreated()
        {
        }

        public void BeginInspection(InspectionTarget target)
        {
        }

        public void CloseInspection()
        {
            IsInspecting = false;
            CurrentTarget = null;
        }

        public void TryPurchase()
        {
        }
    }
}

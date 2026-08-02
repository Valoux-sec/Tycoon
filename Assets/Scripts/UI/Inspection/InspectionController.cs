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
            if (Camera.main != null)
                cameraController = Camera.main.GetComponent<CameraController>();
            ghost = gameObject.AddComponent<GhostPreview>();
            hud = gameObject.AddComponent<InspectionHUD>();
            gameObject.AddComponent<InspectionCatalog>();
            gameObject.AddComponent<InspectionInput>();
            gameObject.AddComponent<TopBarHUD>();
        }

        public static void EnsureCreated()
        {
            if (FindAnyObjectByType<InspectionController>() != null) return;
            var go = new GameObject("InspectionController");
            go.AddComponent<InspectionController>();
        }

        public void BeginInspection(InspectionTarget target)
        {
            if (IsInspecting || target == null) return;
            IsInspecting = true;
            CurrentTarget = target;

            if (cameraController != null)
            {
                cameraController.SetInteractionLocked(true);
                Vector3 focusPosition = IsometricSetup.Instance != null
                    ? IsometricSetup.Instance.ResolveWorkbenchVisualPosition(target.benchId)
                    : target.position;
                if (focusPosition == Vector3.zero)
                    focusPosition = target.position;
                cameraController.FocusOn(focusPosition, 8.5f);
            }

            ghost.Show(target);
            hud.Show(target);
        }

        public void CloseInspection()
        {
            if (!IsInspecting) return;
            IsInspecting = false;
            CurrentTarget = null;

            cameraController?.SetInteractionLocked(false);
            ghost.Hide();
            hud.Hide();
        }

        public void TryPurchase()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null || CurrentTarget == null) return;

            bool success = CurrentTarget.kind == InspectionTarget.Kind.Purchase
                ? pm.PurchaseWorkbench()
                : pm.UpgradeWorkbench(CurrentTarget.benchId);

            if (success)
            {
                IsInspecting = false;
                CurrentTarget = null;
                cameraController?.SetInteractionLocked(false);
                hud.Hide();
                ghost.PlayBuildAnimation();
            }
            else
            {
                hud.ShowFeedback("Fonds insuffisants pour cet établissement.");
            }
        }
    }
}

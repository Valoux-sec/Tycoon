using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Central coordinator of the mobile inspection flow: locks the camera on an
    /// improvement anchor, shows the ghost preview and the fixed HUD, then either buys the
    /// improvement (construction animation + unlock) or closes back to free camera mode.
    /// </summary>
    public class InspectionController : MonoBehaviour
    {
        public static InspectionController Instance { get; private set; }
        public bool IsInspecting { get; private set; }
        public WorkbenchDef CurrentDef { get; private set; }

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

        public void BeginInspection(WorkbenchDef def)
        {
            if (IsInspecting || def == null) return;
            IsInspecting = true;
            CurrentDef = def;

            if (cameraController != null)
            {
                cameraController.SetInteractionLocked(true);
                cameraController.FocusOn(def.placementPosition, 8.5f);
            }

            ghost.Show(def);
            hud.Show(def);
        }

        public void CloseInspection()
        {
            if (!IsInspecting) return;
            IsInspecting = false;
            CurrentDef = null;

            cameraController?.SetInteractionLocked(false);
            ghost.Hide();
            hud.Hide();
        }

        public void TryPurchase()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null || CurrentDef == null) return;

            if (pm.PurchaseWorkbench(CurrentDef.id))
            {
                IsInspecting = false;
                CurrentDef = null;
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

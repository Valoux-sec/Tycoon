using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.EnhancedTouch;
using ElectronicsRepairTycoon.Systems;
using Touch = UnityEngine.InputSystem.EnhancedTouch.Touch;
using TouchPhase = UnityEngine.InputSystem.TouchPhase;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Tap detection for the inspection mode. A tap on an ImprovementAnchor opens the
    /// inspection; a tap anywhere else while inspecting (but not on UI) closes it.
    /// </summary>
    public class InspectionInput : MonoBehaviour
    {
        private Camera cam;
        private bool touchEnabled;
        private PointerEventData cachedPointerData;
        private List<RaycastResult> cachedRaycastResults;

        private void OnEnable()
        {
            EnhancedTouchSupport.Enable();
            touchEnabled = true;
        }

        private void OnDisable()
        {
            if (touchEnabled)
            {
                EnhancedTouchSupport.Disable();
                touchEnabled = false;
            }
        }

        private void Start()
        {
            cam = SceneCamera.Main;
        }

        private void Update()
        {
            if (cam == null) cam = SceneCamera.Main;
            if (cam == null) return;

            bool tapped = false;
            Vector2 screenPos = default;
            if (touchEnabled)
            {
                foreach (var t in Touch.activeTouches)
                {
                    if (t.phase == TouchPhase.Began)
                    {
                        tapped = true;
                        screenPos = t.screenPosition;
                        break;
                    }
                }
            }
            if (!tapped && Mouse.current != null && Mouse.current.leftButton.wasPressedThisFrame)
            {
                tapped = true;
                screenPos = Mouse.current.position.ReadValue();
            }

            if (!tapped) return;
            if (IsOverUI(screenPos)) return;

            var controller = InspectionController.Instance;
            if (controller != null && controller.IsInspecting)
            {
                controller.CloseInspection();
                return;
            }

            Ray ray = cam.ScreenPointToRay(screenPos);
            var hits = Physics.RaycastAll(ray, 500f);
            ImprovementAnchor best = null;
            float bestDistance = float.MaxValue;
            foreach (var hit in hits)
            {
                var anchor = hit.collider.GetComponentInParent<ImprovementAnchor>();
                if (anchor == null) continue;
                if (hit.distance < bestDistance)
                {
                    bestDistance = hit.distance;
                    best = anchor;
                }
            }

            if (best != null)
            {
                RoomHUDController.Instance?.Hide();
                controller?.BeginInspection(best.Target);
            }
        }

        private bool IsOverUI(Vector2 screenPos)
        {
            if (EventSystem.current == null) return false;
            if (cachedPointerData == null)
                cachedPointerData = new PointerEventData(EventSystem.current);
            if (cachedRaycastResults == null)
                cachedRaycastResults = new List<RaycastResult>();

            cachedPointerData.position = screenPos;
            cachedRaycastResults.Clear();
            EventSystem.current.RaycastAll(cachedPointerData, cachedRaycastResults);
            return cachedRaycastResults.Count > 0;
        }
    }
}

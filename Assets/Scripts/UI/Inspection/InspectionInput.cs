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
        }

        private void OnDisable()
        {
        }

        private void Start()
        {
            cam = SceneCamera.Main;
        }

        private void Update()
        {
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

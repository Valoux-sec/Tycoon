using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using ElectronicsRepairTycoon.UI.Inspection;

namespace ElectronicsRepairTycoon.Systems
{
    public sealed class RoomInteractionController : MonoBehaviour
    {
        private Camera cam;
        private PointerEventData pointerData;
        private readonly List<RaycastResult> uiHits = new List<RaycastResult>();

        private void Start()
        {
            cam = SceneCamera.Main;
        }

        private void Update()
        {
            if (cam == null) cam = SceneCamera.Main;
            if (cam == null) return;

            bool tapped = false;
            Vector2 screenPosition = default;
            if (Touchscreen.current != null && Touchscreen.current.primaryTouch.press.wasPressedThisFrame)
            {
                tapped = true;
                screenPosition = Touchscreen.current.primaryTouch.position.ReadValue();
            }
            if (!tapped && Mouse.current != null && Mouse.current.leftButton.wasPressedThisFrame)
            {
                tapped = true;
                screenPosition = Mouse.current.position.ReadValue();
            }

            if (!tapped || IsOverUi(screenPosition)) return;
            if (RoomHUDController.Instance == null) return;

            Ray ray = cam.ScreenPointToRay(screenPosition);
            var hits = Physics.RaycastAll(ray, 500f, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Collide);
            RoomInteractionAnchor roomAnchor = null;
            float roomDistance = float.MaxValue;
            foreach (var hit in hits)
            {
                var candidateRoom = hit.collider.GetComponentInParent<RoomInteractionAnchor>();
                if (candidateRoom == null || hit.distance >= roomDistance) continue;
                roomDistance = hit.distance;
                roomAnchor = candidateRoom;
            }

            if (roomAnchor != null)
                RoomHUDController.Instance.ShowRoom(roomAnchor.RoomId);
        }

        private bool IsOverUi(Vector2 screenPosition)
        {
            if (EventSystem.current == null) return false;
            if (pointerData == null)
                pointerData = new PointerEventData(EventSystem.current);
            pointerData.position = screenPosition;
            uiHits.Clear();
            EventSystem.current.RaycastAll(pointerData, uiHits);
            return uiHits.Count > 0;
        }
    }
}

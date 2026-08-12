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

            if (!tapped) return;

            var roomHud = RoomHUDController.Instance;
            if (roomHud != null && roomHud.IsVisible)
            {
                if (!roomHud.IsPointerOverHud(screenPosition))
                    roomHud.Hide();
                return;
            }

            if (IsOverUi(screenPosition) || roomHud == null) return;

            Ray ray = cam.ScreenPointToRay(screenPosition);
            var hits = Physics.RaycastAll(ray, 500f, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Collide);
            string roomId = null;
            float roomDistance = float.MaxValue;
            foreach (var hit in hits)
            {
                var candidateAnchor = hit.collider.GetComponentInParent<RoomInteractionAnchor>();
                var candidateModule = hit.collider.GetComponentInParent<RoomModule>();
                string candidateRoomId = candidateAnchor != null && !string.IsNullOrEmpty(candidateAnchor.RoomId)
                    ? candidateAnchor.RoomId
                    : candidateModule != null ? candidateModule.RoomId : null;
                if (string.IsNullOrEmpty(candidateRoomId) || hit.distance >= roomDistance) continue;
                roomDistance = hit.distance;
                roomId = candidateRoomId;
            }

            if (!string.IsNullOrEmpty(roomId))
                RoomHUDController.Instance.ShowRoom(roomId);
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

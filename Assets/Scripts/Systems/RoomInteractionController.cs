using System.Collections.Generic;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.UI;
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

            if (roomHud == null)
            {
                Debug.Log("[Dbg][Room] Tap ignoré : RoomHUDController.Instance est null.");
                return;
            }
            if (IsOverUi(screenPosition))
            {
                string hitNames = string.Join(" | ", uiHits.ConvertAll(DescribeHit));
                Debug.Log($"[Dbg][Room] Tap ignoré : sur l'UI à {screenPosition} ({uiHits.Count} hit(s)) : {hitNames}");
                return;
            }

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

            if (string.IsNullOrEmpty(roomId))
            {
                string hitInfo = string.Join(" | ", System.Array.ConvertAll(hits, h =>
                {
                    var c = h.collider;
                    string trigger = c != null && c.isTrigger ? "trigger" : "solid";
                    string path = c != null ? GetPath(c.transform) : "null";
                    return $"{path}@{trigger}";
                }));
                string anchors = string.Join(" | ", System.Array.ConvertAll(
                    UnityEngine.Object.FindObjectsByType<RoomInteractionAnchor>(),
                    a => $"{GetPath(a.transform)}+{a.RoomId}"));
                Debug.Log($"[Dbg][Room] Tap sur le monde à {screenPosition} : aucune pièce trouvée ({hits.Length} hit(s) physique : {hitInfo}). Anchors: {anchors}");
            }
            else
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

        private string DescribeHit(RaycastResult hit)
        {
            var go = hit.gameObject;
            string canvasInfo = "none";
            float scale = 0f;
            string rectInfo = string.Empty;
            var graphic = hit.module != null ? (Graphic)hit.module.GetComponent<Graphic>() : null;
            if (go != null)
            {
                var targetGraphic = go.GetComponent<Graphic>();
                var usedGraphic = targetGraphic != null ? targetGraphic : graphic;
                if (usedGraphic != null && usedGraphic.canvas != null)
                {
                    var targetCanvas = usedGraphic.canvas;
                    canvasInfo = $"{targetCanvas.name}/{targetCanvas.renderMode}";
                    scale = targetCanvas.scaleFactor;
                    var rt = usedGraphic.rectTransform;
                    var corners = new Vector3[4];
                    rt.GetWorldCorners(corners);
                    var min = RectTransformUtility.WorldToScreenPoint(targetCanvas.worldCamera, corners[0]);
                    var max = RectTransformUtility.WorldToScreenPoint(targetCanvas.worldCamera, corners[2]);
                    rectInfo = $"rect=({min.x:F0},{min.y:F0})-({max.x:F0},{max.y:F0})";
                }
            }
            string path = go != null ? GetPath(go.transform) : "null";
            return $"{path}@{canvasInfo} scale={scale:F2} {rectInfo}";
        }

        private static string GetPath(Transform t)
        {
            string path = t.name;
            while (t.parent != null)
            {
                t = t.parent;
                path = t.name + "/" + path;
            }
            return path;
        }
    }
}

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
        private readonly RaycastHit[] hitBuffer = new RaycastHit[32];
        private const bool DEBUG_LOGS = false;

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
                if (DEBUG_LOGS) Debug.Log("[Dbg][Room] Tap ignored : RoomHUDController.Instance is null.");
                return;
            }
            if (IsOverUi(screenPosition))
            {
                if (DEBUG_LOGS)
                {
                    string hitNames = string.Join(" | ", uiHits.ConvertAll(DescribeHit));
                    Debug.Log($"[Dbg][Room] Tap ignored : on UI at {screenPosition} ({uiHits.Count} hit(s)) : {hitNames}");
                }
                return;
            }

            int hitCount = Physics.RaycastNonAlloc(cam.ScreenPointToRay(screenPosition), hitBuffer, 500f, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Collide);
            string roomId = null;
            float roomDistance = float.MaxValue;
            for (int i = 0; i < hitCount; i++)
            {
                var hit = hitBuffer[i];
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
                if (DEBUG_LOGS)
                {
                    string hitInfo = "";
                    for (int i = 0; i < hitCount; i++)
                    {
                        var c = hitBuffer[i].collider;
                        string trigger = c != null && c.isTrigger ? "trigger" : "solid";
                        string path = c != null ? GetPath(c.transform) : "null";
                        hitInfo += $"{path}@{trigger} | ";
                    }
                    Debug.Log($"[Dbg][Room] Tap on world at {screenPosition} : no room found ({hitCount} hit(s)) : {hitInfo}");
                }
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

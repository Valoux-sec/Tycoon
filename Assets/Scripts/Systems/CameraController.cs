using System.Collections.Generic;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.EnhancedTouch;
using UnityEngine.EventSystems;
using Touch = UnityEngine.InputSystem.EnhancedTouch.Touch;
using TouchPhase = UnityEngine.InputSystem.TouchPhase;

namespace ElectronicsRepairTycoon.Systems
{
    public class CameraController : MonoBehaviour
    {
        [Header("Pan")]
        [SerializeField] private float panSpeed = 0.5f;
        [SerializeField] private float panBorderSize = 20f;
        [SerializeField] private bool edgeScroll = false;

        [Header("Zoom")]
        [SerializeField] private float zoomSpeed = 1f;
        [SerializeField] private float wheelZoomPerNotch = 6f;
        [SerializeField] private float minSize = 3f;
        [SerializeField] private float maxSize = 20f;

        [Header("Drag")]
        [SerializeField] private bool dragPan = true;
        [SerializeField] private float dragSmoothTime = 0.08f; // SmoothDamp time for wave-free dragging

        [Header("Touch")]
        [SerializeField] private float pinchZoomSpeed = 0.01f;

        private Camera cam;
        private Vector3 dragOrigin;
        private Vector3 dragVelocity; // SmoothDamp velocity
        private bool isDragging;
        private Mouse mouse;
        private Touchscreen touchscreen;
        private bool touchEnabled;
        private Vector2 prevTouch1;
        private float prevPinchDist;

        private Vector3 targetCameraPos; // Target position for smooth interpolation
        private float targetOrthoSize;   // Target orthographic size for smooth zoom
        private bool interactionLocked;  // While true, pan/zoom/drag are disabled (inspection mode)

        private PointerEventData cachedPointerData;
        private List<RaycastResult> cachedRaycastResults;

        private void Awake()
        {
            cam = GetComponent<Camera>();
            if (cam == null) cam = Camera.main;
            mouse = Mouse.current;
            touchscreen = Touchscreen.current;
            edgeScroll = false;
            targetCameraPos = transform.position;
            targetOrthoSize = cam != null ? cam.orthographicSize : 7.5f;
        }

        private void OnEnable()
        {
            if (Touchscreen.current != null)
            {
                EnhancedTouchSupport.Enable();
                touchEnabled = true;
            }
        }

        private void OnDisable()
        {
            if (touchEnabled)
            {
                EnhancedTouchSupport.Disable();
                touchEnabled = false;
            }
        }

        private void Update()
        {
            if (cam == null || !cam.orthographic) return;

            if (!interactionLocked)
            {
                if (touchEnabled && Touch.activeTouches.Count > 0)
                    HandleTouch();
                else if (mouse != null)
                {
                    HandleZoom();
                    HandleDrag();
                    HandleEdgeScroll();
                }
            }

            transform.position = Vector3.SmoothDamp(transform.position, targetCameraPos, ref dragVelocity, dragSmoothTime);

            if (!Mathf.Approximately(cam.orthographicSize, targetOrthoSize))
            {
                cam.orthographicSize = Mathf.Lerp(cam.orthographicSize, targetOrthoSize, 8f * Time.deltaTime);
            }
        }

        private void HandleTouch()
        {
            if (Touch.activeTouches.Count == 1)
            {
                var t = Touch.activeTouches[0];

                if (t.phase == TouchPhase.Began)
                {
                    if (IsTouchOverUI(t.screenPosition))
                    {
                        isDragging = false;
                    }
                    else
                    {
                        isDragging = true;
                        dragOrigin = GetWorldPos(t.screenPosition);
                    }
                }
                else if (t.phase == TouchPhase.Moved && isDragging)
                {
                    Vector3 current = GetWorldPos(t.screenPosition);
                    Vector3 move = dragOrigin - current;
                    move.y = 0;
                    targetCameraPos += move;
                    dragOrigin = current;
                }
                else if (t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled)
                {
                    isDragging = false;
                }

                prevTouch1 = t.screenPosition;
            }
            else if (Touch.activeTouches.Count == 2)
            {
                isDragging = false;
                var t1 = Touch.activeTouches[0];
                var t2 = Touch.activeTouches[1];
                float dist = Vector2.Distance(t1.screenPosition, t2.screenPosition);

                if (prevPinchDist > 0 && Mathf.Abs(dist - prevPinchDist) > 0.01f)
                {
                    Vector2 midpoint = (t1.screenPosition + t2.screenPosition) * 0.5f;
                    float oldSize = cam.orthographicSize;
                    float newSize = Mathf.Clamp(
                        oldSize - (dist - prevPinchDist) * pinchZoomSpeed,
                        minSize,
                        maxSize
                    );
                    if (!Mathf.Approximately(newSize, oldSize))
                    {
                        Vector3 worldBefore = GetWorldPos(midpoint);
                        cam.orthographicSize = newSize;
                        targetOrthoSize = newSize;
                        Vector3 worldAfter = GetWorldPos(midpoint);

                        Vector3 delta = worldBefore - worldAfter;
                        delta.y = 0;
                        targetCameraPos += delta;
                    }
                }

                prevPinchDist = dist;
                prevTouch1 = t1.screenPosition;
            }
            else
            {
                prevPinchDist = 0;
            }
        }

        private void HandleZoom()
        {
            if (mouse == null) return;
            float scroll = mouse.scroll.ReadValue().y;
            if (Mathf.Abs(scroll) < 0.001f) return;

            float notches = scroll * 0.008333f;
            float oldSize = cam.orthographicSize;
            float newSize = Mathf.Clamp(
                oldSize - notches * wheelZoomPerNotch * zoomSpeed,
                minSize,
                maxSize
            );
            if (Mathf.Approximately(newSize, oldSize)) return;

            Vector3 worldBefore = GetMouseWorldPos();
            cam.orthographicSize = newSize;
            targetOrthoSize = newSize;
            Vector3 worldAfter = GetMouseWorldPos();

            Vector3 delta = worldBefore - worldAfter;
            delta.y = 0;
            targetCameraPos += delta;
        }

        private void HandleDrag()
        {
            if (!dragPan || mouse == null) return;

            bool leftDown = mouse.leftButton.wasPressedThisFrame;
            bool middleDown = mouse.middleButton.wasPressedThisFrame;
            bool leftUp = mouse.leftButton.wasReleasedThisFrame;
            bool middleUp = mouse.middleButton.wasReleasedThisFrame;

            if (leftDown || middleDown)
            {
                if (IsPointerOverUI()) return;
                dragOrigin = GetMouseWorldPos();
                isDragging = true;
            }

            if (leftUp && !mouse.middleButton.isPressed)
                isDragging = false;
            if (middleUp)
                isDragging = false;

            if (isDragging)
            {
                Vector3 current = GetMouseWorldPos();
                Vector3 delta = dragOrigin - current;
                delta.y = 0;
                // Dead zone: filter out single-frame pixel jitter without being "sticky".
                if (delta.magnitude > 0.01f)
                {
                    targetCameraPos += delta;
                }
                dragOrigin = current;
            }
        }

        private void HandleEdgeScroll()
        {
            if (!edgeScroll || mouse == null) return;
            if (isDragging) return;

            Vector2 mousePos = mouse.position.ReadValue();
            Vector3 move = Vector3.zero;

            if (mousePos.x < panBorderSize) move.x -= 1;
            if (mousePos.x > Screen.width - panBorderSize) move.x += 1;
            if (mousePos.y < panBorderSize) move.z -= 1;
            if (mousePos.y > Screen.height - panBorderSize) move.z += 1;

            if (move.magnitude > 0.01f)
            {
                move = Quaternion.Euler(0, -45, 0) * move.normalized;
                targetCameraPos += move * panSpeed * cam.orthographicSize * Time.deltaTime;
            }
        }

        private Vector3 GetMouseWorldPos()
        {
            if (mouse == null) return Vector3.zero;
            Ray ray = cam.ScreenPointToRay(mouse.position.ReadValue());
            float t = -ray.origin.y / ray.direction.y;
            return ray.GetPoint(t);
        }

        /// <summary>True when the pointer is over a UI element (drag pan must not start there).</summary>
        private bool IsPointerOverUI()
        {
            if (EventSystem.current == null) return false;
            if (Pointer.current != null && EventSystem.current.IsPointerOverGameObject(Pointer.current.deviceId))
                return true;
            return EventSystem.current.IsPointerOverGameObject();
        }

        /// <summary>True when the touch position hits a UI element (pan must not start there).</summary>
        private bool IsTouchOverUI(Vector2 screenPos)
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

        private Vector3 GetWorldPos(Vector2 screenPos)
        {
            Ray ray = cam.ScreenPointToRay(screenPos);
            float t = -ray.origin.y / ray.direction.y;
            return ray.GetPoint(t);
        }

        /// <summary>
        /// Position an isometric camera must sit at so that its view ray hits <paramref name="focus"/>
        /// at ground level. A camera parked at the world origin looks far outside the room.
        /// </summary>
        public static Vector3 FramePosition(Vector3 focus, float tiltAngle, float yawAngle, float height)
        {
            Vector3 forward = Quaternion.Euler(tiltAngle, yawAngle, 0) * Vector3.forward;
            float drop = Mathf.Max(0.001f, -forward.y);
            return focus - forward * (height / drop);
        }

        public void ResetPosition()
        {
            Vector3 euler = transform.rotation.eulerAngles;
            targetCameraPos = FramePosition(Vector3.zero, euler.x, euler.y, 10f);
            transform.position = targetCameraPos;
            cam.orthographicSize = 7.5f;
            targetOrthoSize = cam.orthographicSize;
            dragVelocity = Vector3.zero;
        }

        /// <summary>
        /// While locked, the camera ignores all pan/zoom/drag input. Used by the
        /// inspection mode so the view stays framed on the improvement being previewed.
        /// </summary>
        public void SetInteractionLocked(bool locked)
        {
            interactionLocked = locked;
            if (locked) isDragging = false;
        }

        /// <summary>
        /// Smoothly move the camera to frame <paramref name="focus"/> at the given zoom,
        /// keeping the current altitude so the framing feels consistent with manual panning.
        /// </summary>
        public void FocusOn(Vector3 focus, float orthoSize)
        {
            Vector3 euler = transform.rotation.eulerAngles;
            float height = Mathf.Max(0.001f, transform.position.y);
            targetCameraPos = FramePosition(focus, euler.x, euler.y, height);
            targetOrthoSize = Mathf.Clamp(orthoSize, minSize, maxSize);
            dragVelocity = Vector3.zero;
        }
    }
}

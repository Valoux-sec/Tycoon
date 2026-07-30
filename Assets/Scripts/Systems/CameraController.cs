using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.EnhancedTouch;
using Touch = UnityEngine.InputSystem.EnhancedTouch.Touch;
using TouchPhase = UnityEngine.InputSystem.TouchPhase;

namespace ElectronicsRepairTycoon.Systems
{
    public class CameraController : MonoBehaviour
    {
        [Header("Pan")]
        [SerializeField] private float panSpeed = 0.5f;
        [SerializeField] private float panBorderSize = 20f;
        [SerializeField] private bool edgeScroll = true;

        [Header("Zoom")]
        [SerializeField] private float zoomSpeed = 1f;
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
        private Vector2 prevTouch2;
        private float prevPinchDist;

        private Vector3 targetCameraPos; // Target position for smooth interpolation

        private void Awake()
        {
            cam = GetComponent<Camera>();
            if (cam == null) cam = Camera.main;
            mouse = Mouse.current;
            touchscreen = Touchscreen.current;
            targetCameraPos = transform.position;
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

            if (touchEnabled)
                HandleTouch();
            else if (mouse != null)
            {
                HandleZoom();
                HandleDrag();
                HandleEdgeScroll();
            }
        }

        private void HandleTouch()
        {
            if (Touch.activeTouches.Count == 1)
            {
                var t = Touch.activeTouches[0];
                Vector2 delta = t.screenPosition - (isDragging ? prevTouch1 : t.screenPosition);

                if (t.phase == TouchPhase.Began)
                {
                    isDragging = true;
                    dragOrigin = GetWorldPos(t.screenPosition);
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

                if (prevPinchDist > 0)
                {
                    float delta = dist - prevPinchDist;
                    cam.orthographicSize = Mathf.Clamp(
                        cam.orthographicSize - delta * pinchZoomSpeed,
                        minSize,
                        maxSize
                    );
                }

                prevPinchDist = dist;
                prevTouch1 = t1.screenPosition;
                prevTouch2 = t2.screenPosition;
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
            if (Mathf.Abs(scroll) > 1f)
            {
                cam.orthographicSize = Mathf.Clamp(
                    cam.orthographicSize - Mathf.Sign(scroll) * zoomSpeed * 0.5f,
                    minSize,
                    maxSize
                );
            }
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

            // Apply smooth interpolation to the actual camera position
            transform.position = Vector3.SmoothDamp(transform.position, targetCameraPos, ref dragVelocity, dragSmoothTime);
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

        private Vector3 GetWorldPos(Vector2 screenPos)
        {
            Ray ray = cam.ScreenPointToRay(screenPos);
            float t = -ray.origin.y / ray.direction.y;
            return ray.GetPoint(t);
        }

        public void ResetPosition()
        {
            targetCameraPos = new Vector3(0, 10, 0);
            transform.position = targetCameraPos;
            cam.orthographicSize = 7.5f;
            dragVelocity = Vector3.zero;
        }
    }
}

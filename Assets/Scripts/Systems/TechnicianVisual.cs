using UnityEngine;
using UnityEngine.UI;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public enum TechVisualState
    {
        Idle,
        Walking,
        Repairing
    }

    public class TechnicianVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.5f;
        [SerializeField] private Building targetBench;
        [SerializeField] private GameObject benchDeviceModel;

        private TechVisualState currentState = TechVisualState.Idle;
        private Vector3 targetDestination;
        private Vector3 idlePosition;
        private CharacterAnimator3D animator;
        private Transform benchDeviceIconParent;
        private string lastAssignedBenchId;

        // Unique employee id + personal offset so each tech stands at a different spot near their bench.
        private string employeeId;
        private Vector3 benchOffset = Vector3.zero;

        // ── Donut progress ring ──────────────────────────────────────
        private GameObject ringCanvas;
        private Image ringFill;
        private Building progressSubscribedBench;

        public TechVisualState CurrentState => currentState;
        public string EmployeeId => employeeId;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        /// <summary>Forces a bench assignment at spawn (avoids one-frame fallback walk).</summary>
        public void SetTargetBench(Building bench)
        {
            targetBench = bench;
            idlePosition = bench.transform.position + benchOffset;
            idlePosition.y = 0f;
            targetDestination = idlePosition;
            lastAssignedBenchId = bench.BuildingId;
        }

        /// <summary>
        /// Called by WorkshopVisualBridge after spawning. Links this visual to an employee
        /// and sets a unique offset so multiple techs don't stand on the same spot.
        /// </summary>
        public void Initialize(string empId, Vector3 offset)
        {
            employeeId = empId;
            benchOffset = offset;
        }

        private void Start()
        {
            // Preserve idle position if already set by SetTargetBench at spawn time.
            if (lastAssignedBenchId == null)
            {
                idlePosition = transform.position;
                targetDestination = idlePosition;
            }

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            CreateProgressRing();
        }

        private void Update()
        {
            // Resolve assigned bench (only re-search when assignment changes or bench is null)
            if (!string.IsNullOrEmpty(employeeId) && EmployeeManager.Instance != null)
            {
                string assignedBenchId = EmployeeManager.Instance.GetBenchAssignedToEmployee(employeeId);
                if (assignedBenchId != lastAssignedBenchId || targetBench == null)
                {
                    lastAssignedBenchId = assignedBenchId;
                    targetBench = null;
                    if (!string.IsNullOrEmpty(assignedBenchId))
                    {
                        var allBenches = FindObjectsByType<Building>();
                        foreach (var b in allBenches)
                        {
                            if (b.BuildingId == assignedBenchId) { targetBench = b; break; }
                        }
                    }
                }
            }

            // Fallback: if no bench assigned yet (free agent), grab any bench.
            if (targetBench == null)
                targetBench = FindAnyObjectByType<Building>();

            // Keep progress ring subscribed to the right bench
            if (targetBench != progressSubscribedBench)
            {
                if (progressSubscribedBench != null)
                    progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
                progressSubscribedBench = targetBench;
                if (progressSubscribedBench != null)
                    progressSubscribedBench.OnRepairProgressChanged += OnProgressChanged;
            }

            if (targetBench == null) return;

            bool isRepairing = targetBench.ActiveJob != null;

            // Keep the device icon synced with the assigned bench.
            if (benchDeviceIconParent == null || !benchDeviceIconParent.IsChildOf(targetBench.transform))
            {
                // Clean up old device model when switching benches.
                if (benchDeviceModel != null)
                {
                    Destroy(benchDeviceModel);
                    benchDeviceModel = null;
                }
                benchDeviceIconParent = targetBench.transform.Find("ActiveDeviceIcon");
            }

            // Each technician walks to their own bench (plus a personal offset) instead of a shared waypoint.
            // Always stay on the ground (y=0).
            idlePosition.y = 0f;
            if (isRepairing)
            {
                targetDestination = targetBench.transform.position + benchOffset;
                targetDestination.y = 0f;
            }
            else
            {
                targetDestination = idlePosition;
            }

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            float distanceToTarget = Vector3.Distance(transform.position, targetDestination);

            if (distanceToTarget > 0.1f)
            {
                SetState(TechVisualState.Walking);
            }
            else if (isRepairing)
            {
                Vector3 pos = targetBench.transform.position + benchOffset;
                pos.y = 0f;
                idlePosition = pos;
                SetState(TechVisualState.Repairing);
            }
            else
            {
                SetState(TechVisualState.Idle);
            }

            UpdateBenchDevice();
        }

        private void SetState(TechVisualState newState)
        {
            if (currentState == newState) return;
            currentState = newState;

            if (animator == null) return;

            switch (newState)
            {
                case TechVisualState.Idle:
                    animator.State = CharAnimState.Idle;
                    break;
                case TechVisualState.Walking:
                    animator.State = CharAnimState.Walk;
                    break;
                case TechVisualState.Repairing:
                    animator.State = CharAnimState.Repair;
                    break;
            }

            // Hide ring when leaving Repairing state; it reappears on first progress tick
            if (ringCanvas != null && newState != TechVisualState.Repairing)
                ringCanvas.SetActive(false);
        }

        private void UpdateBenchDevice()
        {
            bool hasJob = targetBench != null && targetBench.ActiveJob != null;

            if (hasJob)
            {
                if (benchDeviceModel == null || !benchDeviceModel.activeInHierarchy)
                {
                    if (benchDeviceIconParent != null)
                    {
                        string cat = "Smartphone";
                        if (CustomerManager.Instance != null)
                        {
                            var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                            if (dev != null) cat = dev.category.ToString();
                        }
                        benchDeviceModel = ModelGenerator.CreateDeviceModel(cat);
                        benchDeviceModel.transform.SetParent(benchDeviceIconParent);
                        benchDeviceModel.transform.localPosition = Vector3.zero;
                        benchDeviceModel.transform.localScale = Vector3.one;
                    }
                }

                if (benchDeviceModel != null && CustomerManager.Instance != null)
                {
                    var dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                    if (dev != null)
                    {
                        var renderers = benchDeviceModel.GetComponentsInChildren<MeshRenderer>();
                        foreach (var mr in renderers)
                        {
                            if (mr.sharedMaterial != null && mr.sharedMaterial.color.r < 0.2f && mr.sharedMaterial.color.g < 0.2f && mr.sharedMaterial.color.b < 0.2f)
                                continue;
                            var mat = mr.material;
                            mat.color = GetCategoryColor(dev.category);
                        }
                    }
                }
            }
            else
            {
                if (benchDeviceModel != null)
                {
                    Destroy(benchDeviceModel);
                    benchDeviceModel = null;
                }
            }
        }

        private Color GetCategoryColor(DeviceCategory category)
        {
            switch (category)
            {
                case DeviceCategory.Smartphone: return new Color(0.1f, 0.5f, 0.9f);
                case DeviceCategory.Laptop: return new Color(0.05f, 0.4f, 0.85f);
                case DeviceCategory.Console: return new Color(0.0f, 0.7f, 0.4f);
                case DeviceCategory.PC: return new Color(0.6f, 0.3f, 0.8f);
                case DeviceCategory.TV: return new Color(0.9f, 0.2f, 0.2f);
                case DeviceCategory.Drone: return new Color(0.3f, 0.7f, 0.7f);
                case DeviceCategory.Smartwatch: return new Color(0.2f, 0.8f, 0.5f);
                case DeviceCategory.Tablette: return new Color(0.7f, 0.4f, 0.6f);
                default: return new Color(0.2f, 0.6f, 1.0f);
            }
        }

        // ═══════════════════════════════════════════════════════════════
        // DONUT PROGRESS RING (world-space UI above technician head)
        // ═══════════════════════════════════════════════════════════════

        private void CreateProgressRing()
        {
            var canvasGo = new GameObject("ProgressRing", typeof(Canvas));
            canvasGo.transform.SetParent(transform);
            canvasGo.transform.localPosition = new Vector3(0, 0.85f, 0);
            canvasGo.transform.localRotation = Quaternion.identity;

            var canvas = canvasGo.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.WorldSpace;
            var rt = canvasGo.GetComponent<RectTransform>();
            float ringDiameter = 0.25f;
            rt.sizeDelta = new Vector2(ringDiameter, ringDiameter);

            // Generate ring textures (small: 64x64 looks crisp at this size)
            int texSize = 64;
            float thickness = 0.18f;
            var bgTex = GenerateRingTexture(texSize, thickness, new Color(0.1f, 0.1f, 0.12f, 0.85f));
            var fillTex = GenerateRingTexture(texSize, thickness, new Color(0.15f, 0.85f, 0.25f, 1f));

            // Background ring (always visible when canvas is active)
            var bgGo = new GameObject("RingBg", typeof(Image));
            bgGo.transform.SetParent(canvasGo.transform, false);
            var bgImg = bgGo.GetComponent<Image>();
            bgImg.sprite = Sprite.Create(bgTex, new Rect(0, 0, texSize, texSize), Vector2.one * 0.5f);
            bgImg.raycastTarget = false;

            // Fill ring (radial)
            var fillGo = new GameObject("RingFill", typeof(Image));
            fillGo.transform.SetParent(canvasGo.transform, false);
            ringFill = fillGo.GetComponent<Image>();
            ringFill.sprite = Sprite.Create(fillTex, new Rect(0, 0, texSize, texSize), Vector2.one * 0.5f);
            ringFill.type = Image.Type.Filled;
            ringFill.fillMethod = Image.FillMethod.Radial360;
            ringFill.fillOrigin = (int)Image.Origin360.Top;
            ringFill.fillAmount = 0f;
            ringFill.raycastTarget = false;

            ringCanvas = canvasGo;
            ringCanvas.SetActive(false);
        }

        private void OnProgressChanged(float current, float max)
        {
            if (ringFill != null && max > 0.001f)
            {
                float pct = Mathf.Clamp01(current / max);
                ringFill.fillAmount = pct;
                // Only show the ring once there's actual progress (never empty)
                if (ringCanvas != null && pct > 0f)
                    ringCanvas.SetActive(true);
            }
        }

        /// <summary>Creates a ring (donut) texture procedurally.</summary>
        private static Texture2D GenerateRingTexture(int size, float thickness, Color color)
        {
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, false);
            float center = size * 0.5f;
            float outerR = center - 2f;
            float innerR = outerR * (1f - thickness);
            var pixels = new Color[size * size];
            for (int y = 0; y < size; y++)
            {
                for (int x = 0; x < size; x++)
                {
                    float dx = x - center;
                    float dy = y - center;
                    float dist = Mathf.Sqrt(dx * dx + dy * dy);
                    // Smooth edges with anti-aliasing
                    float alpha = 1f;
                    if (dist > outerR + 1f) alpha = 0f;
                    else if (dist > outerR - 1f) alpha = (outerR + 1f - dist) * 0.5f;
                    else if (dist < innerR - 1f) alpha = 0f;
                    else if (dist < innerR + 1f) alpha = (dist - innerR + 1f) * 0.5f;
                    else alpha = 1f;
                    pixels[y * size + x] = new Color(color.r, color.g, color.b, color.a * alpha);
                }
            }
            tex.SetPixels(pixels);
            tex.Apply();
            return tex;
        }

        private void OnDestroy()
        {
            if (progressSubscribedBench != null)
                progressSubscribedBench.OnRepairProgressChanged -= OnProgressChanged;
        }
    }
}

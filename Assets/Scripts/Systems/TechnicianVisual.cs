using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.Systems
{
    public enum TechVisualState
    {
        Idle,
        Walking,
        Repairing
    }

    /// <summary>
    /// Handles visual movement, animations, and repair interactions of the technician.
    /// </summary>
    public class TechnicianVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.5f;
        [SerializeField] private Building targetBench;
        [SerializeField] private SpriteRenderer targetBenchDeviceIcon; // Displays current device being repaired

        private TechVisualState currentState = TechVisualState.Idle;
        private Vector3 targetDestination;
        private Vector3 idlePosition;
        private float animationTimer = 0f;

        public TechVisualState CurrentState => currentState;

        public void SetDeviceIcon(SpriteRenderer icon)
        {
            targetBenchDeviceIcon = icon;
        }

        private void Start()
        {
            idlePosition = transform.position;
            targetDestination = idlePosition;

            // Automatically find target repair bench in scene if not assigned
            if (targetBench == null)
            {
                targetBench = FindAnyObjectByType<Building>();
            }

            // Automatically find active device icon on the repair bench if not assigned
            if (targetBenchDeviceIcon == null)
            {
                Transform benchIcon = GameObject.Find("RepairBenchVisual")?.transform.Find("ActiveDeviceIcon");
                if (benchIcon != null)
                {
                    targetBenchDeviceIcon = benchIcon.GetComponent<SpriteRenderer>();
                }
            }
        }

        private void Update()
        {
            if (targetBench == null) return;

            bool isRepairing = targetBench.ActiveJob != null;

            // Determine target destination based on workstation activity
            if (isRepairing)
            {
                targetDestination = WorkshopLayout.Instance.repairBenchPoint.position;
            }
            else
            {
                targetDestination = idlePosition;
            }

            // Move towards target destination
            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            float distanceToTarget = Vector3.Distance(transform.position, targetDestination);

            if (distanceToTarget > 0.1f)
            {
                currentState = TechVisualState.Walking;
            }
            else
            {
                if (isRepairing)
                {
                    currentState = TechVisualState.Repairing;
                    DoRepairAnimation();
                }
                else
                {
                    currentState = TechVisualState.Idle;
                    // Reset sprite local rotation/scale to original
                    transform.localRotation = Quaternion.identity;
                    transform.localScale = Vector3.one;
                }
            }

            // Update Device Icon Display on Bench
            UpdateBenchDeviceIcon();
        }

        /// <summary>
        /// Simple wobble animation while working to simulate a real repair bench activity.
        /// </summary>
        private void DoRepairAnimation()
        {
            animationTimer += Time.deltaTime * 10f;
            float angle = Mathf.Sin(animationTimer) * 12f; // Wobble back and forth
            transform.localRotation = Quaternion.Euler(0, 0, angle);

            float scaleFactor = 1.0f + Mathf.PingPong(Time.time * 2f, 0.15f);
            transform.localScale = new Vector3(scaleFactor, scaleFactor, 1f);
        }

        /// <summary>
        /// Displays/Hides the active device sprite on the repair bench.
        /// </summary>
        private void UpdateBenchDeviceIcon()
        {
            if (targetBenchDeviceIcon == null) return;

            if (targetBench != null && targetBench.ActiveJob != null)
            {
                targetBenchDeviceIcon.enabled = true;
                
                if (CustomerManager.Instance != null)
                {
                    DeviceData dev = CustomerManager.Instance.FindDeviceDataByName(targetBench.ActiveJob.deviceDataId);
                    if (dev != null)
                    {
                        if (dev.deviceSprite != null)
                        {
                            targetBenchDeviceIcon.sprite = dev.deviceSprite;
                            targetBenchDeviceIcon.color = Color.white;
                        }
                        else
                        {
                            // Procedural fallback representing the device category
                            targetBenchDeviceIcon.sprite = GetCategoryFallbackSprite(dev.category);
                            targetBenchDeviceIcon.color = GetCategoryColor(dev.category);
                        }
                    }
                }
            }
            else
            {
                targetBenchDeviceIcon.enabled = false;
            }
        }

        private Sprite GetCategoryFallbackSprite(DeviceCategory category)
        {
            Texture2D tex = new Texture2D(16, 24);
            // Draw device border
            for (int y = 0; y < 24; y++)
            {
                for (int x = 0; x < 16; x++)
                {
                    bool border = (x == 0 || x == 15 || y == 0 || y == 23);
                    tex.SetPixel(x, y, border ? Color.white : new Color(0.2f, 0.2f, 0.2f, 0.8f));
                }
            }

            // Draw screen for smartphone/tablets
            if (category == DeviceCategory.Smartphone || category == DeviceCategory.Tablette)
            {
                for (int y = 3; y < 21; y++)
                {
                    for (int x = 2; x < 14; x++)
                    {
                        tex.SetPixel(x, y, new Color(0.1f, 0.7f, 1f));
                    }
                }
            }
            tex.Apply();
            return Sprite.Create(tex, new Rect(0, 0, 16, 24), new Vector2(0.5f, 0.5f));
        }

        private Color GetCategoryColor(DeviceCategory category)
        {
            switch (category)
            {
                case DeviceCategory.Smartphone: return Color.green;
                case DeviceCategory.Laptop: return Color.yellow;
                case DeviceCategory.Console: return new Color(1f, 0.5f, 0f);
                case DeviceCategory.PC: return Color.cyan;
                default: return Color.white;
            }
        }
    }
}

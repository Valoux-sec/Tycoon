using UnityEngine;
using UnityEngine.UI;
using TMPro;
using System.Collections;
using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.Systems
{
    /// <summary>
    /// Donut-shaped progress indicator that floats above a character or object.
    /// Features: billboard, smooth fill, appear/disappear animations, center icon, completion flash.
    /// </summary>
    public class DonutProgressIndicator : MonoBehaviour
    {
        [Header("Dimensions")]
        [SerializeField] private float outerDiameter = 0.45f;
        [SerializeField] private float ringThicknessRatio = 0.42f; // 42% of outer radius

        [Header("Colors")]
        [SerializeField] private Color bgColor = new Color(0.1f, 0.1f, 0.12f, 0.75f);
        [SerializeField] private Color fillColor = new Color(0.15f, 0.55f, 1f, 1f); // Bright blue
        [SerializeField] private Color completeColor = new Color(0.15f, 0.85f, 0.25f, 1f); // Green

        [Header("Animation")]
        [SerializeField] private float appearDuration = 0.3f;
        [SerializeField] private float completionHoldDuration = 0.5f;
        [SerializeField] private float fadeOutDuration = 0.2f;

        [Header("Height Above Object")]
        [SerializeField] private float heightOffset = 1.2f;

        // Internal state
        private Canvas ringCanvas;
        private RectTransform canvasRt;
        private Image bgRing;
        private Image fillRing;
        private TextMeshProUGUI centerIcon;
        private CanvasGroup canvasGroup;

        private Coroutine activeAnim;
        private bool isShown;
        private bool isCompleting;
        private Camera cacheCamera;

        // ── Icon map (text abbreviations — LiberationSans does NOT support emoji) ─
        private static readonly string[] CategoryIcons = {
            "PH",  // Smartphone
            "TB",  // Tablet
            "PC",  // PC
            "LT",  // Laptop
            "CS",  // Console
            "TV",  // TV
            "DR",  // Drone
            "WT"   // Smartwatch
        };

        private void Awake()
        {
            CreateVisuals();
        }

        private void CreateVisuals()
        {
            // ── Root Canvas ──────────────────────────────────────────
            var go = new GameObject("DonutCanvas", typeof(Canvas));
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0, heightOffset, 0);
            go.transform.localRotation = Quaternion.identity;

            ringCanvas = go.GetComponent<Canvas>();
            ringCanvas.renderMode = RenderMode.WorldSpace;

            canvasRt = go.GetComponent<RectTransform>();
            canvasRt.sizeDelta = new Vector2(outerDiameter, outerDiameter);

            // ── Canvas Group (for alpha animation) ───────────────────
            canvasGroup = go.AddComponent<CanvasGroup>();
            canvasGroup.alpha = 0f;
            canvasGroup.interactable = false;
            canvasGroup.blocksRaycasts = false;

            // ── Generate ring textures ───────────────────────────────
            int texSize = 64;
            float outerR = texSize * 0.5f - 2f;
            float innerR = outerR * (1f - ringThicknessRatio);

            var bgTex = GenerateRingTexture(texSize, outerR, innerR, bgColor);
            var fillTex = GenerateRingTexture(texSize, outerR, innerR, Color.white);

            // ── Background ring ──────────────────────────────────────
            var bgGo = new GameObject("RingBg", typeof(Image));
            bgGo.transform.SetParent(go.transform, false);
            bgRing = bgGo.GetComponent<Image>();
            bgRing.sprite = Sprite.Create(bgTex, new Rect(0, 0, texSize, texSize), Vector2.one * 0.5f);
            bgRing.raycastTarget = false;
            FitRingRect(bgRing.rectTransform);
            StoreTexture(bgTex, true);

            // ── Fill ring (radial) ──────────────────────────────────
            var fillGo = new GameObject("RingFill", typeof(Image));
            fillGo.transform.SetParent(go.transform, false);
            fillRing = fillGo.GetComponent<Image>();
            fillRing.sprite = Sprite.Create(fillTex, new Rect(0, 0, texSize, texSize), Vector2.one * 0.5f);
            fillRing.type = Image.Type.Filled;
            fillRing.fillMethod = Image.FillMethod.Radial360;
            fillRing.fillOrigin = (int)Image.Origin360.Top;
            fillRing.fillClockwise = true;
            fillRing.fillAmount = 0f;
            fillRing.raycastTarget = false;
            fillRing.color = fillColor;
            FitRingRect(fillRing.rectTransform);
            StoreTexture(fillTex, false);

            // ── Center icon ─────────────────────────────────────────
            var iconGo = new GameObject("CenterIcon", typeof(RectTransform));
            iconGo.transform.SetParent(go.transform, false);
            centerIcon = iconGo.AddComponent<TextMeshProUGUI>();
            centerIcon.text = "";
            centerIcon.fontSize = 8;
            centerIcon.alignment = TextAlignmentOptions.Center;
            centerIcon.color = new Color(1, 1, 1, 0.6f);

            var iconRt = centerIcon.GetComponent<RectTransform>();
            float iconSize = outerDiameter * 0.55f;
            iconRt.sizeDelta = new Vector2(iconSize, iconSize);
            iconRt.anchoredPosition = Vector2.zero;

            var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            if (font != null) centerIcon.font = font;

        // Initial state
        go.SetActive(false);
        }

        /// <summary>Sets both rings to fill their parent rect.</summary>
        private void FitRingRect(RectTransform rt)
        {
            rt.anchorMin = Vector2.zero;
            rt.anchorMax = Vector2.one;
            rt.offsetMin = Vector2.zero;
            rt.offsetMax = Vector2.zero;
        }

        // ═══════════════════════════════════════════════════════════════
        // PUBLIC API
        // ═══════════════════════════════════════════════════════════════

        /// <summary>
        /// Shows the donut ring with an appear animation.
        /// </summary>
        /// <param name="icon">Emoji/icon character to display in center (e.g. "🔧"). Empty = no icon.</param>
        public void Show(string icon = "")
        {
            if (activeAnim != null)
                StopCoroutine(activeAnim);

            isShown = true;
            isCompleting = false;

            centerIcon.text = icon;
            fillRing.color = fillColor;
            fillRing.fillAmount = 0f;

            ringCanvas.gameObject.SetActive(true);
            activeAnim = StartCoroutine(AnimateAppear());
        }

        /// <summary>
        /// Updates the progress value (0.0 to 1.0).
        /// </summary>
        public void SetProgress(float t)
        {
            if (!isShown || isCompleting || fillRing == null) return;
            fillRing.fillAmount = Mathf.Clamp01(t);
        }

        /// <summary>
        /// Marks the task as complete. The ring turns green, holds for completionHoldDuration,
        /// then fades out.
        /// </summary>
        public void Complete()
        {
            if (activeAnim != null)
                StopCoroutine(activeAnim);

            isCompleting = true;
            activeAnim = StartCoroutine(AnimateCompletion());
        }

        /// <summary>
        /// Immediately hides the donut ring without animation.
        /// </summary>
        public void HideInstantly()
        {
            if (activeAnim != null)
                StopCoroutine(activeAnim);

            isShown = false;
            isCompleting = false;

            if (ringCanvas != null)
                ringCanvas.gameObject.SetActive(false);
        }

        // ═══════════════════════════════════════════════════════════════
        // ANIMATIONS
        // ═══════════════════════════════════════════════════════════════

        private IEnumerator AnimateAppear()
        {
            // Scale bounce: 80% → 105% → 100%
            float elapsed = 0f;
            while (elapsed < appearDuration)
            {
                float t = elapsed / appearDuration;
                canvasGroup.alpha = Mathf.Lerp(0f, 1f, t);

                // Overshoot bounce
                float scale = t < 0.6f
                    ? Mathf.Lerp(0.8f, 1.05f, t / 0.6f)
                    : Mathf.Lerp(1.05f, 1f, (t - 0.6f) / 0.4f);

                canvasRt.localScale = Vector3.one * scale;

                elapsed += Time.deltaTime;
                yield return null;
            }

            canvasGroup.alpha = 1f;
            canvasRt.localScale = Vector3.one;
        }

        private IEnumerator AnimateCompletion()
        {
            // Snap fill to 100%
            fillRing.fillAmount = 1f;

            // Turn green over a short blend
            float elapsed = 0f;
            float blendDuration = 0.15f;
            while (elapsed < blendDuration)
            {
                float t = elapsed / blendDuration;
                fillRing.color = Color.Lerp(fillColor, completeColor, t);
                elapsed += Time.deltaTime;
                yield return null;
            }
            fillRing.color = completeColor;

            // Glow effect: pulse scale slightly
            float glowDuration = completionHoldDuration;
            elapsed = 0f;
            while (elapsed < glowDuration)
            {
                float pulse = 1f + Mathf.Sin(elapsed * 25f) * 0.03f;
                canvasRt.localScale = Vector3.one * pulse;
                elapsed += Time.deltaTime;
                yield return null;
            }

            // Fade out
            elapsed = 0f;
            while (elapsed < fadeOutDuration)
            {
                float t = elapsed / fadeOutDuration;
                canvasGroup.alpha = Mathf.Lerp(1f, 0f, t);
                elapsed += Time.deltaTime;
                yield return null;
            }

            canvasGroup.alpha = 0f;
            isShown = false;
            isCompleting = false;
            ringCanvas.gameObject.SetActive(false);
        }

        // ═══════════════════════════════════════════════════════════════
        // BILLBOARD (always face camera)
        // ═══════════════════════════════════════════════════════════════

        private void LateUpdate()
        {
            if (ringCanvas == null || !ringCanvas.gameObject.activeInHierarchy) return;

            if (cacheCamera == null)
                cacheCamera = Camera.main;
            if (cacheCamera == null) return;

            // Billboard: face the camera but keep the ring horizontal-ish
            // We only rotate around Y so the ring stays upright in isometric view
            Vector3 dir = cacheCamera.transform.position - ringCanvas.transform.position;
            dir.y = 0f;
            if (dir.magnitude > 0.001f)
            {
                ringCanvas.transform.rotation = Quaternion.LookRotation(dir);
            }
        }

        // ═══════════════════════════════════════════════════════════════
        // TEXTURE GENERATION
        // ═══════════════════════════════════════════════════════════════

        /// <summary>Generates a donut (ring) texture with smooth anti-aliased edges.</summary>
        private static Texture2D GenerateRingTexture(int size, float outerR, float innerR, Color color)
        {
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, false);
            var pixels = new Color[size * size];
            float center = size * 0.5f;

            for (int y = 0; y < size; y++)
            {
                for (int x = 0; x < size; x++)
                {
                    float dx = x - center;
                    float dy = y - center;
                    float dist = Mathf.Sqrt(dx * dx + dy * dy);

                    float alpha = 0f;
                    if (dist >= innerR && dist <= outerR)
                    {
                        // Smooth inner
                        if (dist < innerR + 1f)
                            alpha = (dist - innerR) * 0.5f;
                        // Smooth outer
                        else if (dist > outerR - 1f)
                            alpha = (outerR - dist) * 0.5f;
                        else
                            alpha = 1f;
                    }

                    pixels[y * size + x] = new Color(color.r, color.g, color.b, color.a * Mathf.Clamp01(alpha));
                }
            }

            tex.SetPixels(pixels);
            tex.Apply();
            return tex;
        }

        // ═══════════════════════════════════════════════════════════════
        // STATIC ICON HELPERS
        // ═══════════════════════════════════════════════════════════════

        /// <summary>Returns an icon string for the given device category.</summary>
        public static string GetIconForCategory(DeviceCategory category)
        {
            int idx = (int)category;
            if (idx >= 0 && idx < CategoryIcons.Length)
                return CategoryIcons[idx];
            return "RX"; // default: repair
        }

        /// <summary>Returns a task icon string.</summary>
        public static string GetRepairIcon() => "RX";
        public static string GetCleanIcon() => "CL";
        public static string GetStockIcon() => "ST";
        public static string GetBuildIcon() => "BL";

        // ═══════════════════════════════════════════════════════════════
        // CLEANUP
        // ═══════════════════════════════════════════════════════════════

        private Texture2D cachedBgTex;
        private Texture2D cachedFillTex;

        private void OnDestroy()
        {
            if (activeAnim != null)
                StopCoroutine(activeAnim);

            // Destroy generated textures and sprites to prevent memory leaks
            if (bgRing != null && bgRing.sprite != null)
            {
                var tex = bgRing.sprite.texture;
                Destroy(bgRing.sprite);
                if (tex != null) Destroy(tex);
            }
            if (fillRing != null && fillRing.sprite != null)
            {
                var tex = fillRing.sprite.texture;
                Destroy(fillRing.sprite);
                if (tex != null) Destroy(tex);
            }
        }

        // Store generated textures to prevent GC from collecting them before Sprite references
        private void StoreTexture(Texture2D tex, bool isBg)
        {
            if (isBg) cachedBgTex = tex;
            else cachedFillTex = tex;
        }
    }
}

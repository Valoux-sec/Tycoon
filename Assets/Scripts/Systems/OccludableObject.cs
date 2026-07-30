using UnityEngine;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Systems
{
    public class OccludableObject : MonoBehaviour
    {
        [SerializeField] private float fadeOutSpeed = 4f;
        [SerializeField] private float fadeInSpeed = 2f;

        private class MatData
        {
            public Material instance;
            public Color originalColor;
            public bool wasOriginallyTransparent;
        }

        private class RendererData
        {
            public Renderer renderer;
            public List<MatData> materials = new List<MatData>();
        }

        private List<RendererData> rendererData = new List<RendererData>();

        private float currentAlpha = 1f;
        private float targetAlpha = 1f;
        private bool initialized;

        private void Awake()
        {
            CollectRenderers();
        }

        private void CollectRenderers()
        {
            rendererData.Clear();

            var allRenderers = GetComponentsInChildren<Renderer>(true);
            foreach (var r in allRenderers)
            {
                if (!(r is MeshRenderer) && !(r is SkinnedMeshRenderer))
                    continue;

                var rd = new RendererData();
                rd.renderer = r;
                var shared = r.sharedMaterials;

                foreach (var s in shared)
                {
                    if (s == null) continue;
                    var md = new MatData();
                    md.instance = new Material(s);
                    md.originalColor = s.HasProperty("_BaseColor") ? s.GetColor("_BaseColor") : s.color;
                    md.wasOriginallyTransparent = s.HasProperty("_Surface") && Mathf.Approximately(s.GetFloat("_Surface"), 1f);
                    rd.materials.Add(md);
                }

                if (rd.materials.Count > 0)
                {
                    var mats = new Material[rd.materials.Count];
                    for (int i = 0; i < rd.materials.Count; i++)
                    {
                        mats[i] = rd.materials[i].instance;
                        // Initialize all wall materials in transparent mode immediately.
                        // This avoids shader keyword switching (opaque <-> transparent) at runtime,
                        // which was causing constant material uploads and shimmering when dragging.
                        SetSurface(mats[i], true);
                    }
                    r.materials = mats;
                    rendererData.Add(rd);
                }
            }

            initialized = true;
        }

        public bool CheckOccludesTarget(Vector3 targetWorldPos, Camera camera)
        {
            if (!initialized || camera == null) return false;

            Vector3 targetScreenPos = camera.WorldToScreenPoint(targetWorldPos);
            float targetDepth = targetScreenPos.z;
            if (targetDepth < 0) return false;

            Vector2 target2D = new Vector2(targetScreenPos.x, targetScreenPos.y);

            foreach (var rd in rendererData)
            {
                var bounds = rd.renderer.bounds;
                float depth = GetBoundsCenterDepth(bounds, camera);
                if (depth <= 0 || depth >= targetDepth) continue;

                if (IsPointInsideScreenBounds(bounds, target2D, camera))
                    return true;
            }

            return false;
        }

        private static float GetBoundsCenterDepth(Bounds bounds, Camera camera)
        {
            return camera.WorldToScreenPoint(bounds.center).z;
        }

        private static bool IsPointInsideScreenBounds(Bounds bounds, Vector2 point, Camera camera)
        {
            var c = bounds.center;
            var e = bounds.extents;
            Vector3[] corners = new Vector3[8];
            corners[0] = c + new Vector3(-e.x, -e.y, -e.z);
            corners[1] = c + new Vector3( e.x, -e.y, -e.z);
            corners[2] = c + new Vector3(-e.x,  e.y, -e.z);
            corners[3] = c + new Vector3( e.x,  e.y, -e.z);
            corners[4] = c + new Vector3(-e.x, -e.y,  e.z);
            corners[5] = c + new Vector3( e.x, -e.y,  e.z);
            corners[6] = c + new Vector3(-e.x,  e.y,  e.z);
            corners[7] = c + new Vector3( e.x,  e.y,  e.z);

            float minX = float.MaxValue, minY = float.MaxValue;
            float maxX = float.MinValue, maxY = float.MinValue;
            bool anyInFront = false;

            for (int i = 0; i < 8; i++)
            {
                Vector3 sp = camera.WorldToScreenPoint(corners[i]);
                if (sp.z < 0) continue;
                anyInFront = true;
                if (sp.x < minX) minX = sp.x;
                if (sp.x > maxX) maxX = sp.x;
                if (sp.y < minY) minY = sp.y;
                if (sp.y > maxY) maxY = sp.y;
            }

            if (!anyInFront) return false;
            return point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY;
        }

        public void SetTargetAlpha(float alpha)
        {
            targetAlpha = Mathf.Clamp01(alpha);
            // Reset to force material update on next LateUpdate
            lastAppliedAlpha = -1f;
        }

        public void Refresh()
        {
            CollectRenderers();
        }

        private float lastAppliedAlpha = 1f;
        private const float AlphaThreshold = 0.005f; // Skip updates smaller than 0.5%

        private void LateUpdate()
        {
            if (!initialized) return;

            // Skip when at target and already fully opaque (stable state)
            if (Mathf.Approximately(currentAlpha, targetAlpha) && currentAlpha >= 1f)
                return;

            float speed = targetAlpha < currentAlpha ? fadeOutSpeed : fadeInSpeed;
            currentAlpha = Mathf.MoveTowards(currentAlpha, targetAlpha, speed * Time.deltaTime);

            // Skip if the change is imperceptible — avoids redundant material modifications
            // that cause shader property uploads and can introduce frame jitter.
            if (Mathf.Abs(currentAlpha - lastAppliedAlpha) < AlphaThreshold)
                return;
            lastAppliedAlpha = currentAlpha;

            foreach (var rd in rendererData)
            {
                foreach (var md in rd.materials)
                {
                    // Materials are already initialized in transparent mode (see CollectRenderers),
                    // so we only need to update alpha — no more SetSurface/keyword switching.
                    var c = md.originalColor;
                    c.a = currentAlpha;
                    if (md.instance.HasProperty("_BaseColor"))
                        md.instance.SetColor("_BaseColor", c);
                    else
                        md.instance.color = c;
                }
            }
        }

        private void SetSurface(Material mat, bool transparent)
        {
            if (transparent)
            {
                mat.SetFloat("_Surface", 1f);
                mat.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
                mat.EnableKeyword("_BLENDMODE_ALPHA");
                mat.EnableKeyword("_ALPHABLEND_ON");
                mat.DisableKeyword("_ALPHATEST_ON");
                mat.SetInt("_Blend", 0);
                mat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
                mat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
                mat.SetInt("_ZWrite", 0);
                mat.renderQueue = 3000;
            }
            else
            {
                mat.SetFloat("_Surface", 0f);
                mat.DisableKeyword("_SURFACE_TYPE_TRANSPARENT");
                mat.DisableKeyword("_BLENDMODE_ALPHA");
                mat.DisableKeyword("_ALPHABLEND_ON");
                mat.SetInt("_Blend", 0);
                mat.SetInt("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.One);
                mat.SetInt("_DstBlend", (int)UnityEngine.Rendering.BlendMode.Zero);
                mat.SetInt("_ZWrite", 1);
                mat.renderQueue = 2000;
            }
        }

        private void OnDestroy()
        {
            foreach (var rd in rendererData)
            {
                foreach (var md in rd.materials)
                {
                    if (md.instance != null) Destroy(md.instance);
                }
            }
        }
    }
}

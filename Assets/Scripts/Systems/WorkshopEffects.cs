using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;
using System.Collections.Generic;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopEffects : MonoBehaviour
    {
        // Static caches to avoid per‑frame Camera.main and per‑init Resources.Load
        internal static TMPro.TMP_FontAsset cachedFont;
        private static Camera cachedCamera;
        private static float lastCameraRefresh;
        private readonly HashSet<Building> registeredBenches = new HashSet<Building>();

        private void Start()
        {
            var benches = Building.ActiveBuildings;
            foreach (var bench in benches)
            {
                RegisterBench(bench);
            }

            // Pre‑cache font and camera
            if (cachedFont == null)
                cachedFont = Resources.Load<TMPro.TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            RefreshCameraCache();
        }

        /// <summary>
        /// Subscribes a bench to the completion FX (payout text + stars) and spawns its FX anchor.
        /// Idempotent, so it is safe to call both from Start() and from runtime bench-creation sites.
        /// </summary>
        public void RegisterBench(Building bench)
        {
            if (bench == null) return;
            if (registeredBenches.Add(bench))
                bench.OnRepairCompleted += OnRepairComplete;

            var fx = bench.transform.Find($"FX_{bench.name}");
            if (fx == null)
            {
                var fxObject = new GameObject($"FX_{bench.name}");
                fxObject.transform.SetParent(bench.transform);
                fxObject.transform.localPosition = new Vector3(0f, 0.5f, 0f);
                fx = fxObject.transform;
            }

            var handler = fx.GetComponent<BenchFX>();
            if (handler == null)
                handler = fx.gameObject.AddComponent<BenchFX>();
            handler.bench = bench;
        }

        private void OnDestroy()
        {
            foreach (var bench in registeredBenches)
            {
                if (bench != null) bench.OnRepairCompleted -= OnRepairComplete;
            }
            registeredBenches.Clear();
        }

        private static void RefreshCameraCache()
        {
            cachedCamera = SceneCamera.Main;
            lastCameraRefresh = Time.time;
        }

        public static Camera GetCachedCamera()
        {
            // Refresh every 5 seconds in case the camera object changes
            if (cachedCamera == null || Time.time - lastCameraRefresh > 5f)
                RefreshCameraCache();
            return cachedCamera;
        }

        public void ShowFloatingText(Vector3 position, string text, Color color)
        {
            var go = new GameObject("FloatingText");
            go.transform.position = position;
            go.transform.localScale = Vector3.one * 0.02f;
            var ft = go.AddComponent<FloatingTextFX>();
            ft.Init(text, color);
        }

        private static Material cachedStarMat;
        private static Material GetStarMaterial()
        {
            if (cachedStarMat == null)
            {
                cachedStarMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                cachedStarMat.color = new Color(1f, 0.85f, 0.1f);
                cachedStarMat.SetFloat("_Smoothness", 0.8f);
            }
            return cachedStarMat;
        }

        public void ShowStars(Vector3 position)
        {
            for (int i = 0; i < 5; i++)
            {
                var star = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                star.transform.position = position + Random.insideUnitSphere * 0.3f;
                star.transform.localScale = Vector3.one * 0.05f;
                var starCollider = star.GetComponent<Collider>();
                if (starCollider != null)
                    starCollider.enabled = false;
                star.GetComponent<MeshRenderer>().sharedMaterial = GetStarMaterial();
                Destroy(star, 1f);
            }
        }

        private void OnRepairComplete(Building bench)
        {
            Vector3 pos = bench.transform.position + new Vector3(0, 1f, 0);
            ShowFloatingText(pos, $"+{bench.LastCompletedPayout:F0}\u20AC", Color.green);
            ShowStars(pos);
        }
    }

    public class BenchFX : MonoBehaviour
    {
        public Building bench;
        private float sparkTimer;

        // Cached spark material — created once, shared by all sparks to avoid GC pressure
        private static Material sparkMat;
        private static Material GetSparkMaterial()
        {
            if (sparkMat == null)
            {
                sparkMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                sparkMat.color = new Color(1f, 0.7f, 0.1f);
                sparkMat.SetFloat("_Smoothness", 0.9f);
            }
            return sparkMat;
        }

        private void Update()
        {
            if (bench == null) return;

            if (bench.ActiveJob != null)
            {
                // Sparks only — progress indicator is shown by the technician's own donut
                sparkTimer += Time.deltaTime;
                if (sparkTimer > 0.5f)
                {
                    sparkTimer = 0;
                    SpawnSpark();
                }
            }
        }

        private void SpawnSpark()
        {
            var spark = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            spark.transform.SetParent(transform);
            spark.transform.localPosition = new Vector3(
                Random.Range(-0.2f, 0.2f),
                0.3f + Random.Range(0f, 0.2f),
                Random.Range(-0.1f, 0.1f)
            );
            spark.transform.localScale = Vector3.one * 0.03f;
            var sparkCollider = spark.GetComponent<Collider>();
            if (sparkCollider != null)
                sparkCollider.enabled = false;
            spark.GetComponent<MeshRenderer>().sharedMaterial = GetSparkMaterial();
            Destroy(spark, 0.4f);
        }
    }

    public class FloatingTextFX : MonoBehaviour
    {
        private float timer;
        private TMPro.TextMeshPro textMesh;
        private Color color;
        private float fadeDuration = 0.4f;

        public void Init(string t, Color c)
        {
            color = c;

            // Standalone TextMeshPro (no Canvas needed — has its own MeshRenderer)
            var go = new GameObject("FloatingLabel", typeof(TMPro.TextMeshPro));
            go.transform.SetParent(transform, false);
            go.transform.localPosition = Vector3.zero;
            go.transform.localRotation = Quaternion.identity;
            go.transform.localScale = Vector3.one;

            textMesh = go.GetComponent<TMPro.TextMeshPro>();
            textMesh.text = t;
            textMesh.fontSize = 3;
            textMesh.color = c;
            textMesh.alignment = TMPro.TextAlignmentOptions.Center;

            // Use the cached global font (loaded once by WorkshopEffects.Start)
            if (WorkshopEffects.cachedFont != null) textMesh.font = WorkshopEffects.cachedFont;
        }

        private void Update()
        {
            timer += Time.deltaTime;
            transform.position += Vector3.up * 0.5f * Time.deltaTime;

            // Billboard: always face the camera (use cached camera to avoid Camera.main GC)
            var cam = WorkshopEffects.GetCachedCamera();
            if (cam != null)
            {
                transform.rotation = Quaternion.LookRotation(cam.transform.forward);
            }

            // Fade out during the last fadeDuration seconds
            if (timer > 1.5f - fadeDuration && textMesh != null)
            {
                float alpha = Mathf.Lerp(1f, 0f, (timer - (1.5f - fadeDuration)) / fadeDuration);
                textMesh.color = new Color(color.r, color.g, color.b, alpha);
            }

            if (timer > 1.5f) Destroy(gameObject);
        }
    }
}

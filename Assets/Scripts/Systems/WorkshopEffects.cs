using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopEffects : MonoBehaviour
    {
        [Header("Bench Effects")]
        [SerializeField] private GameObject sparkPrefab;
        [SerializeField] private GameObject floatingTextPrefab;
        [SerializeField] private GameObject starPrefab;

        private void Start()
        {
            var benches = FindObjectsByType<Building>();
            foreach (var bench in benches)
            {
                bench.OnRepairCompleted += OnRepairComplete;

                var fx = new GameObject($"FX_{bench.name}");
                fx.transform.SetParent(bench.transform);
                fx.transform.localPosition = new Vector3(0, 0.5f, 0);
                var handler = fx.AddComponent<BenchFX>();
                handler.bench = bench;
            }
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
                star.GetComponent<MeshRenderer>().material = GetStarMaterial();
                Destroy(star, 1f);
            }
        }

        private void OnRepairComplete(Building bench)
        {
            Vector3 pos = bench.transform.position + new Vector3(0, 1f, 0);
            ShowFloatingText(pos, $"+{bench.ActiveJob?.repairPrice ?? 120:F0}\u20AC", Color.green);
            ShowStars(pos);
        }
    }

    public class BenchFX : MonoBehaviour
    {
        public Building bench;
        private float sparkTimer;
        private DonutProgressIndicator donut;
        private bool isShown;
        private bool isCompleting;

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

        private void Start()
        {
            donut = gameObject.AddComponent<DonutProgressIndicator>();
        }

        private void Update()
        {
            if (bench == null) return;

            bool hasJob = bench.ActiveJob != null;

            if (hasJob)
            {
                float baseTime = bench.ActiveJob.baseRepairTime;
                float progress = baseTime > 0.001f 
                    ? 1f - (bench.ActiveJob.remainingRepairTime / baseTime)
                    : 1f;

                if (!isShown)
                {
                    isShown = true;
                    isCompleting = false;
                    donut.Show(DonutProgressIndicator.GetRepairIcon());
                }

                donut.SetProgress(Mathf.Clamp01(progress));

                if (progress >= 1f && !isCompleting)
                {
                    isCompleting = true;
                    donut.Complete();

                    var effects = FindAnyObjectByType<WorkshopEffects>();
                    if (effects != null)
                        effects.ShowStars(transform.position + new Vector3(0, 0.5f, 0));
                }

                // Reduce spark frequency to 0.5s instead of 0.3s to lower allocation pressure
                sparkTimer += Time.deltaTime;
                if (sparkTimer > 0.5f)
                {
                    sparkTimer = 0;
                    SpawnSpark();
                }
            }
            else
            {
                if (isShown && !isCompleting)
                {
                    isShown = false;
                    donut.HideInstantly();
                }
                isCompleting = false;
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
            spark.GetComponent<MeshRenderer>().material = GetSparkMaterial();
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
            go.transform.localScale = new Vector3(0.02f, 0.02f, 0.02f);

            textMesh = go.GetComponent<TMPro.TextMeshPro>();
            textMesh.text = t;
            textMesh.fontSize = 3;
            textMesh.color = c;
            textMesh.alignment = TMPro.TextAlignmentOptions.Center;
            // Keep billboard (always face camera) via look-at

            var font = Resources.Load<TMPro.TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            if (font != null) textMesh.font = font;
        }

        private void Update()
        {
            timer += Time.deltaTime;
            transform.position += Vector3.up * 0.5f * Time.deltaTime;

            // Billboard: always face the camera
            if (Camera.main != null)
            {
                transform.rotation = Quaternion.LookRotation(Camera.main.transform.forward);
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

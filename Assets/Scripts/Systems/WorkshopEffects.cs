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

        public void ShowStars(Vector3 position)
        {
            for (int i = 0; i < 5; i++)
            {
                var star = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                star.transform.position = position + Random.insideUnitSphere * 0.3f;
                star.transform.localScale = Vector3.one * 0.05f;
                var starMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                starMat.color = new Color(1f, 0.85f, 0.1f);
                starMat.SetFloat("_Smoothness", 0.8f);
                star.GetComponent<MeshRenderer>().material = starMat;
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
        private GameObject progressBar;
        private GameObject progressFill;
        private bool wasComplete;

        private void Start()
        {
            CreateProgressBar();
        }

        private void CreateProgressBar()
        {
            progressBar = GameObject.CreatePrimitive(PrimitiveType.Cube);
            progressBar.transform.SetParent(transform);
            progressBar.transform.localPosition = new Vector3(0, 0.7f, 0);
            progressBar.transform.localScale = new Vector3(0.6f, 0.04f, 0.04f);
            var bgMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            bgMat.color = new Color(0.15f, 0.15f, 0.17f);
            progressBar.GetComponent<MeshRenderer>().material = bgMat;

            progressFill = GameObject.CreatePrimitive(PrimitiveType.Cube);
            progressFill.transform.SetParent(progressBar.transform);
            progressFill.transform.localPosition = new Vector3(0, 0, 0.001f);
            progressFill.transform.localScale = new Vector3(0.98f, 0.7f, 0.7f);
            var fillMat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            fillMat.color = new Color(0.2f, 0.8f, 0.3f);
            fillMat.SetFloat("_Smoothness", 0.6f);
            progressFill.GetComponent<MeshRenderer>().material = fillMat;
            progressBar.SetActive(false);
        }

        private void Update()
        {
            if (bench == null) return;

            bool hasJob = bench.ActiveJob != null;

            if (hasJob)
            {
                progressBar.SetActive(true);
                float baseTime = bench.ActiveJob.baseRepairTime;
                float progress = baseTime > 0.001f 
                    ? 1f - (bench.ActiveJob.remainingRepairTime / baseTime)
                    : 1f;
                progressFill.transform.localScale = new Vector3(Mathf.Clamp01(progress) * 0.98f, 0.7f, 0.7f);
                progressFill.transform.localPosition = new Vector3(-0.49f + Mathf.Clamp01(progress) * 0.49f, 0, 0.001f);

                if (progress >= 1f && !wasComplete)
                {
                    wasComplete = true;
                    var effects = FindAnyObjectByType<WorkshopEffects>();
                    if (effects != null)
                        effects.ShowStars(transform.position + new Vector3(0, 0.5f, 0));
                }

                sparkTimer += Time.deltaTime;
                if (sparkTimer > 0.3f)
                {
                    sparkTimer = 0;
                    SpawnSpark();
                }
            }
            else
            {
                progressBar.SetActive(false);
                wasComplete = false;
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
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = new Color(1f, 0.7f, 0.1f);
            mat.SetFloat("_Smoothness", 0.9f);
            spark.GetComponent<MeshRenderer>().material = mat;
            Destroy(spark, 0.4f);
        }
    }

    public class FloatingTextFX : MonoBehaviour
    {
        private float timer;
        private string text;
        private Color color;

        public void Init(string t, Color c)
        {
            text = t;
            color = c;
        }

        private void Update()
        {
            timer += Time.deltaTime;
            transform.position += Vector3.up * 0.5f * Time.deltaTime;
            if (timer > 1.5f) Destroy(gameObject);
        }

        private void OnGUI()
        {
            if (Camera.main == null) return;
            Vector3 screenPos = Camera.main.WorldToScreenPoint(transform.position);
            if (screenPos.z < 0) return;

            GUI.color = color;
            GUI.skin.label.fontSize = 24;
            GUI.skin.label.alignment = TextAnchor.MiddleCenter;
            GUI.Label(new Rect(screenPos.x - 50, Screen.height - screenPos.y - 20, 100, 40), text);
        }
    }
}

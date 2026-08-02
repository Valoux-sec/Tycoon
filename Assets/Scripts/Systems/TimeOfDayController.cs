using System.Collections.Generic;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    public enum TimeOfDayMode
    {
        Day,
        Dusk,
        Night
    }

    public sealed class TimeOfDayController : MonoBehaviour
    {
        public static TimeOfDayController Instance { get; private set; }
        public TimeOfDayMode CurrentMode { get; private set; } = TimeOfDayMode.Day;

        private readonly List<Light> streetLights = new List<Light>();
        private Light mainLight;
        private Light fillLight;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }

            Instance = this;
        }

        private void OnDestroy()
        {
            if (Instance == this)
                Instance = null;
        }

        public void RefreshLights()
        {
            mainLight = FindMainLight();
            var fillTransform = transform.Find("FillLight");
            fillLight = fillTransform != null ? fillTransform.GetComponent<Light>() : null;
            DiscoverStreetLights();
            ApplyMode(CurrentMode);
        }

        private void DiscoverStreetLights()
        {
            var exterior = FindAnyObjectByType<ElectronicsRepairTycoon.Systems.Exterior.ExteriorEnvironmentController>();
            if (exterior == null) return;

            foreach (var light in exterior.GetComponentsInChildren<Light>(true))
            {
                if (light.type == LightType.Spot && light.name.StartsWith("LampLight_"))
                    RegisterStreetLight(light);
            }
        }

        public void SetMode(TimeOfDayMode mode)
        {
            CurrentMode = mode;
            RefreshLights();
        }

        public void RegisterStreetLight(Light streetLight)
        {
            if (streetLight == null || streetLights.Contains(streetLight)) return;
            streetLights.Add(streetLight);
            streetLight.enabled = CurrentMode != TimeOfDayMode.Day;
        }

        private void ApplyMode(TimeOfDayMode mode)
        {
            switch (mode)
            {
                case TimeOfDayMode.Dusk:
                    ApplyLighting(
                        new Color(1f, 0.48f, 0.25f), 0.75f, new Vector3(28f, -115f, 0f),
                        new Color(0.38f, 0.22f, 0.48f), 0.32f, new Vector3(18f, 130f, 0f),
                        new Color(0.12f, 0.09f, 0.16f));
                    break;
                case TimeOfDayMode.Night:
                    ApplyLighting(
                        new Color(0.28f, 0.38f, 0.72f), 0.18f, new Vector3(18f, -35f, 0f),
                        new Color(0.16f, 0.22f, 0.48f), 0.22f, new Vector3(28f, 135f, 0f),
                        new Color(0.035f, 0.045f, 0.09f));
                    break;
                default:
                    ApplyLighting(
                        new Color(1f, 0.957f, 0.839f), 1.4f, new Vector3(45f, -45f, 0f),
                        new Color(0.6f, 0.7f, 1f), 0.5f, new Vector3(20f, 135f, 0f),
                        new Color(0.25f, 0.27f, 0.3f));
                    break;
            }
        }

        private void ApplyLighting(Color mainColor, float mainIntensity, Vector3 mainRotation,
            Color fillColor, float fillIntensity, Vector3 fillRotation, Color ambientColor)
        {
            for (int i = streetLights.Count - 1; i >= 0; i--)
            {
                if (streetLights[i] == null)
                    streetLights.RemoveAt(i);
                else
                    streetLights[i].enabled = CurrentMode != TimeOfDayMode.Day;
            }

            if (mainLight != null)
            {
                mainLight.color = mainColor;
                mainLight.intensity = mainIntensity;
                mainLight.transform.rotation = Quaternion.Euler(mainRotation);
            }

            if (fillLight != null)
            {
                fillLight.color = fillColor;
                fillLight.intensity = fillIntensity;
                fillLight.transform.rotation = Quaternion.Euler(fillRotation);
            }

            RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
            RenderSettings.ambientLight = ambientColor;
        }

        private Light FindMainLight()
        {
            Light fallback = null;
            foreach (var light in FindObjectsByType<Light>(FindObjectsInactive.Include))
            {
                if (light == null || light.gameObject.name == "FillLight") continue;
                if (light.type == LightType.Directional) return light;
                if (fallback == null) fallback = light;
            }
            return fallback;
        }
    }
}

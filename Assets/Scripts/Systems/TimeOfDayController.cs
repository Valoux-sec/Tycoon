using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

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
        private readonly List<Renderer> streetBulbs = new List<Renderer>();
        private readonly List<Light> vehicleHeadlights = new List<Light>();
        private readonly List<Renderer> vehicleHeadlightBulbs = new List<Renderer>();
        private readonly List<Renderer> windowLights = new List<Renderer>();
        private const float VehicleHeadlightRange = 7f;
        private const float VehicleHeadlightSpotAngle = 50f;
        private const float VehicleHeadlightInnerSpotAngle = 30f;
        private const float VehicleHeadlightIntensity = 2.4f;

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
                if (light.type != LightType.Spot) continue;
                if (light.name.StartsWith("LampLight_"))
                {
                    RegisterStreetLight(light);
                    continue;
                }

                if (light.name.StartsWith("VehicleHeadlight_"))
                {
                    var bulb = light.transform.parent != null
                        ? light.transform.parent.GetComponent<Renderer>()
                        : null;
                    RegisterVehicleHeadlight(light, bulb);
                }
            }
        }

        public void SetMode(TimeOfDayMode mode)
        {
            CurrentMode = mode;
            RefreshLights();
        }

        public void RegisterStreetLight(Light streetLight)
        {
            if (streetLight == null) return;

            var parent = streetLight.transform.parent;
            var bulb = parent != null && parent.name.StartsWith("LampHead_")
                ? parent.GetComponent<Renderer>()
                : null;
            if (bulb != null && !streetBulbs.Contains(bulb))
                streetBulbs.Add(bulb);

            if (!streetLights.Contains(streetLight))
                streetLights.Add(streetLight);

            streetLight.enabled = CurrentMode != TimeOfDayMode.Day;
            ApplyBulbVisual(CurrentMode);
        }

        public void RegisterVehicleHeadlight(Light headlight, Renderer bulb)
        {
            if (headlight == null) return;

            headlight.type = LightType.Spot;
            headlight.range = VehicleHeadlightRange;
            headlight.spotAngle = VehicleHeadlightSpotAngle;
            headlight.innerSpotAngle = VehicleHeadlightInnerSpotAngle;
            headlight.intensity = VehicleHeadlightIntensity;
            headlight.shadows = LightShadows.None;
            headlight.renderMode = LightRenderMode.ForcePixel;

            if (!vehicleHeadlights.Contains(headlight))
                vehicleHeadlights.Add(headlight);
            RegisterVehicleHeadlightBulb(bulb);
            SetHeadlightState(headlight, CurrentMode != TimeOfDayMode.Day);
        }

        private void SetHeadlightState(Light headlight, bool enabled)
        {
            if (headlight == null || headlight.enabled == enabled) return;
            headlight.enabled = enabled;
            Debug.Log("[Dbg][Light] " + headlight.gameObject.name + " -> "
                + (enabled ? "ON" : "OFF") + " (mode " + CurrentMode + ")");
        }

        public void RegisterVehicleHeadlightBulb(Renderer bulb)
        {
            if (bulb == null) return;
            if (!vehicleHeadlightBulbs.Contains(bulb))
                vehicleHeadlightBulbs.Add(bulb);
            ApplyVehicleHeadlightVisual(CurrentMode);
        }

        public void RefreshVehicleHeadlights()
        {
            for (int i = vehicleHeadlights.Count - 1; i >= 0; i--)
            {
                if (vehicleHeadlights[i] == null)
                    vehicleHeadlights.RemoveAt(i);
            }

            for (int i = vehicleHeadlightBulbs.Count - 1; i >= 0; i--)
            {
                if (vehicleHeadlightBulbs[i] == null)
                    vehicleHeadlightBulbs.RemoveAt(i);
            }

            DiscoverStreetLights();
            ApplyMode(CurrentMode);
        }

        public void RegisterWindowLight(Renderer window)
        {
            if (window == null) return;
            if (!windowLights.Contains(window))
                windowLights.Add(window);
            ApplyWindowVisual(CurrentMode);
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

            for (int i = vehicleHeadlights.Count - 1; i >= 0; i--)
            {
                if (vehicleHeadlights[i] == null)
                    vehicleHeadlights.RemoveAt(i);
                else
                    SetHeadlightState(vehicleHeadlights[i], CurrentMode != TimeOfDayMode.Day);
            }

            ApplyBulbVisual(CurrentMode);
            ApplyVehicleHeadlightVisual(CurrentMode);
            ApplyWindowVisual(CurrentMode);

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

        private void ApplyVehicleHeadlightVisual(TimeOfDayMode mode)
        {
            bool lit = mode != TimeOfDayMode.Day;
            Color emissionColor = lit ? new Color(6.0f, 5.0f, 2.0f, 1f) : Color.black;
            for (int i = vehicleHeadlightBulbs.Count - 1; i >= 0; i--)
            {
                var renderer = vehicleHeadlightBulbs[i];
                if (renderer == null)
                {
                    vehicleHeadlightBulbs.RemoveAt(i);
                    continue;
                }

                var materials = Application.isPlaying ? renderer.materials : renderer.sharedMaterials;
                if (materials == null) continue;

                foreach (var material in materials)
                {
                    if (material == null) continue;
                    bool hasEmissionMap = material.HasProperty("_EmissionMap") && material.GetTexture("_EmissionMap") != null;
                    if (!hasEmissionMap)
                        material.color = lit ? new Color(1f, 0.92f, 0.62f) : new Color(1f, 0.86f, 0.45f);
                    if (!material.HasProperty("_EmissionColor")) continue;
                    material.SetColor("_EmissionColor", emissionColor);
                    SetEmissionKeyword(material, lit);
                }
            }
        }

        private static void SetEmissionKeyword(Material material, bool enabled)
        {
            if (material == null || material.shader == null) return;

            if (enabled)
                material.EnableKeyword("_EMISSION");
            else
                material.DisableKeyword("_EMISSION");

            var localKw = new LocalKeyword(material.shader, "_EMISSION");
            if (localKw.isValid)
                material.SetKeyword(localKw, enabled);
        }

        private void ApplyWindowVisual(TimeOfDayMode mode)
        {
            bool lit = mode != TimeOfDayMode.Day;
            for (int i = windowLights.Count - 1; i >= 0; i--)
            {
                var renderer = windowLights[i];
                if (renderer == null)
                {
                    windowLights.RemoveAt(i);
                    continue;
                }

                var material = Application.isPlaying ? renderer.material : renderer.sharedMaterial;
                if (material == null) continue;
                material.color = lit ? new Color(1f, 0.74f, 0.34f) : new Color(0.17f, 0.52f, 0.68f);
                if (!material.HasProperty("_EmissionColor")) continue;
                material.SetColor("_EmissionColor", lit ? new Color(1.8f, 0.85f, 0.22f, 1f) : Color.black);
                SetEmissionKeyword(material, lit);
            }
        }

        private void ApplyBulbVisual(TimeOfDayMode mode)
        {
            for (int i = streetBulbs.Count - 1; i >= 0; i--)
            {
                var renderer = streetBulbs[i];
                if (renderer == null)
                {
                    streetBulbs.RemoveAt(i);
                    continue;
                }

                var material = Application.isPlaying ? renderer.material : renderer.sharedMaterial;
                if (material == null) continue;
                bool lit = mode != TimeOfDayMode.Day;
                Color baseColor = lit ? new Color(1f, 0.76f, 0.30f) : new Color(0.93f, 0.78f, 0.39f);
                material.color = baseColor;

                if (!material.HasProperty("_EmissionColor")) continue;
                material.SetColor("_EmissionColor", lit ? new Color(2.8f, 1.45f, 0.32f, 1f) : Color.black);
                SetEmissionKeyword(material, lit);
            }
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

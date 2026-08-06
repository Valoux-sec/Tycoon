using System;
using UnityEngine;

namespace ElectronicsRepairTycoon.Systems
{
    [Flags]
    public enum WeatherType
    {
        None = 0,
        Rain = 1,
        Fog = 2,
        Storm = 4,
        Clouds = 8
    }

    public sealed class WeatherController : MonoBehaviour
    {
        public static WeatherController Instance { get; private set; }
        public WeatherType ActiveWeather { get; private set; } = WeatherType.None;

        private ParticleSystem rainParticles;
        private ParticleSystem cloudParticles;
        private Light lightningLight;
        private bool initialized;
        private bool originalFog;
        private FogMode originalFogMode;
        private Color originalFogColor;
        private float originalFogDensity;
        private float originalLinearFogStart;
        private float originalLinearFogEnd;
        private TimeOfDayMode lastTimeOfDayMode;
        private float lightningTimer;
        private float flashRemaining;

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

        public event Action OnWeatherChanged;

        public void Initialize()
        {
            if (initialized) return;
            initialized = true;

            originalFog = RenderSettings.fog;
            originalFogMode = RenderSettings.fogMode;
            originalFogColor = RenderSettings.fogColor;
            originalFogDensity = RenderSettings.fogDensity;
            originalLinearFogStart = RenderSettings.fogStartDistance;
            originalLinearFogEnd = RenderSettings.fogEndDistance;
            lastTimeOfDayMode = GetCurrentTimeOfDay();

            CreateRainParticles();
            CreateCloudParticles();
            CreateLightningLight();
            ApplyVisuals();
        }

        public bool IsEnabled(WeatherType type)
        {
            return (ActiveWeather & type) == type;
        }

        public void ToggleWeather(WeatherType type)
        {
            SetWeather(IsEnabled(type) ? ActiveWeather & ~type : ActiveWeather | type);
        }

        public void SetWeather(WeatherType weather)
        {
            ActiveWeather = weather;
            ApplyVisuals();
            OnWeatherChanged?.Invoke();
        }

        public void ResetToDefaults()
        {
            SetWeather(WeatherType.None);
        }

        private void Update()
        {
            if (!initialized) return;

            TimeOfDayMode currentMode = GetCurrentTimeOfDay();
            if (currentMode != lastTimeOfDayMode)
            {
                lastTimeOfDayMode = currentMode;
                if (IsEnabled(WeatherType.Fog))
                    ApplyFog(true);
            }

            UpdateLightning();
        }

        private void CreateRainParticles()
        {
            var go = new GameObject("WeatherRain");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0f, 9f, 0f);
            rainParticles = go.AddComponent<ParticleSystem>();
            var main = rainParticles.main;
            main.loop = true;
            main.playOnAwake = false;
            main.simulationSpace = ParticleSystemSimulationSpace.Local;
            main.maxParticles = 900;
            main.startLifetime = new ParticleSystem.MinMaxCurve(0.65f, 1.15f);
            main.startSpeed = 0f;
            main.startSize = new ParticleSystem.MinMaxCurve(0.025f, 0.055f);
            main.startColor = new Color(0.62f, 0.78f, 1f, 0.6f);
            main.gravityModifier = 0f;

            var velocity = rainParticles.velocityOverLifetime;
            velocity.enabled = true;
            velocity.space = ParticleSystemSimulationSpace.Local;
            velocity.x = 0f;
            velocity.y = new ParticleSystem.MinMaxCurve(-15f, -20f);
            velocity.z = 0f;

            var emission = rainParticles.emission;
            emission.enabled = false;
            emission.rateOverTime = 260f;

            var shape = rainParticles.shape;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(18f, 0.2f, 13f);

            var renderer = rainParticles.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Stretch;
            renderer.lengthScale = 1.8f;
            renderer.velocityScale = 0.08f;
            var material = CreateParticleMaterial(new Color(0.48f, 0.7f, 1f, 0.62f));
            if (material != null)
                renderer.material = material;
        }

        private void CreateCloudParticles()
        {
            var go = new GameObject("WeatherClouds");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0f, 7.5f, 1f);
            cloudParticles = go.AddComponent<ParticleSystem>();
            var main = cloudParticles.main;
            main.loop = true;
            main.playOnAwake = false;
            main.simulationSpace = ParticleSystemSimulationSpace.Local;
            main.maxParticles = 16;
            main.startLifetime = 999f;
            main.startSpeed = 0f;
            main.startSize = new ParticleSystem.MinMaxCurve(2.2f, 4.8f);
            main.startColor = new Color(0.55f, 0.62f, 0.72f, 0.7f);

            var emission = cloudParticles.emission;
            emission.enabled = false;
            emission.rateOverTime = 5f;

            var shape = cloudParticles.shape;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(17f, 1.5f, 11f);

            var renderer = cloudParticles.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            var material = CreateParticleMaterial(new Color(0.58f, 0.65f, 0.75f, 0.58f));
            if (material != null)
                renderer.material = material;
        }

        private void CreateLightningLight()
        {
            var go = new GameObject("WeatherLightning");
            go.transform.SetParent(transform, false);
            go.transform.localPosition = new Vector3(0f, 6f, 0f);
            lightningLight = go.AddComponent<Light>();
            lightningLight.type = LightType.Point;
            lightningLight.range = 32f;
            lightningLight.color = new Color(0.72f, 0.84f, 1f);
            lightningLight.intensity = 0f;
            lightningLight.shadows = LightShadows.None;
        }

        private Material CreateParticleMaterial(Color color)
        {
            var shader = Shader.Find("Universal Render Pipeline/Particles/Unlit");
            if (shader == null)
                shader = Shader.Find("Universal Render Pipeline/Unlit");
            if (shader == null)
                shader = Shader.Find("Sprites/Default");
            if (shader == null)
                return null;

            var material = new Material(shader);
            material.color = color;
            if (material.HasProperty("_BaseColor"))
                material.SetColor("_BaseColor", color);
            if (material.HasProperty("_Surface"))
                material.SetFloat("_Surface", 1f);
            if (material.HasProperty("_ZWrite"))
                material.SetFloat("_ZWrite", 0f);
            material.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            return material;
        }

        private void ApplyVisuals()
        {
            if (!initialized) return;

            bool rain = IsEnabled(WeatherType.Rain);
            bool clouds = IsEnabled(WeatherType.Clouds);
            bool fog = IsEnabled(WeatherType.Fog);

            SetParticleState(rainParticles, rain);
            SetParticleState(cloudParticles, clouds);
            ApplyFog(fog);

            if (!IsEnabled(WeatherType.Storm))
            {
                lightningTimer = 0f;
                flashRemaining = 0f;
                if (lightningLight != null)
                {
                    lightningLight.enabled = false;
                    lightningLight.intensity = 0f;
                }
            }
        }

        private void SetParticleState(ParticleSystem particles, bool active)
        {
            if (particles == null) return;
            var emission = particles.emission;
            emission.enabled = active;
            if (active)
            {
                if (!particles.isPlaying)
                    particles.Play();
            }
            else if (particles.isPlaying)
            {
                particles.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
            }
        }

        private void ApplyFog(bool enabled)
        {
            if (!enabled)
            {
                RenderSettings.fog = originalFog;
                RenderSettings.fogMode = originalFogMode;
                RenderSettings.fogColor = originalFogColor;
                RenderSettings.fogDensity = originalFogDensity;
                RenderSettings.fogStartDistance = originalLinearFogStart;
                RenderSettings.fogEndDistance = originalLinearFogEnd;
                return;
            }

            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogDensity = GetCurrentTimeOfDay() == TimeOfDayMode.Night ? 0.035f : 0.022f;
            RenderSettings.fogColor = GetFogColor(GetCurrentTimeOfDay());
        }

        private void UpdateLightning()
        {
            if (!IsEnabled(WeatherType.Storm) || lightningLight == null)
                return;

            if (flashRemaining > 0f)
            {
                flashRemaining -= Time.deltaTime;
                lightningLight.enabled = true;
                lightningLight.intensity = 7f;
                if (flashRemaining <= 0f)
                {
                    lightningLight.enabled = false;
                    lightningLight.intensity = 0f;
                }
                return;
            }

            lightningTimer -= Time.deltaTime;
            if (lightningTimer > 0f) return;

            lightningTimer = UnityEngine.Random.Range(7f, 18f);
            flashRemaining = 0.12f;
            lightningLight.enabled = true;
            lightningLight.intensity = 7f;
        }

        private TimeOfDayMode GetCurrentTimeOfDay()
        {
            return TimeOfDayController.Instance != null
                ? TimeOfDayController.Instance.CurrentMode
                : TimeOfDayMode.Day;
        }

        private Color GetFogColor(TimeOfDayMode mode)
        {
            switch (mode)
            {
                case TimeOfDayMode.Dusk:
                    return new Color(0.34f, 0.28f, 0.38f, 1f);
                case TimeOfDayMode.Night:
                    return new Color(0.08f, 0.11f, 0.2f, 1f);
                default:
                    return new Color(0.62f, 0.69f, 0.75f, 1f);
            }
        }
    }
}

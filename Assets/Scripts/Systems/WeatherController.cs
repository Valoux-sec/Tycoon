using System;
using UnityEngine;
using UnityEngine.UI;

namespace ElectronicsRepairTycoon.Systems
{
    [Flags]
    public enum WeatherType
    {
        None = 0,
        Rain = 1,
        Fog = 2,
        Storm = 4
    }

    public sealed class WeatherController : MonoBehaviour
    {
        public static WeatherController Instance { get; private set; }
        public WeatherType ActiveWeather { get; private set; } = WeatherType.None;

        private const int RainBlockerLayer = 2;
        private const float RainSpawnHeight = 14f;
        private const float RainBoxHeight = 0.4f;
        private const float RainDensityPerSqm = 5f;
        private const float RainMaxRate = 6000f;
        private const float RainStormRateMultiplier = 1.35f;
        private const float RainMinSpeed = 20f;
        private const float RainMaxSpeed = 27f;
        private const float RainMinWindX = -2.4f;
        private const float RainMaxWindX = -1.2f;
        private const float RainMinWindZ = -0.4f;
        private const float RainMaxWindZ = 1.2f;
        private const int RainMaxParticles = 12000;

        private ParticleSystem rainParticles;
        private Transform rainRoot;
        private Transform rainBlocker;
        private BoxCollider rainBlockerCollider;
        private Material rainMaterial;
        private LayerMask rainCollisionMask;
        private Canvas rainOverlayCanvas;
        private RawImage rainOverlayA;
        private RawImage rainOverlayB;
        private float rainOverlayOffset;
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
            rainCollisionMask = LayerMask.GetMask("Ignore Raycast");

            CreateRainParticles();
            CreateRainOverlay();
            CreateRainBlocker();
            UpdateRainBlocker();
            Physics.SyncTransforms();
            CreateLightningLight();
            ApplyRainTint();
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

            UpdateRainOverlay();
            UpdateRainTracking();

            TimeOfDayMode currentMode = GetCurrentTimeOfDay();
            if (currentMode != lastTimeOfDayMode)
            {
                lastTimeOfDayMode = currentMode;
                ApplyRainTint();
                if (IsEnabled(WeatherType.Fog))
                    ApplyFog(true);
            }

            UpdateLightning();
        }

        private void CreateRainParticles()
        {
            var go = new GameObject("WeatherRain");
            go.transform.SetParent(transform, false);
            rainRoot = go.transform;
            rainParticles = go.AddComponent<ParticleSystem>();

            var main = rainParticles.main;
            main.loop = true;
            main.playOnAwake = false;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.maxParticles = RainMaxParticles;
            main.startLifetime = new ParticleSystem.MinMaxCurve(1.3f, 1.7f);
            main.startSpeed = 0f;
            main.startSize = new ParticleSystem.MinMaxCurve(0.015f, 0.03f);
            main.startColor = Color.white;
            main.gravityModifier = 0f;

            var velocity = rainParticles.velocityOverLifetime;
            velocity.enabled = true;
            velocity.space = ParticleSystemSimulationSpace.Local;
            velocity.x = new ParticleSystem.MinMaxCurve(RainMinWindX, RainMaxWindX);
            velocity.y = new ParticleSystem.MinMaxCurve(-RainMaxSpeed, -RainMinSpeed);
            velocity.z = new ParticleSystem.MinMaxCurve(RainMinWindZ, RainMaxWindZ);

            var emission = rainParticles.emission;
            emission.enabled = false;
            emission.rateOverTime = 100f;

            var shape = rainParticles.shape;
            shape.shapeType = ParticleSystemShapeType.Box;
            shape.scale = new Vector3(40f, RainBoxHeight, 30f);

            var collision = rainParticles.collision;
            collision.enabled = true;
            collision.type = ParticleSystemCollisionType.World;
            collision.mode = ParticleSystemCollisionMode.Collision3D;
            collision.collidesWith = rainCollisionMask;
            collision.maxCollisionShapes = 1;
            // Kill-on-collision: CollisionModule has no killOnCollision property; a very
            // high minKillSpeed makes every raindrop die as soon as it hits the blocker.
            collision.minKillSpeed = float.MaxValue;
            collision.maxKillSpeed = 10000f;
            collision.dampen = 0f;
            collision.bounce = 0f;
            collision.radiusScale = 0.5f;

            var renderer = rainParticles.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Stretch;
            renderer.lengthScale = 0.8f;
            renderer.velocityScale = 0.08f;
            rainMaterial = CreateParticleMaterial(Color.white);
            if (rainMaterial != null)
                renderer.material = rainMaterial;
        }

        private void CreateRainOverlay()
        {
            var go = new GameObject("WeatherRainOverlay");
            go.transform.SetParent(transform, false);

            rainOverlayCanvas = go.AddComponent<Canvas>();
            rainOverlayCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
            rainOverlayCanvas.sortingOrder = -50;

            var scaler = go.AddComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920f, 1080f);
            scaler.matchWidthOrHeight = 0.5f;

            var texture = GenerateRainTexture();
            rainOverlayA = CreateOverlayLayer(go.transform, "RainOverlay_Far", texture, new Color(0.85f, 0.9f, 1f, 0.10f), 8f);
            rainOverlayB = CreateOverlayLayer(go.transform, "RainOverlay_Near", texture, new Color(0.8f, 0.87f, 1f, 0.18f), 5f);
        }

        private RawImage CreateOverlayLayer(Transform parent, string name, Texture2D texture, Color color, float uvScale)
        {
            var layer = new GameObject(name);
            layer.transform.SetParent(parent, false);
            var rect = layer.AddComponent<RectTransform>();
            rect.anchorMin = Vector2.zero;
            rect.anchorMax = Vector2.one;
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;

            var image = layer.AddComponent<RawImage>();
            image.texture = texture;
            image.color = color;
            image.raycastTarget = false;
            image.uvRect = new Rect(0f, 0f, uvScale, uvScale);
            return image;
        }

        private Texture2D GenerateRainTexture()
        {
            const int size = 256;
            var texture = new Texture2D(size, size, TextureFormat.RGBA32, false);
            texture.filterMode = FilterMode.Bilinear;
            texture.wrapMode = TextureWrapMode.Repeat;
            texture.anisoLevel = 0;

            var pixels = new Color32[size * size];
            var rng = new System.Random(1337);

            for (int d = 0; d < 60; d++)
            {
                int x = rng.Next(0, size);
                int y = rng.Next(0, size);
                int radius = rng.Next(1, 3);
                byte alpha = (byte)rng.Next(70, 150);
                for (int dy = -radius; dy <= radius; dy++)
                {
                    for (int dx = -radius; dx <= radius; dx++)
                    {
                        if (dx * dx + dy * dy > radius * radius + 1) continue;
                        int px = (x + dx + size) % size;
                        int py = (y + dy + size) % size;
                        int index = py * size + px;
                        if (index >= 0 && index < pixels.Length)
                            pixels[index] = new Color32(255, 255, 255, alpha);
                    }
                }
            }

            for (int d = 0; d < 30; d++)
            {
                int x = rng.Next(0, size);
                int y = rng.Next(0, size);
                byte alpha = (byte)rng.Next(60, 120);
                int index = y * size + x;
                if (index >= 0 && index < pixels.Length)
                    pixels[index] = new Color32(255, 255, 255, alpha);
            }

            texture.SetPixels32(pixels);
            texture.Apply(false, true);
            return texture;
        }

        private void UpdateRainOverlay()
        {
            if (rainOverlayCanvas == null) return;

            bool active = IsEnabled(WeatherType.Rain);
            if (rainOverlayCanvas.gameObject.activeSelf != active)
                rainOverlayCanvas.gameObject.SetActive(active);
            if (!active) return;

            rainOverlayOffset += Time.deltaTime;
            if (rainOverlayA != null)
                rainOverlayA.uvRect = new Rect(0f, rainOverlayOffset * 0.4f, 8f, 8f);
            if (rainOverlayB != null)
                rainOverlayB.uvRect = new Rect(0.5f, rainOverlayOffset * 0.7f, 5f, 5f);
        }

        private void CreateRainBlocker()
        {
            var go = new GameObject("WeatherRainBlocker");
            go.transform.SetParent(transform, false);
            go.layer = RainBlockerLayer;
            rainBlocker = go.transform;
            rainBlockerCollider = go.AddComponent<BoxCollider>();
        }

        private void UpdateRainBlocker()
        {
            if (rainBlocker == null || rainBlockerCollider == null) return;
            var iso = IsometricSetup.Instance;
            if (iso == null) return;

            Vector2 room = iso.CurrentRoomSize;
            float roomWidth = Mathf.Max(IsometricSetup.BaseRoomWidth, room.x);
            float roomDepth = Mathf.Max(IsometricSetup.BaseRoomDepth, room.y);
            float centerX = (roomWidth - IsometricSetup.BaseRoomWidth) * 0.5f;
            float centerZ = (roomDepth - IsometricSetup.BaseRoomDepth) * 0.5f;

            rainBlocker.position = new Vector3(centerX, IsometricSetup.WallHeight + 0.05f, centerZ);
            rainBlockerCollider.size = new Vector3(
                roomWidth + IsometricSetup.WallThickness,
                0.3f,
                roomDepth + IsometricSetup.WallThickness);
        }

        private void UpdateRainTracking()
        {
            if (rainParticles == null || rainRoot == null) return;

            UpdateRainBlocker();

            var cam = SceneCamera.Main;
            if (cam == null || !cam.orthographic) return;

            Vector3 camPos = cam.transform.position;
            Vector3 fwd = cam.transform.forward;
            if (fwd.y >= -0.001f) return;
            Vector3 right = cam.transform.right;
            Vector3 up = cam.transform.up;
            float halfH = cam.orthographicSize;
            float halfW = halfH * cam.aspect;

            float minX = float.MaxValue, maxX = float.MinValue;
            float minZ = float.MaxValue, maxZ = float.MinValue;
            for (int pass = 0; pass < 2; pass++)
            {
                float height = pass == 0 ? 0f : RainSpawnHeight;
                for (int i = 0; i < 4; i++)
                {
                    float sx = (i & 1) == 0 ? -halfW : halfW;
                    float sy = (i & 2) == 0 ? -halfH : halfH;
                    Vector3 origin = camPos + right * sx + up * sy;
                    float t = (height - origin.y) / fwd.y;
                    Vector3 point = origin + fwd * t;
                    minX = Mathf.Min(minX, point.x);
                    maxX = Mathf.Max(maxX, point.x);
                    minZ = Mathf.Min(minZ, point.z);
                    maxZ = Mathf.Max(maxZ, point.z);
                }
            }

            float width = Mathf.Max(4f, (maxX - minX) * 1.2f);
            float depth = Mathf.Max(4f, (maxZ - minZ) * 1.2f);

            rainRoot.position = new Vector3((minX + maxX) * 0.5f, RainSpawnHeight, (minZ + maxZ) * 0.5f);

            var shape = rainParticles.shape;
            shape.scale = new Vector3(width, RainBoxHeight, depth);

            var emission = rainParticles.emission;
            float stormMultiplier = IsEnabled(WeatherType.Storm) ? RainStormRateMultiplier : 1f;
            emission.rateOverTime = Mathf.Min(RainDensityPerSqm * stormMultiplier * width * depth, RainMaxRate);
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
            bool fog = IsEnabled(WeatherType.Fog);

            SetParticleState(rainParticles, rain);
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

        private void ApplyRainTint()
        {
            Color color = GetRainColor(GetCurrentTimeOfDay());
            if (IsEnabled(WeatherType.Storm))
                color.a = Mathf.Min(1f, color.a * 1.25f);
            if (rainMaterial != null)
            {
                rainMaterial.color = color;
                if (rainMaterial.HasProperty("_BaseColor"))
                    rainMaterial.SetColor("_BaseColor", color);
            }
            if (rainOverlayA != null)
                rainOverlayA.color = new Color(color.r, color.g, color.b, color.a * 0.38f);
            if (rainOverlayB != null)
                rainOverlayB.color = new Color(color.r, color.g, color.b, color.a * 0.62f);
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

        private Color GetRainColor(TimeOfDayMode mode)
        {
            switch (mode)
            {
                case TimeOfDayMode.Dusk:
                    return new Color(0.58f, 0.63f, 0.78f, 0.4f);
                case TimeOfDayMode.Night:
                    return new Color(0.32f, 0.4f, 0.58f, 0.34f);
                default:
                    return new Color(0.72f, 0.8f, 0.95f, 0.42f);
            }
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

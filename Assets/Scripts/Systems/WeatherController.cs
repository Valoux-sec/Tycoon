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
        private const float RainDensityPerSqm = 2.8f;
        private const float RainMaxRate = 4800f;
        private const float RainStormRateMultiplier = 1.3f;
        private const float RainMinSpeed = 18f;
        private const float RainMaxSpeed = 24f;
        private const float RainMinWindX = -1.8f;
        private const float RainMaxWindX = -0.8f;
        private const float RainMinWindZ = -0.25f;
        private const float RainMaxWindZ = 0.8f;
        private const int RainMaxParticles = 7000;
        private const int WeatherAudioSampleRate = 22050;
        private const float WeatherAudioFadeSpeed = 0.9f;
        private const float LightningDuration = 0.22f;

        private ParticleSystem rainParticles;
        private Transform rainRoot;
        private Transform rainBlocker;
        private BoxCollider rainBlockerCollider;
        private Material rainMaterial;
        private Texture2D rainParticleTexture;
        private Texture2D rainOverlayTexture;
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
        private bool rainTrackingDirty = true;
        private Vector3 lastRainCameraPosition;
        private Quaternion lastRainCameraRotation;
        private float lastRainCameraAspect;
        private float lastRainCameraSize;
        private AudioSource rainAudioSource;
        private AudioSource windAudioSource;
        private AudioSource thunderAudioSource;
        private AudioClip rainAudioClip;
        private AudioClip windAudioClip;
        private AudioClip thunderAudioClip;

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
            if (initialized)
                ApplyFog(false);

            if (rainMaterial != null)
                Destroy(rainMaterial);
            if (rainParticleTexture != null)
                Destroy(rainParticleTexture);
            if (rainOverlayTexture != null)
                Destroy(rainOverlayTexture);
            if (rainAudioClip != null)
                Destroy(rainAudioClip);
            if (windAudioClip != null)
                Destroy(windAudioClip);
            if (thunderAudioClip != null)
                Destroy(thunderAudioClip);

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
            CreateWeatherAudio();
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
            bool wasStorm = IsEnabled(WeatherType.Storm);
            ActiveWeather = weather;
            rainTrackingDirty = true;
            if (!wasStorm && IsEnabled(WeatherType.Storm))
            {
                lightningTimer = UnityEngine.Random.Range(3f, 8f);
                flashRemaining = 0f;
            }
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
            UpdateWeatherAudio();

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
            collision.minKillSpeed = 0f;
            collision.maxKillSpeed = 10000f;
            collision.lifetimeLoss = 1f;
            collision.dampen = 0f;
            collision.bounce = 0f;
            collision.radiusScale = 0.5f;

            var renderer = rainParticles.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Stretch;
            renderer.lengthScale = 0.95f;
            renderer.velocityScale = 0.11f;
            renderer.enableGPUInstancing = true;
            rainParticleTexture = GenerateRainParticleTexture();
            rainMaterial = CreateParticleMaterial(Color.white, rainParticleTexture);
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

            rainOverlayTexture = GenerateRainTexture();
            rainOverlayA = CreateOverlayLayer(go.transform, "RainOverlay_Far", rainOverlayTexture, new Color(0.85f, 0.9f, 1f, 0.07f), 7f);
            rainOverlayB = CreateOverlayLayer(go.transform, "RainOverlay_Near", rainOverlayTexture, new Color(0.8f, 0.87f, 1f, 0.11f), 4f);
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
            for (int streak = 0; streak < 92; streak++)
            {
                int startX = rng.Next(0, size);
                int startY = rng.Next(0, size);
                int length = rng.Next(20, 58);
                float drift = rng.Next(-12, -3);
                float strength = (float)(0.22 + rng.NextDouble() * 0.42);
                int thickness = rng.Next(0, 2);

                for (int step = 0; step < length; step++)
                {
                    float progress = step / (float)(length - 1);
                    float edgeFade = Mathf.SmoothStep(0f, 1f, Mathf.Min(progress * 4f, (1f - progress) * 4f));
                    int centerX = Mathf.RoundToInt(startX + drift * progress);
                    int centerY = (startY + step) % size;
                    byte alpha = (byte)Mathf.Clamp(Mathf.RoundToInt(255f * strength * edgeFade), 0, 255);

                    for (int offset = -thickness; offset <= thickness; offset++)
                    {
                        int px = (centerX + offset + size) % size;
                        int py = centerY;
                        int index = py * size + px;
                        if (alpha > pixels[index].a)
                            pixels[index] = new Color32(220, 235, 255, alpha);
                    }
                }
            }

            texture.SetPixels32(pixels);
            texture.Apply(false, true);
            return texture;
        }

        private Texture2D GenerateRainParticleTexture()
        {
            const int width = 16;
            const int height = 96;
            var texture = new Texture2D(width, height, TextureFormat.RGBA32, false);
            texture.filterMode = FilterMode.Bilinear;
            texture.wrapMode = TextureWrapMode.Clamp;
            var pixels = new Color32[width * height];

            for (int y = 0; y < height; y++)
            {
                float verticalFade = Mathf.SmoothStep(0f, 1f, Mathf.Min(y / 18f, (height - 1 - y) / 18f));
                for (int x = 0; x < width; x++)
                {
                    float distance = Mathf.Abs(x - (width - 1) * 0.5f) / ((width - 1) * 0.5f);
                    float horizontalFade = Mathf.Clamp01(1f - distance * distance);
                    byte alpha = (byte)Mathf.Clamp(Mathf.RoundToInt(255f * verticalFade * horizontalFade), 0, 255);
                    pixels[y * width + x] = new Color32(205, 230, 255, alpha);
                }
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

            bool cameraChanged = rainTrackingDirty
                || (cam.transform.position - lastRainCameraPosition).sqrMagnitude > 0.0025f
                || Quaternion.Angle(cam.transform.rotation, lastRainCameraRotation) > 0.35f
                || Mathf.Abs(cam.aspect - lastRainCameraAspect) > 0.005f
                || Mathf.Abs(cam.orthographicSize - lastRainCameraSize) > 0.01f;
            if (!cameraChanged) return;

            rainRoot.position = new Vector3((minX + maxX) * 0.5f, RainSpawnHeight, (minZ + maxZ) * 0.5f);

            var shape = rainParticles.shape;
            shape.scale = new Vector3(width, RainBoxHeight, depth);

            var emission = rainParticles.emission;
            float stormMultiplier = IsEnabled(WeatherType.Storm) ? RainStormRateMultiplier : 1f;
            emission.rateOverTime = Mathf.Min(RainDensityPerSqm * stormMultiplier * width * depth, RainMaxRate);
            lastRainCameraPosition = cam.transform.position;
            lastRainCameraRotation = cam.transform.rotation;
            lastRainCameraAspect = cam.aspect;
            lastRainCameraSize = cam.orthographicSize;
            rainTrackingDirty = false;
        }

        private void CreateWeatherAudio()
        {
            rainAudioSource = CreateWeatherAudioSource("WeatherRainAudio", true);
            windAudioSource = CreateWeatherAudioSource("WeatherWindAudio", true);
            thunderAudioSource = CreateWeatherAudioSource("WeatherThunderAudio", false);

            rainAudioClip = GenerateRainAudioClip();
            windAudioClip = GenerateWindAudioClip();
            thunderAudioClip = GenerateThunderAudioClip();
            rainAudioSource.clip = rainAudioClip;
            windAudioSource.clip = windAudioClip;

            var rainFilter = rainAudioSource.gameObject.AddComponent<AudioLowPassFilter>();
            rainFilter.cutoffFrequency = 5200f;
            rainFilter.lowpassResonanceQ = 0.7f;
            var windFilter = windAudioSource.gameObject.AddComponent<AudioLowPassFilter>();
            windFilter.cutoffFrequency = 900f;
            windFilter.lowpassResonanceQ = 0.8f;
        }

        private AudioSource CreateWeatherAudioSource(string name, bool loop)
        {
            var go = new GameObject(name);
            go.transform.SetParent(transform, false);
            var source = go.AddComponent<AudioSource>();
            source.playOnAwake = false;
            source.loop = loop;
            source.spatialBlend = 0f;
            source.dopplerLevel = 0f;
            source.volume = 0f;
            source.priority = 128;
            return source;
        }

        private void UpdateWeatherAudio()
        {
            if (rainAudioSource == null || windAudioSource == null)
                return;

            float delta = Mathf.Max(0f, Time.unscaledDeltaTime) * WeatherAudioFadeSpeed;
            float rainTarget = IsEnabled(WeatherType.Rain)
                ? (IsEnabled(WeatherType.Storm) ? 0.32f : 0.24f)
                : 0f;
            float windTarget = IsEnabled(WeatherType.Storm)
                ? 0.14f
                : (IsEnabled(WeatherType.Fog) ? 0.045f : 0f);

            rainAudioSource.volume = Mathf.MoveTowards(rainAudioSource.volume, rainTarget, delta);
            windAudioSource.volume = Mathf.MoveTowards(windAudioSource.volume, windTarget, delta);

            UpdateLoopingAudioSource(rainAudioSource, rainTarget);
            UpdateLoopingAudioSource(windAudioSource, windTarget);
        }

        private void UpdateLoopingAudioSource(AudioSource source, float targetVolume)
        {
            if (source == null) return;
            if (targetVolume > 0f)
            {
                if (!source.isPlaying)
                    source.Play();
            }
            else if (source.isPlaying && source.volume <= 0.001f)
            {
                source.Stop();
            }
        }

        private AudioClip GenerateRainAudioClip()
        {
            const int seconds = 4;
            int sampleCount = WeatherAudioSampleRate * seconds;
            var data = new float[sampleCount * 2];
            var rng = new System.Random(4817);
            float lowNoise = 0f;

            for (int i = 0; i < sampleCount; i++)
            {
                float white = (float)(rng.NextDouble() * 2.0 - 1.0);
                lowNoise = Mathf.Lerp(lowNoise, white, 0.035f);
                float highNoise = white - lowNoise;
                float sample = lowNoise * 0.42f + highNoise * 0.12f;
                data[i * 2] = sample;
                data[i * 2 + 1] = sample * 0.96f;
            }

            SmoothAudioLoop(data, sampleCount, 2, WeatherAudioSampleRate / 12);
            var clip = AudioClip.Create("WeatherRainLoop", sampleCount, 2, WeatherAudioSampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip GenerateWindAudioClip()
        {
            const int seconds = 5;
            int sampleCount = WeatherAudioSampleRate * seconds;
            var data = new float[sampleCount * 2];
            var rng = new System.Random(9271);
            float lowNoise = 0f;

            for (int i = 0; i < sampleCount; i++)
            {
                float white = (float)(rng.NextDouble() * 2.0 - 1.0);
                lowNoise = Mathf.Lerp(lowNoise, white, 0.012f);
                float pulse = 0.65f + 0.35f * Mathf.Sin(i / (float)WeatherAudioSampleRate * Mathf.PI * 2f / 3.2f);
                float sample = lowNoise * 0.7f * pulse;
                data[i * 2] = sample;
                data[i * 2 + 1] = sample * 0.92f;
            }

            SmoothAudioLoop(data, sampleCount, 2, WeatherAudioSampleRate / 10);
            var clip = AudioClip.Create("WeatherWindLoop", sampleCount, 2, WeatherAudioSampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private AudioClip GenerateThunderAudioClip()
        {
            const float duration = 2.8f;
            int sampleCount = Mathf.RoundToInt(WeatherAudioSampleRate * duration);
            var data = new float[sampleCount * 2];
            var rng = new System.Random(6412);

            for (int i = 0; i < sampleCount; i++)
            {
                float time = i / (float)WeatherAudioSampleRate;
                float attack = Mathf.Clamp01(time / 0.018f);
                float decay = Mathf.Exp(-time * 1.65f);
                float frequency = Mathf.Lerp(82f, 38f, Mathf.Clamp01(time / duration));
                float boom = Mathf.Sin(2f * Mathf.PI * frequency * time) * 0.72f;
                boom += Mathf.Sin(2f * Mathf.PI * 47f * time) * 0.24f;
                float rumble = (float)(rng.NextDouble() * 2.0 - 1.0) * 0.32f;
                float sample = (boom + rumble) * attack * decay * 0.7f;
                data[i * 2] = sample;
                data[i * 2 + 1] = sample * 0.88f;
            }

            var clip = AudioClip.Create("WeatherThunder", sampleCount, 2, WeatherAudioSampleRate, false);
            clip.SetData(data, 0);
            return clip;
        }

        private void SmoothAudioLoop(float[] data, int sampleCount, int channels, int crossfadeSamples)
        {
            int fade = Mathf.Clamp(crossfadeSamples, 1, sampleCount / 2);
            for (int i = 0; i < fade; i++)
            {
                float t = (i + 1f) / (fade + 1f);
                int start = i * channels;
                int end = (sampleCount - fade + i) * channels;
                for (int channel = 0; channel < channels; channel++)
                {
                    float blended = Mathf.Lerp(data[end + channel], data[start + channel], t);
                    data[start + channel] = blended;
                    data[end + channel] = blended;
                }
            }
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

        private Material CreateParticleMaterial(Color color, Texture texture)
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
            if (texture != null)
            {
                if (material.HasProperty("_BaseMap"))
                    material.SetTexture("_BaseMap", texture);
                if (material.HasProperty("_MainTex"))
                    material.SetTexture("_MainTex", texture);
            }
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

            ApplyRainTint();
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
                if (thunderAudioSource != null)
                    thunderAudioSource.Stop();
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
                float progress = 1f - Mathf.Clamp01(flashRemaining / LightningDuration);
                float envelope = progress < 0.16f
                    ? progress / 0.16f
                    : 1f - Mathf.Clamp01((progress - 0.16f) / 0.84f);
                if (progress > 0.48f && progress < 0.62f)
                    envelope *= 0.55f;
                lightningLight.enabled = true;
                lightningLight.intensity = 8.5f * Mathf.Clamp01(envelope);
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
            flashRemaining = LightningDuration;
            lightningLight.enabled = true;
            lightningLight.intensity = 0f;
            PlayThunder();
        }

        private void PlayThunder()
        {
            if (thunderAudioSource == null || thunderAudioClip == null)
                return;

            thunderAudioSource.pitch = UnityEngine.Random.Range(0.88f, 1.04f);
            thunderAudioSource.PlayOneShot(thunderAudioClip, UnityEngine.Random.Range(0.7f, 0.95f));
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

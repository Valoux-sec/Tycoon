using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public sealed class ExteriorEnvironmentController : MonoBehaviour
    {
        private const string RootName = "ExteriorVisualEnvironment";
        private const float ExteriorOffsetZ = -0.85f;
        private const float ExteriorWidth = 40f;
        private const float RoadMinX = -19.5f;
        private const float RoadMaxX = 19.5f;
        private const float CrossingCenterX = 8f;
        private const float RoadCenterZ = -8.45f;
        private const float RoadDepth = 7.00f;
        private const float InnerRoadEdgeZ = -4.95f;
        private const float OuterRoadEdgeZ = -11.95f;
        private const float InnerSidewalkCenterZ = -4.25f;
        private const float OuterSidewalkCenterZ = -12.66f;
        private const float OuterDecorZ = -13.75f;
        private const float ExteriorGroundCenterZ = -9.40f;
        private const float ExteriorGroundDepth = 16.00f;
        private const float ForwardLaneNearZ = -5.65f;
        private const float ForwardLaneFarZ = -7.35f;
        private const float ReverseLaneNearZ = -9.55f;
        private const float ReverseLaneFarZ = -11.25f;
        private const float RoadSurfaceY = 0.025f;
        private const float SidewalkSurfaceY = 0.08f;
        private const float BikeWheelLiftY = 0.06f;

        private static readonly int[] LampIndices = { 1, -1, 2, -2, 3, -3 };

        private Transform visualRoot;
        private readonly Dictionary<Color, Material> decorMaterials = new Dictionary<Color, Material>();
        private float trafficLightTimer;
        private int trafficLightPhase = -1;
        private float headlightLogTimer;
        private readonly Dictionary<string, bool> loggedHeadlightState = new Dictionary<string, bool>();

        private void OnDestroy()
        {
            foreach (var material in decorMaterials.Values)
            {
                if (material != null)
                    DestroyForBake(material);
            }

            decorMaterials.Clear();
        }

        private void Update()
        {
            if (visualRoot == null) return;

            headlightLogTimer += Time.deltaTime;
            if (headlightLogTimer >= 1f)
            {
                headlightLogTimer = 0f;
                LogHeadlightVisibility();
            }

            trafficLightTimer += Time.deltaTime;
            int phase = Mathf.FloorToInt(trafficLightTimer / 4f) % 3;
            if (phase == trafficLightPhase) return;

            trafficLightPhase = phase;
            ApplyTrafficLightPhase(phase);
        }

        private void LogHeadlightVisibility()
        {
            if (visualRoot == null) return;
            var cam = SceneCamera.Main;
            if (cam == null) return;

            var planes = GeometryUtility.CalculateFrustumPlanes(cam);
            foreach (var vehicle in visualRoot.GetComponentsInChildren<Transform>(true))
            {
                if (vehicle.parent != visualRoot) continue;
                if (!vehicle.name.StartsWith("TrafficVehicle_")) continue;

                bool vehicleInFrustum = GeometryUtility.TestPlanesAABB(planes, new Bounds(
                    vehicle.position, Vector3.one * 4f));

                foreach (var light in vehicle.GetComponentsInChildren<Light>(true))
                {
                    if (!light.name.StartsWith("VehicleHeadlight_")) continue;

                    bool state = light.enabled && vehicleInFrustum;
                    string key = vehicle.name + "/" + light.name;
                    if (loggedHeadlightState.TryGetValue(key, out bool last) && last == state)
                        continue;

                    loggedHeadlightState[key] = state;
                    Debug.Log("[Dbg][Light] " + key + " car=" + vehicle.position.ToString("F1")
                        + " enabled=" + light.enabled + " carInFrustum=" + vehicleInFrustum + " -> "
                        + (state ? "CONE VISIBLE" : "cone hors-champ"));
                }
            }
        }

        public void EnsureBuilt()
        {
            if (visualRoot == null)
                visualRoot = transform.Find(RootName);

            if (visualRoot != null)
            {
                if (visualRoot.GetComponent<PersistentWorkshopObject>() != null)
                {
                    // Scène cuite : la géométrie statique (route, marquages, mobilier,
                    // arbres, feux, enseigne...) est gardée telle quelle. Seul le contenu
                    // runtime (véhicules, piétons) et les lumières sont gérés ici.
                    // IMPORTANT: réappliquer l'offset Z idempotentement (règle 25 AGENTS)
                    visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
                    EnsureCoreExteriorContent();
                    EnsureStreetLights();
                    RefreshVehiclePlacement();
                    RefreshPedestrianPlacement();
                    EnsureExteriorRenderersAndColliders();
                    RegisterExistingStreetLights();
                    RegisterExistingVehicleHeadlights();
                    RegisterExistingWindowLights();
                    ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
                    return;
                }

                visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
                EnsureMissingExteriorSections();
                EnsureExpandedExterior();
                EnsureCoreExteriorContent();
                EnsureStreetLights();
                RefreshVehiclePlacement();
                RefreshPedestrianPlacement();
                EnsureExteriorRenderersAndColliders();
                RegisterExistingStreetLights();
                RegisterExistingVehicleHeadlights();
                RegisterExistingWindowLights();
                ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
                LogExteriorPositions();
                return;
            }

            var root = new GameObject(RootName);
            root.transform.SetParent(transform, false);
            visualRoot = root.transform;
            visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);

            BuildGroundAndRoad();
            BuildStreetFurniture();
            BuildTraffic();
            BuildPedestrians();
            EnsureExpandedExterior();
            RefreshVehiclePlacement();
            RefreshPedestrianPlacement();
            RegisterExistingStreetLights();
            RegisterExistingVehicleHeadlights();
            RegisterExistingWindowLights();
            ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
            LogExteriorPositions();
        }

#if UNITY_EDITOR
        public void CreateEditorPreview()
        {
            var existingRoot = transform.Find(RootName);
            if (existingRoot != null)
            {
                visualRoot = existingRoot;
                if (visualRoot.GetComponent<PersistentWorkshopObject>() == null)
                    visualRoot.gameObject.AddComponent<PersistentWorkshopObject>();
                EnsureMissingExteriorSections();
                EnsureExpandedExterior();
                EnsureExteriorRenderersAndColliders();
                decorMaterials.Clear();
                return;
            }

            var root = new GameObject(RootName);
            root.transform.SetParent(transform, false);
            visualRoot = root.transform;
            visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
            if (root.GetComponent<PersistentWorkshopObject>() == null)
                root.AddComponent<PersistentWorkshopObject>();

            BuildGroundAndRoad();
            BuildStreetFurniture();
            EnsureExpandedExterior();
            EnsureExteriorRenderersAndColliders();

            decorMaterials.Clear();
        }
#endif

        private void LogExteriorPositions()
        {
            if (visualRoot == null) return;

            var road = visualRoot.Find("Road");
            string roadInfo = road != null
                ? $"world=({road.position.x:F2}, {road.position.y:F2}, {road.position.z:F2})"
                : "road=missing";
            Debug.Log($"[Dbg][Exterior] visualRoot world=({visualRoot.position.x:F2}, {visualRoot.position.y:F2}, {visualRoot.position.z:F2}) local=({visualRoot.localPosition.x:F2}, {visualRoot.localPosition.y:F2}, {visualRoot.localPosition.z:F2}) Road {roadInfo}");
        }

        private void EnsureMissingExteriorSections()
        {
            if (visualRoot == null) return;

            if (visualRoot.Find("ExteriorGround") == null)
                CreateCube("ExteriorGround", new Vector3(0f, -0.12f, ExteriorGroundCenterZ), new Vector3(ExteriorWidth, 0.12f, ExteriorGroundDepth), new Color(0.30f, 0.38f, 0.34f));
            if (visualRoot.Find("Road") == null)
                CreateCube("Road", new Vector3(0f, 0.005f, RoadCenterZ), new Vector3(ExteriorWidth, 0.04f, RoadDepth), new Color(0.075f, 0.09f, 0.11f));
            if (visualRoot.Find("InnerSidewalk") == null)
                CreateCube("InnerSidewalk", new Vector3(0f, 0.04f, InnerSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.62f, 0.63f, 0.60f));
            if (visualRoot.Find("OuterSidewalk") == null)
                CreateCube("OuterSidewalk", new Vector3(0f, 0.04f, OuterSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.56f, 0.58f, 0.56f));
            if (visualRoot.Find("CrossingRamp_Inner") == null)
                CreateCube("CrossingRamp_Inner", new Vector3(CrossingCenterX, 0.07f, InnerRoadEdgeZ - 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.48f, 0.54f, 0.52f));
            if (visualRoot.Find("CrossingRamp_Outer") == null)
                CreateCube("CrossingRamp_Outer", new Vector3(CrossingCenterX, 0.07f, OuterRoadEdgeZ + 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.44f, 0.50f, 0.48f));

            for (int i = 0; i < LampIndices.Length; i++)
            {
                int lampIndex = LampIndices[i];
                if (visualRoot.Find("LampHead_" + lampIndex) == null)
                    CreateStreetFurniture(lampIndex);
            }
        }

        private void EnsureCoreExteriorContent()
        {
            if (visualRoot == null) return;

            RemoveRemovedExteriorContent();
            EnsureTrafficVehicles();
            EnsurePedestrians();
            EnsureExistingPedestrianGraphicDetails();
        }

        private void EnsurePedestrians()
        {
            if (visualRoot == null) return;

            for (int i = 0; i < PedestrianDefs.Length; i++)
            {
                var def = PedestrianDefs[i];
                if (visualRoot.Find("Pedestrian_" + def.suffix) == null)
                    CreatePedestrian(def);
            }
        }

        private void EnsureExteriorRenderersAndColliders()
        {
            if (visualRoot == null) return;

            foreach (var renderer in visualRoot.GetComponentsInChildren<Renderer>(true))
                ConfigureExteriorRenderer(renderer, renderer.transform.localScale);
        }

        private void EnsureStreetLights()
        {
            if (visualRoot == null) return;

            for (int i = 0; i < LampIndices.Length; i++)
            {
                int lampIndex = LampIndices[i];
                var lampHead = visualRoot.Find("LampHead_" + lampIndex);
                if (lampHead != null)
                    CreateStreetLight(lampHead.gameObject, lampIndex);
            }
        }

        private void RegisterExistingStreetLights()
        {
            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay == null || visualRoot == null) return;

            foreach (var light in visualRoot.GetComponentsInChildren<Light>(true))
            {
                if (light.type == LightType.Spot && light.name.StartsWith("LampLight_"))
                    timeOfDay.RegisterStreetLight(light);
            }
        }

        private void RefreshVehiclePlacement()
        {
            if (visualRoot == null) return;

            foreach (var vehicle in visualRoot.GetComponentsInChildren<Transform>(true))
            {
                if (vehicle.parent != visualRoot) continue;
                if (!vehicle.name.StartsWith("TrafficVehicle_")) continue;

                if (vehicle.localScale.x < 0f)
                {
                    vehicle.localScale = Vector3.one;
                    vehicle.localRotation = Quaternion.Euler(0f, 180f, 0f);
                }

                vehicle.localPosition = new Vector3(vehicle.localPosition.x, RoadSurfaceY, vehicle.localPosition.z);
            }
        }

        private void RefreshPedestrianPlacement()
        {
            if (visualRoot == null) return;

            foreach (var pedestrian in visualRoot.GetComponentsInChildren<Transform>(true))
            {
                if (pedestrian.parent != visualRoot) continue;
                if (!pedestrian.name.StartsWith("Pedestrian_")) continue;

                if (pedestrian.localScale.x < 0f)
                    pedestrian.localScale = Vector3.one;

                pedestrian.localPosition = new Vector3(pedestrian.localPosition.x, PedestrianSurfaceY, pedestrian.localPosition.z);
            }
        }

        private void RegisterExistingVehicleHeadlights()
        {
            if (visualRoot == null) return;
            RegisterVehicleHeadlightsForObject(visualRoot.gameObject);
        }

        public void RegisterVehicleHeadlightsForObject(GameObject vehicleRoot)
        {
            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay == null || vehicleRoot == null) return;

            foreach (var light in vehicleRoot.GetComponentsInChildren<Light>(true))
            {
                if (!light.name.StartsWith("VehicleHeadlight_")) continue;

                var bulb = light.transform.parent != null
                    ? light.transform.parent.GetComponent<Renderer>()
                    : null;

                timeOfDay.RegisterVehicleHeadlight(light, bulb);
            }

            foreach (var renderer in vehicleRoot.GetComponentsInChildren<Renderer>(true))
            {
                var material = renderer != null ? renderer.sharedMaterial : null;
                var emissionMap = material != null && material.HasProperty("_EmissionMap")
                    ? material.GetTexture("_EmissionMap")
                    : null;
                if (emissionMap == null || !emissionMap.name.StartsWith("EmissionMask_Palette_"))
                    continue;

                timeOfDay.RegisterVehicleHeadlightBulb(renderer);
            }
        }

        private TimeOfDayController ResolveTimeOfDayController()
        {
            if (TimeOfDayController.Instance != null)
                return TimeOfDayController.Instance;

            return GetComponent<TimeOfDayController>();
        }

        private void RegisterExistingWindowLights()
        {
            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay == null || visualRoot == null) return;

            foreach (var renderer in visualRoot.GetComponentsInChildren<Renderer>(true))
            {
                if (renderer.name.StartsWith("EmissiveWindow_") || renderer.name == "Window_-1" || renderer.name == "Window_1")
                    timeOfDay.RegisterWindowLight(renderer);
            }
        }

        private void CreateStreetLight(GameObject lampHead, int index)
        {
            if (lampHead == null || lampHead.transform.Find("LampLight_" + index) != null) return;

            var lightObject = new GameObject("LampLight_" + index);
            lightObject.transform.SetParent(lampHead.transform, false);
            lightObject.transform.localPosition = new Vector3(0f, -0.08f, 0f);
            lightObject.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            var light = lightObject.AddComponent<Light>();
            light.type = LightType.Spot;
            light.range = 5.5f;
            light.spotAngle = 65f;
            light.innerSpotAngle = 35f;
            light.intensity = 1.4f;
            light.color = new Color(1f, 0.78f, 0.42f);
            light.shadows = LightShadows.None;

            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay != null)
                timeOfDay.RegisterStreetLight(light);
        }

        private void BuildGroundAndRoad()
        {
            CreateCube("ExteriorGround", new Vector3(0f, -0.12f, ExteriorGroundCenterZ), new Vector3(ExteriorWidth, 0.12f, ExteriorGroundDepth), new Color(0.30f, 0.38f, 0.34f));
            CreateCube("Road", new Vector3(0f, 0.005f, RoadCenterZ), new Vector3(ExteriorWidth, 0.04f, RoadDepth), new Color(0.075f, 0.09f, 0.11f));
            CreateCube("InnerSidewalk", new Vector3(0f, 0.04f, InnerSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.62f, 0.63f, 0.60f));
            CreateCube("OuterSidewalk", new Vector3(0f, 0.04f, OuterSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.56f, 0.58f, 0.56f));

            var centerMarkMaterial = GetDecorMaterial(new Color(0.88f, 0.74f, 0.28f));
            CreateRoadMarking("CenterLine_A", -5.2f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_B", 0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_C", 5.2f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_D", -10.4f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_E", 10.4f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_F", -16.0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_G", 16.0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);

            var laneMarkMaterial = GetDecorMaterial(new Color(0.82f, 0.84f, 0.80f));
            CreateRoadMarking("LaneDivider_Forward_A", -5.2f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_B", 0f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_C", 5.2f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_D", -10.4f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_E", 10.4f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_F", -16.0f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_G", 16.0f, -6.50f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_A", -5.2f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_B", 0f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_C", 5.2f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_D", -10.4f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_E", 10.4f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_F", -16.0f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_G", 16.0f, -10.40f, laneMarkMaterial, 3.6f, 0.035f);

            var edgeMaterial = GetDecorMaterial(new Color(0.72f, 0.74f, 0.70f));
            CreateRoadMarking("RoadEdge_Inner", 0f, InnerRoadEdgeZ, edgeMaterial, 22f, 0.045f);
            CreateRoadMarking("RoadEdge_Outer", 0f, OuterRoadEdgeZ, edgeMaterial, 22f, 0.045f);

            var crossingMaterial = GetDecorMaterial(new Color(0.94f, 0.94f, 0.88f));
            for (int i = -4; i <= 4; i++)
                CreateCrosswalkStripe("Crossing_" + i, i * 0.55f, crossingMaterial);

            CreateCube("CrossingRamp_Inner", new Vector3(CrossingCenterX, 0.07f, InnerRoadEdgeZ - 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.48f, 0.54f, 0.52f));
            CreateCube("CrossingRamp_Outer", new Vector3(CrossingCenterX, 0.07f, OuterRoadEdgeZ + 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.44f, 0.50f, 0.48f));
        }

        private void CreateRoadMarking(string name, float x, float z, Material material, float length, float width)
        {
            CreateCube(name, new Vector3(x, 0.032f, z), new Vector3(length, 0.012f, width), material);
        }

        private void EnsureExpandedExterior()
        {
            if (visualRoot == null) return;

            SetWidth("ExteriorGround", ExteriorWidth);
            SetDepth("ExteriorGround", ExteriorGroundDepth);
            SetLocalPosition("ExteriorGround", new Vector3(0f, -0.12f, ExteriorGroundCenterZ));
            SetWidth("Road", ExteriorWidth);
            SetDepth("Road", RoadDepth);
            SetLocalPosition("Road", new Vector3(0f, 0.005f, RoadCenterZ));
            SetWidth("InnerSidewalk", ExteriorWidth);
            SetLocalPosition("InnerSidewalk", new Vector3(0f, 0.04f, InnerSidewalkCenterZ));
            SetWidth("OuterSidewalk", ExteriorWidth);
            SetLocalPosition("OuterSidewalk", new Vector3(0f, 0.04f, OuterSidewalkCenterZ));
            SetWidth("RoadEdge_Inner", ExteriorWidth);
            SetWidth("RoadEdge_Outer", ExteriorWidth);

            var centerMaterial = ModelGenerator.NewMat(new Color(0.88f, 0.74f, 0.28f), 0f);
            EnsureRoadMarking("CenterLine_A", -5.2f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_B", 0f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_C", 5.2f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_D", -10.4f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_E", 10.4f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_F", -16.0f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);
            EnsureRoadMarking("CenterLine_G", 16.0f, RoadCenterZ, centerMaterial, 3.6f, 0.055f);

            var laneMaterial = ModelGenerator.NewMat(new Color(0.82f, 0.84f, 0.80f), 0f);
            EnsureRoadMarking("LaneDivider_Forward_A", -5.2f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_B", 0f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_C", 5.2f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_D", -10.4f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_E", 10.4f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_F", -16.0f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_G", 16.0f, -6.50f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_A", -5.2f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_B", 0f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_C", 5.2f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_D", -10.4f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_E", 10.4f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_F", -16.0f, -10.40f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_G", 16.0f, -10.40f, laneMaterial, 3.6f, 0.035f);
            var edgeMaterial = GetDecorMaterial(new Color(0.72f, 0.74f, 0.70f));
            EnsureRoadMarking("RoadEdge_Inner", 0f, InnerRoadEdgeZ, edgeMaterial, ExteriorWidth, 0.045f);
            EnsureRoadMarking("RoadEdge_Outer", 0f, OuterRoadEdgeZ, edgeMaterial, ExteriorWidth, 0.045f);

            var crossingMaterial = GetDecorMaterial(new Color(0.94f, 0.94f, 0.88f));
            for (int i = -4; i <= 4; i++)
                EnsureCrosswalkStripe("Crossing_" + i, i * 0.55f, crossingMaterial);

            SetCrossingRamp("CrossingRamp_Inner", InnerRoadEdgeZ - 0.10f);
            SetCrossingRamp("CrossingRamp_Outer", OuterRoadEdgeZ + 0.10f);
            EnsureParkingMarkings();
            BuildAdditionalStreetDecor();
        }

        private void EnsureParkingMarkings()
        {
            var parkingMaterial = GetDecorMaterial(new Color(0.92f, 0.92f, 0.84f));
            float[] parkingPositions = { -17f, -14f, -11f, 11f, 14f, 17f };
            foreach (float x in parkingPositions)
                EnsureRoadMarking("ParkingSlot_" + x.ToString("0").Replace("-", "N"), x, OuterRoadEdgeZ + 0.58f, parkingMaterial, 0.06f, 0.90f);
        }

        private void EnsureRoadMarking(string name, float x, float z, Material material, float length, float width)
        {
            var marking = visualRoot.Find(name);
            if (marking == null)
            {
                CreateRoadMarking(name, x, z, material, length, width);
                return;
            }

            marking.localPosition = new Vector3(x, 0.032f, z);
            marking.localScale = new Vector3(length, 0.012f, width);
        }

        private void CreateCrosswalkStripe(string name, float zOffset, Material material)
        {
            CreateCube(name, new Vector3(CrossingCenterX, 0.038f, RoadCenterZ + zOffset), new Vector3(3.20f, 0.014f, 0.22f), material);
        }

        private void EnsureCrosswalkStripe(string name, float zOffset, Material material)
        {
            var stripe = visualRoot.Find(name);
            if (stripe == null)
            {
                CreateCrosswalkStripe(name, zOffset, material);
                return;
            }

            stripe.localPosition = new Vector3(CrossingCenterX, 0.038f, RoadCenterZ + zOffset);
            stripe.localScale = new Vector3(3.20f, 0.014f, 0.22f);
        }

        private void SetCrossingRamp(string name, float z)
        {
            var ramp = visualRoot.Find(name);
            if (ramp == null) return;

            ramp.localPosition = new Vector3(CrossingCenterX, 0.07f, z);
            ramp.localScale = new Vector3(3.20f, 0.08f, 0.22f);
        }

        private void SetWidth(string name, float width)
        {
            var target = visualRoot.Find(name);
            if (target == null) return;

            var scale = target.localScale;
            scale.x = width;
            target.localScale = scale;
        }

        private void BuildAdditionalStreetDecor()
        {
            EnsureTycoonStreetPresentation();
            EnsureTree("DecorTree_Left", new Vector3(-11.4f, 0f, OuterDecorZ), new Color(0.18f, 0.42f, 0.22f));
            EnsureTree("DecorTree_Right", new Vector3(11.4f, 0f, OuterDecorZ), new Color(0.22f, 0.48f, 0.24f));
            EnsureTree("DecorTree_OuterLeft", new Vector3(-4.8f, 0f, OuterDecorZ), new Color(0.24f, 0.50f, 0.27f));
            EnsureTree("DecorTree_OuterRight", new Vector3(4.8f, 0f, OuterDecorZ), new Color(0.16f, 0.38f, 0.20f));
            EnsureTree("DecorTree_FarLeft", new Vector3(-19.0f, 0f, OuterDecorZ), new Color(0.20f, 0.44f, 0.23f));
            EnsureTree("DecorTree_FarRight", new Vector3(19.0f, 0f, OuterDecorZ), new Color(0.17f, 0.40f, 0.21f));
            EnsureBush("DecorBush_CenterL", new Vector3(-2.6f, 0f, OuterDecorZ), new Color(0.20f, 0.46f, 0.24f));
            EnsureBush("DecorBush_CenterR", new Vector3(2.6f, 0f, OuterDecorZ), new Color(0.24f, 0.52f, 0.26f));
            EnsureBush("DecorBush_MidL", new Vector3(-8.0f, 0f, OuterDecorZ), new Color(0.17f, 0.40f, 0.22f));
            EnsureBush("DecorBush_MidR", new Vector3(8.0f, 0f, OuterDecorZ), new Color(0.22f, 0.48f, 0.25f));
            EnsureParkingMarkings();
            EnsureTrafficLights();
            EnsureStreetAccessories();
        }

        private void EnsureTycoonStreetPresentation()
        {
            EnsureSidewalkTileGrid();
            EnsureShopFrontLandmark();
            EnsureFacadeGlassAndEntry();
            EnsureBollardLine();
            RemoveStreetBanners();
        }

        private void EnsureSidewalkTileGrid()
        {
            Color tileLight = new Color(0.70f, 0.71f, 0.67f);
            Color tileDark = new Color(0.61f, 0.64f, 0.61f);
            int index = 0;
            for (int x = -18; x <= 18; x += 2)
            {
                for (int row = 0; row < 2; row++)
                {
                    float z = row == 0 ? -4.64f : -3.88f;
                    var color = (index + row) % 2 == 0 ? tileLight : tileDark;
                    EnsureDecorCube("TycoonSidewalkTile_" + index, new Vector3(x, 0.091f, z), new Vector3(1.82f, 0.018f, 0.68f), color);
                    index++;
                }
            }

            EnsureDecorCube("TycoonCurb_Inner", new Vector3(0f, 0.13f, -4.93f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.48f, 0.51f, 0.50f));
            EnsureDecorCube("TycoonCurb_Outer", new Vector3(0f, 0.13f, -3.56f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.53f, 0.55f, 0.52f));
            EnsureDecorCube("TycoonCurb_OuterRoad", new Vector3(0f, 0.13f, OuterRoadEdgeZ + 0.08f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.48f, 0.51f, 0.50f));
            EnsureDecorCube("TycoonCurb_OuterBack", new Vector3(0f, 0.13f, OuterSidewalkCenterZ - 0.68f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.53f, 0.55f, 0.52f));
        }

        private void EnsureShopFrontLandmark()
        {
            Color blue = new Color(0.12f, 0.43f, 0.67f);
            Color yellow = new Color(0.95f, 0.68f, 0.20f);
            Color dark = new Color(0.12f, 0.15f, 0.18f);
            Color planter = new Color(0.18f, 0.43f, 0.32f);
            Color cream = new Color(0.88f, 0.85f, 0.76f);

            // Ancien poteau d'enseigne plantÃ© au milieu de l'entrÃ©e : supprimÃ©.
            // L'enseigne est dÃ©sormais fixÃ©e Ã  la faÃ§ade, au-dessus de l'auvent.
            var oldPole = visualRoot.Find("TycoonShopSignPole");
            if (oldPole != null)
                DestroyForBake(oldPole.gameObject);

            // Enseigne de faÃ§ade suspendue au-dessus de l'auvent (jamais devant la porte).
            EnsureDecorCube("TycoonShopSign", new Vector3(0f, 1.90f, -3.42f), new Vector3(3.40f, 0.56f, 0.12f), blue);
            EnsureDecorCube("TycoonShopSignAccent", new Vector3(0f, 1.90f, -3.49f), new Vector3(2.40f, 0.10f, 0.025f), yellow);
            EnsureDecorCube("TycoonShopSignTrim", new Vector3(0f, 1.90f, -3.38f), new Vector3(3.46f, 0.62f, 0.03f), dark);
            EnsureDecorCube("TycoonShopSignCap", new Vector3(0f, 2.22f, -3.42f), new Vector3(3.58f, 0.09f, 0.14f), yellow);
            EnsureDecorCube("TycoonShopSignUnder", new Vector3(0f, 1.59f, -3.42f), new Vector3(3.46f, 0.05f, 0.08f), dark);

            for (int side = -1; side <= 1; side += 2)
            {
                float x = side * 1.20f;
                EnsureDecorCube("TycoonShopPlanter_" + side, new Vector3(x, 0.28f, -3.36f), new Vector3(0.62f, 0.34f, 0.48f), dark);
                EnsureDecorCube("TycoonShopPlant_" + side, new Vector3(x, 0.68f, -3.36f), new Vector3(0.38f, 0.62f, 0.32f), planter);
                EnsureDecorCube("TycoonShopPlantTop_" + side, new Vector3(x - side * 0.08f, 0.94f, -3.37f), new Vector3(0.24f, 0.20f, 0.22f), new Color(0.28f, 0.58f, 0.32f));

                // Piliers latÃ©raux qui encadrent la vitrine.
                EnsureDecorCube("TycoonShopPilaster_" + side, new Vector3(side * 2.62f, 1.18f, -3.40f), new Vector3(0.18f, 2.36f, 0.20f), cream);
                EnsureDecorCube("TycoonShopPilasterCap_" + side, new Vector3(side * 2.62f, 2.44f, -3.40f), new Vector3(0.30f, 0.14f, 0.30f), dark);
            }
        }

        private void EnsureFacadeGlassAndEntry()
        {
            Color glass = new Color(0.06f, 0.20f, 0.28f);
            Color glow = new Color(0.10f, 0.58f, 0.76f);
            Color frame = new Color(0.08f, 0.11f, 0.14f);
            Color accent = new Color(0.96f, 0.70f, 0.22f);

            EnsureDecorCube("TycoonShopWindow_Left", new Vector3(-0.72f, 0.86f, -3.39f), new Vector3(0.86f, 0.92f, 0.06f), glass);
            EnsureDecorCube("TycoonShopWindow_Right", new Vector3(0.72f, 0.86f, -3.39f), new Vector3(0.86f, 0.92f, 0.06f), glass);
            EnsureDecorCube("TycoonShopWindowGlow_Left", new Vector3(-0.72f, 0.88f, -3.43f), new Vector3(0.62f, 0.64f, 0.018f), glow);
            EnsureDecorCube("TycoonShopWindowGlow_Right", new Vector3(0.72f, 0.88f, -3.43f), new Vector3(0.62f, 0.64f, 0.018f), glow);
            EnsureDecorCube("TycoonShopDoorFrame", new Vector3(0f, 0.75f, -3.40f), new Vector3(0.62f, 1.48f, 0.07f), frame);
            EnsureDecorCube("TycoonShopDoor", new Vector3(0f, 0.78f, -3.45f), new Vector3(0.46f, 1.20f, 0.022f), new Color(0.12f, 0.38f, 0.52f));
            EnsureDecorCube("TycoonShopDoorHandle", new Vector3(0.17f, 0.78f, -3.49f), new Vector3(0.045f, 0.12f, 0.025f), accent);
            EnsureDecorCube("TycoonShopAwning", new Vector3(0f, 1.38f, -3.48f), new Vector3(3.35f, 0.10f, 0.38f), new Color(0.10f, 0.36f, 0.55f));
            EnsureDecorCube("TycoonShopAwningAccent", new Vector3(0f, 1.32f, -3.68f), new Vector3(3.20f, 0.07f, 0.04f), accent);
        }

        private void EnsureBollardLine()
        {
            Color bollard = new Color(0.10f, 0.13f, 0.16f);
            Color accent = new Color(0.94f, 0.67f, 0.18f);
            float[] positions = { -2.05f, -1.35f, 1.35f, 2.05f };
            for (int i = 0; i < positions.Length; i++)
            {
                float x = positions[i];
                EnsureDecorCube("TycoonBollard_" + i, new Vector3(x, 0.32f, -4.76f), new Vector3(0.13f, 0.64f, 0.13f), bollard);
                EnsureDecorCube("TycoonBollardCap_" + i, new Vector3(x, 0.66f, -4.76f), new Vector3(0.18f, 0.08f, 0.18f), accent);
            }
        }

        private void RemoveStreetBanners()
        {
            for (int i = 0; i < 4; i++)
            {
                DestroyExteriorObject("TycoonBannerPole_" + i);
                DestroyExteriorObject("TycoonBanner_" + i);
                DestroyExteriorObject("TycoonBannerCap_" + i);
            }
        }

        private void EnsureDecorCube(string name, Vector3 position, Vector3 scale, Color color)
        {
            if (visualRoot == null) return;

            var material = GetDecorMaterial(color);
            var decor = visualRoot.Find(name);
            if (decor == null)
            {
                CreateCube(name, position, scale, material);
                return;
            }

            decor.localPosition = position;
            decor.localScale = scale;
            var renderer = decor.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = material;
        }

        private Material GetDecorMaterial(Color color)
        {
            if (decorMaterials.TryGetValue(color, out var material) && material != null)
                return material;

            material = ModelGenerator.NewMat(color, 0f);
            material.enableInstancing = true;
            material.name = "ExteriorTycoonDecor_" + color.ToString();
            decorMaterials[color] = material;
            return material;
        }

        private void EnsureTrafficLights()
        {
            var inner = visualRoot.Find("TrafficLight_Inner");
            if (inner == null)
                CreateTrafficLight("TrafficLight_Inner", new Vector3(CrossingCenterX - 2.35f, 0f, InnerSidewalkCenterZ - 0.18f), 90f);
            else
            {
                inner.localPosition = new Vector3(CrossingCenterX - 2.35f, 0f, InnerSidewalkCenterZ - 0.18f);
                inner.localRotation = Quaternion.Euler(0f, 90f, 0f);
            }

            var outer = visualRoot.Find("TrafficLight_Outer");
            if (outer == null)
                CreateTrafficLight("TrafficLight_Outer", new Vector3(CrossingCenterX + 2.35f, 0f, OuterSidewalkCenterZ + 0.12f), -90f);
            else
            {
                outer.localPosition = new Vector3(CrossingCenterX + 2.35f, 0f, OuterSidewalkCenterZ + 0.12f);
                outer.localRotation = Quaternion.Euler(0f, -90f, 0f);
            }

            if (trafficLightPhase < 0)
                trafficLightPhase = 0;
            ApplyTrafficLightPhase(trafficLightPhase);
        }

        private void ApplyTrafficLightPhase(int phase)
        {
            var inner = visualRoot.Find("TrafficLight_Inner");
            var outer = visualRoot.Find("TrafficLight_Outer");
            ApplyTrafficLightSignal(inner, phase);
            ApplyTrafficLightSignal(outer, phase);
        }

        private void ApplyTrafficLightSignal(Transform signal, int phase)
        {
            if (signal == null) return;

            SetTrafficLightLens(signal.Find("Red"), phase == 0, new Color(0.92f, 0.10f, 0.08f));
            SetTrafficLightLens(signal.Find("Amber"), phase == 1, new Color(0.95f, 0.62f, 0.10f));
            SetTrafficLightLens(signal.Find("Green"), phase == 2, new Color(0.12f, 0.78f, 0.28f));
        }

        private void SetTrafficLightLens(Transform lens, bool active, Color color)
        {
            if (lens == null) return;

            var renderer = lens.GetComponent<Renderer>();
            if (renderer == null) return;

            var material = renderer.sharedMaterial;
            if (material == null) return;
            material.color = active ? color : color * 0.16f;
            if (!material.HasProperty("_EmissionColor")) return;
            material.SetColor("_EmissionColor", active ? color * 1.8f : Color.black);
            if (active)
                material.EnableKeyword("_EMISSION");
            else
                material.DisableKeyword("_EMISSION");
        }

        private void CreateTrafficLight(string name, Vector3 position, float rotationY)
        {
            var signal = new GameObject(name);
            signal.transform.SetParent(visualRoot, false);
            signal.transform.localPosition = position;
            signal.transform.localRotation = Quaternion.Euler(0f, rotationY, 0f);
            var poleColor = new Color(0.08f, 0.09f, 0.11f);
            CreateCube("Pole", signal.transform, new Vector3(0f, 1.15f, 0f), new Vector3(0.10f, 2.30f, 0.10f), poleColor);
            CreateCube("Housing", signal.transform, new Vector3(0f, 2.20f, 0f), new Vector3(0.28f, 0.82f, 0.20f), poleColor);
            CreateCube("Red", signal.transform, new Vector3(0f, 2.47f, -0.12f), new Vector3(0.14f, 0.14f, 0.035f), new Color(0.92f, 0.10f, 0.08f));
            CreateCube("Amber", signal.transform, new Vector3(0f, 2.20f, -0.12f), new Vector3(0.14f, 0.14f, 0.035f), new Color(0.95f, 0.62f, 0.10f));
            CreateCube("Green", signal.transform, new Vector3(0f, 1.93f, -0.12f), new Vector3(0.14f, 0.14f, 0.035f), new Color(0.12f, 0.78f, 0.28f));
        }

        private void EnsureStreetAccessories()
        {
            var leftBin = visualRoot.Find("StreetBin_Left");
            if (leftBin == null)
                CreateStreetBin("StreetBin_Left", new Vector3(-15.4f, 0f, OuterSidewalkCenterZ));
            else
                leftBin.localPosition = new Vector3(-15.4f, 0f, OuterSidewalkCenterZ);

            var rightBin = visualRoot.Find("StreetBin_Right");
            if (rightBin == null)
                CreateStreetBin("StreetBin_Right", new Vector3(15.4f, 0f, OuterSidewalkCenterZ));
            else
                rightBin.localPosition = new Vector3(15.4f, 0f, OuterSidewalkCenterZ);
            EnsureBikeRack();
            var streetSign = visualRoot.Find("StreetSign");
            if (streetSign == null)
                CreateStreetSign();
            else
                streetSign.localPosition = new Vector3(9.5f, 0f, OuterSidewalkCenterZ);
            EnsureMailbox();
            RemoveParkBench();
        }

        private void EnsureMailbox()
        {
            var mailbox = visualRoot.Find("Mailbox");
            if (mailbox == null)
            {
                CreateMailbox();
                return;
            }

            mailbox.localPosition = new Vector3(-6.2f, 0f, -4.85f);
            DestroyChild(mailbox, "Flag");
            DestroyChild(mailbox, "FlagTip");
        }

        private void CreateMailbox()
        {
            var mailbox = new GameObject("Mailbox");
            mailbox.transform.SetParent(visualRoot, false);
            mailbox.transform.localPosition = new Vector3(-6.2f, 0f, -4.85f);
            var yellow = new Color(0.92f, 0.72f, 0.14f);
            var dark = new Color(0.12f, 0.13f, 0.15f);
            CreateCube("Post", mailbox.transform, new Vector3(0f, 0.32f, 0f), new Vector3(0.06f, 0.64f, 0.06f), dark);
            CreateCube("Body", mailbox.transform, new Vector3(0f, 0.80f, 0f), new Vector3(0.30f, 0.32f, 0.24f), yellow);
            CreateCube("BodyBelt", mailbox.transform, new Vector3(0f, 0.80f, 0.125f), new Vector3(0.31f, 0.05f, 0.015f), dark);
            CreateCube("Slot", mailbox.transform, new Vector3(0f, 0.92f, 0.13f), new Vector3(0.18f, 0.045f, 0.015f), dark);
            CreateCube("Dome", mailbox.transform, new Vector3(0f, 0.99f, 0f), new Vector3(0.34f, 0.05f, 0.26f), yellow);
            CreateCube("DomeTop", mailbox.transform, new Vector3(0f, 1.04f, 0f), new Vector3(0.22f, 0.06f, 0.18f), dark);
        }

        private void RemoveRemovedExteriorContent()
        {
            DestroyExteriorObject("Annex_Cafe");
            DestroyExteriorObject("Annex_Bookshop");
            DestroyExteriorObject("BusStop");
            DestroyExteriorObject("DecorBush_AnnexL");
            DestroyExteriorObject("DecorBush_AnnexR");
        }

        private void RemoveParkBench()
        {
            DestroyExteriorObject("ParkBench");
        }

        private void DestroyExteriorObject(string name)
        {
            if (visualRoot == null) return;
            var existing = visualRoot.Find(name);
            if (existing != null)
                DestroyForBake(existing.gameObject);
        }

        private void DestroyChild(Transform parent, string name)
        {
            if (parent == null) return;
            var child = parent.Find(name);
            if (child != null)
                DestroyForBake(child.gameObject);
        }

        private static void DestroyForBake(Object target)
        {
            if (target == null) return;
            if (Application.isPlaying)
                Object.Destroy(target);
            else
                Object.DestroyImmediate(target);
        }

        private void CreateStreetBin(string name, Vector3 position)
        {
            var bin = new GameObject(name);
            bin.transform.SetParent(visualRoot, false);
            bin.transform.localPosition = position;
            CreateCube("Body", bin.transform, new Vector3(0f, 0.34f, 0f), new Vector3(0.34f, 0.68f, 0.34f), new Color(0.12f, 0.15f, 0.16f));
            CreateCube("Lid", bin.transform, new Vector3(0f, 0.72f, 0f), new Vector3(0.40f, 0.08f, 0.40f), new Color(0.20f, 0.24f, 0.25f));
        }

        private void EnsureBikeRack()
        {
            var rack = visualRoot.Find("BikeRack");
            if (rack == null)
            {
                CreateBikeRack();
                return;
            }

            rack.localPosition = new Vector3(7.8f, 0f, InnerSidewalkCenterZ + 0.18f);
            var metal = new Color(0.12f, 0.16f, 0.19f);
            var rail = rack.Find("Rail");
            if (rail != null)
            {
                rail.localPosition = new Vector3(0f, 0.44f, 0f);
                rail.localScale = new Vector3(1.60f, 0.08f, 0.08f);
            }
            if (rack.Find("LegL") == null)
                CreateCube("LegL", rack, new Vector3(-0.78f, 0.26f, 0f), new Vector3(0.06f, 0.36f, 0.06f), metal);
            if (rack.Find("LegR") == null)
                CreateCube("LegR", rack, new Vector3(0.78f, 0.26f, 0f), new Vector3(0.06f, 0.36f, 0.06f), metal);
            if (rack.Find("Bike_-1/WheelFront") != null) return;

            for (int i = rack.childCount - 1; i >= 0; i--)
            {
                var child = rack.GetChild(i);
                if (child.name.StartsWith("Bike_"))
                    DestroyForBake(child.gameObject);
            }

            for (int i = -1; i <= 1; i++)
                CreateBike("Bike_" + i, rack, new Vector3(i * 0.58f, 0f, 0f), i < 0 ? new Color(0.12f, 0.38f, 0.72f) : new Color(0.82f, 0.22f, 0.16f));
        }

        private void CreateBikeRack()
        {
            var rack = new GameObject("BikeRack");
            rack.transform.SetParent(visualRoot, false);
            rack.transform.localPosition = new Vector3(7.8f, 0f, InnerSidewalkCenterZ + 0.18f);
            var metal = new Color(0.12f, 0.16f, 0.19f);
            CreateCube("Rail", rack.transform, new Vector3(0f, 0.44f, 0f), new Vector3(1.60f, 0.08f, 0.08f), metal);
            CreateCube("LegL", rack.transform, new Vector3(-0.78f, 0.26f, 0f), new Vector3(0.06f, 0.36f, 0.06f), metal);
            CreateCube("LegR", rack.transform, new Vector3(0.78f, 0.26f, 0f), new Vector3(0.06f, 0.36f, 0.06f), metal);
            for (int i = -1; i <= 1; i++)
                CreateBike("Bike_" + i, rack.transform, new Vector3(i * 0.58f, 0f, 0f), i < 0 ? new Color(0.12f, 0.38f, 0.72f) : new Color(0.82f, 0.22f, 0.16f));
        }

        private void CreateBike(string name, Transform parent, Vector3 position, Color color)
        {
            var bike = new GameObject(name);
            bike.transform.SetParent(parent, false);
            bike.transform.localPosition = position + new Vector3(0f, BikeWheelLiftY, 0f);
            bike.transform.localRotation = Quaternion.Euler(0f, 45f, 0f);
            var wheelColor = new Color(0.035f, 0.045f, 0.055f);
            var hubColor = new Color(0.42f, 0.46f, 0.48f);
            var frame = CreateCube("Frame", bike.transform, new Vector3(0f, 0.38f, 0f), new Vector3(0.58f, 0.07f, 0.07f), color);
            frame.transform.localRotation = Quaternion.Euler(0f, 0f, -8f);
            var fork = CreateCube("Fork", bike.transform, new Vector3(0.25f, 0.40f, 0f), new Vector3(0.07f, 0.48f, 0.07f), color);
            fork.transform.localRotation = Quaternion.Euler(0f, 0f, -28f);
            var rearSupport = CreateCube("RearSupport", bike.transform, new Vector3(-0.18f, 0.38f, 0f), new Vector3(0.07f, 0.40f, 0.07f), color);
            rearSupport.transform.localRotation = Quaternion.Euler(0f, 0f, 32f);
            CreateCube("Handlebar", bike.transform, new Vector3(0.34f, 0.68f, 0f), new Vector3(0.07f, 0.07f, 0.34f), color);
            CreateCube("SeatPost", bike.transform, new Vector3(-0.16f, 0.57f, 0f), new Vector3(0.06f, 0.30f, 0.06f), color);
            CreateCube("Seat", bike.transform, new Vector3(-0.18f, 0.73f, 0f), new Vector3(0.20f, 0.06f, 0.10f), new Color(0.08f, 0.09f, 0.10f));
            CreateCube("WheelFront", bike.transform, new Vector3(0.30f, 0.20f, 0f), new Vector3(0.36f, 0.36f, 0.07f), wheelColor);
            CreateCube("WheelRear", bike.transform, new Vector3(-0.30f, 0.20f, 0f), new Vector3(0.36f, 0.36f, 0.07f), wheelColor);
            CreateCube("HubFront", bike.transform, new Vector3(0.30f, 0.20f, -0.045f), new Vector3(0.10f, 0.10f, 0.025f), hubColor);
            CreateCube("HubRear", bike.transform, new Vector3(-0.30f, 0.20f, -0.045f), new Vector3(0.10f, 0.10f, 0.025f), hubColor);
        }

        private void EnsureTree(string name, Vector3 position, Color crownColor)
        {
            var tree = visualRoot.Find(name);
            if (tree == null)
            {
                tree = new GameObject(name).transform;
                tree.SetParent(visualRoot, false);
            }

            tree.localPosition = position;
            if (tree.Find("CrownTop") != null) return;

            for (int i = tree.childCount - 1; i >= 0; i--)
                DestroyForBake(tree.GetChild(i).gameObject);

            CreateCube("Trunk", tree, new Vector3(0f, 0.55f, 0f), new Vector3(0.18f, 0.55f, 0.18f), new Color(0.28f, 0.16f, 0.08f));
            CreateCube("CrownLower", tree, new Vector3(0f, 1.22f, 0f), new Vector3(1.35f, 0.82f, 1.10f), crownColor);
            CreateCube("CrownUpper", tree, new Vector3(0.08f, 1.72f, -0.02f), new Vector3(1.02f, 0.68f, 0.88f), Color.Lerp(crownColor, Color.white, 0.08f));
            CreateCube("CrownTop", tree, new Vector3(0f, 2.12f, -0.03f), new Vector3(0.62f, 0.48f, 0.58f), Color.Lerp(crownColor, Color.white, 0.14f));
        }

        private void EnsureBush(string name, Vector3 position, Color color)
        {
            if (visualRoot == null) return;

            var bush = visualRoot.Find(name);
            if (bush == null)
            {
                bush = new GameObject(name).transform;
                bush.SetParent(visualRoot, false);
            }

            bush.localPosition = position;
            if (bush.Find("BushCore") != null) return;

            for (int i = bush.childCount - 1; i >= 0; i--)
                DestroyForBake(bush.GetChild(i).gameObject);

            Color highlight = Color.Lerp(color, Color.white, 0.12f);
            CreateCube("BushCore", bush, new Vector3(0f, 0.20f, 0f), new Vector3(0.92f, 0.38f, 0.72f), color);
            CreateCube("BushTop", bush, new Vector3(0.06f, 0.42f, -0.03f), new Vector3(0.62f, 0.30f, 0.50f), highlight);
            CreateCube("BushTip", bush, new Vector3(0.14f, 0.56f, -0.06f), new Vector3(0.34f, 0.20f, 0.28f), Color.Lerp(highlight, Color.white, 0.10f));
        }

        private void CreateStreetSign()
        {
            var sign = new GameObject("StreetSign");
            sign.transform.SetParent(visualRoot, false);
            sign.transform.localPosition = new Vector3(9.5f, 0f, OuterSidewalkCenterZ);
            var poleColor = new Color(0.16f, 0.18f, 0.20f);
            CreateCube("Pole", sign.transform, new Vector3(0f, 0.78f, 0f), new Vector3(0.08f, 1.55f, 0.08f), poleColor);
            CreateCube("Panel", sign.transform, new Vector3(0f, 1.58f, 0f), new Vector3(0.72f, 0.42f, 0.08f), new Color(0.20f, 0.48f, 0.62f));
            CreateCube("PanelAccent", sign.transform, new Vector3(0f, 1.58f, -0.05f), new Vector3(0.52f, 0.08f, 0.03f), new Color(0.94f, 0.78f, 0.26f));
        }

        private void SetDepth(string name, float depth)
        {
            var target = visualRoot.Find(name);
            if (target == null) return;

            var scale = target.localScale;
            scale.z = depth;
            target.localScale = scale;
        }

        private void SetLocalPosition(string name, Vector3 position)
        {
            var target = visualRoot.Find(name);
            if (target == null) return;

            target.localPosition = position;
        }

        private void BuildStreetFurniture()
        {
            for (int i = 0; i < LampIndices.Length; i++)
                CreateStreetFurniture(LampIndices[i]);
        }

        private void CreateStreetFurniture(int index)
        {
            if (visualRoot == null) return;

            float sign = Mathf.Sign(index);
            int tier = Mathf.Abs(index);
            float x = sign * (3.1f + (tier - 1) * 6.4f);
            Color metal = new Color(0.12f, 0.15f, 0.18f);
            var post = visualRoot.Find("LampPost_" + index);
            if (post == null)
                CreateCube("LampPost_" + index, new Vector3(x, 0.9f, InnerSidewalkCenterZ), new Vector3(0.10f, 1.75f, 0.10f), metal);
            var arm = visualRoot.Find("LampArm_" + index);
            if (arm == null)
                CreateCube("LampArm_" + index, new Vector3(x, 1.76f, InnerSidewalkCenterZ - 0.18f), new Vector3(0.08f, 0.08f, 0.38f), metal);

            var lampHead = visualRoot.Find("LampHead_" + index);
            if (lampHead == null)
                lampHead = CreateCube("LampHead_" + index, new Vector3(x, 1.68f, InnerSidewalkCenterZ - 0.36f), new Vector3(0.24f, 0.14f, 0.24f), new Color(0.93f, 0.78f, 0.39f)).transform;
            CreateStreetLight(lampHead.gameObject, index);

            if (visualRoot.Find("LampBase_" + index) == null)
                CreateCube("LampBase_" + index, new Vector3(x, 0.10f, InnerSidewalkCenterZ), new Vector3(0.34f, 0.12f, 0.34f), new Color(0.10f, 0.12f, 0.14f));
        }

        private void BuildTraffic()
        {
            EnsureTrafficVehicles();
        }

        private struct LaneDef
        {
            public float laneZ;
            public int direction;
            public float speed;
            public float startX;
            public int initialModel;
        }

        private struct PedestrianDef
        {
            public string suffix;
            public float startY;
            public float walkZ;
            public float startX;
            public int direction;
            public float speed;
            public float phase;
        }

        private static readonly string[] VehicleModels =
        {
            "Car_1", "Car_2", "Car_3", "Car_4", "Car_5", "Car_6",
            "Policecar", "Truck_1", "Truck_2", "Bus_City"
        };

        private static readonly float[] VehicleModelLengths =
        {
            2.4f, 2.4f, 2.4f, 2.4f, 2.4f, 2.4f, 2.4f, 4.5f, 4.5f, 4.5f
        };

        private static readonly LaneDef[] TrafficLanes =
        {
            new LaneDef { laneZ = ForwardLaneNearZ, direction = 1, speed = 1.10f, startX = -7.4f, initialModel = 0 },
            new LaneDef { laneZ = ForwardLaneFarZ, direction = 1, speed = 1.20f, startX = 1.8f, initialModel = 6 },
            new LaneDef { laneZ = ReverseLaneNearZ, direction = -1, speed = 1.00f, startX = 6.8f, initialModel = 7 },
            new LaneDef { laneZ = ReverseLaneFarZ, direction = -1, speed = 0.90f, startX = -2.3f, initialModel = 9 }
        };

        private const float PedestrianSurfaceY = 0.04f;

        private static readonly PedestrianDef[] PedestrianDefs =
        {
            new PedestrianDef { suffix = "A", startY = PedestrianSurfaceY, walkZ = InnerSidewalkCenterZ, startX = -8.8f, direction = 1, speed = 0.72f, phase = 0f },
            new PedestrianDef { suffix = "B", startY = PedestrianSurfaceY, walkZ = InnerSidewalkCenterZ + 0.35f, startX = 3.4f, direction = -1, speed = 0.62f, phase = 1.8f },
            new PedestrianDef { suffix = "C", startY = PedestrianSurfaceY, walkZ = OuterSidewalkCenterZ, startX = 7.8f, direction = -1, speed = 0.78f, phase = 3.1f }
        };

        public static Vector3[] GetPedestrianSpawnPositions()
        {
            var positions = new Vector3[PedestrianDefs.Length];
            for (int i = 0; i < PedestrianDefs.Length; i++)
            {
                var def = PedestrianDefs[i];
                positions[i] = new Vector3(def.startX, def.startY, def.walkZ);
            }
            return positions;
        }

        private readonly int[] laneModelIndex = new int[TrafficLanes.Length];

        private void EnsureTrafficVehicles()
        {
            if (visualRoot == null) return;

            for (int i = 0; i < TrafficLanes.Length; i++)
            {
                var existing = visualRoot.Find("TrafficVehicle_" + i);
                if (existing != null)
                {
                    existing.name = "TrafficVehicle_" + i + "_Old";
                    DestroyForBake(existing.gameObject);
                }

                laneModelIndex[i] = TrafficLanes[i].initialModel;
                SpawnTrafficVehicle(i);
            }
        }

        private void SpawnTrafficVehicle(int laneIndex)
        {
            LaneDef lane = TrafficLanes[laneIndex];
            int modelIndex = laneModelIndex[laneIndex];

            var root = new GameObject("TrafficVehicle_" + laneIndex);
            root.transform.SetParent(visualRoot, false);
            Vector3 spawn = ResolveSpawnPoint(laneIndex, lane);
            root.transform.localPosition = spawn;
            root.transform.localRotation = Quaternion.Euler(0f, lane.direction < 0 ? 180f : 0f, 0f);

            var truck = visualRoot.Find("TruckSpawn_" + laneIndex);
            Debug.Log("[Dbg][Spawn] TrafficVehicle_" + laneIndex
                + " rootWorld=(" + visualRoot.position.x.ToString("F3") + ", " + visualRoot.position.y.ToString("F3") + ", " + visualRoot.position.z.ToString("F3") + ")"
                + (truck != null
                    ? " truckLocal=(" + truck.localPosition.x.ToString("F3") + ", " + truck.localPosition.y.ToString("F3") + ", " + truck.localPosition.z.ToString("F3") + ")"
                        + " truckWorld=(" + truck.position.x.ToString("F3") + ", " + truck.position.y.ToString("F3") + ", " + truck.position.z.ToString("F3") + ")"
                    : " truck=absent")
                + " spawnLocal=(" + spawn.x.ToString("F3") + ", " + spawn.y.ToString("F3") + ", " + spawn.z.ToString("F3") + ")"
                + " spawnWorld=(" + root.transform.position.x.ToString("F3") + ", " + root.transform.position.y.ToString("F3") + ", " + root.transform.position.z.ToString("F3") + ")");

            AttachTrafficModel(root.transform, modelIndex);

            var mover = root.AddComponent<ExteriorTrafficVehicle>();
            mover.Configure(lane.speed, lane.direction, RoadMinX, RoadMaxX, spawn.z, VehicleModelLengths[modelIndex]);
            mover.OnWrap += () => SwapTrafficModel(root.transform, laneIndex);

            RegisterVehicleHeadlightsForObject(root);
            ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
        }

        private Vector3 ResolveSpawnPoint(int laneIndex, LaneDef lane)
        {
            var truck = visualRoot.Find("TruckSpawn_" + laneIndex);
            if (truck == null)
                return new Vector3(lane.startX, RoadSurfaceY, lane.laneZ);
            return visualRoot.InverseTransformPoint(truck.position);
        }

        private Vector3 ResolvePedestrianSpawnPoint(PedestrianDef def)
        {
            var marker = visualRoot.Find("PedestrianSpawn_" + def.suffix);
            if (marker == null)
                return new Vector3(def.startX, def.startY, def.walkZ);
            return visualRoot.InverseTransformPoint(marker.position);
        }

        private void AttachTrafficModel(Transform root, int modelIndex)
        {
            string modelName = VehicleModels[modelIndex];
            var prefab = Resources.Load<GameObject>("Prefabs/Exterior/" + modelName);
            if (prefab != null)
            {
                var instance = Object.Instantiate(prefab, root);
                instance.name = modelName;
                RealignVehicleModel(root, instance.transform);
                ApplyVehicleHeadlightsFromLayout(instance.transform, modelName);
                return;
            }

            var fallback = VehicleBuilder.Build(modelName, ResolveFallbackType(modelName), new Color(0.50f, 0.50f, 0.50f), GetDecorMaterial);
            fallback.transform.SetParent(root, false);
            fallback.name = modelName;
        }

        private void RealignVehicleModel(Transform root, Transform instance)
        {
            var model = instance.Find("VehicleModel");
            if (model == null || model.childCount == 0)
            {
                Debug.Log("[Dbg][Exterior] " + instance.name + ": pas de VehicleModel, realign ignoré");
                return;
            }

            var pivots = new List<Transform>();
            foreach (var child in model.GetComponentsInChildren<Transform>(true))
            {
                if (child.name == "WheelPivot")
                    pivots.Add(child);
            }

            Bounds bounds = GetCombinedBounds(model);
            if (bounds.size.sqrMagnitude <= 0.0001f)
            {
                Debug.LogWarning("[Dbg][Exterior] " + instance.name + ": bounds vides, realign ignoré");
                return;
            }

            Vector3 localOffset;
            if (pivots.Count > 0)
            {
                Vector3 wheelCenter = Vector3.zero;
                for (int i = 0; i < pivots.Count; i++)
                    wheelCenter += root.InverseTransformPoint(pivots[i].position);
                wheelCenter /= pivots.Count;

                float wheelBottom = root.InverseTransformPoint(new Vector3(
                    root.position.x, bounds.min.y, root.position.z)).y;
                localOffset = new Vector3(-wheelCenter.x, -wheelBottom, -wheelCenter.z);
            }
            else
            {
                Vector3 centerLocal = root.InverseTransformPoint(bounds.center);
                float minLocalY = root.InverseTransformPoint(new Vector3(
                    root.position.x, bounds.min.y, root.position.z)).y;
                localOffset = new Vector3(-centerLocal.x, -minLocalY, -centerLocal.z);
            }

            model.localPosition += localOffset;
            Debug.Log("[Dbg][Exterior] " + instance.name + " realign roues: bounds=" + bounds.size
                + " pivots=" + pivots.Count + " -> model local=" + model.localPosition);
        }

        private static VehicleLayoutData cachedVehicleLayout;

        private static VehicleLayoutData GetVehicleLayoutData()
        {
            if (cachedVehicleLayout != null) return cachedVehicleLayout;
            var asset = Resources.Load<TextAsset>("VehicleShowcaseLayout");
            if (asset == null)
            {
                cachedVehicleLayout = new VehicleLayoutData();
                return cachedVehicleLayout;
            }

            try
            {
                cachedVehicleLayout = JsonUtility.FromJson<VehicleLayoutData>(asset.text);
            }
            catch
            {
                cachedVehicleLayout = new VehicleLayoutData();
            }
            return cachedVehicleLayout;
        }

        private void ApplyVehicleHeadlightsFromLayout(Transform instance, string modelName)
        {
            var layout = GetVehicleLayoutData();
            if (layout == null || layout.vehicles == null) return;

            VehicleLayoutEntry entry = null;
            foreach (var e in layout.vehicles)
            {
                if (e != null && e.model == modelName)
                {
                    entry = e;
                    break;
                }
            }
            if (entry == null) return;

            var model = instance.Find("VehicleModel");
            if (model == null) return;
            ApplyHeadlightTransform(model.Find("VehicleHeadlight_Left"), entry.left);
            ApplyHeadlightTransform(model.Find("VehicleHeadlight_Right"), entry.right);
        }

        private static void ApplyHeadlightTransform(Transform hl, VehicleHeadlightLayout layout)
        {
            if (hl == null || layout == null) return;
            hl.localPosition = new Vector3(layout.px, layout.py, layout.pz);
            hl.localEulerAngles = new Vector3(layout.rx, layout.ry, layout.rz);
            hl.localScale = Vector3.one * layout.scale;
        }

        private static Bounds GetCombinedBounds(Transform root)
        {
            var renderers = root.GetComponentsInChildren<MeshRenderer>(true);
            Bounds bounds = new Bounds(root.position, Vector3.zero);
            bool hasAny = false;
            foreach (var r in renderers)
            {
                if (hasAny) bounds.Encapsulate(r.bounds);
                else
                {
                    bounds = r.bounds;
                    hasAny = true;
                }
            }
            return bounds;
        }

        private void SwapTrafficModel(Transform root, int laneIndex)
        {
            if (root == null) return;

            for (int i = root.childCount - 1; i >= 0; i--)
                Object.DestroyImmediate(root.GetChild(i).gameObject);

            laneModelIndex[laneIndex] = (laneModelIndex[laneIndex] + 1) % VehicleModels.Length;
            AttachTrafficModel(root, laneModelIndex[laneIndex]);

            var mover = root.GetComponent<ExteriorTrafficVehicle>();
            if (mover != null)
            {
                mover.SetVehicleLength(VehicleModelLengths[laneModelIndex[laneIndex]]);
                mover.RefreshWheelCache();
            }

            RegisterVehicleHeadlightsForObject(root.gameObject);
            ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
        }

        private VehicleType ResolveFallbackType(string modelName)
        {
            if (modelName.StartsWith("Truck")) return VehicleType.Van;
            if (modelName.StartsWith("Bus")) return VehicleType.Bus;
            return VehicleType.Family;
        }

        private void BuildPedestrians()
        {
            for (int i = 0; i < PedestrianDefs.Length; i++)
                CreatePedestrian(PedestrianDefs[i]);
        }

        private void CreatePedestrian(PedestrianDef def)
        {
            var pedestrian = new GameObject("Pedestrian_" + def.suffix);
            pedestrian.transform.SetParent(visualRoot, false);
            pedestrian.transform.localPosition = ResolvePedestrianSpawnPoint(def);
            pedestrian.transform.localScale = Vector3.one * 1.2f;

            bool isFemale = Random.value < 0.5f;
            var model = ModelGenerator.CreateChibiCharacter(false, isFemale);
            model.name = "ChibiChar";
            EnsurePedestrianGraphicDetails(model, isFemale);
            model.transform.SetParent(pedestrian.transform, false);
            model.transform.localRotation = Quaternion.Euler(0f, def.direction < 0 ? 270f : 90f, 0f);
            RemoveColliders(model);
            RemoveOcclusionTarget(model);

            var animator = pedestrian.AddComponent<ElectronicsRepairTycoon.Systems.CharacterAnimator3D>();
            animator.State = ElectronicsRepairTycoon.Systems.CharAnimState.Walk;
            animator.Speed = 1.1f;

            var mover = pedestrian.AddComponent<ExteriorPedestrian>();
            mover.Configure(def.speed, def.direction, RoadMinX, RoadMaxX, def.phase);
        }

        private void EnsureExistingPedestrianGraphicDetails()
        {
            if (visualRoot == null) return;

            for (int i = 0; i < PedestrianDefs.Length; i++)
            {
                string name = "Pedestrian_" + PedestrianDefs[i].suffix;
                var pedestrian = visualRoot.Find(name);
                var model = pedestrian != null ? pedestrian.Find("ChibiChar") : null;
                if (model == null) continue;

                bool isFemale = model.transform.Find("Head/HairTop") == null && model.transform.Find("Head/SidePartTop") == null;
                EnsurePedestrianGraphicDetails(model.gameObject, isFemale);
            }
        }

        private void EnsurePedestrianGraphicDetails(GameObject model, bool isFemale)
        {
            if (model == null || model.transform.Find("Body") == null) return;

            Transform badge = null;
            foreach (var child in model.GetComponentsInChildren<Transform>(true))
            {
                if (child.name == "StreetBadge")
                {
                    badge = child;
                    break;
                }
            }

            if (badge == null)
            {
                badge = CreateCube("StreetBadge", model.transform, new Vector3(0.06f, 0.33f, 0.055f),
                    new Vector3(0.045f, 0.025f, 0.012f),
                    isFemale ? new Color(0.96f, 0.68f, 0.24f) : new Color(0.24f, 0.70f, 0.90f)).transform;
            }
            else if (badge.parent != model.transform)
            {
                badge.SetParent(model.transform, false);
            }

            badge.localPosition = new Vector3(0.06f, 0.33f, 0.055f);
            badge.localRotation = Quaternion.identity;
            badge.localScale = new Vector3(0.045f, 0.025f, 0.012f);
        }

        private void RemoveColliders(GameObject root)
        {
            foreach (var collider in root.GetComponentsInChildren<Collider>(true))
                DestroyForBake(collider);
        }

        private void RemoveOcclusionTarget(GameObject root)
        {
            var target = root.GetComponent<ElectronicsRepairTycoon.Systems.OcclusionTarget>();
            if (target != null)
                DestroyForBake(target);
        }

        private GameObject CreateCube(string name, Vector3 position, Vector3 scale, Color color)
        {
            return CreateCube(name, visualRoot, position, scale, color);
        }

        private GameObject CreateCube(string name, Transform parent, Vector3 localPosition, Vector3 scale, Color color)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.name = name;
            cube.transform.SetParent(parent, false);
            cube.transform.localPosition = localPosition;
            cube.transform.localScale = scale;
            var renderer = cube.GetComponent<MeshRenderer>();
            renderer.sharedMaterial = GetDecorMaterial(color);
            ConfigureExteriorRenderer(renderer, scale);
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
                DestroyForBake(collider);
            return cube;
        }

        private GameObject CreateCube(string name, Vector3 position, Vector3 scale, Material material)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.name = name;
            cube.transform.SetParent(visualRoot, false);
            cube.transform.localPosition = position;
            cube.transform.localScale = scale;
            var renderer = cube.GetComponent<MeshRenderer>();
            renderer.sharedMaterial = material;
            ConfigureExteriorRenderer(renderer, scale);
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
                DestroyForBake(collider);
            return cube;
        }

        private void ConfigureExteriorRenderer(Renderer renderer, Vector3 scale)
        {
            VehicleBuilder.ConfigureRenderer(renderer, scale);
        }
    }
}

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
        private const float RoadCenterZ = -7.70f;
        private const float RoadDepth = 5.50f;
        private const float InnerRoadEdgeZ = -4.95f;
        private const float OuterRoadEdgeZ = -10.45f;
        private const float InnerSidewalkCenterZ = -4.25f;
        private const float OuterSidewalkCenterZ = -11.16f;
        private const float ForwardLaneNearZ = -5.75f;
        private const float ForwardLaneFarZ = -6.95f;
        private const float ReverseLaneNearZ = -8.45f;
        private const float ReverseLaneFarZ = -9.65f;
        private const float RoadSurfaceY = 0.025f;
        private const float SidewalkSurfaceY = 0.08f;
        private const float BikeWheelLiftY = 0.06f;

        private enum VehicleType
        {
            Family,
            Sport,
            Van,
            Bus
        }

        private struct VehicleSpec
        {
            public Vector3 bodySize;
            public float bodyY;
            public Vector3 cabinPosition;
            public Vector3 cabinSize;
            public float wheelX;
            public float vehicleLength;
            public Color windowColor;

            public float BodyLength => Mathf.Abs(bodySize.x);
            public float BodyHeight => Mathf.Abs(bodySize.y);
            public float BodyWidth => Mathf.Abs(bodySize.z);
            public float BodyTop => bodyY + BodyHeight * 0.5f;
            public float BodyBottom => bodyY - BodyHeight * 0.5f;
            public float FrontX => BodyLength * 0.53f;
            public float RearX => -FrontX;
            public Vector3 CabinFinalPosition => new Vector3(cabinPosition.x, BodyTop + cabinSize.y * 0.5f, cabinPosition.z);
        }

        private static readonly int[] LampIndices = { 1, -1, 2, -2, 3, -3 };

        private Transform visualRoot;
        private readonly Dictionary<Color, Material> decorMaterials = new Dictionary<Color, Material>();
        private float trafficLightTimer;
        private int trafficLightPhase = -1;

        private void OnDestroy()
        {
            foreach (var material in decorMaterials.Values)
            {
                if (material != null)
                    Destroy(material);
            }

            decorMaterials.Clear();
        }

        private void Update()
        {
            if (visualRoot == null) return;

            trafficLightTimer += Time.deltaTime;
            int phase = Mathf.FloorToInt(trafficLightTimer / 4f) % 3;
            if (phase == trafficLightPhase) return;

            trafficLightPhase = phase;
            ApplyTrafficLightPhase(phase);
        }

        public void EnsureBuilt()
        {
            if (visualRoot != null)
            {
                visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
                EnsureMissingExteriorSections();
                EnsureExpandedExterior();
                EnsureCoreExteriorContent();
                EnsureStreetLights();
                EnsureExistingVehicleHeadlights();
                EnsureExteriorRenderersAndColliders();
                RegisterExistingStreetLights();
                RegisterExistingVehicleHeadlights();
                RegisterExistingWindowLights();
                ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
                return;
            }

            visualRoot = transform.Find(RootName);
            if (visualRoot != null)
            {
                visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
                EnsureMissingExteriorSections();
                EnsureExpandedExterior();
                EnsureCoreExteriorContent();
                EnsureStreetLights();
                EnsureExistingVehicleHeadlights();
                EnsureExteriorRenderersAndColliders();
                RegisterExistingStreetLights();
                RegisterExistingVehicleHeadlights();
                RegisterExistingWindowLights();
                ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
                return;
            }

            var root = new GameObject(RootName);
            root.transform.SetParent(transform, false);
            visualRoot = root.transform;
            visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);

            BuildGroundAndRoad();
            BuildAnnexBuildings();
            BuildStreetFurniture();
            BuildTraffic();
            BuildPedestrians();
            EnsureExpandedExterior();
            EnsureExistingVehicleHeadlights();
            RegisterExistingStreetLights();
            RegisterExistingVehicleHeadlights();
            RegisterExistingWindowLights();
            ResolveTimeOfDayController()?.RefreshVehicleHeadlights();
        }

        private void EnsureMissingExteriorSections()
        {
            if (visualRoot == null) return;

            if (visualRoot.Find("ExteriorGround") == null)
                CreateCube("ExteriorGround", new Vector3(0f, -0.12f, -8.55f), new Vector3(ExteriorWidth, 0.12f, 12.00f), new Color(0.30f, 0.38f, 0.34f));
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

            EnsureAnnexBuilding("Annex_Cafe", new Vector3(-15.4f, 0f, -12.80f), new Color(0.62f, 0.24f, 0.18f), new Color(0.95f, 0.68f, 0.28f), new Color(0.16f, 0.10f, 0.08f));
            EnsureAnnexBuilding("Annex_Bookshop", new Vector3(15.3f, 0f, -12.80f), new Color(0.18f, 0.34f, 0.52f), new Color(0.86f, 0.78f, 0.48f), new Color(0.08f, 0.12f, 0.18f));

            if (visualRoot.Find("Car_Family") == null)
                CreateVehicle("Car_Family", new Vector3(-7.4f, RoadSurfaceY, ForwardLaneNearZ), new Color(0.10f, 0.34f, 0.72f), 1, 1.15f, ForwardLaneNearZ, VehicleType.Family);
            if (visualRoot.Find("Car_Sport") == null)
                CreateVehicle("Car_Sport", new Vector3(1.8f, RoadSurfaceY, ForwardLaneFarZ), new Color(0.86f, 0.56f, 0.10f), 1, 1.20f, ForwardLaneFarZ, VehicleType.Sport);
            if (visualRoot.Find("Van_Service") == null)
                CreateVehicle("Van_Service", new Vector3(6.8f, RoadSurfaceY, ReverseLaneNearZ), new Color(0.72f, 0.13f, 0.13f), -1, 0.95f, ReverseLaneNearZ, VehicleType.Van);
            if (visualRoot.Find("Bus_City") == null)
                CreateVehicle("Bus_City", new Vector3(-2.3f, RoadSurfaceY, ReverseLaneFarZ), new Color(0.12f, 0.48f, 0.28f), -1, 0.78f, ReverseLaneFarZ, VehicleType.Bus);

            if (visualRoot.Find("Pedestrian_A") == null)
                CreatePedestrian("Pedestrian_A", new Vector3(-8.8f, 0.04f, InnerSidewalkCenterZ), 1, 0.72f, 0f);
            if (visualRoot.Find("Pedestrian_B") == null)
                CreatePedestrian("Pedestrian_B", new Vector3(3.4f, 0.04f, InnerSidewalkCenterZ + 0.35f), -1, 0.62f, 1.8f);
            if (visualRoot.Find("Pedestrian_C") == null)
                CreatePedestrian("Pedestrian_C", new Vector3(7.8f, 0.04f, OuterSidewalkCenterZ), -1, 0.78f, 3.1f);

            EnsureExistingPedestrianGraphicDetails();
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

        private void EnsureExistingVehicleHeadlights()
        {
            if (visualRoot == null) return;

            foreach (var vehicle in visualRoot.GetComponentsInChildren<Transform>(true))
            {
                if (!vehicle.name.StartsWith("Car_") && !vehicle.name.StartsWith("Van_") && !vehicle.name.StartsWith("Bus_")) continue;

                if (vehicle.localScale.x < 0f)
                {
                    vehicle.localScale = Vector3.one;
                    vehicle.localRotation = Quaternion.Euler(0f, 180f, 0f);
                }

                vehicle.localPosition = new Vector3(vehicle.localPosition.x, RoadSurfaceY, vehicle.localPosition.z);

                var body = vehicle.Find("Body");
                if (body == null) continue;

                bool isBus = vehicle.name.StartsWith("Bus_");
                VehicleType vehicleType = isBus
                    ? VehicleType.Bus
                    : vehicle.name.StartsWith("Van_")
                        ? VehicleType.Van
                        : vehicle.name.StartsWith("Car_Sport")
                            ? VehicleType.Sport
                            : VehicleType.Family;
                VehicleSpec spec = GetVehicleSpec(vehicleType);
                Color bodyColor = GetVehicleBodyColor(body, vehicleType);
                Vector3 cabinPosition = spec.CabinFinalPosition;
                Vector3 cabinSize = spec.cabinSize;

                EnsureVehicleBaseGeometry(vehicle, spec, bodyColor);
                EnsureVehicleSideWindows(vehicle, cabinPosition, cabinSize, spec.windowColor, vehicleType);

                RemoveOrphanedLegacyWheelObjects();

                float sideOffset = Mathf.Max(spec.BodyWidth * 0.36f, 0.22f);
                float lightY = spec.bodyY + 0.05f;
                EnsureVehicleLight(vehicle, "LightFront_Left", new Vector3(spec.FrontX, lightY, -sideOffset), true);
                EnsureVehicleLight(vehicle, "LightFront_Right", new Vector3(spec.FrontX, lightY, sideOffset), true);
                EnsureVehicleLight(vehicle, "LightRear_Left", new Vector3(spec.RearX, lightY, -sideOffset), false);
                EnsureVehicleLight(vehicle, "LightRear_Right", new Vector3(spec.RearX, lightY, sideOffset), false);

                EnsureVehicleGraphicDetails(vehicle, spec.bodySize, spec.bodyY, cabinPosition, cabinSize, bodyColor, vehicleType);
                EnsureVehicleBumpers(vehicle, spec.FrontX, spec.RearX);
                EnsureVehiclePlates(vehicle, spec.BodyLength, spec.bodyY, spec.BodyHeight, spec.BodyWidth, isBus);
                EnsureVehicleWheels(vehicle, spec.BodyLength, spec.BodyWidth, spec.wheelX, isBus);
                EnsureVehicleMirrors(vehicle, cabinPosition, cabinSize, spec.BodyWidth, isBus);
                EnsureVehicleExhaust(vehicle, spec.RearX, spec.BodyWidth);
            }
        }

        private void RegisterExistingVehicleHeadlights()
        {
            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay == null || visualRoot == null) return;

            foreach (var light in visualRoot.GetComponentsInChildren<Light>(true))
            {
                if (!light.name.StartsWith("VehicleHeadlight_")) continue;

                var bulb = light.transform.parent != null
                    ? light.transform.parent.GetComponent<Renderer>()
                    : null;
                if (bulb == null) continue;

                light.enabled = timeOfDay.CurrentMode != TimeOfDayMode.Day;
                timeOfDay.RegisterVehicleHeadlight(light, bulb);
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
            CreateCube("ExteriorGround", new Vector3(0f, -0.12f, -8.55f), new Vector3(ExteriorWidth, 0.12f, 12.00f), new Color(0.30f, 0.38f, 0.34f));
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
            CreateRoadMarking("LaneDivider_Forward_A", -5.2f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_B", 0f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_C", 5.2f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_D", -10.4f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_E", 10.4f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_F", -16.0f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Forward_G", 16.0f, -6.35f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_A", -5.2f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_B", 0f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_C", 5.2f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_D", -10.4f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_E", 10.4f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_F", -16.0f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);
            CreateRoadMarking("LaneDivider_Reverse_G", 16.0f, -9.05f, laneMarkMaterial, 3.6f, 0.035f);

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
            SetDepth("ExteriorGround", 12.00f);
            SetWidth("Road", ExteriorWidth);
            SetWidth("InnerSidewalk", ExteriorWidth);
            SetWidth("OuterSidewalk", ExteriorWidth);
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
            EnsureRoadMarking("LaneDivider_Forward_A", -5.2f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_B", 0f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_C", 5.2f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_D", -10.4f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_E", 10.4f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_F", -16.0f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Forward_G", 16.0f, -6.35f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_A", -5.2f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_B", 0f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_C", 5.2f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_D", -10.4f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_E", 10.4f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_F", -16.0f, -9.05f, laneMaterial, 3.6f, 0.035f);
            EnsureRoadMarking("LaneDivider_Reverse_G", 16.0f, -9.05f, laneMaterial, 3.6f, 0.035f);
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
            // Les arbres sont plantés hors de l'empreinte des bâtiments annexes
            // (x -17.65..-13.15 et 13.15..17.65) pour que leurs couronnes ne chevauchent jamais les façades.
            EnsureTree("DecorTree_Left", new Vector3(-11.4f, 0f, -12.20f), new Color(0.18f, 0.42f, 0.22f));
            EnsureTree("DecorTree_Right", new Vector3(11.4f, 0f, -12.20f), new Color(0.22f, 0.48f, 0.24f));
            EnsureTree("DecorTree_OuterLeft", new Vector3(-4.8f, 0f, -12.25f), new Color(0.24f, 0.50f, 0.27f));
            EnsureTree("DecorTree_OuterRight", new Vector3(4.8f, 0f, -12.25f), new Color(0.16f, 0.38f, 0.20f));
            EnsureTree("DecorTree_FarLeft", new Vector3(-19.0f, 0f, -12.20f), new Color(0.20f, 0.44f, 0.23f));
            EnsureTree("DecorTree_FarRight", new Vector3(19.0f, 0f, -12.20f), new Color(0.17f, 0.40f, 0.21f));
            EnsureBush("DecorBush_CenterL", new Vector3(-2.6f, 0f, -12.30f), new Color(0.20f, 0.46f, 0.24f));
            EnsureBush("DecorBush_CenterR", new Vector3(2.6f, 0f, -12.30f), new Color(0.24f, 0.52f, 0.26f));
            EnsureBush("DecorBush_MidL", new Vector3(-8.0f, 0f, -12.40f), new Color(0.17f, 0.40f, 0.22f));
            EnsureBush("DecorBush_MidR", new Vector3(8.0f, 0f, -12.40f), new Color(0.22f, 0.48f, 0.25f));
            EnsureBush("DecorBush_AnnexL", new Vector3(-13.6f, 0f, -12.35f), new Color(0.19f, 0.44f, 0.23f));
            EnsureBush("DecorBush_AnnexR", new Vector3(13.6f, 0f, -12.35f), new Color(0.21f, 0.47f, 0.24f));
            EnsureParkingMarkings();
            EnsureTrafficLights();
            EnsureBusStop();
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
            EnsureDecorCube("TycoonCurb_OuterRoad", new Vector3(0f, 0.13f, -10.52f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.48f, 0.51f, 0.50f));
            EnsureDecorCube("TycoonCurb_OuterBack", new Vector3(0f, 0.13f, -11.88f), new Vector3(ExteriorWidth, 0.12f, 0.16f), new Color(0.53f, 0.55f, 0.52f));
        }

        private void EnsureShopFrontLandmark()
        {
            Color blue = new Color(0.12f, 0.43f, 0.67f);
            Color yellow = new Color(0.95f, 0.68f, 0.20f);
            Color dark = new Color(0.12f, 0.15f, 0.18f);
            Color planter = new Color(0.18f, 0.43f, 0.32f);
            Color cream = new Color(0.88f, 0.85f, 0.76f);

            // Ancien poteau d'enseigne planté au milieu de l'entrée : supprimé.
            // L'enseigne est désormais fixée à la façade, au-dessus de l'auvent.
            var oldPole = visualRoot.Find("TycoonShopSignPole");
            if (oldPole != null)
                Destroy(oldPole.gameObject);

            // Enseigne de façade suspendue au-dessus de l'auvent (jamais devant la porte).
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

                // Piliers latéraux qui encadrent la vitrine.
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
                inner.localRotation = Quaternion.Euler(0f, 90f, 0f);

            var outer = visualRoot.Find("TrafficLight_Outer");
            if (outer == null)
                CreateTrafficLight("TrafficLight_Outer", new Vector3(CrossingCenterX + 2.35f, 0f, OuterSidewalkCenterZ + 0.12f), -90f);
            else
                outer.localRotation = Quaternion.Euler(0f, -90f, 0f);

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

            var material = renderer.material;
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

        private void EnsureBusStop()
        {
            var stop = visualRoot.Find("BusStop");
            if (stop == null)
            {
                CreateBusStop();
                return;
            }

            if (stop.Find("BenchSeat") == null)
                CreateBusStopDetails(stop);
        }

        private void EnsureStreetAccessories()
        {
            if (visualRoot.Find("StreetBin_Left") == null)
                CreateStreetBin("StreetBin_Left", new Vector3(-15.4f, 0f, OuterSidewalkCenterZ));
            if (visualRoot.Find("StreetBin_Right") == null)
                CreateStreetBin("StreetBin_Right", new Vector3(15.4f, 0f, OuterSidewalkCenterZ));
            EnsureBikeRack();
            if (visualRoot.Find("StreetSign") == null)
                CreateStreetSign();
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

        private void RemoveParkBench()
        {
            DestroyExteriorObject("ParkBench");
        }

        private void DestroyExteriorObject(string name)
        {
            if (visualRoot == null) return;
            var existing = visualRoot.Find(name);
            if (existing != null)
                Destroy(existing.gameObject);
        }

        private void DestroyChild(Transform parent, string name)
        {
            if (parent == null) return;
            var child = parent.Find(name);
            if (child != null)
                Destroy(child.gameObject);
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
                    Destroy(child.gameObject);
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
                Destroy(tree.GetChild(i).gameObject);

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
                Destroy(bush.GetChild(i).gameObject);

            Color highlight = Color.Lerp(color, Color.white, 0.12f);
            CreateCube("BushCore", bush, new Vector3(0f, 0.20f, 0f), new Vector3(0.92f, 0.38f, 0.72f), color);
            CreateCube("BushTop", bush, new Vector3(0.06f, 0.42f, -0.03f), new Vector3(0.62f, 0.30f, 0.50f), highlight);
            CreateCube("BushTip", bush, new Vector3(0.14f, 0.56f, -0.06f), new Vector3(0.34f, 0.20f, 0.28f), Color.Lerp(highlight, Color.white, 0.10f));
        }

        private void CreateBusStop()
        {
            var stop = new GameObject("BusStop");
            stop.transform.SetParent(visualRoot, false);
            stop.transform.localPosition = new Vector3(-9.2f, 0f, -11.20f);
            var frameColor = new Color(0.12f, 0.16f, 0.20f);
            var glassColor = new Color(0.24f, 0.52f, 0.62f);
            CreateCube("BackPanel", stop.transform, new Vector3(0f, 1.15f, 0.20f), new Vector3(2.70f, 1.80f, 0.08f), glassColor);
            CreateCube("Roof", stop.transform, new Vector3(0f, 2.12f, 0f), new Vector3(2.95f, 0.12f, 0.72f), frameColor);
            for (int side = -1; side <= 1; side += 2)
                CreateCube("Post_" + side, stop.transform, new Vector3(side * 1.25f, 1.05f, 0f), new Vector3(0.10f, 2.05f, 0.10f), frameColor);
            CreateCube("StopPanel", stop.transform, new Vector3(0f, 1.82f, 0.28f), new Vector3(0.46f, 0.42f, 0.05f), new Color(0.92f, 0.72f, 0.22f));
            CreateBusStopDetails(stop.transform);
        }

        private void CreateBusStopDetails(Transform stop)
        {
            CreateCube("BenchSeat", stop, new Vector3(0f, 0.45f, 0.12f), new Vector3(1.80f, 0.08f, 0.38f), new Color(0.42f, 0.24f, 0.12f));
            CreateCube("BenchBack", stop, new Vector3(0f, 0.78f, 0.26f), new Vector3(1.80f, 0.58f, 0.08f), new Color(0.30f, 0.18f, 0.10f));
            CreateCube("Timetable", stop, new Vector3(-0.92f, 1.22f, 0.27f), new Vector3(0.34f, 0.72f, 0.05f), new Color(0.92f, 0.86f, 0.66f));
            CreateCube("StopBin", stop, new Vector3(1.10f, 0.38f, 0.08f), new Vector3(0.28f, 0.76f, 0.28f), new Color(0.14f, 0.17f, 0.18f));
        }

        private void CreateStreetSign()
        {
            var sign = new GameObject("StreetSign");
            sign.transform.SetParent(visualRoot, false);
            sign.transform.localPosition = new Vector3(9.5f, 0f, -11.18f);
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

        private void BuildAnnexBuildings()
        {
            CreateAnnexBuilding("Annex_Cafe", new Vector3(-15.4f, 0f, -12.80f), new Color(0.62f, 0.24f, 0.18f), new Color(0.95f, 0.68f, 0.28f), new Color(0.16f, 0.10f, 0.08f));
            CreateAnnexBuilding("Annex_Bookshop", new Vector3(15.3f, 0f, -12.80f), new Color(0.18f, 0.34f, 0.52f), new Color(0.86f, 0.78f, 0.48f), new Color(0.08f, 0.12f, 0.18f));
        }

        private void EnsureAnnexBuilding(string name, Vector3 position, Color facadeColor, Color accentColor, Color trimColor)
        {
            var annex = visualRoot.Find(name);
            if (annex == null)
            {
                CreateAnnexBuilding(name, position, facadeColor, accentColor, trimColor);
                return;
            }

            annex.localPosition = position;
        }

        private void CreateAnnexBuilding(string name, Vector3 position, Color facadeColor, Color accentColor, Color trimColor)
        {
            var building = new GameObject(name);
            building.transform.SetParent(visualRoot, false);
            building.transform.localPosition = position;

            CreateCube("Foundation", building.transform, new Vector3(0f, 0.16f, 0f), new Vector3(4.5f, 0.32f, 1.65f), trimColor);
            CreateCube("Facade", building.transform, new Vector3(0f, 1.45f, 0f), new Vector3(4.2f, 2.55f, 1.45f), facadeColor);
            CreateCube("FacadeBand", building.transform, new Vector3(0f, 2.30f, 0.73f), new Vector3(4.25f, 0.14f, 0.06f), accentColor);
            CreateCube("Roof", building.transform, new Vector3(0f, 2.85f, 0f), new Vector3(4.55f, 0.26f, 1.72f), trimColor);
            CreateCube("RoofCap", building.transform, new Vector3(0f, 3.03f, 0f), new Vector3(4.25f, 0.10f, 1.50f), accentColor);
            CreateCube("Sign", building.transform, new Vector3(0f, 2.48f, 0.77f), new Vector3(2.00f, 0.42f, 0.08f), accentColor);
            CreateCube("SignTrim", building.transform, new Vector3(0f, 2.48f, 0.82f), new Vector3(2.16f, 0.07f, 0.03f), trimColor);
            CreateCube("Door", building.transform, new Vector3(0f, 0.90f, 0.74f), new Vector3(0.72f, 1.48f, 0.08f), trimColor);
            CreateCube("DoorGlass", building.transform, new Vector3(0f, 1.15f, 0.79f), new Vector3(0.48f, 0.72f, 0.025f), new Color(0.20f, 0.55f, 0.64f));
            CreateCube("DoorHandle", building.transform, new Vector3(0.23f, 0.86f, 0.84f), new Vector3(0.05f, 0.10f, 0.025f), accentColor);

            for (int side = -1; side <= 1; side += 2)
            {
                float x = side * 1.28f;
                CreateCube("EmissiveWindow_" + side, building.transform, new Vector3(x, 1.55f, 0.74f), new Vector3(0.90f, 0.76f, 0.07f), new Color(0.17f, 0.52f, 0.68f));
                CreateCube("WindowTop_" + side, building.transform, new Vector3(x, 1.98f, 0.80f), new Vector3(1.02f, 0.07f, 0.03f), accentColor);
                CreateCube("WindowBottom_" + side, building.transform, new Vector3(x, 1.12f, 0.80f), new Vector3(1.02f, 0.07f, 0.03f), accentColor);
                CreateCube("WindowVertical_" + side, building.transform, new Vector3(x, 1.55f, 0.80f), new Vector3(0.06f, 0.82f, 0.03f), accentColor);
                CreateCube("WindowMullion_" + side, building.transform, new Vector3(x, 1.55f, 0.80f), new Vector3(0.82f, 0.05f, 0.03f), accentColor);
            }

            CreateCube("Awning", building.transform, new Vector3(0f, 1.02f, 0.98f), new Vector3(4.35f, 0.12f, 0.48f), accentColor);
            CreateCube("AwningTrim", building.transform, new Vector3(0f, 0.94f, 1.20f), new Vector3(4.25f, 0.10f, 0.05f), trimColor);
            for (int side = -1; side <= 1; side += 2)
                CreateCube("AwningPost_" + side, building.transform, new Vector3(side * 1.90f, 0.58f, 1.12f), new Vector3(0.08f, 0.80f, 0.08f), trimColor);

            for (int side = -1; side <= 1; side += 2)
            {
                CreateCube("Planter_" + side, building.transform, new Vector3(side * 1.74f, 0.40f, 0.98f), new Vector3(0.58f, 0.28f, 0.32f), trimColor);
                CreateCube("Plant_" + side, building.transform, new Vector3(side * 1.74f, 0.75f, 0.98f), new Vector3(0.28f, 0.52f, 0.24f), new Color(0.20f, 0.56f, 0.27f));
            }

            CreateCube("Fascia", building.transform, new Vector3(0f, 2.74f, 0.73f), new Vector3(4.30f, 0.12f, 0.05f), accentColor);
            CreateCube("Chimney", building.transform, new Vector3(-1.35f, 3.18f, -0.30f), new Vector3(0.46f, 0.56f, 0.46f), trimColor);
            CreateCube("ChimneyCap", building.transform, new Vector3(-1.35f, 3.50f, -0.30f), new Vector3(0.56f, 0.08f, 0.56f), accentColor);
            CreateCube("AcUnit", building.transform, new Vector3(1.35f, 3.24f, -0.30f), new Vector3(0.62f, 0.28f, 0.50f), new Color(0.42f, 0.44f, 0.43f));
            CreateCube("AcUnitFan", building.transform, new Vector3(1.35f, 3.24f, -0.065f), new Vector3(0.34f, 0.12f, 0.03f), new Color(0.20f, 0.22f, 0.22f));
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
            CreateVehicle("Car_Family", new Vector3(-7.4f, RoadSurfaceY, ForwardLaneNearZ), new Color(0.10f, 0.34f, 0.72f), 1, 1.15f, ForwardLaneNearZ, VehicleType.Family);
            CreateVehicle("Car_Sport", new Vector3(1.8f, RoadSurfaceY, ForwardLaneFarZ), new Color(0.86f, 0.56f, 0.10f), 1, 1.20f, ForwardLaneFarZ, VehicleType.Sport);
            CreateVehicle("Van_Service", new Vector3(6.8f, RoadSurfaceY, ReverseLaneNearZ), new Color(0.72f, 0.13f, 0.13f), -1, 0.95f, ReverseLaneNearZ, VehicleType.Van);
            CreateVehicle("Bus_City", new Vector3(-2.3f, RoadSurfaceY, ReverseLaneFarZ), new Color(0.12f, 0.48f, 0.28f), -1, 0.78f, ReverseLaneFarZ, VehicleType.Bus);
        }

        private VehicleSpec GetVehicleSpec(VehicleType type)
        {
            switch (type)
            {
                case VehicleType.Sport:
                    return new VehicleSpec
                    {
                        bodySize = new Vector3(1.80f, 0.16f, 0.78f),
                        bodyY = 0.16f,
                        cabinPosition = new Vector3(-0.22f, 0f, 0f),
                        cabinSize = new Vector3(0.66f, 0.20f, 0.50f),
                        wheelX = 0.58f,
                        vehicleLength = 2.10f,
                        windowColor = new Color(0.08f, 0.20f, 0.27f)
                    };
                case VehicleType.Van:
                    return new VehicleSpec
                    {
                        bodySize = new Vector3(2.10f, 0.55f, 0.84f),
                        bodyY = 0.40f,
                        cabinPosition = new Vector3(0.46f, 0f, 0f),
                        cabinSize = new Vector3(0.66f, 0.36f, 0.76f),
                        wheelX = 0.70f,
                        vehicleLength = 2.50f,
                        windowColor = new Color(0.08f, 0.20f, 0.27f)
                    };
                case VehicleType.Bus:
                    return new VehicleSpec
                    {
                        bodySize = new Vector3(3.30f, 0.76f, 0.92f),
                        bodyY = 0.54f,
                        cabinPosition = new Vector3(0f, 0f, 0f),
                        cabinSize = new Vector3(2.90f, 0.32f, 0.90f),
                        wheelX = 1.15f,
                        vehicleLength = 3.60f,
                        windowColor = new Color(0.06f, 0.24f, 0.30f)
                    };
                default:
                    return new VehicleSpec
                    {
                        bodySize = new Vector3(1.68f, 0.24f, 0.76f),
                        bodyY = 0.21f,
                        cabinPosition = new Vector3(-0.06f, 0f, 0f),
                        cabinSize = new Vector3(0.84f, 0.30f, 0.60f),
                        wheelX = 0.52f,
                        vehicleLength = 1.95f,
                        windowColor = new Color(0.08f, 0.20f, 0.27f)
                    };
            }
        }

        private void CreateVehicle(string name, Vector3 position, Color bodyColor, int direction, float speed, float laneZ, VehicleType type)
        {
            VehicleSpec spec = GetVehicleSpec(type);
            Vector3 cabinPosition = spec.CabinFinalPosition;
            float trimY = spec.BodyBottom - 0.04f;

            var vehicle = new GameObject(name);
            vehicle.transform.SetParent(visualRoot, false);
            vehicle.transform.localPosition = position;
            vehicle.transform.localScale = Vector3.one;
            vehicle.transform.localRotation = Quaternion.Euler(0f, direction < 0 ? 180f : 0f, 0f);

            CreateCube("Body", vehicle.transform, new Vector3(0f, spec.bodyY, 0f), spec.bodySize, bodyColor);
            CreateCube("LowerTrim", vehicle.transform, new Vector3(0f, trimY, 0f), new Vector3(spec.BodyLength * 0.96f, 0.08f, spec.BodyWidth + 0.04f), new Color(0.10f, 0.11f, 0.13f));
            CreateCube("Cabin", vehicle.transform, cabinPosition, spec.cabinSize, Color.Lerp(bodyColor, Color.white, 0.24f));

            EnsureVehicleSideWindows(vehicle.transform, cabinPosition, spec.cabinSize, spec.windowColor, type);

            float sideOffset = Mathf.Max(spec.BodyWidth * 0.36f, 0.22f);
            float lightFrontX = spec.FrontX;
            float lightRearX = spec.RearX;
            EnsureVehicleLight(vehicle.transform, "LightFront_Left", new Vector3(lightFrontX, spec.bodyY + 0.05f, -sideOffset), true);
            EnsureVehicleLight(vehicle.transform, "LightFront_Right", new Vector3(lightFrontX, spec.bodyY + 0.05f, sideOffset), true);
            EnsureVehicleLight(vehicle.transform, "LightRear_Left", new Vector3(lightRearX, spec.bodyY + 0.05f, -sideOffset), false);
            EnsureVehicleLight(vehicle.transform, "LightRear_Right", new Vector3(lightRearX, spec.bodyY + 0.05f, sideOffset), false);
            EnsureVehicleBumpers(vehicle.transform, spec.FrontX, spec.RearX);
            EnsureVehicleExhaust(vehicle.transform, spec.RearX, spec.BodyWidth);
            EnsureVehicleGraphicDetails(vehicle.transform, spec.bodySize, spec.bodyY, cabinPosition, spec.cabinSize, bodyColor, type);
            EnsureVehiclePlates(vehicle.transform, spec.BodyLength, spec.bodyY, spec.BodyHeight, spec.BodyWidth, type == VehicleType.Bus);
            EnsureVehicleWheels(vehicle.transform, spec.BodyLength, spec.BodyWidth, spec.wheelX, type == VehicleType.Bus);
            EnsureVehicleMirrors(vehicle.transform, cabinPosition, spec.cabinSize, spec.BodyWidth, type == VehicleType.Bus);

            var mover = vehicle.AddComponent<ExteriorTrafficVehicle>();
            mover.Configure(speed, direction, RoadMinX, RoadMaxX, laneZ, spec.vehicleLength);
        }

        private void EnsureVehicleBaseGeometry(Transform vehicle, VehicleSpec spec, Color bodyColor)
        {
            if (vehicle == null) return;

            var body = vehicle.Find("Body");
            if (body == null) return;

            body.localPosition = new Vector3(0f, spec.bodyY, 0f);
            body.localScale = spec.bodySize;

            float trimY = spec.BodyBottom - 0.04f;
            Color trimColor = new Color(0.10f, 0.11f, 0.13f);
            var trim = vehicle.Find("LowerTrim");
            if (trim == null)
                trim = FindVehicleDescendant(vehicle, "LowerTrim");
            if (trim == null)
                trim = CreateCube("LowerTrim", vehicle, new Vector3(0f, trimY, 0f), new Vector3(spec.BodyLength * 0.96f, 0.08f, spec.BodyWidth + 0.04f), trimColor).transform;
            else if (trim.parent != vehicle)
                trim.SetParent(vehicle, false);
            RemoveDuplicateVehicleDescendants(vehicle, "LowerTrim", trim);
            trim.localPosition = new Vector3(0f, trimY, 0f);
            trim.localRotation = Quaternion.identity;
            trim.localScale = new Vector3(spec.BodyLength * 0.96f, 0.08f, spec.BodyWidth + 0.04f);
            var trimRenderer = trim.GetComponent<Renderer>();
            if (trimRenderer != null)
                trimRenderer.sharedMaterial = GetDecorMaterial(trimColor);

            var cabin = vehicle.Find("Cabin");
            if (cabin == null)
                cabin = FindVehicleDescendant(vehicle, "Cabin");
            if (cabin == null)
                cabin = CreateCube("Cabin", vehicle, spec.CabinFinalPosition, spec.cabinSize, Color.Lerp(bodyColor, Color.white, 0.24f)).transform;
            else if (cabin.parent != vehicle)
                cabin.SetParent(vehicle, false);
            RemoveDuplicateVehicleDescendants(vehicle, "Cabin", cabin);
            cabin.localPosition = spec.CabinFinalPosition;
            cabin.localRotation = Quaternion.identity;
            cabin.localScale = spec.cabinSize;
            var cabinRenderer = cabin.GetComponent<Renderer>();
            if (cabinRenderer != null)
                cabinRenderer.sharedMaterial = GetDecorMaterial(Color.Lerp(bodyColor, Color.white, 0.24f));
        }

        private void EnsureVehicleSideWindows(Transform vehicle, Vector3 cabinPosition, Vector3 cabinSize, Color windowColor, VehicleType type)
        {
            if (vehicle == null || cabinSize.sqrMagnitude <= 0.001f) return;

            RemoveLegacySideWindows(vehicle);

            if (type == VehicleType.Bus)
            {
                for (int i = -1; i <= 1; i++)
                {
                    Vector3 position = new Vector3(i * 0.92f, cabinPosition.y, -(cabinSize.z * 0.5f + 0.012f));
                    Vector3 scale = new Vector3(0.72f, 0.18f, 0.025f);
                    EnsureVehicleWindowCube(vehicle, "BusWindow_" + i, position, scale, windowColor);
                }
                return;
            }

            float frontX = cabinPosition.x + cabinSize.x * 0.25f;
            float rearX = cabinPosition.x - cabinSize.x * 0.25f;
            Vector3 windowScale = new Vector3(cabinSize.x * 0.34f, cabinSize.y * 0.58f, 0.025f);
            for (int side = -1; side <= 1; side += 2)
            {
                float windowZ = side * (cabinSize.z * 0.5f + 0.012f);
                string frontName = side < 0 ? "WindowFront_Left" : "WindowFront_Right";
                string rearName = side < 0 ? "WindowRear_Left" : "WindowRear_Right";
                EnsureVehicleWindowCube(vehicle, frontName, new Vector3(frontX, cabinPosition.y + 0.01f, windowZ), windowScale, windowColor);
                EnsureVehicleWindowCube(vehicle, rearName, new Vector3(rearX, cabinPosition.y + 0.01f, windowZ), windowScale, windowColor);
            }
        }

        private void EnsureVehicleWindowCube(Transform vehicle, string name, Vector3 position, Vector3 scale, Color color)
        {
            var window = vehicle.Find(name);
            if (window == null)
                window = FindVehicleDescendant(vehicle, name);
            if (window == null)
                window = CreateCube(name, vehicle, position, scale, color).transform;
            else if (window.parent != vehicle)
                window.SetParent(vehicle, false);
            RemoveDuplicateVehicleDescendants(vehicle, name, window);
            window.localPosition = position;
            window.localRotation = Quaternion.identity;
            window.localScale = scale;
            SetVehicleMirrorMaterial(window, color);
        }

        private void RemoveLegacySideWindows(Transform vehicle)
        {
            if (vehicle == null) return;

            foreach (string legacyName in new[] { "WindowFront", "WindowRear" })
            {
                var legacy = FindVehicleDescendant(vehicle, legacyName);
                if (legacy == null) continue;
                legacy.gameObject.SetActive(false);
                Destroy(legacy.gameObject);
            }
        }

        private Color GetVehicleBodyColor(Transform body, VehicleType type)
        {
            if (body != null)
            {
                var renderer = body.GetComponent<Renderer>();
                if (renderer != null && renderer.sharedMaterial != null)
                {
                    var material = renderer.sharedMaterial;
                    if (material.HasProperty("_BaseColor"))
                        return material.GetColor("_BaseColor");
                    if (material.HasProperty("_Color"))
                        return material.color;
                }
            }

            switch (type)
            {
                case VehicleType.Sport: return new Color(0.90f, 0.25f, 0.18f);
                case VehicleType.Van: return new Color(0.88f, 0.88f, 0.84f);
                case VehicleType.Bus: return new Color(0.95f, 0.55f, 0.15f);
                default: return new Color(0.15f, 0.45f, 0.75f);
            }
        }

        private void EnsureVehicleGraphicDetails(Transform vehicle, Vector3 bodySize, float bodyY, Vector3 cabinPosition, Vector3 cabinSize, Color bodyColor, VehicleType type)
        {
            if (vehicle == null) return;

            float bodyLength = Mathf.Abs(bodySize.x);
            float bodyHeight = Mathf.Abs(bodySize.y);
            float bodyWidth = Mathf.Abs(bodySize.z);
            float bodyBottom = bodyY - bodyHeight * 0.5f;
            Color accent = type == VehicleType.Bus
                ? new Color(0.98f, 0.72f, 0.20f)
                : type == VehicleType.Sport
                    ? new Color(1f, 0.78f, 0.30f)
                    : type == VehicleType.Van
                        ? new Color(0.92f, 0.92f, 0.84f)
                        : new Color(0.28f, 0.72f, 0.94f);
            Color dark = new Color(0.07f, 0.09f, 0.12f);
            Color windowDark = new Color(0.08f, 0.20f, 0.27f);
            float sideZ = bodyWidth * 0.5f + 0.008f;

            EnsureVehicleDetailCube(vehicle, "VehicleSideStripe", new Vector3(0f, bodyY + bodyHeight * 0.16f, -sideZ),
                new Vector3(bodyLength * 0.62f, 0.025f, 0.018f), accent);
            EnsureVehicleDetailCube(vehicle, "VehicleRocker", new Vector3(0f, bodyBottom + 0.055f, -sideZ - 0.002f),
                new Vector3(bodyLength * 0.72f, 0.02f, 0.02f), dark);
            EnsureVehicleDetailCube(vehicle, "VehicleGrille", new Vector3(bodyLength * 0.5f + 0.006f, bodyY - bodyHeight * 0.05f, 0f),
                new Vector3(0.02f, bodyHeight * 0.32f, bodyWidth * 0.40f), dark);

            if (cabinSize.sqrMagnitude > 0.001f)
            {
                float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
                float cabinRearX = cabinPosition.x - cabinSize.x * 0.5f;
                float cabinGlassY = cabinPosition.y + cabinSize.y * 0.03f;
                float cabinRoofY = cabinPosition.y + cabinSize.y * 0.5f;
                float rake = type == VehicleType.Bus ? 14f : type == VehicleType.Sport ? 30f : 24f;
                float glassFactor = type == VehicleType.Bus ? 0.55f : 0.72f;
                float glassHeight = cabinSize.y * glassFactor / Mathf.Cos(rake * Mathf.Deg2Rad);

                var windshield = EnsureVehicleDetailCube(vehicle, "VehicleWindshield", new Vector3(cabinFrontX + 0.012f, cabinGlassY, 0f),
                    new Vector3(0.022f, glassHeight, cabinSize.z * 0.80f), windowDark);
                if (windshield != null)
                    windshield.localRotation = Quaternion.Euler(0f, 0f, rake);

                var rearWindow = EnsureVehicleDetailCube(vehicle, "VehicleRearWindow", new Vector3(cabinRearX - 0.012f, cabinGlassY, 0f),
                    new Vector3(0.022f, glassHeight, cabinSize.z * 0.80f), windowDark);
                if (rearWindow != null)
                    rearWindow.localRotation = Quaternion.Euler(0f, 0f, -rake);

                if (type == VehicleType.Sport)
                {
                    EnsureVehicleDetailCube(vehicle, "SportRacingStripe", new Vector3(cabinPosition.x, cabinRoofY + 0.008f, 0f),
                        new Vector3(cabinSize.x * 0.95f, 0.010f, 0.08f), accent);
                }
                else
                {
                    EnsureVehicleDetailCube(vehicle, "VehicleRoofPanel", new Vector3(cabinPosition.x, cabinRoofY + 0.012f, 0f),
                        new Vector3(cabinSize.x * 0.70f, 0.02f, cabinSize.z * 0.70f), Color.Lerp(bodyColor, Color.black, 0.22f));
                }

                if (type == VehicleType.Van)
                {
                    float rackY = cabinRoofY + 0.04f;
                    EnsureVehicleDetailCube(vehicle, "VanRoofBar_1", new Vector3(cabinPosition.x + 0.30f, rackY, 0f),
                        new Vector3(0.05f, 0.03f, cabinSize.z * 0.85f), dark);
                    EnsureVehicleDetailCube(vehicle, "VanRoofBar_2", new Vector3(cabinPosition.x - 0.30f, rackY, 0f),
                        new Vector3(0.05f, 0.03f, cabinSize.z * 0.85f), dark);
                }
            }

            if (type == VehicleType.Family)
            {
                float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
                float cabinRearX = cabinPosition.x - cabinSize.x * 0.5f;
                float bodyFrontX = bodyLength * 0.5f;
                float bodyRearX = -bodyLength * 0.5f;
                EnsureVehicleDetailCube(vehicle, "VehicleHood", new Vector3((cabinFrontX + bodyFrontX) * 0.5f, bodyY + bodyHeight * 0.55f, 0f),
                    new Vector3(bodyFrontX - cabinFrontX, bodyHeight * 0.36f, bodyWidth * 0.84f), Color.Lerp(bodyColor, Color.black, 0.08f));
                EnsureVehicleDetailCube(vehicle, "VehicleTrunk", new Vector3((cabinRearX + bodyRearX) * 0.5f, bodyY + bodyHeight * 0.56f, 0f),
                    new Vector3(cabinRearX - bodyRearX, bodyHeight * 0.38f, bodyWidth * 0.84f), Color.Lerp(bodyColor, Color.black, 0.08f));
            }
            else if (type == VehicleType.Sport)
            {
                float splitterY = bodyBottom - 0.02f;
                EnsureVehicleDetailCube(vehicle, "SportSplitter", new Vector3(bodyLength * 0.5f + 0.02f, splitterY, 0f),
                    new Vector3(0.075f, 0.04f, bodyWidth * 0.86f), dark);
                EnsureVehicleDetailCube(vehicle, "SportSkirt_L", new Vector3(0f, splitterY, -(bodyWidth * 0.5f + 0.012f)),
                    new Vector3(bodyLength * 0.46f, 0.04f, 0.022f), dark);
                EnsureVehicleDetailCube(vehicle, "SportSkirt_R", new Vector3(0f, splitterY, bodyWidth * 0.5f + 0.012f),
                    new Vector3(bodyLength * 0.46f, 0.04f, 0.022f), dark);

                float bodyTop = bodyY + bodyHeight * 0.5f;
                float spoilerX = -bodyLength * 0.5f + 0.10f;
                float spoilerY = bodyTop + 0.12f;
                EnsureVehicleDetailCube(vehicle, "SportSpoiler", new Vector3(spoilerX, spoilerY, 0f),
                    new Vector3(0.12f, 0.05f, 0.62f), Color.Lerp(bodyColor, Color.black, 0.22f));
                EnsureVehicleDetailCube(vehicle, "SportSpoilerStrut_L", new Vector3(spoilerX, bodyTop + 0.06f, -0.18f),
                    new Vector3(0.03f, 0.12f, 0.03f), dark);
                EnsureVehicleDetailCube(vehicle, "SportSpoilerStrut_R", new Vector3(spoilerX, bodyTop + 0.06f, 0.18f),
                    new Vector3(0.03f, 0.12f, 0.03f), dark);
            }
            else if (type == VehicleType.Van)
            {
                float fenderX = bodyLength * 0.34f;
                float fenderY = bodyBottom + 0.10f;
                float fenderZ = bodyWidth * 0.55f;
                Vector3 fenderScale = new Vector3(0.26f, 0.16f, 0.07f);
                Color fenderColor = Color.Lerp(bodyColor, Color.black, 0.10f);
                EnsureVehicleDetailCube(vehicle, "VanFender_FL", new Vector3(fenderX, fenderY, -fenderZ), fenderScale, fenderColor);
                EnsureVehicleDetailCube(vehicle, "VanFender_FR", new Vector3(fenderX, fenderY, fenderZ), fenderScale, fenderColor);
                EnsureVehicleDetailCube(vehicle, "VanFender_RL", new Vector3(-fenderX, fenderY, -fenderZ), fenderScale, fenderColor);
                EnsureVehicleDetailCube(vehicle, "VanFender_RR", new Vector3(-fenderX, fenderY, fenderZ), fenderScale, fenderColor);

                EnsureVehicleDetailCube(vehicle, "CargoPanel", new Vector3(-0.38f, bodyY + bodyHeight * 0.24f, -(bodyWidth * 0.5f + 0.01f)),
                    new Vector3(0.82f, bodyHeight * 0.44f, 0.025f), Color.Lerp(bodyColor, Color.black, 0.18f));
            }
            else
            {
                float archX = bodyLength * 0.35f;
                float archY = bodyBottom + 0.13f;
                float archZ = bodyWidth * 0.55f;
                Vector3 archScale = new Vector3(0.30f, 0.18f, 0.09f);
                Color archColor = new Color(0.16f, 0.18f, 0.20f);
                EnsureVehicleDetailCube(vehicle, "BusArch_FL", new Vector3(archX, archY, -archZ), archScale, archColor);
                EnsureVehicleDetailCube(vehicle, "BusArch_FR", new Vector3(archX, archY, archZ), archScale, archColor);
                EnsureVehicleDetailCube(vehicle, "BusArch_RL", new Vector3(-archX, archY, -archZ), archScale, archColor);
                EnsureVehicleDetailCube(vehicle, "BusArch_RR", new Vector3(-archX, archY, archZ), archScale, archColor);
                EnsureVehicleDetailCube(vehicle, "BusBellyBand", new Vector3(0f, bodyBottom + 0.22f, 0f),
                    new Vector3(bodyLength * 1.02f, 0.10f, bodyWidth * 1.02f), new Color(0.14f, 0.16f, 0.18f));
            }

            if (type != VehicleType.Bus)
            {
                float handleX = type == VehicleType.Van ? 0.58f : type == VehicleType.Sport ? 0.05f : 0.22f;
                EnsureVehicleDetailCube(vehicle, "VehicleDoorHandle", new Vector3(handleX, bodyY + bodyHeight * 0.36f, -(bodyWidth * 0.5f + 0.015f)),
                    new Vector3(0.10f, 0.025f, 0.018f), dark);
            }
            else
            {
                float cabinRoofY = cabinPosition.y + cabinSize.y * 0.5f;
                EnsureVehicleDetailCube(vehicle, "VehicleRoofMarker", new Vector3(0f, cabinRoofY + 0.045f, 0f),
                    new Vector3(0.42f, 0.06f, 0.20f), accent);
                EnsureVehicleDetailCube(vehicle, "BusRouteSign", new Vector3(cabinPosition.x + cabinSize.x * 0.5f + 0.02f, cabinRoofY - 0.05f, 0f),
                    new Vector3(0.03f, 0.10f, 0.30f), dark);
                EnsureVehicleDetailCube(vehicle, "BusDoorSeam", new Vector3(0.45f, bodyY + bodyHeight * 0.30f, -(bodyWidth * 0.5f + 0.012f)),
                    new Vector3(0.025f, bodyHeight * 0.34f, 0.02f), dark);
            }
        }

        private Transform EnsureVehicleDetailCube(Transform vehicle, string name, Vector3 localPosition, Vector3 localScale, Color color)
        {
            var detail = vehicle.Find(name);
            if (detail == null)
                detail = CreateCube(name, vehicle, localPosition, localScale, color).transform;

            detail.localPosition = localPosition;
            detail.localRotation = Quaternion.identity;
            detail.localScale = localScale;
            var renderer = detail.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = GetDecorMaterial(color);
            return detail;
        }

        private void EnsureVehicleLight(Transform vehicle, string name, Vector3 localPosition, bool front)
        {
            if (vehicle == null) return;

            Color lensColor = front ? new Color(1f, 0.86f, 0.45f) : new Color(0.85f, 0.12f, 0.10f);
            Vector3 lensScale = front ? new Vector3(0.045f, 0.11f, 0.18f) : new Vector3(0.035f, 0.09f, 0.16f);
            var bulb = vehicle.Find(name);
            if (bulb == null)
                bulb = FindVehicleDescendant(vehicle, name);
            if (bulb == null)
                bulb = CreateCube(name, vehicle, localPosition, lensScale, lensColor).transform;
            else if (bulb.parent != vehicle)
                bulb.SetParent(vehicle, false);

            bulb.localPosition = localPosition;
            bulb.localRotation = Quaternion.identity;
            bulb.localScale = lensScale;
            var bulbRenderer = bulb.GetComponent<MeshRenderer>();
            if (bulbRenderer != null)
                SetVehicleLightMaterial(bulbRenderer, lensColor, front ? Color.black : new Color(0.18f, 0.015f, 0.01f));
            RemoveDuplicateVehicleDescendants(vehicle, name, bulb);

            var housing = vehicle.Find(name + "_Housing");
            if (housing == null)
                housing = FindVehicleDescendant(vehicle, name + "_Housing");
            if (housing == null)
            {
                housing = CreateCube(name + "_Housing", vehicle, localPosition + new Vector3(front ? -0.015f : 0.015f, 0f, 0f),
                    front ? new Vector3(0.07f, 0.15f, 0.27f) : new Vector3(0.055f, 0.13f, 0.24f),
                    new Color(0.06f, 0.07f, 0.08f)).transform;
            }
            else
            {
                if (housing.parent != vehicle)
                    housing.SetParent(vehicle, false);
                housing.localPosition = localPosition + new Vector3(front ? -0.015f : 0.015f, 0f, 0f);
                housing.localRotation = Quaternion.identity;
                housing.localScale = front ? new Vector3(0.07f, 0.15f, 0.27f) : new Vector3(0.055f, 0.13f, 0.24f);
            }
            RemoveDuplicateVehicleDescendants(vehicle, name + "_Housing", housing);

            if (front)
            {
                var headlight = EnsureHeadlightLight(bulb.gameObject);
            var timeOfDay = ResolveTimeOfDayController();
            if (timeOfDay != null)
                timeOfDay.RegisterVehicleHeadlight(headlight, bulbRenderer);
            }
        }

        private void SetVehicleLightMaterial(Renderer renderer, Color baseColor, Color emissionColor)
        {
            if (renderer == null) return;
            var material = renderer.material;
            material.color = baseColor;
            if (!material.HasProperty("_EmissionColor")) return;
            material.SetColor("_EmissionColor", emissionColor);
            if (emissionColor.maxColorComponent > 0.001f)
                material.EnableKeyword("_EMISSION");
            else
                material.DisableKeyword("_EMISSION");
        }

        private void EnsureVehicleBumpers(Transform vehicle, float frontX, float rearX)
        {
            if (vehicle == null) return;

            var body = vehicle.Find("Body");
            if (body == null) return;

            float bodyWidth = Mathf.Abs(body.localScale.z);
            float bodyY = body.localPosition.y;
            float bodyHeight = Mathf.Abs(body.localScale.y);
            float bumperY = bodyY - bodyHeight * 0.5f + 0.09f;
            Vector3 bumperScale = new Vector3(0.08f, 0.10f, bodyWidth + 0.04f);
            Color bumperColor = new Color(0.12f, 0.13f, 0.15f);

            EnsureVehicleBumper(vehicle, "FrontBumper", frontX, bumperY, bumperScale, bumperColor);
            EnsureVehicleBumper(vehicle, "RearBumper", rearX, bumperY, bumperScale, bumperColor);
        }

        private void EnsureVehicleBumper(Transform vehicle, string name, float x, float y, Vector3 scale, Color color)
        {
            var bumper = vehicle.Find(name);
            if (bumper == null)
                bumper = FindVehicleDescendant(vehicle, name);
            if (bumper == null)
                bumper = CreateCube(name, vehicle, new Vector3(x, y, 0f), scale, color).transform;
            else if (bumper.parent != vehicle)
                bumper.SetParent(vehicle, false);

            RemoveDuplicateVehicleDescendants(vehicle, name, bumper);
            bumper.localPosition = new Vector3(x, y, 0f);
            bumper.localRotation = Quaternion.identity;
            bumper.localScale = scale;
            var renderer = bumper.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = GetDecorMaterial(color);
        }

        private void EnsureVehiclePlates(Transform vehicle, float bodyLength, float bodyY, float bodyHeight, float bodyWidth, bool isBus)
        {
            if (vehicle == null) return;

            float bumperY = bodyY - bodyHeight * 0.5f + 0.09f;
            float plateY = bumperY + 0.065f;
            float plateX = bodyLength * 0.5f + 0.055f;
            float plateZ = -bodyWidth * 0.21f;
            Vector3 plateScale = new Vector3(0.020f, 0.065f, isBus ? 0.20f : 0.16f);
            Color plateColor = new Color(0.94f, 0.95f, 0.90f);
            Color mountColor = new Color(0.07f, 0.09f, 0.12f);

            EnsureVehiclePlate(vehicle, "VehiclePlateFront", new Vector3(plateX, plateY, plateZ), plateScale, plateColor, mountColor);
            EnsureVehiclePlate(vehicle, "VehiclePlateRear", new Vector3(-plateX, plateY, plateZ), plateScale, plateColor, mountColor);
        }

        private void EnsureVehiclePlate(Transform vehicle, string name, Vector3 localPosition, Vector3 scale, Color plateColor, Color mountColor)
        {
            var plate = vehicle.Find(name);
            if (plate == null)
                plate = FindVehicleDescendant(vehicle, name);
            if (plate == null)
                plate = CreateCube(name, vehicle, localPosition, scale, plateColor).transform;
            else if (plate.parent != vehicle)
                plate.SetParent(vehicle, false);

            RemoveDuplicateVehicleDescendants(vehicle, name, plate);
            plate.localPosition = localPosition;
            plate.localRotation = Quaternion.identity;
            plate.localScale = scale;
            var plateRenderer = plate.GetComponent<Renderer>();
            if (plateRenderer != null)
                plateRenderer.sharedMaterial = GetDecorMaterial(plateColor);

            string mountName = name + "Mount";
            Vector3 mountPosition = new Vector3(localPosition.x - Mathf.Sign(localPosition.x) * 0.018f, localPosition.y, localPosition.z);
            Vector3 mountScale = new Vector3(0.015f, 0.06f, 0.20f);
            var mount = vehicle.Find(mountName);
            if (mount == null)
                mount = FindVehicleDescendant(vehicle, mountName);
            if (mount == null)
                mount = CreateCube(mountName, vehicle, mountPosition, mountScale, mountColor).transform;
            else if (mount.parent != vehicle)
                mount.SetParent(vehicle, false);

            RemoveDuplicateVehicleDescendants(vehicle, mountName, mount);
            mount.localPosition = mountPosition;
            mount.localRotation = Quaternion.identity;
            mount.localScale = mountScale;
            var mountRenderer = mount.GetComponent<Renderer>();
            if (mountRenderer != null)
                mountRenderer.sharedMaterial = GetDecorMaterial(mountColor);
        }

        private void EnsureVehicleWheels(Transform vehicle, float bodyLength, float bodyWidth, float wheelX, bool isBus)
        {
            if (vehicle == null) return;

            RemoveLegacyVehicleWheelParts(vehicle);
            float wheelDiameter = isBus ? 0.30f : Mathf.Clamp(bodyLength * 0.14f, 0.23f, 0.28f);
            float wheelCenterY = wheelDiameter * 0.5f;
            float wheelDepth = isBus ? 0.14f : 0.12f;
            float sideOffset = Mathf.Max(bodyWidth * 0.56f, 0.40f);
            Color tireColor = new Color(0.025f, 0.028f, 0.035f);
            Color hubColor = isBus ? new Color(0.55f, 0.59f, 0.62f) : new Color(0.40f, 0.44f, 0.47f);

            EnsureVehicleWheel(vehicle, "WheelFront", wheelX, wheelCenterY, sideOffset, wheelDiameter, wheelDepth, 1f, tireColor, hubColor);
            EnsureVehicleWheel(vehicle, "WheelRear", -wheelX, wheelCenterY, sideOffset, wheelDiameter, wheelDepth, 1f, tireColor, hubColor);
            EnsureVehicleWheel(vehicle, "WheelFront_Opposite", wheelX, wheelCenterY, -sideOffset, wheelDiameter, wheelDepth, -1f, tireColor, hubColor);
            EnsureVehicleWheel(vehicle, "WheelRear_Opposite", -wheelX, wheelCenterY, -sideOffset, wheelDiameter, wheelDepth, -1f, tireColor, hubColor);
        }

        private void RemoveOrphanedLegacyWheelObjects()
        {
            if (visualRoot == null) return;

            foreach (var transform in visualRoot.GetComponentsInChildren<Transform>(true))
            {
                if (transform == null || IsUnderExteriorVehicle(transform)) continue;

                bool isLegacyPart = transform.name.StartsWith("Pave_") || transform.name == "Rim" || transform.name == "Hub";
                if (!isLegacyPart || IsUnderBikeRack(transform)) continue;

                transform.gameObject.SetActive(false);
                Destroy(transform.gameObject);
            }
        }

        private bool IsUnderExteriorVehicle(Transform transform)
        {
            var current = transform != null ? transform.parent : null;
            while (current != null)
            {
                if (current.name.StartsWith("Car_") || current.name.StartsWith("Van_") || current.name.StartsWith("Bus_"))
                    return true;
                current = current.parent;
            }

            return false;
        }

        private bool IsUnderBikeRack(Transform transform)
        {
            var current = transform != null ? transform.parent : null;
            while (current != null)
            {
                if (current.name == "BikeRack" || current.name.StartsWith("Bike_"))
                    return true;
                current = current.parent;
            }

            return false;
        }

        private void RemoveLegacyVehicleWheelParts(Transform vehicle)
        {
            if (vehicle == null) return;

            foreach (var child in vehicle.GetComponentsInChildren<Transform>(true))
            {
                if (child == vehicle) continue;
                if (!child.name.StartsWith("Pave_") && child.name != "Rim" && child.name != "Hub") continue;

                child.gameObject.SetActive(false);
                Destroy(child.gameObject);
            }
        }

        private void EnsureVehicleWheel(Transform vehicle, string name, float x, float y, float z, float diameter, float depth, float sideSign, Color tireColor, Color hubColor)
        {
            if (vehicle == null) return;

            var wheel = vehicle.Find(name);
            if (wheel == null)
                wheel = FindVehicleDescendant(vehicle, name);
            if (wheel == null)
                wheel = CreateCube(name, vehicle, new Vector3(x, y, z), Vector3.one, tireColor).transform;
            else if (wheel.parent != vehicle)
                wheel.SetParent(vehicle, false);

            RemoveDuplicateVehicleDescendants(vehicle, name, wheel);
            wheel.localPosition = new Vector3(x, y, z);
            wheel.localRotation = Quaternion.identity;
            wheel.localScale = Vector3.one;
            var legacyRenderer = wheel.GetComponent<Renderer>();
            if (legacyRenderer != null)
                legacyRenderer.enabled = false;

            var pivot = wheel.Find("WheelPivot");
            if (pivot == null)
            {
                pivot = new GameObject("WheelPivot").transform;
                pivot.SetParent(wheel, false);
            }

            for (int i = wheel.childCount - 1; i >= 0; i--)
            {
                var child = wheel.GetChild(i);
                if (child != pivot)
                {
                    child.gameObject.SetActive(false);
                    Destroy(child.gameObject);
                }
            }

            pivot.localPosition = Vector3.zero;
            pivot.localRotation = Quaternion.identity;
            pivot.localScale = Vector3.one;

            var core = pivot.Find("WheelCore");
            if (core == null)
                core = CreateCube("WheelCore", pivot, Vector3.zero, Vector3.one, tireColor).transform;

            var hub = pivot.Find("WheelHub");
            if (hub == null)
                hub = CreateCube("WheelHub", pivot, Vector3.zero, Vector3.one, hubColor).transform;

            var bolt = pivot.Find("WheelBolt");
            if (bolt == null)
                bolt = CreateCube("WheelBolt", pivot, Vector3.zero, Vector3.one, new Color(0.05f, 0.06f, 0.07f)).transform;

            for (int i = pivot.childCount - 1; i >= 0; i--)
            {
                var child = pivot.GetChild(i);
                if (child != core && child != hub && child != bolt)
                {
                    child.gameObject.SetActive(false);
                    Destroy(child.gameObject);
                }
            }

            core.localPosition = Vector3.zero;
            core.localRotation = Quaternion.identity;
            core.localScale = new Vector3(diameter, diameter, depth);
            SetVehicleWheelMaterial(core, tireColor);

            hub.localPosition = Vector3.zero;
            hub.localRotation = Quaternion.identity;
            hub.localScale = new Vector3(diameter * 0.55f, diameter * 0.55f, depth * 0.80f);
            SetVehicleWheelMaterial(hub, hubColor);

            bolt.localPosition = new Vector3(0f, 0f, sideSign * depth * 0.41f);
            bolt.localRotation = Quaternion.identity;
            bolt.localScale = new Vector3(diameter * 0.12f, diameter * 0.12f, depth * 0.06f);
            SetVehicleWheelMaterial(bolt, new Color(0.05f, 0.06f, 0.07f));
        }

        private void SetVehicleWheelMaterial(Transform part, Color color)
        {
            if (part == null) return;

            var renderer = part.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = GetDecorMaterial(color);
        }

        private void EnsureVehicleMirrors(Transform vehicle, Vector3 cabinPosition, Vector3 cabinSize, float bodyWidth, bool isBus)
        {
            if (vehicle == null) return;

            float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
            float mirrorX = cabinFrontX + (isBus ? 0.02f : 0.015f);
            float mirrorY = cabinPosition.y + cabinSize.y * 0.12f;
            Vector3 housingScale = isBus ? new Vector3(0.045f, 0.075f, 0.11f) : new Vector3(0.040f, 0.060f, 0.085f);
            float outerBodyEdge = Mathf.Max(Mathf.Abs(bodyWidth), Mathf.Abs(cabinSize.z)) * 0.5f;
            float mirrorZ = outerBodyEdge + housingScale.z * 0.5f + 0.018f;

            EnsureVehicleMirror(vehicle, "Mirror_Left", mirrorX, mirrorY, -mirrorZ, -1f, housingScale);
            EnsureVehicleMirror(vehicle, "Mirror_Right", mirrorX, mirrorY, mirrorZ, 1f, housingScale);
        }

        private void EnsureVehicleMirror(Transform vehicle, string name, float x, float y, float z, float sideSign, Vector3 housingScale)
        {
            var mirror = vehicle.Find(name);
            if (mirror == null)
            {
                var nestedMirror = FindVehicleDescendant(vehicle, name);
                if (nestedMirror != null)
                {
                    mirror = nestedMirror;
                    mirror.SetParent(vehicle, false);
                }
                else
                {
                    mirror = new GameObject(name).transform;
                    mirror.SetParent(vehicle, false);
                }
            }

            RemoveDuplicateVehicleDescendants(vehicle, name, mirror);
            mirror.localPosition = new Vector3(x, y, z);
            mirror.localRotation = Quaternion.identity;
            mirror.localScale = Vector3.one;

            var legacyRenderer = mirror.GetComponent<Renderer>();
            if (legacyRenderer != null)
                legacyRenderer.enabled = false;

            Color dark = new Color(0.07f, 0.08f, 0.09f);

            float reach = housingScale.z * 0.5f + 0.018f;
            var arm = mirror.Find("Arm");
            if (arm == null)
                arm = CreateCube("Arm", mirror, new Vector3(0f, 0f, -sideSign * reach * 0.5f), new Vector3(0.025f, 0.025f, reach), dark).transform;
            arm.localPosition = new Vector3(0f, 0f, -sideSign * reach * 0.5f);
            arm.localRotation = Quaternion.identity;
            arm.localScale = new Vector3(0.025f, 0.025f, reach);
            SetVehicleMirrorMaterial(arm, dark);
            RemoveDuplicateMirrorParts(mirror, "Arm", arm);

            var housing = mirror.Find("Housing");
            if (housing == null)
                housing = CreateCube("Housing", mirror, Vector3.zero, housingScale, dark).transform;
            housing.localPosition = Vector3.zero;
            housing.localRotation = Quaternion.identity;
            housing.localScale = housingScale;
            SetVehicleMirrorMaterial(housing, dark);
            RemoveDuplicateMirrorParts(mirror, "Housing", housing);

            Vector3 glassPosition = new Vector3(-housingScale.x * 0.32f, 0f, sideSign * housingScale.z * 0.52f);
            Vector3 glassScale = new Vector3(0.010f, housingScale.y * 0.62f, housingScale.z * 0.64f);
            var glass = mirror.Find("Glass");
            if (glass == null)
                glass = CreateCube("Glass", mirror, glassPosition, glassScale, new Color(0.18f, 0.38f, 0.48f)).transform;
            glass.localPosition = glassPosition;
            glass.localRotation = Quaternion.Euler(0f, -20f * sideSign, 0f);
            glass.localScale = glassScale;
            SetVehicleMirrorMaterial(glass, new Color(0.18f, 0.38f, 0.48f));
            RemoveDuplicateMirrorParts(mirror, "Glass", glass);
        }

        private void RemoveDuplicateMirrorParts(Transform mirror, string name, Transform keep)
        {
            if (mirror == null) return;

            foreach (var child in mirror.GetComponentsInChildren<Transform>(true))
            {
                if (child != mirror && child != keep && child.name == name)
                {
                    child.gameObject.SetActive(false);
                    Destroy(child.gameObject);
                }
            }
        }

        private void SetVehicleMirrorMaterial(Transform part, Color color)
        {
            if (part == null) return;

            var renderer = part.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = GetDecorMaterial(color);
        }

        private Transform FindVehicleDescendant(Transform vehicle, string name)
        {
            if (vehicle == null) return null;

            foreach (var child in vehicle.GetComponentsInChildren<Transform>(true))
            {
                if (child != vehicle && child.name == name)
                    return child;
            }

            return null;
        }

        private void RemoveDuplicateVehicleDescendants(Transform vehicle, string name, Transform keep)
        {
            if (vehicle == null) return;

            foreach (var child in vehicle.GetComponentsInChildren<Transform>(true))
            {
                if (child != vehicle && child != keep && child.name == name)
                    Destroy(child.gameObject);
            }
        }

        private void EnsureVehicleExhaust(Transform vehicle, float rearX, float bodyWidth)
        {
            if (vehicle == null) return;

            float exhaustSide = Mathf.Max(bodyWidth * 0.28f, 0.18f);
            var exhaust = vehicle.Find("Exhaust");
            if (exhaust == null)
            {
                exhaust = new GameObject("Exhaust").transform;
                exhaust.SetParent(vehicle, false);
            }

            exhaust.localPosition = new Vector3(rearX - 0.10f, 0.11f, exhaustSide * 0.82f);
            exhaust.localRotation = Quaternion.identity;
            exhaust.localScale = Vector3.one;

            var pipe = exhaust.Find("ExhaustPipe");
            if (pipe == null)
                pipe = CreateCube("ExhaustPipe", exhaust, new Vector3(0.06f, 0f, 0f), new Vector3(0.19f, 0.05f, 0.05f), new Color(0.16f, 0.17f, 0.18f)).transform;
            else
            {
                pipe.localPosition = new Vector3(0.06f, 0f, 0f);
                pipe.localScale = new Vector3(0.19f, 0.05f, 0.05f);
            }
            SetVehicleMirrorMaterial(pipe, new Color(0.16f, 0.17f, 0.18f));

            var rim = exhaust.Find("ExhaustRim");
            if (rim == null)
                rim = CreateCube("ExhaustRim", exhaust, new Vector3(-0.06f, 0f, 0f), new Vector3(0.02f, 0.065f, 0.065f), new Color(0.34f, 0.36f, 0.38f)).transform;
            else
            {
                rim.localPosition = new Vector3(-0.06f, 0f, 0f);
                rim.localScale = new Vector3(0.02f, 0.065f, 0.065f);
            }
            SetVehicleMirrorMaterial(rim, new Color(0.34f, 0.36f, 0.38f));

            var particles = exhaust.Find("ExhaustParticles");
            ParticleSystem particleSystem;
            if (particles == null)
            {
                var particleObject = new GameObject("ExhaustParticles");
                particleObject.transform.SetParent(exhaust, false);
                particleObject.transform.localPosition = new Vector3(-0.11f, 0f, 0f);
                particleObject.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
                particleSystem = particleObject.AddComponent<ParticleSystem>();
            }
            else
            {
                particleSystem = particles.GetComponent<ParticleSystem>();
                if (particleSystem == null)
                    particleSystem = particles.gameObject.AddComponent<ParticleSystem>();
                particles.localPosition = new Vector3(-0.11f, 0f, 0f);
                particles.localRotation = Quaternion.Euler(0f, -90f, 0f);
            }

            ConfigureExhaustParticles(particleSystem);
        }

        private void ConfigureExhaustParticles(ParticleSystem particles)
        {
            if (particles == null) return;

            var main = particles.main;
            main.loop = true;
            main.playOnAwake = true;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.maxParticles = 24;
            main.startLifetime = new ParticleSystem.MinMaxCurve(0.9f, 1.7f);
            main.startSpeed = new ParticleSystem.MinMaxCurve(0.05f, 0.16f);
            main.startSize = new ParticleSystem.MinMaxCurve(0.045f, 0.10f);
            main.startColor = new ParticleSystem.MinMaxGradient(new Color(0.16f, 0.15f, 0.14f, 0.28f), new Color(0.42f, 0.40f, 0.37f, 0.12f));
            main.gravityModifier = -0.015f;

            var emission = particles.emission;
            emission.enabled = true;
            emission.rateOverTime = new ParticleSystem.MinMaxCurve(1.8f, 3.2f);
            emission.rateOverDistance = new ParticleSystem.MinMaxCurve(0.8f, 1.5f);

            var shape = particles.shape;
            shape.enabled = true;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle = 9f;
            shape.radius = 0.025f;
            shape.length = 0.02f;

            var velocity = particles.velocityOverLifetime;
            velocity.enabled = true;
            velocity.space = ParticleSystemSimulationSpace.Local;
            velocity.x = new ParticleSystem.MinMaxCurve(-0.005f, 0.005f);
            velocity.y = new ParticleSystem.MinMaxCurve(0.015f, 0.05f);
            velocity.z = new ParticleSystem.MinMaxCurve(0.01f, 0.04f);

            var collision = particles.collision;
            collision.enabled = false;
            var trigger = particles.trigger;
            trigger.enabled = false;

            var renderer = particles.GetComponent<ParticleSystemRenderer>();
            renderer.renderMode = ParticleSystemRenderMode.Billboard;
            var currentMaterial = renderer.sharedMaterial;
            if (currentMaterial == null || !currentMaterial.name.Contains("ExteriorExhaustMaterial"))
                renderer.material = CreateExhaustMaterial();
            if (!particles.isPlaying)
                particles.Play();
        }

        private Material CreateExhaustMaterial()
        {
            var shader = Shader.Find("Universal Render Pipeline/Particles/Unlit");
            if (shader == null)
                shader = Shader.Find("Universal Render Pipeline/Unlit");
            if (shader == null)
                shader = Shader.Find("Sprites/Default");
            if (shader == null) return null;

            var material = new Material(shader);
            material.name = "ExteriorExhaustMaterial";
            Color color = new Color(0.30f, 0.28f, 0.25f, 0.34f);
            material.color = color;
            if (material.HasProperty("_BaseColor")) material.SetColor("_BaseColor", color);
            if (material.HasProperty("_Surface")) material.SetFloat("_Surface", 1f);
            if (material.HasProperty("_ZWrite")) material.SetFloat("_ZWrite", 0f);
            material.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            material.renderQueue = 3000;
            return material;
        }

        private Light EnsureHeadlightLight(GameObject bulb)
        {
            if (bulb == null) return null;

            var renderer = bulb.GetComponent<MeshRenderer>();
            if (renderer != null)
            {
                var material = renderer.material;
                if (material.HasProperty("_EmissionColor"))
                {
                    material.SetColor("_EmissionColor", Color.black);
                    material.DisableKeyword("_EMISSION");
                }
            }

            string lightName = "VehicleHeadlight_" + bulb.name.Replace("LightFront_", string.Empty);
            Light keep = null;
            foreach (var light in bulb.GetComponentsInChildren<Light>(true))
            {
                if (light.name == lightName || light.name.StartsWith("VehicleHeadlight_"))
                {
                    keep = light;
                    break;
                }
            }

            foreach (var light in bulb.GetComponentsInChildren<Light>(true))
            {
                if (keep == null && light.name == lightName)
                    keep = light;
                else if (light != keep)
                    Destroy(light.gameObject);
            }

            if (keep != null)
            {
                keep.name = lightName;
                if (keep.transform.parent != bulb.transform)
                    keep.transform.SetParent(bulb.transform, false);
            }

            if (keep == null)
            {
                var lightObject = new GameObject(lightName);
                lightObject.transform.SetParent(bulb.transform, false);
                keep = lightObject.AddComponent<Light>();
            }

            keep.transform.localPosition = Vector3.zero;
            keep.transform.localRotation = Quaternion.Euler(15f, 90f, 0f);
            keep.type = LightType.Spot;
            keep.range = 5.5f;
            keep.spotAngle = 42f;
            keep.innerSpotAngle = 24f;
            keep.intensity = 2.4f;
            keep.color = new Color(1f, 0.86f, 0.56f);
            keep.shadows = LightShadows.None;
            var timeOfDay = ResolveTimeOfDayController();
            keep.enabled = timeOfDay == null || timeOfDay.CurrentMode != TimeOfDayMode.Day;
            return keep;
        }

        private void BuildPedestrians()
        {
            CreatePedestrian("Pedestrian_A", new Vector3(-8.8f, 0.04f, InnerSidewalkCenterZ), 1, 0.72f, 0f);
            CreatePedestrian("Pedestrian_B", new Vector3(3.4f, 0.04f, InnerSidewalkCenterZ + 0.35f), -1, 0.62f, 1.8f);
            CreatePedestrian("Pedestrian_C", new Vector3(7.8f, 0.04f, OuterSidewalkCenterZ), -1, 0.78f, 3.1f);
        }

        private void CreatePedestrian(string name, Vector3 position, int direction, float speed, float phase)
        {
            var pedestrian = new GameObject(name);
            pedestrian.transform.SetParent(visualRoot, false);
            pedestrian.transform.localPosition = position;
            pedestrian.transform.localScale = Vector3.one * 1.2f;

            bool isFemale = Random.value < 0.5f;
            var model = ModelGenerator.CreateChibiCharacter(false, isFemale);
            model.name = "ChibiChar";
            EnsurePedestrianGraphicDetails(model, isFemale);
            model.transform.SetParent(pedestrian.transform, false);
            model.transform.localRotation = Quaternion.Euler(0f, direction < 0 ? 270f : 90f, 0f);
            RemoveColliders(model);
            RemoveOcclusionTarget(model);

            var animator = pedestrian.AddComponent<ElectronicsRepairTycoon.Systems.CharacterAnimator3D>();
            animator.State = ElectronicsRepairTycoon.Systems.CharAnimState.Walk;
            animator.Speed = 1.1f;

            var mover = pedestrian.AddComponent<ExteriorPedestrian>();
            mover.Configure(speed, direction, RoadMinX, RoadMaxX, phase);
        }

        private void EnsureExistingPedestrianGraphicDetails()
        {
            if (visualRoot == null) return;

            foreach (string name in new[] { "Pedestrian_A", "Pedestrian_B", "Pedestrian_C" })
            {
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
                Destroy(collider);
        }

        private void RemoveOcclusionTarget(GameObject root)
        {
            var target = root.GetComponent<ElectronicsRepairTycoon.Systems.OcclusionTarget>();
            if (target != null)
                Destroy(target);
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
                Destroy(collider);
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
                Destroy(collider);
            return cube;
        }

        private void ConfigureExteriorRenderer(Renderer renderer, Vector3 scale)
        {
            if (renderer == null) return;

            renderer.allowOcclusionWhenDynamic = true;
            bool isSmallDetail = Mathf.Max(scale.x, Mathf.Max(scale.y, scale.z)) <= 0.35f || scale.x * scale.y * scale.z <= 0.02f;
            if (!isSmallDetail) return;

            renderer.shadowCastingMode = ShadowCastingMode.Off;
            renderer.receiveShadows = false;
        }
    }
}

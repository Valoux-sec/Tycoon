using UnityEngine;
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

        private enum VehicleType
        {
            Family,
            Sport,
            Van,
            Bus
        }

        private Transform visualRoot;
        private float trafficLightTimer;
        private int trafficLightPhase = -1;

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
                EnsureExpandedExterior();
                EnsureStreetLights();
                EnsureExistingVehicleHeadlights();
                RegisterExistingStreetLights();
                RegisterExistingVehicleHeadlights();
                RegisterExistingWindowLights();
                return;
            }

            visualRoot = transform.Find(RootName);
            if (visualRoot != null)
            {
                visualRoot.localPosition = new Vector3(0f, 0f, ExteriorOffsetZ);
                EnsureExpandedExterior();
                EnsureStreetLights();
                EnsureExistingVehicleHeadlights();
                RegisterExistingStreetLights();
                RegisterExistingVehicleHeadlights();
                RegisterExistingWindowLights();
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
        }

        private void EnsureStreetLights()
        {
            if (visualRoot == null) return;

            for (int i = -1; i <= 1; i += 2)
            {
                var lampHead = visualRoot.Find("LampHead_" + i);
                if (lampHead != null)
                    CreateStreetLight(lampHead.gameObject, i);
            }
        }

        private void RegisterExistingStreetLights()
        {
            var timeOfDay = TimeOfDayController.Instance;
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

                var body = vehicle.Find("Body");
                if (body == null) continue;

                float bodyLength = Mathf.Abs(body.localScale.x);
                float bodyWidth = Mathf.Abs(body.localScale.z);
                float bodyY = body.localPosition.y;
                float frontX = bodyLength * 0.5f + 0.08f;
                float rearX = -bodyLength * 0.5f - 0.06f;
                float lightY = bodyY + 0.05f;
                float sideOffset = Mathf.Max(bodyWidth * 0.36f, 0.22f);

                EnsureVehicleLight(vehicle, "LightFront_Left", new Vector3(frontX, lightY, -sideOffset), true);
                EnsureVehicleLight(vehicle, "LightFront_Right", new Vector3(frontX, lightY, sideOffset), true);
                EnsureVehicleLight(vehicle, "LightRear_Left", new Vector3(rearX, lightY, -sideOffset), false);
                EnsureVehicleLight(vehicle, "LightRear_Right", new Vector3(rearX, lightY, sideOffset), false);
                EnsureVehicleExhaust(vehicle, rearX, bodyWidth);
            }
        }

        private void RegisterExistingVehicleHeadlights()
        {
            var timeOfDay = TimeOfDayController.Instance;
            if (timeOfDay == null || visualRoot == null) return;

            foreach (var light in visualRoot.GetComponentsInChildren<Light>(true))
            {
                if (!light.name.StartsWith("VehicleHeadlight_")) continue;

                var bulb = light.transform.parent != null
                    ? light.transform.parent.GetComponent<Renderer>()
                    : null;
                timeOfDay.RegisterVehicleHeadlight(light, bulb);
            }
        }

        private void RegisterExistingWindowLights()
        {
            var timeOfDay = TimeOfDayController.Instance;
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

            var timeOfDay = TimeOfDayController.Instance;
            if (timeOfDay != null)
                timeOfDay.RegisterStreetLight(light);
        }

        private void BuildGroundAndRoad()
        {
            CreateCube("ExteriorGround", new Vector3(0f, -0.12f, -8.55f), new Vector3(ExteriorWidth, 0.12f, 12.00f), new Color(0.30f, 0.38f, 0.34f));
            CreateCube("Road", new Vector3(0f, 0.005f, RoadCenterZ), new Vector3(ExteriorWidth, 0.04f, RoadDepth), new Color(0.075f, 0.09f, 0.11f));
            CreateCube("InnerSidewalk", new Vector3(0f, 0.04f, InnerSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.62f, 0.63f, 0.60f));
            CreateCube("OuterSidewalk", new Vector3(0f, 0.04f, OuterSidewalkCenterZ), new Vector3(ExteriorWidth, 0.08f, 1.40f), new Color(0.56f, 0.58f, 0.56f));

            var centerMarkMaterial = ModelGenerator.NewMat(new Color(0.88f, 0.74f, 0.28f), 0f);
            CreateRoadMarking("CenterLine_A", -5.2f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_B", 0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_C", 5.2f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_D", -10.4f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_E", 10.4f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_F", -16.0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);
            CreateRoadMarking("CenterLine_G", 16.0f, RoadCenterZ, centerMarkMaterial, 3.6f, 0.055f);

            var laneMarkMaterial = ModelGenerator.NewMat(new Color(0.82f, 0.84f, 0.80f), 0f);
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

            var edgeMaterial = ModelGenerator.NewMat(new Color(0.72f, 0.74f, 0.70f), 0f);
            CreateRoadMarking("RoadEdge_Inner", 0f, InnerRoadEdgeZ, edgeMaterial, 22f, 0.045f);
            CreateRoadMarking("RoadEdge_Outer", 0f, OuterRoadEdgeZ, edgeMaterial, 22f, 0.045f);

            var crossingMaterial = ModelGenerator.NewMat(new Color(0.94f, 0.94f, 0.88f), 0f);
            for (int i = -4; i <= 4; i++)
                CreateCrosswalkStripe("Crossing_" + i, i * 0.55f, crossingMaterial);

            CreateCube("CrossingRamp_Inner", new Vector3(0f, 0.07f, InnerRoadEdgeZ - 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.48f, 0.54f, 0.52f));
            CreateCube("CrossingRamp_Outer", new Vector3(0f, 0.07f, OuterRoadEdgeZ + 0.10f), new Vector3(3.20f, 0.08f, 0.22f), new Color(0.44f, 0.50f, 0.48f));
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
            var edgeMaterial = ModelGenerator.NewMat(new Color(0.72f, 0.74f, 0.70f), 0f);
            EnsureRoadMarking("RoadEdge_Inner", 0f, InnerRoadEdgeZ, edgeMaterial, ExteriorWidth, 0.045f);
            EnsureRoadMarking("RoadEdge_Outer", 0f, OuterRoadEdgeZ, edgeMaterial, ExteriorWidth, 0.045f);

            var crossingMaterial = ModelGenerator.NewMat(new Color(0.94f, 0.94f, 0.88f), 0f);
            for (int i = -4; i <= 4; i++)
                EnsureCrosswalkStripe("Crossing_" + i, i * 0.55f, crossingMaterial);

            SetCrossingRamp("CrossingRamp_Inner", InnerRoadEdgeZ - 0.10f);
            SetCrossingRamp("CrossingRamp_Outer", OuterRoadEdgeZ + 0.10f);
            EnsureParkingMarkings();
            BuildAdditionalStreetDecor();
        }

        private void EnsureParkingMarkings()
        {
            var parkingMaterial = ModelGenerator.NewMat(new Color(0.92f, 0.92f, 0.84f), 0f);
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
            CreateCube(name, new Vector3(0f, 0.038f, RoadCenterZ + zOffset), new Vector3(3.20f, 0.014f, 0.22f), material);
        }

        private void EnsureCrosswalkStripe(string name, float zOffset, Material material)
        {
            var stripe = visualRoot.Find(name);
            if (stripe == null)
            {
                CreateCrosswalkStripe(name, zOffset, material);
                return;
            }

            stripe.localPosition = new Vector3(0f, 0.038f, RoadCenterZ + zOffset);
            stripe.localScale = new Vector3(3.20f, 0.014f, 0.22f);
        }

        private void SetCrossingRamp(string name, float z)
        {
            var ramp = visualRoot.Find(name);
            if (ramp == null) return;

            ramp.localPosition = new Vector3(0f, 0.07f, z);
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
            EnsureTree("DecorTree_Left", new Vector3(-11.8f, 0f, -12.35f), new Color(0.18f, 0.42f, 0.22f));
            EnsureTree("DecorTree_Right", new Vector3(11.8f, 0f, -12.35f), new Color(0.22f, 0.48f, 0.24f));
            EnsureTree("DecorTree_FarLeft", new Vector3(-14.0f, 0f, -12.10f), new Color(0.24f, 0.50f, 0.27f));
            EnsureTree("DecorTree_FarRight", new Vector3(14.0f, 0f, -12.10f), new Color(0.16f, 0.38f, 0.20f));
            EnsureTree("DecorTree_OuterLeft", new Vector3(-18.0f, 0f, -12.15f), new Color(0.20f, 0.44f, 0.23f));
            EnsureTree("DecorTree_OuterRight", new Vector3(18.0f, 0f, -12.15f), new Color(0.17f, 0.40f, 0.21f));
            EnsureParkingMarkings();
            EnsureTrafficLights();
            EnsureBusStop();
            EnsureStreetAccessories();
        }

        private void EnsureTrafficLights()
        {
            var inner = visualRoot.Find("TrafficLight_Inner");
            if (inner == null)
                CreateTrafficLight("TrafficLight_Inner", new Vector3(-2.35f, 0f, InnerSidewalkCenterZ - 0.18f), 90f);
            else
                inner.localRotation = Quaternion.Euler(0f, 90f, 0f);

            var outer = visualRoot.Find("TrafficLight_Outer");
            if (outer == null)
                CreateTrafficLight("TrafficLight_Outer", new Vector3(2.35f, 0f, OuterSidewalkCenterZ + 0.12f), -90f);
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
            CreateCube("Rail", rack.transform, new Vector3(0f, 0.34f, 0f), new Vector3(1.60f, 0.08f, 0.08f), metal);
            for (int i = -1; i <= 1; i++)
                CreateBike("Bike_" + i, rack.transform, new Vector3(i * 0.58f, 0f, 0f), i < 0 ? new Color(0.12f, 0.38f, 0.72f) : new Color(0.82f, 0.22f, 0.16f));
        }

        private void CreateBike(string name, Transform parent, Vector3 position, Color color)
        {
            var bike = new GameObject(name);
            bike.transform.SetParent(parent, false);
            bike.transform.localPosition = position;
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
            CreateAnnexBuilding("Annex_Cafe", new Vector3(-5.4f, 0f, -12.80f), new Color(0.62f, 0.24f, 0.18f), new Color(0.95f, 0.68f, 0.28f), new Color(0.16f, 0.10f, 0.08f));
            CreateAnnexBuilding("Annex_Bookshop", new Vector3(5.3f, 0f, -12.80f), new Color(0.18f, 0.34f, 0.52f), new Color(0.86f, 0.78f, 0.48f), new Color(0.08f, 0.12f, 0.18f));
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
        }

        private void BuildStreetFurniture()
        {
            for (int i = -1; i <= 1; i += 2)
            {
                float x = i * 3.1f;
                CreateCube("LampPost_" + i, new Vector3(x, 0.9f, InnerSidewalkCenterZ), new Vector3(0.10f, 1.75f, 0.10f), new Color(0.12f, 0.15f, 0.18f));
                CreateCube("LampArm_" + i, new Vector3(x, 1.76f, InnerSidewalkCenterZ - 0.18f), new Vector3(0.08f, 0.08f, 0.38f), new Color(0.12f, 0.15f, 0.18f));
                var lampHead = CreateCube("LampHead_" + i, new Vector3(x, 1.68f, InnerSidewalkCenterZ - 0.36f), new Vector3(0.24f, 0.14f, 0.24f), new Color(0.93f, 0.78f, 0.39f));
                CreateStreetLight(lampHead, i);

                CreateCube("LampBase_" + i, new Vector3(x, 0.10f, InnerSidewalkCenterZ), new Vector3(0.34f, 0.12f, 0.34f), new Color(0.10f, 0.12f, 0.14f));
            }

        }

        private void BuildTraffic()
        {
            CreateVehicle("Car_Family", new Vector3(-7.4f, 0.20f, ForwardLaneNearZ), new Color(0.10f, 0.34f, 0.72f), 1, 1.15f, ForwardLaneNearZ, VehicleType.Family);
            CreateVehicle("Car_Sport", new Vector3(1.8f, 0.20f, ForwardLaneFarZ), new Color(0.86f, 0.56f, 0.10f), 1, 1.20f, ForwardLaneFarZ, VehicleType.Sport);
            CreateVehicle("Van_Service", new Vector3(6.8f, 0.20f, ReverseLaneNearZ), new Color(0.72f, 0.13f, 0.13f), -1, 0.95f, ReverseLaneNearZ, VehicleType.Van);
            CreateVehicle("Bus_City", new Vector3(-2.3f, 0.20f, ReverseLaneFarZ), new Color(0.12f, 0.48f, 0.28f), -1, 0.78f, ReverseLaneFarZ, VehicleType.Bus);
        }

        private void CreateVehicle(string name, Vector3 position, Color bodyColor, int direction, float speed, float laneZ, VehicleType type)
        {
            Vector3 bodySize;
            Vector3 cabinPosition;
            Vector3 cabinSize;
            float bodyY;
            float frontX;
            float rearX;
            float wheelX;
            float vehicleLength;
            float wheelHeight;
            Color windowColor = new Color(0.08f, 0.20f, 0.27f);

            switch (type)
            {
                case VehicleType.Sport:
                    bodySize = new Vector3(1.70f, 0.20f, 0.74f);
                    cabinPosition = new Vector3(-0.18f, 0.39f, 0f);
                    cabinSize = new Vector3(0.68f, 0.20f, 0.52f);
                    bodyY = 0.16f;
                    frontX = 0.90f;
                    rearX = -0.90f;
                    wheelX = 0.55f;
                    vehicleLength = 2.00f;
                    wheelHeight = 0.08f;
                    break;
                case VehicleType.Van:
                    bodySize = new Vector3(1.95f, 0.50f, 0.82f);
                    cabinPosition = new Vector3(0.42f, 0.62f, 0f);
                    cabinSize = new Vector3(0.62f, 0.34f, 0.74f);
                    bodyY = 0.38f;
                    frontX = 1.03f;
                    rearX = -1.03f;
                    wheelX = 0.66f;
                    vehicleLength = 2.30f;
                    wheelHeight = 0.12f;
                    break;
                case VehicleType.Bus:
                    bodySize = new Vector3(3.20f, 0.72f, 0.90f);
                    cabinPosition = new Vector3(0f, 0.78f, 0f);
                    cabinSize = new Vector3(2.82f, 0.30f, 0.84f);
                    bodyY = 0.52f;
                    frontX = 1.70f;
                    rearX = -1.70f;
                    wheelX = 1.12f;
                    vehicleLength = 3.50f;
                    wheelHeight = 0.14f;
                    windowColor = new Color(0.06f, 0.24f, 0.30f);
                    break;
                default:
                    bodySize = new Vector3(1.55f, 0.28f, 0.72f);
                    cabinPosition = new Vector3(-0.08f, 0.46f, 0f);
                    cabinSize = new Vector3(0.78f, 0.28f, 0.58f);
                    bodyY = 0.20f;
                    frontX = 0.84f;
                    rearX = -0.84f;
                    wheelX = 0.48f;
                    vehicleLength = 1.80f;
                    wheelHeight = 0.08f;
                    break;
            }

            var vehicle = new GameObject(name);
            vehicle.transform.SetParent(visualRoot, false);
            vehicle.transform.localPosition = position;
            vehicle.transform.localScale = Vector3.one;
            vehicle.transform.localRotation = Quaternion.Euler(0f, direction < 0 ? 180f : 0f, 0f);

            CreateCube("Body", vehicle.transform, new Vector3(0f, bodyY, 0f), bodySize, bodyColor);
            CreateCube("LowerTrim", vehicle.transform, new Vector3(0f, 0.08f, 0f), new Vector3(bodySize.x * 0.96f, 0.08f, bodySize.z + 0.04f), new Color(0.10f, 0.11f, 0.13f));
            CreateCube("Cabin", vehicle.transform, cabinPosition, cabinSize, Color.Lerp(bodyColor, Color.white, 0.24f));

            if (type == VehicleType.Bus)
            {
                for (int i = -1; i <= 1; i++)
                    CreateCube("BusWindow_" + i, vehicle.transform, new Vector3(i * 0.92f, 0.80f, -0.46f), new Vector3(0.72f, 0.18f, 0.025f), windowColor);
            }
            else
            {
                CreateCube("WindowFront", vehicle.transform, new Vector3(cabinPosition.x + cabinSize.x * 0.25f, cabinPosition.y + 0.01f, -cabinSize.z * 0.52f), new Vector3(cabinSize.x * 0.34f, cabinSize.y * 0.58f, 0.025f), windowColor);
                CreateCube("WindowRear", vehicle.transform, new Vector3(cabinPosition.x - cabinSize.x * 0.25f, cabinPosition.y + 0.01f, -cabinSize.z * 0.52f), new Vector3(cabinSize.x * 0.34f, cabinSize.y * 0.58f, 0.025f), windowColor);
            }

            if (type == VehicleType.Sport)
                CreateCube("SportSpoiler", vehicle.transform, new Vector3(rearX + 0.10f, 0.35f, 0f), new Vector3(0.10f, 0.14f, 0.64f), Color.Lerp(bodyColor, Color.black, 0.22f));
            else if (type == VehicleType.Van)
                CreateCube("CargoPanel", vehicle.transform, new Vector3(-0.38f, 0.53f, -bodySize.z * 0.51f), new Vector3(0.82f, 0.24f, 0.025f), Color.Lerp(bodyColor, Color.black, 0.18f));

            CreateCube("FrontBumper", vehicle.transform, new Vector3(frontX, 0.18f, 0f), new Vector3(0.08f, 0.10f, bodySize.z + 0.04f), new Color(0.12f, 0.13f, 0.15f));
            CreateCube("RearBumper", vehicle.transform, new Vector3(rearX, 0.18f, 0f), new Vector3(0.08f, 0.10f, bodySize.z + 0.04f), new Color(0.12f, 0.13f, 0.15f));
            float sideOffset = Mathf.Max(bodySize.z * 0.36f, 0.22f);
            EnsureVehicleLight(vehicle.transform, "LightFront_Left", new Vector3(frontX, bodyY + 0.05f, -sideOffset), true);
            EnsureVehicleLight(vehicle.transform, "LightFront_Right", new Vector3(frontX, bodyY + 0.05f, sideOffset), true);
            EnsureVehicleLight(vehicle.transform, "LightRear_Left", new Vector3(rearX, bodyY + 0.05f, -sideOffset), false);
            EnsureVehicleLight(vehicle.transform, "LightRear_Right", new Vector3(rearX, bodyY + 0.05f, sideOffset), false);
            EnsureVehicleExhaust(vehicle.transform, rearX, bodySize.z);
            CreateCube("WheelFront", vehicle.transform, new Vector3(wheelX, wheelHeight, bodySize.z * 0.52f), new Vector3(type == VehicleType.Bus ? 0.38f : 0.28f, 0.12f, 0.08f), new Color(0.05f, 0.05f, 0.06f));
            CreateCube("WheelRear", vehicle.transform, new Vector3(-wheelX, wheelHeight, bodySize.z * 0.52f), new Vector3(type == VehicleType.Bus ? 0.38f : 0.28f, 0.12f, 0.08f), new Color(0.05f, 0.05f, 0.06f));

            var mover = vehicle.AddComponent<ExteriorTrafficVehicle>();
            mover.Configure(speed, direction, RoadMinX, RoadMaxX, laneZ, vehicleLength);
        }

        private void EnsureVehicleLight(Transform vehicle, string name, Vector3 localPosition, bool front)
        {
            if (vehicle == null) return;

            Color lensColor = front ? new Color(1f, 0.86f, 0.45f) : new Color(0.85f, 0.12f, 0.10f);
            Vector3 lensScale = front ? new Vector3(0.045f, 0.11f, 0.18f) : new Vector3(0.035f, 0.09f, 0.16f);
            var bulb = vehicle.Find(name);
            if (bulb == null)
            {
                bulb = CreateCube(name, vehicle, localPosition, lensScale, lensColor).transform;
            }
            else
            {
                bulb.localPosition = localPosition;
                bulb.localScale = lensScale;
                var renderer = bulb.GetComponent<MeshRenderer>();
                if (renderer != null)
                    SetVehicleLightMaterial(renderer, lensColor, front ? Color.black : new Color(0.18f, 0.015f, 0.01f));
            }

            var housing = vehicle.Find(name + "_Housing");
            if (housing == null)
            {
                housing = CreateCube(name + "_Housing", vehicle, localPosition + new Vector3(front ? -0.015f : 0.015f, 0f, 0f),
                    front ? new Vector3(0.07f, 0.15f, 0.27f) : new Vector3(0.055f, 0.13f, 0.24f),
                    new Color(0.06f, 0.07f, 0.08f)).transform;
            }
            else
            {
                housing.localPosition = localPosition + new Vector3(front ? -0.015f : 0.015f, 0f, 0f);
                housing.localScale = front ? new Vector3(0.07f, 0.15f, 0.27f) : new Vector3(0.055f, 0.13f, 0.24f);
            }

            if (front)
            {
                if (bulb.GetComponentInChildren<Light>(true) == null)
                    CreateHeadlightLight(bulb.gameObject);

                var timeOfDay = TimeOfDayController.Instance;
                if (timeOfDay != null)
                    timeOfDay.RegisterVehicleHeadlight(bulb.GetComponentInChildren<Light>(true), bulb.GetComponent<Renderer>());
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

            exhaust.localPosition = new Vector3(rearX - 0.08f, 0.14f, exhaustSide);
            exhaust.localRotation = Quaternion.identity;
            exhaust.localScale = Vector3.one;

            var pipe = exhaust.Find("ExhaustPipe");
            if (pipe == null)
                pipe = CreateCube("ExhaustPipe", exhaust, new Vector3(-0.10f, 0f, 0f), new Vector3(0.22f, 0.055f, 0.055f), new Color(0.16f, 0.17f, 0.18f)).transform;
            else
            {
                pipe.localPosition = new Vector3(-0.10f, 0f, 0f);
                pipe.localScale = new Vector3(0.22f, 0.055f, 0.055f);
            }

            var rim = exhaust.Find("ExhaustRim");
            if (rim == null)
                rim = CreateCube("ExhaustRim", exhaust, new Vector3(-0.205f, 0f, 0f), new Vector3(0.035f, 0.085f, 0.085f), new Color(0.34f, 0.36f, 0.38f)).transform;
            else
            {
                rim.localPosition = new Vector3(-0.205f, 0f, 0f);
                rim.localScale = new Vector3(0.035f, 0.085f, 0.085f);
            }

            var particles = exhaust.Find("ExhaustParticles");
            ParticleSystem particleSystem;
            if (particles == null)
            {
                var particleObject = new GameObject("ExhaustParticles");
                particleObject.transform.SetParent(exhaust, false);
                particleObject.transform.localPosition = new Vector3(-0.24f, 0f, 0f);
                particleObject.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
                particleSystem = particleObject.AddComponent<ParticleSystem>();
            }
            else
            {
                particleSystem = particles.GetComponent<ParticleSystem>();
                if (particleSystem == null)
                    particleSystem = particles.gameObject.AddComponent<ParticleSystem>();
                particles.localPosition = new Vector3(-0.24f, 0f, 0f);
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
            velocity.x = new ParticleSystem.MinMaxCurve(0.01f, 0.04f);
            velocity.y = new ParticleSystem.MinMaxCurve(0.015f, 0.05f);
            velocity.z = new ParticleSystem.MinMaxCurve(-0.01f, 0.01f);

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

        private void CreateHeadlightLight(GameObject bulb)
        {
            var material = bulb.GetComponent<MeshRenderer>().material;
            material.SetColor("_EmissionColor", Color.black);
            material.DisableKeyword("_EMISSION");

            var lightObject = new GameObject("VehicleHeadlight_" + bulb.name.Replace("LightFront_", string.Empty));
            lightObject.transform.SetParent(bulb.transform, false);
            lightObject.transform.localPosition = Vector3.zero;
            lightObject.transform.localRotation = Quaternion.Euler(15f, 90f, 0f);
            var light = lightObject.AddComponent<Light>();
            light.type = LightType.Spot;
            light.range = 5.5f;
            light.spotAngle = 42f;
            light.innerSpotAngle = 24f;
            light.intensity = 2.4f;
            light.color = new Color(1f, 0.86f, 0.56f);
            light.shadows = LightShadows.None;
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
            cube.GetComponent<MeshRenderer>().material = ModelGenerator.NewMat(color, 0f);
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
            cube.GetComponent<MeshRenderer>().material = material;
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
                Destroy(collider);
            return cube;
        }
    }
}

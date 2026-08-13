using System;
using UnityEngine;
using UnityEngine.Rendering;

namespace ElectronicsRepairTycoon.Systems.Exterior
{
    public enum VehicleType
    {
        Family,
        Sport,
        Van,
        Bus
    }

    public struct VehicleSpec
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

    public static class VehicleBuilder
    {
        public static VehicleSpec GetVehicleSpec(VehicleType type)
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
                        vehicleLength = 4.50f,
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

        public static GameObject Build(string name, VehicleType type, Color bodyColor, Func<Color, Material> materialProvider)
        {
            VehicleSpec spec = GetVehicleSpec(type);
            Vector3 cabinPosition = spec.CabinFinalPosition;
            float trimY = spec.BodyBottom - 0.04f;

            var vehicle = new GameObject(name);
            vehicle.transform.localScale = Vector3.one;
            vehicle.transform.localRotation = Quaternion.identity;

            CreateCube("Body", vehicle.transform, new Vector3(0f, spec.bodyY, 0f), spec.bodySize, bodyColor, materialProvider);
            CreateCube("LowerTrim", vehicle.transform, new Vector3(0f, trimY, 0f), new Vector3(spec.BodyLength * 0.96f, 0.08f, spec.BodyWidth + 0.04f), new Color(0.10f, 0.11f, 0.13f), materialProvider);
            CreateCube("Cabin", vehicle.transform, cabinPosition, spec.cabinSize, Color.Lerp(bodyColor, Color.white, 0.24f), materialProvider);

            BuildSideWindows(vehicle.transform, cabinPosition, spec.cabinSize, spec.windowColor, type, materialProvider);

            float sideOffset = Mathf.Max(spec.BodyWidth * 0.36f, 0.22f);
            float lightFrontX = spec.FrontX;
            float lightRearX = spec.RearX;
            BuildLight(vehicle.transform, "LightFront_Left", new Vector3(lightFrontX, spec.bodyY + 0.05f, -sideOffset), true, materialProvider);
            BuildLight(vehicle.transform, "LightFront_Right", new Vector3(lightFrontX, spec.bodyY + 0.05f, sideOffset), true, materialProvider);
            BuildLight(vehicle.transform, "LightRear_Left", new Vector3(lightRearX, spec.bodyY + 0.05f, -sideOffset), false, materialProvider);
            BuildLight(vehicle.transform, "LightRear_Right", new Vector3(lightRearX, spec.bodyY + 0.05f, sideOffset), false, materialProvider);
            BuildBumpers(vehicle.transform, spec.FrontX, spec.RearX, materialProvider);
            BuildExhaust(vehicle.transform, spec.RearX, spec.BodyWidth, materialProvider);
            BuildGraphicDetails(vehicle.transform, spec.bodySize, spec.bodyY, cabinPosition, spec.cabinSize, bodyColor, type, materialProvider);
            BuildPlates(vehicle.transform, spec.BodyLength, spec.bodyY, spec.BodyHeight, spec.BodyWidth, type == VehicleType.Bus, materialProvider);
            BuildWheels(vehicle.transform, spec.BodyLength, spec.BodyWidth, spec.wheelX, type == VehicleType.Bus, materialProvider);
            BuildMirrors(vehicle.transform, cabinPosition, spec.cabinSize, spec.BodyWidth, type == VehicleType.Bus, materialProvider);

            return vehicle;
        }

        private static void BuildSideWindows(Transform vehicle, Vector3 cabinPosition, Vector3 cabinSize, Color windowColor, VehicleType type, Func<Color, Material> mat)
        {
            if (vehicle == null || cabinSize.sqrMagnitude <= 0.001f) return;

            if (type == VehicleType.Bus)
            {
                for (int i = -1; i <= 1; i++)
                {
                    Vector3 position = new Vector3(i * 0.92f, cabinPosition.y, -(cabinSize.z * 0.5f + 0.012f));
                    Vector3 scale = new Vector3(0.72f, 0.18f, 0.025f);
                    CreateCube("BusWindow_" + i, vehicle, position, scale, windowColor, mat);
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
                CreateCube(frontName, vehicle, new Vector3(frontX, cabinPosition.y + 0.01f, windowZ), windowScale, windowColor, mat);
                CreateCube(rearName, vehicle, new Vector3(rearX, cabinPosition.y + 0.01f, windowZ), windowScale, windowColor, mat);
            }
        }

        private static void BuildGraphicDetails(Transform vehicle, Vector3 bodySize, float bodyY, Vector3 cabinPosition, Vector3 cabinSize, Color bodyColor, VehicleType type, Func<Color, Material> mat)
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

            CreateCube("VehicleSideStripe", vehicle, new Vector3(0f, bodyY + bodyHeight * 0.16f, -sideZ),
                new Vector3(bodyLength * 0.62f, 0.025f, 0.018f), accent, mat);
            CreateCube("VehicleRocker", vehicle, new Vector3(0f, bodyBottom + 0.055f, -sideZ - 0.002f),
                new Vector3(bodyLength * 0.72f, 0.02f, 0.02f), dark, mat);
            CreateCube("VehicleGrille", vehicle, new Vector3(bodyLength * 0.5f + 0.006f, bodyY - bodyHeight * 0.05f, 0f),
                new Vector3(0.02f, bodyHeight * 0.32f, bodyWidth * 0.40f), dark, mat);

            if (cabinSize.sqrMagnitude > 0.001f)
            {
                float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
                float cabinRearX = cabinPosition.x - cabinSize.x * 0.5f;
                float cabinGlassY = cabinPosition.y + cabinSize.y * 0.03f;
                float cabinRoofY = cabinPosition.y + cabinSize.y * 0.5f;
                float rake = type == VehicleType.Bus ? 14f : type == VehicleType.Sport ? 30f : 24f;
                float glassFactor = type == VehicleType.Bus ? 0.55f : 0.72f;
                float glassHeight = cabinSize.y * glassFactor / Mathf.Cos(rake * Mathf.Deg2Rad);

                var windshield = CreateCube("VehicleWindshield", vehicle, new Vector3(cabinFrontX + 0.012f, cabinGlassY, 0f),
                    new Vector3(0.022f, glassHeight, cabinSize.z * 0.80f), windowDark, mat);
                windshield.transform.localRotation = Quaternion.Euler(0f, 0f, rake);

                var rearWindow = CreateCube("VehicleRearWindow", vehicle, new Vector3(cabinRearX - 0.012f, cabinGlassY, 0f),
                    new Vector3(0.022f, glassHeight, cabinSize.z * 0.80f), windowDark, mat);
                rearWindow.transform.localRotation = Quaternion.Euler(0f, 0f, -rake);

                if (type == VehicleType.Sport)
                {
                    CreateCube("SportRacingStripe", vehicle, new Vector3(cabinPosition.x, cabinRoofY + 0.008f, 0f),
                        new Vector3(cabinSize.x * 0.95f, 0.010f, 0.08f), accent, mat);
                }
                else
                {
                    CreateCube("VehicleRoofPanel", vehicle, new Vector3(cabinPosition.x, cabinRoofY + 0.012f, 0f),
                        new Vector3(cabinSize.x * 0.70f, 0.02f, cabinSize.z * 0.70f), Color.Lerp(bodyColor, Color.black, 0.22f), mat);
                }

                if (type == VehicleType.Van)
                {
                    float rackY = cabinRoofY + 0.04f;
                    CreateCube("VanRoofBar_1", vehicle, new Vector3(cabinPosition.x + 0.30f, rackY, 0f),
                        new Vector3(0.05f, 0.03f, cabinSize.z * 0.85f), dark, mat);
                    CreateCube("VanRoofBar_2", vehicle, new Vector3(cabinPosition.x - 0.30f, rackY, 0f),
                        new Vector3(0.05f, 0.03f, cabinSize.z * 0.85f), dark, mat);
                }
            }

            if (type == VehicleType.Family)
            {
                float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
                float cabinRearX = cabinPosition.x - cabinSize.x * 0.5f;
                float bodyFrontX = bodyLength * 0.5f;
                float bodyRearX = -bodyLength * 0.5f;
                CreateCube("VehicleHood", vehicle, new Vector3((cabinFrontX + bodyFrontX) * 0.5f, bodyY + bodyHeight * 0.55f, 0f),
                    new Vector3(bodyFrontX - cabinFrontX, bodyHeight * 0.36f, bodyWidth * 0.84f), Color.Lerp(bodyColor, Color.black, 0.08f), mat);
                CreateCube("VehicleTrunk", vehicle, new Vector3((cabinRearX + bodyRearX) * 0.5f, bodyY + bodyHeight * 0.56f, 0f),
                    new Vector3(cabinRearX - bodyRearX, bodyHeight * 0.38f, bodyWidth * 0.84f), Color.Lerp(bodyColor, Color.black, 0.08f), mat);
            }
            else if (type == VehicleType.Sport)
            {
                float splitterY = bodyBottom - 0.02f;
                CreateCube("SportSplitter", vehicle, new Vector3(bodyLength * 0.5f + 0.02f, splitterY, 0f),
                    new Vector3(0.075f, 0.04f, bodyWidth * 0.86f), dark, mat);
                CreateCube("SportSkirt_L", vehicle, new Vector3(0f, splitterY, -(bodyWidth * 0.5f + 0.012f)),
                    new Vector3(bodyLength * 0.46f, 0.04f, 0.022f), dark, mat);
                CreateCube("SportSkirt_R", vehicle, new Vector3(0f, splitterY, bodyWidth * 0.5f + 0.012f),
                    new Vector3(bodyLength * 0.46f, 0.04f, 0.022f), dark, mat);

                float bodyTop = bodyY + bodyHeight * 0.5f;
                float spoilerX = -bodyLength * 0.5f + 0.10f;
                float spoilerY = bodyTop + 0.12f;
                CreateCube("SportSpoiler", vehicle, new Vector3(spoilerX, spoilerY, 0f),
                    new Vector3(0.12f, 0.05f, 0.62f), Color.Lerp(bodyColor, Color.black, 0.22f), mat);
                CreateCube("SportSpoilerStrut_L", vehicle, new Vector3(spoilerX, bodyTop + 0.06f, -0.18f),
                    new Vector3(0.03f, 0.12f, 0.03f), dark, mat);
                CreateCube("SportSpoilerStrut_R", vehicle, new Vector3(spoilerX, bodyTop + 0.06f, 0.18f),
                    new Vector3(0.03f, 0.12f, 0.03f), dark, mat);
            }
            else if (type == VehicleType.Van)
            {
                float fenderX = bodyLength * 0.34f;
                float fenderY = bodyBottom + 0.10f;
                float fenderZ = bodyWidth * 0.55f;
                Vector3 fenderScale = new Vector3(0.26f, 0.16f, 0.07f);
                Color fenderColor = Color.Lerp(bodyColor, Color.black, 0.10f);
                CreateCube("VanFender_FL", vehicle, new Vector3(fenderX, fenderY, -fenderZ), fenderScale, fenderColor, mat);
                CreateCube("VanFender_FR", vehicle, new Vector3(fenderX, fenderY, fenderZ), fenderScale, fenderColor, mat);
                CreateCube("VanFender_RL", vehicle, new Vector3(-fenderX, fenderY, -fenderZ), fenderScale, fenderColor, mat);
                CreateCube("VanFender_RR", vehicle, new Vector3(-fenderX, fenderY, fenderZ), fenderScale, fenderColor, mat);

                CreateCube("CargoPanel", vehicle, new Vector3(-0.38f, bodyY + bodyHeight * 0.24f, -(bodyWidth * 0.5f + 0.01f)),
                    new Vector3(0.82f, bodyHeight * 0.44f, 0.025f), Color.Lerp(bodyColor, Color.black, 0.18f), mat);
            }
            else
            {
                float archX = bodyLength * 0.35f;
                float archY = bodyBottom + 0.13f;
                float archZ = bodyWidth * 0.55f;
                Vector3 archScale = new Vector3(0.30f, 0.18f, 0.09f);
                Color archColor = new Color(0.16f, 0.18f, 0.20f);
                CreateCube("BusArch_FL", vehicle, new Vector3(archX, archY, -archZ), archScale, archColor, mat);
                CreateCube("BusArch_FR", vehicle, new Vector3(archX, archY, archZ), archScale, archColor, mat);
                CreateCube("BusArch_RL", vehicle, new Vector3(-archX, archY, -archZ), archScale, archColor, mat);
                CreateCube("BusArch_RR", vehicle, new Vector3(-archX, archY, archZ), archScale, archColor, mat);
                CreateCube("BusBellyBand", vehicle, new Vector3(0f, bodyBottom + 0.22f, 0f),
                    new Vector3(bodyLength * 1.02f, 0.10f, bodyWidth * 1.02f), new Color(0.14f, 0.16f, 0.18f), mat);
            }

            if (type != VehicleType.Bus)
            {
                float handleX = type == VehicleType.Van ? 0.58f : type == VehicleType.Sport ? 0.05f : 0.22f;
                CreateCube("VehicleDoorHandle", vehicle, new Vector3(handleX, bodyY + bodyHeight * 0.36f, -(bodyWidth * 0.5f + 0.015f)),
                    new Vector3(0.10f, 0.025f, 0.018f), dark, mat);
            }
            else
            {
                float cabinRoofY = cabinPosition.y + cabinSize.y * 0.5f;
                CreateCube("VehicleRoofMarker", vehicle, new Vector3(0f, cabinRoofY + 0.045f, 0f),
                    new Vector3(0.42f, 0.06f, 0.20f), accent, mat);
                CreateCube("BusRouteSign", vehicle, new Vector3(cabinPosition.x + cabinSize.x * 0.5f + 0.02f, cabinRoofY - 0.05f, 0f),
                    new Vector3(0.03f, 0.10f, 0.30f), dark, mat);
                CreateCube("BusDoorSeam", vehicle, new Vector3(0.45f, bodyY + bodyHeight * 0.30f, -(bodyWidth * 0.5f + 0.012f)),
                    new Vector3(0.025f, bodyHeight * 0.34f, 0.02f), dark, mat);
            }
        }

        private static void BuildLight(Transform vehicle, string name, Vector3 localPosition, bool front, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            Color lensColor = front ? new Color(1f, 0.86f, 0.45f) : new Color(0.85f, 0.12f, 0.10f);
            Vector3 lensScale = front ? new Vector3(0.045f, 0.11f, 0.18f) : new Vector3(0.035f, 0.09f, 0.16f);
            var bulb = CreateCube(name, vehicle, localPosition, lensScale, lensColor, mat);
            var bulbRenderer = bulb.GetComponent<MeshRenderer>();
            if (bulbRenderer != null)
                SetLightMaterial(bulbRenderer, lensColor, front ? new Color(4.2f, 3.2f, 1.15f, 1f) : new Color(1.8f, 0.15f, 0.10f, 1f));

            CreateCube(name + "_Housing", vehicle, localPosition + new Vector3(front ? -0.015f : 0.015f, 0f, 0f),
                front ? new Vector3(0.07f, 0.15f, 0.27f) : new Vector3(0.055f, 0.13f, 0.24f),
                new Color(0.06f, 0.07f, 0.08f), mat);

            if (front)
                EnsureHeadlightLight(bulb.transform);
        }

        private static void SetLightMaterial(Renderer renderer, Color baseColor, Color emissionColor)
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

        private static void BuildBumpers(Transform vehicle, float frontX, float rearX, Func<Color, Material> mat)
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

            CreateCube("FrontBumper", vehicle, new Vector3(frontX, bumperY, 0f), bumperScale, bumperColor, mat);
            CreateCube("RearBumper", vehicle, new Vector3(rearX, bumperY, 0f), bumperScale, bumperColor, mat);
        }

        private static void BuildPlates(Transform vehicle, float bodyLength, float bodyY, float bodyHeight, float bodyWidth, bool isBus, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            float bumperY = bodyY - bodyHeight * 0.5f + 0.09f;
            float plateY = bumperY + 0.065f;
            float plateX = bodyLength * 0.5f + 0.055f;
            float plateZ = -bodyWidth * 0.21f;
            Vector3 plateScale = new Vector3(0.020f, 0.065f, isBus ? 0.20f : 0.16f);
            Color plateColor = new Color(0.94f, 0.95f, 0.90f);
            Color mountColor = new Color(0.07f, 0.09f, 0.12f);

            BuildPlate(vehicle, "VehiclePlateFront", new Vector3(plateX, plateY, plateZ), plateScale, plateColor, mountColor, mat);
            BuildPlate(vehicle, "VehiclePlateRear", new Vector3(-plateX, plateY, plateZ), plateScale, plateColor, mountColor, mat);
        }

        private static void BuildPlate(Transform vehicle, string name, Vector3 localPosition, Vector3 scale, Color plateColor, Color mountColor, Func<Color, Material> mat)
        {
            CreateCube(name, vehicle, localPosition, scale, plateColor, mat);

            string mountName = name + "Mount";
            Vector3 mountPosition = new Vector3(localPosition.x - Mathf.Sign(localPosition.x) * 0.018f, localPosition.y, localPosition.z);
            Vector3 mountScale = new Vector3(0.015f, 0.06f, 0.20f);
            CreateCube(mountName, vehicle, mountPosition, mountScale, mountColor, mat);
        }

        private static void BuildWheels(Transform vehicle, float bodyLength, float bodyWidth, float wheelX, bool isBus, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            float wheelDiameter = isBus ? 0.30f : Mathf.Clamp(bodyLength * 0.14f, 0.23f, 0.28f);
            float wheelCenterY = wheelDiameter * 0.5f;
            float wheelDepth = isBus ? 0.14f : 0.12f;
            float sideOffset = Mathf.Max(bodyWidth * 0.56f, 0.40f);
            Color tireColor = new Color(0.025f, 0.028f, 0.035f);
            Color hubColor = isBus ? new Color(0.55f, 0.59f, 0.62f) : new Color(0.40f, 0.44f, 0.47f);

            BuildWheel(vehicle, "WheelFront", wheelX, wheelCenterY, sideOffset, wheelDiameter, wheelDepth, 1f, tireColor, hubColor, mat);
            BuildWheel(vehicle, "WheelRear", -wheelX, wheelCenterY, sideOffset, wheelDiameter, wheelDepth, 1f, tireColor, hubColor, mat);
            BuildWheel(vehicle, "WheelFront_Opposite", wheelX, wheelCenterY, -sideOffset, wheelDiameter, wheelDepth, -1f, tireColor, hubColor, mat);
            BuildWheel(vehicle, "WheelRear_Opposite", -wheelX, wheelCenterY, -sideOffset, wheelDiameter, wheelDepth, -1f, tireColor, hubColor, mat);
        }

        private static void BuildWheel(Transform vehicle, string name, float x, float y, float z, float diameter, float depth, float sideSign, Color tireColor, Color hubColor, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            var wheel = CreateCube(name, vehicle, new Vector3(x, y, z), Vector3.one, tireColor, mat);
            var legacyRenderer = wheel.GetComponent<Renderer>();
            if (legacyRenderer != null)
                legacyRenderer.enabled = false;

            var pivot = new GameObject("WheelPivot").transform;
            pivot.SetParent(wheel.transform, false);
            pivot.localPosition = Vector3.zero;
            pivot.localRotation = Quaternion.identity;
            pivot.localScale = Vector3.one;

            var core = CreateCube("WheelCore", pivot, Vector3.zero, Vector3.one, tireColor, mat);
            core.transform.localScale = new Vector3(diameter, diameter, depth);
            SetWheelMaterial(core.transform, tireColor, mat);

            var hub = CreateCube("WheelHub", pivot, Vector3.zero, Vector3.one, hubColor, mat);
            hub.transform.localScale = new Vector3(diameter * 0.55f, diameter * 0.55f, depth * 0.80f);
            SetWheelMaterial(hub.transform, hubColor, mat);

            var bolt = CreateCube("WheelBolt", pivot, Vector3.zero, Vector3.one, new Color(0.05f, 0.06f, 0.07f), mat);
            bolt.transform.localPosition = new Vector3(0f, 0f, sideSign * depth * 0.41f);
            bolt.transform.localScale = new Vector3(diameter * 0.12f, diameter * 0.12f, depth * 0.06f);
            SetWheelMaterial(bolt.transform, new Color(0.05f, 0.06f, 0.07f), mat);
        }

        private static void SetWheelMaterial(Transform part, Color color, Func<Color, Material> mat)
        {
            if (part == null) return;
            var renderer = part.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = mat(color);
        }

        private static void BuildMirrors(Transform vehicle, Vector3 cabinPosition, Vector3 cabinSize, float bodyWidth, bool isBus, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            float cabinFrontX = cabinPosition.x + cabinSize.x * 0.5f;
            float mirrorX = cabinFrontX + (isBus ? 0.02f : 0.015f);
            float mirrorY = cabinPosition.y + cabinSize.y * 0.12f;
            Vector3 housingScale = isBus ? new Vector3(0.045f, 0.075f, 0.11f) : new Vector3(0.040f, 0.060f, 0.085f);
            float outerBodyEdge = Mathf.Max(Mathf.Abs(bodyWidth), Mathf.Abs(cabinSize.z)) * 0.5f;
            float mirrorZ = outerBodyEdge + housingScale.z * 0.5f + 0.018f;

            BuildMirror(vehicle, "Mirror_Left", mirrorX, mirrorY, -mirrorZ, -1f, housingScale, mat);
            BuildMirror(vehicle, "Mirror_Right", mirrorX, mirrorY, mirrorZ, 1f, housingScale, mat);
        }

        private static void BuildMirror(Transform vehicle, string name, float x, float y, float z, float sideSign, Vector3 housingScale, Func<Color, Material> mat)
        {
            var mirror = new GameObject(name).transform;
            mirror.SetParent(vehicle, false);
            mirror.localPosition = new Vector3(x, y, z);
            mirror.localRotation = Quaternion.identity;
            mirror.localScale = Vector3.one;

            Color dark = new Color(0.07f, 0.08f, 0.09f);

            float reach = housingScale.z * 0.5f + 0.018f;
            var arm = CreateCube("Arm", mirror, new Vector3(0f, 0f, -sideSign * reach * 0.5f), new Vector3(0.025f, 0.025f, reach), dark, mat);
            SetMirrorMaterial(arm.transform, dark, mat);

            var housing = CreateCube("Housing", mirror, Vector3.zero, housingScale, dark, mat);
            SetMirrorMaterial(housing.transform, dark, mat);

            Vector3 glassPosition = new Vector3(-housingScale.x * 0.32f, 0f, sideSign * housingScale.z * 0.52f);
            Vector3 glassScale = new Vector3(0.010f, housingScale.y * 0.62f, housingScale.z * 0.64f);
            var glass = CreateCube("Glass", mirror, glassPosition, glassScale, new Color(0.18f, 0.38f, 0.48f), mat);
            glass.transform.localRotation = Quaternion.Euler(0f, -20f * sideSign, 0f);
            SetMirrorMaterial(glass.transform, new Color(0.18f, 0.38f, 0.48f), mat);
        }

        private static void SetMirrorMaterial(Transform part, Color color, Func<Color, Material> mat)
        {
            if (part == null) return;
            var renderer = part.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = mat(color);
        }

        private static void BuildExhaust(Transform vehicle, float rearX, float bodyWidth, Func<Color, Material> mat)
        {
            if (vehicle == null) return;

            float exhaustSide = Mathf.Max(bodyWidth * 0.28f, 0.18f);
            var exhaust = new GameObject("Exhaust").transform;
            exhaust.SetParent(vehicle, false);
            exhaust.localPosition = new Vector3(rearX - 0.10f, 0.11f, exhaustSide * 0.82f);
            exhaust.localRotation = Quaternion.identity;
            exhaust.localScale = Vector3.one;

            var pipe = CreateCube("ExhaustPipe", exhaust, new Vector3(0.06f, 0f, 0f), new Vector3(0.19f, 0.05f, 0.05f), new Color(0.16f, 0.17f, 0.18f), mat);
            SetMirrorMaterial(pipe.transform, new Color(0.16f, 0.17f, 0.18f), mat);

            var rim = CreateCube("ExhaustRim", exhaust, new Vector3(-0.06f, 0f, 0f), new Vector3(0.02f, 0.065f, 0.065f), new Color(0.34f, 0.36f, 0.38f), mat);
            SetMirrorMaterial(rim.transform, new Color(0.34f, 0.36f, 0.38f), mat);

            var particleObject = new GameObject("ExhaustParticles");
            particleObject.transform.SetParent(exhaust, false);
            particleObject.transform.localPosition = new Vector3(-0.11f, 0f, 0f);
            particleObject.transform.localRotation = Quaternion.Euler(0f, -90f, 0f);
            var particleSystem = particleObject.AddComponent<ParticleSystem>();
            ConfigureExhaustParticles(particleSystem);
        }

        private static void ConfigureExhaustParticles(ParticleSystem particles)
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

        private static Material CreateExhaustMaterial()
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

        private static Light EnsureHeadlightLight(Transform bulb)
        {
            if (bulb == null) return null;

            var renderer = bulb.GetComponent<MeshRenderer>();
            if (renderer != null)
            {
                var material = renderer.material;
                if (material.HasProperty("_EmissionColor"))
                {
                    material.SetColor("_EmissionColor", new Color(4.2f, 3.2f, 1.15f, 1f));
                    material.EnableKeyword("_EMISSION");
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
                    DestroyLight(light.gameObject);
            }

            if (keep != null)
            {
                keep.name = lightName;
                if (keep.transform.parent != bulb)
                    keep.transform.SetParent(bulb, false);
            }

            if (keep == null)
            {
                var lightObject = new GameObject(lightName);
                lightObject.transform.SetParent(bulb, false);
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
            keep.enabled = true;
            return keep;
        }

        private static void DestroyLight(GameObject obj)
        {
            if (obj == null) return;
            if (Application.isPlaying)
                UnityEngine.Object.Destroy(obj);
            else
                UnityEngine.Object.DestroyImmediate(obj);
        }

        private static GameObject CreateCube(string name, Transform parent, Vector3 localPosition, Vector3 localScale, Color color, Func<Color, Material> mat)
        {
            var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cube.name = name;
            cube.transform.SetParent(parent, false);
            cube.transform.localPosition = localPosition;
            cube.transform.localScale = localScale;
            var renderer = cube.GetComponent<MeshRenderer>();
            if (mat != null)
                renderer.sharedMaterial = mat(color);
            ConfigureRenderer(renderer, localScale);
            var collider = cube.GetComponent<Collider>();
            if (collider != null)
            {
                if (Application.isPlaying)
                    UnityEngine.Object.Destroy(collider);
                else
                    UnityEngine.Object.DestroyImmediate(collider);
            }
            return cube;
        }

        public static void ConfigureRenderer(Renderer renderer, Vector3 scale)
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

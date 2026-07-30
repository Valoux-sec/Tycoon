using UnityEngine;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Utils
{
    public static class ModelGenerator
    {
        private static readonly Color TechBlue = new Color(0.165f, 0.416f, 0.722f);
        private static readonly Color SkinColor = new Color(0.91f, 0.769f, 0.588f);
        private static readonly Color HairColor = new Color(0.29f, 0.22f, 0.14f);
        private static readonly Color ClientShirt = new Color(0.8f, 0.75f, 0.7f);
        private static readonly Color ClientPants = new Color(0.25f, 0.25f, 0.3f);

        public static GameObject CreateChibiCharacter(bool isTechnician)
        {
            var root = new GameObject("ChibiChar");
            float s = 0.5f;

            var body = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            body.transform.SetParent(root.transform);
            body.transform.localPosition = new Vector3(0, s * 0.6f, 0);
            body.transform.localScale = new Vector3(s * 0.7f, s * 0.5f, s * 0.45f);
            var bodyMat = NewMat(isTechnician ? TechBlue : ClientShirt, 0.4f);
            body.GetComponent<MeshRenderer>().material = bodyMat;

            var head = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            head.transform.SetParent(root.transform);
            head.transform.localPosition = new Vector3(0, s * 1.15f, 0);
            head.transform.localScale = new Vector3(s * 0.6f, s * 0.55f, s * 0.55f);
            var headMat = NewMat(SkinColor, 0.5f);
            head.GetComponent<MeshRenderer>().material = headMat;

            var hair = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            hair.transform.SetParent(root.transform);
            hair.transform.localPosition = new Vector3(0, s * 1.35f, s * 0.05f);
            hair.transform.localScale = new Vector3(s * 0.55f, s * 0.2f, s * 0.45f);
            var hairMat = NewMat(HairColor, 0.2f);
            hair.GetComponent<MeshRenderer>().material = hairMat;

            if (isTechnician)
            {
                var cap = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                cap.transform.SetParent(root.transform);
                cap.transform.localPosition = new Vector3(0, s * 1.4f, 0);
                cap.transform.localScale = new Vector3(s * 0.5f, s * 0.06f, s * 0.5f);
                var capMat = NewMat(TechBlue, 0.4f);
                cap.GetComponent<MeshRenderer>().material = capMat;
            }

            root.AddComponent<OcclusionTarget>();

            var lArm = CreateLimb("ArmL", new Vector3(-s * 0.5f, s * 0.65f, 0), new Vector3(s * 0.08f, s * 0.3f, s * 0.08f));
            lArm.transform.SetParent(root.transform);
            var rArm = CreateLimb("ArmR", new Vector3(s * 0.5f, s * 0.65f, 0), new Vector3(s * 0.08f, s * 0.3f, s * 0.08f));
            rArm.transform.SetParent(root.transform);

            var lLeg = CreateLimb("LegL", new Vector3(-s * 0.2f, s * 0.25f, 0), new Vector3(s * 0.1f, s * 0.25f, s * 0.1f));
            lLeg.transform.SetParent(root.transform);
            var rLeg = CreateLimb("LegR", new Vector3(s * 0.2f, s * 0.25f, 0), new Vector3(s * 0.1f, s * 0.25f, s * 0.1f));
            rLeg.transform.SetParent(root.transform);

            return root;
        }

        private static GameObject CreateLimb(string name, Vector3 pos, Vector3 scale)
        {
            var limb = GameObject.CreatePrimitive(PrimitiveType.Capsule);
            limb.name = name;
            limb.transform.localPosition = pos;
            limb.transform.localScale = scale;
            limb.transform.localRotation = Quaternion.Euler(90, 0, 0);
            var mat = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.3f);
            limb.GetComponent<MeshRenderer>().material = mat;
            return limb;
        }

        public static GameObject CreateDeviceModel(string category)
        {
            var root = new GameObject("Device_" + category);
            float s = 0.3f;
            Color bodyColor, screenColor;

            switch (category)
            {
                case "Smartphone":
                    bodyColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = new Color(0.1f, 0.5f, 0.9f);
                    var phone = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    phone.transform.SetParent(root.transform);
                    phone.transform.localScale = new Vector3(s * 0.6f, s * 0.05f, s * 1.1f);
                    phone.transform.localPosition = new Vector3(0, s * 0.5f, 0);
                    phone.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.6f);
                    var phoneScreen = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    phoneScreen.transform.SetParent(root.transform);
                    phoneScreen.transform.localScale = new Vector3(s * 0.5f, s * 0.02f, s * 0.8f);
                    phoneScreen.transform.localPosition = new Vector3(0, s * 0.52f, 0);
                    phoneScreen.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.8f);
                    return root;

                case "Laptop":
                    bodyColor = new Color(0.18f, 0.18f, 0.2f);
                    screenColor = new Color(0.05f, 0.4f, 0.85f);
                    var base_ = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    base_.transform.SetParent(root.transform);
                    base_.transform.localScale = new Vector3(s * 1.2f, s * 0.05f, s * 0.9f);
                    base_.transform.localPosition = new Vector3(0, s * 0.02f, 0);
                    base_.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    var lid = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    lid.transform.SetParent(root.transform);
                    lid.transform.localScale = new Vector3(s * 1.1f, s * 0.02f, s * 0.8f);
                    lid.transform.localPosition = new Vector3(0, s * 0.5f, -s * 0.3f);
                    lid.transform.localRotation = Quaternion.Euler(-100, 0, 0);
                    lid.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.7f);
                    return root;

                case "Console":
                    bodyColor = new Color(0.12f, 0.12f, 0.15f);
                    screenColor = new Color(0.0f, 0.7f, 0.4f);
                    var console = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    console.transform.SetParent(root.transform);
                    console.transform.localScale = new Vector3(s * 1.5f, s * 0.1f, s * 1.0f);
                    console.transform.localPosition = new Vector3(0, s * 0.35f, 0);
                    console.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    var vent = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                    vent.transform.SetParent(root.transform);
                    vent.transform.localScale = new Vector3(s * 0.2f, s * 0.03f, s * 0.2f);
                    vent.transform.localPosition = new Vector3(0, s * 0.42f, 0);
                    vent.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.3f);
                    return root;

                case "PC":
                    bodyColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = new Color(0.6f, 0.3f, 0.8f);
                    var tower = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tower.transform.SetParent(root.transform);
                    tower.transform.localScale = new Vector3(s * 0.6f, s * 0.9f, s * 0.5f);
                    tower.transform.localPosition = new Vector3(0, s * 0.35f, 0);
                    tower.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    var glow = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    glow.transform.SetParent(root.transform);
                    glow.transform.localScale = new Vector3(s * 0.3f, s * 0.02f, s * 0.1f);
                    glow.transform.localPosition = new Vector3(0, s * 0.7f, s * 0.26f);
                    glow.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.9f);
                    return root;

                case "Tablette":
                    bodyColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = new Color(0.15f, 0.55f, 0.9f);
                    var tab = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tab.transform.SetParent(root.transform);
                    tab.transform.localScale = new Vector3(s * 0.9f, s * 0.04f, s * 1.3f);
                    tab.transform.localPosition = new Vector3(0, s * 0.5f, 0);
                    tab.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.6f);
                    var tabScreen = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tabScreen.transform.SetParent(root.transform);
                    tabScreen.transform.localScale = new Vector3(s * 0.8f, s * 0.02f, s * 1.1f);
                    tabScreen.transform.localPosition = new Vector3(0, s * 0.52f, 0);
                    tabScreen.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.8f);
                    return root;

                case "TV":
                    bodyColor = new Color(0.1f, 0.1f, 0.12f);
                    screenColor = new Color(0.0f, 0.3f, 0.7f);
                    var tv = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tv.transform.SetParent(root.transform);
                    tv.transform.localScale = new Vector3(s * 1.6f, s * 0.9f, s * 0.05f);
                    tv.transform.localPosition = new Vector3(0, s * 0.7f, 0);
                    tv.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    var tvScreen = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tvScreen.transform.SetParent(root.transform);
                    tvScreen.transform.localScale = new Vector3(s * 1.4f, s * 0.7f, s * 0.02f);
                    tvScreen.transform.localPosition = new Vector3(0, s * 0.7f, 0.04f);
                    tvScreen.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.7f);
                    var tvStand = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    tvStand.transform.SetParent(root.transform);
                    tvStand.transform.localScale = new Vector3(s * 0.2f, s * 0.2f, s * 0.1f);
                    tvStand.transform.localPosition = new Vector3(0, s * 0.1f, -0.02f);
                    tvStand.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.4f);
                    return root;

                case "Drone":
                    bodyColor = new Color(0.18f, 0.18f, 0.2f);
                    screenColor = new Color(0.7f, 0.7f, 0.75f);
                    var drone = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    drone.transform.SetParent(root.transform);
                    drone.transform.localScale = new Vector3(s * 0.6f, s * 0.08f, s * 0.6f);
                    drone.transform.localPosition = new Vector3(0, s * 0.5f, 0);
                    drone.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    for (int a = -1; a <= 1; a += 2)
                    {
                        for (int b = -1; b <= 1; b += 2)
                        {
                            var arm = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                            arm.transform.SetParent(root.transform);
                            arm.transform.localScale = new Vector3(0.02f, s * 0.3f, 0.02f);
                            arm.transform.localPosition = new Vector3(a * s * 0.4f, s * 0.6f, b * s * 0.4f);
                            arm.transform.localRotation = Quaternion.Euler(90, 0, 0);
                            arm.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.3f);
                            var prop = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                            prop.transform.SetParent(root.transform);
                            prop.transform.localScale = new Vector3(s * 0.15f, 0.01f, s * 0.15f);
                            prop.transform.localPosition = new Vector3(a * s * 0.4f, s * 0.75f, b * s * 0.4f);
                            prop.transform.localRotation = Quaternion.Euler(90, 0, 0);
                            prop.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.3f, 0.33f), 0.3f);
                        }
                    }
                    return root;

                case "Smartwatch":
                    bodyColor = new Color(0.15f, 0.15f, 0.17f);
                    screenColor = new Color(0.0f, 0.5f, 0.8f);
                    var watchBand = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    watchBand.transform.SetParent(root.transform);
                    watchBand.transform.localScale = new Vector3(s * 0.3f, s * 0.02f, s * 0.4f);
                    watchBand.transform.localPosition = new Vector3(0, s * 0.45f, 0);
                    watchBand.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.3f);
                    var watchFace = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                    watchFace.transform.SetParent(root.transform);
                    watchFace.transform.localScale = new Vector3(s * 0.25f, s * 0.04f, s * 0.25f);
                    watchFace.transform.localPosition = new Vector3(0, s * 0.5f, 0);
                    watchFace.transform.localRotation = Quaternion.Euler(90, 0, 0);
                    watchFace.GetComponent<MeshRenderer>().material = NewMat(screenColor, 0.8f);
                    return root;

                default:
                    bodyColor = new Color(0.18f, 0.18f, 0.2f);
                    screenColor = new Color(0.2f, 0.6f, 1f);
                    var def = GameObject.CreatePrimitive(PrimitiveType.Cube);
                    def.transform.SetParent(root.transform);
                    def.transform.localScale = new Vector3(s, s * 0.3f, s * 0.7f);
                    def.transform.localPosition = new Vector3(0, s * 0.35f, 0);
                    def.GetComponent<MeshRenderer>().material = NewMat(bodyColor, 0.5f);
                    return root;
            }
        }

        public static GameObject CreateToolbox()
        {
            var root = new GameObject("Toolbox");
            var box = GameObject.CreatePrimitive(PrimitiveType.Cube);
            box.transform.SetParent(root.transform);
            box.transform.localScale = new Vector3(0.4f, 0.15f, 0.3f);
            box.transform.localPosition = new Vector3(0, 0.07f, 0);
            box.GetComponent<MeshRenderer>().material = NewMat(new Color(0.8f, 0.5f, 0.1f), 0.4f);

            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(root.transform);
            handle.transform.localScale = new Vector3(0.25f, 0.03f, 0.25f);
            handle.transform.localPosition = new Vector3(0, 0.18f, 0);
            handle.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.6f);

            // Clasp on front
            var clasp = GameObject.CreatePrimitive(PrimitiveType.Cube);
            clasp.transform.SetParent(root.transform);
            clasp.transform.localScale = new Vector3(0.08f, 0.04f, 0.04f);
            clasp.transform.localPosition = new Vector3(0, 0.12f, 0.15f);
            clasp.GetComponent<MeshRenderer>().material = NewMat(new Color(0.6f, 0.6f, 0.65f), 0.7f);
            return root;
        }

        public static GameObject CreateBox()
        {
            var root = new GameObject("Box");
            var box = GameObject.CreatePrimitive(PrimitiveType.Cube);
            box.transform.SetParent(root.transform);
            box.transform.localScale = new Vector3(0.3f, 0.2f, 0.3f);
            box.transform.localPosition = new Vector3(0, 0.1f, 0);
            box.GetComponent<MeshRenderer>().material = NewMat(new Color(0.55f, 0.4f, 0.25f), 0.2f);

            var tape = GameObject.CreatePrimitive(PrimitiveType.Cube);
            tape.transform.SetParent(root.transform);
            tape.transform.localScale = new Vector3(0.32f, 0.01f, 0.04f);
            tape.transform.localPosition = new Vector3(0, 0.2f, 0);
            tape.GetComponent<MeshRenderer>().material = NewMat(new Color(0.7f, 0.6f, 0.4f), 0.3f);
            return root;
        }

        public static GameObject CreateTrash()
        {
            var root = new GameObject("Trash");
            var bin = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            bin.transform.SetParent(root.transform);
            bin.transform.localScale = new Vector3(0.2f, 0.2f, 0.2f);
            bin.transform.localPosition = new Vector3(0, 0.1f, 0);
            bin.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.25f, 0.27f), 0.3f);

            // Top rim
            var rim = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            rim.transform.SetParent(root.transform);
            rim.transform.localScale = new Vector3(0.22f, 0.015f, 0.22f);
            rim.transform.localPosition = new Vector3(0, 0.21f, 0);
            rim.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.5f);

            // Bottom base
            var baseRim = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            baseRim.transform.SetParent(root.transform);
            baseRim.transform.localScale = new Vector3(0.22f, 0.01f, 0.22f);
            baseRim.transform.localPosition = new Vector3(0, 0.01f, 0);
            baseRim.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.15f, 0.17f), 0.5f);
            return root;
        }

        public static GameObject CreateLamp()
        {
            var root = new GameObject("Lamp");
            var pole = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            pole.transform.SetParent(root.transform);
            pole.transform.localScale = new Vector3(0.03f, 0.3f, 0.03f);
            pole.transform.localPosition = new Vector3(0, 0.15f, 0);
            pole.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.5f);

            var shade = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            shade.transform.SetParent(root.transform);
            shade.transform.localScale = new Vector3(0.2f, 0.04f, 0.2f);
            shade.transform.localPosition = new Vector3(0, 0.35f, 0);
            shade.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.8f, 0.6f), 0.3f);

            // Base
            var basePlate = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            basePlate.transform.SetParent(root.transform);
            basePlate.transform.localScale = new Vector3(0.12f, 0.02f, 0.12f);
            basePlate.transform.localPosition = new Vector3(0, 0.01f, 0);
            basePlate.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.15f, 0.17f), 0.5f);

            // Bulb glow
            var bulb = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            bulb.transform.SetParent(root.transform);
            bulb.transform.localScale = new Vector3(0.08f, 0.1f, 0.08f);
            bulb.transform.localPosition = new Vector3(0, 0.37f, 0);
            bulb.GetComponent<MeshRenderer>().material = NewMat(new Color(1f, 0.95f, 0.7f), 0.1f);
            return root;
        }

        public static GameObject CreateScrewdriver()
        {
            var root = new GameObject("Screwdriver");
            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(root.transform);
            handle.transform.localScale = new Vector3(0.04f, 0.1f, 0.04f);
            handle.transform.localPosition = new Vector3(0, 0.05f, 0);
            handle.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.3f, 0.1f), 0.5f);

            var shaft = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            shaft.transform.SetParent(root.transform);
            shaft.transform.localScale = new Vector3(0.015f, 0.12f, 0.015f);
            shaft.transform.localPosition = new Vector3(0, 0.16f, 0);
            shaft.GetComponent<MeshRenderer>().material = NewMat(new Color(0.7f, 0.7f, 0.75f), 0.8f);
            return root;
        }

        public static GameObject CreateMonitor()
        {
            var root = new GameObject("Monitor");
            var screen = GameObject.CreatePrimitive(PrimitiveType.Cube);
            screen.transform.SetParent(root.transform);
            screen.transform.localScale = new Vector3(0.6f, 0.45f, 0.04f);
            screen.transform.localPosition = new Vector3(0, 0.3f, 0);
            screen.GetComponent<MeshRenderer>().material = NewMat(new Color(0.12f, 0.12f, 0.14f), 0.5f);

            var display = GameObject.CreatePrimitive(PrimitiveType.Cube);
            display.transform.SetParent(root.transform);
            display.transform.localScale = new Vector3(0.5f, 0.35f, 0.02f);
            display.transform.localPosition = new Vector3(0, 0.3f, 0.03f);
            display.GetComponent<MeshRenderer>().material = NewMat(new Color(0.1f, 0.4f, 0.8f), 0.9f);

            var stand = GameObject.CreatePrimitive(PrimitiveType.Cube);
            stand.transform.SetParent(root.transform);
            stand.transform.localScale = new Vector3(0.1f, 0.1f, 0.06f);
            stand.transform.localPosition = new Vector3(0, 0.05f, -0.02f);
            stand.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.5f);
            return root;
        }

        public static GameObject CreateChair(float scale)
        {
            var root = new GameObject("Chair3D");
            float s = scale * 0.8f;

            var seat = GameObject.CreatePrimitive(PrimitiveType.Cube);
            seat.transform.SetParent(root.transform);
            seat.transform.localPosition = new Vector3(0, s * 0.25f, 0);
            seat.transform.localScale = new Vector3(s * 0.7f, s * 0.12f, s * 0.65f);
            seat.GetComponent<MeshRenderer>().material = NewMat(new Color(0.33f, 0.33f, 0.35f), 0.3f);

            var back = GameObject.CreatePrimitive(PrimitiveType.Cube);
            back.transform.SetParent(root.transform);
            back.transform.localPosition = new Vector3(0, s * 0.55f, s * -0.3f);
            back.transform.localScale = new Vector3(s * 0.65f, s * 0.5f, s * 0.06f);
            back.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.25f, 0.27f), 0.3f);

            for (int x = -1; x <= 1; x += 2)
            {
                for (int z = -1; z <= 1; z += 2)
                {
                    var leg = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                    leg.transform.SetParent(root.transform);
                    leg.transform.localPosition = new Vector3(x * s * 0.28f, s * 0.12f, z * s * 0.24f);
                    leg.transform.localScale = new Vector3(s * 0.05f, s * 0.12f, s * 0.05f);
                    leg.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.22f), 0.5f);
                }
            }

            return root;
        }

        public static GameObject CreatePlant(float scale)
        {
            var root = new GameObject("Plant3D");
            float s = scale;

            var pot = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            pot.transform.SetParent(root.transform);
            pot.transform.localPosition = new Vector3(0, s * 0.15f, 0);
            pot.transform.localScale = new Vector3(s * 0.4f, s * 0.3f, s * 0.4f);
            pot.GetComponent<MeshRenderer>().material = NewMat(new Color(0.4f, 0.25f, 0.15f), 0.3f);

            var soil = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            soil.transform.SetParent(root.transform);
            soil.transform.localPosition = new Vector3(0, s * 0.3f, 0);
            soil.transform.localScale = new Vector3(s * 0.35f, s * 0.03f, s * 0.35f);
            soil.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.2f, 0.1f), 0.2f);

            for (int i = 0; i < 5; i++)
            {
                var leaf = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                leaf.transform.SetParent(root.transform);
                float a = i * 72f * Mathf.Deg2Rad;
                float r = s * 0.25f;
                leaf.transform.localPosition = new Vector3(
                    Mathf.Cos(a) * r,
                    s * 0.45f + Mathf.Sin(i * 1.3f) * s * 0.08f,
                    Mathf.Sin(a) * r
                );
                leaf.transform.localScale = new Vector3(s * 0.2f, s * 0.18f, s * 0.2f);
                leaf.GetComponent<MeshRenderer>().material = NewMat(
                    Color.Lerp(new Color(0.2f, 0.5f, 0.2f), new Color(0.3f, 0.6f, 0.25f), i * 0.1f),
                    0.3f
                );
            }

            return root;
        }

        public static GameObject CreatePartsBin()
        {
            var root = new GameObject("PartsBin");

            // Main tray
            var tray = GameObject.CreatePrimitive(PrimitiveType.Cube);
            tray.transform.SetParent(root.transform);
            tray.transform.localScale = new Vector3(0.35f, 0.06f, 0.25f);
            tray.transform.localPosition = new Vector3(0, 0.03f, 0);
            tray.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.45f, 0.6f), 0.4f);

            // Divider walls (3 compartments)
            for (int i = -1; i <= 1; i += 2)
            {
                var wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
                wall.transform.SetParent(root.transform);
                wall.transform.localScale = new Vector3(0.01f, 0.04f, 0.2f);
                wall.transform.localPosition = new Vector3(i * 0.08f, 0.06f, 0);
                wall.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.35f, 0.5f), 0.3f);
            }

            // Small components inside
            var colors = new[] { Color.red, Color.yellow, new Color(0.1f, 0.5f, 0.1f) };
            for (int c = 0; c < 3; c++)
            {
                var part = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                part.transform.SetParent(root.transform);
                part.transform.localScale = new Vector3(0.03f, 0.015f, 0.03f);
                part.transform.localPosition = new Vector3((c - 1) * 0.08f, 0.07f, 0.04f);
                part.GetComponent<MeshRenderer>().material = NewMat(colors[c], 0.3f);
            }
            return root;
        }

        public static GameObject CreateWallClock()
        {
            var root = new GameObject("WallClock");

            // Body
            var body = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            body.transform.SetParent(root.transform);
            body.transform.localScale = new Vector3(0.25f, 0.04f, 0.25f);
            body.transform.localPosition = new Vector3(0, 0, 0);
            body.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.9f, 0.85f), 0.3f);

            // Frame ring
            var frame = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            frame.transform.SetParent(root.transform);
            frame.transform.localScale = new Vector3(0.28f, 0.03f, 0.28f);
            frame.transform.localPosition = new Vector3(0, -0.005f, 0);
            frame.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.15f, 0.17f), 0.6f);

            // Hour hand
            var hourHand = GameObject.CreatePrimitive(PrimitiveType.Cube);
            hourHand.transform.SetParent(root.transform);
            hourHand.transform.localScale = new Vector3(0.02f, 0.01f, 0.08f);
            hourHand.transform.localPosition = new Vector3(0, 0.025f, 0.04f);
            hourHand.transform.localRotation = Quaternion.Euler(0, 0, 30);
            hourHand.GetComponent<MeshRenderer>().material = NewMat(Color.black, 0.5f);

            // Minute hand
            var minHand = GameObject.CreatePrimitive(PrimitiveType.Cube);
            minHand.transform.SetParent(root.transform);
            minHand.transform.localScale = new Vector3(0.015f, 0.01f, 0.1f);
            minHand.transform.localPosition = new Vector3(0.01f, 0.025f, 0.02f);
            minHand.transform.localRotation = Quaternion.Euler(0, 0, -15);
            minHand.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.2f), 0.5f);

            // Center dot
            var dot = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            dot.transform.SetParent(root.transform);
            dot.transform.localScale = new Vector3(0.03f, 0.03f, 0.03f);
            dot.transform.localPosition = new Vector3(0, 0.03f, 0);
            dot.GetComponent<MeshRenderer>().material = NewMat(new Color(0.8f, 0.2f, 0.1f), 0.7f);

            return root;
        }

        public static GameObject CreateExtensionCord()
        {
            var root = new GameObject("Cord");

            // Coiled cable (multiple small rings)
            for (int i = 0; i < 6; i++)
            {
                var ring = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                ring.transform.SetParent(root.transform);
                float r = 0.08f;
                float angle = i * 60f * Mathf.Deg2Rad;
                ring.transform.localPosition = new Vector3(Mathf.Cos(angle) * r, 0.01f + i * 0.015f, Mathf.Sin(angle) * r);
                ring.transform.localScale = new Vector3(0.05f, 0.01f, 0.05f);
                ring.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.15f, 0.17f), 0.2f);
            }

            // Plug end
            var plug = GameObject.CreatePrimitive(PrimitiveType.Cube);
            plug.transform.SetParent(root.transform);
            plug.transform.localScale = new Vector3(0.06f, 0.03f, 0.04f);
            plug.transform.localPosition = new Vector3(0.1f, 0.02f, 0);
            plug.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.25f, 0.27f), 0.3f);

            return root;
        }

        public static GameObject CreatePoster()
        {
            var root = new GameObject("Poster");

            // Paper
            var paper = GameObject.CreatePrimitive(PrimitiveType.Cube);
            paper.transform.SetParent(root.transform);
            paper.transform.localScale = new Vector3(0.6f, 0.8f, 0.01f);
            paper.transform.localPosition = new Vector3(0, 0.4f, 0);
            paper.GetComponent<MeshRenderer>().material = NewMat(new Color(0.95f, 0.93f, 0.85f), 0.2f);

            // Red accent stripe
            var stripe = GameObject.CreatePrimitive(PrimitiveType.Cube);
            stripe.transform.SetParent(root.transform);
            stripe.transform.localScale = new Vector3(0.55f, 0.06f, 0.005f);
            stripe.transform.localPosition = new Vector3(0, 0.6f, 0.006f);
            stripe.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.2f, 0.15f), 0.3f);

            // Blue square "image"
            var img = GameObject.CreatePrimitive(PrimitiveType.Cube);
            img.transform.SetParent(root.transform);
            img.transform.localScale = new Vector3(0.3f, 0.3f, 0.005f);
            img.transform.localPosition = new Vector3(0, 0.35f, 0.006f);
            img.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.4f, 0.7f), 0.5f);

            return root;
        }

        public static GameObject CreateMug()
        {
            var root = new GameObject("Mug");

            var cup = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            cup.transform.SetParent(root.transform);
            cup.transform.localScale = new Vector3(0.06f, 0.08f, 0.06f);
            cup.transform.localPosition = new Vector3(0, 0.04f, 0);
            cup.GetComponent<MeshRenderer>().material = NewMat(new Color(0.85f, 0.85f, 0.8f), 0.3f);

            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(root.transform);
            handle.transform.localScale = new Vector3(0.04f, 0.01f, 0.04f);
            handle.transform.localPosition = new Vector3(0.06f, 0.06f, 0);
            handle.GetComponent<MeshRenderer>().material = NewMat(new Color(0.85f, 0.85f, 0.8f), 0.3f);

            return root;
        }

        public static Material NewMat(Color color, float smoothness)
        {
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = color;
            mat.SetFloat("_Smoothness", smoothness);
            return mat;
        }

        /// <summary>
        /// Creates a detailed repair bench model (top, body, 4 legs, crossbar, drawer, handle)
        /// as a child of the given parent. Higher-level benches get a larger scale.
        /// </summary>
        public static GameObject CreateDetailedBench(GameObject parent, float scale = 1f)
        {
            var bench = new GameObject("BenchModel");
            bench.transform.SetParent(parent.transform);
            bench.transform.localPosition = Vector3.zero;
            bench.transform.localScale = Vector3.one * scale;

            // Worktop
            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.transform.SetParent(bench.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.8f, 0.08f, 1f);
            top.GetComponent<MeshRenderer>().material = NewMat(new Color(0.4f, 0.47f, 0.55f), 0.6f);

            // Under-body
            var body = GameObject.CreatePrimitive(PrimitiveType.Cube);
            body.transform.SetParent(bench.transform);
            body.transform.localPosition = new Vector3(0, 0.2f, 0);
            body.transform.localScale = new Vector3(2.6f, 0.22f, 0.9f);
            body.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.37f, 0.45f), 0.4f);

            // 4 individual legs
            var legMat = NewMat(new Color(0.18f, 0.18f, 0.2f), 0.5f);
            float lx = 1.2f, lz = 0.38f;
            for (int xi = -1; xi <= 1; xi += 2)
            {
                for (int zi = -1; zi <= 1; zi += 2)
                {
                    var leg = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
                    leg.transform.SetParent(bench.transform);
                    leg.transform.localPosition = new Vector3(xi * lx, 0.06f, zi * lz);
                    leg.transform.localScale = new Vector3(0.06f, 0.06f, 0.06f);
                    leg.GetComponent<MeshRenderer>().material = legMat;
                }
            }

            // Cross bar
            var cross = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cross.transform.SetParent(bench.transform);
            cross.transform.localPosition = new Vector3(0, 0.12f, 0);
            cross.transform.localScale = new Vector3(2.5f, 0.03f, 0.05f);
            cross.GetComponent<MeshRenderer>().material = NewMat(new Color(0.22f, 0.22f, 0.24f), 0.4f);

            // Drawer
            var drawer = GameObject.CreatePrimitive(PrimitiveType.Cube);
            drawer.transform.SetParent(bench.transform);
            drawer.transform.localPosition = new Vector3(0, 0.23f, -0.43f);
            drawer.transform.localScale = new Vector3(1.2f, 0.08f, 0.04f);
            drawer.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.3f, 0.35f), 0.5f);

            // Drawer handle
            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.transform.SetParent(bench.transform);
            handle.transform.localPosition = new Vector3(0, 0.25f, -0.45f);
            handle.transform.localScale = new Vector3(0.15f, 0.01f, 0.15f);
            handle.GetComponent<MeshRenderer>().material = NewMat(new Color(0.7f, 0.7f, 0.75f), 0.8f);

            return bench;
        }
    }
}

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

        private static Material NewMat(Color color, float smoothness)
        {
            var mat = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            mat.color = color;
            mat.SetFloat("_Smoothness", smoothness);
            return mat;
        }
    }
}

using UnityEngine;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Utils
{
    public enum CharacterHairStyle
    {
        Short,
        SidePart,
        Curly,
        Long,
        Bun,
        Bald
    }

    public static class ModelGenerator
    {
        // ── Colors (clean, flat, toy-like) ──────────────────────────
        private static readonly Color TechBlue    = new Color(0.165f, 0.416f, 0.722f);
        private static readonly Color TechDark    = new Color(0.12f, 0.30f, 0.55f);
        private static readonly Color TechShirt   = new Color(0.196f, 0.486f, 0.812f); // slightly lighter for collar
        private static readonly Color SkinColor   = new Color(0.91f, 0.769f, 0.588f);
        private static readonly Color SkinShadow  = new Color(0.80f, 0.66f, 0.48f);
        private static readonly Color HairColor   = new Color(0.29f, 0.22f, 0.14f);
        private static readonly Color HairHighlight = new Color(0.35f, 0.27f, 0.18f);
        private static readonly Color ClientShirt = new Color(0.68f, 0.64f, 0.58f);
        private static readonly Color ClientPants = new Color(0.22f, 0.22f, 0.28f);
        private static readonly Color PantsDark   = new Color(0.18f, 0.18f, 0.22f);
        private static readonly Color ShoeColor   = new Color(0.13f, 0.12f, 0.11f);
        private static readonly Color EyeColor    = new Color(0.08f, 0.08f, 0.10f);
        private static readonly Color MouthColor  = new Color(0.25f, 0.12f, 0.10f);
        private static readonly Color HandColor   = SkinColor;
        private static readonly Color TieColor    = new Color(0.60f, 0.15f, 0.18f);
        private static readonly Color WhiteAccent = new Color(0.92f, 0.91f, 0.88f);
        private static readonly Color CashierShirt = new Color(0.93f, 0.91f, 0.85f);
        private static readonly Color CashierApron = new Color(0.15f, 0.34f, 0.29f);
        private static readonly Color CashierPants = new Color(0.13f, 0.14f, 0.17f);
        private const float CharSmooth = 0f; // matte/flat for clean cartoon look

        /// <summary>
        /// Low-Poly Cartoon character matching the detailed modeling guide.
        /// Proportions: Head 32% | Neck 2% | Torso 26% | Pelvis 6% | Legs 34% (~3 heads tall)
        /// - Cube head (100%W × 95%H × 90%D), flat face, simple rectangle eyes
        /// - Small cube neck (not cylinder)
        /// - Wide rectangular torso + discrete pelvis block
        /// - Two-segment arms (upper + forearm), square section, vertical at rest
        /// - Two-segment legs (thigh + calf), almost straight, thick-soled shoes
        /// - Small half-cylinder ears, blocky cube hair
        /// - Clothing: modeled shirt collar, sleeve cuffs, tie for clients
        /// - All materials flat/matte (smoothness 0)
        /// </summary>
        public static GameObject CreateChibiCharacter(bool isTechnician)
        {
            return CreateChibiCharacter(isTechnician, false, GetRandomHairStyle(false), false);
        }

        public static GameObject CreateChibiCharacter(bool isTechnician, bool isFemale)
        {
            return CreateChibiCharacter(isTechnician, isFemale, GetRandomHairStyle(isFemale), false);
        }

        public static GameObject CreateChibiCharacter(bool isTechnician, bool isFemale, bool isCashier)
        {
            return CreateChibiCharacter(isTechnician, isFemale, GetRandomHairStyle(isFemale), isCashier);
        }

        public static GameObject CreateChibiCharacter(bool isTechnician, bool isFemale, CharacterHairStyle hairStyle, bool isCashier)
        {
            if (isTechnician && hairStyle != CharacterHairStyle.Bald)
                hairStyle = CharacterHairStyle.Short;

            var root = new GameObject("ChibiChar");
            float s = 0.5f;
            Color shirtColor = isTechnician ? TechBlue : (isCashier ? CashierShirt : ClientShirt);
            Color collarColor = isTechnician ? TechShirt : WhiteAccent;
            Color pantsColor = isCashier ? CashierPants : PantsDark;

            // ═══════════════════════════════════════════════════════════
            // FEET: small rectangular blocks, thick soles
            // ═══════════════════════════════════════════════════════════
            var footL = CreatePrimitiveCube("FootL", root.transform,
                new Vector3(-s * 0.14f, s * 0.08f, s * 0.02f),
                new Vector3(s * 0.12f, s * 0.04f, s * 0.16f), ShoeColor, 0.05f);
            var footR = CreatePrimitiveCube("FootR", root.transform,
                new Vector3(s * 0.14f, s * 0.08f, s * 0.02f),
                new Vector3(s * 0.12f, s * 0.04f, s * 0.16f), ShoeColor, 0.05f);

            // ═══════════════════════════════════════════════════════════
            // CALVES: lower legs (~16% each side)
            // ═══════════════════════════════════════════════════════════
            var calfL = CreateJointPivot("CalfL", new Vector3(-s * 0.14f, s * 0.24f, 0), root.transform);
            var calfR = CreateJointPivot("CalfR", new Vector3(s * 0.14f, s * 0.24f, 0), root.transform);
            CreatePrimitiveCube("LowerLegL", calfL.transform,
                new Vector3(0, -s * 0.10f, 0),
                new Vector3(s * 0.10f, s * 0.16f, s * 0.10f), pantsColor);
            CreatePrimitiveCube("LowerLegR", calfR.transform,
                new Vector3(0, -s * 0.10f, 0),
                new Vector3(s * 0.10f, s * 0.16f, s * 0.10f), pantsColor);

            footL.transform.SetParent(calfL.transform);
            footR.transform.SetParent(calfR.transform);

            // ═══════════════════════════════════════════════════════════
            // THIGHS: upper legs (~18% each side), slightly wider
            // ═══════════════════════════════════════════════════════════
            var legL = CreateJointPivot("LegL", new Vector3(-s * 0.14f, s * 0.46f, 0), root.transform);
            var legR = CreateJointPivot("LegR", new Vector3(s * 0.14f, s * 0.46f, 0), root.transform);
            CreatePrimitiveCube("ThighL", legL.transform,
                new Vector3(0, -s * 0.12f, 0),
                new Vector3(s * 0.12f, s * 0.19f, s * 0.12f), pantsColor);
            CreatePrimitiveCube("ThighR", legR.transform,
                new Vector3(0, -s * 0.12f, 0),
                new Vector3(s * 0.12f, s * 0.19f, s * 0.12f), pantsColor);

            calfL.transform.SetParent(legL.transform);
            calfR.transform.SetParent(legR.transform);

            // ═══════════════════════════════════════════════════════════
            // PELVIS: discrete transition block (~6%)
            // ═══════════════════════════════════════════════════════════
            CreatePrimitiveCube("Pelvis", root.transform,
                new Vector3(0, s * 0.50f, 0),
                new Vector3(s * 0.42f, s * 0.06f, s * 0.22f), pantsColor, 0.08f);

            // Belt line on pelvis
            CreatePrimitiveCube("Belt", root.transform,
                new Vector3(0, s * 0.51f, s * 0.001f),
                new Vector3(s * 0.44f, s * 0.015f, s * 0.23f), ClientPants, 0.05f);

            // ═══════════════════════════════════════════════════════════
            // TORSO: wide rectangular block (~26%), flat front & back
            // ═══════════════════════════════════════════════════════════
            CreatePrimitiveCube("Body", root.transform,
                new Vector3(0, s * 0.66f, 0),
                new Vector3(s * 0.44f, s * 0.26f, s * 0.20f), shirtColor);

            // ═══════════════════════════════════════════════════════════
            // NECK: small cube (not cylinder) (~2%)
            // ═══════════════════════════════════════════════════════════
            CreatePrimitiveCube("Neck", root.transform,
                new Vector3(0, s * 0.80f, 0),
                new Vector3(s * 0.10f, s * 0.02f, s * 0.10f), SkinShadow);

            // ═══════════════════════════════════════════════════════════
            // HEAD: deformed cube (100%W × 95%H × 90%D), flat face
            // ═══════════════════════════════════════════════════════════
            var head = CreatePrimitiveCube("Head", root.transform,
                new Vector3(0, s * 0.97f, 0),
                new Vector3(s * 0.35f, s * 0.32f, s * 0.30f), SkinColor);

            // Head children (face, hair, cap) are authored in head-relative units
            // where the head is a unit cube spanning ±0.5 on each axis; the head's
            // localScale applies these to the real head size automatically.
            // ═══════════════════════════════════════════════════════════
            // FACE: simple flat features on the head's front face
            // ═══════════════════════════════════════════════════════════
            // Eyes — two black rectangles (no iris, no pupil)
            for (int side = -1; side <= 1; side += 2)
            {
                CreatePrimitiveCube(side == -1 ? "EyeL" : "EyeR", head.transform,
                    new Vector3(side * 0.19f, 0.10f, 0.50f),
                    new Vector3(0.20f, 0.22f, 0.06f), EyeColor, 0.15f);
            }

            // Nose — almost invisible tiny cube
            CreatePrimitiveCube("Nose", head.transform,
                new Vector3(0, -0.02f, 0.52f),
                new Vector3(0.08f, 0.06f, 0.06f), SkinShadow, 0.05f);

            // Mouth — simple thin line
            CreatePrimitiveCube("Mouth", head.transform,
                new Vector3(0, -0.16f, 0.50f),
                new Vector3(0.30f, 0.03f, 0.04f), MouthColor, 0.05f);

            switch (hairStyle)
            {
                case CharacterHairStyle.Bald:
                    break;
                case CharacterHairStyle.Long:
                    AddLongHair(root);
                    break;
                case CharacterHairStyle.Curly:
                    AddCurlyHair(head.transform);
                    break;
                case CharacterHairStyle.Bun:
                    AddShortHair(head.transform);
                    AddBun(head.transform);
                    break;
                case CharacterHairStyle.SidePart:
                    AddSidePartHair(head.transform);
                    break;
                default:
                    AddShortHair(head.transform);
                    break;
            }

            // ═══════════════════════════════════════════════════════════
            // TECHNICIAN CAP: top plate + 4 side panels tilted outward so
            // the rim flares over the head, plus visor & button
            // ═══════════════════════════════════════════════════════════
            if (isTechnician && hairStyle != CharacterHairStyle.Bald)
            {
                CreatePrimitiveCube("CapTop", head.transform,
                    new Vector3(0, 0.76f, 0.02f),
                    new Vector3(1.20f, 0.16f, 1.26f), TechBlue);
                var front = CreatePrimitiveCube("CapFront", head.transform,
                    new Vector3(0, 0.62f, 0.52f),
                    new Vector3(1.28f, 0.30f, 0.20f), TechBlue);
                front.transform.localRotation = Quaternion.Euler(-28f, 0, 0);
                var back = CreatePrimitiveCube("CapBack", head.transform,
                    new Vector3(0, 0.58f, -0.50f),
                    new Vector3(1.28f, 0.28f, 0.20f), TechBlue);
                back.transform.localRotation = Quaternion.Euler(28f, 0, 0);
                var left = CreatePrimitiveCube("CapLeft", head.transform,
                    new Vector3(-0.56f, 0.60f, 0.02f),
                    new Vector3(0.18f, 0.32f, 1.26f), TechBlue);
                left.transform.localRotation = Quaternion.Euler(0, 0, -28f);
                var right = CreatePrimitiveCube("CapRight", head.transform,
                    new Vector3(0.56f, 0.60f, 0.02f),
                    new Vector3(0.18f, 0.32f, 1.26f), TechBlue);
                right.transform.localRotation = Quaternion.Euler(0, 0, 28f);
                CreatePrimitiveCube("Visor", head.transform,
                    new Vector3(0, 0.54f, 0.68f),
                    new Vector3(1.20f, 0.10f, 0.26f), TechDark);
                CreatePrimitiveCube("CapButton", head.transform,
                    new Vector3(0, 0.86f, 0.02f),
                    new Vector3(0.16f, 0.06f, 0.16f), TechDark);
            }

            // ═══════════════════════════════════════════════════════════
            // ARMS: two square-section blocks, vertical at rest, close to body
            // Shoulders slightly wider than pelvis, almost horizontal
            // ═══════════════════════════════════════════════════════════
            float shoulderX = s * 0.24f;
            var armL = CreateJointPivot("ArmL", new Vector3(-shoulderX, s * 0.77f, 0), root.transform);
            var armR = CreateJointPivot("ArmR", new Vector3(shoulderX, s * 0.77f, 0), root.transform);

            // Upper arms
            CreatePrimitiveCube("UpperArmL", armL.transform,
                new Vector3(0, -s * 0.11f, 0),
                new Vector3(s * 0.09f, s * 0.18f, s * 0.09f), shirtColor);
            CreatePrimitiveCube("UpperArmR", armR.transform,
                new Vector3(0, -s * 0.11f, 0),
                new Vector3(s * 0.09f, s * 0.18f, s * 0.09f), shirtColor);

            // Forearm pivots (elbows)
            var forearmL = CreateJointPivot("ForearmL", new Vector3(0, -s * 0.24f, 0), armL.transform);
            var forearmR = CreateJointPivot("ForearmR", new Vector3(0, -s * 0.24f, 0), armR.transform);

            // Forearms
            CreatePrimitiveCube("LowerArmL", forearmL.transform,
                new Vector3(0, -s * 0.08f, 0),
                new Vector3(s * 0.08f, s * 0.14f, s * 0.08f), shirtColor);
            CreatePrimitiveCube("LowerArmR", forearmR.transform,
                new Vector3(0, -s * 0.08f, 0),
                new Vector3(s * 0.08f, s * 0.14f, s * 0.08f), shirtColor);

            // Sleeve cuffs (slightly extruded)
            CreatePrimitiveCube("CuffL", forearmL.transform,
                new Vector3(0, -s * 0.01f, 0),
                new Vector3(s * 0.09f, s * 0.02f, s * 0.09f), collarColor, 0.02f);
            CreatePrimitiveCube("CuffR", forearmR.transform,
                new Vector3(0, -s * 0.01f, 0),
                new Vector3(s * 0.09f, s * 0.02f, s * 0.09f), collarColor, 0.02f);

            // Hands: rounded cubes, ~2× wider than wrist, no fingers
            CreatePrimitiveCube("HandL", forearmL.transform,
                new Vector3(0, -s * 0.17f, 0),
                new Vector3(s * 0.10f, s * 0.03f, s * 0.06f), HandColor);
            CreatePrimitiveCube("HandR", forearmR.transform,
                new Vector3(0, -s * 0.17f, 0),
                new Vector3(s * 0.10f, s * 0.03f, s * 0.06f), HandColor);

            // ═══════════════════════════════════════════════════════════
            // CLOTHING: shirt collar (two small triangles ≈ rotated cubes)
            // ═══════════════════════════════════════════════════════════
            CreateCollarPiece("CollarL", root.transform,
                new Vector3(-s * 0.08f, s * 0.78f, s * 0.10f),
                Quaternion.Euler(-25f, 0, 20f),
                new Vector3(s * 0.04f, s * 0.008f, s * 0.03f), collarColor);
            CreateCollarPiece("CollarR", root.transform,
                new Vector3(s * 0.08f, s * 0.78f, s * 0.10f),
                Quaternion.Euler(-25f, 0, -20f),
                new Vector3(s * 0.04f, s * 0.008f, s * 0.03f), collarColor);

            // ═══════════════════════════════════════════════════════════
            // CLOTHING: tie for clients (simple prism ≈ flat cube)
            // ═══════════════════════════════════════════════════════════
            if (!isTechnician && !isCashier)
            {
                CreatePrimitiveCube("Tie", root.transform,
                    new Vector3(0, s * 0.73f, s * 0.10f),
                    new Vector3(s * 0.03f, s * 0.08f, s * 0.01f), TieColor, 0.1f);
            }

            // Cashier uniform: apron over the torso + name tag, no tie, no tech cap.
            if (isCashier)
            {
                CreatePrimitiveCube("Apron", root.transform,
                    new Vector3(0, s * 0.64f, s * 0.105f),
                    new Vector3(s * 0.34f, s * 0.20f, s * 0.02f), CashierApron, 0.05f);
                CreatePrimitiveCube("NameTag", root.transform,
                    new Vector3(-s * 0.07f, s * 0.72f, s * 0.106f),
                    new Vector3(s * 0.07f, s * 0.025f, s * 0.02f), WhiteAccent, 0.05f);
            }

            root.AddComponent<OcclusionTarget>();
            return root;
        }

        private static CharacterHairStyle GetRandomHairStyle(bool isFemale)
        {
            float roll = Random.value;
            if (!isFemale)
            {
                if (roll < 0.12f) return CharacterHairStyle.Bald;
                if (roll < 0.52f) return CharacterHairStyle.Short;
                if (roll < 0.82f) return CharacterHairStyle.SidePart;
                return CharacterHairStyle.Curly;
            }

            if (roll < 0.18f) return CharacterHairStyle.Short;
            if (roll < 0.38f) return CharacterHairStyle.SidePart;
            if (roll < 0.60f) return CharacterHairStyle.Curly;
            if (roll < 0.84f) return CharacterHairStyle.Long;
            return CharacterHairStyle.Bun;
        }

        private static void AddShortHair(Transform head)
        {
            CreatePrimitiveCube("HairTop", head,
                new Vector3(0f, 0.62f, 0.00f),
                new Vector3(1.06f, 0.30f, 1.08f), HairColor, 0.05f);
            CreatePrimitiveCube("HairBack", head,
                new Vector3(0f, 0.12f, -0.56f),
                new Vector3(1.06f, 0.86f, 0.18f), HairColor, 0.05f);

            for (int side = -1; side <= 1; side += 2)
            {
                CreatePrimitiveCube(side == -1 ? "HairSideL" : "HairSideR", head,
                    new Vector3(side * 0.55f, 0.26f, -0.04f),
                    new Vector3(0.12f, 0.84f, 0.94f), HairHighlight, 0.05f);
            }
        }

        private static void AddSidePartHair(Transform head)
        {
            CreatePrimitiveCube("SidePartTop", head,
                new Vector3(0f, 0.62f, 0.00f),
                new Vector3(1.06f, 0.30f, 1.08f), HairColor, 0.05f);
            CreatePrimitiveCube("SidePartFringe", head,
                new Vector3(-0.20f, 0.52f, 0.50f),
                new Vector3(0.50f, 0.26f, 0.20f), HairColor, 0.05f);
            CreatePrimitiveCube("SidePartSweep", head,
                new Vector3(0.30f, 0.48f, 0.44f),
                new Vector3(0.50f, 0.28f, 0.28f), HairHighlight, 0.05f);
            CreatePrimitiveCube("SidePartBack", head,
                new Vector3(0f, 0.12f, -0.56f),
                new Vector3(1.06f, 0.86f, 0.18f), HairColor, 0.05f);
            for (int side = -1; side <= 1; side += 2)
            {
                CreatePrimitiveCube(side == -1 ? "SidePartSideL" : "SidePartSideR", head,
                    new Vector3(side * 0.55f, 0.26f, -0.04f),
                    new Vector3(0.12f, 0.84f, 0.94f), HairColor, 0.05f);
            }
        }

        private static void AddCurlyHair(Transform head)
        {
            CreatePrimitiveCube("CurlTop", head,
                new Vector3(0f, 0.68f, 0.00f),
                new Vector3(1.12f, 0.40f, 1.12f), HairColor, 0.05f);
            CreatePrimitiveCube("CurlFront", head,
                new Vector3(0f, 0.40f, 0.48f),
                new Vector3(1.08f, 0.32f, 0.20f), HairHighlight, 0.05f);
            for (int side = -1; side <= 1; side += 2)
            {
                CreatePrimitiveCube(side == -1 ? "CurlL" : "CurlR", head,
                    new Vector3(side * 0.58f, 0.22f, -0.04f),
                    new Vector3(0.20f, 0.76f, 0.94f), HairColor, 0.05f);
            }
            CreatePrimitiveCube("CurlBack", head,
                new Vector3(0f, 0.26f, -0.58f),
                new Vector3(1.10f, 0.84f, 0.20f), HairColor, 0.05f);
        }

        private static void AddBun(Transform head)
        {
            CreatePrimitiveCube("BunBase", head,
                new Vector3(0f, 0.25f, -0.55f),
                new Vector3(1.06f, 0.80f, 0.20f), HairColor, 0.05f);
            CreatePrimitiveCube("BunTop", head,
                new Vector3(0f, 0.82f, -0.15f),
                new Vector3(0.55f, 0.50f, 0.55f), HairHighlight, 0.05f);
        }

        private static void AddLongHair(GameObject characterRoot)
        {
            if (characterRoot == null) return;

            Transform head = null;
            foreach (var child in characterRoot.GetComponentsInChildren<Transform>(true))
            {
                if (child.name == "Head")
                {
                    head = child;
                    break;
                }
            }

            if (head == null || head.Find("LongHairTop") != null) return;

            CreatePrimitiveCube("LongHairTop", head,
                new Vector3(0f, 0.62f, 0.00f),
                new Vector3(1.06f, 0.30f, 1.08f), HairColor, 0.05f);
            CreatePrimitiveCube("LongHairBangs", head,
                new Vector3(0f, 0.48f, 0.48f),
                new Vector3(1.06f, 0.28f, 0.16f), HairColor, 0.05f);
            CreatePrimitiveCube("LongHairBack", head,
                new Vector3(0f, -0.20f, -0.40f),
                new Vector3(1.06f, 1.40f, 0.38f), HairColor, 0.05f);
            for (int side = -1; side <= 1; side += 2)
            {
                CreatePrimitiveCube(side == -1 ? "LongHairL" : "LongHairR", head,
                    new Vector3(side * 0.56f, -0.15f, 0.02f),
                    new Vector3(0.18f, 1.36f, 0.94f), HairColor, 0.05f);
            }
        }

        private static GameObject CreateJointPivot(string name, Vector3 localPos, Transform parent)
        {
            var pivot = new GameObject(name);
            pivot.transform.SetParent(parent);
            pivot.transform.localPosition = localPos;
            pivot.transform.localRotation = Quaternion.identity;
            return pivot;
        }

        /// <summary>Creates a Cube primitive with the character's flat matte material.</summary>
        private static GameObject CreatePrimitiveCube(string name, Transform parent,
            Vector3 localPos, Vector3 scale, Color color, float smoothness = CharSmooth)
        {
            var obj = GameObject.CreatePrimitive(PrimitiveType.Cube);
            obj.name = name;
            obj.transform.SetParent(parent);
            obj.transform.localPosition = localPos;
            obj.transform.localScale = scale;
            obj.GetComponent<MeshRenderer>().material = NewMat(color, smoothness);
            return obj;
        }

        private static GameObject CreatePrimitiveCube(string name, Transform parent,
            Vector3 localPos, Vector3 scale, Material material)
        {
            var obj = GameObject.CreatePrimitive(PrimitiveType.Cube);
            obj.name = name;
            obj.transform.SetParent(parent);
            obj.transform.localPosition = localPos;
            obj.transform.localScale = scale;
            obj.GetComponent<MeshRenderer>().material = material;
            return obj;
        }

        private static GameObject CreatePrimitiveCylinder(string name, Transform parent,
            Vector3 localPos, Vector3 scale, Color color, float smoothness = CharSmooth)
        {
            var obj = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            obj.name = name;
            obj.transform.SetParent(parent);
            obj.transform.localPosition = localPos;
            obj.transform.localScale = scale;
            obj.GetComponent<MeshRenderer>().material = NewMat(color, smoothness);
            return obj;
        }

        /// <summary>Creates a rotated cube for clothing details (collars, lapels).</summary>
        private static GameObject CreateCollarPiece(string name, Transform parent,
            Vector3 localPos, Quaternion localRot, Vector3 scale, Color color)
        {
            var obj = GameObject.CreatePrimitive(PrimitiveType.Cube);
            obj.name = name;
            obj.transform.SetParent(parent);
            obj.transform.localPosition = localPos;
            obj.transform.localRotation = localRot;
            obj.transform.localScale = scale;
            obj.GetComponent<MeshRenderer>().material = NewMat(color, 0.02f);
            return obj;
        }



        // ═══════════════════════════════════════════════════════════════
        // DEVICE MODELS (unchanged)
        // ═══════════════════════════════════════════════════════════════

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
            float s = Mathf.Max(0.1f, scale);
            Material potMat = NewMat(new Color(0.58f, 0.29f, 0.16f), 0.15f);
            Material potLightMat = NewMat(new Color(0.72f, 0.40f, 0.22f), 0.15f);
            Material soilMat = NewMat(new Color(0.20f, 0.12f, 0.07f), 0f);
            Material trunkMat = NewMat(new Color(0.28f, 0.15f, 0.08f), 0.05f);
            Material leafDarkMat = NewMat(new Color(0.12f, 0.35f, 0.14f), 0.05f);
            Material leafMat = NewMat(new Color(0.20f, 0.52f, 0.20f), 0.05f);
            Material leafLightMat = NewMat(new Color(0.32f, 0.64f, 0.24f), 0.05f);

            CreatePrimitiveCube("PotBase", root.transform,
                new Vector3(0, s * 0.035f, 0),
                new Vector3(s * 0.58f, s * 0.07f, s * 0.58f), potLightMat);
            CreatePrimitiveCube("PotBody", root.transform,
                new Vector3(0, s * 0.16f, 0),
                new Vector3(s * 0.48f, s * 0.24f, s * 0.48f), potMat);
            CreatePrimitiveCube("PotRim", root.transform,
                new Vector3(0, s * 0.295f, 0),
                new Vector3(s * 0.56f, s * 0.055f, s * 0.56f), potLightMat);
            CreatePrimitiveCube("Soil", root.transform,
                new Vector3(0, s * 0.326f, 0),
                new Vector3(s * 0.42f, s * 0.025f, s * 0.42f), soilMat);

            CreatePrimitiveCube("Trunk", root.transform,
                new Vector3(0, s * 0.58f, 0),
                new Vector3(s * 0.10f, s * 0.55f, s * 0.10f), trunkMat);
            CreatePrimitiveCube("BranchL", root.transform,
                new Vector3(-s * 0.12f, s * 0.76f, 0),
                new Vector3(s * 0.22f, s * 0.055f, s * 0.055f), trunkMat);
            CreatePrimitiveCube("BranchR", root.transform,
                new Vector3(s * 0.12f, s * 0.82f, s * 0.015f),
                new Vector3(s * 0.22f, s * 0.055f, s * 0.055f), trunkMat);

            CreatePlantLeaf(root.transform, "LeafCore", new Vector3(0, s * 0.94f, 0),
                new Vector3(s * 0.24f, s * 0.22f, s * 0.24f), Quaternion.identity, leafDarkMat);
            CreatePlantLeaf(root.transform, "LeafLeftUpper", new Vector3(-s * 0.19f, s * 0.91f, -s * 0.02f),
                new Vector3(s * 0.18f, s * 0.18f, s * 0.20f), Quaternion.identity, leafMat);
            CreatePlantLeaf(root.transform, "LeafRightUpper", new Vector3(s * 0.20f, s * 0.94f, -s * 0.01f),
                new Vector3(s * 0.18f, s * 0.20f, s * 0.18f), Quaternion.identity, leafLightMat);
            CreatePlantLeaf(root.transform, "LeafFrontUpper", new Vector3(0, s * 0.90f, s * 0.16f),
                new Vector3(s * 0.20f, s * 0.16f, s * 0.14f), Quaternion.identity, leafMat);
            CreatePlantLeaf(root.transform, "LeafBackUpper", new Vector3(-s * 0.04f, s * 1.06f, -s * 0.14f),
                new Vector3(s * 0.22f, s * 0.16f, s * 0.16f), Quaternion.identity, leafDarkMat);
            CreatePlantLeaf(root.transform, "LeafLeftTop", new Vector3(-s * 0.12f, s * 1.13f, -s * 0.04f),
                new Vector3(s * 0.17f, s * 0.17f, s * 0.16f), Quaternion.identity, leafMat);
            CreatePlantLeaf(root.transform, "LeafRightTop", new Vector3(s * 0.14f, s * 1.16f, -s * 0.02f),
                new Vector3(s * 0.16f, s * 0.18f, s * 0.17f), Quaternion.identity, leafLightMat);
            CreatePlantLeaf(root.transform, "LeafTop", new Vector3(0, s * 1.30f, -s * 0.03f),
                new Vector3(s * 0.14f, s * 0.14f, s * 0.14f), Quaternion.identity, leafLightMat);
            CreatePlantLeaf(root.transform, "LeafFrontSmall", new Vector3(s * 0.08f, s * 1.08f, s * 0.15f),
                new Vector3(s * 0.14f, s * 0.14f, s * 0.12f), Quaternion.identity, leafMat);

            return root;
        }

        private static GameObject CreatePlantLeaf(Transform parent, string name, Vector3 localPosition,
            Vector3 localScale, Quaternion localRotation, Material material)
        {
            var leaf = GameObject.CreatePrimitive(PrimitiveType.Cube);
            leaf.name = name;
            leaf.transform.SetParent(parent);
            leaf.transform.localPosition = localPosition;
            leaf.transform.localRotation = localRotation;
            leaf.transform.localScale = localScale;
            leaf.GetComponent<MeshRenderer>().material = material;
            return leaf;
        }

        public static GameObject CreatePartsBin()
        {
            var root = new GameObject("PartsBin");

            var tray = GameObject.CreatePrimitive(PrimitiveType.Cube);
            tray.transform.SetParent(root.transform);
            tray.transform.localScale = new Vector3(0.35f, 0.06f, 0.25f);
            tray.transform.localPosition = new Vector3(0, 0.03f, 0);
            tray.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.45f, 0.6f), 0.4f);

            for (int i = -1; i <= 1; i += 2)
            {
                var wall = GameObject.CreatePrimitive(PrimitiveType.Cube);
                wall.transform.SetParent(root.transform);
                wall.transform.localScale = new Vector3(0.01f, 0.04f, 0.2f);
                wall.transform.localPosition = new Vector3(i * 0.08f, 0.06f, 0);
                wall.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.35f, 0.5f), 0.3f);
            }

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

            var body = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            body.transform.SetParent(root.transform);
            body.transform.localScale = new Vector3(0.25f, 0.04f, 0.25f);
            body.transform.localPosition = new Vector3(0, 0, 0);
            body.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.9f, 0.85f), 0.3f);

            var frame = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            frame.transform.SetParent(root.transform);
            frame.transform.localScale = new Vector3(0.28f, 0.03f, 0.28f);
            frame.transform.localPosition = new Vector3(0, -0.005f, 0);
            frame.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.15f, 0.17f), 0.6f);

            var hourHand = GameObject.CreatePrimitive(PrimitiveType.Cube);
            hourHand.transform.SetParent(root.transform);
            hourHand.transform.localScale = new Vector3(0.02f, 0.01f, 0.08f);
            hourHand.transform.localPosition = new Vector3(0, 0.025f, 0.04f);
            hourHand.transform.localRotation = Quaternion.Euler(0, 0, 30);
            hourHand.GetComponent<MeshRenderer>().material = NewMat(Color.black, 0.5f);

            var minHand = GameObject.CreatePrimitive(PrimitiveType.Cube);
            minHand.transform.SetParent(root.transform);
            minHand.transform.localScale = new Vector3(0.015f, 0.01f, 0.1f);
            minHand.transform.localPosition = new Vector3(0.01f, 0.025f, 0.02f);
            minHand.transform.localRotation = Quaternion.Euler(0, 0, -15);
            minHand.GetComponent<MeshRenderer>().material = NewMat(new Color(0.2f, 0.2f, 0.2f), 0.5f);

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

            var paper = GameObject.CreatePrimitive(PrimitiveType.Cube);
            paper.transform.SetParent(root.transform);
            paper.transform.localScale = new Vector3(0.6f, 0.8f, 0.01f);
            paper.transform.localPosition = new Vector3(0, 0.4f, 0);
            paper.GetComponent<MeshRenderer>().material = NewMat(new Color(0.95f, 0.93f, 0.85f), 0.2f);

            var stripe = GameObject.CreatePrimitive(PrimitiveType.Cube);
            stripe.transform.SetParent(root.transform);
            stripe.transform.localScale = new Vector3(0.55f, 0.06f, 0.005f);
            stripe.transform.localPosition = new Vector3(0, 0.6f, 0.006f);
            stripe.GetComponent<MeshRenderer>().material = NewMat(new Color(0.9f, 0.2f, 0.15f), 0.3f);

            var img = GameObject.CreatePrimitive(PrimitiveType.Cube);
            img.transform.SetParent(root.transform);
            img.transform.localScale = new Vector3(0.3f, 0.3f, 0.005f);
            img.transform.localPosition = new Vector3(0, 0.35f, 0.006f);
            img.GetComponent<MeshRenderer>().material = NewMat(new Color(0.15f, 0.4f, 0.7f), 0.5f);

            return root;
        }

        private static readonly System.Collections.Generic.Dictionary<(Color, float), Material> materialCache = new System.Collections.Generic.Dictionary<(Color, float), Material>();
        private static Shader urpLitShader;

        public static Material NewMat(Color color, float smoothness)
        {
            var key = (color, smoothness);
            if (materialCache.TryGetValue(key, out var cached) && cached != null)
                return cached;

            if (urpLitShader == null)
                urpLitShader = Shader.Find("Universal Render Pipeline/Lit");

            var mat = new Material(urpLitShader);
            mat.color = color;
            mat.SetFloat("_Smoothness", smoothness);
            materialCache[key] = mat;
            return mat;
        }

        /// <summary>
        /// Visual options for a workbench tier (color + optional accessories). Accessories
        /// are grouped as named children under "BenchModel" so they can be toggled later:
        /// BenchDrawer, BenchLamp, BenchMonitor, BenchToolShelf.
        /// </summary>
        public struct BenchModelOptions
        {
            public Color topColor;
            public bool showDrawer;
            public bool showLamp;
            public bool showMonitor;
            public bool showToolShelf;

            public static BenchModelOptions Default()
            {
                return new BenchModelOptions
                {
                    topColor = new Color(0.4f, 0.47f, 0.55f),
                    showDrawer = true
                };
            }
        }

        /// <summary>
        /// Recolors the work surface of a bench built by CreateDetailedBench (child named
        /// "BenchModel/BenchTop"). Bench tier upgrades are visualized by color, not size.
        /// </summary>
        public static void ApplyBenchTierColor(GameObject root, Color color)
        {
            var options = BenchModelOptions.Default();
            options.topColor = color;
            ApplyBenchOptions(root, options, false);
        }

        /// <summary>
        /// Applies tier color + accessory visibility to a bench built by CreateDetailedBench.
        /// Missing accessory children are created on demand, so a base bench can gain a lamp,
        /// monitor or tool shelf without being rebuilt.
        /// </summary>
        public static void ApplyBenchOptions(GameObject root, BenchModelOptions options, bool applyAccessories = true)
        {
            if (root == null) return;
            RecolorBenchTop(root, options.topColor);
            if (!applyAccessories) return;

            var bench = root.transform.Find("BenchModel");
            EnsureBenchAccessories(bench != null ? bench : root.transform, options);
        }

        private static void RecolorBenchTop(GameObject root, Color color)
        {
            var top = root.transform.Find("BenchModel/BenchTop");
            if (top == null) return;
            var mr = top.GetComponent<MeshRenderer>();
            if (mr == null) return;

            if (Application.isPlaying)
            {
                mr.material.color = color;
                return;
            }

            var sharedMaterial = mr.sharedMaterial;
            if (sharedMaterial == null) return;
            if (!sharedMaterial.name.EndsWith(" [Editor Instance]"))
            {
                sharedMaterial = new Material(sharedMaterial);
                sharedMaterial.name = mr.name + " [Editor Instance]";
                mr.sharedMaterial = sharedMaterial;
            }
            sharedMaterial.color = color;
        }

        private static void EnsureBenchAccessories(Transform bench, BenchModelOptions options)
        {
            if (bench == null) return;

            var wrappedDrawer = bench.Find("BenchDrawer");
            var directDrawer = bench.Find("drawer");
            if (wrappedDrawer == null && options.showDrawer && directDrawer == null)
            {
                wrappedDrawer = new GameObject("BenchDrawer").transform;
                wrappedDrawer.SetParent(bench, false);
                CreateDrawerPieces(wrappedDrawer);
            }
            if (wrappedDrawer != null)
            {
                wrappedDrawer.gameObject.SetActive(options.showDrawer);
            }
            else
            {
                if (directDrawer != null) directDrawer.gameObject.SetActive(options.showDrawer);
                var directHandle = bench.Find("handle");
                if (directHandle != null) directHandle.gameObject.SetActive(options.showDrawer);
            }

            EnsureAccessory(bench, "BenchLamp", options.showLamp, CreateLampPieces);
            EnsureAccessory(bench, "BenchMonitor", options.showMonitor, CreateMonitorPieces);
            EnsureAccessory(bench, "BenchToolShelf", options.showToolShelf, CreateToolShelfPieces);
        }

        private static void EnsureAccessory(Transform bench, string name, bool active, System.Action<Transform> builder)
        {
            var child = bench.Find(name);
            if (child == null && active)
            {
                child = new GameObject(name).transform;
                child.SetParent(bench, false);
                child.localPosition = Vector3.zero;
                child.localRotation = Quaternion.identity;
                builder(child);
            }
            if (child != null)
                child.gameObject.SetActive(active);
        }

        private static void CreateDrawerPieces(Transform parent)
        {
            var drawer = GameObject.CreatePrimitive(PrimitiveType.Cube);
            drawer.name = "drawer";
            drawer.transform.SetParent(parent, false);
            drawer.transform.localPosition = new Vector3(0, 0.23f, -0.43f);
            drawer.transform.localScale = new Vector3(1.2f, 0.08f, 0.04f);
            drawer.GetComponent<MeshRenderer>().material = NewMat(new Color(0.25f, 0.3f, 0.35f), 0.5f);
            DisableCollider(drawer);

            var handle = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            handle.name = "handle";
            handle.transform.SetParent(parent, false);
            handle.transform.localPosition = new Vector3(0, 0.25f, -0.45f);
            handle.transform.localScale = new Vector3(0.15f, 0.01f, 0.15f);
            handle.GetComponent<MeshRenderer>().material = NewMat(new Color(0.7f, 0.7f, 0.75f), 0.8f);
            DisableCollider(handle);
        }

        private static void CreateLampPieces(Transform parent)
        {
            var baseMat = NewMat(new Color(0.25f, 0.25f, 0.28f), 0.4f);
            var headMat = NewMat(new Color(0.12f, 0.12f, 0.14f), 0.3f);

            CreatePiece(parent, "LampBase", PrimitiveType.Cylinder, new Vector3(0.9f, 0.405f, 0.42f), new Vector3(0.09f, 0.02f, 0.09f), baseMat);
            CreatePiece(parent, "LampPole", PrimitiveType.Cylinder, new Vector3(0.9f, 0.52f, 0.42f), new Vector3(0.035f, 0.14f, 0.035f), baseMat);
            CreatePiece(parent, "LampArm", PrimitiveType.Cube, new Vector3(0.9f, 0.64f, 0.34f), new Vector3(0.05f, 0.03f, 0.2f), baseMat);
            CreatePiece(parent, "LampHead", PrimitiveType.Cube, new Vector3(0.9f, 0.665f, 0.26f), new Vector3(0.22f, 0.07f, 0.16f), headMat);
        }

        private static void CreateMonitorPieces(Transform parent)
        {
            var darkMat = NewMat(new Color(0.1f, 0.11f, 0.13f), 0.3f);
            var standMat = NewMat(new Color(0.28f, 0.28f, 0.3f), 0.5f);
            var screenMat = NewMat(new Color(0.2f, 0.55f, 0.85f), 0.6f);

            CreatePiece(parent, "MonitorStand", PrimitiveType.Cube, new Vector3(-0.9f, 0.47f, -0.25f), new Vector3(0.05f, 0.1f, 0.05f), standMat);
            CreatePiece(parent, "MonitorBase", PrimitiveType.Cube, new Vector3(-0.9f, 0.42f, -0.25f), new Vector3(0.16f, 0.02f, 0.1f), standMat);
            CreatePiece(parent, "MonitorShell", PrimitiveType.Cube, new Vector3(-0.9f, 0.63f, -0.25f), new Vector3(0.34f, 0.22f, 0.045f), darkMat);
            CreatePiece(parent, "MonitorScreen", PrimitiveType.Cube, new Vector3(-0.9f, 0.63f, -0.273f), new Vector3(0.3f, 0.18f, 0.01f), screenMat);
        }

        private static void CreateToolShelfPieces(Transform parent)
        {
            var woodMat = NewMat(new Color(0.42f, 0.3f, 0.18f), 0.4f);
            var backMat = NewMat(new Color(0.36f, 0.26f, 0.16f), 0.4f);

            CreatePiece(parent, "ShelfBoard", PrimitiveType.Cube, new Vector3(0f, 0.55f, 0.5f), new Vector3(1f, 0.04f, 0.24f), woodMat);
            CreatePiece(parent, "ShelfBack", PrimitiveType.Cube, new Vector3(0f, 0.64f, 0.61f), new Vector3(1f, 0.14f, 0.03f), backMat);

            CreatePiece(parent, "ShelfTool_1", PrimitiveType.Cube, new Vector3(-0.3f, 0.6f, 0.5f), new Vector3(0.09f, 0.06f, 0.09f), NewMat(new Color(0.8f, 0.25f, 0.2f), 0.3f));
            CreatePiece(parent, "ShelfTool_2", PrimitiveType.Cube, new Vector3(0f, 0.61f, 0.5f), new Vector3(0.08f, 0.08f, 0.08f), NewMat(new Color(0.9f, 0.7f, 0.2f), 0.3f));
            CreatePiece(parent, "ShelfTool_3", PrimitiveType.Cube, new Vector3(0.3f, 0.6f, 0.5f), new Vector3(0.09f, 0.05f, 0.09f), NewMat(new Color(0.25f, 0.55f, 0.85f), 0.3f));
        }

        private static GameObject CreatePiece(Transform parent, string name, PrimitiveType type, Vector3 localPosition, Vector3 localScale, Material material)
        {
            var go = GameObject.CreatePrimitive(type);
            go.name = name;
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPosition;
            go.transform.localScale = localScale;
            var renderer = go.GetComponent<MeshRenderer>();
            if (renderer != null && material != null) renderer.sharedMaterial = material;
            DisableCollider(go);
            return go;
        }

        private static void DisableCollider(GameObject go)
        {
            var collider = go.GetComponent<Collider>();
            if (collider != null) collider.enabled = false;
        }

        /// <summary>
        /// Builds the low-poly workbench model under the given parent. The work surface
        /// ("BenchModel/BenchTop") carries the tier color; the drawer lives under a
        /// "BenchDrawer" wrapper and optional accessories (BenchLamp / BenchMonitor /
        /// BenchToolShelf) are created from the flags in options.
        /// </summary>
        public static GameObject CreateDetailedBench(GameObject parent, float scale = 1f, BenchModelOptions? options = null)
        {
            var opt = options ?? BenchModelOptions.Default();

            var bench = new GameObject("BenchModel");
            bench.transform.SetParent(parent.transform);
            bench.transform.localPosition = Vector3.zero;
            bench.transform.localScale = Vector3.one * scale;

            var top = GameObject.CreatePrimitive(PrimitiveType.Cube);
            top.name = "BenchTop";
            top.transform.SetParent(bench.transform);
            top.transform.localPosition = new Vector3(0, 0.35f, 0);
            top.transform.localScale = new Vector3(2.8f, 0.08f, 1f);
            top.GetComponent<MeshRenderer>().material = NewMat(opt.topColor, 0.6f);

            var body = GameObject.CreatePrimitive(PrimitiveType.Cube);
            body.transform.SetParent(bench.transform);
            body.transform.localPosition = new Vector3(0, 0.2f, 0);
            body.transform.localScale = new Vector3(2.6f, 0.22f, 0.9f);
            body.GetComponent<MeshRenderer>().material = NewMat(new Color(0.3f, 0.37f, 0.45f), 0.4f);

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

            var cross = GameObject.CreatePrimitive(PrimitiveType.Cube);
            cross.transform.SetParent(bench.transform);
            cross.transform.localPosition = new Vector3(0, 0.12f, 0);
            cross.transform.localScale = new Vector3(2.5f, 0.03f, 0.05f);
            cross.GetComponent<MeshRenderer>().material = NewMat(new Color(0.22f, 0.22f, 0.24f), 0.4f);

            if (opt.showDrawer)
            {
                var drawerRoot = new GameObject("BenchDrawer");
                drawerRoot.transform.SetParent(bench.transform, false);
                drawerRoot.transform.localPosition = Vector3.zero;
                drawerRoot.transform.localRotation = Quaternion.identity;
                CreateDrawerPieces(drawerRoot.transform);
            }

            EnsureBenchAccessories(bench.transform, opt);

            return bench;
        }
    }
}

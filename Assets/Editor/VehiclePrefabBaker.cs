using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;
using ElectronicsRepairTycoon.Systems.Exterior;
using ElectronicsRepairTycoon.Utils;

public static class VehiclePrefabBaker
{
    private const string PrefabDir = "Assets/Resources/Prefabs/Exterior";
    private const string MaterialDir = "Assets/Materials/Exterior";
    private const string ShowcaseScenePath = "Assets/Scenes/VehicleShowcase.unity";
    private const string PackModelsDir = "Assets/Models/Vehicles";
    private const string PackPalettesDir = "Assets/Materials/Exterior/Palettes";

    private struct FbxDef
    {
        public string model;
        public string fbxPath;
        public string palettePath;
        public float targetLength;
    }

    private static readonly FbxDef[] FbxDefs =
    {
        new FbxDef { model = "Car_1", fbxPath = PackModelsDir + "/Car 1.fbx", palettePath = PackPalettesDir + "/Palette_Blue.png", targetLength = 2.4f },
        new FbxDef { model = "Car_2", fbxPath = PackModelsDir + "/Car 2.fbx", palettePath = PackPalettesDir + "/Palette_Green.png", targetLength = 2.4f },
        new FbxDef { model = "Car_3", fbxPath = PackModelsDir + "/Car 3.fbx", palettePath = PackPalettesDir + "/Palette_Red.png", targetLength = 2.4f },
        new FbxDef { model = "Car_4", fbxPath = PackModelsDir + "/Car 4.fbx", palettePath = PackPalettesDir + "/Palette_Yellow.png", targetLength = 2.4f },
        new FbxDef { model = "Car_5", fbxPath = PackModelsDir + "/Car 5.fbx", palettePath = PackPalettesDir + "/Palette_Silver.png", targetLength = 2.4f },
        new FbxDef { model = "Car_6", fbxPath = PackModelsDir + "/Car 6.fbx", palettePath = PackPalettesDir + "/Palette_Purple.png", targetLength = 2.4f },
        new FbxDef { model = "Policecar", fbxPath = PackModelsDir + "/Policecar.fbx", palettePath = PackPalettesDir + "/Palette_Blue.png", targetLength = 2.4f },
        new FbxDef { model = "Truck_1", fbxPath = PackModelsDir + "/Truck 1.fbx", palettePath = PackPalettesDir + "/Palette_Red.png", targetLength = 4.5f },
        new FbxDef { model = "Truck_2", fbxPath = PackModelsDir + "/Truck 2.fbx", palettePath = PackPalettesDir + "/Palette_Yellow.png", targetLength = 4.5f },
        new FbxDef { model = "Bus_City", fbxPath = PackModelsDir + "/Bus.fbx", palettePath = PackPalettesDir + "/Palette_Green.png", targetLength = 4.5f }
    };

    private static readonly Dictionary<Color, Material> materials = new Dictionary<Color, Material>();
    private static readonly Dictionary<string, Material> paletteMaterials = new Dictionary<string, Material>();

    [MenuItem("Tools/Exterior/Générer les prefabs véhicules")]
    public static void BakeAll()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, génération reportée...");
            EditorApplication.playModeStateChanged += RunWhenEditMode;
            EditorApplication.ExitPlaymode();
            return;
        }

        RunBake();
    }

    private static void RunWhenEditMode(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredEditMode) return;
        EditorApplication.playModeStateChanged -= RunWhenEditMode;
        BakeAll();
    }

    private static void RunBake()
    {
        string originalScenePath = SceneManager.GetActiveScene().path;

        EnsureFolder(PrefabDir);
        EnsureFolder(MaterialDir);
        materials.Clear();
        paletteMaterials.Clear();

        foreach (var def in FbxDefs)
            BakeVehicle(def);

        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();

        BuildShowcaseScene();

        if (!string.IsNullOrEmpty(originalScenePath) && originalScenePath != ShowcaseScenePath)
            EditorSceneManager.OpenScene(originalScenePath, OpenSceneMode.Single);

        Debug.Log("[Dbg][Bake] Prefabs véhicules générés: " + PrefabDir + " (" + ShowcaseScenePath + ")");
    }

    private static void BakeVehicle(FbxDef def)
    {
        GameObject root = BuildFromFbx(def);
        if (root == null)
            root = VehicleBuilder.Build(def.model, ResolveType(def.model), new Color(0.50f, 0.50f, 0.50f), GetOrCreateMaterial);

        root.transform.position = Vector3.zero;
        root.transform.rotation = Quaternion.identity;

        EnsureAssetMaterials(root, def.model, def.palettePath);

        var path = PrefabDir + "/" + def.model + ".prefab";
        PrefabUtility.SaveAsPrefabAsset(root, path);
        UnityEngine.Object.DestroyImmediate(root);
        Debug.Log("[Dbg][Bake] " + path);
    }

    private static VehicleType ResolveType(string modelName)
    {
        if (modelName.StartsWith("Truck")) return VehicleType.Van;
        if (modelName.StartsWith("Bus")) return VehicleType.Bus;
        return VehicleType.Family;
    }

    private static GameObject BuildFromFbx(FbxDef def)
    {
        var model = AssetDatabase.LoadAssetAtPath<GameObject>(def.fbxPath);
        if (model == null)
        {
            Debug.LogWarning("[Dbg][Bake] FBX " + def.model + " introuvable (" + def.fbxPath + "), fallback procédural.");
            return null;
        }

        var root = new GameObject(def.model);
        root.transform.localScale = Vector3.one;
        root.transform.localRotation = Quaternion.identity;

        var modelRoot = CloneFbxNode(model.transform, root.transform, "VehicleModel", def.palettePath);

        Bounds raw = GetCombinedBounds(root);
        float scaleFactor = raw.size.x > 0.0001f ? def.targetLength / raw.size.x : 1f;
        modelRoot.localScale = Vector3.Scale(modelRoot.localScale, Vector3.one * scaleFactor);

        AlignVehicleToWheels(modelRoot);
        WrapVehicleWheels(modelRoot);
        AttachHeadlightsToFbxVehicle(root, def);

        Bounds bounds = GetCombinedBounds(root);
        Debug.Log("[Dbg][Bake] " + def.model + " converti: size=" + bounds.size + " scaleFactor=" + scaleFactor +
            " offset=" + modelRoot.localPosition);
        return root;
    }

    private static void AttachHeadlightsToFbxVehicle(GameObject root, FbxDef def)
    {
        Bounds bounds = GetCombinedBounds(root);
        float frontX = bounds.max.x - 0.05f;
        float headlightY = Mathf.Max(bounds.min.y + 0.10f, bounds.min.y + bounds.size.y * 0.35f);
        float sideOffset = bounds.size.z * 0.32f;

        CreateFbxHeadlight(root.transform, "VehicleHeadlight_Left", new Vector3(frontX, headlightY, -sideOffset));
        CreateFbxHeadlight(root.transform, "VehicleHeadlight_Right", new Vector3(frontX, headlightY, sideOffset));
    }

    private static void CreateFbxHeadlight(Transform parent, string name, Vector3 localPosition)
    {
        var lightObj = new GameObject(name);
        lightObj.transform.SetParent(parent, false);
        lightObj.transform.localPosition = localPosition;
        lightObj.transform.localRotation = Quaternion.Euler(10f, 90f, 0f);

        var light = lightObj.AddComponent<Light>();
        light.type = LightType.Spot;
        light.range = 8.0f;
        light.spotAngle = 48f;
        light.innerSpotAngle = 28f;
        light.intensity = 2.8f;
        light.color = new Color(1f, 0.90f, 0.65f);
        light.shadows = LightShadows.None;
        light.enabled = true;
    }

    private static void AlignVehicleToWheels(Transform modelRoot)
    {
        var wheelRenderers = new List<Renderer>();
        foreach (var wheel in modelRoot.GetComponentsInChildren<Transform>(true))
        {
            if (wheel == modelRoot || !wheel.name.StartsWith("Wheel")) continue;

            var renderer = wheel.GetComponent<Renderer>();
            if (renderer != null && renderer.enabled)
                wheelRenderers.Add(renderer);
        }

        if (wheelRenderers.Count == 0)
        {
            Bounds bounds = GetCombinedBounds(modelRoot.gameObject);
            modelRoot.localPosition = new Vector3(-bounds.center.x, -bounds.min.y, -bounds.center.z);
            return;
        }

        Vector3 wheelCenter = Vector3.zero;
        float wheelBottom = float.PositiveInfinity;
        for (int i = 0; i < wheelRenderers.Count; i++)
        {
            var renderer = wheelRenderers[i];
            wheelCenter += modelRoot.InverseTransformPoint(renderer.bounds.center);
            wheelBottom = Mathf.Min(wheelBottom, modelRoot.InverseTransformPoint(new Vector3(
                modelRoot.position.x, renderer.bounds.min.y, modelRoot.position.z)).y);
        }

        wheelCenter /= wheelRenderers.Count;
        Vector3 localOffset = new Vector3(-wheelCenter.x, -wheelBottom, -wheelCenter.z);
        modelRoot.localPosition += modelRoot.localRotation * Vector3.Scale(localOffset, modelRoot.localScale);
    }

    private static void WrapVehicleWheels(Transform modelRoot)
    {
        var wheels = new List<Transform>();
        foreach (var wheel in modelRoot.GetComponentsInChildren<Transform>(true))
        {
            if (wheel == modelRoot) continue;
            if (!wheel.name.StartsWith("Wheel")) continue;
            if (wheel.GetComponent<MeshFilter>() == null) continue;
            wheels.Add(wheel);
        }

        for (int i = 0; i < wheels.Count; i++)
        {
            var wheel = wheels[i];
            var renderer = wheel.GetComponent<MeshRenderer>();
            if (renderer == null) continue;

            float diameter = Mathf.Max(0.3f, Mathf.Max(renderer.bounds.size.x,
                Mathf.Max(renderer.bounds.size.y, renderer.bounds.size.z)));
            Vector3 center = renderer.bounds.center;
            Quaternion rotation = wheel.rotation;

            var pivot = new GameObject("WheelPivot").transform;
            pivot.SetParent(modelRoot, false);
            pivot.position = center;
            pivot.rotation = rotation;
            pivot.localScale = Vector3.one;

            wheel.SetParent(pivot, true);

            var core = new GameObject("WheelCore").transform;
            core.SetParent(pivot, false);
            core.localPosition = Vector3.zero;
            core.localRotation = Quaternion.identity;
            core.localScale = new Vector3(diameter, diameter, diameter);
        }
    }

    private static Transform CloneFbxNode(Transform source, Transform parent, string forcedName, string palettePath)
    {
        var node = new GameObject(!string.IsNullOrEmpty(forcedName) ? forcedName : source.name).transform;
        node.SetParent(parent, false);
        node.localPosition = source.localPosition;
        node.localRotation = source.localRotation;
        node.localScale = source.localScale;

        var filter = source.GetComponent<MeshFilter>();
        if (filter != null && filter.sharedMesh != null)
        {
            var meshFilter = node.gameObject.AddComponent<MeshFilter>();
            meshFilter.sharedMesh = filter.sharedMesh;

            var meshRenderer = node.gameObject.AddComponent<MeshRenderer>();
            int sub = Mathf.Max(1, filter.sharedMesh.subMeshCount);
            var mats = new Material[sub];
            bool headlightEmission = !source.name.StartsWith("Wheel");
            for (int i = 0; i < sub; i++)
                mats[i] = GetPaletteMaterial(palettePath, headlightEmission);
            meshRenderer.sharedMaterials = mats;
        }

        for (int i = 0; i < source.childCount; i++)
            CloneFbxNode(source.GetChild(i), node, null, palettePath);

        return node;
    }

    private static Material GetPaletteMaterial(string palettePath, bool headlightEmission)
    {
        string cacheKey = palettePath + (headlightEmission ? "|emission" : "|base");
        if (paletteMaterials.TryGetValue(cacheKey, out var cached) && cached != null)
            return cached;

        var palette = AssetDatabase.LoadAssetAtPath<Texture2D>(palettePath);
        var material = new Material(Shader.Find("Universal Render Pipeline/Lit"));
        material.name = "Vehicle_Palette_" + System.IO.Path.GetFileNameWithoutExtension(palettePath)
            + (headlightEmission ? "_HeadlightEmission" : string.Empty);
        if (palette != null && material.HasProperty("_BaseMap"))
            material.SetTexture("_BaseMap", palette);
        if (headlightEmission)
        {
            var emissionMask = GetOrCreateEmissionMask(palettePath);
            if (emissionMask != null && material.HasProperty("_EmissionMap"))
                material.SetTexture("_EmissionMap", emissionMask);
            if (material.HasProperty("_EmissionColor"))
                material.SetColor("_EmissionColor", new Color(4.2f, 3.2f, 1.15f, 1f));
            SetEmissionKeyword(material, true);
        }
        if (material.HasProperty("_BaseColor"))
            material.SetColor("_BaseColor", Color.white);
        MakeMatte(material);
        material.enableInstancing = true;

        paletteMaterials[cacheKey] = material;
        return material;
    }

    private static void MakeMatte(Material material)
    {
        if (material == null) return;
        if (material.HasProperty("_Smoothness"))
            material.SetFloat("_Smoothness", 0f);
        if (material.HasProperty("_Metallic"))
            material.SetFloat("_Metallic", 0f);
    }

    private static void SetEmissionKeyword(Material material, bool enabled)
    {
        if (material == null || material.shader == null) return;

        if (enabled)
            material.EnableKeyword("_EMISSION");
        else
            material.DisableKeyword("_EMISSION");

        var keyword = new LocalKeyword(material.shader, "_EMISSION");
        if (keyword.isValid)
            material.SetKeyword(keyword, enabled);

        if (AssetDatabase.Contains(material))
        {
            var so = new SerializedObject(material);
            var validKwProp = so.FindProperty("m_ValidKeywords");
            if (validKwProp != null && validKwProp.isArray)
            {
                bool found = false;
                for (int i = 0; i < validKwProp.arraySize; i++)
                {
                    if (validKwProp.GetArrayElementAtIndex(i).stringValue == "_EMISSION")
                    {
                        found = true;
                        if (!enabled) validKwProp.DeleteArrayElementAtIndex(i);
                        break;
                    }
                }
                if (enabled && !found)
                {
                    int index = validKwProp.arraySize;
                    validKwProp.arraySize = index + 1;
                    validKwProp.GetArrayElementAtIndex(index).stringValue = "_EMISSION";
                }
                so.ApplyModifiedProperties();
            }
        }
    }

    private static Texture2D GetOrCreateEmissionMask(string palettePath)
    {
        string paletteName = System.IO.Path.GetFileNameWithoutExtension(palettePath);
        string maskPath = MaterialDir + "/EmissionMask_" + paletteName + ".png";
        string projectRoot = Directory.GetParent(Application.dataPath).FullName;
        string paletteAbsolutePath = Path.Combine(projectRoot, palettePath.Replace('/', Path.DirectorySeparatorChar));
        byte[] sourceBytes = File.ReadAllBytes(paletteAbsolutePath);
        var source = new Texture2D(2, 2, TextureFormat.RGBA32, false, true);
        if (!source.LoadImage(sourceBytes, false))
        {
            UnityEngine.Object.DestroyImmediate(source);
            Debug.LogWarning("[Dbg][Bake] Palette illisible pour le masque emissif: " + palettePath);
            return null;
        }

        Color[] sourcePixels = source.GetPixels();
        Color[] maskPixels = new Color[sourcePixels.Length];
        Color headlightColor = new Color(248f / 255f, 240f / 255f, 153f / 255f, 1f);
        for (int i = 0; i < sourcePixels.Length; i++)
        {
            Color pixel = sourcePixels[i];
            float distance = Vector3.Distance(
                new Vector3(pixel.r, pixel.g, pixel.b),
                new Vector3(headlightColor.r, headlightColor.g, headlightColor.b));
            maskPixels[i] = distance <= 0.02f ? Color.white : Color.black;
        }

        var mask = new Texture2D(source.width, source.height, TextureFormat.RGBA32, false, true);
        mask.filterMode = FilterMode.Point;
        mask.wrapMode = TextureWrapMode.Clamp;
        mask.SetPixels(maskPixels);
        mask.Apply(false, false);

        string absolutePath = Path.Combine(projectRoot, maskPath.Replace('/', Path.DirectorySeparatorChar));
        File.WriteAllBytes(absolutePath, mask.EncodeToPNG());
        UnityEngine.Object.DestroyImmediate(source);
        UnityEngine.Object.DestroyImmediate(mask);

        AssetDatabase.ImportAsset(maskPath, ImportAssetOptions.ForceUpdate);
        return AssetDatabase.LoadAssetAtPath<Texture2D>(maskPath);
    }

    private static Bounds GetCombinedBounds(GameObject root)
    {
        Bounds combined = new Bounds();
        bool any = false;
        foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
        {
            if (renderer == null || !renderer.enabled) continue;
            if (!any)
            {
                combined = renderer.bounds;
                any = true;
            }
            else
            {
                combined.Encapsulate(renderer.bounds);
            }
        }
        return combined;
    }

    private static void EnsureAssetMaterials(GameObject root, string prefabName, string palettePath)
    {
        var emissionMask = GetOrCreateEmissionMask(palettePath);
        var palette = AssetDatabase.LoadAssetAtPath<Texture2D>(palettePath);

        foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
        {
            var rendererMaterials = renderer.sharedMaterials;
            bool changed = false;
            for (int i = 0; i < rendererMaterials.Length; i++)
            {
                string safeName = renderer.name.Replace('/', '_');
                string path = MaterialDir + "/Embedded_" + prefabName + "_" + safeName + "_" + i + ".mat";

                bool isWheel = renderer.name.StartsWith("Wheel") || renderer.name.StartsWith("WheelPivot");
                bool isHeadlightMat = !isWheel && emissionMask != null;

                Material assetMaterial = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (assetMaterial == null)
                {
                    assetMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit"));
                    assetMaterial.name = Path.GetFileNameWithoutExtension(path);
                    AssetDatabase.CreateAsset(assetMaterial, path);
                }

                if (palette != null && assetMaterial.HasProperty("_BaseMap"))
                    assetMaterial.SetTexture("_BaseMap", palette);
                if (assetMaterial.HasProperty("_BaseColor"))
                    assetMaterial.SetColor("_BaseColor", Color.white);
                MakeMatte(assetMaterial);
                assetMaterial.enableInstancing = true;

                if (isHeadlightMat)
                {
                    if (assetMaterial.HasProperty("_EmissionMap"))
                        assetMaterial.SetTexture("_EmissionMap", emissionMask);
                    if (assetMaterial.HasProperty("_EmissionColor"))
                        assetMaterial.SetColor("_EmissionColor", new Color(6.0f, 5.0f, 2.0f, 1f));
                    SetEmissionKeyword(assetMaterial, true);
                }

                EditorUtility.SetDirty(assetMaterial);

                if (rendererMaterials[i] != assetMaterial)
                {
                    rendererMaterials[i] = assetMaterial;
                    changed = true;
                }
            }

            if (changed)
                renderer.sharedMaterials = rendererMaterials;
        }

        AssetDatabase.SaveAssets();
    }

    private static Material GetOrCreateMaterial(Color color)
    {
        if (materials.TryGetValue(color, out var material) && material != null)
            return material;

        string hex = ColorUtility.ToHtmlStringRGB(color);
        string path = MaterialDir + "/Vehicle_" + hex + ".mat";
        material = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (material == null)
        {
            material = ModelGenerator.NewMat(color, 0f);
            material.enableInstancing = true;
            material.name = "Vehicle_" + hex;
            AssetDatabase.CreateAsset(material, path);
        }

        materials[color] = material;
        return material;
    }

    private static void BuildShowcaseScene()
    {
        var scene = EditorSceneManager.NewScene(NewSceneSetup.DefaultGameObjects, NewSceneMode.Single);

        var ground = GameObject.CreatePrimitive(PrimitiveType.Cube);
        ground.name = "ShowcaseGround";
        ground.transform.position = new Vector3(0f, -0.05f, 0f);
        ground.transform.localScale = new Vector3(52f, 0.1f, 6f);
        var groundRenderer = ground.GetComponent<MeshRenderer>();
        if (groundRenderer != null)
            groundRenderer.sharedMaterial = ModelGenerator.NewMat(new Color(0.42f, 0.46f, 0.44f), 0f);

        float cursor = -22f;
        foreach (var def in FbxDefs)
        {
            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(PrefabDir + "/" + def.model + ".prefab");
            if (prefab == null)
            {
                Debug.LogWarning("[Dbg][Bake] Prefab manquant: " + def.model);
                continue;
            }

            var instance = (GameObject)PrefabUtility.InstantiatePrefab(prefab);
            float halfLength = GetCombinedBounds(instance).size.x * 0.5f;
            instance.transform.position = new Vector3(cursor + halfLength, 0f, 0f);
            instance.transform.rotation = Quaternion.identity;
            cursor += halfLength * 2f + 1.1f;
        }

        var camera = Camera.main;
        if (camera != null)
        {
            camera.transform.position = new Vector3(0f, 4.5f, -24f);
            camera.transform.rotation = Quaternion.Euler(12f, 0f, 0f);
        }

        EditorSceneManager.SaveScene(scene, ShowcaseScenePath);
    }

    private static void EnsureFolder(string path)
    {
        if (AssetDatabase.IsValidFolder(path)) return;

        string parent = System.IO.Path.GetDirectoryName(path).Replace('\\', '/');
        string folder = System.IO.Path.GetFileName(path);
        if (parent == null || !AssetDatabase.IsValidFolder(parent))
            EnsureFolder(parent);
        AssetDatabase.CreateFolder(parent, folder);
    }
}

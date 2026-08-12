using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using ElectronicsRepairTycoon.Systems.Exterior;
using ElectronicsRepairTycoon.Utils;

public static class VehiclePrefabBaker
{
    private const string PrefabDir = "Assets/Resources/Prefabs/Exterior";
    private const string MaterialDir = "Assets/Materials/Exterior";
    private const string ShowcaseScenePath = "Assets/Scenes/VehicleShowcase.unity";
    private const string PackModelsDir = "Assets/BrokenVector/LowPolyCarPack/Models";
    private const string PackPalettesDir = "Assets/BrokenVector/LowPolyCarPack/Palettes";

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

        EnsureAssetMaterials(root, def.model);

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

        Bounds bounds = GetCombinedBounds(root);
        Debug.Log("[Dbg][Bake] " + def.model + " converti: size=" + bounds.size + " scaleFactor=" + scaleFactor +
            " offset=" + modelRoot.localPosition);
        return root;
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
            for (int i = 0; i < sub; i++)
                mats[i] = GetPaletteMaterial(palettePath);
            meshRenderer.sharedMaterials = mats;
        }

        for (int i = 0; i < source.childCount; i++)
            CloneFbxNode(source.GetChild(i), node, null, palettePath);

        return node;
    }

    private static Material GetPaletteMaterial(string palettePath)
    {
        if (paletteMaterials.TryGetValue(palettePath, out var cached) && cached != null)
            return cached;

        var palette = AssetDatabase.LoadAssetAtPath<Texture2D>(palettePath);
        var material = new Material(Shader.Find("Universal Render Pipeline/Lit"));
        material.name = "Vehicle_Palette_" + System.IO.Path.GetFileNameWithoutExtension(palettePath);
        if (palette != null && material.HasProperty("_BaseMap"))
            material.SetTexture("_BaseMap", palette);
        if (material.HasProperty("_BaseColor"))
            material.SetColor("_BaseColor", Color.white);
        material.enableInstancing = true;

        paletteMaterials[palettePath] = material;
        return material;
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

    private static void EnsureAssetMaterials(GameObject root, string prefabName)
    {
        foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
        {
            var materials = renderer.sharedMaterials;
            for (int i = 0; i < materials.Length; i++)
            {
                var material = materials[i];
                if (material == null || AssetDatabase.Contains(material)) continue;

                string safeName = renderer.name.Replace('/', '_');
                string path = MaterialDir + "/Embedded_" + prefabName + "_" + safeName + "_" + i + ".mat";
                AssetDatabase.DeleteAsset(path);
                AssetDatabase.CreateAsset(material, path);
            }
        }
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

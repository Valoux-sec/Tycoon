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
    private const string BusFbxPath = "Assets/BrokenVector/LowPolyCarPack/Models/Bus.fbx";
    private const string BusPalettePath = "Assets/BrokenVector/LowPolyCarPack/Palettes/Palette_Green.png";
    private const float BusTargetLength = 6.2f;

    private static readonly Dictionary<Color, Material> materials = new Dictionary<Color, Material>();
    private static Material busPaletteMaterial;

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
        busPaletteMaterial = null;

        BakeVehicle("Car_Family", VehicleType.Family, new Color(0.10f, 0.34f, 0.72f));
        BakeVehicle("Car_Sport", VehicleType.Sport, new Color(0.86f, 0.56f, 0.10f));
        BakeVehicle("Van_Service", VehicleType.Van, new Color(0.72f, 0.13f, 0.13f));
        BakeVehicle("Bus_City", VehicleType.Bus, new Color(0.12f, 0.48f, 0.28f));

        AssetDatabase.SaveAssets();
        AssetDatabase.Refresh();

        BuildShowcaseScene();

        if (!string.IsNullOrEmpty(originalScenePath) && originalScenePath != ShowcaseScenePath)
            EditorSceneManager.OpenScene(originalScenePath, OpenSceneMode.Single);

        Debug.Log("[Dbg][Bake] Prefabs véhicules générés: " + PrefabDir + " (" + ShowcaseScenePath + ")");
    }

    private static void BakeVehicle(string name, VehicleType type, Color bodyColor)
    {
        GameObject root = type == VehicleType.Bus ? BuildBusFromFbx(name) : null;
        if (root == null)
            root = VehicleBuilder.Build(name, type, bodyColor, GetOrCreateMaterial);

        root.transform.position = Vector3.zero;
        root.transform.rotation = Quaternion.identity;

        EnsureAssetMaterials(root, name);

        var path = PrefabDir + "/" + name + ".prefab";
        PrefabUtility.SaveAsPrefabAsset(root, path);
        UnityEngine.Object.DestroyImmediate(root);
        Debug.Log("[Dbg][Bake] " + path);
    }

    private static GameObject BuildBusFromFbx(string name)
    {
        var model = AssetDatabase.LoadAssetAtPath<GameObject>(BusFbxPath);
        if (model == null)
        {
            Debug.LogWarning("[Dbg][Bake] FBX bus introuvable (" + BusFbxPath + "), fallback procédural.");
            return null;
        }

        var root = new GameObject(name);
        root.transform.localScale = Vector3.one;
        root.transform.localRotation = Quaternion.identity;

        var modelRoot = CloneFbxNode(model.transform, root.transform, "BusModel");

        Bounds raw = GetCombinedBounds(root);
        float scaleFactor = raw.size.x > 0.0001f ? BusTargetLength / raw.size.x : 1f;
        modelRoot.localScale = Vector3.Scale(modelRoot.localScale, Vector3.one * scaleFactor);

        Bounds bounds = GetCombinedBounds(root);
        modelRoot.localPosition = new Vector3(-bounds.center.x, -bounds.min.y, -bounds.center.z);

        Debug.Log("[Dbg][Bake] Bus FBX converti: size=" + bounds.size + " scaleFactor=" + scaleFactor +
            " offset=" + modelRoot.localPosition);
        return root;
    }

    private static Transform CloneFbxNode(Transform source, Transform parent, string forcedName)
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
                mats[i] = GetBusPaletteMaterial();
            meshRenderer.sharedMaterials = mats;
        }

        for (int i = 0; i < source.childCount; i++)
            CloneFbxNode(source.GetChild(i), node, null);

        return node;
    }

    private static Material GetBusPaletteMaterial()
    {
        if (busPaletteMaterial != null) return busPaletteMaterial;

        var palette = AssetDatabase.LoadAssetAtPath<Texture2D>(BusPalettePath);
        busPaletteMaterial = new Material(Shader.Find("Universal Render Pipeline/Lit"));
        busPaletteMaterial.name = "Bus_Palette_Green";
        if (palette != null && busPaletteMaterial.HasProperty("_BaseMap"))
            busPaletteMaterial.SetTexture("_BaseMap", palette);
        if (busPaletteMaterial.HasProperty("_BaseColor"))
            busPaletteMaterial.SetColor("_BaseColor", Color.white);
        busPaletteMaterial.enableInstancing = true;
        return busPaletteMaterial;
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
        ground.transform.localScale = new Vector3(24f, 0.1f, 6f);
        var groundRenderer = ground.GetComponent<MeshRenderer>();
        if (groundRenderer != null)
            groundRenderer.sharedMaterial = ModelGenerator.NewMat(new Color(0.42f, 0.46f, 0.44f), 0f);

        float cursor = -6f;
        foreach (string name in new[] { "Car_Family", "Car_Sport", "Van_Service", "Bus_City" })
        {
            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(PrefabDir + "/" + name + ".prefab");
            if (prefab == null)
            {
                Debug.LogWarning("[Dbg][Bake] Prefab manquant: " + name);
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
            camera.transform.position = new Vector3(2f, 2.6f, -9f);
            camera.transform.rotation = Quaternion.Euler(15f, 0f, 0f);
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

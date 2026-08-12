using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;
using UnityEngine.Rendering;
using ElectronicsRepairTycoon.Systems;

using Object = UnityEngine.Object;

public class SetupWorkshopEditor
{
    [MenuItem("Tools/Generate Max Workshop Scene")]
    public static void GenerateMaxWorkshopScene()
    {
        var scene = SceneManager.GetActiveScene();
        if (!scene.IsValid() || string.IsNullOrEmpty(scene.path))
        {
            Debug.LogError("An active saved scene is required to generate the max workshop scene.");
            return;
        }

        // Start from the last Ctrl+S so unsaved preview objects cannot accumulate across generations.
        Scene reloadedScene;
        try
        {
            reloadedScene = EditorSceneManager.OpenScene(scene.path, OpenSceneMode.Single);
        }
        catch (System.Exception e)
        {
            Debug.LogError($"Could not revert the active scene to its last saved state: {e.Message}");
            return;
        }

        var gameManager = GameObject.Find("GameManager");
        if (gameManager == null)
        {
            Debug.LogError("GameManager GameObject not found in scene.");
            return;
        }

        var setup = gameManager.GetComponent<IsometricSetup>();
        if (setup == null)
            setup = gameManager.AddComponent<IsometricSetup>();

        setup.CreateEditorPreview();

        var roomController = gameManager.GetComponent<RoomModuleController>();
        if (roomController == null)
            roomController = gameManager.AddComponent<RoomModuleController>();
        roomController.CreateEditorPreview();
        InstallImportedAssetDecor(gameManager);
        AssetDatabase.SaveAssets();

        EditorUtility.SetDirty(gameManager);
        EditorSceneManager.MarkSceneDirty(reloadedScene);
        EditorSceneManager.SaveScene(reloadedScene);
        Debug.Log("Max workshop scene generated from the last saved scene and overwritten.");
    }

    private static void InstallImportedAssetDecor(GameObject gameManager)
    {
        if (gameManager == null) return;

        var main = FindRoom(gameManager, "main_workshop");
        var storage = FindRoom(gameManager, "storage");
        var reception = FindRoom(gameManager, "reception");
        var laboratory = FindRoom(gameManager, "laboratory");
        var office = FindRoom(gameManager, "office");

        var mainDecor = PrepareAssetRoot(main);
        var storageDecor = PrepareAssetRoot(storage);
        var receptionDecor = PrepareAssetRoot(reception);
        var laboratoryDecor = PrepareAssetRoot(laboratory);
        var officeDecor = PrepareAssetRoot(office);

        RemoveGeneratedVisual(storage, "RoomGeometry/ThemeDecor/Shelf_0");
        RemoveGeneratedVisual(storage, "RoomGeometry/ThemeDecor/Shelf_1");
        RemoveGeneratedVisual(reception, "RoomGeometry/ThemeDecor/ReceptionDesk");
        RemoveGeneratedVisual(reception, "RoomGeometry/ThemeDecor/Seat_-1");
        RemoveGeneratedVisual(reception, "RoomGeometry/ThemeDecor/Seat_0");
        RemoveGeneratedVisual(reception, "RoomGeometry/ThemeDecor/Seat_1");
        RemoveGeneratedVisual(office, "RoomGeometry/ThemeDecor/Desk");
        RemoveGeneratedVisual(office, "RoomGeometry/ThemeDecor/Chair");
        RemoveGeneratedVisual(laboratory, "RoomGeometry/ThemeDecor/DiagnosticIsland");
        RemoveGeneratedVisual(laboratory, "RoomGeometry/ThemeDecor/Screen");

        AddAsset(mainDecor, "Electronics_Smartphone", "Assets/Akduman/ToonTastic - Electronic Devices/Prefabs/Prop_Smartphone_00.prefab", new Vector3(3.25f, 0.62f, 1.0f), Vector3.one * 0.35f, Quaternion.Euler(0f, 25f, 0f));
        AddAsset(mainDecor, "Electronics_Camera", "Assets/Akduman/ToonTastic - Electronic Devices/Prefabs/Prop_Camera.prefab", new Vector3(3.9f, 0.7f, 1.05f), Vector3.one * 0.38f, Quaternion.Euler(0f, -20f, 0f));

        AddAsset(storageDecor, "Storage_Rack", "Assets/BrokenVector/LowPolyStoragePack/Prefabs/Storage_Rack_01.prefab", new Vector3(-5.25f, 0f, 0f), Vector3.one * 0.82f, Quaternion.identity);
        AddAsset(storageDecor, "Storage_Box_Blue", "Assets/BrokenVector/LowPolyStoragePack/Prefabs/Box_01_Blue.prefab", new Vector3(-3.8f, 0f, -2.7f), Vector3.one * 0.8f, Quaternion.identity);
        AddAsset(storageDecor, "Storage_Box_Yellow", "Assets/BrokenVector/LowPolyStoragePack/Prefabs/Box_01_Yellow.prefab", new Vector3(-2.8f, 0f, -2.7f), Vector3.one * 0.8f, Quaternion.identity);

        AddAsset(receptionDecor, "Reception_Counter", "Assets/VNB - Office Set/Prefabs/Furniture/counter_a_1.prefab", new Vector3(0f, 0f, 1.35f), Vector3.one * 0.8f, Quaternion.identity);
        AddAsset(receptionDecor, "Reception_Chair_Left", "Assets/VNB - Office Set/Prefabs/Furniture/simple_chair_1.prefab", new Vector3(-2.2f, 0f, -1.5f), Vector3.one * 0.8f, Quaternion.identity);
        AddAsset(receptionDecor, "Reception_Chair_Center", "Assets/VNB - Office Set/Prefabs/Furniture/simple_chair_1.prefab", new Vector3(0f, 0f, -1.5f), Vector3.one * 0.8f, Quaternion.identity);
        AddAsset(receptionDecor, "Reception_Chair_Right", "Assets/VNB - Office Set/Prefabs/Furniture/simple_chair_1.prefab", new Vector3(2.2f, 0f, -1.5f), Vector3.one * 0.8f, Quaternion.identity);

        AddAsset(laboratoryDecor, "Lab_ElectricMotor", "Assets/Toasty Planet Games/Industrial Equipment - Electric Motor/Art/Prefabs/ElectricMotorUnityMaterials/ElectricMotorAndCraddle.prefab", new Vector3(-2.3f, 0f, 0.4f), Vector3.one * 0.72f, Quaternion.Euler(0f, 90f, 0f));
        AddAsset(laboratoryDecor, "Lab_ElectricalMeter", "Assets/Toasty Planet Games/Industrial Equipment - Electric Motor/Art/Prefabs/ElectricMotorUnityMaterials/ElectricalMeterBox.prefab", new Vector3(4.7f, 0f, 2.5f), Vector3.one * 0.65f, Quaternion.Euler(0f, 180f, 0f));

        AddAsset(officeDecor, "Office_Desk", "Assets/VNB - Office Set/Prefabs/Office/desk_1.prefab", new Vector3(0f, 0f, 0.3f), Vector3.one * 0.85f, Quaternion.identity);
        AddAsset(officeDecor, "Office_Chair", "Assets/VNB - Office Set/Prefabs/Office/office_chair.prefab", new Vector3(0f, 0f, -1.35f), Vector3.one * 0.8f, Quaternion.identity);
        AddAsset(officeDecor, "Office_Computer", "Assets/VNB - Office Set/Prefabs/Office/computer_new.prefab", new Vector3(0f, 0.72f, 0.15f), Vector3.one * 0.7f, Quaternion.identity);
        AddAsset(officeDecor, "Office_Bookshelf", "Assets/VNB - Office Set/Prefabs/Furniture/bookshelf.prefab", new Vector3(-5.1f, 0f, 1.5f), Vector3.one * 0.75f, Quaternion.identity);
    }

    private static Transform FindRoom(GameObject gameManager, string roomId)
    {
        return gameManager.transform.Find($"ShopRooms/Room_{roomId}");
    }

    private static Transform PrepareAssetRoot(Transform room)
    {
        if (room == null) return null;
        var existing = room.Find("ImportedAssetDecor");
        if (existing != null)
            Object.DestroyImmediate(existing.gameObject);

        var root = new GameObject("ImportedAssetDecor").transform;
        root.SetParent(room, false);
        return root;
    }

    private static void RemoveGeneratedVisual(Transform room, string relativePath)
    {
        if (room == null || string.IsNullOrEmpty(relativePath)) return;
        var visual = room.Find(relativePath);
        if (visual != null)
            Object.DestroyImmediate(visual.gameObject);
    }

    private static GameObject AddAsset(Transform parent, string name, string assetPath, Vector3 position, Vector3 scale, Quaternion rotation)
    {
        if (parent == null) return null;
        var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(assetPath);
        if (prefab == null)
        {
            Debug.LogWarning($"Imported scene asset not found: {assetPath}");
            return null;
        }

        var instance = PrefabUtility.InstantiatePrefab(prefab, parent) as GameObject;
        if (instance == null) return null;
        instance.name = name;
        instance.transform.localPosition = position;
        instance.transform.localRotation = rotation;
        instance.transform.localScale = scale;
        RemapImportedMaterials(instance);
        foreach (var collider in instance.GetComponentsInChildren<Collider>(true))
            collider.enabled = false;
        return instance;
    }

    private static void RemapImportedMaterials(GameObject root)
    {
        if (root == null) return;
        bool changedAny = false;

        foreach (var renderer in root.GetComponentsInChildren<Renderer>(true))
        {
            if (renderer == null) continue;
            var sourceMaterials = renderer.sharedMaterials;
            if (sourceMaterials == null || sourceMaterials.Length == 0) continue;

            var remappedMaterials = new Material[sourceMaterials.Length];
            bool changed = false;
            for (int i = 0; i < sourceMaterials.Length; i++)
            {
                var source = sourceMaterials[i];
                var remapped = CreateOrUpdateUrpMaterial(source);
                remappedMaterials[i] = remapped != null ? remapped : source;
                changed |= remapped != null && remapped != source;
            }

            if (!changed) continue;
            renderer.sharedMaterials = remappedMaterials;
            PrefabUtility.RecordPrefabInstancePropertyModifications(renderer);
            changedAny = true;
        }

        if (changedAny)
            EditorUtility.SetDirty(root);
    }

    private static Material CreateOrUpdateUrpMaterial(Material source)
    {
        if (source == null) return null;

        var shader = Shader.Find("Universal Render Pipeline/Lit");
        if (shader == null)
        {
            Debug.LogError("Universal Render Pipeline/Lit shader is unavailable; imported materials cannot be remapped.");
            return null;
        }

        const string folder = "Assets/Materials/Imported/URP";
        EnsureFolder("Assets/Materials", "Imported");
        EnsureFolder("Assets/Materials/Imported", "URP");

        string sourcePath = AssetDatabase.GetAssetPath(source);
        string sourceKey = AssetDatabase.AssetPathToGUID(sourcePath);
        if (string.IsNullOrEmpty(sourceKey))
            sourceKey = SanitizeAssetName(source.name);
        string fileName = $"Imported_{SanitizeAssetName(source.name)}_{sourceKey}.mat";
        string materialPath = $"{folder}/{fileName}";

        var material = AssetDatabase.LoadAssetAtPath<Material>(materialPath);
        if (material == null)
        {
            material = new Material(shader);
            material.name = $"Imported_{source.name}_URP";
            AssetDatabase.CreateAsset(material, materialPath);
        }
        else if (material.shader != shader)
        {
            material.shader = shader;
        }

        CopyMaterialProperties(source, material);
        EditorUtility.SetDirty(material);
        return material;
    }

    private static void EnsureFolder(string parent, string folderName)
    {
        string path = $"{parent}/{folderName}";
        if (!AssetDatabase.IsValidFolder(path))
            AssetDatabase.CreateFolder(parent, folderName);
    }

    private static void CopyMaterialProperties(Material source, Material target)
    {
        Texture texture = null;
        string sourceTextureProperty = null;
        if (source.HasProperty("_BaseMap"))
        {
            sourceTextureProperty = "_BaseMap";
            texture = source.GetTexture(sourceTextureProperty);
        }
        if (texture == null && source.HasProperty("_MainTex"))
        {
            sourceTextureProperty = "_MainTex";
            texture = source.GetTexture(sourceTextureProperty);
        }
        if (texture == null)
            texture = source.mainTexture;

        if (target.HasProperty("_BaseMap"))
        {
            target.SetTexture("_BaseMap", texture);
            if (!string.IsNullOrEmpty(sourceTextureProperty))
            {
                target.SetTextureScale("_BaseMap", source.GetTextureScale(sourceTextureProperty));
                target.SetTextureOffset("_BaseMap", source.GetTextureOffset(sourceTextureProperty));
            }
        }

        Color color = Color.white;
        if (source.HasProperty("_BaseColor"))
            color = source.GetColor("_BaseColor");
        else if (source.HasProperty("_Color"))
            color = source.GetColor("_Color");
        if (target.HasProperty("_BaseColor"))
            target.SetColor("_BaseColor", color);

        if (target.HasProperty("_Metallic"))
        {
            float metallic = source.HasProperty("_Metallic") ? source.GetFloat("_Metallic") : 0f;
            target.SetFloat("_Metallic", metallic);
        }
        if (target.HasProperty("_Smoothness"))
        {
            float smoothness = source.HasProperty("_Smoothness")
                ? source.GetFloat("_Smoothness")
                : source.HasProperty("_Glossiness") ? source.GetFloat("_Glossiness") : 0.35f;
            target.SetFloat("_Smoothness", smoothness);
        }

        CopySurfaceProperties(source, target);
        if (source.HasProperty("_EmissionColor") && target.HasProperty("_EmissionColor"))
        {
            target.SetColor("_EmissionColor", source.GetColor("_EmissionColor"));
            if (source.HasProperty("_EmissionMap") && target.HasProperty("_EmissionMap"))
                target.SetTexture("_EmissionMap", source.GetTexture("_EmissionMap"));
            target.EnableKeyword("_EMISSION");
        }
        else
        {
            if (target.HasProperty("_EmissionColor"))
                target.SetColor("_EmissionColor", Color.black);
            target.DisableKeyword("_EMISSION");
        }
    }

    private static void CopySurfaceProperties(Material source, Material target)
    {
        bool cutout = source.HasProperty("_Mode") && Mathf.Approximately(source.GetFloat("_Mode"), 1f);
        bool transparent = source.HasProperty("_Surface")
            ? source.GetFloat("_Surface") > 0.5f
            : source.HasProperty("_Mode") && source.GetFloat("_Mode") >= 2f;

        if (target.HasProperty("_Surface"))
            target.SetFloat("_Surface", transparent ? 1f : 0f);
        if (target.HasProperty("_AlphaClip"))
            target.SetFloat("_AlphaClip", cutout ? 1f : 0f);
        if (cutout)
            target.EnableKeyword("_ALPHATEST_ON");
        else
            target.DisableKeyword("_ALPHATEST_ON");
        if (target.HasProperty("_Cutoff") && source.HasProperty("_Cutoff"))
            target.SetFloat("_Cutoff", source.GetFloat("_Cutoff"));

        if (transparent)
        {
            if (target.HasProperty("_SrcBlend"))
                target.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
            if (target.HasProperty("_DstBlend"))
                target.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
            if (target.HasProperty("_ZWrite"))
                target.SetFloat("_ZWrite", 0f);
            target.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            target.EnableKeyword("_BLENDMODE_ALPHA");
            target.renderQueue = 3000;
        }
        else
        {
            target.DisableKeyword("_SURFACE_TYPE_TRANSPARENT");
            target.DisableKeyword("_BLENDMODE_ALPHA");
            if (target.HasProperty("_ZWrite"))
                target.SetFloat("_ZWrite", 1f);
            target.renderQueue = -1;
        }
    }

    private static string SanitizeAssetName(string value)
    {
        if (string.IsNullOrEmpty(value)) return "Material";
        var chars = value.ToCharArray();
        for (int i = 0; i < chars.Length; i++)
        {
            if (!char.IsLetterOrDigit(chars[i]) && chars[i] != '_')
                chars[i] = '_';
        }
        return new string(chars);
    }
}

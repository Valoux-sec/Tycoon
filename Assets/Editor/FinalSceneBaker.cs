using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Systems.Exterior;

using Object = UnityEngine.Object;

public static class FinalSceneBaker
{
    private const string SourceScenePath = "Assets/Scenes/Main.unity";
    private const string FinalScenePath = "Assets/Scenes/Final.unity";

    [MenuItem("Tools/Final Scene/Générer la scène Final (ajout seul)")]
    public static void GenerateFinalScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, génération reportée...");
            EditorApplication.playModeStateChanged += RunWhenEditMode;
            EditorApplication.ExitPlaymode();
            return;
        }

        RunFinalBake(addOnly: true);
    }

    private static void RunWhenEditMode(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredEditMode) return;
        EditorApplication.playModeStateChanged -= RunWhenEditMode;
        GenerateFinalScene();
    }

    public static void RunFinalBake(bool addOnly = false)
    {
        // Régénération incrémentale : on repart de la scène Final existante (si elle a
        // déjà été générée) pour conserver les éditions manuelles. Supprime Final.unity
        // pour repartir d'un bake propre depuis Main.unity.
        // addOnly = true -> ne crée QUE ce qui manque, sans détruire/repositionner l'existant.
        bool fromFinal = System.IO.File.Exists(FinalScenePath);
        string basePath = fromFinal ? FinalScenePath : SourceScenePath;

        if (!System.IO.File.Exists(basePath))
        {
            Debug.LogError("[Dbg][Bake] Scène de base introuvable : " + basePath);
            return;
        }

        var scene = EditorSceneManager.OpenScene(basePath, OpenSceneMode.Single);

        var gameManager = GameObject.Find("GameManager");
        if (gameManager == null)
        {
            Debug.LogError("[Dbg][Bake] GameManager GameObject introuvable dans la scène source.");
            return;
        }

        var bakeState = gameManager.GetComponent<FinalSceneBakeState>();
        if (bakeState == null)
            bakeState = gameManager.AddComponent<FinalSceneBakeState>();

        HashSet<string> presentBefore = null;
        HashSet<string> tombstones = null;
        if (addOnly)
        {
            presentBefore = CollectScenePaths(scene);
            tombstones = ApplyTombstoneDetection(bakeState, presentBefore);
            Debug.Log("[Dbg][Bake] Bake incrémental : " + tombstones.Count + " suppression(s) utilisateur respectée(s).");
        }
        else
        {
            bakeState.TombstonePaths.Clear();
            bakeState.ManifestPaths.Clear();
        }

        var setup = gameManager.GetComponent<IsometricSetup>();
        if (setup == null)
            setup = gameManager.AddComponent<IsometricSetup>();
        IsometricSetup.AddOnlyBake = addOnly;
        RoomModuleController.AddOnlyBake = addOnly;
        setup.CreateEditorPreview();

        var roomController = gameManager.GetComponent<RoomModuleController>();
        if (roomController == null)
            roomController = gameManager.AddComponent<RoomModuleController>();
        roomController.CreateEditorPreview();

        InstallImportedAssetDecor(gameManager);

        var exterior = gameManager.GetComponent<ExteriorEnvironmentController>();
        if (exterior == null)
            exterior = gameManager.AddComponent<ExteriorEnvironmentController>();
        exterior.CreateEditorPreview();

        IsometricSetup.AddOnlyBake = false;
        RoomModuleController.AddOnlyBake = false;

        if (addOnly && tombstones != null && presentBefore != null)
        {
            int removed = DestroyTombstonedObjects(scene, tombstones, presentBefore);
            if (removed > 0)
                Debug.Log("[Dbg][Bake] " + removed + " objet(s) recréé(s) retiré(s) (suppression utilisateur).");
        }

        var finalPaths = new List<string>(CollectScenePaths(scene));
        finalPaths.Sort(System.StringComparer.Ordinal);
        bakeState.ManifestPaths.Clear();
        bakeState.ManifestPaths.AddRange(finalPaths);

        bakeState.TombstonePaths.Clear();
        if (tombstones != null)
        {
            var sortedTombstones = new List<string>(tombstones);
            sortedTombstones.Sort(System.StringComparer.Ordinal);
            bakeState.TombstonePaths.AddRange(sortedTombstones);
        }

        AssetDatabase.SaveAssets();
        EditorUtility.SetDirty(gameManager);
        RoundScenePositions(scene);
        EditorSceneManager.MarkSceneDirty(scene);

        EditorSceneManager.SaveScene(scene, FinalScenePath);

        SetBuildScene(FinalScenePath);
        SetTemplateDefaultScene(FinalScenePath);

        Debug.Log("[Dbg][Bake] Scène Final générée : " + FinalScenePath);
    }

    private static void RoundScenePositions(Scene scene)
    {
        int rounded = 0;
        foreach (var root in scene.GetRootGameObjects())
        {
            if (root == null) continue;
            RoundPositionRecursive(root.transform, ref rounded);
        }
        if (rounded > 0)
            Debug.Log("[Dbg][Bake] Positions arrondies au dixième : " + rounded);
    }

    private static void RoundPositionRecursive(Transform transform, ref int rounded)
    {
        if (transform == null) return;
        var position = transform.localPosition;
        var roundedPosition = new Vector3(
            Mathf.Round(position.x * 10f) / 10f,
            Mathf.Round(position.y * 10f) / 10f,
            Mathf.Round(position.z * 10f) / 10f);
        if (roundedPosition != position)
        {
            transform.localPosition = roundedPosition;
            rounded++;
        }
        for (int i = 0; i < transform.childCount; i++)
            RoundPositionRecursive(transform.GetChild(i), ref rounded);
    }

    [MenuItem("Tools/Final Scene/Sauvegarder la scène Final")]
    public static void SaveFinalScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Bake] Sauvegarde impossible en Play Mode.");
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath + " (génère-la d'abord).");
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        Debug.Log("[Dbg][Bake] Scène Final sauvegardée et synchronisée vers Main.unity.");
    }

    [MenuItem("Tools/Final Scene/Réinitialiser (bake propre)")]
    public static void ResetFinalScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Bake] Réinitialisation impossible en Play Mode.");
            return;
        }

        if (System.IO.File.Exists(FinalScenePath))
        {
            if (System.IO.File.Exists(SourceScenePath))
                EditorSceneManager.OpenScene(SourceScenePath, OpenSceneMode.Single);
            AssetDatabase.DeleteAsset(FinalScenePath);
            Debug.Log("[Dbg][Bake] Scène Final supprimée, re-bake propre depuis Main.unity.");
        }

        RunFinalBake(addOnly: false);
    }

    private static void SetBuildScene(string scenePath)
    {
        var scenes = new EditorBuildSettingsScene[] { new EditorBuildSettingsScene(scenePath, true) };
        EditorBuildSettings.scenes = scenes;
        Debug.Log("[Dbg][Bake] EditorBuildSettings.scenes -> " + scenePath);
    }

    private static void SetTemplateDefaultScene(string scenePath)
    {
        string projectSettingsPath = System.IO.Path.Combine(
            System.IO.Directory.GetParent(Application.dataPath).FullName,
            "ProjectSettings/ProjectSettings.asset");
        if (!System.IO.File.Exists(projectSettingsPath)) return;

        string text = System.IO.File.ReadAllText(projectSettingsPath, System.Text.Encoding.UTF8);
        string updated = System.Text.RegularExpressions.Regex.Replace(
            text,
            @"templateDefaultScene:\s*\S+",
            "templateDefaultScene: " + scenePath);
        if (updated == text) return;

        System.IO.File.WriteAllText(projectSettingsPath, updated, new System.Text.UTF8Encoding(false));
        Debug.Log("[Dbg][Bake] templateDefaultScene -> " + scenePath);
    }

    // --- État du bake incrémental : manifeste + tombstones (suppressions utilisateur) ---

    [MenuItem("Tools/Final Scene/Effacer les suppressions mémorisées")]
    public static void ClearTombstones()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Bake] Impossible en Play Mode.");
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogWarning("[Dbg][Bake] Scène Final introuvable, aucune suppression mémorisée à effacer.");
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        var gameManager = GameObject.Find("GameManager");
        var bakeState = gameManager != null ? gameManager.GetComponent<FinalSceneBakeState>() : null;
        if (bakeState == null)
        {
            Debug.LogWarning("[Dbg][Bake] Aucun état de bake trouvé dans la scène Final.");
            return;
        }

        int count = bakeState.TombstonePaths.Count;
        bakeState.TombstonePaths.Clear();
        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        Debug.Log("[Dbg][Bake] " + count + " suppression(s) mémorisée(s) effacée(s) — elles seront recréées au prochain bake.");
    }

    private static HashSet<string> ApplyTombstoneDetection(FinalSceneBakeState state, HashSet<string> presentBefore)
    {
        var tombstones = new HashSet<string>();
        foreach (var path in state.TombstonePaths)
        {
            if (string.IsNullOrEmpty(path)) continue;
            if (!presentBefore.Contains(path))
                tombstones.Add(path);
        }
        foreach (var path in state.ManifestPaths)
        {
            if (string.IsNullOrEmpty(path)) continue;
            if (!presentBefore.Contains(path))
                tombstones.Add(path);
        }
        return tombstones;
    }

    private static int DestroyTombstonedObjects(Scene scene, HashSet<string> tombstones, HashSet<string> presentBefore)
    {
        int removed = 0;
        var sorted = new List<string>(tombstones);
        sorted.Sort(System.StringComparer.Ordinal);
        for (int i = sorted.Count - 1; i >= 0; i--)
        {
            string path = sorted[i];
            if (string.IsNullOrEmpty(path) || presentBefore.Contains(path)) continue;
            var target = ResolveScenePath(scene, path);
            if (target == null) continue;
            Object.DestroyImmediate(target);
            removed++;
        }
        return removed;
    }

    private static HashSet<string> CollectScenePaths(Scene scene)
    {
        var paths = new HashSet<string>();
        foreach (var root in scene.GetRootGameObjects())
        {
            if (root == null) continue;
            CollectTransformPath(root.transform, root.name, paths);
        }
        return paths;
    }

    private static void CollectTransformPath(Transform transform, string path, HashSet<string> paths)
    {
        paths.Add(path);
        for (int i = 0; i < transform.childCount; i++)
        {
            var child = transform.GetChild(i);
            if (child == null) continue;
            CollectTransformPath(child, path + "/" + child.name, paths);
        }
    }

    private static GameObject ResolveScenePath(Scene scene, string path)
    {
        if (string.IsNullOrEmpty(path)) return null;
        int slash = path.IndexOf('/');
        string rootName = slash >= 0 ? path.Substring(0, slash) : path;
        foreach (var root in scene.GetRootGameObjects())
        {
            if (root == null || root.name != rootName) continue;
            if (slash < 0) return root;
            return ResolveChildPath(root.transform, path.Substring(slash + 1));
        }
        return null;
    }

    private static GameObject ResolveChildPath(Transform parent, string relativePath)
    {
        int slash = relativePath.IndexOf('/');
        string segment = slash >= 0 ? relativePath.Substring(0, slash) : relativePath;
        var child = parent.Find(segment);
        if (child == null) return null;
        if (slash < 0) return child.gameObject;
        return ResolveChildPath(child, relativePath.Substring(slash + 1));
    }

    // --- Décor importé des packs assets, posé en scène (idempotent) ---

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
            return existing;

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
        var existing = parent.Find(name);
        if (existing != null)
            return existing.gameObject;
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

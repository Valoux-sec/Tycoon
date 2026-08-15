using System.Collections.Generic;
using System.IO;
using TMPro;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;

public static class UpgradeShowcaseBaker
{
    private const string ScenePath = "Assets/Scenes/UpgradeShowcase.unity";
    private const string ConfigPath = "Assets/Resources/UpgradeVisualConfig.asset";
    private const string RootName = "UpgradeShowcase";
    private const string WorkbenchSectionName = "Section_Workbenches";
    private const string BenchPrefix = "BenchTier_";

    private const float BenchSpacing = 4f;
    private const float PlaqueSpacing = 3.2f;
    private const float RowA = -4f;
    private const float RowB = 22f;

    private const string PrefabDir = "Assets/Resources/Prefabs/Workbenches";
    private const string MaterialDir = PrefabDir + "/Materials";

    [MenuItem("Tools/Upgrades/Régénérer la scène upgrade")]
    public static void RegenerateScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Upgrade] Sortie du Play Mode, régénération reportée...");
            EditorApplication.playModeStateChanged += RunWhenEditMode;
            EditorApplication.ExitPlaymode();
            return;
        }

        RunRegenerate();
    }

    private static void RunWhenEditMode(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredEditMode) return;
        EditorApplication.playModeStateChanged -= RunWhenEditMode;
        RegenerateScene();
    }

    private static void RunRegenerate()
    {
        var config = EnsureConfigAsset();
        BuildShowcase(config);
        SaveShowcase();
    }

    public static UpgradeVisualConfig EnsureConfigAsset()
    {
        EnsureFolder("Assets/Resources");
        var config = AssetDatabase.LoadAssetAtPath<UpgradeVisualConfig>(ConfigPath);
        if (config == null)
        {
            config = ScriptableObject.CreateInstance<UpgradeVisualConfig>();
            AssetDatabase.CreateAsset(config, ConfigPath);
            Debug.Log("[Dbg][Upgrade] Config visuelle créée -> " + ConfigPath);
        }
        if (config.workbenchOverrides == null)
            config.workbenchOverrides = new List<WorkbenchVisualOverride>();
        return config;
    }

    [MenuItem("Tools/Upgrades/Sauvegarder la scène upgrade")]
    public static void SaveSceneFromMenu()
    {
        SaveShowcase();
    }

    public static void SaveShowcase()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Upgrade] Impossible de sauvegarder la scène en Play Mode.");
            return;
        }

        if (!File.Exists(ScenePath))
        {
            Debug.LogWarning("[Dbg][Upgrade] La scène " + ScenePath + " n'existe pas encore : lancez d'abord 'Tools/Upgrades/Régénérer la scène upgrade'.");
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != ScenePath)
        {
            if (scene.isDirty)
            {
                Debug.LogWarning("[Dbg][Upgrade] La scène active a des changements non enregistrés : enregistrez-la ou ouvrez " + ScenePath + " avant de sauvegarder le showcase.");
                return;
            }
            scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        }

        EditorSceneManager.SaveScene(scene, ScenePath);
        AssetDatabase.SaveAssets();
        Debug.Log("[Dbg][Upgrade] Scène upgrade enregistrée -> " + ScenePath);
        ExportAllWorkbenchPrefabs();
    }

    /// <summary>
    /// Rebuilds the whole UpgradeShowcase root in the active scene (opens the showcase
    /// scene first if needed). Idempotent: the previous root is destroyed and recreated.
    /// </summary>
    public static void BuildShowcase(UpgradeVisualConfig config)
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Upgrade] Impossible de générer le showcase en Play Mode.");
            return;
        }

        if (!File.Exists(ScenePath))
        {
            var newScene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            EditorSceneManager.SaveScene(newScene, ScenePath);
        }
        else if (EditorSceneManager.GetActiveScene().path != ScenePath)
        {
            EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        }

        var existing = GameObject.Find(RootName);
        if (existing != null)
            Object.DestroyImmediate(existing);

        var root = new GameObject(RootName);
        var content = ProgressionContent.CreateDefault();

        BuildWorkbenchSection(root, content, config);
        BuildShopLevelSection(root, content);
        BuildTechnicianSection(root, content);
        BuildCashierSection(root, content);
        BuildCashDeskSection(root, content);
        BuildTrainingSection(root, content);
        BuildToolSection(root, content);
        BuildMachineSection(root, content);
        BuildRoomSection(root, content);

        EnsureGround(root);
        EnsureCamera();
        EnsureLighting();

        Debug.Log("[Dbg][Upgrade] Showcase régénéré sous " + RootName + ".");
    }

    /// <summary>
    /// Exports every showcase workbench tier (BenchTier_X/BenchModel) as a prefab asset
    /// (full geometry) and records each in the visual config, so Main instantiates those
    /// prefabs instead of the procedural models. Called automatically after every save of
    /// the showcase: the showcase scene is the design source of truth for the benches.
    /// </summary>
    public static void ExportAllWorkbenchPrefabs()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode) return;

        var root = GameObject.Find(RootName);
        var section = root != null ? root.transform.Find(WorkbenchSectionName) : null;
        if (section == null)
        {
            Debug.Log("[Dbg][Upgrade] Aucun showcase (racine " + RootName + ") : export des établis ignoré.");
            return;
        }

        var content = ProgressionContent.CreateDefault();
        int exported = 0;
        for (int i = 0; i < content.workbenchTiers.Count; i++)
        {
            var tier = content.workbenchTiers[i];
            if (tier == null) continue;

            var bench = section.Find(BenchPrefix + (i + 1));
            var model = bench != null ? bench.Find("BenchModel") : null;
            if (model == null)
            {
                Debug.LogWarning("[Dbg][Upgrade] " + BenchPrefix + (i + 1) + " sans BenchModel : export ignoré pour " + tier.id + ".");
                continue;
            }

            if (ExportBenchModel(model, tier.id))
                exported++;
        }

        Debug.Log("[Dbg][Upgrade] Établis exportés vers Main : " + exported + "/" + content.workbenchTiers.Count + " niveaux.");
    }

    /// <summary>
    /// Saves one showcase BenchModel as a prefab asset (full geometry) and records it in
    /// the visual config, so Main instantiates that prefab for the tier. Renderer materials
    /// are materialized as assets first: PrefabUtility.SaveAsPrefabAsset does not persist
    /// materials created at runtime (they would come back pink).
    /// </summary>
    private static bool ExportBenchModel(Transform model, string tierId)
    {
        EnsureFolder(PrefabDir);
        EnsureFolder(MaterialDir);
        MaterializeBenchMaterials(model, tierId);

        string path = PrefabDir + "/Workbench_" + tierId + ".prefab";
        var prefab = PrefabUtility.SaveAsPrefabAsset(model.gameObject, path);
        if (prefab == null)
        {
            Debug.LogError("[Dbg][Upgrade] Échec de la création du prefab : " + path);
            return false;
        }

        var config = EnsureConfigAsset();
        var overrideData = config.GetOrCreateWorkbenchOverride(tierId);
        overrideData.benchPrefab = prefab;
        EditorUtility.SetDirty(config);
        AssetDatabase.SaveAssets();
        UpgradeVisualConfig.ClearCache();
        return true;
    }

    private static void MaterializeBenchMaterials(Transform model, string tierId)
    {
        foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
        {
            var rendererMaterials = renderer.sharedMaterials;
            bool changed = false;
            for (int i = 0; i < rendererMaterials.Length; i++)
            {
                var mat = rendererMaterials[i];
                if (mat == null || AssetDatabase.GetAssetPath(mat) != string.Empty) continue;

                string safeName = (renderer.name + "_" + i).Replace('/', '_');
                string path = MaterialDir + "/Workbench_" + tierId + "_" + safeName + ".mat";
                var assetMat = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (assetMat == null)
                {
                    assetMat = new Material(mat);
                    assetMat.name = Path.GetFileNameWithoutExtension(path);
                    AssetDatabase.CreateAsset(assetMat, path);
                }
                else
                {
                    assetMat.CopyPropertiesFromMaterial(mat);
                    EditorUtility.SetDirty(assetMat);
                }

                rendererMaterials[i] = assetMat;
                changed = true;
            }

            if (changed)
                renderer.sharedMaterials = rendererMaterials;
        }

        AssetDatabase.SaveAssets();
    }

    #region Sections

    private static void BuildWorkbenchSection(GameObject root, ProgressionContent content, UpgradeVisualConfig config)
    {
        var section = BuildSection(root, WorkbenchSectionName, "ÉTABLIS", 0f, RowA);
        for (int i = 0; i < content.workbenchTiers.Count; i++)
        {
            float x = CenteredX(content.workbenchTiers.Count, i, BenchSpacing);
            BuildTierBench(section, i, content.workbenchTiers[i], config.GetWorkbenchOverride(content.workbenchTiers[i].id), x);
        }
    }

    private static void BuildShopLevelSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_ShopLevels", "BOUTIQUE", 22f, RowA);
        for (int i = 0; i < content.shopLevels.Count; i++)
        {
            var def = content.shopLevels[i];
            float x = CenteredX(content.shopLevels.Count, i, PlaqueSpacing);
            BuildPlaque(section, "ShopLevel_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                "Niveau " + (i + 1) + " — " + def.name,
                "Coût : " + FormatMoney(def.cost),
                "Réputation : " + def.reputationRequired,
                "Établis : " + def.maxWorkbenches + " · Techs : " + def.maxTechnicians,
                "Caissiers : " + def.maxCashiers + " · Sièges : " + def.waitingSeatCount);
        }
    }

    private static void BuildTechnicianSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Technicians", "EMPLOYÉS — TECHNICIENS", 42f, RowA);
        for (int i = 0; i < content.technicianRoles.Count; i++)
        {
            var def = content.technicianRoles[i];
            float x = CenteredX(content.technicianRoles.Count, i, PlaqueSpacing);
            string promo = string.IsNullOrEmpty(def.promoteFromId)
                ? "Embauchable · " + FormatMoney(def.hiringCost)
                : "Promotion · " + FormatMoney(def.promotionCost);
            BuildPlaque(section, "TechnicianRole_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.roleName,
                promo,
                "Salaire : " + FormatMoney(def.dailyWage) + "/j",
                "Vitesse : x" + def.baseSpeed + " · Qualité : x" + def.baseQuality,
                "Spécialité : " + def.specialization);
        }
    }

    private static void BuildCashierSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Cashiers", "EMPLOYÉS — CAISSIERS", 60f, RowA);
        for (int i = 0; i < content.cashierRoles.Count; i++)
        {
            var def = content.cashierRoles[i];
            float x = CenteredX(content.cashierRoles.Count, i, PlaqueSpacing);
            string promo = string.IsNullOrEmpty(def.promoteFromId)
                ? "Embauchable · " + FormatMoney(def.hiringCost)
                : "Promotion · " + FormatMoney(def.promotionCost);
            BuildPlaque(section, "CashierRole_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.roleName,
                promo,
                "Salaire : " + FormatMoney(def.dailyWage) + "/j",
                "Prise en charge : x" + def.intakeSpeed,
                "Bonus téléphone : +" + def.phoneBonus);
        }
    }

    private static void BuildCashDeskSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_CashDesk", "CAISSE", 74f, RowA);
        for (int i = 0; i < content.cashDeskLevels.Count; i++)
        {
            var def = content.cashDeskLevels[i];
            float x = CenteredX(content.cashDeskLevels.Count, i, PlaqueSpacing);
            BuildPlaque(section, "CashDesk_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                "Niveau " + (i + 1) + " — " + def.name,
                "Coût : " + FormatMoney(def.cost),
                "Réputation : " + def.reputationRequired,
                "Caissiers : " + def.maxCashiers,
                "Vitesse de caisse : x" + def.intakeSpeedMultiplier);
        }
    }

    private static void BuildTrainingSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Training", "FORMATIONS", 0f, RowB);
        for (int i = 0; i < content.trainingCourses.Count; i++)
        {
            var def = content.trainingCourses[i];
            float x = CenteredX(content.trainingCourses.Count, i, PlaqueSpacing);
            BuildPlaque(section, "Training_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.name,
                "Coût : " + FormatMoney(def.cost),
                "Vitesse : +" + (def.speedBonus * 100f).ToString("0") + "% · Qualité : +" + (def.qualityBonus * 100f).ToString("0") + "%",
                "Durée : " + def.durationDays + "j",
                "Prérequis : " + (def.requiredTrainingIds != null && def.requiredTrainingIds.Length > 0 ? string.Join(", ", def.requiredTrainingIds) : "Aucun"));
        }
    }

    private static void BuildToolSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Tools", "OUTILS", 28f, RowB);
        for (int i = 0; i < content.tools.Count; i++)
        {
            var def = content.tools[i];
            float x = CenteredX(content.tools.Count, i, PlaqueSpacing);
            BuildPlaque(section, "Tool_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.name,
                "Coût : " + FormatMoney(def.cost),
                "Vitesse : +" + (def.speedBonus * 100f).ToString("0") + "% · Qualité : +" + (def.qualityBonus * 100f).ToString("0") + "%",
                "Prérequis : " + (def.requiredUpgradeIds != null && def.requiredUpgradeIds.Length > 0 ? string.Join(", ", def.requiredUpgradeIds) : "Aucun"));
        }
    }

    private static void BuildMachineSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Machines", "MACHINES", 56f, RowB);
        for (int i = 0; i < content.machines.Count; i++)
        {
            var def = content.machines[i];
            float x = CenteredX(content.machines.Count, i, PlaqueSpacing);
            BuildPlaque(section, "Machine_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.name,
                "Coût : " + FormatMoney(def.cost),
                "Vitesse : +" + (def.speedBonus * 100f).ToString("0") + "% · Qualité : +" + (def.qualityBonus * 100f).ToString("0") + "%");
        }
    }

    private static void BuildRoomSection(GameObject root, ProgressionContent content)
    {
        var section = BuildSection(root, "Section_Rooms", "PIÈCES", 84f, RowB);
        for (int i = 0; i < content.rooms.Count; i++)
        {
            var def = content.rooms[i];
            float x = CenteredX(content.rooms.Count, i, PlaqueSpacing);
            BuildPlaque(section, "Room_" + (i + 1), new Vector3(x, 0, 0), 0.85f,
                def.displayName,
                "Coût : " + FormatMoney(def.unlockCost),
                "Niveau boutique : " + def.unlockShopLevel + " · Réputation : " + def.reputationRequired,
                "Taille : " + def.size.x + " x " + def.size.z);
        }
    }

    private static Transform BuildSection(GameObject root, string name, string title, float x, float z)
    {
        var section = new GameObject(name);
        section.transform.SetParent(root.transform, false);
        section.transform.localPosition = new Vector3(x, 0, z);
        section.transform.localRotation = Quaternion.identity;
        CreateFlatText(section, "SectionTitle", new Vector3(0, 2.6f, 0), 2.6f, title, Color.white);
        return section.transform;
    }

    private static GameObject BuildTierBench(Transform section, int index, WorkbenchDef tier, WorkbenchVisualOverride overrideData, float x)
    {
        var bench = new GameObject(BenchPrefix + (index + 1));
        bench.transform.SetParent(section, false);
        bench.transform.localPosition = new Vector3(x, 0, 0);
        bench.transform.localRotation = Quaternion.identity;

        if (overrideData != null && overrideData.benchPrefab != null)
        {
            var model = Object.Instantiate(overrideData.benchPrefab, bench.transform);
            model.name = "BenchModel";
            model.transform.localPosition = Vector3.zero;
            model.transform.localRotation = Quaternion.identity;
        }
        else
        {
            var options = ModelGenerator.BenchModelOptions.Default();
            if (overrideData != null)
            {
                options.topColor = overrideData.tierColor;
                options.showDrawer = overrideData.showDrawer;
                options.showLamp = overrideData.showLamp;
                options.showMonitor = overrideData.showMonitor;
                options.showToolShelf = overrideData.showToolShelf;
            }
            else
            {
                options.topColor = tier.tierColor;
            }

            ModelGenerator.CreateDetailedBench(bench, 1f, options);
        }

        CreateFlatText(bench, "TierTitle", new Vector3(0, 1.55f, 0), 1.8f, "Niveau " + (index + 1) + " — " + tier.name, Color.white);

        BuildPlaque(bench.transform, "TierPlaque", new Vector3(0, 0, -2.3f), 0.7f,
            "Niveau " + (index + 1),
            "Coût : " + FormatMoney(tier.cost),
            "Vitesse : x" + tier.speedMultiplier + " · Qualité : x" + tier.qualityMultiplier);

        return bench;
    }

    /// <summary>
    /// A framed signboard facing the camera (-Z). The pedestal is sized from the
    /// measured text bounds so lines never overflow the frame.
    /// </summary>
    private static GameObject BuildPlaque(Transform parent, string name, Vector3 localPos, float fontSize, params string[] lines)
    {
        var root = new GameObject(name);
        root.transform.SetParent(parent, false);
        root.transform.localPosition = localPos;
        root.transform.localRotation = Quaternion.identity;

        string text = lines != null ? string.Join("\n", lines) : string.Empty;
        var tmp = CreateUprightText(root, "PlaqueText", fontSize, text, new Color(0.95f, 0.95f, 0.92f));

        Vector2 preferred = tmp.GetPreferredValues();
        float w = Mathf.Max(preferred.x, 1.6f);
        float h = Mathf.Max(preferred.y, 0.5f);

        float textY = h * 0.5f + 0.35f;
        tmp.transform.localPosition = new Vector3(0, textY, 0);

        CreateCube(root, "PlaqueBody", new Vector3(0, textY + 0.15f, 0.32f), new Vector3(w + 0.7f, h + 0.7f, 0.3f),
            new Color(0.22f, 0.28f, 0.34f), 0.4f);

        return root;
    }

    #endregion

    #region Scene setup

    private static void EnsureGround(GameObject root)
    {
        var ground = new GameObject("Ground");
        ground.transform.SetParent(root.transform, false);
        ground.transform.localPosition = new Vector3(40, -0.15f, 9);
        ground.transform.localScale = new Vector3(120, 0.3f, 42);
        var cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
        cube.name = "GroundCube";
        cube.transform.SetParent(ground.transform, false);
        cube.transform.localPosition = Vector3.zero;
        cube.transform.localScale = Vector3.one;
        cube.GetComponent<MeshRenderer>().material = ModelGenerator.NewMat(new Color(0.18f, 0.18f, 0.2f), 0.1f);
        var collider = cube.GetComponent<Collider>();
        if (collider != null) collider.enabled = false;
    }

    private static void EnsureCamera()
    {
        var existing = GameObject.Find("ShowcaseCamera");
        if (existing != null)
        {
            Object.DestroyImmediate(existing);
        }

        var camGo = new GameObject("ShowcaseCamera");
        camGo.transform.position = new Vector3(42, 36, -54);
        camGo.transform.rotation = Quaternion.Euler(55f, 0f, 0f);
        var cam = camGo.AddComponent<Camera>();
        cam.orthographic = true;
        cam.orthographicSize = 32f;
        cam.nearClipPlane = 0.3f;
        cam.farClipPlane = 300f;
        cam.backgroundColor = new Color(0.12f, 0.14f, 0.18f);
        cam.clearFlags = CameraClearFlags.SolidColor;
        camGo.AddComponent<AudioListener>();
    }

    private static void EnsureLighting()
    {
        var light = GameObject.Find("ShowcaseSun");
        if (light == null)
        {
            light = new GameObject("ShowcaseSun");
            light.transform.position = new Vector3(40, 26, -6);
            light.transform.rotation = Quaternion.Euler(50f, -35f, 0f);
            var dir = light.AddComponent<Light>();
            dir.type = LightType.Directional;
            dir.intensity = 1.2f;
            dir.shadows = LightShadows.Soft;
        }

        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
        RenderSettings.ambientLight = new Color(0.35f, 0.36f, 0.4f);
        RenderSettings.fog = false;
    }

    #endregion

    #region Primitives

    private static float CenteredX(int count, int index, float spacing)
    {
        if (count <= 1) return 0f;
        return -(count - 1) * spacing * 0.5f + index * spacing;
    }

    private static TextMeshPro CreateFlatText(GameObject parent, string name, Vector3 localPos, float fontSize, string text, Color color)
    {
        var go = new GameObject(name, typeof(TextMeshPro));
        go.transform.SetParent(parent.transform, false);
        go.transform.localPosition = localPos;
        go.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
        var tmp = go.GetComponent<TextMeshPro>();
        tmp.text = text;
        tmp.fontSize = fontSize;
        tmp.alignment = TextAlignmentOptions.Center;
        tmp.color = color;
        var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
        if (font != null) tmp.font = font;
        return tmp;
    }

    private static TextMeshPro CreateUprightText(GameObject parent, string name, float fontSize, string text, Color color)
    {
        var go = new GameObject(name, typeof(TextMeshPro));
        go.transform.SetParent(parent.transform, false);
        go.transform.localPosition = Vector3.zero;
        go.transform.localRotation = Quaternion.Euler(0f, 180f, 0f);
        var tmp = go.GetComponent<TextMeshPro>();
        tmp.text = text;
        tmp.fontSize = fontSize;
        tmp.alignment = TextAlignmentOptions.Center;
        tmp.color = color;
        var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
        if (font != null) tmp.font = font;
        return tmp;
    }

    private static GameObject CreateCube(GameObject parent, string name, Vector3 localPos, Vector3 localScale, Color color, float smoothness)
    {
        var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
        go.name = name;
        go.transform.SetParent(parent.transform, false);
        go.transform.localPosition = localPos;
        go.transform.localScale = localScale;
        go.GetComponent<MeshRenderer>().material = ModelGenerator.NewMat(color, smoothness);
        var collider = go.GetComponent<Collider>();
        if (collider != null) collider.enabled = false;
        return go;
    }

    private static string FormatMoney(double v)
    {
        if (v >= 1000000) return $"{v / 1000000:F1}M\u20AC";
        if (v >= 1000) return $"{v / 1000:F1}K\u20AC";
        return $"{v:F0}\u20AC";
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

    #endregion
}

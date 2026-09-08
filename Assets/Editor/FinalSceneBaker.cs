using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Systems.Exterior;

using Object = UnityEngine.Object;

public static class FinalSceneBaker
{
    private const string SourceScenePath = "Assets/Scenes/Main.unity";
    private const string FinalScenePath = "Assets/Scenes/Final.unity";

    private static System.Action pendingEditModeAction;

    [MenuItem("Tools/Final Scene/Ajouter")]
    public static void AddDecidedChanges()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, opérations reportées...");
            RunWhenEditMode(AddDecidedChanges);
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        int changes = ApplyDecidedSceneChanges(scene);
        if (changes == 0)
        {
            Debug.Log("[Dbg][Bake] Aucun changement décidé à appliquer sur Final.unity.");
            return;
        }

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        Debug.Log("[Dbg][Bake] " + changes + " changement(s) appliqué(s) sur Final.unity.");
    }

    private static void RunWhenEditMode(System.Action action)
    {
        pendingEditModeAction = action;
        EditorApplication.playModeStateChanged += RunWhenEditModeHandler;
        EditorApplication.ExitPlaymode();
    }

    private static void RunWhenEditModeHandler(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredEditMode) return;
        EditorApplication.playModeStateChanged -= RunWhenEditModeHandler;
        var action = pendingEditModeAction;
        pendingEditModeAction = null;
        action();
    }

    [MenuItem("Tools/Final Scene/Centrer bench_1")]
    public static void CenterBenchOne()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, opérations reportées...");
            RunWhenEditMode(CenterBenchOne);
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        int moved = MoveBenchOne(scene);
        if (moved == 0)
        {
            Debug.Log("[Dbg][Bake] bench_1 est déjà centré (x=0).");
            return;
        }

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] bench_1 centré (x=0) sur Final.unity et synchronisé vers Main.unity.");
    }

    private static int MoveBenchOne(Scene scene)
    {
        int moved = 0;
        var bench = FindSceneObjectByName(scene, "RepairBenchVisual");
        var slot = FindSceneObjectByName(scene, "WorkbenchSlot_bench_1");
        var workPoint = FindSceneObjectByName(scene, "BenchWorkPoint_bench_1");

        if (bench != null && bench.transform.localPosition.x != 0f)
        {
            bench.transform.localPosition = new Vector3(0f, 0, 0.8f);
            moved++;
        }

        if (slot != null && slot.transform.localPosition.x != 0f)
        {
            slot.transform.localPosition = new Vector3(0f, 0, 0.8f);
            moved++;
        }

        if (workPoint != null && workPoint.transform.localPosition.x != 0f)
        {
            workPoint.transform.localPosition = new Vector3(0f, 0, -0.1f);
            moved++;
        }

        return moved;
    }

    private static GameObject FindSceneObjectByName(Scene scene, string name)
    {
        foreach (var root in scene.GetRootGameObjects())
        {
            if (root == null) continue;
            if (root.name == name) return root;
            foreach (var transform in root.GetComponentsInChildren<Transform>(true))
            {
                if (transform != null && transform.name == name)
                    return transform.gameObject;
            }
        }
        return null;
    }

    private static void DeleteBackupScene()
    {
        var backup = System.IO.Path.Combine(Application.dataPath, "..", "Temp", "__Backupscenes", "0.backup");
        if (System.IO.File.Exists(backup))
        {
            System.IO.File.Delete(backup);
            Debug.Log("[Dbg][Bake] Sauvegarde Temp/__Backupscenes/0.backup supprimée (le Play Mode chargera la scène à jour).");
        }
    }

    [MenuItem("Tools/Final Scene/Sauvegarder")]
    public static void SaveFinalScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.LogWarning("[Dbg][Bake] Sauvegarde impossible en Play Mode.");
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] Scène Final sauvegardée et synchronisée vers Main.unity.");
    }

    // --- Changements décidés par l'agent, appliqués par « Ajouter » ---
    // Seules les opérations explicites listées ici sont exécutées (ajout,
    // suppression, modification). Aucune régénération : un objet supprimé à la
    // main n'est jamais recréé par ce bouton.

    private static int ApplyDecidedSceneChanges(Scene scene)
    {
        int changes = 0;
        changes += ReparentObject(scene, "Street Lights", "GameManager/ExteriorVisualEnvironment");
        changes += RemoveObject(scene, "Global2DLight");
        changes += RemoveObject(scene, "Road Straight 1");
        changes += RemoveObject(scene, "GameManager/BenchTierShowcase");
        changes += AddMissingProgressionProps(scene);
        changes += AddSpawnTrucks(scene);
        // --- NETTOYAGE TEMPORAIRE (session) : retire les objets cuits par la session
        // pour revenir à un état propre (« on refera ça au propre plus tard »).
        // Les ops Bake* sont suspendues le temps du nettoyage.
        changes += RemoveObject(scene, "GameManager/VNBDecor_small_trash_bin_-65_0_35");
        changes += RemoveObject(scene, "GameManager/VNBDecor_pencil_holder_-20_4_11");
        changes += RemoveObject(scene, "RepairBenchVisual/BenchTool_PartsBin");
        changes += RemoveObject(scene, "WorkshopEnvironment/Plant_2/PlantVNB");
        return changes;
    }

    // --- Cuisson du contenu statique généré au runtime ---
    // Le mobilier VNB, les outils d'établi et la géométrie extérieure sont recréés
    // à chaque démarrage par le runtime (IsometricSetup / ExteriorEnvironmentController).
    // Ces opérations les cuisent dans Final.unity avec les MÊMES noms/positions que le
    // runtime, pour que celui-ci les trouve et les skippe (idempotence partagée).

    private static int BakeExteriorGeometry(Scene scene)
    {
        var root = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (root == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine extérieure introuvable : GameManager/ExteriorVisualEnvironment");
            return 0;
        }

        if (root.transform.Find("Road") != null)
            return 0;

        var manager = ResolveScenePath(scene, "GameManager");
        if (manager == null)
            return 0;

        var controller = manager.GetComponent<ExteriorEnvironmentController>();
        if (controller == null)
            controller = manager.AddComponent<ExteriorEnvironmentController>();

        controller.CreateEditorPreview();
        Debug.Log("[Dbg][Bake] Géométrie extérieure statique cuite sous GameManager/ExteriorVisualEnvironment.");
        return 1;
    }

    private static int BakeVNBDecor(Scene scene)
    {
        var parent = ResolveScenePath(scene, "GameManager");
        if (parent == null) return 0;

        int before = CountChildrenWithPrefix(parent.transform, "VNBDecor_");
        IsometricSetup.EnsureVNBDecor(parent.transform);
        int after = CountChildrenWithPrefix(parent.transform, "VNBDecor_");
        return after - before;
    }

    private static int BakeBenchToolDecor(Scene scene)
    {
        var bench = ResolveScenePath(scene, "RepairBenchVisual");
        if (bench == null) return 0;

        int before = CountChildrenWithPrefix(bench.transform, "BenchTool_");
        IsometricSetup.EnsureBenchToolDecor(bench.transform);
        int after = CountChildrenWithPrefix(bench.transform, "BenchTool_");
        return after - before;
    }

    private static int CountChildrenWithPrefix(Transform parent, string prefix)
    {
        int count = 0;
        if (parent == null) return 0;
        foreach (Transform child in parent)
        {
            if (child != null && child.name.StartsWith(prefix))
                count++;
        }
        return count;
    }

    private static int BakeWorkshopPlants(Scene scene)
    {
        int before = CountObjectsNamed("PlantVNB");
        IsometricSetup.EnsureWorkshopPlants();
        int after = CountObjectsNamed("PlantVNB");
        return after - before;
    }

    private static int CountObjectsNamed(string name)
    {
        int count = 0;
        foreach (var transform in Object.FindObjectsByType<Transform>(FindObjectsInactive.Include))
        {
            if (transform != null && transform.name == name)
                count++;
        }
        return count;
    }

    private static int ReparentObject(Scene scene, string childPath, string newParentPath)
    {
        var child = ResolveScenePath(scene, childPath);
        if (child == null)
        {
            Debug.LogWarning("[Dbg][Bake] Objet introuvable : " + childPath);
            return 0;
        }

        var parent = ResolveScenePath(scene, newParentPath);
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Parent introuvable : " + newParentPath);
            return 0;
        }

        if (child.transform.parent == parent.transform)
            return 0;

        child.transform.SetParent(parent.transform, true);
        return 1;
    }

    private static int AddPrefab(Scene scene, string parentPath, string name, string prefabPath, Vector3 localPosition, Vector3 localScale, Quaternion localRotation)
    {
        var parent = ResolveScenePath(scene, parentPath);
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Parent introuvable : " + parentPath);
            return 0;
        }

        if (parent.transform.Find(name) != null)
            return 0;

        var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(prefabPath);
        if (prefab == null)
        {
            Debug.LogWarning("[Dbg][Bake] Prefab introuvable : " + prefabPath);
            return 0;
        }

        var instance = PrefabUtility.InstantiatePrefab(prefab, parent.transform) as GameObject;
        if (instance == null)
            return 0;

        instance.name = name;
        instance.transform.localPosition = localPosition;
        instance.transform.localRotation = localRotation;
        instance.transform.localScale = localScale;
        foreach (var collider in instance.GetComponentsInChildren<Collider>(true))
            collider.enabled = false;
        return 1;
    }

    private static int RemoveObject(Scene scene, string path)
    {
        var target = ResolveScenePath(scene, path);
        if (target == null)
            return 0;
        Object.DestroyImmediate(target);
        return 1;
    }

    private static int ModifyObject(Scene scene, string path, Vector3? localPosition = null, Vector3? localScale = null, Quaternion? localRotation = null)
    {
        var target = ResolveScenePath(scene, path);
        if (target == null)
            return 0;
        var transform = target.transform;
        if (localPosition.HasValue)
            transform.localPosition = localPosition.Value;
        if (localScale.HasValue)
            transform.localScale = localScale.Value;
        if (localRotation.HasValue)
            transform.localRotation = localRotation.Value;
        return 1;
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

    // --- Props à achat unique (machines, réceptions, outils, décorations) ---
    // Pose le modèle 3D de chaque prop manquant sous WorkshopFunctionalVisuals,
    // avec son PersistentProgressionVisual. Idempotent : un objet déjà présent
    // n'est pas recréé.

    private static int AddMissingProgressionProps(Scene scene)
    {
        var parent = ResolveScenePath(scene, "WorkshopEnvironment/WorkshopFunctionalVisuals");
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Parent des props introuvable : WorkshopEnvironment/WorkshopFunctionalVisuals");
            return 0;
        }

        var content = ProgressionContent.CreateDefault();
        int changes = 0;
        try
        {
            foreach (var machine in content.machines)
                changes += EnsureSinglePurchaseProp(parent, $"Machine_{machine.id}", machine.id, () => WorkshopVisualFactory.CreateMachineVisual(machine, parent.transform));
            foreach (var reception in content.receptionUpgrades)
                changes += EnsureSinglePurchaseProp(parent, $"Reception_{reception.id}", reception.id, () => WorkshopVisualFactory.CreateReceptionVisual(reception, parent.transform));
            foreach (var tool in content.tools)
                changes += EnsureSinglePurchaseProp(parent, $"Tool_{tool.id}", tool.id, () => WorkshopVisualFactory.CreateToolVisual(tool, parent.transform));
            foreach (var deco in content.decorations)
                changes += EnsureDecorationProp(parent, deco);
        }
        finally
        {
            Object.DestroyImmediate(content);
        }
        return changes;
    }

    private static int EnsureSinglePurchaseProp(GameObject parent, string objectName, string visualId, System.Func<GameObject> create)
    {
        if (parent.transform.Find(objectName) != null)
            return 0;

        var go = create();
        if (go == null)
            return 0;

        go.name = objectName;
        var marker = go.GetComponent<PersistentProgressionVisual>();
        if (marker == null)
            marker = go.AddComponent<PersistentProgressionVisual>();
        marker.SetVisualId(visualId);
        return 1;
    }

    private static int EnsureDecorationProp(GameObject parent, DecorationDef deco)
    {
        string objectName = $"Deco_{deco.id}";
        if (parent.transform.Find(objectName) != null)
            return 0;

        var go = new GameObject(objectName);
        go.transform.SetParent(parent.transform, true);
        go.transform.position = deco.placementPosition;
        go.transform.localScale = deco.placementScale;

        var model = ShopVisuals.CreateDecorationModel(deco);
        if (model != null)
        {
            model.transform.SetParent(go.transform, false);
            model.transform.localPosition = Vector3.zero;
            model.transform.localRotation = Quaternion.identity;
            model.transform.localScale = Vector3.one;
            ShopVisuals.ApplyWallDecorationRotation(model.transform, deco);
        }

        var marker = go.AddComponent<PersistentProgressionVisual>();
        marker.SetVisualId(deco.id);
        return 1;
    }

    // --- Camions de début de spawn (visible uniquement en mode édition) ---
    // 2 camions à chaque extrémité de la route (bord intérieur + bord extérieur),
    // orientés dans le sens du trafic adjacent. Masqués en Play Mode par
    // EditorOnlySceneProp. TruckSpawn_i est le spawn exact de TrafficLanes[i].

    private static readonly string[] SpawnTruckModels = { "Truck_1", "Truck_2" };
    private static readonly Vector3[] SpawnTruckPositions =
    {
        new Vector3(-17.2f, 0.025f, -5.65f),
        new Vector3(-17.2f, 0.025f, -7.35f),
        new Vector3(17.2f, 0.025f, -9.55f),
        new Vector3(17.2f, 0.025f, -11.25f)
    };
    private static readonly float[] SpawnTruckRotationsY = { 0f, 0f, 180f, 180f };

    [MenuItem("Tools/Final Scene/Snap camions")]
    public static void SnapSpawnTrucks()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, opérations reportées...");
            RunWhenEditMode(SnapSpawnTrucks);
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        int moved = SnapSpawnTrucksToLanes(scene);
        if (moved == 0)
        {
            Debug.Log("[Dbg][Bake] Aucun camion TruckSpawn_* à repositionner dans Final.unity.");
            return;
        }

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] " + moved + " camion(s) repositionné(s) sur les centres de voie dans Final.unity et synchronisé(s) vers Main.unity.");
    }

    private static int AddSpawnTrucks(Scene scene)
    {
        var parent = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine extérieure introuvable : GameManager/ExteriorVisualEnvironment");
            return 0;
        }

        int changes = 0;
        for (int i = 0; i < SpawnTruckPositions.Length; i++)
        {
            string name = "TruckSpawn_" + i;
            if (parent.transform.Find(name) != null)
                continue;

            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Prefabs/Exterior/" + SpawnTruckModels[i % 2] + ".prefab");
            if (prefab == null)
            {
                Debug.LogWarning("[Dbg][Bake] Prefab camion introuvable : " + SpawnTruckModels[i % 2]);
                continue;
            }

            var instance = PrefabUtility.InstantiatePrefab(prefab, parent.transform) as GameObject;
            if (instance == null)
                continue;

            instance.name = name;
            instance.transform.localPosition = SpawnTruckPositions[i];
            instance.transform.localRotation = Quaternion.Euler(0f, SpawnTruckRotationsY[i], 0f);
            instance.transform.localScale = Vector3.one;
            foreach (var collider in instance.GetComponentsInChildren<Collider>(true))
                collider.enabled = false;

            instance.AddComponent<EditorOnlySceneProp>();
            changes++;
        }
        return changes;
    }

    private static int SnapSpawnTrucksToLanes(Scene scene)
    {
        var parent = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine extérieure introuvable : GameManager/ExteriorVisualEnvironment");
            return 0;
        }

        int moved = 0;
        for (int i = 0; i < SpawnTruckPositions.Length; i++)
        {
            var truck = parent.transform.Find("TruckSpawn_" + i);
            if (truck == null)
                continue;

            truck.localPosition = SpawnTruckPositions[i];
            truck.localRotation = Quaternion.Euler(0f, SpawnTruckRotationsY[i], 0f);
            truck.localScale = Vector3.one;
            moved++;
        }
        return moved;
    }

    // --- Piétons : miroir du trafic. « Miroir piétons » crée les marqueurs
    // PedestrianSpawn_A/B/C sous ExteriorVisualEnvironment à la position canonique
    // (PedestrianDefs, source de vérité partagée GetPedestrianSpawnPositions).
    // Si le marqueur existe dans la scène, le piéton spawn à sa position ; sinon
    // les constantes PedestrianDefs font foi. Marqueurs masqués en Play par
    // EditorOnlySceneProp. Ce bouton ne touche QUE les piétons : il ne réordonne
    // ni ne resérialise le reste de la scène et n'exécute aucune opération du
    // bouton « Ajouter ».

    private static readonly string[] PedestrianSpawnSuffixes = { "A", "B", "C" };

    [MenuItem("Tools/Final Scene/Miroir piétons")]
    public static void MirrorPedestrians()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, opérations reportées...");
            RunWhenEditMode(MirrorPedestrians);
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scène Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        var parent = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine extérieure introuvable : GameManager/ExteriorVisualEnvironment");
            return;
        }

        Vector3[] positions = ExteriorEnvironmentController.GetPedestrianSpawnPositions();
        int changes = 0;
        for (int i = 0; i < PedestrianSpawnSuffixes.Length; i++)
        {
            string name = "PedestrianSpawn_" + PedestrianSpawnSuffixes[i];
            var marker = parent.transform.Find(name);
            if (marker == null)
            {
                if (i >= positions.Length) continue;
                marker = new GameObject(name).transform;
                marker.SetParent(parent.transform, false);
                marker.gameObject.AddComponent<EditorOnlySceneProp>();
                changes++;
            }

            marker.localPosition = i < positions.Length ? positions[i] : marker.localPosition;
            marker.localRotation = Quaternion.identity;
            marker.localScale = Vector3.one;
        }

        if (changes == 0)
        {
            Debug.Log("[Dbg][Bake] Marqueurs piétons déjà présents et alignés. Aucun changement.");
            return;
        }

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] Marqueurs piétons créés/alignés sous GameManager/ExteriorVisualEnvironment et synchronisés vers Main.unity.");
    }
}

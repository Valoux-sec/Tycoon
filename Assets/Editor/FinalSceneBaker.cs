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
            Debug.Log("[Dbg][Bake] Sortie du Play Mode, operations reportees...");
            RunWhenEditMode(AddDecidedChanges);
            return;
        }

        if (!System.IO.File.Exists(FinalScenePath))
        {
            Debug.LogError("[Dbg][Bake] Scene Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        int changes = ApplyDecidedSceneChanges(scene);
        if (changes == 0)
        {
            Debug.Log("[Dbg][Bake] Aucun changement decide a appliquer sur Final.unity.");
            return;
        }

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] " + changes + " changement(s) applique(s) sur Final.unity.");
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

    // --- Changements decides par l'agent, appliques par "Ajouter" ---
    // Seules les operations explicites listees ici sont executees (ajout,
    // suppression, modification). Aucune regeneration : un objet supprime a la
    // main n'est jamais recree par ce bouton.

    private static int ApplyDecidedSceneChanges(Scene scene)
    {
        int changes = 0;
        changes += ReparentObject(scene, "Street Lights", "GameManager/ExteriorVisualEnvironment");
        changes += RemoveObject(scene, "Global2DLight");
        changes += RemoveObject(scene, "Road Straight 1");
        changes += RemoveObject(scene, "GameManager/BenchTierShowcase");
        changes += AddMissingProgressionProps(scene);
        changes += AddSpawnTrucks(scene);
        return changes;
    }

    // --- Cuisson du contenu statique genere au runtime ---
    // Le mobilier VNB, les outils d'etabli et la geometrie exterieure sont recrees
    // a chaque demarrage par le runtime (IsometricSetup / ExteriorEnvironmentController).
    // Ces operations les cuisent dans Final.unity avec les MEMES noms/positions que le
    // runtime, pour que celui-ci les trouve et les skippe (idempotence partagee).

    private static int BakeExteriorGeometry(Scene scene)
    {
        var root = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (root == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine exterieure introuvable : GameManager/ExteriorVisualEnvironment");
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
        Debug.Log("[Dbg][Bake] Geometrie exterieure statique cuite sous GameManager/ExteriorVisualEnvironment.");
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

    // --- Props a achat unique (machines, receptions, outils, decorations) ---
    // Pose le modele 3D de chaque prop manquant sous WorkshopFunctionalVisuals,
    // avec son PersistentProgressionVisual. Idempotent : un objet deja present
    // n'est pas recree.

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

    // --- Camions de debut de spawn (visible uniquement en mode edition) ---
    // 2 camions a chaque extremite de la route (bord interieur + bord exterieur),
    // orientes dans le sens du trafic adjacent. Masques en Play Mode par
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

    private static int AddSpawnTrucks(Scene scene)
    {
        var parent = ResolveScenePath(scene, "GameManager/ExteriorVisualEnvironment");
        if (parent == null)
        {
            Debug.LogWarning("[Dbg][Bake] Racine exterieure introuvable : GameManager/ExteriorVisualEnvironment");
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
            Debug.LogWarning("[Dbg][Bake] Racine exterieure introuvable : GameManager/ExteriorVisualEnvironment");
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

    // --- Pietons : miroir du trafic. "Miroir pietons" cree les marqueurs
    // PedestrianSpawn_A/B/C sous ExteriorVisualEnvironment a la position canonique
    // (PedestrianDefs, source de verite partagee GetPedestrianSpawnPositions).
    // Si le marqueur existe dans la scene, le pieton spawn a sa position ; sinon
    // les constantes PedestrianDefs font foi. Marqueurs caches en Play par
    // EditorOnlySceneProp. Ce bouton ne touche QUE les pietons : il ne reordonne
    // ni ne reserialise le reste de la scene et n'execute aucune operation du
    // bouton "Ajouter".

    private static readonly string[] PedestrianSpawnSuffixes = { "A", "B", "C" };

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
            Debug.LogError("[Dbg][Bake] Scene Final introuvable : " + FinalScenePath);
            return;
        }

        var scene = EditorSceneManager.GetActiveScene();
        if (scene.path != FinalScenePath)
            scene = EditorSceneManager.OpenScene(FinalScenePath, OpenSceneMode.Single);

        EditorSceneManager.MarkSceneDirty(scene);
        EditorSceneManager.SaveScene(scene, FinalScenePath);
        EditorSceneManager.SaveScene(scene, SourceScenePath, true);
        DeleteBackupScene();
        Debug.Log("[Dbg][Bake] Scene Final sauvegardee et synchronisee vers Main.unity.");
    }

    private static void DeleteBackupScene()
    {
        var backup = System.IO.Path.Combine(Application.dataPath, "..", "Temp", "__Backupscenes", "0.backup");
        if (System.IO.File.Exists(backup))
        {
            System.IO.File.Delete(backup);
            Debug.Log("[Dbg][Bake] Sauvegarde Temp/__Backupscenes/0.backup supprimee (le Play Mode chargera la scene a jour).");
        }
    }
}
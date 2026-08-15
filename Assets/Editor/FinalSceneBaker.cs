using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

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
        return changes;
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
}

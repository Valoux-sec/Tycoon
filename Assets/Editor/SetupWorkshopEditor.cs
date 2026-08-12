using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;
using ElectronicsRepairTycoon.Systems;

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

        EditorUtility.SetDirty(gameManager);
        EditorSceneManager.MarkSceneDirty(reloadedScene);
        EditorSceneManager.SaveScene(reloadedScene);
        Debug.Log("Max workshop scene generated from the last saved scene and overwritten.");
    }
}

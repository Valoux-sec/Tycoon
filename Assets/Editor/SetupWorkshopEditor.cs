using UnityEngine;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEditor.U2D.Sprites;
using UnityEngine.SceneManagement;
using System.Collections.Generic;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Systems;

public class SetupWorkshopEditor
{
    [MenuItem("Tools/Setup Workshop Scene")]
    public static void SetupScene()
    {
        AssignSprites();
        WireScriptableObjects();
        WireBuildingData();
        AddDemoController();
        EditorSceneManager.MarkSceneDirty(SceneManager.GetActiveScene());
        Debug.Log("Workshop setup complete!");
    }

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
        EditorUtility.SetDirty(gameManager);
        EditorSceneManager.MarkSceneDirty(reloadedScene);
        EditorSceneManager.SaveScene(reloadedScene);
        Debug.Log("Max workshop scene generated from the last saved scene and overwritten.");
    }

    private static void AssignSprites()
    {
        var spriteMap = new Dictionary<string, string>
        {
            { "Floor", "Assets/Sprites/floor.png" },
            { "Rug", "Assets/Sprites/rug.png" },
            { "LeftWall", "Assets/Sprites/wall.png" },
            { "RightWall", "Assets/Sprites/wall.png" },
            { "TopWall", "Assets/Sprites/wall.png" },
            { "BottomWall", "Assets/Sprites/wall.png" },
            { "EntranceDoor", "Assets/Sprites/wood.png" },
            { "ExitDoor", "Assets/Sprites/wood.png" },
            { "CounterDesk", "Assets/Sprites/wood.png" },
            { "RepairBenchVisual", "Assets/Sprites/bench.png" },
            { "DeviceShelf", "Assets/Sprites/shelf.png" },
            { "CashRegister", "Assets/Sprites/register.png" },
            { "Seat_1", "Assets/Sprites/chair.png" },
            { "Seat_2", "Assets/Sprites/chair.png" },
            { "Seat_3", "Assets/Sprites/chair.png" },
            { "Plant_1", "Assets/Sprites/plant.png" },
            { "Plant_2", "Assets/Sprites/plant.png" },
        };

        foreach (var kvp in spriteMap)
        {
            var go = GameObject.Find(kvp.Key);
            if (go == null)
            {
                Debug.LogWarning($"GameObject '{kvp.Key}' not found in scene.");
                continue;
            }

            var sr = go.GetComponent<SpriteRenderer>();
            if (sr == null)
            {
                Debug.LogWarning($"GameObject '{kvp.Key}' has no SpriteRenderer.");
                continue;
            }

            var sprite = AssetDatabase.LoadAssetAtPath<Sprite>(kvp.Value);
            if (sprite == null)
            {
                var importer = AssetImporter.GetAtPath(kvp.Value) as TextureImporter;
                if (importer != null && importer.spriteImportMode == SpriteImportMode.Multiple
                    && !HasSpriteRects(kvp.Value))
                {
                    importer.spriteImportMode = SpriteImportMode.Single;
                    importer.SaveAndReimport();
                    sprite = AssetDatabase.LoadAssetAtPath<Sprite>(kvp.Value);
                }
            }

            if (sprite == null)
            {
                Debug.LogWarning($"Sprite not found at '{kvp.Value}'.");
                continue;
            }

            sr.sprite = sprite;
        }
    }

    private static bool HasSpriteRects(string assetPath)
    {
        var factories = new SpriteDataProviderFactories();
        factories.Init();

        var texture = AssetDatabase.LoadAssetAtPath<Texture2D>(assetPath);
        if (texture == null) return false;

        var dataProvider = factories.GetSpriteEditorDataProviderFromObject(texture);
        if (dataProvider == null) return false;

        dataProvider.InitSpriteEditorDataProvider();
        var spriteRects = dataProvider.GetSpriteRects();
        return spriteRects != null && spriteRects.Length > 0;
    }

    private static void WireScriptableObjects()
    {
        // Find the GameManager object
        var gm = GameObject.Find("GameManager");
        if (gm == null)
        {
            Debug.LogError("GameManager GameObject not found in scene.");
            return;
        }

        // Wire CustomerManager -> possibleDevices
        var customerManager = gm.GetComponent<CustomerManager>();
        if (customerManager != null)
        {
            var serialized = new SerializedObject(customerManager);
            var devicesProp = serialized.FindProperty("possibleDevices");
            if (devicesProp != null)
            {
                devicesProp.ClearArray();

                string[] devicePaths = {
                    "Assets/ScriptableObjects/Devices/PhoneScreen.asset",
                    "Assets/ScriptableObjects/Devices/PhoneBattery.asset",
                    "Assets/ScriptableObjects/Devices/LaptopMotherboard.asset",
                    "Assets/ScriptableObjects/Devices/ConsoleDisk.asset",
                    "Assets/ScriptableObjects/Devices/PCDiagnostics.asset",
                };

                for (int i = 0; i < devicePaths.Length; i++)
                {
                    var device = AssetDatabase.LoadAssetAtPath<DeviceData>(devicePaths[i]);
                    if (device != null)
                    {
                        devicesProp.InsertArrayElementAtIndex(i);
                        devicesProp.GetArrayElementAtIndex(i).objectReferenceValue = device;
                    }
                }
                serialized.ApplyModifiedProperties();
            }
        }

        // Wire EmployeeManager -> candidatesPool
        var employeeManager = gm.GetComponent<EmployeeManager>();
        if (employeeManager != null)
        {
            var serialized = new SerializedObject(employeeManager);
            var candidatesProp = serialized.FindProperty("candidatesPool");
            if (candidatesProp != null)
            {
                candidatesProp.ClearArray();

                string[] employeePaths = {
                    "Assets/ScriptableObjects/Employees/EmployeeAlex.asset",
                    "Assets/ScriptableObjects/Employees/EmployeeSarah.asset",
                };

                for (int i = 0; i < employeePaths.Length; i++)
                {
                    var emp = AssetDatabase.LoadAssetAtPath<EmployeeData>(employeePaths[i]);
                    if (emp != null)
                    {
                        candidatesProp.InsertArrayElementAtIndex(i);
                        candidatesProp.GetArrayElementAtIndex(i).objectReferenceValue = emp;
                    }
                }
                serialized.ApplyModifiedProperties();
            }
        }

        // Wire UpgradeManager -> allUpgrades
        var upgradeManager = gm.GetComponent<UpgradeManager>();
        if (upgradeManager != null)
        {
            var serialized = new SerializedObject(upgradeManager);
            var upgradesProp = serialized.FindProperty("allUpgrades");
            if (upgradesProp != null)
            {
                upgradesProp.ClearArray();

                string[] upgradePaths = {
                    "Assets/ScriptableObjects/Upgrades/Multimeter.asset",
                    "Assets/ScriptableObjects/Upgrades/ProScrewdriver.asset",
                    "Assets/ScriptableObjects/Upgrades/SolderingStation.asset",
                };

                for (int i = 0; i < upgradePaths.Length; i++)
                {
                    var upg = AssetDatabase.LoadAssetAtPath<UpgradeData>(upgradePaths[i]);
                    if (upg != null)
                    {
                        upgradesProp.InsertArrayElementAtIndex(i);
                        upgradesProp.GetArrayElementAtIndex(i).objectReferenceValue = upg;
                    }
                }
                serialized.ApplyModifiedProperties();
            }
        }
    }

    private static void WireBuildingData()
    {
        // Try finding "RepairBench" first (legacy name), then "RepairBenchVisual" (current name)
        var benchGO = GameObject.Find("RepairBench");
        if (benchGO == null) benchGO = GameObject.Find("RepairBenchVisual");
        if (benchGO == null) return;

        var building = benchGO.GetComponent<Building>();
        if (building == null) building = benchGO.GetComponentInChildren<Building>(true);
        if (building == null) return;

        var serialized = new SerializedObject(building);
        var dataProp = serialized.FindProperty("buildingData");
        if (dataProp == null) return;

        var bd = AssetDatabase.LoadAssetAtPath<BuildingData>("Assets/ScriptableObjects/RepairBenchData.asset");
        if (bd != null)
        {
            dataProp.objectReferenceValue = bd;
            serialized.ApplyModifiedProperties();
        }
    }

    private static void AddDemoController()
    {
        var gm = GameObject.Find("GameManager");
        if (gm == null) return;

        if (gm.GetComponent<WorkshopDemoController>() == null)
        {
            gm.AddComponent<WorkshopDemoController>();
            Debug.Log("WorkshopDemoController added to GameManager.");
        }
    }
}

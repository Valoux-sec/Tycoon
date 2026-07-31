using System.Collections.Generic;
using System.IO;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Save
{
    /// <summary>
    /// Manages saving and loading game state to/from a JSON file.
    /// </summary>
    public class SaveManager : MonoBehaviour
    {
        public const string SaveFileName = "savegame.json";

        private string saveFilePath;

        private void Awake()
        {
            saveFilePath = Path.Combine(Application.persistentDataPath, SaveFileName);
        }

        /// <summary>
        /// Deletes the save file if it exists.
        /// </summary>
        public static void DeleteSave()
        {
            string path = Path.Combine(Application.persistentDataPath, SaveFileName);
            if (File.Exists(path))
            {
                File.Delete(path);
                Debug.Log($"Save file deleted: {path}");
            }
            else
            {
                Debug.Log("No save file to delete.");
            }
        }

        /// <summary>
        /// Saves the current game state to JSON.
        /// </summary>
        public void SaveGame()
        {
            SaveData data = new SaveData();

            // Gather player data from MoneyManager
            if (MoneyManager.Instance != null)
            {
                data.money = MoneyManager.Instance.Money;
                data.reputation = MoneyManager.Instance.Reputation;
                data.level = MoneyManager.Instance.Level;
                data.xp = MoneyManager.Instance.XP;
                data.workshopsCount = MoneyManager.Instance.WorkshopsCount;
                data.employeesCount = MoneyManager.Instance.EmployeesCount;
                data.clientsServedCount = MoneyManager.Instance.ClientsServesCount;
                data.repairsCompletedCount = MoneyManager.Instance.RepairsCompletedCount;
            }

            // Gather building data from registered ISaveables
            foreach (var saveable in CollectSaveables())
            {
                saveable.SaveState(data);
            }

            string json = JsonUtility.ToJson(data, true);
            File.WriteAllText(saveFilePath, json);
            Debug.Log($"Game saved to: {saveFilePath}");
        }

        /// <summary>
        /// Resets every runtime manager to the same empty state used by Nouvelle partie.
        /// </summary>
        public void StartFreshGame()
        {
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.ResetStats();

            Building.ResetRepairRegistry();
            ClientVisual.ResetCounterRegistry();

            var emptyData = new SaveData();
            foreach (var saveable in CollectSaveables())
            {
                try
                {
                    saveable.LoadState(emptyData);
                }
                catch (System.Exception ex)
                {
                    var mono = saveable as MonoBehaviour;
                    string who = mono != null ? $"{mono.GetType().Name} ({mono.name})" : saveable.GetType().Name;
                    Debug.LogError($"Fresh game reset failed on {who}: {ex}");
                }
            }

            RunPostLoadSync();
            Debug.Log("Starting fresh game profile with default state.");
        }

        /// <summary>
        /// Loads the game state from JSON if it exists.
        /// </summary>
        /// <returns>True if load was successful, false otherwise.</returns>
        public bool LoadGame()
        {
            if (!File.Exists(saveFilePath))
            {
                Debug.Log("No save file found.");
                return false;
            }

            try
            {
                string json = File.ReadAllText(saveFilePath);
                SaveData data = JsonUtility.FromJson<SaveData>(json);
                Building.ResetRepairRegistry();
                ClientVisual.ResetCounterRegistry();

                // Apply player data to MoneyManager
                if (MoneyManager.Instance != null)
                {
                    MoneyManager.Instance.LoadStats(
                        data.money, 
                        data.reputation, 
                        data.level, 
                        data.xp, 
                        data.workshopsCount, 
                        data.employeesCount, 
                        data.clientsServedCount, 
                        data.repairsCompletedCount
                    );
                }

                // Apply building data to registered ISaveables, in SaveOrder.
                foreach (var saveable in CollectSaveables())
                {
                    try
                    {
                        saveable.LoadState(data);
                    }
                    catch (System.Exception ex)
                    {
                        var mono = saveable as MonoBehaviour;
                        string who = mono != null ? $"{mono.GetType().Name} ({mono.name})" : saveable.GetType().Name;
                        Debug.LogError($"LoadState failed on {who}: {ex}");
                    }
                }

                RunPostLoadSync();

                Debug.Log("Game loaded successfully.");
                return true;
            }
            catch (System.Exception e)
            {
                Debug.LogError($"Failed to load game: {e.Message}");
                return false;
            }
        }

        /// <summary>
        /// Collects every ISaveable in the scene sorted by <see cref="ISaveable.SaveLoadOrder"/>,
        /// so save/load dispatch never depends on the undefined FindObjectsByType order.
        /// </summary>
        private List<ISaveable> CollectSaveables()
        {
            var result = new List<ISaveable>();
            foreach (var mono in FindObjectsByType<MonoBehaviour>())
            {
                if (mono is ISaveable saveable) result.Add(saveable);
            }
            result.Sort((a, b) => a.SaveLoadOrder.CompareTo(b.SaveLoadOrder));
            return result;
        }

        /// <summary>
        /// Reconciles the systems that cannot be restored by LoadState alone: bench/employee
        /// assignments, the bench registry, and the 2D visuals.
        /// </summary>
        private void RunPostLoadSync()
        {
            if (EmployeeManager.Instance != null)
            {
                EmployeeManager.Instance.EnsureAllHiredEmployeesAssigned();
            }

            if (ProductionSystem.Instance != null)
            {
                ProductionSystem.Instance.FindActiveBuildings();
            }

            var bridge = FindAnyObjectByType<WorkshopVisualBridge>();
            if (bridge != null)
            {
                bridge.ResyncAll();
            }
        }
    }
}

using System.IO;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;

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
            var saveables = FindObjectsByType<MonoBehaviour>();
            foreach (var mono in saveables)
            {
                if (mono is ISaveable saveable)
                {
                    saveable.SaveState(data);
                }
            }

            string json = JsonUtility.ToJson(data, true);
            File.WriteAllText(saveFilePath, json);
            Debug.Log($"Game saved to: {saveFilePath}");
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

                // Apply building data to registered ISaveables
                var saveables = FindObjectsByType<MonoBehaviour>();
                foreach (var mono in saveables)
                {
                    if (mono is ISaveable saveable)
                    {
                        try
                        {
                            saveable.LoadState(data);
                        }
                        catch (System.Exception ex)
                        {
                            Debug.LogError($"LoadState failed on {mono.GetType().Name} ({mono.name}): {ex}");
                        }
                    }
                }

                Debug.Log("Game loaded successfully.");
                return true;
            }
            catch (System.Exception e)
            {
                Debug.LogError($"Failed to load game: {e.Message}");
                return false;
            }
        }
    }
}

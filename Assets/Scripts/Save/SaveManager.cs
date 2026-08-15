using System.Collections.Generic;
using System.IO;
using System;
using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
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

        public static SaveData LastLoadedData { get; private set; }

        private string saveFilePath;

        private void Awake()
        {
            saveFilePath = Path.Combine(Application.persistentDataPath, SaveFileName);
        }

        /// <summary>
        /// Deletes the save file and its backup if they exist.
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
            string backupPath = path + ".bak";
            if (File.Exists(backupPath))
            {
                File.Delete(backupPath);
                Debug.Log($"Save backup deleted: {backupPath}");
            }
            string tmpPath = path + ".tmp";
            if (File.Exists(tmpPath))
            {
                File.Delete(tmpPath);
                Debug.Log($"Save temp file deleted: {tmpPath}");
            }
        }

        /// <summary>
        /// Saves the current game state to JSON.
        /// </summary>
        public void SaveGame()
        {
            SaveData data = new SaveData
            {
                saveVersion = SaveData.CurrentVersion,
                lastSaveUtcTicks = DateTime.UtcNow.Ticks
            };

            // Gather player data from MoneyManager. During Editor play-mode exit the
            // singleton may already be torn down when OnApplicationQuit fires; fall back
            // to its static snapshot so the stats block is never written as zeros.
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
            else
            {
                data.money = MoneyManager.SavedMoney;
                data.reputation = MoneyManager.SavedReputation;
                data.level = MoneyManager.SavedLevel;
                data.xp = MoneyManager.SavedXP;
                data.workshopsCount = MoneyManager.SavedWorkshopsCount;
                data.employeesCount = MoneyManager.SavedEmployeesCount;
                data.clientsServedCount = MoneyManager.SavedClientsServedCount;
                data.repairsCompletedCount = MoneyManager.SavedRepairsCompletedCount;
            }

            if (WeatherController.Instance != null)
                data.weatherMask = (int)WeatherController.Instance.ActiveWeather;

            // Gather building data from registered ISaveables
            foreach (var saveable in CollectSaveables())
            {
                saveable.SaveState(data);
            }

            string json = JsonUtility.ToJson(data, true);
            string tempPath = saveFilePath + ".tmp";
            string backupPath = saveFilePath + ".bak";
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(saveFilePath));
                File.WriteAllText(tempPath, json);
                if (File.Exists(saveFilePath))
                {
                    try
                    {
                        File.Replace(tempPath, saveFilePath, backupPath, true);
                    }
                    catch (IOException)
                    {
                        File.Copy(saveFilePath, backupPath, true);
                        File.Delete(saveFilePath);
                        File.Move(tempPath, saveFilePath);
                    }
                    catch (PlatformNotSupportedException)
                    {
                        File.Copy(saveFilePath, backupPath, true);
                        File.Delete(saveFilePath);
                        File.Move(tempPath, saveFilePath);
                    }
                }
                else
                {
                    File.Move(tempPath, saveFilePath);
                }
                Debug.Log($"Game saved to: {saveFilePath}");
            }
            catch (Exception ex)
            {
                if (File.Exists(tempPath)) File.Delete(tempPath);
                Debug.LogError($"[Dbg][Save] Écriture impossible : {ex.Message}");
            }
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
            LastLoadedData = emptyData;
            WeatherController.Instance?.ResetToDefaults();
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
            try
            {
                SaveData data = ReadSaveData(saveFilePath);
                if (data == null)
                {
                    string backupPath = saveFilePath + ".bak";
                    data = ReadSaveData(backupPath);
                    if (data != null)
                        Debug.LogWarning("[Dbg][Save] Sauvegarde principale illisible, restauration depuis .bak.");
                }
                if (data == null)
                {
                    Debug.Log("[Dbg][Save] Aucune sauvegarde, démarrage d'une nouvelle partie.");
                    return false;
                }
                LastLoadedData = data;
                bool saveChanged = MigrateToCurrent(data);
                const int knownWeatherMask = (int)(WeatherType.Rain | WeatherType.Fog | WeatherType.Storm);
                WeatherController.Instance?.SetWeather((WeatherType)(data.weatherMask & knownWeatherMask));
                Building.ResetRepairRegistry();
                ClientVisual.ResetCounterRegistry();

                // Apply player data to MoneyManager. A stats block of all zeros with
                // level <= 0 is the signature of a save written while MoneyManager was
                // unavailable (Editor play-mode exit ordering); recover to the starting
                // profile instead of leaving the player at 0 money / level 0 (which can
                // cascade into salary-defaults firing employees).
                bool statsCorrupt = data.money == 0 && data.reputation == 0 && data.level <= 0 && data.xp == 0;
                if (statsCorrupt)
                {
                    Debug.LogWarning("Saved stats block was empty/zeroed; recovering to starting profile.");
                    if (MoneyManager.Instance != null)
                        MoneyManager.Instance.ResetStats();
                    saveChanged = true;
                }
                else if (MoneyManager.Instance != null)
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

                saveChanged |= ApplyOfflineProgress(data);
                RunPostLoadSync();
                if (saveChanged)
                    SaveGame();

                Debug.Log("Game loaded successfully.");
                return true;
            }
            catch (System.Exception e)
            {
                Debug.LogError($"Failed to load game: {e.Message}");
                return false;
            }
        }

        private SaveData ReadSaveData(string path)
        {
            if (string.IsNullOrEmpty(path) || !File.Exists(path)) return null;
            try
            {
                string json = File.ReadAllText(path);
                var data = JsonUtility.FromJson<SaveData>(json);
                if (data == null) return null;
                if (data.saveVersion <= 0) data.saveVersion = 1;
                if (data.saveVersion > SaveData.CurrentVersion) return null;
                return data;
            }
            catch (Exception ex)
            {
                Debug.LogWarning($"[Dbg][Save] Lecture impossible ({Path.GetFileName(path)}) : {ex.Message}");
                return null;
            }
        }

        /// <summary>
        /// Steps an old save up to the current version, applying the per-version transforms.
        /// JsonUtility only populates fields present in the JSON, so fields introduced by a
        /// later version arrive as CLR defaults (null lists, 0 floats); each step restores
        /// the schema defaults for the fields it introduced. Returns true when the save was
        /// actually upgraded so the caller can decide to persist the migration.
        /// </summary>
        private bool MigrateToCurrent(SaveData data)
        {
            if (data == null) return false;
            int version = data.saveVersion;
            if (version <= 0) version = 1;
            if (version >= SaveData.CurrentVersion) return false;

            while (version < SaveData.CurrentVersion)
            {
                switch (version)
                {
                    case 1:
                    case 2:
                        MigrateToV3(data);
                        break;
                    case 3:
                        MigrateToV4(data);
                        break;
                    case 4:
                        MigrateToV5(data);
                        break;
                    case 5:
                        MigrateToV6(data);
                        break;
                    case 6:
                        MigrateToV7(data);
                        break;
                    default:
                        Debug.LogWarning($"[Dbg][Save] Version de sauvegarde inconnue ({version}), migration ignorée.");
                        return false;
                }
                version++;
                data.saveVersion = version;
                Debug.Log($"[Dbg][Save] Sauvegarde migrée de la version {version - 1} vers {version}.");
            }
            return true;
        }

        /// <summary>
        /// v2 → v3: the workshop operations block (quality, reviews, warranty, marketing,
        /// objectives, certifications) was added.
        /// </summary>
        private void MigrateToV3(SaveData data)
        {
            data.workshopSatisfaction = data.workshopSatisfaction > 0f ? data.workshopSatisfaction : 0.72f;
            data.qualityScore = data.qualityScore > 0f ? data.qualityScore : 0.7f;
            data.workshopBranches = data.workshopBranches > 0 ? data.workshopBranches : 1;
            data.objectiveTarget = data.objectiveTarget > 0 ? data.objectiveTarget : 5;
            data.objectiveRemainingSeconds = data.objectiveRemainingSeconds > 0f ? data.objectiveRemainingSeconds : 300f;
            data.marketingDemandMultiplier = data.marketingDemandMultiplier > 0f ? data.marketingDemandMultiplier : 1f;
            data.certificationIds = data.certificationIds ?? new List<string>();
            data.collectionIds = data.collectionIds ?? new List<string>();
            data.departmentIds = data.departmentIds ?? new List<string>();
            data.repairedCategoryIndices = data.repairedCategoryIndices ?? new List<int>();
        }

        /// <summary>
        /// v3 → v4: review history and offline session counters were added.
        /// </summary>
        private void MigrateToV4(SaveData data)
        {
            data.reviewHistory = data.reviewHistory ?? new List<ReviewSaveState>();
        }

        /// <summary>
        /// v4 → v5: the cashier system landed (hired/promoted cashier ids, cash desk level,
        /// per-employee roleTypeIndex). Cashier fields default to empty; employees of an old
        /// save are technicians unless their role matches a cashier role (resolved at load).
        /// </summary>
        private void MigrateToV5(SaveData data)
        {
            data.hiredCashierIds = data.hiredCashierIds ?? new List<string>();
            data.promotedCashierIds = data.promotedCashierIds ?? new List<string>();
        }

        /// <summary>
        /// v5 → v6: the weather mask was added. A missing mask means no weather (0), which is
        /// already the CLR default — nothing to transform.
        /// </summary>
        private void MigrateToV6(SaveData data)
        {
        }

        private void MigrateToV7(SaveData data)
        {
            data.unlockedRoomIds = data.unlockedRoomIds ?? new List<string>();
            data.roomProgress = data.roomProgress ?? new List<RoomProgressSaveState>();
        }

        private bool ApplyOfflineProgress(SaveData data)
        {
            if (data == null || data.lastSaveUtcTicks <= 0 || MoneyManager.Instance == null)
                return false;

            DateTime savedAt;
            try
            {
                savedAt = new DateTime(data.lastSaveUtcTicks, DateTimeKind.Utc);
            }
            catch (ArgumentOutOfRangeException)
            {
                return false;
            }

            double elapsedSeconds = Math.Max(0d, (DateTime.UtcNow - savedAt).TotalSeconds);
            double cappedSeconds = Math.Min(elapsedSeconds, 4d * 60d * 60d);
            if (cappedSeconds < 30d)
                return false;

            var benchesInScene = FindObjectsByType<Building>(FindObjectsInactive.Exclude);
            bool hasHiredEmployees = EmployeeManager.Instance != null
                && EmployeeManager.Instance.GetHiredEmployees().Count > 0;
            bool freeAgentAlreadyExpected = !hasHiredEmployees;
            int staffedBenches = 0;
            bool countedFreeAgent = false;
            foreach (var bench in benchesInScene)
            {
                if (bench == null || !bench.IsUnlocked) continue;
                string employeeId = EmployeeManager.Instance?.GetEmployeeAssignedToBench(bench.BuildingId);
                if (string.IsNullOrEmpty(employeeId)) employeeId = bench.AssignedEmployeeId;

                if (employeeId == EmployeeManager.FreeAgentId && !hasHiredEmployees)
                {
                    if (!countedFreeAgent)
                    {
                        staffedBenches++;
                        countedFreeAgent = true;
                    }
                    continue;
                }

                bool staffed = EmployeeManager.Instance != null
                    && EmployeeManager.Instance.GetEmployeeById(employeeId) != null;
                if (!staffed && freeAgentAlreadyExpected && !countedFreeAgent)
                {
                    staffed = true;
                    countedFreeAgent = true;
                }
                if (staffed) staffedBenches++;
            }

            if (staffedBenches == 0)
                return false;

            double repairsPerMinute = Math.Max(0.25d, staffedBenches * 0.75d);
            double estimatedRepairs = Math.Min(120d, cappedSeconds / 60d * repairsPerMinute);
            int simulatedRepairs = Mathf.Max(0, Mathf.FloorToInt((float)estimatedRepairs));
            if (simulatedRepairs <= 0)
                return false;
            estimatedRepairs = simulatedRepairs;
            int offlineContracts = 0;
            for (int i = 0; i < simulatedRepairs; i++)
            {
                MoneyManager.Instance.IncrementRepairsCompleted();
                MoneyManager.Instance.IncrementClientsServed();
                offlineContracts += ProgressionManager.Instance != null
                    ? ProgressionManager.Instance.ReportOfflineRepairForContracts()
                    : 0;
            }
            double offlineMoney = estimatedRepairs * 35d;
            float offlineReputation = (float)(estimatedRepairs * 0.08d);
            int offlineXp = Mathf.RoundToInt((float)(estimatedRepairs * 4d));
            int estimatedParts = simulatedRepairs;

            MoneyManager.Instance.AddMoney(offlineMoney);
            MoneyManager.Instance.AddReputation(offlineReputation);
            MoneyManager.Instance.AddXP(offlineXp);
            data.lastSaveUtcTicks = DateTime.UtcNow.Ticks;
            LastLoadedData = data;
            WorkshopOperationsSystem.Instance?.RecordOfflineProgress(
                simulatedRepairs,
                simulatedRepairs,
                offlineMoney,
                offlineReputation,
                offlineContracts,
                offlineXp,
                (float)cappedSeconds,
                staffedBenches,
                estimatedParts);
            Debug.Log($"[Dbg][Idle] Offline progress: {estimatedRepairs:F0} repairs, +{offlineMoney:F0}€, +{offlineReputation:F1} réputation, +{offlineXp} XP.");
            return true;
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

            if (IsometricSetup.Instance != null)
            {
                IsometricSetup.Instance.RestoreSavedWorkbenchPositions();
            }

            var bridge = FindAnyObjectByType<WorkshopVisualBridge>();
            if (bridge != null)
            {
                bridge.ResyncAll();
            }
        }
    }
}

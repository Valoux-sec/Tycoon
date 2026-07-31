using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;

namespace ElectronicsRepairTycoon.Managers
{
    /// <summary>
    /// Tracks which workshop upgrades have been purchased and computes aggregate stat bonuses.
    /// </summary>
    public class UpgradeManager : MonoBehaviour, ISaveable
    {
        public static UpgradeManager Instance { get; private set; }

        [Header("All Available Upgrades")]
        [SerializeField] private List<UpgradeData> allUpgrades = new List<UpgradeData>();

        private HashSet<string> purchasedUpgradeIds = new HashSet<string>();

        // Device availability granted by progression (training / machines / research).
        private HashSet<DeviceCategory> unlockedCategories = new HashSet<DeviceCategory>();
        private HashSet<string> unlockedDeviceIds = new HashSet<string>();

        public event Action OnUpgradesChanged;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        /// <summary>
        /// Attempts to buy an upgrade. Returns true if successful.
        /// </summary>
        public bool BuyUpgrade(UpgradeData upgrade)
        {
            if (upgrade == null || purchasedUpgradeIds.Contains(upgrade.id)) return false;

            if (MoneyManager.Instance != null && MoneyManager.Instance.TrySpendMoney(upgrade.cost))
            {
                purchasedUpgradeIds.Add(upgrade.id);
                OnUpgradesChanged?.Invoke();
                Debug.Log($"Purchased upgrade: {upgrade.upgradeName}");
                return true;
            }
            return false;
        }

        public bool IsUpgradePurchased(string upgradeId)
        {
            return purchasedUpgradeIds.Contains(upgradeId);
        }

        /// <summary>
        /// Aggregate global speed bonus. Single source of truth: everything is derived from the
        /// purchase lists that are persisted in the save (shop upgrades here, trainings /
        /// research / tools / machines in ProgressionManager). Never keep a running accumulator
        /// alongside this — it would double-count during the session and halve after a reload.
        /// Per-employee bonuses (EmployeeData.speedMultiplier) are deliberately NOT included:
        /// Building.Tick adds them per technician.
        /// </summary>
        public float GetTotalSpeedBonus()
        {
            float bonus = 0f;
            foreach (var up in allUpgrades)
            {
                if (up != null && purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.speedMultiplierBonus;
                }
            }
            if (ProgressionManager.Instance != null)
                bonus += ProgressionManager.Instance.GetTotalSpeedBonus();
            return bonus;
        }

        /// <summary>
        /// Aggregate global quality bonus. Same single-source-of-truth rule as GetTotalSpeedBonus.
        /// </summary>
        public float GetTotalQualityBonus()
        {
            float bonus = 0f;
            foreach (var up in allUpgrades)
            {
                if (up != null && purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.qualityBonus;
                }
            }
            if (ProgressionManager.Instance != null)
                bonus += ProgressionManager.Instance.GetTotalQualityBonus();
            return bonus;
        }

        /// <summary>
        /// Aggregate parts cost reduction (0..1) granted by completed research.
        /// </summary>
        public float GetGlobalCostReduction()
        {
            float reduction = ProgressionManager.Instance != null
                ? ProgressionManager.Instance.GetTotalCostReduction()
                : 0f;
            return Mathf.Clamp(reduction, 0f, 0.9f);
        }

        /// <summary>
        /// Checks if a device category is unlocked. Default categories (Smartphone, Tablette,
        /// Console) are always available.
        /// </summary>
        public bool IsCategoryUnlocked(DeviceCategory category)
        {
            // Default categories
            if (category == DeviceCategory.Smartphone || category == DeviceCategory.Tablette || category == DeviceCategory.Console)
            {
                return true;
            }

            // Unlocked through progression (training, machine, research)
            if (unlockedCategories.Contains(category))
            {
                return true;
            }

            // Unlocked through a purchased shop upgrade
            foreach (var up in allUpgrades)
            {
                if (up != null && up.unlocksCategory && up.categoryToUnlock == category && purchasedUpgradeIds.Contains(up.id))
                {
                    return true;
                }
            }

            return false;
        }

        /// <summary>
        /// True if this specific device was unlocked individually (TrainingDef.deviceIdsToUnlock),
        /// even when its whole category is still locked.
        /// </summary>
        public bool IsDeviceUnlocked(string deviceId)
        {
            return !string.IsNullOrEmpty(deviceId) && unlockedDeviceIds.Contains(deviceId);
        }

        /// <summary>
        /// Grants a device category. Stored in its own set (persisted) rather than faked as a
        /// purchased upgrade id — the old "unlock_" + name convention silently mismatched the
        /// lowercase upgrade ids and made this a no-op.
        /// </summary>
        public void UnlockCategory(DeviceCategory category)
        {
            if (IsCategoryUnlocked(category)) return;
            unlockedCategories.Add(category);
            OnUpgradesChanged?.Invoke();
            Debug.Log($"Category unlocked via progression: {category}");
        }

        /// <summary>
        /// Grants individual devices (TrainingDef.deviceIdsToUnlock).
        /// </summary>
        public void UnlockDevices(string[] deviceIds)
        {
            if (deviceIds == null) return;
            bool changed = false;
            foreach (var id in deviceIds)
            {
                if (string.IsNullOrEmpty(id)) continue;
                if (unlockedDeviceIds.Add(id))
                {
                    changed = true;
                    Debug.Log($"Device unlocked via progression: {id}");
                }
            }
            if (changed) OnUpgradesChanged?.Invoke();
        }

        public List<UpgradeData> GetAllUpgrades() => allUpgrades;

        #region ISaveable Implementation

        public int SaveLoadOrder => SaveOrder.Upgrades;

        public void SaveState(SaveData saveData)
        {
            saveData.purchasedUpgradeIds = new List<string>(purchasedUpgradeIds);
            saveData.unlockedDeviceIds = new List<string>(unlockedDeviceIds);
            saveData.unlockedCategoryIndices = new List<int>();
            foreach (var cat in unlockedCategories)
            {
                saveData.unlockedCategoryIndices.Add((int)cat);
            }
        }

        public void LoadState(SaveData saveData)
        {
            purchasedUpgradeIds = new HashSet<string>(saveData.purchasedUpgradeIds ?? new List<string>());
            unlockedDeviceIds = new HashSet<string>(saveData.unlockedDeviceIds ?? new List<string>());

            unlockedCategories = new HashSet<DeviceCategory>();
            foreach (var index in saveData.unlockedCategoryIndices ?? new List<int>())
            {
                if (Enum.IsDefined(typeof(DeviceCategory), index))
                {
                    unlockedCategories.Add((DeviceCategory)index);
                }
            }

            OnUpgradesChanged?.Invoke();
        }

        #endregion
    }
}

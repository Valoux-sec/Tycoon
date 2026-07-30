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

        public float GetTotalSpeedBonus()
        {
            float bonus = globalSpeedBonus;
            foreach (var up in allUpgrades)
            {
                if (purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.speedMultiplierBonus;
                }
            }
            if (ProgressionManager.Instance != null)
                bonus += ProgressionManager.Instance.GetTotalSpeedBonus();
            return bonus;
        }

        public float GetTotalQualityBonus()
        {
            float bonus = globalQualityBonus;
            foreach (var up in allUpgrades)
            {
                if (purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.qualityBonus;
                }
            }
            if (ProgressionManager.Instance != null)
                bonus += ProgressionManager.Instance.GetTotalQualityBonus();
            return bonus;
        }

        /// <summary>
        /// Checks if a device category is unlocked. Default categories (Smartphone, Tablet, Console) are always unlocked.
        /// </summary>
        public bool IsCategoryUnlocked(DeviceCategory category)
        {
            if (ProgressionManager.Instance != null && ProgressionManager.Instance.IsPurchased("unlock_" + category.ToString().ToLower()))
                return true;

            // Default categories
            if (category == DeviceCategory.Smartphone || category == DeviceCategory.Tablette || category == DeviceCategory.Console)
            {
                return true;
            }

            // High-tech categories depend on specific tool purchases
            foreach (var up in allUpgrades)
            {
                if (up.unlocksCategory && up.categoryToUnlock == category && purchasedUpgradeIds.Contains(up.id))
                {
                    return true;
                }
            }

            return false;
        }

        public void ApplyGlobalBonus(float speedBonus, float qualityBonus)
        {
            // Store accumulated bonuses from progression system
            globalSpeedBonus += speedBonus;
            globalQualityBonus += qualityBonus;
            OnUpgradesChanged?.Invoke();
        }

        private float globalSpeedBonus = 0f;
        private float globalQualityBonus = 0f;
        private float globalCostReduction = 0f;

        public float GetGlobalSpeedBonus() => globalSpeedBonus;
        public float GetGlobalQualityBonus() => globalQualityBonus;
        public float GetGlobalCostReduction() => globalCostReduction;

        public void ApplyCostReduction(float reduction)
        {
            globalCostReduction += reduction;
            OnUpgradesChanged?.Invoke();
        }

        public void UnlockCategory(DeviceCategory category)
        {
            var flag = purchasedUpgradeIds.Contains("unlock_" + category.ToString());
            if (!flag)
            {
                purchasedUpgradeIds.Add("unlock_" + category.ToString());
                Debug.Log($"Category unlocked via progression: {category}");
            }
        }

        public List<UpgradeData> GetAllUpgrades() => allUpgrades;

        #region ISaveable Implementation

        public void SaveState(SaveData saveData)
        {
            saveData.purchasedUpgradeIds = new List<string>(purchasedUpgradeIds);
        }

        public void LoadState(SaveData saveData)
        {
            purchasedUpgradeIds = new HashSet<string>(saveData.purchasedUpgradeIds ?? new List<string>());
            OnUpgradesChanged?.Invoke();
        }

        #endregion
    }
}

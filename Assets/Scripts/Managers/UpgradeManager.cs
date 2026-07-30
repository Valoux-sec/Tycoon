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

        /// <summary>
        /// Gets the cumulative repair speed modifier from all purchased upgrades.
        /// Formula: 1.0f + Sum(speedMultiplierBonus)
        /// </summary>
        public float GetTotalSpeedBonus()
        {
            float bonus = 0f;
            foreach (var up in allUpgrades)
            {
                if (purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.speedMultiplierBonus;
                }
            }
            return bonus;
        }

        /// <summary>
        /// Gets the cumulative repair quality modifier from all purchased upgrades.
        /// Formula: 1.0f + Sum(qualityBonus)
        /// </summary>
        public float GetTotalQualityBonus()
        {
            float bonus = 0f;
            foreach (var up in allUpgrades)
            {
                if (purchasedUpgradeIds.Contains(up.id))
                {
                    bonus += up.qualityBonus;
                }
            }
            return bonus;
        }

        /// <summary>
        /// Checks if a device category is unlocked. Default categories (Smartphone, Tablet, Console) are always unlocked.
        /// </summary>
        public bool IsCategoryUnlocked(DeviceCategory category)
        {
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

        public List<UpgradeData> GetAllUpgrades() => allUpgrades;

        #region ISaveable Implementation

        public void SaveState(SaveData saveData)
        {
            saveData.purchasedUpgradeIds = new List<string>(purchasedUpgradeIds);
        }

        public void LoadState(SaveData saveData)
        {
            purchasedUpgradeIds = new HashSet<string>(saveData.purchasedUpgradeIds);
            OnUpgradesChanged?.Invoke();
        }

        #endregion
    }
}

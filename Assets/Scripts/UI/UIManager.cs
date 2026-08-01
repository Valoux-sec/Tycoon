using UnityEngine;
using UnityEngine.UI;
using TMPro;
using System;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.UI
{
    /// <summary>
    /// Binds core Tycoon values, client lists, active repairs, and stats to the Canvas UI.
    /// </summary>
    public class UIManager : MonoBehaviour
    {
        [Header("Stats Displays")]
        [SerializeField] private TextMeshProUGUI moneyText;
        [SerializeField] private TextMeshProUGUI reputationText;
        [SerializeField] private TextMeshProUGUI levelText;
        [SerializeField] private TextMeshProUGUI xpText;

        [Header("Interactive Buttons")]
        [SerializeField] private Button upgradeButton; // Now used to Start Repair on the active client's device
        [SerializeField] private Button saveButton;

        [Header("Etabli Details & Queue Display")]
        [SerializeField] private TextMeshProUGUI upgradeDetailsText; // Used as current queue / workshop status label

        [Header("Repair Bench Tracker")]
        [SerializeField] private Building targetRepairBench;
        [SerializeField] private Slider productionProgressBar;

        private void Start()
        {
            // Subscribe to MoneyManager stats updates
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged += UpdateMoneyDisplay;
                MoneyManager.Instance.OnReputationChanged += UpdateReputationDisplay;
                MoneyManager.Instance.OnLevelChanged += UpdateLevelDisplay;
                MoneyManager.Instance.OnXPChanged += UpdateXPDisplay;

                // Set initial values
                UpdateMoneyDisplay(MoneyManager.Instance.Money);
                UpdateReputationDisplay(MoneyManager.Instance.Reputation);
                UpdateLevelDisplay(MoneyManager.Instance.Level);
                UpdateXPDisplay(MoneyManager.Instance.XP);
            }

            // Wire up Save Button
            if (saveButton != null)
            {
                saveButton.onClick.AddListener(OnSaveClicked);
            }

            // Wire up Start Repair Button
            if (upgradeButton != null)
            {
                upgradeButton.onClick.AddListener(OnStartRepairClicked);
            }

            // Bind target Repair Bench progress and upgrade info.
            // The bench is no longer serialized in the scene (the legacy bench_main was
            // removed); resolve the single active Building at runtime instead.
            if (targetRepairBench != null)
            {
                targetRepairBench.OnWorkstationStateChanged += RefreshWorkstationUI;
                RefreshWorkstationUI(targetRepairBench);
            }
            else
            {
                EnsureBenchResolved();
            }

            // Hide the HUD progress bar — progress is now displayed as donut rings above technicians
            if (productionProgressBar != null)
                productionProgressBar.gameObject.SetActive(false);

            // Subscribe to customer queue modifications
            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged += OnQueueUpdated;
            }

            // Perform initial refresh
            OnQueueUpdated();
        }

        private void OnDestroy()
        {
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged -= UpdateMoneyDisplay;
                MoneyManager.Instance.OnReputationChanged -= UpdateReputationDisplay;
                MoneyManager.Instance.OnLevelChanged -= UpdateLevelDisplay;
                MoneyManager.Instance.OnXPChanged -= UpdateXPDisplay;
            }

            if (targetRepairBench != null)
            {
                targetRepairBench.OnWorkstationStateChanged -= RefreshWorkstationUI;
            }

            if (CustomerManager.Instance != null)
            {
                CustomerManager.Instance.OnCustomerQueueChanged -= OnQueueUpdated;
            }
        }

        private void Update()
        {
            // The bench is created at runtime (IsometricSetup.CreateBench), possibly after
            // this Start ran. Resolve it lazily so the UI tracks the real bench.
            EnsureBenchResolved();

            // Update button text and interactable state
            if (upgradeButton != null && targetRepairBench != null)
            {
                bool isBenchIdle = targetRepairBench.ActiveJob == null;
                bool hasCustomers = CustomerManager.Instance != null && CustomerManager.Instance.GetActiveCustomers().Count > 0;

                upgradeButton.interactable = isBenchIdle && hasCustomers;
                
                var btnText = upgradeButton.GetComponentInChildren<TextMeshProUGUI>();
                if (btnText != null)
                {
                    if (!isBenchIdle)
                    {
                        btnText.text = "REPAIRING...";
                    }
                    else if (hasCustomers)
                    {
                        btnText.text = "START NEXT REPAIR";
                    }
                    else
                    {
                        btnText.text = "WAITING FOR CLIENTS";
                    }
                }
            }
        }

        #region Display Updaters

        /// <summary>
        /// Resolves the single active Building (the runtime-created repair bench) once the
        /// environment is set up, and subscribes to its state changes.
        /// </summary>
        private void EnsureBenchResolved()
        {
            if (targetRepairBench != null) return;

            targetRepairBench = FindAnyObjectByType<Building>();
            if (targetRepairBench != null)
            {
                targetRepairBench.OnWorkstationStateChanged += RefreshWorkstationUI;
                RefreshWorkstationUI(targetRepairBench);
            }
        }

        private void UpdateMoneyDisplay(double currentMoney)
        {
            if (moneyText != null)
            {
                moneyText.text = $"Money: {CurrencyFormatter.FormatEuro(currentMoney)}";
            }
        }

        private void UpdateReputationDisplay(float reputation)
        {
            if (reputationText != null)
            {
                reputationText.text = $"Reputation: {reputation:F1}";
            }
        }

        private void UpdateLevelDisplay(int level)
        {
            if (levelText != null)
            {
                levelText.text = $"Level: {level}";
            }
        }

        private void UpdateXPDisplay(int xp)
        {
            if (xpText != null)
            {
                xpText.text = $"XP: {xp}";
            }
            else
            {
                // Simple runtime label fallback if not pre-wired
                if (moneyText != null)
                {
                    var statsHUD = moneyText.transform.parent;
                    var xpObj = statsHUD != null ? statsHUD.Find("XPText") : null;
                    if (xpObj != null)
                    {
                        var tmp = xpObj.GetComponent<TextMeshProUGUI>();
                        if (tmp != null) tmp.text = $"XP: {xp}";
                    }
                }
            }
        }



        private void OnQueueUpdated()
        {
            if (targetRepairBench != null)
            {
                RefreshWorkstationUI(targetRepairBench);
            }
        }

        private void RefreshWorkstationUI(Building building)
        {
            if (building == null || upgradeDetailsText == null) return;

            if (building.ActiveJob != null)
            {
                DeviceData dev = null;
                if (CustomerManager.Instance != null)
                {
                    dev = CustomerManager.Instance.FindDeviceDataByName(building.ActiveJob.deviceDataId);
                }

                string devName = dev != null ? dev.deviceName : "Unknown Device";
                string brandName = dev != null ? dev.brand : "Generic";
                upgradeDetailsText.text = $"Repairing: {brandName} {devName}\n" +
                                         $"Reward: {CurrencyFormatter.FormatEuro(building.ActiveJob.repairPrice)}\n" +
                                         $"Assigned tech: {(string.IsNullOrEmpty(building.AssignedEmployeeId) ? "You (Manual)" : "Technician")}";
            }
            else
            {
                // Display current queue status
                int clientCount = CustomerManager.Instance != null ? CustomerManager.Instance.GetActiveCustomers().Count : 0;
                if (clientCount > 0)
                {
                    var nextClient = CustomerManager.Instance.GetActiveCustomers()[0];
                    DeviceData nextDev = null;
                    if (nextClient.deviceDataIds.Count > 0)
                    {
                        nextDev = CustomerManager.Instance.FindDeviceDataByName(nextClient.deviceDataIds[0]);
                    }

                    string nextDevName = nextDev != null ? nextDev.deviceName : "Unknown Device";
                    upgradeDetailsText.text = $"Next Client in line: {nextClient.customerName} (Lvl {nextClient.level})\n" +
                                             $"Brought: {nextDevName}\n" +
                                             $"Total queue: {clientCount} clients waiting.";
                }
                else
                {
                    upgradeDetailsText.text = "Workbench Idle\nWaiting for customers to bring electronics...";
                }
            }
        }

        #endregion

        #region Button Callbacks

        private void OnSaveClicked()
        {
            if (GameManager.Instance != null && GameManager.Instance.SaveManager != null)
            {
                GameManager.Instance.SaveManager.SaveGame();
            }
        }

        private void OnStartRepairClicked()
        {
            if (targetRepairBench != null && targetRepairBench.ActiveJob == null && CustomerManager.Instance != null)
            {
                var customers = CustomerManager.Instance.GetActiveCustomers();
                if (customers.Count > 0 && customers[0].deviceDataIds.Count > 0)
                {
                    var cust = customers[0];
                    string devId = cust.deviceDataIds[0];
                    DeviceData dev = CustomerManager.Instance.FindDeviceDataByName(devId);
                    if (dev != null)
                    {
                        RepairJob job = new RepairJob(Guid.NewGuid().ToString(), cust.id, dev.name, dev.baseRepairTime, dev.repairPrice);
                        targetRepairBench.AssignJob(job);
                        RefreshWorkstationUI(targetRepairBench);
                    }
                }
            }
        }

        #endregion
    }
}


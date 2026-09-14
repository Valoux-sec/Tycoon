using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Managers
{
    public class ProgressionManager : MonoBehaviour, ISaveable, ITickable
    {
        public static ProgressionManager Instance { get; private set; }

        [Header("Content Database")]
        public ProgressionContent content;

        // Purchased items
        private HashSet<string> purchasedIds = new HashSet<string>();
        private int currentShopLevelIndex = 0;
        private HashSet<string> unlockedRoomIds = new HashSet<string>();
        private Dictionary<string, HashSet<string>> roomPurchasedItemIds = new Dictionary<string, HashSet<string>>();
        private Dictionary<string, int> workbenchLevels = new Dictionary<string, int>();
        private List<string> hiredTechnicianIds = new List<string>();
        private List<string> promotedTechnicianIds = new List<string>();
        private List<string> hiredCashierIds = new List<string>();
        private List<string> promotedCashierIds = new List<string>();
        private int cashDeskLevelIndex = 0;
        private List<string> completedTrainingIds = new List<string>();
        private List<string> completedResearchIds = new List<string>();
        private List<string> activeContractIds = new List<string>();
        private List<string> completedContractIds = new List<string>();
        private Dictionary<string, int> contractProgress = new Dictionary<string, int>();
        private Dictionary<string, float> contractRemainingSeconds = new Dictionary<string, float>();
        private readonly List<string> contractIterationBuffer = new List<string>();
        private readonly List<ClientSegmentDef> clientSegmentBuffer = new List<ClientSegmentDef>();

        public event Action OnProgressionChanged;
        public event Action OnRoomsChanged;
        public event Action<string> OnRoomProgressChanged;
        public event Action<int> OnShopLevelChanged;
        public event Action<string> OnWorkbenchPurchased;
        public event Action<string, int> OnWorkbenchUpgraded;
        public event Action<string> OnContractCompleted;
        public event Action<string> OnContractExpired;

        private RoleChain technicianChain;
        private RoleChain cashierChain;

        public int CurrentShopLevelIndex => currentShopLevelIndex;
        public ShopLevelDef CurrentShopLevel => content != null && content.shopLevels.Count > currentShopLevelIndex
            ? content.shopLevels[currentShopLevelIndex] : null;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;

            // Initialize content as early as possible so LoadState can safely query it.
            // If no asset is assigned, or the assigned asset has no data, fall back to defaults.
            if (content == null || content.shopLevels == null || content.shopLevels.Count == 0)
            {
                content = ProgressionContent.CreateDefault();
            }
            if (content.rooms == null || content.rooms.Count == 0)
            {
                content.rooms = ProgressionContent.CreateDefaultRooms();
            }
            content.EnsureRoomDefaults();
            EnsureRoomsForCurrentLevel();
            EnsureStartingWorkbench();
            BuildRoleChains();
            if (TimeManager.Instance != null)
                TimeManager.Instance.RegisterTickable(this);
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
                TimeManager.Instance.UnregisterTickable(this);
        }

        public void EnsureStartingWorkbench()
        {
            if (content == null || content.workbenchSlots == null || content.workbenchSlots.Count == 0) return;
            var slot = content.workbenchSlots[0];
            if (slot == null) return;
            if (!workbenchLevels.ContainsKey(slot.id))
                workbenchLevels[slot.id] = 0;
            purchasedIds.Add(slot.id);
            var startingRoom = GetRoomDefinition("main_workshop");
            if (startingRoom?.constructionItems != null)
            {
                var startingBenchItem = startingRoom.constructionItems.Find(item => item != null && item.id == "workbench");
                if (startingBenchItem != null)
                    EnsureRoomProgress("main_workshop").Add(startingBenchItem.id);
            }
        }

        #region Shop Evolution

        public bool CanUpgradeShop()
        {
            var next = GetNextShopLevel();
            if (next == null) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < next.cost) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Reputation < next.reputationRequired) return false;
            return true;
        }

        public ShopLevelDef GetNextShopLevel()
        {
            if (content == null || currentShopLevelIndex >= content.shopLevels.Count - 1) return null;
            return content.shopLevels[currentShopLevelIndex + 1];
        }

        public bool UpgradeShop()
        {
            var next = GetNextShopLevel();
            if (next == null) return false;
            if (MoneyManager.Instance == null) return false;
            if (MoneyManager.Instance.Reputation < next.reputationRequired) return false;
            if (!MoneyManager.Instance.TrySpendMoney(next.cost)) return false;

            currentShopLevelIndex++;
            purchasedIds.Add(next.id);
            EnsureRoomsForCurrentLevel();
            OnShopLevelChanged?.Invoke(currentShopLevelIndex);
            OnProgressionChanged?.Invoke();
            Debug.Log($"Shop upgraded to: {next.name}");
            return true;
        }

        public int GetMaxWorkbenches()
        {
            return CurrentShopLevel?.maxWorkbenches ?? 1;
        }

        public bool IsRoomUnlocked(string roomId)
        {
            return !string.IsNullOrEmpty(roomId) && unlockedRoomIds.Contains(roomId);
        }

        public List<string> GetUnlockedRoomIds()
        {
            return new List<string>(unlockedRoomIds);
        }

        public RoomDefinition GetRoomDefinition(string roomId)
        {
            if (content?.rooms == null || string.IsNullOrEmpty(roomId)) return null;
            return content.rooms.Find(room => room != null && room.id == roomId);
        }

        public bool IsRoomAvailable(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            return room != null && currentShopLevelIndex >= room.unlockShopLevel;
        }

        public int GetRoomProgress(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            if (room?.constructionItems == null || !roomPurchasedItemIds.TryGetValue(roomId, out var purchased)) return 0;
            var validIds = new HashSet<string>();
            foreach (var item in room.constructionItems)
                if (item != null && !string.IsNullOrEmpty(item.id)) validIds.Add(item.id);
            int count = 0;
            foreach (var id in purchased)
                if (validIds.Contains(id)) count++;
            return count;
        }

        public int GetRoomMaxProgress(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            return room?.constructionItems?.Count ?? 0;
        }

        public RoomBuildItemDef GetNextRoomBuildItem(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            if (room?.constructionItems == null) return null;
            roomPurchasedItemIds.TryGetValue(roomId, out var purchased);
            foreach (var item in room.constructionItems)
            {
                if (item != null && (purchased == null || !purchased.Contains(item.id)))
                    return item;
            }
            return null;
        }

        public bool IsRoomBuildItemPurchased(string roomId, string itemId)
        {
            return roomPurchasedItemIds.TryGetValue(roomId, out var purchased)
                && purchased.Contains(itemId);
        }

        public List<string> GetRoomUnlockIssues(string roomId)
        {
            var issues = new List<string>();
            var room = GetRoomDefinition(roomId);
            if (room == null) return issues;
            if (currentShopLevelIndex < room.unlockShopLevel)
                issues.Add($"Niveau boutique {room.unlockShopLevel} requis (actuel : {currentShopLevelIndex}).");
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < room.unlockCost)
                issues.Add($"Il manque {FormatCurrency(room.unlockCost - MoneyManager.Instance.Money)}.");
            if (MoneyManager.Instance != null && MoneyManager.Instance.Reputation < room.reputationRequired)
                issues.Add($"Réputation {room.reputationRequired} requise (actuelle : {MoneyManager.Instance.Reputation:F0}).");
            if (!string.IsNullOrEmpty(room.requiredRoomId))
            {
                var required = GetRoomDefinition(room.requiredRoomId);
                int requiredProgress = GetRoomProgress(room.requiredRoomId);
                if (!IsRoomUnlocked(room.requiredRoomId))
                    issues.Add($"Débloquez d'abord {required?.displayName ?? room.requiredRoomId}.");
                else if (room.requiredRoomLevel > 0 && requiredProgress < room.requiredRoomLevel)
                    issues.Add($"{required?.displayName ?? room.requiredRoomId} doit atteindre le niveau {room.requiredRoomLevel}.");
            }
            if (room.requiredTrainingIds != null)
            {
                foreach (var trainingId in room.requiredTrainingIds)
                {
                    if (!string.IsNullOrEmpty(trainingId) && !completedTrainingIds.Contains(trainingId))
                    {
                        var training = content?.trainingCourses.Find(candidate => candidate != null && candidate.id == trainingId);
                        issues.Add($"Formation requise : {training?.name ?? trainingId}.");
                    }
                }
            }
            return issues;
        }

        public bool CanUnlockRoom(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            if (room == null || IsRoomUnlocked(roomId)) return false;
            if (GetRoomUnlockIssues(roomId).Count > 0) return false;
            return MoneyManager.Instance != null && MoneyManager.Instance.Money >= room.unlockCost;
        }

        public bool UnlockRoom(string roomId)
        {
            var room = GetRoomDefinition(roomId);
            if (room == null || IsRoomUnlocked(roomId) || !CanUnlockRoom(roomId)) return false;
            if (!MoneyManager.Instance.TrySpendMoney(room.unlockCost)) return false;
            unlockedRoomIds.Add(roomId);
            EnsureRoomProgress(roomId);
            OnRoomsChanged?.Invoke();
            OnProgressionChanged?.Invoke();
            FindAnyObjectByType<SaveManager>()?.SaveGame();
            return true;
        }

        public bool CanPurchaseRoomBuildItem(string roomId)
        {
            if (!IsRoomUnlocked(roomId)) return false;
            var item = GetNextRoomBuildItem(roomId);
            return item != null && MoneyManager.Instance != null && MoneyManager.Instance.Money >= item.cost;
        }

        public bool PurchaseRoomBuildItem(string roomId)
        {
            if (!CanPurchaseRoomBuildItem(roomId)) return false;
            var item = GetNextRoomBuildItem(roomId);
            if (item == null || !MoneyManager.Instance.TrySpendMoney(item.cost)) return false;
            EnsureRoomProgress(roomId).Add(item.id);
            purchasedIds.Add($"room:{roomId}:{item.id}");
            OnRoomProgressChanged?.Invoke(roomId);
            OnProgressionChanged?.Invoke();
            FindAnyObjectByType<SaveManager>()?.SaveGame();
            return true;
        }

        private HashSet<string> EnsureRoomProgress(string roomId)
        {
            if (!roomPurchasedItemIds.TryGetValue(roomId, out var purchased))
            {
                purchased = new HashSet<string>();
                roomPurchasedItemIds[roomId] = purchased;
            }
            return purchased;
        }

        private static string FormatCurrency(double value)
        {
            return string.Format(System.Globalization.CultureInfo.GetCultureInfo("fr-FR"), "{0:N0} €", Math.Max(0d, value));
        }

        public RoomDefinition GetRoomUnlockedAtShopLevel(int shopLevelIndex)
        {
            if (content?.rooms == null) return null;
            return content.rooms.Find(room => room != null && room.unlockShopLevel == shopLevelIndex);
        }

        public bool IsRoomUnlockedForSlot(string slotId)
        {
            if (content?.rooms == null || string.IsNullOrEmpty(slotId)) return true;
            foreach (var room in content.rooms)
            {
                if (room == null || room.gameplaySlots == null) continue;
                foreach (var gameplaySlot in room.gameplaySlots)
                {
                    if (gameplaySlot == slotId)
                        return IsRoomUnlocked(room.id);
                }
            }
            return true;
        }

        private void RemoveInvalidUnlockedRooms()
        {
            if (content?.rooms == null) return;
            var validIds = new HashSet<string>();
            foreach (var room in content.rooms)
            {
                if (room != null && !string.IsNullOrEmpty(room.id))
                    validIds.Add(room.id);
            }
            unlockedRoomIds.RemoveWhere(id => !validIds.Contains(id));
        }

        private void EnsureRoomsForCurrentLevel()
        {
            if (content?.rooms == null) return;
            RemoveInvalidUnlockedRooms();
            if (content.rooms.Exists(room => room != null && room.id == "main_workshop"))
                unlockedRoomIds.Add("main_workshop");
        }

        public int GetMaxTechnicians()
        {
            return CurrentShopLevel?.maxTechnicians ?? 1;
        }

        public int GetMaxCashiers()
        {
            int shopCap = CurrentShopLevel?.maxCashiers ?? 1;
            int deskCap = GetCashDeskLevel()?.maxCashiers ?? 1;
            return Mathf.Min(shopCap, deskCap);
        }

        #endregion

        #region Workbenches

        public int GetWorkbenchCount()
        {
            return workbenchLevels.Count;
        }

        public bool HasFreeWorkbenchSlot()
        {
            return GetWorkbenchCount() < GetMaxWorkbenches() && GetNextFreeSlot() != null;
        }

        public WorkbenchSlotDef GetNextFreeSlot()
        {
            if (content == null || content.workbenchSlots == null) return null;
            foreach (var slot in content.workbenchSlots)
            {
                if (slot != null && !workbenchLevels.ContainsKey(slot.id))
                    return slot;
            }
            return null;
        }

        public WorkbenchSlotDef FindSlot(string benchId)
        {
            if (content == null || content.workbenchSlots == null) return null;
            return content.workbenchSlots.Find(s => s != null && s.id == benchId);
        }

        public bool IsWorkbenchOwned(string benchId)
        {
            return !string.IsNullOrEmpty(benchId) && workbenchLevels.ContainsKey(benchId);
        }

        public int GetWorkbenchLevel(string benchId)
        {
            return workbenchLevels.GetValueOrDefault(benchId, 0);
        }

        public List<string> GetPurchasedWorkbenchIds()
        {
            return new List<string>(workbenchLevels.Keys);
        }

        public double GetNewWorkbenchCost()
        {
            return content != null ? content.newWorkbenchCost : 800;
        }

        /// <summary>
        /// Buying a workbench always adds a Basique bench on the next free slot.
        /// </summary>
        public bool CanPurchaseWorkbench()
        {
            if (!HasFreeWorkbenchSlot()) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < GetNewWorkbenchCost()) return false;

            var nextSlot = GetNextFreeSlot();
            if (nextSlot != null && !IsRoomUnlockedForSlot(nextSlot.id)) return false;
            var setup = ElectronicsRepairTycoon.Systems.IsometricSetup.Instance;
            if (nextSlot != null && setup != null && !setup.TryGetWorkbenchPosition(nextSlot.id, out _))
                return false;

            return true;
        }

        public bool PurchaseWorkbench()
        {
            if (!CanPurchaseWorkbench()) return false;
            var slot = GetNextFreeSlot();
            if (slot == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(GetNewWorkbenchCost())) return false;

            workbenchLevels[slot.id] = 0;
            purchasedIds.Add(slot.id);
            OnWorkbenchPurchased?.Invoke(slot.id);
            OnProgressionChanged?.Invoke();
            Debug.Log($"Workbench purchased: {slot.id} (Établi Basique)");
            return true;
        }

        public WorkbenchDef GetWorkbenchTier(string benchId)
        {
            return GetTierByIndex(GetWorkbenchLevel(benchId));
        }

        public WorkbenchDef GetNextWorkbenchTier(string benchId)
        {
            if (!IsWorkbenchOwned(benchId)) return null;
            return GetTierByIndex(GetWorkbenchLevel(benchId) + 1);
        }

        public bool IsWorkbenchMaxLevel(string benchId)
        {
            return GetNextWorkbenchTier(benchId) == null;
        }

        public bool CanUpgradeWorkbench(string benchId)
        {
            if (!IsWorkbenchOwned(benchId)) return false;
            var next = GetNextWorkbenchTier(benchId);
            if (next == null) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < next.cost) return false;
            return true;
        }

        public bool UpgradeWorkbench(string benchId)
        {
            if (!CanUpgradeWorkbench(benchId)) return false;
            var next = GetNextWorkbenchTier(benchId);
            if (next == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(next.cost)) return false;

            int newLevel = GetWorkbenchLevel(benchId) + 1;
            workbenchLevels[benchId] = newLevel;
            purchasedIds.Add(next.id);

            OnWorkbenchUpgraded?.Invoke(benchId, newLevel);
            OnProgressionChanged?.Invoke();
            Debug.Log($"Workbench upgraded: {benchId} -> {next.name} (niveau {newLevel})");
            return true;
        }

        private WorkbenchDef GetTierByIndex(int index)
        {
            if (content == null || content.workbenchTiers == null) return null;
            if (index < 0 || index >= content.workbenchTiers.Count) return null;
            return content.workbenchTiers[index];
        }

        #endregion

        #region Cashier & Cash Desk

        public CashDeskLevelDef GetCashDeskLevel()
        {
            if (content == null || content.cashDeskLevels == null || content.cashDeskLevels.Count == 0) return null;
            if (cashDeskLevelIndex >= content.cashDeskLevels.Count) return null;
            return content.cashDeskLevels[cashDeskLevelIndex];
        }

        public CashDeskLevelDef GetNextCashDeskLevel()
        {
            if (content == null || content.cashDeskLevels == null || cashDeskLevelIndex >= content.cashDeskLevels.Count - 1) return null;
            return content.cashDeskLevels[cashDeskLevelIndex + 1];
        }

        public bool CanUpgradeCashDesk()
        {
            var next = GetNextCashDeskLevel();
            if (next == null) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < next.cost) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Reputation < next.reputationRequired) return false;
            return true;
        }

        public bool UpgradeCashDesk()
        {
            var next = GetNextCashDeskLevel();
            if (next == null || MoneyManager.Instance == null) return false;
            if (MoneyManager.Instance.Reputation < next.reputationRequired) return false;
            if (!MoneyManager.Instance.TrySpendMoney(next.cost)) return false;

            cashDeskLevelIndex++;
            purchasedIds.Add(next.id);
            OnProgressionChanged?.Invoke();
            Debug.Log($"Cash desk upgraded to: {next.name}");
            return true;
        }

        public float GetCashDeskIntakeSpeedMultiplier()
        {
            return GetCashDeskLevel()?.intakeSpeedMultiplier ?? 1f;
        }

        public float GetCashDeskPhoneBonus()
        {
            return GetCashDeskLevel()?.phoneBonus ?? 0f;
        }

        public CashierRoleDef FindCashierRole(string roleId)
        {
            return (CashierRoleDef)FindRole(cashierChain, roleId);
        }

        public CashierRoleDef GetHireableCashierRole()
        {
            return (CashierRoleDef)GetHireableRole(cashierChain);
        }

        public CashierRoleDef GetNextCashierRole(string roleId)
        {
            return (CashierRoleDef)GetNextRole(cashierChain, roleId);
        }

        public CashierRoleDef GetCashierEmployeeRole(EmployeeData employee)
        {
            if (employee == null || employee.roleType != EmployeeRoleType.Cashier) return null;
            string roleId = string.IsNullOrEmpty(employee.roleId) ? employee.id : employee.roleId;
            var def = FindCashierRole(roleId);
            return def != null ? def : GetHireableCashierRole();
        }

        public bool CanHireCashier(string cashierId)
        {
            return CanHire(cashierChain, cashierId);
        }

        public bool HireCashier(string cashierId)
        {
            return Hire(cashierChain, cashierId, hiredCashierIds, "Cashier");
        }

        public bool CanPromoteCashier(string roleId, string employeeId)
        {
            return CanPromote(cashierChain, roleId, employeeId);
        }

        public bool PromoteCashier(string roleId, string employeeId)
        {
            return Promote(cashierChain, roleId, employeeId, promotedCashierIds, "Cashier");
        }

        public int GetHiredCashierCount()
        {
            if (EmployeeManager.Instance != null)
                return EmployeeManager.Instance.GetHiredCashierCount();
            return hiredCashierIds.Count;
        }

        public int GetCashierMaxLevel(string roleId)
        {
            return GetMaxLevel(cashierChain, roleId);
        }

        public int GetCashierLevelUpCost(string roleId, string employeeId)
        {
            return GetLevelUpCost(cashierChain, roleId, employeeId);
        }

        public bool CanUpgradeCashier(string roleId, string employeeId)
        {
            return CanUpgrade(cashierChain, roleId, employeeId);
        }

        public bool UpgradeCashier(string roleId, string employeeId)
        {
            return Upgrade(cashierChain, roleId, employeeId, "Cashier");
        }

        #endregion

        #region Training

        public bool CanStartTraining(string trainingId)
        {
            if (completedTrainingIds.Contains(trainingId)) return false;
            var def = FindTraining(trainingId);
            if (def == null) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < def.cost) return false;

            if (def.requiredTrainingIds != null)
            {
                foreach (var req in def.requiredTrainingIds)
                {
                    if (!completedTrainingIds.Contains(req)) return false;
                }
            }
            return true;
        }

        public bool CompleteTraining(string trainingId)
        {
            if (!CanStartTraining(trainingId)) return false;
            var def = FindTraining(trainingId);
            if (def == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(def.cost)) return false;

            completedTrainingIds.Add(trainingId);
            purchasedIds.Add(trainingId);

            // Speed/quality bonuses are NOT pushed to UpgradeManager: they are derived from
            // completedTrainingIds by GetTotalSpeedBonus/GetTotalQualityBonus. Pushing them too
            // would double-count them during the session and halve them after a reload.
            if (def.unlocksNewDevices)
            {
                UpgradeManager.Instance?.UnlockCategory(def.unlocksCategory);
                UpgradeManager.Instance?.UnlockDevices(def.deviceIdsToUnlock);
            }

            OnProgressionChanged?.Invoke();
            Debug.Log($"Training completed: {def.name}");
            return true;
        }

        public bool IsTrainingCompleted(string trainingId)
        {
            return completedTrainingIds.Contains(trainingId);
        }

        private TrainingDef FindTraining(string id)
        {
            return content?.trainingCourses.Find(t => t.id == id);
        }

        #endregion

        #region Tools

        public bool CanPurchaseTool(string toolId)
        {
            if (purchasedIds.Contains(toolId)) return false;
            var def = FindTool(toolId);
            if (def == null) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < def.cost) return false;

            if (def.requiredUpgradeIds != null)
            {
                foreach (var req in def.requiredUpgradeIds)
                {
                    if (!purchasedIds.Contains(req)) return false;
                }
            }
            return true;
        }

        public bool PurchaseTool(string toolId)
        {
            if (!CanPurchaseTool(toolId)) return false;
            var def = FindTool(toolId);
            if (def == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(def.cost)) return false;

            // Bonuses are derived from purchasedIds — see CompleteTraining.
            purchasedIds.Add(toolId);

            OnProgressionChanged?.Invoke();
            Debug.Log($"Tool purchased: {def.name}");
            return true;
        }

        private ToolDef FindTool(string id)
        {
            return content?.tools.Find(t => t.id == id);
        }

        #endregion

        #region Machines

        private MachineDef FindMachine(string id)
        {
            return content?.machines.Find(m => m.id == id);
        }

        #endregion

        #region Client Segments

        private List<ClientSegmentDef> GetUnlockedClientSegments()
        {
            if (content == null) return clientSegmentBuffer;
            float rep = MoneyManager.Instance != null ? MoneyManager.Instance.Reputation : 0;
            clientSegmentBuffer.Clear();
            foreach (var s in content.clientSegments)
            {
                if (s != null && rep >= s.reputationRequired)
                    clientSegmentBuffer.Add(s);
            }
            return clientSegmentBuffer;
        }

        public ClientSegmentDef GetRandomClientSegment()
        {
            var unlocked = GetUnlockedClientSegments();
            if (unlocked.Count == 0) return null;
            return unlocked[UnityEngine.Random.Range(0, unlocked.Count)];
        }

        #endregion

        #region Contracts

        public int ReportOfflineRepairForContracts()
        {
            int completed = 0;
            contractIterationBuffer.Clear();
            contractIterationBuffer.AddRange(activeContractIds);
            foreach (var contractId in contractIterationBuffer)
            {
                var def = FindContract(contractId);
                if (def == null || !def.anyCategory) continue;
                contractProgress[contractId] = contractProgress.GetValueOrDefault(contractId, 0) + 1;
                int current = contractProgress[contractId];
                if (current >= def.requiredRepairs)
                {
                    CompleteContract(contractId);
                    completed++;
                }
            }
            return completed;
        }

        public void ReportRepairForContracts(DeviceCategory category)
        {
            contractIterationBuffer.Clear();
            contractIterationBuffer.AddRange(activeContractIds);
            foreach (var contractId in contractIterationBuffer)
            {
                var def = FindContract(contractId);
                if (def == null) continue;
                if (!def.anyCategory && def.requiredCategory != category) continue;

                contractProgress[contractId] = contractProgress.GetValueOrDefault(contractId, 0) + 1;
                int current = contractProgress[contractId];

                if (current >= def.requiredRepairs)
                {
                    CompleteContract(contractId);
                }
            }
        }

        private void CompleteContract(string contractId)
        {
            var def = FindContract(contractId);
            if (def == null) return;
            activeContractIds.Remove(contractId);
            completedContractIds.Add(contractId);
            purchasedIds.Add(contractId);

            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.AddMoney(def.financialReward);
                MoneyManager.Instance.AddReputation(def.reputationReward);
            }

            OnContractCompleted?.Invoke(contractId);
            OnProgressionChanged?.Invoke();
            Debug.Log($"Contract completed: {def.title} +{def.financialReward}€");
        }

        public void Tick(float deltaTime)
        {
            if (activeContractIds.Count == 0) return;
            contractIterationBuffer.Clear();
            contractIterationBuffer.AddRange(activeContractIds);
            foreach (var contractId in contractIterationBuffer)
            {
                if (!contractRemainingSeconds.ContainsKey(contractId)) continue;
                contractRemainingSeconds[contractId] -= deltaTime;
                if (contractRemainingSeconds[contractId] <= 0f)
                {
                    activeContractIds.Remove(contractId);
                    contractProgress.Remove(contractId);
                    contractRemainingSeconds.Remove(contractId);
                    Debug.Log($"[Dbg][Contract] Contrat expiré : {contractId}");
                    OnContractExpired?.Invoke(contractId);
                    OnProgressionChanged?.Invoke();
                }
            }
        }

        private ContractDef FindContract(string id)
        {
            return content?.contracts.Find(c => c.id == id);
        }

        /// <summary>Returns true if the contract has been completed by the player.</summary>
        public bool IsContractCompleted(string contractId)
        {
            return completedContractIds.Contains(contractId);
        }

        /// <summary>Returns true if the contract is currently active.</summary>
        public bool IsContractActive(string contractId)
        {
            return activeContractIds.Contains(contractId);
        }

        /// <summary>Gets the remaining time for an active contract. Returns false if contract is not active.</summary>
        public bool GetContractRemainingTime(string contractId, out float remaining)
        {
            if (contractRemainingSeconds.TryGetValue(contractId, out remaining))
                return true;
            remaining = 0f;
            return false;
        }

        /// <summary>Checks if a contract can be started (prerequisites met, not already active/completed, enough reputation).</summary>
        public bool CanStartContract(string contractId)
        {
            var def = FindContract(contractId);
            if (def == null) return false;
            if (IsContractActive(contractId) || IsContractCompleted(contractId)) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Reputation < def.reputationRequired) return false;
            if (!AreContractPrerequisitesMet(this, def)) return false;
            return true;
        }

        /// <summary>Activates a contract: adds to active list, starts timer, resets progress.</summary>
        public bool StartContract(string contractId)
        {
            var def = FindContract(contractId);
            if (def == null) return false;
            if (!CanStartContract(contractId)) return false;
            if (MoneyManager.Instance == null) return false;

            activeContractIds.Add(contractId);
            contractProgress[contractId] = 0;
            contractRemainingSeconds[contractId] = def.timeLimitSeconds;
            Debug.Log($"[Contract] Started: {def.title} (time limit: {def.timeLimitSeconds}s, required repairs: {def.requiredRepairs})");
            OnProgressionChanged?.Invoke();
            return true;
        }

        private static bool AreContractPrerequisitesMet(ProgressionManager pm, ContractDef contract)
        {
            if (contract.requiredUpgradeIds == null) return true;
            foreach (var requiredId in contract.requiredUpgradeIds)
            {
                if (!pm.IsPurchased(requiredId)) return false;
            }
            return true;
        }

        #endregion

        #region Research

        private ResearchDef FindResearch(string id)
        {
            return content?.researchProjects.Find(r => r.id == id);
        }

        #endregion

        #region Role Chains (shared technician/cashier logic)

        /// <summary>
        /// Description of one promotion chain (technician or cashier). The two chains share
        /// the exact same hire/promote/level-up mechanics; only the role list, the employee
        /// mutation rules and the hiring caps differ.
        /// </summary>
        private sealed class RoleChain
        {
            public IReadOnlyList<EmployeeRoleDefBase> roles;
            public Func<bool> canHire;
            public Func<EmployeeData, EmployeeRoleDefBase> resolveEmployeeRole;
            public Func<EmployeeRoleDefBase, EmployeeData> createEmployee;
            public Action<EmployeeData, EmployeeRoleDefBase> applyPromotion;
            public Action<EmployeeData, EmployeeRoleDefBase> applyLevelUp;
        }

        private void BuildRoleChains()
        {
            technicianChain = new RoleChain
            {
                roles = content.technicianRoles,
                canHire = () => GetHiredTechnicianCount() < GetMaxTechnicians() && GetHiredTechnicianCount() < GetWorkbenchCount(),
                resolveEmployeeRole = GetEmployeeRole,
                createEmployee = CreateTechnicianEmployee,
                applyPromotion = ApplyTechnicianPromotion,
                applyLevelUp = ApplyTechnicianLevelUp
            };

            cashierChain = new RoleChain
            {
                roles = content.cashierRoles,
                canHire = () => GetHiredCashierCount() < GetMaxCashiers(),
                resolveEmployeeRole = GetCashierEmployeeRole,
                createEmployee = CreateCashierEmployee,
                applyPromotion = ApplyCashierPromotion,
                applyLevelUp = ApplyCashierLevelUp
            };
        }

        private EmployeeData CreateTechnicianEmployee(EmployeeRoleDefBase roleDef)
        {
            var def = (TechnicianRoleDef)roleDef;
            var data = ScriptableObject.CreateInstance<EmployeeData>();
            data.id = CreateUniqueEmployeeId(def.id);
            data.roleId = def.id;
            data.employeeName = def.roleName;
            data.level = 1;
            data.dailyWage = def.dailyWage;
            data.speedMultiplier = def.baseSpeed;
            data.qualityBonus = def.baseQuality;
            data.specialization = def.specialization;
            return data;
        }

        private EmployeeData CreateCashierEmployee(EmployeeRoleDefBase roleDef)
        {
            var def = (CashierRoleDef)roleDef;
            var data = ScriptableObject.CreateInstance<EmployeeData>();
            data.id = CreateUniqueEmployeeId(def.id);
            data.roleId = def.id;
            data.employeeName = def.roleName;
            data.level = 1;
            data.dailyWage = def.dailyWage;
            data.speedMultiplier = def.intakeSpeed;
            data.qualityBonus = 1f;
            data.specialization = DeviceCategory.Smartphone;
            data.roleType = EmployeeRoleType.Cashier;
            return data;
        }

        private static void ApplyTechnicianPromotion(EmployeeData emp, EmployeeRoleDefBase roleDef)
        {
            var def = (TechnicianRoleDef)roleDef;
            emp.roleId = def.id;
            emp.employeeName = def.roleName;
            emp.level = Mathf.Max(emp.level, def.minLevel);
            emp.dailyWage = def.promotionDailyWage;
            emp.speedMultiplier = def.baseSpeed;
            emp.qualityBonus = def.baseQuality;
            emp.specialization = def.specialization;
        }

        private static void ApplyCashierPromotion(EmployeeData emp, EmployeeRoleDefBase roleDef)
        {
            var def = (CashierRoleDef)roleDef;
            emp.roleId = def.id;
            emp.employeeName = def.roleName;
            emp.dailyWage = def.promotionDailyWage;
            emp.speedMultiplier = def.intakeSpeed;
            emp.qualityBonus = 1f;
        }

        private static void ApplyTechnicianLevelUp(EmployeeData emp, EmployeeRoleDefBase roleDef)
        {
            var def = (TechnicianRoleDef)roleDef;
            emp.level += 1;
            emp.speedMultiplier += def.levelUpSpeedStep;
            emp.qualityBonus += def.levelUpQualityStep;
            emp.dailyWage += def.levelUpWageIncrease;
        }

        private static void ApplyCashierLevelUp(EmployeeData emp, EmployeeRoleDefBase roleDef)
        {
            var def = (CashierRoleDef)roleDef;
            emp.level += 1;
            emp.speedMultiplier += def.levelUpIntakeStep;
            emp.dailyWage += def.levelUpWageIncrease;
        }

        private static EmployeeRoleDefBase FindRole(RoleChain chain, string roleId)
        {
            if (chain?.roles == null || string.IsNullOrEmpty(roleId)) return null;
            foreach (var r in chain.roles)
                if (r != null && r.id == roleId) return r;
            return null;
        }

        private static EmployeeRoleDefBase GetHireableRole(RoleChain chain)
        {
            if (chain?.roles == null) return null;
            foreach (var r in chain.roles)
                if (r != null && string.IsNullOrEmpty(r.promoteFromId)) return r;
            return null;
        }

        private static EmployeeRoleDefBase GetNextRole(RoleChain chain, string roleId)
        {
            if (chain?.roles == null || string.IsNullOrEmpty(roleId)) return null;
            foreach (var r in chain.roles)
                if (r != null && r.promoteFromId == roleId) return r;
            return null;
        }

        private static EmployeeData GetEmployeeById(string employeeId)
        {
            if (EmployeeManager.Instance == null || string.IsNullOrEmpty(employeeId)) return null;
            return EmployeeManager.Instance.GetHiredEmployees().Find(employee => employee != null && employee.id == employeeId);
        }

        private bool CanHire(RoleChain chain, string roleId)
        {
            var def = FindRole(chain, roleId);
            if (def == null || !string.IsNullOrEmpty(def.promoteFromId)) return false;
            if (chain.canHire != null && !chain.canHire()) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < def.hiringCost) return false;
            return true;
        }

        private bool Hire(RoleChain chain, string roleId, List<string> hiredIds, string kind)
        {
            if (!CanHire(chain, roleId)) return false;
            var def = FindRole(chain, roleId);
            if (def == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(def.hiringCost)) return false;

            hiredIds.Add(roleId);
            purchasedIds.Add(roleId);

            EmployeeManager.Instance?.HireEmployee(chain.createEmployee(def));

            OnProgressionChanged?.Invoke();
            Debug.Log($"{kind} hired: {def.roleName}");
            return true;
        }

        private bool CanPromote(RoleChain chain, string roleId, string employeeId)
        {
            var def = FindRole(chain, roleId);
            var emp = GetEmployeeById(employeeId);
            if (def == null || emp == null || string.IsNullOrEmpty(def.promoteFromId)) return false;
            var empRole = chain.resolveEmployeeRole(emp);
            if (empRole == null || empRole.id != def.promoteFromId) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < def.promotionCost) return false;
            return true;
        }

        private bool Promote(RoleChain chain, string roleId, string employeeId, List<string> promotedIds, string kind)
        {
            if (!CanPromote(chain, roleId, employeeId)) return false;
            var def = FindRole(chain, roleId);
            var emp = GetEmployeeById(employeeId);
            if (def == null || emp == null || MoneyManager.Instance == null) return false;
            if (!MoneyManager.Instance.TrySpendMoney(def.promotionCost)) return false;

            chain.applyPromotion(emp, def);

            // The chain is per-employee: an employee climbs one step at a time, so a
            // promotion is never blocked by a previous promotion of another employee.
            promotedIds.Add(roleId);
            purchasedIds.Add(roleId);

            OnProgressionChanged?.Invoke();
            Debug.Log($"{kind} promoted: {def.roleName} ({emp.id})");
            return true;
        }

        private static int GetMaxLevel(RoleChain chain, string roleId)
        {
            var def = FindRole(chain, roleId);
            return def != null ? Mathf.Max(1, def.maxLevel) : 1;
        }

        private static int GetLevelUpCost(RoleChain chain, string roleId, string employeeId)
        {
            var def = FindRole(chain, roleId);
            var emp = GetEmployeeById(employeeId);
            if (def == null || emp == null) return 0;
            int level = Mathf.Max(1, emp.level);
            return Mathf.RoundToInt((float)(def.levelUpCostBase + def.levelUpCostStep * (level - 1)));
        }

        private bool CanUpgrade(RoleChain chain, string roleId, string employeeId)
        {
            var def = FindRole(chain, roleId);
            var emp = GetEmployeeById(employeeId);
            if (def == null || emp == null) return false;
            if (emp.level >= GetMaxLevel(chain, roleId)) return false;
            if (MoneyManager.Instance != null && MoneyManager.Instance.Money < GetLevelUpCost(chain, roleId, employeeId)) return false;
            return true;
        }

        private bool Upgrade(RoleChain chain, string roleId, string employeeId, string kind)
        {
            var def = FindRole(chain, roleId);
            var emp = GetEmployeeById(employeeId);
            if (def == null || emp == null) return false;
            if (emp.level >= GetMaxLevel(chain, roleId)) return false;
            if (MoneyManager.Instance == null) return false;

            int cost = GetLevelUpCost(chain, roleId, employeeId);
            if (!MoneyManager.Instance.TrySpendMoney(cost)) return false;

            chain.applyLevelUp(emp, def);

            OnProgressionChanged?.Invoke();
            Debug.Log($"{kind} upgraded: {emp.employeeName} ({emp.id}) -> Niveau {emp.level} (coût {cost}€, salaire {emp.dailyWage}€/jour)");
            return true;
        }

        #endregion

        #region General Queries

        public bool IsPurchased(string id)
        {
            return purchasedIds.Contains(id);
        }

        public bool CanHireTechnician(string technicianId)
        {
            return CanHire(technicianChain, technicianId);
        }

        public bool HireTechnician(string technicianId)
        {
            return Hire(technicianChain, technicianId, hiredTechnicianIds, "Technician");
        }

        public bool CanPromoteTechnician(string roleId, string employeeId)
        {
            return CanPromote(technicianChain, roleId, employeeId);
        }

        public bool PromoteTechnician(string roleId, string employeeId)
        {
            return Promote(technicianChain, roleId, employeeId, promotedTechnicianIds, "Technician");
        }

        private string CreateUniqueEmployeeId(string roleId)
        {
            int suffix = 1;
            string candidate;
            do
            {
                candidate = $"{roleId}_{suffix}";
                suffix++;
            }
            while (EmployeeManager.Instance != null && EmployeeManager.Instance.GetEmployeeById(candidate) != null);
            return candidate;
        }

        public TechnicianRoleDef FindTechnicianRole(string roleId)
        {
            return (TechnicianRoleDef)FindRole(technicianChain, roleId);
        }

        /// <summary>
        /// Resolves the role currently backing an employee. Legacy employees saved without a
        /// roleId (and whose id matches no role, e.g. the old candidate-pool assets) are
        /// treated as the base hireable role so they stay improvable through the chain.
        /// </summary>
        public TechnicianRoleDef GetEmployeeRole(EmployeeData employee)
        {
            if (employee == null) return null;
            string roleId = string.IsNullOrEmpty(employee.roleId) ? employee.id : employee.roleId;
            var def = FindTechnicianRole(roleId);
            return def != null ? def : GetHireableTechnicianRole();
        }

        /// <summary>
        /// The role that is directly hireable — the chain base (Stagiaire), i.e. the
        /// only role without promoteFromId. Every other role is reached by promotion.
        /// </summary>
        public TechnicianRoleDef GetHireableTechnicianRole()
        {
            return (TechnicianRoleDef)GetHireableRole(technicianChain);
        }

        /// <summary>
        /// The next step in the promotion chain for an employee currently in roleId.
        /// Returns null when roleId is already the last role.
        /// </summary>
        public TechnicianRoleDef GetNextTechnicianRole(string roleId)
        {
            return (TechnicianRoleDef)GetNextRole(technicianChain, roleId);
        }

        public int GetTechnicianMaxLevel(string roleId)
        {
            return GetMaxLevel(technicianChain, roleId);
        }

        public int GetTechnicianLevelUpCost(string roleId, string employeeId)
        {
            return GetLevelUpCost(technicianChain, roleId, employeeId);
        }

        public bool CanUpgradeTechnician(string roleId, string employeeId)
        {
            return CanUpgrade(technicianChain, roleId, employeeId);
        }

        public bool UpgradeTechnician(string roleId, string employeeId)
        {
            return Upgrade(technicianChain, roleId, employeeId, "Technician");
        }

        public int GetHiredTechnicianCount()
        {
            if (EmployeeManager.Instance != null)
                return EmployeeManager.Instance.GetHiredTechnicianCount();
            return hiredTechnicianIds.Count;
        }

        public float GetTotalSpeedBonus()
        {
            float bonus = 0;
            foreach (var id in completedTrainingIds)
            {
                var t = FindTraining(id);
                if (t != null) bonus += t.speedBonus;
            }
            foreach (var id in completedResearchIds)
            {
                var r = FindResearch(id);
                if (r != null) bonus += r.speedBonus;
            }
            foreach (var id in purchasedIds)
            {
                var tool = FindTool(id);
                if (tool != null) bonus += tool.speedBonus;
                var machine = FindMachine(id);
                if (machine != null) bonus += machine.speedBonus;
            }
            return bonus;
        }

        public float GetTotalQualityBonus()
        {
            float bonus = 0;
            foreach (var id in completedTrainingIds)
            {
                var t = FindTraining(id);
                if (t != null) bonus += t.qualityBonus;
            }
            foreach (var id in completedResearchIds)
            {
                var r = FindResearch(id);
                if (r != null) bonus += r.qualityBonus;
            }
            foreach (var id in purchasedIds)
            {
                var tool = FindTool(id);
                if (tool != null) bonus += tool.qualityBonus;
                var machine = FindMachine(id);
                if (machine != null) bonus += machine.qualityBonus;
            }
            return bonus;
        }

        #endregion

        #region Save/Load

        public int SaveLoadOrder => SaveOrder.Progression;

        public void SaveState(SaveData saveData)
        {
            saveData.progressionPurchasedIds = new List<string>(purchasedIds);
            saveData.shopLevelIndex = currentShopLevelIndex;
            saveData.unlockedRoomIds = new List<string>(unlockedRoomIds);
            saveData.roomProgress = roomPurchasedItemIds
                .Select(kv => new RoomProgressSaveState
                {
                    roomId = kv.Key,
                    purchasedItemIds = new List<string>(kv.Value)
                })
                .ToList();
            saveData.workbenchLevels = workbenchLevels
                .Select(kv => new WorkbenchSaveState { benchId = kv.Key, level = kv.Value })
                .ToList();
            saveData.hiredTechnicianIds = new List<string>(hiredTechnicianIds);
            saveData.promotedTechnicianIds = new List<string>(promotedTechnicianIds);
            saveData.hiredCashierIds = new List<string>(hiredCashierIds);
            saveData.promotedCashierIds = new List<string>(promotedCashierIds);
            saveData.cashDeskLevelIndex = cashDeskLevelIndex;
            saveData.completedTrainingIds = new List<string>(completedTrainingIds);
            saveData.completedResearchIds = new List<string>(completedResearchIds);
            saveData.activeContractIds = new List<string>(activeContractIds);
            saveData.completedContractIds = new List<string>(completedContractIds);
            saveData.contractProgressKeys = new List<string>(contractProgress.Keys);
            saveData.contractProgressValues = new List<int>(contractProgress.Values);
            saveData.activeContractRemainingSeconds = new List<float>();
            foreach (var id in activeContractIds)
                saveData.activeContractRemainingSeconds.Add(contractRemainingSeconds.GetValueOrDefault(id, 0f));
        }

        public void LoadState(SaveData saveData)
        {
            purchasedIds = new HashSet<string>(saveData.progressionPurchasedIds ?? new List<string>());
            currentShopLevelIndex = Mathf.Clamp(saveData.shopLevelIndex, 0, Mathf.Max(0, (content?.shopLevels?.Count ?? 1) - 1));
            content?.EnsureRoomDefaults();
            unlockedRoomIds = new HashSet<string>(saveData.unlockedRoomIds ?? new List<string>());
            RemoveInvalidUnlockedRooms();
            roomPurchasedItemIds = new Dictionary<string, HashSet<string>>();
            foreach (var roomState in saveData.roomProgress ?? new List<RoomProgressSaveState>())
            {
                if (roomState == null || string.IsNullOrEmpty(roomState.roomId)) continue;
                roomPurchasedItemIds[roomState.roomId] = new HashSet<string>(roomState.purchasedItemIds ?? new List<string>());
            }
            workbenchLevels = new Dictionary<string, int>();
            var validBenchIds = new HashSet<string>();
            if (content?.workbenchSlots != null)
            {
                foreach (var slot in content.workbenchSlots)
                {
                    if (slot != null && !string.IsNullOrEmpty(slot.id))
                        validBenchIds.Add(slot.id);
                }
            }
            foreach (var ws in saveData.workbenchLevels ?? new List<WorkbenchSaveState>())
            {
                if (ws != null && !string.IsNullOrEmpty(ws.benchId) && validBenchIds.Contains(ws.benchId))
                    workbenchLevels[ws.benchId] = ws.level;
            }

            // Migration: legacy saves stored purchasedWorkbenchIds (old per-bench defs).
            // The new model resets every owned bench to Basique (level 0).
            if (workbenchLevels.Count == 0 && saveData.purchasedWorkbenchIds != null)
            {
                foreach (var id in saveData.purchasedWorkbenchIds)
                {
                    if (!string.IsNullOrEmpty(id) && !workbenchLevels.ContainsKey(id))
                        workbenchLevels[id] = 0;
                }
            }
            hiredTechnicianIds = new List<string>(saveData.hiredTechnicianIds ?? new List<string>());
            promotedTechnicianIds = new List<string>(saveData.promotedTechnicianIds ?? new List<string>());
            hiredCashierIds = new List<string>(saveData.hiredCashierIds ?? new List<string>());
            promotedCashierIds = new List<string>(saveData.promotedCashierIds ?? new List<string>());
            cashDeskLevelIndex = saveData.cashDeskLevelIndex;
            int maxDeskIndex = Mathf.Max(0, (content?.cashDeskLevels?.Count ?? 1) - 1);
            cashDeskLevelIndex = Mathf.Clamp(cashDeskLevelIndex, 0, maxDeskIndex);
            completedTrainingIds = new List<string>(saveData.completedTrainingIds ?? new List<string>());
            completedResearchIds = new List<string>(saveData.completedResearchIds ?? new List<string>());
            activeContractIds = new List<string>(saveData.activeContractIds ?? new List<string>());
            completedContractIds = new List<string>(saveData.completedContractIds ?? new List<string>());
            contractProgress = new Dictionary<string, int>();
            contractRemainingSeconds = new Dictionary<string, float>();

            var progressKeys = saveData.contractProgressKeys ?? new List<string>();
            var progressValues = saveData.contractProgressValues ?? new List<int>();
            for (int i = 0; i < progressKeys.Count && i < progressValues.Count; i++)
            {
                if (!string.IsNullOrEmpty(progressKeys[i]))
                    contractProgress[progressKeys[i]] = Mathf.Max(0, progressValues[i]);
            }

            var remaining = saveData.activeContractRemainingSeconds ?? new List<float>();
            for (int i = 0; i < activeContractIds.Count; i++)
            {
                var def = FindContract(activeContractIds[i]);
                contractRemainingSeconds[activeContractIds[i]] = i < remaining.Count && remaining[i] > 0f
                    ? remaining[i]
                    : Mathf.Max(1f, def != null ? def.timeLimitSeconds : 600f);
            }

            EnsureRoomsForCurrentLevel();
            EnsureStartingWorkbench();
            OnProgressionChanged?.Invoke();
            foreach (var roomId in roomPurchasedItemIds.Keys)
                OnRoomProgressChanged?.Invoke(roomId);
            OnRoomsChanged?.Invoke();
        }

        #endregion
    }
}

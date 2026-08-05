using System;
using System.Collections.Generic;
using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.Managers
{
    public class StockManager : MonoBehaviour, ITickable, ISaveable
    {
        [Serializable]
        private class PendingOrder
        {
            public string partId;
            public int quantity;
            public float remainingSeconds;
        }

        public static StockManager Instance { get; private set; }

        private readonly Dictionary<string, int> stock = new Dictionary<string, int>();
        private readonly List<PendingOrder> pendingOrders = new List<PendingOrder>();

        public event Action OnStockChanged;
        public event Action<string> OnOrderDelivered;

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

        private void Start()
        {
            if (TimeManager.Instance != null)
                TimeManager.Instance.RegisterTickable(this);
        }

        private void OnDestroy()
        {
            if (TimeManager.Instance != null)
                TimeManager.Instance.UnregisterTickable(this);
        }

        public int SaveLoadOrder => SaveOrder.Stock;

        public void Tick(float deltaTime)
        {
            bool changed = false;
            for (int i = pendingOrders.Count - 1; i >= 0; i--)
            {
                var order = pendingOrders[i];
                if (order == null)
                {
                    pendingOrders.RemoveAt(i);
                    continue;
                }

                order.remainingSeconds -= deltaTime;
                if (order.remainingSeconds > 0f) continue;

                AddStock(order.partId, order.quantity);
                OnOrderDelivered?.Invoke(order.partId);
                pendingOrders.RemoveAt(i);
                changed = true;
            }

            if (changed)
                OnStockChanged?.Invoke();
        }

        public int GetStock(string partId)
        {
            if (string.IsNullOrEmpty(partId)) return 0;
            return stock.TryGetValue(partId, out int amount) ? amount : 0;
        }

        public int GetTotalStock()
        {
            int total = 0;
            foreach (var amount in stock.Values)
                total += Mathf.Max(0, amount);
            return total;
        }

        public int ConsumePartsForCategory(DeviceCategory category, int quantity)
        {
            if (quantity <= 0) return 0;
            int consumed = 0;
            var parts = ProgressionManager.Instance?.content?.parts;
            if (parts == null) return 0;
            foreach (var part in parts)
            {
                if (part == null || part.deviceCategory != category || consumed >= quantity)
                    continue;
                int available = GetStock(part.id);
                int take = Mathf.Min(available, quantity - consumed);
                stock[part.id] = available - take;
                consumed += take;
            }
            if (consumed > 0)
                OnStockChanged?.Invoke();
            return consumed;
        }

        public int GetStockForCategory(DeviceCategory category)
        {
            int total = 0;
            var parts = ProgressionManager.Instance?.content?.parts;
            if (parts == null) return 0;
            foreach (var part in parts)
            {
                if (part != null && part.deviceCategory == category)
                    total += GetStock(part.id);
            }
            return total;
        }

        public int GetPendingQuantity(string partId)
        {
            int total = 0;
            foreach (var order in pendingOrders)
            {
                if (order != null && order.partId == partId)
                    total += order.quantity;
            }
            return total;
        }

        public void ReturnReservedPart(string partId)
        {
            if (string.IsNullOrEmpty(partId)) return;
            AddStock(partId, 1);
            OnStockChanged?.Invoke();
        }

        public bool HasPartForCategory(DeviceCategory category)
        {
            return GetStockForCategory(category) > 0;
        }

        public bool TryReserveForCategory(DeviceCategory category, out string partId, out double cost)
        {
            partId = null;
            cost = 0d;
            var parts = ProgressionManager.Instance?.content?.parts;
            if (parts == null) return false;

            foreach (var part in parts)
            {
                if (part == null || part.deviceCategory != category || GetStock(part.id) <= 0)
                    continue;
                if (ProgressionManager.Instance != null && !ProgressionManager.Instance.IsPartUnlocked(part.id))
                    continue;

                stock[part.id] = GetStock(part.id) - 1;
                partId = part.id;
                cost = GetEffectivePartCost(part.id);
                OnStockChanged?.Invoke();
                return true;
            }
            return false;
        }

        public bool CanOrder(string partId, int quantity = 1)
        {
            if (quantity <= 0 || string.IsNullOrEmpty(partId)) return false;
            var part = FindPart(partId);
            if (part == null || quantity > part.maxStock) return false;
            if (ProgressionManager.Instance != null && !ProgressionManager.Instance.IsPartUnlocked(partId))
                return false;

            int available = GetStock(partId) + GetPendingQuantity(partId);
            return available + quantity <= part.maxStock
                && MoneyManager.Instance != null
                && MoneyManager.Instance.Money >= GetEffectivePartCost(partId) * quantity;
        }

        public bool OrderPart(string partId, int quantity = 1)
        {
            if (!CanOrder(partId, quantity)) return false;
            var part = FindPart(partId);
            if (part == null || MoneyManager.Instance == null) return false;

            double totalCost = GetEffectivePartCost(partId) * quantity;
            if (!MoneyManager.Instance.TrySpendMoney(totalCost)) return false;

            var supplier = ProgressionManager.Instance?.GetFastestSupplierForCategory(part.deviceCategory);
            float deliveryMultiplier = supplier != null ? Mathf.Max(0.1f, supplier.deliveryTimeMultiplier) : 1f;
            pendingOrders.Add(new PendingOrder
            {
                partId = partId,
                quantity = quantity,
                remainingSeconds = 20f * deliveryMultiplier
            });
            OnStockChanged?.Invoke();
            Debug.Log($"[Dbg][Stock] Commande {quantity}x {part.name}, livraison dans {20f * deliveryMultiplier:F0}s");
            return true;
        }

        public double GetEffectivePartCost(string partId)
        {
            double cost = ProgressionManager.Instance?.GetPartCost(partId) ?? 0d;
            float reduction = UpgradeManager.Instance != null ? UpgradeManager.Instance.GetGlobalCostReduction() : 0f;
            return Math.Max(0d, cost * (1d - reduction));
        }

        public string GetPartName(string partId)
        {
            return FindPart(partId)?.name ?? partId;
        }

        private PartDef FindPart(string partId)
        {
            return ProgressionManager.Instance?.content?.parts?.Find(part => part != null && part.id == partId);
        }

        private void AddStock(string partId, int quantity)
        {
            if (string.IsNullOrEmpty(partId) || quantity <= 0) return;
            stock[partId] = GetStock(partId) + quantity;
        }

        private void InitializeStartingStock()
        {
            stock.Clear();
            pendingOrders.Clear();
            var parts = ProgressionManager.Instance?.content?.parts;
            if (parts == null) return;
            foreach (var part in parts)
            {
                if (part != null && part.availableFromStart)
                    stock[part.id] = Mathf.Min(part.maxStock, Mathf.Max(3, part.maxStock / 3));
            }
        }

        public void SaveState(SaveData saveData)
        {
            saveData.stockInitialized = true;
            saveData.partStockKeys.Clear();
            saveData.partStockValues.Clear();
            foreach (var pair in stock)
            {
                saveData.partStockKeys.Add(pair.Key);
                saveData.partStockValues.Add(pair.Value);
            }

            saveData.pendingPartOrderIds.Clear();
            saveData.pendingPartOrderQuantities.Clear();
            saveData.pendingPartOrderRemainingSeconds.Clear();
            foreach (var order in pendingOrders)
            {
                if (order == null) continue;
                saveData.pendingPartOrderIds.Add(order.partId);
                saveData.pendingPartOrderQuantities.Add(order.quantity);
                saveData.pendingPartOrderRemainingSeconds.Add(order.remainingSeconds);
            }
        }

        public void LoadState(SaveData saveData)
        {
            stock.Clear();
            pendingOrders.Clear();

            var keys = saveData.partStockKeys ?? new List<string>();
            var values = saveData.partStockValues ?? new List<int>();
            for (int i = 0; i < keys.Count && i < values.Count; i++)
            {
                if (!string.IsNullOrEmpty(keys[i]))
                    stock[keys[i]] = Mathf.Max(0, values[i]);
            }

            if (!saveData.stockInitialized)
                InitializeStartingStock();

            var orderIds = saveData.pendingPartOrderIds ?? new List<string>();
            var quantities = saveData.pendingPartOrderQuantities ?? new List<int>();
            var remaining = saveData.pendingPartOrderRemainingSeconds ?? new List<float>();
            for (int i = 0; i < orderIds.Count && i < quantities.Count && i < remaining.Count; i++)
            {
                if (string.IsNullOrEmpty(orderIds[i]) || quantities[i] <= 0) continue;
                pendingOrders.Add(new PendingOrder
                {
                    partId = orderIds[i],
                    quantity = quantities[i],
                    remainingSeconds = Mathf.Max(0f, remaining[i])
                });
            }
            OnStockChanged?.Invoke();
        }
    }
}

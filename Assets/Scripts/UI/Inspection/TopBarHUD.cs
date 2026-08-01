using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// New clean top HUD, always visible. Shows money / reputation / level / XP and an
    /// "Améliorations" button that opens a menu listing every purchasable improvement
    /// (workbenches for now); each row opens the 3D inspection flow through
    /// InspectionController.BeginInspection. Coexists with the legacy UIManager HUD until
    /// the transition is finished.
    /// </summary>
    public class TopBarHUD : MonoBehaviour
    {
        private Canvas canvas;
        private GameObject topBar;
        private TextMeshProUGUI moneyText;
        private TextMeshProUGUI reputationText;
        private TextMeshProUGUI levelText;
        private TextMeshProUGUI xpText;
        private Button improvementsButton;
        private GameObject menuPanel;
        private readonly List<GameObject> menuRows = new List<GameObject>();
        private bool menuOpen;

        private void Start()
        {
            CreateCanvas();
            CreateTopBar();
            CreateMenu();
            HideLegacyTopHud();

            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged += OnMoneyChanged;
                MoneyManager.Instance.OnReputationChanged += OnReputationChanged;
                MoneyManager.Instance.OnLevelChanged += OnLevelChanged;
                MoneyManager.Instance.OnXPChanged += OnXPChanged;
            }

            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged += RefreshMenu;
                ProgressionManager.Instance.OnShopLevelChanged += OnShopLevelChanged;
            }

            RefreshStats();
            RefreshMenu();
        }

        private void OnDestroy()
        {
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged -= OnMoneyChanged;
                MoneyManager.Instance.OnReputationChanged -= OnReputationChanged;
                MoneyManager.Instance.OnLevelChanged -= OnLevelChanged;
                MoneyManager.Instance.OnXPChanged -= OnXPChanged;
            }

            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged -= RefreshMenu;
                ProgressionManager.Instance.OnShopLevelChanged -= OnShopLevelChanged;
            }
        }

        private void OnMoneyChanged(double money) => RefreshStats();
        private void OnReputationChanged(float reputation) => RefreshStats();
        private void OnLevelChanged(int level) => RefreshStats();
        private void OnXPChanged(int xp) => RefreshStats();
        private void OnShopLevelChanged(int levelIndex) => RefreshMenu();

        private void CreateCanvas()
        {
            // Never reuse a WorldSpace canvas (e.g. the DonutProgressIndicator's canvas):
            // parenting overlay UI into it renders the bar as a giant billboarded
            // world-space quad (0.7 wide x height-in-units tall) at the donut's position.
            var existing = FindObjectsByType<Canvas>();
            foreach (var c in existing)
            {
                if (c != null && c.renderMode != RenderMode.WorldSpace)
                {
                    canvas = c;
                    return;
                }
            }

            var go = new GameObject("TopBarCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = go.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = go.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            go.transform.SetParent(transform);
        }

        private void CreateTopBar()
        {
            topBar = new GameObject("TopBar", typeof(RectTransform), typeof(Image));
            topBar.transform.SetParent(canvas.transform, false);
            var rt = topBar.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0, 1);
            rt.anchorMax = new Vector2(1, 1);
            rt.pivot = new Vector2(0.5f, 1);
            rt.offsetMin = new Vector2(0, -60);
            rt.offsetMax = new Vector2(0, 0);

            var bg = topBar.GetComponent<Image>();
            bg.color = new Color(0.04f, 0.06f, 0.08f, 0.92f);

            moneyText = MakeLabel(topBar, "Money", new Vector2(-700, 0), new Vector2(300, 26));
            moneyText.fontSize = 16;

            reputationText = MakeLabel(topBar, "Reputation", new Vector2(-430, 0), new Vector2(220, 26));
            reputationText.fontSize = 13;
            reputationText.color = new Color(0.85f, 0.9f, 1f);

            levelText = MakeLabel(topBar, "Level", new Vector2(-170, 0), new Vector2(140, 26));
            levelText.fontSize = 13;
            levelText.color = new Color(1f, 0.85f, 0.4f);

            xpText = MakeLabel(topBar, "XP", new Vector2(10, 0), new Vector2(140, 26));
            xpText.fontSize = 13;
            xpText.color = new Color(0.6f, 1f, 0.6f);

            improvementsButton = MakeButton(topBar, "ImprovementsButton", new Vector2(760, 0), new Vector2(230, 40),
                new Color(0.15f, 0.6f, 0.8f), "AMÉLIORATIONS", ToggleMenu);
        }

        private void CreateMenu()
        {
            menuPanel = new GameObject("ImprovementsMenu", typeof(RectTransform), typeof(Image));
            menuPanel.transform.SetParent(canvas.transform, false);
            var rt = menuPanel.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(1, 1);
            rt.anchorMax = new Vector2(1, 1);
            rt.pivot = new Vector2(1, 1);
            rt.anchoredPosition = new Vector2(-40, -70);
            rt.sizeDelta = new Vector2(640, 300);

            var bg = menuPanel.GetComponent<Image>();
            bg.color = new Color(0.05f, 0.07f, 0.09f, 0.95f);

            menuPanel.SetActive(false);
        }

        private void ToggleMenu()
        {
            menuOpen = !menuOpen;
            if (menuPanel != null) menuPanel.SetActive(menuOpen);
        }

        private void RefreshMenu()
        {
            foreach (var row in menuRows)
            {
                if (row != null) Destroy(row);
            }
            menuRows.Clear();

            if (menuPanel == null) return;

            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            double money = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0;
            bool capacityReached = pm.GetWorkbenchCount() >= pm.GetMaxWorkbenches();

            var rows = new List<(InspectionTarget target, bool locked, bool canAfford)>();

            // Buying a bench is always possible while a slot is free and the room has capacity.
            // At full capacity it is physically impossible → « Bloqué ».
            var slot = pm.GetNextFreeSlot();
            if (slot != null)
            {
                var buyTarget = InspectionTarget.ForPurchase(pm, slot);
                if (buyTarget != null)
                    rows.Add((buyTarget, capacityReached, money >= buyTarget.cost));
            }

            // One row per owned bench that still has a tier above it.
            foreach (var id in pm.GetPurchasedWorkbenchIds())
            {
                if (pm.IsWorkbenchMaxLevel(id)) continue;
                var ownedSlot = pm.FindSlot(id);
                if (ownedSlot == null) continue;
                var upTarget = InspectionTarget.ForUpgrade(pm, id, ownedSlot);
                if (upTarget != null)
                    rows.Add((upTarget, false, money >= upTarget.cost));
            }

            for (int i = 0; i < rows.Count; i++)
                menuRows.Add(CreateActionRow(rows[i].target, rows[i].locked, rows[i].canAfford, i));

            var rt = menuPanel.GetComponent<RectTransform>();
            rt.sizeDelta = new Vector2(640, Mathf.Max(60, rows.Count * 48 + 12));
        }

        private GameObject CreateRowBase(string name, int index)
        {
            var row = new GameObject(name, typeof(RectTransform));
            row.transform.SetParent(menuPanel.transform, false);
            var rt = row.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 1);
            rt.anchorMax = new Vector2(0.5f, 1);
            rt.pivot = new Vector2(0.5f, 1);
            rt.anchoredPosition = new Vector2(0, -12 - index * 48);
            rt.sizeDelta = new Vector2(620, 44);
            return row;
        }

        private GameObject CreateActionRow(InspectionTarget target, bool locked, bool canAfford, int index)
        {
            var row = CreateRowBase($"Action_{target.benchId}", index);

            var nameLabel = MakeLabel(row, "Label", new Vector2(-180, 0), new Vector2(260, 30));
            nameLabel.text = target.kind == InspectionTarget.Kind.Purchase
                ? "Nouvel établi basique"
                : $"Améliorer {target.benchId} → {target.tier.name}";
            nameLabel.fontSize = 13;
            nameLabel.alignment = TextAlignmentOptions.Left;

            var priceLabel = MakeLabel(row, "Price", new Vector2(70, 0), new Vector2(90, 30));
            priceLabel.text = FormatMoney(target.cost);
            priceLabel.fontSize = 13;
            priceLabel.color = new Color(1f, 0.85f, 0.4f);
            priceLabel.alignment = TextAlignmentOptions.Left;

            if (locked)
            {
                nameLabel.color = new Color(0.62f, 0.62f, 0.66f);
                priceLabel.color = new Color(0.62f, 0.62f, 0.66f);
                MakeLockedLabel(row, "Locked", new Vector2(220, 0), new Vector2(180, 36));
                return row;
            }

            var captured = target;
            MakeButton(row, "Inspect", new Vector2(220, 0), new Vector2(180, 36),
                canAfford ? new Color(0.15f, 0.6f, 0.8f) : new Color(0.22f, 0.28f, 0.34f),
                target.kind == InspectionTarget.Kind.Purchase ? "Acheter" : "Améliorer",
                () => InspectionController.Instance?.BeginInspection(captured));
            var label = row.transform.Find("Inspect").GetComponentInChildren<TextMeshProUGUI>();
            if (label != null) label.fontSize = 11;

            return row;
        }

        private void RefreshStats()
        {
            var mm = MoneyManager.Instance;
            if (mm == null) return;
            if (moneyText != null) moneyText.text = $"{mm.Money:F0}\u20AC";
            if (reputationText != null) reputationText.text = $"Réputation : {mm.Reputation:F1}";
            if (levelText != null) levelText.text = $"Niveau : {mm.Level}";
            if (xpText != null) xpText.text = $"XP : {mm.XP}";
        }

        /// <summary>
        /// Deactivates the legacy top stats bar (HUDPanel with Money/Reputation/Level).
        /// The new TopBarHUD replaces it during the HUD transition; the rest of the
        /// legacy UI (buttons, queue panel) is left untouched.
        /// </summary>
        private void HideLegacyTopHud()
        {
            var legacy = GameObject.Find("HUDPanel");
            if (legacy != null)
                legacy.SetActive(false);
        }

        private TextMeshProUGUI MakeLabel(GameObject parent, string name, Vector2 pos, Vector2 size)
        {
            var go = new GameObject(name, typeof(RectTransform));
            go.transform.SetParent(parent.transform, false);
            var rt = go.GetComponent<RectTransform>();
            rt.anchoredPosition = pos;
            rt.sizeDelta = size;
            var tmp = go.AddComponent<TextMeshProUGUI>();
            tmp.fontSize = 14;
            tmp.color = Color.white;
            tmp.alignment = TextAlignmentOptions.Left;
            var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            if (font != null) tmp.font = font;
            return tmp;
        }

        private TextMeshProUGUI MakeLockedLabel(GameObject parent, string name, Vector2 pos, Vector2 size)
        {
            var label = MakeLabel(parent, name, pos, size);
            label.text = "Bloqué";
            label.fontSize = 12;
            label.color = new Color(0.62f, 0.62f, 0.66f);
            label.alignment = TextAlignmentOptions.Center;
            return label;
        }

        private Button MakeButton(GameObject parent, string name, Vector2 pos, Vector2 size, Color color, string label, UnityEngine.Events.UnityAction onClick)
        {
            var go = new GameObject(name, typeof(RectTransform));
            go.transform.SetParent(parent.transform, false);
            var rt = go.GetComponent<RectTransform>();
            rt.anchoredPosition = pos;
            rt.sizeDelta = size;

            var img = go.AddComponent<Image>();
            img.color = color;

            var txt = MakeLabel(go, "Label", new Vector2(0, 0), size);
            txt.text = label;
            txt.fontSize = 13;
            txt.alignment = TextAlignmentOptions.Center;
            txt.color = Color.white;

            var button = go.AddComponent<Button>();
            button.targetGraphic = img;
            button.onClick.AddListener(onClick);
            return button;
        }

        private static string FormatMoney(double v)
        {
            if (v >= 1000000) return $"{v / 1000000:F1}M\u20AC";
            if (v >= 1000) return $"{v / 1000:F1}K\u20AC";
            return $"{v:F0}\u20AC";
        }
    }
}

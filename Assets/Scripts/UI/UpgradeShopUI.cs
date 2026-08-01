using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI
{
    public class UpgradeShopUI : MonoBehaviour
    {
        private Canvas canvas;
        private GameObject panel;
        private TextMeshProUGUI moneyLabel;
        private GameObject listParent;
        private Button toggleBtn;
        private bool isOpen;

        private void Start()
        {
            CreateCanvas();
            CreateToggleButton();
            CreatePanel();
            Refresh();

            if (UpgradeManager.Instance != null)
                UpgradeManager.Instance.OnUpgradesChanged += Refresh;

            if (MoneyManager.Instance != null)
                MoneyManager.Instance.OnMoneyChanged += (m) => { if (isOpen) Refresh(); };
        }

        private void CreateCanvas()
        {
            var existing = FindObjectsByType<Canvas>();
            foreach (var c in existing)
            {
                if (c != null && c.renderMode != RenderMode.WorldSpace)
                {
                    canvas = c;
                    return;
                }
            }

            var go = new GameObject("UpgradeCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = go.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = go.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            go.transform.SetParent(transform);
        }

        private void CreateToggleButton()
        {
            toggleBtn = new GameObject("ShopToggle", typeof(RectTransform)).AddComponent<Button>();
            toggleBtn.transform.SetParent(canvas.transform, false);
            var rt = toggleBtn.GetComponent<RectTransform>();
            rt.anchoredPosition = new Vector2(-100, -480);
            rt.sizeDelta = new Vector2(160, 40);

            var img = toggleBtn.gameObject.AddComponent<Image>();
            img.color = new Color(0.2f, 0.5f, 0.8f);

            var txt = MakeLabel(toggleBtn.gameObject, "Label", new Vector2(0, 0), new Vector2(160, 40));
            txt.text = "\u25B2 UPGRADES \u25B2";
            txt.fontSize = 14;
            txt.alignment = TextAlignmentOptions.Center;
            txt.color = Color.white;

            toggleBtn.onClick.AddListener(Toggle);
        }

        private void CreatePanel()
        {
            panel = new GameObject("ShopPanel", typeof(RectTransform), typeof(Image), typeof(ScrollRect));
            panel.transform.SetParent(canvas.transform, false);
            var rt = panel.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 0.5f);
            rt.anchorMax = new Vector2(0.5f, 0.5f);
            rt.sizeDelta = new Vector2(500, 500);
            rt.anchoredPosition = Vector2.zero;

            var bg = panel.GetComponent<Image>();
            bg.color = new Color(0.08f, 0.08f, 0.1f, 0.95f);

            var sr = panel.GetComponent<ScrollRect>();

            moneyLabel = MakeLabel(panel, "MoneyLabel", new Vector2(10, -10), new Vector2(300, 30));
            moneyLabel.fontSize = 16;

            var viewport = new GameObject("Viewport", typeof(RectTransform));
            viewport.transform.SetParent(panel.transform, false);
            var vpRt = viewport.GetComponent<RectTransform>();
            vpRt.anchorMin = Vector2.zero;
            vpRt.anchorMax = Vector2.one;
            vpRt.offsetMin = new Vector2(10, 50);
            vpRt.offsetMax = new Vector2(-10, -10);

            listParent = new GameObject("UpgradeList", typeof(RectTransform));
            listParent.transform.SetParent(viewport.transform, false);
            var lRt = listParent.GetComponent<RectTransform>();
            lRt.anchorMin = Vector2.zero;
            lRt.anchorMax = Vector2.one;
            lRt.sizeDelta = new Vector2(0, 0);

            sr.content = lRt;
            sr.viewport = vpRt;
            sr.horizontal = false;
            sr.vertical = true;
            sr.movementType = ScrollRect.MovementType.Clamped;

            panel.SetActive(false);
        }

        public void Toggle()
        {
            isOpen = !isOpen;
            panel.SetActive(isOpen);
            if (isOpen) Refresh();
        }

        private void Refresh()
        {
            if (listParent == null || UpgradeManager.Instance == null) return;

            foreach (Transform child in listParent.transform)
                Destroy(child.gameObject);

            var upgrades = UpgradeManager.Instance.GetAllUpgrades();
            double money = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0;

            if (moneyLabel != null)
                moneyLabel.text = $"<b>Cash:</b> {Format(money)}";

            float y = 0;
            foreach (var up in upgrades)
            {
                var entry = CreateEntry(up, money);
                if (entry != null)
                {
                    entry.transform.SetParent(listParent.transform, false);
                    var eRt = entry.GetComponent<RectTransform>();
                    eRt.anchoredPosition = new Vector2(0, -y);
                    y += 85;
                }
            }

            var listRt = listParent.GetComponent<RectTransform>();
            listRt.sizeDelta = new Vector2(0, Mathf.Max(y, 400));
        }

        private GameObject CreateEntry(UpgradeData upgrade, double currentMoney)
        {
            var go = new GameObject($"Entry_{upgrade.id}", typeof(RectTransform));
            var rt = go.GetComponent<RectTransform>();
            rt.sizeDelta = new Vector2(0, 80);

            var bg = go.AddComponent<Image>();
            bg.color = new Color(0.15f, 0.15f, 0.17f);

            bool owned = UpgradeManager.Instance.IsUpgradePurchased(upgrade.id);
            bool canAfford = currentMoney >= upgrade.cost && !owned;

            var nameText = MakeLabel(go, "Name", new Vector2(10, 45), new Vector2(280, 25));
            nameText.text = $"<b>{upgrade.upgradeName}</b>{(owned ? " <color=#4ADE80>OWNED</color>" : "")}";
            nameText.fontSize = 13;
            nameText.alignment = TextAlignmentOptions.Left;

            var descText = MakeLabel(go, "Desc", new Vector2(10, 10), new Vector2(280, 35));
            descText.text = upgrade.description;
            descText.fontSize = 10;
            descText.color = new Color(0.7f, 0.7f, 0.7f);
            descText.alignment = TextAlignmentOptions.Left;

            var bonusLabel = MakeLabel(go, "Bonus", new Vector2(300, 45), new Vector2(100, 25));
            string bonusStr = "";
            if (upgrade.speedMultiplierBonus > 0)
                bonusStr += $"<color=#60A5FA>+{upgrade.speedMultiplierBonus * 100:F0}% Spd</color> ";
            if (upgrade.qualityBonus > 0)
                bonusStr += $"<color=#FBBF24>+{upgrade.qualityBonus * 100:F0}% Qual</color>";
            if (upgrade.unlocksCategory)
                bonusStr = $"<color=#A78BFA>Unlocks {upgrade.categoryToUnlock}</color>";
            bonusLabel.text = bonusStr;
            bonusLabel.fontSize = 10;
            bonusLabel.alignment = TextAlignmentOptions.Left;

            var costLabel = MakeLabel(go, "Cost", new Vector2(300, 15), new Vector2(60, 25));
            costLabel.text = Format(upgrade.cost);
            costLabel.fontSize = 12;
            costLabel.color = canAfford ? Color.white : new Color(1f, 0.3f, 0.3f);
            costLabel.alignment = TextAlignmentOptions.Left;

            var btnGo = new GameObject("BuyBtn", typeof(RectTransform));
            btnGo.transform.SetParent(go.transform, false);
            var btnRt = btnGo.GetComponent<RectTransform>();
            btnRt.anchorMin = new Vector2(1, 0);
            btnRt.anchorMax = new Vector2(1, 1);
            btnRt.offsetMin = new Vector2(-90, 10);
            btnRt.offsetMax = new Vector2(-10, -10);
            var btnImg = btnGo.AddComponent<Image>();
            btnImg.color = owned ? new Color(0.2f, 0.5f, 0.2f) : (canAfford ? new Color(0.2f, 0.6f, 0.9f) : new Color(0.3f, 0.3f, 0.3f));
            var btn = btnGo.AddComponent<Button>();
            btn.interactable = canAfford;
            var btnText = MakeLabel(btnGo, "Label", new Vector2(0, 0), new Vector2(80, 60));
            btnText.text = owned ? "OWNED" : (canAfford ? "BUY" : "LOCKED");
            btnText.fontSize = 11;
            btnText.alignment = TextAlignmentOptions.Center;
            btnText.color = Color.white;

            string capturedId = upgrade.id;
            btn.onClick.AddListener(() =>
            {
                var up = UpgradeManager.Instance.GetAllUpgrades().Find(u => u.id == capturedId);
                if (up != null && UpgradeManager.Instance.BuyUpgrade(up))
                {
                    ShowPurchaseEffect();
                    Refresh();
                }
            });

            return go;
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
            var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            if (font != null) tmp.font = font;
            return tmp;
        }

        private void ShowPurchaseEffect()
        {
            var fx = FindAnyObjectByType<WorkshopEffects>();
            if (fx != null)
            {
                var bench = FindAnyObjectByType<Buildings.Building>();
                if (bench != null)
                    fx.ShowStars(bench.transform.position + new Vector3(0, 1, 0));
            }
        }

        private static string Format(double v)
        {
            if (v >= 1000) return $"{v / 1000:F1}K\u20AC";
            return $"{v:F0}\u20AC";
        }
    }
}

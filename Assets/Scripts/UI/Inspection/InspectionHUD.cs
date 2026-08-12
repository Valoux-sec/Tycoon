using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// Fixed bottom HUD shown while inspecting an improvement: name, description,
    /// benefits, price, a Buy button and a Close button. Built procedurally on the shared
    /// canvas, in the same style as the other procedural HUDs.
    /// </summary>
    public class InspectionHUD : MonoBehaviour
    {
        private Canvas canvas;
        private GameObject panel;
        private TextMeshProUGUI titleText;
        private TextMeshProUGUI descText;
        private TextMeshProUGUI benefitsText;
        private TextMeshProUGUI priceText;
        private TextMeshProUGUI feedbackText;
        private Button buyButton;
        private Button closeButton;
        private InspectionTarget currentTarget;
        private float feedbackUntil;

        private RectTransform panelRt;
        private RectTransform titleRt;
        private RectTransform descRt;
        private RectTransform priceRt;
        private RectTransform benefitsRt;
        private RectTransform feedbackRt;
        private RectTransform buyRt;
        private RectTransform closeRt;
        private Vector2Int lastScreenSize;
        private Rect lastSafeArea;
        private float lastScaleFactor;
        private bool layoutInitialized;

        private void Start()
        {
            CreateCanvas();
            CreatePanel();
            Hide();

            if (MoneyManager.Instance != null)
                MoneyManager.Instance.OnMoneyChanged += OnMoneyChanged;
        }

        private void OnDestroy()
        {
            if (MoneyManager.Instance != null)
                MoneyManager.Instance.OnMoneyChanged -= OnMoneyChanged;
        }

        private void OnMoneyChanged(double amount)
        {
            if (panel != null && panel.activeSelf) RefreshBuyButton();
        }

        private void Update()
        {
            ApplyResponsiveLayout();
            if (panel == null || !panel.activeSelf) return;
            RefreshBuyButton();
            if (feedbackUntil > 0f && Time.time > feedbackUntil)
            {
                feedbackUntil = 0f;
                if (feedbackText != null) feedbackText.text = "";
            }
        }

        private void ApplyResponsiveLayout()
        {
            if (canvas == null) return;

            var scaler = canvas.GetComponent<CanvasScaler>();
            if (scaler != null)
            {
                scaler.referenceResolution = (Screen.width < Screen.height) ? new Vector2(1080, 1920) : new Vector2(1920, 1080);
                scaler.matchWidthOrHeight = 0f;
            }

            float scale = canvas.scaleFactor;
            if (scale <= 0f || panelRt == null) return;
            var size = new Vector2Int(Screen.width, Screen.height);
            Rect safe = Screen.safeArea;
            if (layoutInitialized && size == lastScreenSize && safe.Equals(lastSafeArea) && scale == lastScaleFactor) return;
            lastScreenSize = size;
            lastSafeArea = safe;
            lastScaleFactor = scale;

            float bottomInset = Mathf.Max(0f, Screen.safeArea.yMin) / scale;
            float leftInset = Mathf.Max(0f, Screen.safeArea.xMin) / scale;
            float rightInset = Mathf.Max(0f, (Screen.width - Screen.safeArea.xMax)) / scale;
            float canvasW = canvas.GetComponent<RectTransform>().rect.width;
            float mw = Mathf.Min(880f, Mathf.Max(200f, canvasW - 80f - leftInset - rightInset));

            panelRt.anchoredPosition = new Vector2((leftInset - rightInset) * 0.5f, 24 + bottomInset);
            panelRt.sizeDelta = new Vector2(mw, 320);

            if (titleRt != null) titleRt.sizeDelta = new Vector2(Mathf.Max(200f, mw - 260f), 36);
            if (descRt != null) descRt.sizeDelta = new Vector2(Mathf.Max(200f, mw - 40f), 38);
            if (priceRt != null) priceRt.sizeDelta = new Vector2(Mathf.Max(160f, mw * 0.45f), 30);
            if (benefitsRt != null) benefitsRt.sizeDelta = new Vector2(Mathf.Max(160f, mw * 0.45f), 30);
            if (feedbackRt != null) feedbackRt.sizeDelta = new Vector2(Mathf.Max(200f, mw - 40f), 24);
            if (buyRt != null) buyRt.sizeDelta = new Vector2(Mathf.Max(200f, mw - 40f), 62);

            layoutInitialized = true;
        }

        private void CreateCanvas()
        {
            var existing = FindObjectsByType<Canvas>();
            foreach (var c in existing)
            {
                if (c != null && c.isActiveAndEnabled && c.renderMode != RenderMode.WorldSpace
                    && c.transform.lossyScale.sqrMagnitude > 0.0001f)
                {
                    canvas = c;
                    return;
                }
            }

            var go = new GameObject("InspectionCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = go.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = go.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = (Screen.width < Screen.height) ? new Vector2(1080, 1920) : new Vector2(1920, 1080);
            scaler.matchWidthOrHeight = 0f;
            go.transform.SetParent(transform);
        }

        private void CreatePanel()
        {
            panel = new GameObject("InspectionPanel", typeof(RectTransform), typeof(Image));
            panel.transform.SetParent(canvas.transform, false);
            panelRt = panel.GetComponent<RectTransform>();
            panelRt.anchorMin = new Vector2(0.5f, 0);
            panelRt.anchorMax = new Vector2(0.5f, 0);
            panelRt.pivot = new Vector2(0.5f, 0);
            panelRt.anchoredPosition = new Vector2(0, 24);
            panelRt.sizeDelta = new Vector2(880, 320);

            var bg = panel.GetComponent<Image>();
            bg.color = new Color(0.05f, 0.07f, 0.09f, 0.97f);

            titleText = MakeLabel(panel, "Title", new Vector2(20, 134), new Vector2(620, 36));
            titleText.fontSize = 22;
            titleText.alignment = TextAlignmentOptions.Left;
            titleRt = titleText.rectTransform;
            AnchorLeft(titleRt);

            descText = MakeLabel(panel, "Desc", new Vector2(20, 92), new Vector2(840, 38));
            descText.fontSize = 14;
            descText.color = new Color(0.75f, 0.75f, 0.75f);
            descText.alignment = TextAlignmentOptions.Left;
            descRt = descText.rectTransform;
            AnchorLeft(descRt);

            priceText = MakeLabel(panel, "Price", new Vector2(20, 56), new Vector2(396, 30));
            priceText.fontSize = 18;
            priceText.alignment = TextAlignmentOptions.Left;
            priceRt = priceText.rectTransform;
            AnchorLeft(priceRt);

            benefitsText = MakeLabel(panel, "Benefits", new Vector2(-20, 56), new Vector2(396, 30));
            benefitsText.fontSize = 15;
            benefitsText.color = new Color(0.45f, 0.95f, 0.6f);
            benefitsText.alignment = TextAlignmentOptions.Right;
            benefitsRt = benefitsText.rectTransform;
            AnchorRight(benefitsRt);

            feedbackText = MakeLabel(panel, "Feedback", new Vector2(20, 16), new Vector2(840, 24));
            feedbackText.fontSize = 13;
            feedbackText.color = new Color(1f, 0.45f, 0.4f);
            feedbackText.alignment = TextAlignmentOptions.Left;
            feedbackRt = feedbackText.rectTransform;
            AnchorLeft(feedbackRt);

            closeButton = MakeButton(panel, "CloseButton", new Vector2(-20, 134), new Vector2(160, 36),
                new Color(0.45f, 0.45f, 0.5f), "FERMER", OnCloseClicked);
            closeRt = closeButton.GetComponent<RectTransform>();
            AnchorRight(closeRt);

            buyButton = MakeButton(panel, "BuyButton", new Vector2(0, -90), new Vector2(840, 62),
                new Color(0.15f, 0.65f, 0.3f), "ACHETER", OnBuyClicked);
            buyRt = buyButton.GetComponent<RectTransform>();
            var buyLabel = buyButton.GetComponentInChildren<TextMeshProUGUI>();
            if (buyLabel != null) buyLabel.fontSize = 20;
        }

        private void OnBuyClicked()
        {
            InspectionController.Instance?.TryPurchase();
        }

        private void OnCloseClicked()
        {
            InspectionController.Instance?.CloseInspection();
        }

        public void Show(InspectionTarget target)
        {
            currentTarget = target;
            if (feedbackText != null) feedbackText.text = "";
            if (titleText != null) titleText.text = target.title;
            if (descText != null) descText.text = target.description;

            var benefits = new List<string>();
            if (target.tier != null)
            {
                if (target.tier.speedMultiplier > 1.001f)
                    benefits.Add($"Vitesse +{(target.tier.speedMultiplier - 1f) * 100f:F0}%");
                if (target.tier.qualityMultiplier > 1.001f)
                    benefits.Add($"Qualité +{(target.tier.qualityMultiplier - 1f) * 100f:F0}%");
            }
            if (benefitsText != null)
                benefitsText.text = benefits.Count > 0 ? $"Bénéfices : {string.Join("  ·  ", benefits)}" : "Bénéfices : —";

            if (priceText != null) priceText.text = $"Prix : {FormatReal(target.cost)}";

            RefreshBuyButton();
            if (panel != null) panel.SetActive(true);
        }

        public void Hide()
        {
            currentTarget = null;
            if (panel != null) panel.SetActive(false);
        }

        public void ShowFeedback(string message)
        {
            if (feedbackText != null) feedbackText.text = message;
            feedbackUntil = Time.time + 2f;
        }

        private void RefreshBuyButton()
        {
            if (buyButton == null || currentTarget == null) return;
            var pm = ProgressionManager.Instance;
            bool canBuy = pm != null && (currentTarget.kind == InspectionTarget.Kind.Purchase
                ? pm.CanPurchaseWorkbench()
                : pm.CanUpgradeWorkbench(currentTarget.benchId));
            buyButton.interactable = canBuy;

            var label = buyButton.GetComponentInChildren<TextMeshProUGUI>();
            if (label != null)
            {
                bool tooExpensive = MoneyManager.Instance != null
                    && MoneyManager.Instance.Money < currentTarget.cost;
                label.text = canBuy ? currentTarget.actionLabel : (tooExpensive ? "FONDS INSUFFISANTS" : "INDISPONIBLE");
            }
        }

        private static void AnchorLeft(RectTransform rt)
        {
            rt.anchorMin = new Vector2(0, 0.5f);
            rt.anchorMax = new Vector2(0, 0.5f);
            rt.pivot = new Vector2(0, 0.5f);
        }

        private static void AnchorRight(RectTransform rt)
        {
            rt.anchorMin = new Vector2(1, 0.5f);
            rt.anchorMax = new Vector2(1, 0.5f);
            rt.pivot = new Vector2(1, 0.5f);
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
            txt.fontSize = 14;
            txt.alignment = TextAlignmentOptions.Center;
            txt.color = Color.white;

            var button = go.AddComponent<Button>();
            button.targetGraphic = img;
            button.onClick.AddListener(onClick);
            return button;
        }

        private static string FormatReal(double v)
        {
            return string.Format(System.Globalization.CultureInfo.GetCultureInfo("fr-FR"), "{0:N0}", v);
        }
    }
}

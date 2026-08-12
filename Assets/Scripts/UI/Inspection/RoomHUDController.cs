using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    public sealed class RoomHUDController : MonoBehaviour
    {
        public static RoomHUDController Instance { get; private set; }

        private Canvas canvas;
        private GameObject panel;
        private TextMeshProUGUI titleText;
        private TextMeshProUGUI themeText;
        private TextMeshProUGUI statusText;
        private TextMeshProUGUI progressText;
        private TextMeshProUGUI conditionsText;
        private TextMeshProUGUI nextHeaderText;
        private TextMeshProUGUI itemText;
        private TextMeshProUGUI priceText;
        private TextMeshProUGUI effectText;
        private TextMeshProUGUI feedbackText;
        private Button actionButton;
        private TextMeshProUGUI actionLabel;
        private string currentRoomId;
        private float feedbackUntil;

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }
            Instance = this;
        }

        private void Start()
        {
            CreateCanvas();
            CreatePanel();
            Hide();
            Subscribe();
        }

        private void OnDestroy()
        {
            Unsubscribe();
            if (Instance == this) Instance = null;
        }

        private void Subscribe()
        {
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged += RefreshVisibleRoom;
                ProgressionManager.Instance.OnRoomsChanged += RefreshVisibleRoom;
            }
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged += OnMoneyChanged;
                MoneyManager.Instance.OnReputationChanged += OnReputationChanged;
            }
        }

        private void Unsubscribe()
        {
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnProgressionChanged -= RefreshVisibleRoom;
                ProgressionManager.Instance.OnRoomsChanged -= RefreshVisibleRoom;
            }
            if (MoneyManager.Instance != null)
            {
                MoneyManager.Instance.OnMoneyChanged -= OnMoneyChanged;
                MoneyManager.Instance.OnReputationChanged -= OnReputationChanged;
            }
        }

        private void OnMoneyChanged(double value)
        {
            RefreshVisibleRoom();
        }

        private void OnReputationChanged(float value)
        {
            RefreshVisibleRoom();
        }

        private void Update()
        {
            if (feedbackUntil > 0f && Time.time > feedbackUntil)
            {
                feedbackUntil = 0f;
                if (feedbackText != null) feedbackText.text = string.Empty;
            }
        }

        public void ShowRoom(string roomId)
        {
            var room = ProgressionManager.Instance?.GetRoomDefinition(roomId);
            if (room == null) return;
            currentRoomId = roomId;
            RefreshRoom(room);
            if (panel != null) panel.SetActive(true);
        }

        public void Hide()
        {
            currentRoomId = null;
            if (panel != null) panel.SetActive(false);
        }

        private void RefreshVisibleRoom()
        {
            if (panel == null || !panel.activeSelf || string.IsNullOrEmpty(currentRoomId)) return;
            var room = ProgressionManager.Instance?.GetRoomDefinition(currentRoomId);
            if (room != null) RefreshRoom(room);
        }

        private void RefreshRoom(RoomDefinition room)
        {
            var pm = ProgressionManager.Instance;
            if (pm == null) return;

            titleText.text = room.displayName;
            themeText.text = string.IsNullOrEmpty(room.theme) ? string.Empty : room.theme.ToUpperInvariant();
            feedbackText.text = string.Empty;

            bool unlocked = pm.IsRoomUnlocked(room.id);
            if (!unlocked)
            {
                statusText.text = "🔒 PIÈCE VERROUILLÉE";
                progressText.text = "Cette pièce sera construite à sa taille réelle après son déblocage.";
                nextHeaderText.text = "CONDITIONS DE DÉBLOCAGE";
                conditionsText.text = BuildConditionsText(pm, room);
                itemText.text = room.description ?? string.Empty;
                double currentMoney = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0d;
                double missingMoney = Mathf.Max(0f, (float)(room.unlockCost - currentMoney));
                priceText.text = $"Coût : {FormatReal(room.unlockCost)} · Argent : {FormatReal(currentMoney)}"
                    + (missingMoney > 0d ? $"\nIl manque : {FormatReal(missingMoney)}" : string.Empty);
                effectText.text = "La pièce apparaîtra ensuite comme un espace vide à construire.";
                actionLabel.text = pm.CanUnlockRoom(room.id) ? "DÉBLOQUER" : "VERROUILLÉ";
                actionButton.interactable = pm.CanUnlockRoom(room.id);
                return;
            }

            int progress = pm.GetRoomProgress(room.id);
            int maximum = pm.GetRoomMaxProgress(room.id);
            progressText.text = $"Progression : {BuildProgressBar(progress, maximum)}  {progress} / {maximum}";
            conditionsText.text = string.Empty;
            var item = pm.GetNextRoomBuildItem(room.id);
            if (item == null)
            {
                statusText.text = "✓ PIÈCE TERMINÉE";
                nextHeaderText.text = "TOUS LES ÉQUIPEMENTS SONT INSTALLÉS";
                itemText.text = room.description ?? string.Empty;
                priceText.text = string.Empty;
                effectText.text = "Cette pièce est entièrement construite.";
                actionLabel.text = "TERMINÉ";
                actionButton.interactable = false;
                return;
            }

            statusText.text = "PIÈCE DÉBLOQUÉE";
            nextHeaderText.text = "PROCHAIN ACHAT";
            itemText.text = item.displayName + (string.IsNullOrEmpty(item.description) ? string.Empty : $"\n{item.description}");
            double availableMoney = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0d;
            double missingItemMoney = Mathf.Max(0f, (float)(item.cost - availableMoney));
            priceText.text = $"Prix : {FormatReal(item.cost)} · Argent : {FormatReal(availableMoney)}"
                + (missingItemMoney > 0d ? $"\nIl manque : {FormatReal(missingItemMoney)}" : string.Empty);
            effectText.text = string.IsNullOrEmpty(item.effect) ? string.Empty : $"Effet : {item.effect}";
            bool canBuy = pm.CanPurchaseRoomBuildItem(room.id);
            actionLabel.text = canBuy ? "ACHETER" : "FONDS INSUFFISANTS";
            actionButton.interactable = canBuy;
        }

        private string BuildConditionsText(ProgressionManager pm, RoomDefinition room)
        {
            var issues = pm.GetRoomUnlockIssues(room.id);
            var lines = new List<string>
            {
                pm.CurrentShopLevelIndex >= room.unlockShopLevel
                    ? "✓ Niveau boutique requis"
                    : $"✕ Niveau boutique {room.unlockShopLevel} requis",
                MoneyManager.Instance == null || MoneyManager.Instance.Reputation >= room.reputationRequired
                    ? "✓ Réputation requise"
                    : $"✕ Réputation {room.reputationRequired} requise"
            };
            if (!string.IsNullOrEmpty(room.requiredRoomId))
            {
                var requiredRoom = pm.GetRoomDefinition(room.requiredRoomId);
                bool dependencyMet = pm.IsRoomUnlocked(room.requiredRoomId)
                    && pm.GetRoomProgress(room.requiredRoomId) >= room.requiredRoomLevel;
                lines.Add(dependencyMet
                    ? "✓ Prérequis de pièce remplis"
                    : $"✕ Développer {requiredRoom?.displayName ?? room.requiredRoomId} (niveau {room.requiredRoomLevel})");
            }
            if (issues.Count > 0)
                lines.Add($"Manque : {string.Join(" · ", issues)}");
            return string.Join("\n", lines);
        }

        private void OnActionClicked()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null || string.IsNullOrEmpty(currentRoomId)) return;
            bool success = pm.IsRoomUnlocked(currentRoomId)
                ? pm.PurchaseRoomBuildItem(currentRoomId)
                : pm.UnlockRoom(currentRoomId);
            if (!success)
            {
                feedbackText.text = "Vérifie les conditions et ton argent disponible.";
                feedbackUntil = Time.time + 2f;
                RefreshVisibleRoom();
                return;
            }
            feedbackText.text = "✓ INSTALLATION EFFECTUÉE";
            feedbackUntil = Time.time + 1.5f;
            RefreshVisibleRoom();
        }

        private void CreateCanvas()
        {
            foreach (var candidate in FindObjectsByType<Canvas>())
            {
                if (candidate != null && candidate.renderMode != RenderMode.WorldSpace)
                {
                    canvas = candidate;
                    return;
                }
            }
            var canvasObject = new GameObject("RoomCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = canvasObject.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1080f, 1920f);
            scaler.matchWidthOrHeight = 0.5f;
        }

        private void CreatePanel()
        {
            panel = new GameObject("RoomHUD", typeof(RectTransform), typeof(Image));
            panel.transform.SetParent(canvas.transform, false);
            var panelRect = panel.GetComponent<RectTransform>();
            panelRect.anchorMin = new Vector2(0.5f, 0.5f);
            panelRect.anchorMax = new Vector2(0.5f, 0.5f);
            panelRect.pivot = new Vector2(0.5f, 0.5f);
            panelRect.sizeDelta = new Vector2(720f, 640f);
            panelRect.anchoredPosition = Vector2.zero;
            panel.GetComponent<Image>().color = new Color(0.035f, 0.055f, 0.08f, 0.98f);

            titleText = MakeLabel("Title", new Vector2(30f, 270f), new Vector2(560f, 42f), 28f, TextAlignmentOptions.Left);
            themeText = MakeLabel("Theme", new Vector2(30f, 232f), new Vector2(560f, 26f), 13f, TextAlignmentOptions.Left);
            themeText.color = new Color(0.35f, 0.72f, 0.9f);
            statusText = MakeLabel("Status", new Vector2(30f, 190f), new Vector2(660f, 32f), 19f, TextAlignmentOptions.Left);
            statusText.color = new Color(0.4f, 0.95f, 0.65f);
            progressText = MakeLabel("Progress", new Vector2(30f, 148f), new Vector2(660f, 32f), 15f, TextAlignmentOptions.Left);
            conditionsText = MakeLabel("Conditions", new Vector2(30f, 52f), new Vector2(660f, 94f), 13f, TextAlignmentOptions.Left);
            nextHeaderText = MakeLabel("NextHeader", new Vector2(30f, 100f), new Vector2(660f, 26f), 13f, TextAlignmentOptions.Left);
            nextHeaderText.color = new Color(0.65f, 0.72f, 0.78f);
            itemText = MakeLabel("Item", new Vector2(30f, -8f), new Vector2(660f, 60f), 18f, TextAlignmentOptions.Left);
            priceText = MakeLabel("Price", new Vector2(30f, -82f), new Vector2(300f, 30f), 17f, TextAlignmentOptions.Left);
            effectText = MakeLabel("Effect", new Vector2(340f, -82f), new Vector2(340f, 30f), 13f, TextAlignmentOptions.Right);
            effectText.color = new Color(0.45f, 0.95f, 0.65f);
            feedbackText = MakeLabel("Feedback", new Vector2(30f, -130f), new Vector2(420f, 28f), 13f, TextAlignmentOptions.Left);
            feedbackText.color = new Color(1f, 0.75f, 0.35f);

            actionButton = MakeButton("Action", new Vector2(30f, -216f), new Vector2(500f, 58f), new Color(0.12f, 0.6f, 0.35f), OnActionClicked);
            actionLabel = actionButton.GetComponentInChildren<TextMeshProUGUI>();
            actionLabel.fontSize = 18f;
            MakeButton("Close", new Vector2(550f, 270f), new Vector2(140f, 40f), new Color(0.25f, 0.3f, 0.36f), OnCloseClicked).GetComponentInChildren<TextMeshProUGUI>().text = "FERMER";
        }

        private void OnCloseClicked()
        {
            Hide();
        }

        private TextMeshProUGUI MakeLabel(string name, Vector2 position, Vector2 size, float fontSize, TextAlignmentOptions alignment)
        {
            var go = new GameObject(name, typeof(RectTransform));
            go.transform.SetParent(panel.transform, false);
            var rect = go.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0.5f, 0.5f);
            rect.anchorMax = new Vector2(0.5f, 0.5f);
            rect.pivot = new Vector2(0.5f, 0.5f);
            rect.anchoredPosition = position;
            rect.sizeDelta = size;
            var label = go.AddComponent<TextMeshProUGUI>();
            label.fontSize = fontSize;
            label.alignment = alignment;
            label.color = Color.white;
            label.enableWordWrapping = true;
            return label;
        }

        private Button MakeButton(string name, Vector2 position, Vector2 size, Color color, UnityEngine.Events.UnityAction callback)
        {
            var go = new GameObject(name, typeof(RectTransform), typeof(Image), typeof(Button));
            go.transform.SetParent(panel.transform, false);
            var rect = go.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0.5f, 0.5f);
            rect.anchorMax = new Vector2(0.5f, 0.5f);
            rect.pivot = new Vector2(0.5f, 0.5f);
            rect.anchoredPosition = position;
            rect.sizeDelta = size;
            var image = go.GetComponent<Image>();
            image.color = color;
            var button = go.GetComponent<Button>();
            button.targetGraphic = image;
            button.onClick.AddListener(callback);
            var label = MakeLabel("Label", Vector2.zero, size, 14f, TextAlignmentOptions.Center);
            label.transform.SetParent(go.transform, false);
            label.rectTransform.anchoredPosition = Vector2.zero;
            label.rectTransform.sizeDelta = size;
            return button;
        }

        private static string BuildProgressBar(int value, int maximum)
        {
            if (maximum <= 0) return "░░░░░░░░░░";
            int filled = Mathf.Clamp(Mathf.RoundToInt(value / (float)maximum * 10f), 0, 10);
            return new string('█', filled) + new string('░', 10 - filled);
        }

        private static string FormatReal(double value)
        {
            return string.Format(System.Globalization.CultureInfo.GetCultureInfo("fr-FR"), "{0:N0} €", value);
        }
    }
}

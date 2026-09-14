using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    public sealed class RoomHUDController : MonoBehaviour
    {
        public static RoomHUDController Instance { get; private set; }

        private Canvas canvas;
        private GameObject panel;
        private RectTransform panelRect;
        private CanvasScaler cachedCanvasScaler;
        private Vector2Int lastScreenSize;
        private Rect lastSafeArea;
        private float lastScaleFactor;
        private bool layoutInitialized;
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
        private ScrollRect improvementsScroll;
        private RectTransform improvementsContent;
        private readonly List<GameObject> improvementRows = new List<GameObject>();
        private string currentRoomId;
        private string selectedItemId;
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
            ApplyResponsiveLayout();
            if (feedbackUntil > 0f && Time.time > feedbackUntil)
            {
                feedbackUntil = 0f;
                if (feedbackText != null) feedbackText.text = string.Empty;
            }
        }

        public bool IsVisible => panel != null && panel.activeSelf;

        public bool IsPointerOverHud(Vector2 screenPosition)
        {
            if (!IsVisible || panelRect == null) return false;
            Camera eventCamera = canvas != null && canvas.renderMode != RenderMode.ScreenSpaceOverlay
                ? canvas.worldCamera
                : null;
            return RectTransformUtility.RectangleContainsScreenPoint(panelRect, screenPosition, eventCamera);
        }

        public void ShowRoom(string roomId)
        {
            var room = ProgressionManager.Instance?.GetRoomDefinition(roomId);
            if (room == null) return;
            currentRoomId = roomId;
            selectedItemId = null;
            RefreshRoom(room);
            if (panel != null) panel.SetActive(true);

            var focus = RoomModuleController.Instance?.GetRoomCameraFocus(roomId);
            var sceneCamera = SceneCamera.Main;
            var cameraController = sceneCamera != null ? sceneCamera.GetComponent<CameraController>() : null;
            if (focus != null && cameraController != null && sceneCamera.orthographic)
                cameraController.FocusOn(focus.position, sceneCamera.orthographicSize);
        }

        public void Hide()
        {
            currentRoomId = null;
            selectedItemId = null;
            ClearImprovementRows();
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
            bool unlocked = pm.IsRoomUnlocked(room.id);
            if (!unlocked)
            {
                ClearImprovementRows();
                improvementsScroll.gameObject.SetActive(false);
                statusText.text = "PIÈCE VERROUILLÉE";
                progressText.text = "Cette pièce sera construite à sa taille réelle après son déblocage.";
                nextHeaderText.text = "CONDITIONS DE DÉBLOCAGE";
                conditionsText.text = BuildConditionsText(pm, room);
                itemText.text = room.description ?? string.Empty;
                double currentMoney = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0d;
                double missingMoney = Math.Max(0d, room.unlockCost - currentMoney);
                priceText.text = $"Coût : {FormatReal(room.unlockCost)} - Argent : {FormatReal(currentMoney)}"
                    + (missingMoney > 0d ? $"\nIl manque : {FormatReal(missingMoney)}" : string.Empty);
                effectText.text = room.isExteriorModule
                    ? "La zone extérieure sera aménagée immédiatement après son déblocage."
                    : "La pièce apparaîtra ensuite comme un espace vide à construire.";
                actionLabel.text = pm.CanUnlockRoom(room.id) ? "DÉBLOQUER" : "VERROUILLÉ";
                actionButton.interactable = pm.CanUnlockRoom(room.id);
                return;
            }

            int progress = pm.GetRoomProgress(room.id);
            int maximum = pm.GetRoomMaxProgress(room.id);
            progressText.text = room.isExteriorModule
                ? "Zone extérieure active"
                : $"Progression : {BuildProgressBar(progress, maximum)}  {progress} / {maximum}";
            statusText.text = "PIÈCE SÉLECTIONNÉE";
            conditionsText.text = string.Empty;
            improvementsScroll.gameObject.SetActive(true);

            EnsureSelectedItem(pm, room);
            BuildImprovementRows(pm, room);
            RefreshSelectedImprovement(pm, room);
        }

        private void EnsureSelectedItem(ProgressionManager pm, RoomDefinition room)
        {
            if (room?.constructionItems == null)
            {
                selectedItemId = null;
                return;
            }

            if (!string.IsNullOrEmpty(selectedItemId))
            {
                var selected = room.constructionItems.Find(item => item != null && item.id == selectedItemId);
                if (selected != null && !pm.IsRoomBuildItemPurchased(room.id, selected.id)) return;
            }

            selectedItemId = pm.GetNextRoomBuildItem(room.id)?.id;
        }

        private void BuildImprovementRows(ProgressionManager pm, RoomDefinition room)
        {
            ClearImprovementRows();
            if (improvementsContent == null || room.constructionItems == null) return;

            float rowHeight = 46f;
            improvementsContent.sizeDelta = new Vector2(0f, Mathf.Max(1f, room.constructionItems.Count * rowHeight));
            var next = pm.GetNextRoomBuildItem(room.id);

            int index = 0;
            foreach (var item in room.constructionItems)
            {
                if (item == null || string.IsNullOrEmpty(item.id)) continue;
                bool purchased = pm.IsRoomBuildItemPurchased(room.id, item.id);
                bool available = next != null && next.id == item.id;
                CreateImprovementRow(item, purchased, available, index, selectedItemId == item.id);
                index++;
            }
        }

        private void CreateImprovementRow(RoomBuildItemDef item, bool purchased, bool available, int index, bool selected)
        {
            var row = new GameObject($"Improvement_{item.id}", typeof(RectTransform), typeof(Image), typeof(Button));
            row.transform.SetParent(improvementsContent, false);
            var rowRect = row.GetComponent<RectTransform>();
            rowRect.anchorMin = new Vector2(0f, 1f);
            rowRect.anchorMax = new Vector2(1f, 1f);
            rowRect.pivot = new Vector2(0.5f, 1f);
            rowRect.anchoredPosition = new Vector2(0f, -index * 46f);
            rowRect.sizeDelta = new Vector2(0f, 40f);

            var image = row.GetComponent<Image>();
            image.color = selected
                ? new Color(0.12f, 0.52f, 0.72f, 0.98f)
                : purchased
                    ? new Color(0.12f, 0.25f, 0.22f, 0.98f)
                    : available
                        ? new Color(0.1f, 0.38f, 0.25f, 0.98f)
                        : new Color(0.13f, 0.17f, 0.21f, 0.98f);

            var button = row.GetComponent<Button>();
            button.targetGraphic = image;
            button.interactable = !purchased;
            string itemId = item.id;
            button.onClick.AddListener(() => SelectImprovement(itemId));

            var nameLabel = MakeRowLabel(row, "Name", new Vector2(14f, 0f), new Vector2(300f, 34f), TextAlignmentOptions.Left);
            nameLabel.text = item.displayName;
            nameLabel.fontSize = 14f;
            nameLabel.overflowMode = TextOverflowModes.Ellipsis;

            var priceLabel = MakeRowLabel(row, "Price", new Vector2(330f, 0f), new Vector2(110f, 34f), TextAlignmentOptions.Right);
            priceLabel.text = FormatReal(item.cost);
            priceLabel.fontSize = 12f;
            priceLabel.color = new Color(1f, 0.82f, 0.42f);

            var stateLabel = MakeRowLabel(row, "State", new Vector2(450f, 0f), new Vector2(240f, 34f), TextAlignmentOptions.Right);
            stateLabel.text = purchased ? "CONSTRUIT" : available ? "DISPONIBLE" : "INDISPONIBLE";
            stateLabel.fontSize = 11f;
            stateLabel.color = purchased
                ? new Color(0.45f, 0.95f, 0.65f)
                : available
                    ? new Color(0.55f, 1f, 0.68f)
                    : new Color(0.62f, 0.68f, 0.74f);

            improvementRows.Add(row);
        }

        private void SelectImprovement(string itemId)
        {
            if (string.IsNullOrEmpty(currentRoomId)) return;
            selectedItemId = itemId;
            RefreshVisibleRoom();
        }

        private void RefreshSelectedImprovement(ProgressionManager pm, RoomDefinition room)
        {
            var item = room.constructionItems != null
                ? room.constructionItems.Find(candidate => candidate != null && candidate.id == selectedItemId)
                : null;
            if (item == null)
            {
                statusText.text = "PIÈCE TERMINÉE";
                nextHeaderText.text = "TOUTES LES AMÉLIORATIONS SONT CONSTRUITES";
                itemText.text = room.description ?? string.Empty;
                priceText.text = string.Empty;
                effectText.text = room.isExteriorModule
                    ? "Cette zone extérieure est active."
                    : "Cette pièce est entièrement construite.";
                conditionsText.text = string.Empty;
                actionLabel.text = "TERMINÉ";
                actionButton.interactable = false;
                return;
            }

            var next = pm.GetNextRoomBuildItem(room.id);
            bool available = next != null && next.id == item.id;
            double availableMoney = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0d;
            double missingMoney = Mathf.Max(0f, (float)(item.cost - availableMoney));

            nextHeaderText.text = available ? "AMÉLIORATION SÉLECTIONNÉE" : "AMÉLIORATION INDISPONIBLE";
            itemText.text = item.displayName + (string.IsNullOrEmpty(item.description) ? string.Empty : $"\n{item.description}");
            priceText.text = $"Prix : {FormatReal(item.cost)} - Argent : {FormatReal(availableMoney)}"
                + (missingMoney > 0d ? $"\nIl manque : {FormatReal(missingMoney)}" : string.Empty);
            effectText.text = string.IsNullOrEmpty(item.effect) ? string.Empty : $"Effet : {item.effect}";

            if (!available)
            {
                int itemIndex = room.constructionItems.IndexOf(item);
                var previous = itemIndex > 0 ? room.constructionItems[itemIndex - 1] : null;
                conditionsText.text = previous != null
                    ? $"Construisez d'abord : {previous.displayName}."
                    : "Cette amélioration n'est pas encore disponible.";
                actionLabel.text = "INDISPONIBLE";
                actionButton.interactable = false;
                return;
            }

            conditionsText.text = "Cette amélioration est disponible. Appuyez sur ACHETER pour la construire.";
            bool canBuy = pm.CanPurchaseRoomBuildItem(room.id);
            if (!canBuy)
            {
                var issues = pm.GetRoomUnlockIssues(room.id);
                actionLabel.text = (issues != null && issues.Count > 0) ? "BLOQUÉ" : "FONDS INSUFFISANTS";
            }
            else
            {
                actionLabel.text = "ACHETER";
            }
            actionButton.interactable = canBuy;
        }

        private string BuildConditionsText(ProgressionManager pm, RoomDefinition room)
        {
            var issues = pm.GetRoomUnlockIssues(room.id);
            var lines = new List<string>
            {
                pm.CurrentShopLevelIndex >= room.unlockShopLevel
                    ? "OK - Niveau boutique requis"
                    : $"X - Niveau boutique {room.unlockShopLevel} requis",
                MoneyManager.Instance == null || MoneyManager.Instance.Reputation >= room.reputationRequired
                    ? "OK - Réputation requise"
                    : $"X - Réputation {room.reputationRequired} requise"
            };
            if (!string.IsNullOrEmpty(room.requiredRoomId))
            {
                var requiredRoom = pm.GetRoomDefinition(room.requiredRoomId);
                bool dependencyMet = pm.IsRoomUnlocked(room.requiredRoomId)
                    && (room.requiredRoomLevel <= 0 || pm.GetRoomProgress(room.requiredRoomId) >= room.requiredRoomLevel);
                lines.Add(dependencyMet
                    ? "OK - Prérequis de pièce remplis"
                    : room.requiredRoomLevel > 0
                        ? $"X - Développer {requiredRoom?.displayName ?? room.requiredRoomId} (niveau {room.requiredRoomLevel})"
                        : $"X - Débloquer {requiredRoom?.displayName ?? room.requiredRoomId}");
            }
            if (room.requiredTrainingIds != null)
            {
                foreach (var trainingId in room.requiredTrainingIds)
                {
                    if (string.IsNullOrEmpty(trainingId)) continue;
                    bool completed = pm.IsTrainingCompleted(trainingId);
                    var training = pm.content?.trainingCourses.Find(candidate => candidate != null && candidate.id == trainingId);
                    lines.Add(completed
                        ? $"OK - Formation {training?.name ?? trainingId}"
                        : $"X - Formation {training?.name ?? trainingId}");
                }
            }
            if (issues.Count > 0)
                lines.Add($"Manque : {string.Join(" - ", issues)}");
            return string.Join("\n", lines);
        }

        private void OnActionClicked()
        {
            var pm = ProgressionManager.Instance;
            if (pm == null || string.IsNullOrEmpty(currentRoomId)) return;

            bool success;
            if (!pm.IsRoomUnlocked(currentRoomId))
                success = pm.UnlockRoom(currentRoomId);
            else
                success = pm.PurchaseRoomBuildItem(currentRoomId);

            if (!success)
            {
                RefreshVisibleRoom();
                feedbackText.text = "Vérifie les conditions et ton argent disponible.";
                feedbackUntil = Time.time + 2f;
                return;
            }

            selectedItemId = null;
            RefreshVisibleRoom();
            feedbackText.text = "AMÉLIORATION INSTALLÉE";
            feedbackUntil = Time.time + 1.5f;
        }

        private void ClearImprovementRows()
        {
            foreach (var row in improvementRows)
            {
                if (row != null) Destroy(row);
            }
            improvementRows.Clear();
        }

        private void ApplyResponsiveLayout()
        {
            if (canvas == null || panelRect == null) return;

            if (cachedCanvasScaler != null)
            {
                cachedCanvasScaler.referenceResolution = Screen.width < Screen.height
                    ? new Vector2(1080f, 1920f)
                    : new Vector2(1920f, 1080f);
                cachedCanvasScaler.matchWidthOrHeight = 0.5f;
            }

            float scale = canvas.scaleFactor;
            if (scale <= 0f) return;
            var screenSize = new Vector2Int(Screen.width, Screen.height);
            Rect safeArea = Screen.safeArea;
            if (layoutInitialized && screenSize == lastScreenSize && safeArea.Equals(lastSafeArea)
                && Mathf.Approximately(scale, lastScaleFactor)) return;

            lastScreenSize = screenSize;
            lastSafeArea = safeArea;
            lastScaleFactor = scale;

            float bottomInset = Mathf.Max(0f, safeArea.yMin) / scale;
            float leftInset = Mathf.Max(0f, safeArea.xMin) / scale;
            float rightInset = Mathf.Max(0f, (Screen.width - safeArea.xMax)) / scale;
            float canvasWidth = canvas.GetComponent<RectTransform>().rect.width;
            float panelWidth = Mathf.Min(760f, Mathf.Max(320f, canvasWidth - 32f - leftInset - rightInset));

            panelRect.anchoredPosition = new Vector2((leftInset - rightInset) * 0.5f, 24f + bottomInset);
            panelRect.sizeDelta = new Vector2(panelWidth, 700f);
            layoutInitialized = true;
        }

        private void CreateCanvas()
        {
            var existing = transform.Find("RoomCanvas");
            if (existing != null)
            {
                var existingCanvas = existing.GetComponent<Canvas>();
                if (existingCanvas != null && existingCanvas.isActiveAndEnabled
                    && existingCanvas.renderMode != RenderMode.WorldSpace
                    && existingCanvas.transform.lossyScale.sqrMagnitude > 0.0001f)
                {
                    canvas = existingCanvas;
                    cachedCanvasScaler = existingCanvas.GetComponent<CanvasScaler>();
                    return;
                }
            }
            var canvasObject = new GameObject("RoomCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            cachedCanvasScaler = canvasObject.GetComponent<CanvasScaler>();
            cachedCanvasScaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            cachedCanvasScaler.referenceResolution = new Vector2(1080f, 1920f);
            cachedCanvasScaler.matchWidthOrHeight = 0.5f;
            canvasObject.transform.SetParent(transform);
        }

        private void CreatePanel()
        {
            panel = new GameObject("RoomHUD", typeof(RectTransform), typeof(Image));
            panel.transform.SetParent(canvas.transform, false);
            panelRect = panel.GetComponent<RectTransform>();
            panelRect.anchorMin = new Vector2(0.5f, 0f);
            panelRect.anchorMax = new Vector2(0.5f, 0f);
            panelRect.pivot = new Vector2(0.5f, 0f);
            panelRect.sizeDelta = new Vector2(760f, 700f);
            panelRect.anchoredPosition = new Vector2(0f, 24f);
            panel.GetComponent<Image>().color = new Color(0.035f, 0.055f, 0.08f, 0.98f);

            titleText = MakeLabel("Title", new Vector2(-140f, 291f), new Vector2(420f, 44f), 28f, TextAlignmentOptions.Left);
            themeText = MakeLabel("Theme", new Vector2(-140f, 253f), new Vector2(420f, 22f), 13f, TextAlignmentOptions.Left);
            themeText.color = new Color(0.35f, 0.72f, 0.9f);
            statusText = MakeLabel("Status", new Vector2(0f, 221f), new Vector2(700f, 28f), 19f, TextAlignmentOptions.Left);
            statusText.color = new Color(0.4f, 0.95f, 0.65f);
            progressText = MakeLabel("Progress", new Vector2(0f, 191f), new Vector2(700f, 26f), 15f, TextAlignmentOptions.Left);

            CreateImprovementScroll();

            nextHeaderText = MakeLabel("NextHeader", new Vector2(0f, -43f), new Vector2(700f, 22f), 13f, TextAlignmentOptions.Left);
            nextHeaderText.color = new Color(0.65f, 0.72f, 0.78f);
            itemText = MakeLabel("Item", new Vector2(0f, -81f), new Vector2(700f, 44f), 18f, TextAlignmentOptions.Left);
            priceText = MakeLabel("Price", new Vector2(-175f, -127f), new Vector2(350f, 28f), 16f, TextAlignmentOptions.Left);
            effectText = MakeLabel("Effect", new Vector2(175f, -127f), new Vector2(350f, 28f), 13f, TextAlignmentOptions.Right);
            effectText.color = new Color(0.45f, 0.95f, 0.65f);
            conditionsText = MakeLabel("Conditions", new Vector2(0f, -175f), new Vector2(700f, 60f), 13f, TextAlignmentOptions.Left);
            feedbackText = MakeLabel("Feedback", new Vector2(0f, -213f), new Vector2(700f, 24f), 13f, TextAlignmentOptions.Left);
            feedbackText.color = new Color(1f, 0.75f, 0.35f);

            actionButton = MakeButton("Action", new Vector2(0f, -285f), new Vector2(500f, 56f), new Color(0.12f, 0.6f, 0.35f), OnActionClicked);
            actionLabel = actionButton.GetComponentInChildren<TextMeshProUGUI>();
            actionLabel.fontSize = 18f;
            MakeButton("Close", new Vector2(275f, 291f), new Vector2(150f, 40f), new Color(0.25f, 0.3f, 0.36f), OnCloseClicked).GetComponentInChildren<TextMeshProUGUI>().text = "FERMER";
        }

        private void CreateImprovementScroll()
        {
            var scrollObject = new GameObject("ImprovementsScroll", typeof(RectTransform), typeof(ScrollRect));
            scrollObject.transform.SetParent(panel.transform, false);
            var scrollRect = scrollObject.GetComponent<RectTransform>();
            scrollRect.anchorMin = new Vector2(0.5f, 0.5f);
            scrollRect.anchorMax = new Vector2(0.5f, 0.5f);
            scrollRect.pivot = new Vector2(0.5f, 0.5f);
            scrollRect.anchoredPosition = new Vector2(0f, 71f);
            scrollRect.sizeDelta = new Vector2(700f, 190f);

            var viewportObject = new GameObject("Viewport", typeof(RectTransform), typeof(Image), typeof(Mask));
            viewportObject.transform.SetParent(scrollObject.transform, false);
            var viewport = viewportObject.GetComponent<RectTransform>();
            viewport.anchorMin = Vector2.zero;
            viewport.anchorMax = Vector2.one;
            viewport.offsetMin = Vector2.zero;
            viewport.offsetMax = Vector2.zero;
            viewportObject.GetComponent<Image>().color = new Color(0f, 0f, 0f, 0.12f);
            viewportObject.GetComponent<Mask>().showMaskGraphic = false;

            var contentObject = new GameObject("Content", typeof(RectTransform));
            contentObject.transform.SetParent(viewportObject.transform, false);
            improvementsContent = contentObject.GetComponent<RectTransform>();
            improvementsContent.anchorMin = new Vector2(0f, 1f);
            improvementsContent.anchorMax = new Vector2(1f, 1f);
            improvementsContent.pivot = new Vector2(0.5f, 1f);
            improvementsContent.anchoredPosition = Vector2.zero;
            improvementsContent.sizeDelta = new Vector2(0f, 1f);

            improvementsScroll = scrollObject.GetComponent<ScrollRect>();
            improvementsScroll.content = improvementsContent;
            improvementsScroll.viewport = viewport;
            improvementsScroll.horizontal = false;
            improvementsScroll.vertical = true;
            improvementsScroll.movementType = ScrollRect.MovementType.Clamped;
            improvementsScroll.scrollSensitivity = 30f;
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
            label.textWrappingMode = TextWrappingModes.Normal;
            label.raycastTarget = false;
            return label;
        }

        private TextMeshProUGUI MakeRowLabel(GameObject parent, string name, Vector2 position, Vector2 size, TextAlignmentOptions alignment)
        {
            var go = new GameObject(name, typeof(RectTransform));
            go.transform.SetParent(parent.transform, false);
            var rect = go.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0f, 0.5f);
            rect.anchorMax = new Vector2(0f, 0.5f);
            rect.pivot = new Vector2(0f, 0.5f);
            rect.anchoredPosition = position;
            rect.sizeDelta = size;
            var label = go.AddComponent<TextMeshProUGUI>();
            label.fontSize = 12f;
            label.alignment = alignment;
            label.color = Color.white;
            label.textWrappingMode = TextWrappingModes.NoWrap;
            label.raycastTarget = false;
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
            if (maximum <= 0) return "----------";
            int filled = Mathf.Clamp(Mathf.RoundToInt(value / (float)maximum * 10f), 0, 10);
            return new string('#', filled) + new string('-', 10 - filled);
        }

        private static string FormatReal(double value)
        {
            return string.Format(System.Globalization.CultureInfo.GetCultureInfo("fr-FR"), "{0:N0} €", value);
        }
    }
}

using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Save;
using ElectronicsRepairTycoon.Systems;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.UI.Inspection
{
    /// <summary>
    /// New clean top HUD, always visible. Shows money / reputation / level / XP and an
    /// "Améliorations" button that opens a menu with progression and operations tabs — « BOUTIQUE » (shop level /
    /// upgrades), « ÉTABLIS » (purchase / upgrade rows executed through ProgressionManager),
    /// « EMPLOYÉS » (hiring / promotion / level-up rows), « FORMATION » (cumulative training)
    ///, « OUTILS » (unique cumulative purchases), « MACHINES », « CONTRATS », « ATELIER » and « SYSTÈME » (save, new game and test resources).
    /// The only screen HUD; repair jobs are selected automatically by staffed workbenches.
    /// </summary>
    public class TopBarHUD : MonoBehaviour
    {
        private static TopBarHUD instance;
        private const float TabBarHeight = 76f;
        private static readonly Color ActiveTabColor = new Color(0.18f, 0.62f, 0.82f);
        private static readonly Color InactiveTabColor = new Color(0.18f, 0.24f, 0.30f);
        private static readonly Color PanelColor = new Color(0.035f, 0.055f, 0.075f, 0.97f);
        private static readonly Color AccentGold = new Color(1f, 0.72f, 0.22f);
        private static readonly Color AccentMint = new Color(0.38f, 0.92f, 0.68f);

        private enum MenuTab { Shop, Workbenches, Employees, Training, Tools, Machines, Contracts, Operations, System }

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
        private MenuTab currentTab = MenuTab.Workbenches;
        private Button shopTabButton;
        private Button workbenchTabButton;
        private Button employeeTabButton;
        private Button trainingTabButton;
        private Button toolsTabButton;
        private Button systemTabButton;
        private Button machineTabButton;
        private Button contractTabButton;
        private Button operationsTabButton;
        private WorkshopOperationsSystem subscribedOperations;
        private WeatherController subscribedWeather;
        private GameObject detailPanel;
        private TextMeshProUGUI detailTitleText;
        private TextMeshProUGUI detailBodyText;
        private GameObject confirmPanel;
        private TextMeshProUGUI confirmTitleText;
        private TextMeshProUGUI confirmPriceText;
        private Button confirmBuyButton;
        private string armedKey;
        private UnityEngine.Events.UnityAction armedAction;

        private RectTransform moneyRt;
        private RectTransform reputationRt;
        private RectTransform levelRt;
        private RectTransform xpRt;
        private RectTransform improvementsRt;
        private Vector2Int lastScreenSize;
        private Rect lastSafeArea;
        private float lastScaleFactor;
        private bool layoutInitialized;

        private void Awake()
        {
            if (instance != null && instance != this)
            {
                Destroy(gameObject);
                return;
            }
            instance = this;
        }

        private void Start()
        {
            CreateCanvas();
            CreateTopBar();
            CreateMenu();
            CreateConfirmPanel();
            CreateDetailPanel();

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
            BindOperations();
            BindWeather();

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
            UnbindOperations();
            UnbindWeather();
            if (instance == this) instance = null;
        }

        private void CreateDetailPanel()
        {
            detailPanel = new GameObject("WorkshopDetailPanel", typeof(RectTransform), typeof(Image));
            detailPanel.transform.SetParent(canvas.transform, false);
            var rt = detailPanel.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 0.5f);
            rt.anchorMax = new Vector2(0.5f, 0.5f);
            rt.pivot = new Vector2(0.5f, 0.5f);
            rt.anchoredPosition = new Vector2(0, 0);
            rt.sizeDelta = new Vector2(620, 500);
            detailPanel.GetComponent<Image>().color = new Color(0.04f, 0.06f, 0.08f, 0.98f);

            detailTitleText = MakeLabel(detailPanel, "Title", new Vector2(0, 210), new Vector2(560, 36));
            detailTitleText.alignment = TextAlignmentOptions.Center;
            detailTitleText.fontSize = 18;
            detailBodyText = MakeLabel(detailPanel, "Body", new Vector2(0, 10), new Vector2(560, 360));
            detailBodyText.alignment = TextAlignmentOptions.TopLeft;
            detailBodyText.textWrappingMode = TextWrappingModes.Normal;
            detailBodyText.overflowMode = TextOverflowModes.Truncate;
            detailBodyText.fontSize = 13;
            MakeButton(detailPanel, "Close", new Vector2(0, -215), new Vector2(140, 38),
                InactiveTabColor, "FERMER", () => detailPanel.SetActive(false));
            detailPanel.SetActive(false);
        }

        private void ShowDetails(string title, string body)
        {
            if (detailPanel == null) return;
            detailTitleText.text = title;
            detailBodyText.text = body;
            detailPanel.SetActive(true);
        }

        private void OnMoneyChanged(double money)
        {
            RefreshStats();
            if (menuOpen) RefreshMenu();
        }

        private void OnReputationChanged(float reputation)
        {
            RefreshStats();
            if (menuOpen) RefreshMenu();
        }
        private void OnLevelChanged(int level) => RefreshStats();
        private void OnXPChanged(int xp) => RefreshStats();
        private void OnShopLevelChanged(int levelIndex) => RefreshMenu();
        private void OnOperationsChanged()
        {
            if (menuOpen && currentTab == MenuTab.Operations)
                RefreshMenu();
        }

        private void BindOperations()
        {
            var operations = WorkshopOperationsSystem.Instance;
            if (operations == null || subscribedOperations == operations) return;
            UnbindOperations();
            subscribedOperations = operations;
            subscribedOperations.OnOperationsChanged += OnOperationsChanged;
        }

        private void UnbindOperations()
        {
            if (subscribedOperations == null) return;
            subscribedOperations.OnOperationsChanged -= OnOperationsChanged;
            subscribedOperations = null;
        }

        private void BindWeather()
        {
            var weather = WeatherController.Instance;
            if (weather == null || subscribedWeather == weather) return;
            UnbindWeather();
            subscribedWeather = weather;
            subscribedWeather.OnWeatherChanged += RefreshMenu;
        }

        private void UnbindWeather()
        {
            if (subscribedWeather == null) return;
            subscribedWeather.OnWeatherChanged -= RefreshMenu;
            subscribedWeather = null;
        }

        private void CreateCanvas()
        {
            var existing = transform.Find("TopBarCanvas");
            if (existing != null)
            {
                var existingCanvas = existing.GetComponent<Canvas>();
                if (existingCanvas != null && existingCanvas.isActiveAndEnabled
                    && existingCanvas.renderMode != RenderMode.WorldSpace
                    && existingCanvas.transform.lossyScale.sqrMagnitude > 0.0001f)
                {
                    canvas = existingCanvas;
                    return;
                }
            }

            var go = new GameObject("TopBarCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = go.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = go.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = (Screen.width < Screen.height) ? new Vector2(1080, 1920) : new Vector2(1920, 1080);
            scaler.matchWidthOrHeight = 0f;
            go.transform.SetParent(transform);
        }

        private void Update()
        {
            BindOperations();
            BindWeather();
            var size = new Vector2Int(Screen.width, Screen.height);
            Rect safe = Screen.safeArea;
            float sf = canvas != null ? canvas.scaleFactor : 0f;
            if (layoutInitialized && size == lastScreenSize && safe.Equals(lastSafeArea) && sf == lastScaleFactor) return;
            lastScreenSize = size;
            lastSafeArea = safe;
            lastScaleFactor = sf;
            ApplyResponsiveLayout();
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
            if (scale <= 0f) return;
            float topInset = Mathf.Max(0f, (Screen.height - Screen.safeArea.yMax)) / scale;
            float bottomInset = Mathf.Max(0f, Screen.safeArea.yMin) / scale;
            float leftInset = Mathf.Max(0f, Screen.safeArea.xMin) / scale;
            float rightInset = Mathf.Max(0f, (Screen.width - Screen.safeArea.xMax)) / scale;

            if (topBar != null)
            {
                var rt = topBar.GetComponent<RectTransform>();
                rt.offsetMin = new Vector2(0, -60);
                rt.offsetMax = new Vector2(0, topInset);
            }

            if (topBar != null && (moneyRt != null || reputationRt != null || levelRt != null || xpRt != null))
            {
                float barW = topBar.GetComponent<RectTransform>().rect.width;
                float cursor = 24 + leftInset;
                if (moneyRt != null) { moneyRt.anchoredPosition = new Vector2(cursor, 0); cursor += moneyRt.rect.width + 24f; }
                if (reputationRt != null) { reputationRt.anchoredPosition = new Vector2(cursor, 0); cursor += reputationRt.rect.width + 24f; }
                if (levelRt != null) { levelRt.anchoredPosition = new Vector2(cursor, 0); cursor += levelRt.rect.width + 24f; }
                if (xpRt != null) xpRt.anchoredPosition = new Vector2(cursor, 0);
            }
            if (improvementsRt != null) improvementsRt.anchoredPosition = new Vector2(-(24 + rightInset), 0);

            if (menuPanel != null)
            {
                var rt = menuPanel.GetComponent<RectTransform>();
                rt.anchoredPosition = new Vector2(-(40 + rightInset), -(70 + topInset));
                float mw = GetMenuWidth();
                rt.sizeDelta = new Vector2(mw, Mathf.Max(60, TabBarHeight + menuRows.Count * 48 + 12));
                float tabW = (mw - 16f) / 5f;
                float startX = -mw * 0.5f + 8f;
                LayoutTabButton(shopTabButton, startX + tabW * 0.5f, -19f, tabW);
                LayoutTabButton(workbenchTabButton, startX + tabW * 1.5f, -19f, tabW);
                LayoutTabButton(employeeTabButton, startX + tabW * 2.5f, -19f, tabW);
                LayoutTabButton(trainingTabButton, startX + tabW * 3.5f, -19f, tabW);
                LayoutTabButton(toolsTabButton, startX + tabW * 4.5f, -19f, tabW);
                LayoutTabButton(machineTabButton, startX + tabW * 0.5f, -57f, tabW);
                LayoutTabButton(contractTabButton, startX + tabW * 1.5f, -57f, tabW);
                LayoutTabButton(operationsTabButton, startX + tabW * 2.5f, -57f, tabW);
                LayoutTabButton(systemTabButton, startX + tabW * 3.5f, -57f, tabW);
            }

            if (detailPanel != null)
            {
                var detailRt = detailPanel.GetComponent<RectTransform>();
                detailRt.sizeDelta = new Vector2(Mathf.Min(620f, GetMenuWidth()), 500f);
            }

            if (confirmPanel != null)
            {
                var rt = confirmPanel.GetComponent<RectTransform>();
                rt.anchoredPosition = new Vector2(0, 24 + bottomInset);
                rt.sizeDelta = new Vector2(GetMenuWidth(), 76);
            }

            layoutInitialized = true;
        }

        private void LayoutTabButton(Button button, float centerX, float centerY, float width)
        {
            if (button == null) return;
            var rt = button.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 1f);
            rt.anchorMax = new Vector2(0.5f, 1f);
            rt.pivot = new Vector2(0.5f, 0.5f);
            rt.anchoredPosition = new Vector2(centerX, centerY);
            rt.sizeDelta = new Vector2(width, rt.sizeDelta.y);
        }

        private float GetMenuWidth()
        {
            if (canvas == null) return 640f;
            float w = canvas.GetComponent<RectTransform>().rect.width;
            if (w <= 0f) return 640f;
            return Mathf.Min(640f, Mathf.Max(200f, w - 80f));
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
            bg.color = PanelColor;

            var topAccent = new GameObject("TopBarAccent", typeof(RectTransform), typeof(Image));
            topAccent.transform.SetParent(topBar.transform, false);
            var accentRt = topAccent.GetComponent<RectTransform>();
            accentRt.anchorMin = new Vector2(0, 0);
            accentRt.anchorMax = new Vector2(1, 0);
            accentRt.pivot = new Vector2(0.5f, 0);
            accentRt.anchoredPosition = Vector2.zero;
            accentRt.sizeDelta = new Vector2(0, 3);
            topAccent.GetComponent<Image>().color = ActiveTabColor;

            moneyText = MakeLabel(topBar, "Money", new Vector2(24, 0), new Vector2(260, 26));
            moneyText.fontSize = 16;
            moneyText.color = AccentGold;
            AnchorLeft(moneyText.rectTransform);
            moneyRt = moneyText.rectTransform;

            reputationText = MakeLabel(topBar, "Reputation", new Vector2(308, 0), new Vector2(200, 26));
            reputationText.fontSize = 13;
            reputationText.color = new Color(0.85f, 0.9f, 1f);
            AnchorLeft(reputationText.rectTransform);
            reputationRt = reputationText.rectTransform;

            levelText = MakeLabel(topBar, "Level", new Vector2(532, 0), new Vector2(140, 26));
            levelText.fontSize = 13;
            levelText.color = new Color(1f, 0.85f, 0.4f);
            AnchorLeft(levelText.rectTransform);
            levelRt = levelText.rectTransform;

            xpText = MakeLabel(topBar, "XP", new Vector2(696, 0), new Vector2(130, 26));
            xpText.fontSize = 13;
            xpText.color = AccentMint;
            AnchorLeft(xpText.rectTransform);
            xpRt = xpText.rectTransform;

            improvementsButton = MakeButton(topBar, "ImprovementsButton", new Vector2(-24, 0), new Vector2(190, 40),
                new Color(0.15f, 0.6f, 0.8f), "AMÉLIORATIONS", ToggleMenu);
            AnchorRight(improvementsButton.GetComponent<RectTransform>());
            improvementsRt = improvementsButton.GetComponent<RectTransform>();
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
            bg.color = PanelColor;

            var tabBar = new GameObject("TabBar", typeof(RectTransform));
            tabBar.transform.SetParent(menuPanel.transform, false);
            var tabRt = tabBar.GetComponent<RectTransform>();
            tabRt.anchorMin = new Vector2(0, 1);
            tabRt.anchorMax = new Vector2(1, 1);
            tabRt.pivot = new Vector2(0.5f, 1);
            tabRt.offsetMin = new Vector2(0, -TabBarHeight);
            tabRt.offsetMax = new Vector2(0, 0);

            const float systemTabWidth = 100f;
            shopTabButton = MakeButton(tabBar, "TabShop", new Vector2(-250, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "BOUTIQUE", () => SelectTab(MenuTab.Shop));
            workbenchTabButton = MakeButton(tabBar, "TabWorkbenches", new Vector2(-150, 0), new Vector2(systemTabWidth, 30),
                ActiveTabColor, "ÉTABLIS", () => SelectTab(MenuTab.Workbenches));
            employeeTabButton = MakeButton(tabBar, "TabEmployees", new Vector2(-50, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "EMPLOYÉS", () => SelectTab(MenuTab.Employees));
            trainingTabButton = MakeButton(tabBar, "TabTraining", new Vector2(50, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "FORMATION", () => SelectTab(MenuTab.Training));
            toolsTabButton = MakeButton(tabBar, "TabTools", new Vector2(150, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "OUTILS", () => SelectTab(MenuTab.Tools));
            machineTabButton = MakeButton(tabBar, "TabMachines", new Vector2(0, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "MACHINES", () => SelectTab(MenuTab.Machines));
            contractTabButton = MakeButton(tabBar, "TabContracts", new Vector2(0, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "CONTRATS", () => SelectTab(MenuTab.Contracts));
            operationsTabButton = MakeButton(tabBar, "TabOperations", new Vector2(0, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "ATELIER", () => SelectTab(MenuTab.Operations));
            systemTabButton = MakeButton(tabBar, "TabSystem", new Vector2(0, 0), new Vector2(systemTabWidth, 30),
                InactiveTabColor, "SYSTÈME", () => SelectTab(MenuTab.System));

            menuPanel.SetActive(false);
        }

        private void ToggleWeather(WeatherType weather)
        {
            WeatherController.Instance?.ToggleWeather(weather);
        }

        private bool IsWeatherEnabled(WeatherType weather)
        {
            return WeatherController.Instance != null && WeatherController.Instance.IsEnabled(weather);
        }

        private void SetTimeOfDay(TimeOfDayMode mode)
        {
            var controller = TimeOfDayController.Instance;
            if (controller == null)
            {
                var setup = IsometricSetup.Instance;
                if (setup != null)
                    controller = setup.GetComponent<TimeOfDayController>();
            }

            if (controller != null)
                controller.SetMode(mode);
        }

        private void ToggleMenu()
        {
            menuOpen = !menuOpen;
            if (menuPanel != null) menuPanel.SetActive(menuOpen);
            if (!menuOpen) CancelArmed();
        }

        private void SaveCurrentGame()
        {
            CancelArmed();

            var saveManager = GameManager.Instance != null
                ? GameManager.Instance.SaveManager
                : FindAnyObjectByType<SaveManager>();
            if (saveManager == null)
            {
                Debug.LogWarning("[Dbg][Save] Impossible de sauvegarder : SaveManager introuvable.");
                return;
            }

            saveManager.SaveGame();
            Debug.Log("[Dbg][Save] Partie sauvegardée depuis le HUD.");
        }

        private void ExecuteNewGame()
        {
            var restarter = new GameObject("NewGameRestarter");
            restarter.AddComponent<NewGameRestarter>().Run();
        }

        private void CreateConfirmPanel()
        {
            confirmPanel = new GameObject("ConfirmPanel", typeof(RectTransform), typeof(Image));
            confirmPanel.transform.SetParent(canvas.transform, false);
            var rt = confirmPanel.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 0);
            rt.anchorMax = new Vector2(0.5f, 0);
            rt.pivot = new Vector2(0.5f, 0);
            rt.anchoredPosition = new Vector2(0, 24);
            rt.sizeDelta = new Vector2(640, 76);

            var bg = confirmPanel.GetComponent<Image>();
            bg.color = new Color(0.05f, 0.07f, 0.09f, 0.96f);

            confirmTitleText = MakeLabel(confirmPanel, "Title", new Vector2(-250, 14), new Vector2(340, 26));
            confirmTitleText.fontSize = 14;
            confirmTitleText.alignment = TextAlignmentOptions.Left;

            confirmPriceText = MakeLabel(confirmPanel, "Price", new Vector2(-250, -14), new Vector2(200, 22));
            confirmPriceText.fontSize = 12;
            confirmPriceText.color = new Color(1f, 0.85f, 0.4f);
            confirmPriceText.alignment = TextAlignmentOptions.Left;

            confirmBuyButton = MakeButton(confirmPanel, "ConfirmBuy", new Vector2(150, 0), new Vector2(180, 46),
                new Color(0.15f, 0.6f, 0.8f), "Acheter", ExecuteArmed);
            var buyLabel = confirmBuyButton.GetComponentInChildren<TextMeshProUGUI>();
            if (buyLabel != null) buyLabel.fontSize = 13;

            MakeButton(confirmPanel, "Cancel", new Vector2(280, 0), new Vector2(80, 40),
                new Color(0.22f, 0.28f, 0.34f), "Annuler", CancelArmed);

            confirmPanel.SetActive(false);
        }

        /// <summary>
        /// Two-step confirmation: the first click on an action row only arms it and shows the
        /// bottom confirm panel. Confirming executes the action — either by pressing the panel's
        /// buy button or by clicking the same row again. Clicking a different row re-arms to it.
        /// </summary>
        private void ArmAction(string rowKey, string label, string price, string buttonText, bool canAfford, UnityEngine.Events.UnityAction action)
        {
            if (armedAction != null && armedKey == rowKey)
            {
                ExecuteArmed();
                return;
            }

            armedKey = rowKey;
            armedAction = action;

            if (confirmTitleText != null) confirmTitleText.text = label;
            if (confirmPriceText != null) confirmPriceText.text = price;
            if (confirmBuyButton != null)
            {
                var labelGo = confirmBuyButton.GetComponentInChildren<TextMeshProUGUI>();
                if (labelGo != null) labelGo.text = buttonText;
                if (confirmBuyButton.targetGraphic != null)
                    confirmBuyButton.targetGraphic.color = canAfford ? new Color(0.15f, 0.6f, 0.8f) : new Color(0.22f, 0.28f, 0.34f);
            }
            if (confirmPanel != null) confirmPanel.SetActive(true);
        }

        private void ExecuteArmed()
        {
            if (armedAction == null) return;
            var action = armedAction;
            armedAction = null;
            armedKey = null;
            if (confirmPanel != null) confirmPanel.SetActive(false);
            action();
        }

        private void CancelArmed()
        {
            armedAction = null;
            armedKey = null;
            if (confirmPanel != null) confirmPanel.SetActive(false);
        }

        private void RefreshMenu()
        {
            CancelArmed();

            foreach (var row in menuRows)
            {
                if (row != null) Destroy(row);
            }
            menuRows.Clear();

            if (menuPanel == null) return;

            var pm = ProgressionManager.Instance;
            if (currentTab != MenuTab.Operations && pm?.content == null) return;

            double money = MoneyManager.Instance != null ? MoneyManager.Instance.Money : 0;

            switch (currentTab)
            {
                case MenuTab.Shop:
                    RefreshShopRows(pm, money);
                    break;
                case MenuTab.Workbenches:
                    RefreshRoomTabNotice(pm);
                    break;
                case MenuTab.Employees:
                    RefreshEmployeeRows(pm, money);
                    break;
                case MenuTab.Training:
                    RefreshTrainingRows(pm, money);
                    break;
                case MenuTab.Tools:
                    RefreshToolRows(pm, money);
                    break;
                case MenuTab.Machines:
                    RefreshMachineRows(pm, money);
                    break;
                case MenuTab.Contracts:
                    RefreshContractRows(pm);
                    break;
                case MenuTab.Operations:
                    RefreshOperationsRows(money);
                    break;
                case MenuTab.System:
                    RefreshSystemRows();
                    break;
            }

            var rt = menuPanel.GetComponent<RectTransform>();
            rt.sizeDelta = new Vector2(GetMenuWidth(), Mathf.Max(60, TabBarHeight + menuRows.Count * 48 + 12));
        }

        private void SelectTab(MenuTab tab)
        {
            if (currentTab == tab) return;
            CancelArmed();
            currentTab = tab;
            UpdateTabStyles();
            RefreshMenu();
        }

        private void UpdateTabStyles()
        {
            if (shopTabButton != null && shopTabButton.targetGraphic != null)
                shopTabButton.targetGraphic.color = currentTab == MenuTab.Shop ? ActiveTabColor : InactiveTabColor;
            if (workbenchTabButton != null && workbenchTabButton.targetGraphic != null)
                workbenchTabButton.targetGraphic.color = currentTab == MenuTab.Workbenches ? ActiveTabColor : InactiveTabColor;
            if (employeeTabButton != null && employeeTabButton.targetGraphic != null)
                employeeTabButton.targetGraphic.color = currentTab == MenuTab.Employees ? ActiveTabColor : InactiveTabColor;
            if (trainingTabButton != null && trainingTabButton.targetGraphic != null)
                trainingTabButton.targetGraphic.color = currentTab == MenuTab.Training ? ActiveTabColor : InactiveTabColor;
            if (toolsTabButton != null && toolsTabButton.targetGraphic != null)
                toolsTabButton.targetGraphic.color = currentTab == MenuTab.Tools ? ActiveTabColor : InactiveTabColor;
            if (machineTabButton != null && machineTabButton.targetGraphic != null)
                machineTabButton.targetGraphic.color = currentTab == MenuTab.Machines ? ActiveTabColor : InactiveTabColor;
            if (contractTabButton != null && contractTabButton.targetGraphic != null)
                contractTabButton.targetGraphic.color = currentTab == MenuTab.Contracts ? ActiveTabColor : InactiveTabColor;
            if (operationsTabButton != null && operationsTabButton.targetGraphic != null)
                operationsTabButton.targetGraphic.color = currentTab == MenuTab.Operations ? ActiveTabColor : InactiveTabColor;
            if (systemTabButton != null && systemTabButton.targetGraphic != null)
                systemTabButton.targetGraphic.color = currentTab == MenuTab.System ? ActiveTabColor : InactiveTabColor;
        }

        private void RefreshOperationsRows(double money)
        {
            var operations = WorkshopOperationsSystem.Instance;
            if (operations == null) return;

            var status = CreateActionRow("Operations_Status", operations.GetStatusSummary(),
                $"Avis {operations.AverageRating:F1}/5", true, false, "—", null, menuRows.Count, "État actuel");
            menuRows.Add(status);

            var campaignSmall = CreateActionRow("Operations_MarketingSmall", "Campagne locale",
                FormatMoney(operations.GetMarketingCost(1)), false,
                operations.CanStartMarketingCampaign(1), "Lancer",
                () => operations.StartMarketingCampaign(1), menuRows.Count);
            menuRows.Add(campaignSmall);

            var campaignLarge = CreateActionRow("Operations_MarketingLarge", "Campagne régionale",
                FormatMoney(operations.GetMarketingCost(2)), false,
                operations.CanStartMarketingCampaign(2), "Lancer",
                () => operations.StartMarketingCampaign(2), menuRows.Count);
            menuRows.Add(campaignLarge);

            bool canBranch = operations.CanOpenBranch();
            var branch = CreateActionRow("Operations_Branch", $"Ouvrir une agence ({operations.Branches}/5)",
                FormatMoney(operations.GetBranchCost()), false, canBranch, "Ouvrir",
                () => operations.OpenBranch(), menuRows.Count);
            menuRows.Add(branch);

            var warranty = CreateActionRow("Operations_Warranty", "Retours sous garantie",
                $"{operations.PendingWarrantyClaims} en attente · {operations.WarrantyClaims} traités",
                true, false, "—", null, menuRows.Count, "Automatique");
            menuRows.Add(warranty);

            var objective = CreateActionRow("Operations_Objective", "Objectif de session",
                $"{operations.ObjectiveProgress}/{operations.ObjectiveTarget} · cycle {operations.ObjectiveCycle + 1}",
                true, false, "—", null, menuRows.Count, "Récompense 150 €");
            menuRows.Add(objective);

            var bottleneck = CreateActionRow("Operations_Bottleneck", "État de l’atelier",
                operations.GetBottleneckSummary(), true, false,
                "—", null, menuRows.Count, "Diagnostic");
            menuRows.Add(bottleneck);

            string reviewBody = BuildReviewHistoryText(operations);
            var review = CreateActionRow("Operations_Review", "Historique des avis",
                $"{operations.ReviewHistoryCount} avis · dernier {operations.LastReviewRating ?? "—"}",
                false, true, "VOIR", () => ShowDetails("Historique des avis", reviewBody), menuRows.Count);
            menuRows.Add(review);

            var offline = CreateActionRow("Operations_Offline", "Dernière session hors ligne",
                operations.GetOfflineSummary(), false, true, "DÉTAILS",
                () => ShowDetails("Résumé hors ligne", BuildOfflineDetails(operations)), menuRows.Count);
            menuRows.Add(offline);

            var collection = CreateActionRow("Operations_Collection", "Progression longue",
                $"{operations.MilestoneCount} jalons · {operations.BadgeCount} badges",
                true, false, "—", null, menuRows.Count,
                $"Encyclopédie : {operations.EncyclopediaCount} appareil(s)");
            menuRows.Add(collection);

            int nextPrestige = operations.GetNextPrestigeLevel();
            string prestigeDetails = operations.PrestigeLevel >= 5
                ? "Niveau maximum · bonus demande +30%"
                : $"{operations.GetPrestigeRequirementSummary()} · {operations.GetPrestigeRewardSummary(nextPrestige)}";
            var prestige = CreateActionRow("Operations_Prestige", $"{operations.PrestigeTitle} · Prestige {operations.PrestigeLevel}",
                prestigeDetails, false, operations.CanPrestige(), "PRESTIGER",
                () => operations.Prestige(), menuRows.Count, "Verrouillé");
            menuRows.Add(prestige);
        }

        private static string BuildReviewHistoryText(WorkshopOperationsSystem operations)
        {
            if (operations.ReviewHistoryCount == 0) return "Aucun avis n’a encore été reçu.";
            var lines = new List<string>();
            int count = Mathf.Min(operations.ReviewHistoryCount, 12);
            for (int i = 0; i < count; i++)
            {
                var review = operations.GetReview(i);
                string category = string.IsNullOrEmpty(review.category) ? "atelier" : review.category;
                lines.Add($"{review.ratingLabel} · {category}\n{review.text}");
            }
            return string.Join("\\n\\n", lines);
        }

        private static string BuildOfflineDetails(WorkshopOperationsSystem operations)
        {
            return $"Durée simulée : {operations.OfflineElapsedSeconds / 60f:F0} min\\n" +
                $"Établis actifs : {operations.OfflineStaffedBenches}\\n" +
                $"Réparations : {operations.OfflineRepairs}\\n" +
                $"Clients servis : {operations.OfflineClients}\\n" +
                $"Contrats terminés : {operations.OfflineContracts}\\n" +
                $"Pièces estimées : {operations.OfflineEstimatedParts}\\n" +
                $"Gains : +{operations.OfflineMoney:F0} €\\n" +
                $"Réputation : +{operations.OfflineReputation:F1}\\n" +
                $"XP : +{operations.OfflineXP}";
        }

        private void RefreshSystemRows()
        {
            var dayRow = CreateActionRow(
                "System_Day",
                "Ambiance de jour",
                "Éclairage clair",
                false,
                true,
                "JOUR",
                () => SetTimeOfDay(TimeOfDayMode.Day),
                menuRows.Count);
            menuRows.Add(dayRow);

            var duskRow = CreateActionRow(
                "System_Dusk",
                "Ambiance crépuscule",
                "Éclairage orange et violet",
                false,
                true,
                "CRÉPUSCULE",
                () => SetTimeOfDay(TimeOfDayMode.Dusk),
                menuRows.Count);
            menuRows.Add(duskRow);

            var nightRow = CreateActionRow(
                "System_Night",
                "Ambiance de nuit",
                "Éclairage bleu sombre",
                false,
                true,
                "NUIT",
                () => SetTimeOfDay(TimeOfDayMode.Night),
                menuRows.Count);
            menuRows.Add(nightRow);

            var rainRow = CreateActionRow(
                "System_Rain",
                "Pluie",
                IsWeatherEnabled(WeatherType.Rain) ? "Activée · cumulable" : "Désactivée",
                false,
                true,
                IsWeatherEnabled(WeatherType.Rain) ? "DÉSACTIVER" : "ACTIVER",
                () => ToggleWeather(WeatherType.Rain),
                menuRows.Count);
            menuRows.Add(rainRow);

            var fogRow = CreateActionRow(
                "System_Fog",
                "Brouillard",
                IsWeatherEnabled(WeatherType.Fog) ? "Activé · cumulable" : "Désactivé",
                false,
                true,
                IsWeatherEnabled(WeatherType.Fog) ? "DÉSACTIVER" : "ACTIVER",
                () => ToggleWeather(WeatherType.Fog),
                menuRows.Count);
            menuRows.Add(fogRow);

            var stormRow = CreateActionRow(
                "System_Storm",
                "Orage",
                IsWeatherEnabled(WeatherType.Storm) ? "Activé · cumulable" : "Désactivé",
                false,
                true,
                IsWeatherEnabled(WeatherType.Storm) ? "DÉSACTIVER" : "ACTIVER",
                () => ToggleWeather(WeatherType.Storm),
                menuRows.Count);
            menuRows.Add(stormRow);

            var saveRow = CreateActionRow(
                "System_Save",
                "Sauvegarder la partie",
                "Écriture immédiate",
                false,
                true,
                "SAUVEGARDER",
                SaveCurrentGame,
                menuRows.Count);
            menuRows.Add(saveRow);

            var newGameRow = CreateActionRow(
                "System_NewGame",
                "Nouvelle partie",
                "La sauvegarde actuelle sera supprimée",
                false,
                true,
                "RECOMMENCER",
                ExecuteNewGame,
                menuRows.Count);
            menuRows.Add(newGameRow);

            var moneyRow = CreateActionRow(
                "System_FullMoney",
                "Plein d’argent",
                "+1 000 000 €",
                false,
                true,
                "AJOUTER",
                AddFullMoney,
                menuRows.Count);
            menuRows.Add(moneyRow);

            var reputationRow = CreateActionRow(
                "System_FullReputation",
                "Pleine réputation",
                "+1 000 réputation",
                false,
                true,
                "AJOUTER",
                AddFullReputation,
                menuRows.Count);
            menuRows.Add(reputationRow);
        }

        private void AddFullMoney()
        {
            if (MoneyManager.Instance == null) return;
            MoneyManager.Instance.AddMoney(1000000);
            Debug.Log("[Dbg][Cheat] +1 000 000 € ajouté depuis le menu système.");
        }

        private void AddFullReputation()
        {
            if (MoneyManager.Instance == null) return;
            MoneyManager.Instance.AddReputation(1000);
            Debug.Log("[Dbg][Cheat] +1 000 réputation ajoutée depuis le menu système.");
        }

        private void RefreshToolRows(ProgressionManager pm, double money)
        {
            if (pm.content.tools == null) return;

            var blockedRows = new List<(string key, string label, string price, bool locked, bool canAfford,
                string buttonText, string lockedText, UnityEngine.Events.UnityAction action)>();

            foreach (var tool in pm.content.tools)
            {
                if (tool == null) continue;

                if (pm.IsPurchased(tool.id))
                {
                    var ownedRow = CreateActionRow($"Tool_{tool.id}", tool.name, "—", true, false,
                        "Acheter", null, menuRows.Count, "Possédé");
                    menuRows.Add(ownedRow);
                    continue;
                }

                bool prerequisitesMet = AreToolPrerequisitesMet(pm, tool);
                string price = FormatMoney(tool.cost);
                if (!prerequisitesMet)
                {
                    blockedRows.Add(($"Tool_{tool.id}", tool.name, price, true, false,
                        "Acheter", "Bloqué", null));
                    continue;
                }

                bool canAfford = pm.CanPurchaseTool(tool.id);
                var row = CreateActionRow($"Tool_{tool.id}", tool.name, price, false, canAfford,
                    "Acheter", () => pm.PurchaseTool(tool.id), menuRows.Count);
                menuRows.Add(row);
            }

            foreach (var data in blockedRows)
            {
                var row = CreateActionRow(data.key, data.label, data.price, data.locked, data.canAfford,
                    data.buttonText, data.action, menuRows.Count, data.lockedText);
                menuRows.Add(row);
            }
        }

        private static bool AreToolPrerequisitesMet(ProgressionManager pm, ToolDef tool)
        {
            if (tool.requiredUpgradeIds == null) return true;
            foreach (var requiredId in tool.requiredUpgradeIds)
            {
                if (!pm.IsPurchased(requiredId)) return false;
            }
            return true;
        }

        private void RefreshTrainingRows(ProgressionManager pm, double money)
        {
            if (pm.content.trainingCourses == null) return;

            var blockedRows = new List<(string key, string label, string price, bool locked, bool canAfford,
                string buttonText, string lockedText, UnityEngine.Events.UnityAction action)>();

            foreach (var training in pm.content.trainingCourses)
            {
                if (training == null) continue;

                if (pm.IsTrainingCompleted(training.id))
                {
                    var completedRow = CreateActionRow($"Training_{training.id}", training.name, "—", true, false,
                        "Se former", null, menuRows.Count, "Validée");
                    menuRows.Add(completedRow);
                    continue;
                }

                bool prerequisitesMet = AreTrainingPrerequisitesMet(pm, training);
                string price = FormatMoney(training.cost);
                if (!prerequisitesMet)
                {
                    blockedRows.Add(($"Training_{training.id}", training.name, price, true, false,
                        "Se former", "Bloqué", null));
                    continue;
                }

                bool canAfford = pm.CanStartTraining(training.id);
                var row = CreateActionRow($"Training_{training.id}", training.name, price, false, canAfford,
                    "Se former", () => pm.CompleteTraining(training.id), menuRows.Count);
                menuRows.Add(row);
            }

            foreach (var data in blockedRows)
            {
                var row = CreateActionRow(data.key, data.label, data.price, data.locked, data.canAfford,
                    data.buttonText, data.action, menuRows.Count, data.lockedText);
                menuRows.Add(row);
            }
        }

        private static bool AreTrainingPrerequisitesMet(ProgressionManager pm, TrainingDef training)
        {
            if (training.requiredTrainingIds == null) return true;
            foreach (var requiredId in training.requiredTrainingIds)
            {
                if (!pm.IsTrainingCompleted(requiredId)) return false;
            }
            return true;
        }

        private void RefreshMachineRows(ProgressionManager pm, double money)
        {
            if (pm.content.machines == null) return;
            foreach (var machine in pm.content.machines)
            {
                if (machine == null) continue;
                if (pm.IsPurchased(machine.id))
                {
                    menuRows.Add(CreateActionRow($"Machine_{machine.id}", machine.name, "—", true, false,
                        "Acheter", null, menuRows.Count, "Installée"));
                    continue;
                }

                bool prerequisitesMet = machine.requiredUpgradeIds == null;
                if (prerequisitesMet)
                {
                    foreach (var requiredId in machine.requiredUpgradeIds ?? new string[0])
                    {
                        if (!pm.IsPurchased(requiredId))
                        {
                            prerequisitesMet = false;
                            break;
                        }
                    }
                }

                bool canAfford = prerequisitesMet && pm.CanPurchaseMachine(machine.id);
                menuRows.Add(CreateActionRow($"Machine_{machine.id}", machine.name,
                    FormatMoney(machine.cost), !prerequisitesMet, canAfford, "Acheter",
                    prerequisitesMet ? (UnityEngine.Events.UnityAction)(() => pm.PurchaseMachine(machine.id)) : null,
                    menuRows.Count, "Pré requis"));
            }
        }

        private void RefreshContractRows(ProgressionManager pm)
        {
            if (pm.content.contracts == null) return;
            foreach (var contract in pm.content.contracts)
            {
                if (contract == null) continue;
                if (pm.IsContractCompleted(contract.id))
                {
                    menuRows.Add(CreateActionRow($"Contract_{contract.id}", contract.title, "—", true, false,
                        "Accepter", null, menuRows.Count, "Terminé"));
                    continue;
                }

                if (pm.IsContractActive(contract.id))
                {
                    string category = contract.anyCategory ? "toutes catégories" : contract.requiredCategory.ToString();
                    string progress = $"{pm.GetContractProgress(contract.id)}/{contract.requiredRepairs} · {pm.GetContractRemainingSeconds(contract.id):F0}s · {category}";
                    menuRows.Add(CreateActionRow($"Contract_{contract.id}", contract.title, progress, true, false,
                        "Accepter", null, menuRows.Count, "En cours"));
                    continue;
                }

                bool available = pm.CanStartContract(contract.id);
                menuRows.Add(CreateActionRow($"Contract_{contract.id}", contract.title,
                    FormatMoney(contract.financialReward), !available, available, "Accepter",
                    available ? (UnityEngine.Events.UnityAction)(() => pm.StartContract(contract.id)) : null,
                    menuRows.Count, "Verrouillé"));
            }
        }

        private void RefreshShopRows(ProgressionManager pm, double money)
        {
            var next = pm.GetNextShopLevel();
            if (next == null) return;

            bool canUpgrade = pm.CanUpgradeShop();
            var room = pm.GetRoomUnlockedAtShopLevel(pm.CurrentShopLevelIndex + 1);
            string label = room != null
                ? $"{next.name} · débloque {room.displayName}"
                : $"{next.name} · {next.maxWorkbenches} établis · {next.maxTechnicians} techs";
            string price = $"Rép. {next.reputationRequired} | {FormatMoney(next.cost)}";
            var row = CreateActionRow("Shop_Next", label, price, false, canUpgrade,
                "AMÉLIORER", () => pm.UpgradeShop(), menuRows.Count);
            menuRows.Add(row);
        }

        private void RefreshRoomTabNotice(ProgressionManager pm)
        {
            var row = CreateActionRow(
                "RoomManagementNotice",
                "Améliorations des pièces",
                "Sélectionnez une pièce dans le monde",
                true,
                false,
                "OUVRIR",
                null,
                menuRows.Count,
                "Touchez une pièce");
            menuRows.Add(row);
        }

        private void RefreshWorkbenchRows(ProgressionManager pm, double money)
        {
            bool capacityReached = pm.GetWorkbenchCount() >= pm.GetMaxWorkbenches();
            var rows = new List<(string key, string label, string price, bool locked, bool canAfford,
                string buttonText, string lockedText, UnityEngine.Events.UnityAction action)>();
            var blockedPurchase = default((string key, string label, string price, bool locked, bool canAfford,
                string buttonText, string lockedText, UnityEngine.Events.UnityAction action));
            bool hasBlockedPurchase = false;
            var nextFreeSlot = pm.GetNextFreeSlot();

            if (pm.content.workbenchSlots != null)
            {
                foreach (var slot in pm.content.workbenchSlots)
                {
                    if (slot == null) continue;

                    if (pm.IsWorkbenchOwned(slot.id))
                    {
                        if (pm.IsWorkbenchMaxLevel(slot.id))
                        {
                            var tier = pm.GetWorkbenchTier(slot.id);
                            string tierName = tier != null ? tier.name : "Niveau max";
                            rows.Add((
                                $"Max_{slot.id}",
                                $"Établi {slot.id} ({tierName})",
                                "—",
                                true,
                                false,
                                "Améliorer",
                                "Niveau max",
                                null));
                            continue;
                        }

                        var upTarget = InspectionTarget.ForUpgrade(pm, slot.id, slot);
                        if (upTarget == null) continue;
                        rows.Add((
                            $"Upgrade_{upTarget.benchId}",
                            $"Améliorer {upTarget.benchId} → {upTarget.tier.name}",
                            FormatMoney(upTarget.cost),
                            false,
                            money >= upTarget.cost,
                            "Améliorer",
                            "Bloqué",
                            () => pm.UpgradeWorkbench(upTarget.benchId)));
                        continue;
                    }

                    if (nextFreeSlot == null || slot.id != nextFreeSlot.id) continue;
                    var buyTarget = InspectionTarget.ForPurchase(pm, slot);
                    if (buyTarget == null) continue;

                    var purchaseRow = (
                        "Buy_Workbench",
                        "Nouvel établi basique",
                        FormatMoney(buyTarget.cost),
                        capacityReached,
                        money >= buyTarget.cost,
                        "Acheter",
                        "Bloqué",
                        capacityReached ? null : (UnityEngine.Events.UnityAction)(() => pm.PurchaseWorkbench()));

                    if (capacityReached)
                    {
                        blockedPurchase = purchaseRow;
                        hasBlockedPurchase = true;
                    }
                    else
                    {
                        rows.Add(purchaseRow);
                    }
                }
            }

            if (hasBlockedPurchase)
                rows.Add(blockedPurchase);

            for (int i = 0; i < rows.Count; i++)
            {
                var data = rows[i];
                var row = CreateActionRow(data.key, data.label, data.price, data.locked, data.canAfford,
                    data.buttonText, data.action, i, data.lockedText);
                menuRows.Add(row);
            }
        }

        private void RefreshEmployeeRows(ProgressionManager pm, double money)
        {
            int rowIndex = 0;
            int totalHired = pm.GetHiredTechnicianCount();

            // x rows: one per physically employed employee (one technician per bench).
            // Each row advances that employee one step in the chain
            // (Stagiaire → Technicien → Junior → Senior); at the last role the row
            // becomes the level-up, then a « Niveau max » lock.
            var em = EmployeeManager.Instance;
            if (em != null)
            {
                foreach (var employee in em.GetHiredEmployees())
                {
                    if (employee == null || employee.roleType == EmployeeRoleType.Cashier) continue;
                    var role = pm.GetEmployeeRole(employee);
                    if (role == null) continue;
                    string roleId = role.id;
                    string capturedId = employee.id;

                    var next = pm.GetNextTechnicianRole(roleId);
                    if (next != null)
                    {
                        string label = $"{employee.employeeName} ({role.roleName}) → {next.roleName}";
                        string capturedRole = next.id;
                        var row = CreateActionRow($"Promo_{employee.id}", label, FormatMoney(next.promotionCost),
                            false, money >= next.promotionCost, "Promouvoir",
                            () => pm.PromoteTechnician(capturedRole, capturedId), rowIndex);
                        menuRows.Add(row);
                        rowIndex++;
                    }
                    else if (employee.level < pm.GetTechnicianMaxLevel(roleId))
                    {
                        int cost = pm.GetTechnicianLevelUpCost(roleId, capturedId);
                        string label = $"{employee.employeeName} ({role.roleName}) Niv {employee.level} → {employee.level + 1}";
                        string capturedRole = roleId;
                        var row = CreateActionRow($"LvlUp_{employee.id}", label, FormatMoney(cost), false, money >= cost,
                            "Améliorer", () => pm.UpgradeTechnician(capturedRole, capturedId), rowIndex);
                        menuRows.Add(row);
                        rowIndex++;
                    }
                    else
                    {
                        var maxRow = CreateActionRow($"Max_{employee.id}",
                            $"{employee.employeeName} ({role.roleName}) Niv {employee.level}",
                            "—", true, false, "Améliorer", null, rowIndex, "Niveau max");
                        menuRows.Add(maxRow);
                        rowIndex++;
                    }
                }
            }

            // +1 row: the next hire (base role). « Bloqué » only when it is physically
            // impossible — all benches occupied (no "place physique") or technician cap reached.
            var baseRole = pm.GetHireableTechnicianRole();
            if (baseRole != null)
            {
                bool maxTechs = totalHired >= pm.GetMaxTechnicians();
                bool noEmptyBench = totalHired >= pm.GetWorkbenchCount();
                bool locked = maxTechs || noEmptyBench;
                string label = totalHired > 0 ? $"Embaucher un {baseRole.roleName}" : baseRole.roleName;
                var hireRow = CreateActionRow("Hire_Next", label, FormatMoney(baseRole.hiringCost), locked,
                    money >= baseRole.hiringCost, "Embaucher", () => pm.HireTechnician(baseRole.id), rowIndex);
                menuRows.Add(hireRow);
                rowIndex++;
            }

            // ── Réception / caissiers ─────────────────────────────────
            var nextDesk = pm.GetNextCashDeskLevel();
            if (nextDesk != null)
            {
                string deskLabel = $"Réception → {nextDesk.name} · {nextDesk.maxCashiers} caissier(s)";
                string deskPrice = $"Rép. {nextDesk.reputationRequired} | {FormatMoney(nextDesk.cost)}";
                var deskRow = CreateActionRow("CashDesk_Next", deskLabel, deskPrice, false,
                    pm.CanUpgradeCashDesk(), "Améliorer", () => pm.UpgradeCashDesk(), rowIndex);
                menuRows.Add(deskRow);
                rowIndex++;
            }

            if (em != null)
            {
                foreach (var employee in em.GetHiredEmployees())
                {
                    if (employee == null || employee.roleType != EmployeeRoleType.Cashier) continue;
                    var role = pm.GetCashierEmployeeRole(employee);
                    if (role == null) continue;
                    string roleId = role.id;
                    string capturedId = employee.id;

                    var next = pm.GetNextCashierRole(roleId);
                    if (next != null)
                    {
                        string label = $"{employee.employeeName} ({role.roleName}) → {next.roleName}";
                        string capturedRole = next.id;
                        var row = CreateActionRow($"CashierPromo_{employee.id}", label, FormatMoney(next.promotionCost),
                            false, money >= next.promotionCost, "Promouvoir",
                            () => pm.PromoteCashier(capturedRole, capturedId), rowIndex);
                        menuRows.Add(row);
                        rowIndex++;
                    }
                    else if (employee.level < pm.GetCashierMaxLevel(roleId))
                    {
                        int cost = pm.GetCashierLevelUpCost(roleId, capturedId);
                        string label = $"{employee.employeeName} ({role.roleName}) Niv {employee.level} → {employee.level + 1}";
                        string capturedRole = roleId;
                        var row = CreateActionRow($"CashierLvlUp_{employee.id}", label, FormatMoney(cost), false, money >= cost,
                            "Améliorer", () => pm.UpgradeCashier(capturedRole, capturedId), rowIndex);
                        menuRows.Add(row);
                        rowIndex++;
                    }
                    else
                    {
                        var maxRow = CreateActionRow($"CashierMax_{employee.id}",
                            $"{employee.employeeName} ({role.roleName}) Niv {employee.level}",
                            "—", true, false, "Améliorer", null, rowIndex, "Niveau max");
                        menuRows.Add(maxRow);
                        rowIndex++;
                    }
                }
            }

            var cashierBaseRole = pm.GetHireableCashierRole();
            if (cashierBaseRole != null)
            {
                bool maxCashiers = pm.GetHiredCashierCount() >= pm.GetMaxCashiers();
                bool locked = maxCashiers;
                string label = $"Embaucher un {cashierBaseRole.roleName}";
                var cashierHireRow = CreateActionRow("CashierHire_Next", label, FormatMoney(cashierBaseRole.hiringCost), locked,
                    money >= cashierBaseRole.hiringCost, "Embaucher", () => pm.HireCashier(cashierBaseRole.id), rowIndex);
                menuRows.Add(cashierHireRow);
                rowIndex++;
            }
        }

        private GameObject CreateRowBase(string name, int index)
        {
            var row = new GameObject(name, typeof(RectTransform));
            row.transform.SetParent(menuPanel.transform, false);
            var rt = row.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 1);
            rt.anchorMax = new Vector2(0.5f, 1);
            rt.pivot = new Vector2(0.5f, 1);
            rt.anchoredPosition = new Vector2(0, -TabBarHeight - 12 - index * 48);
            rt.sizeDelta = new Vector2(620, 44);
            return row;
        }

        private GameObject CreateActionRow(string rowName, string label, string price, bool locked, bool canAfford,
            string buttonText, UnityEngine.Events.UnityAction onClick, int index, string lockedText = "Bloqué")
        {
            var row = CreateRowBase(rowName, index);

            var nameLabel = MakeLabel(row, "Label", new Vector2(-180, 0), new Vector2(260, 30));
            nameLabel.text = label;
            nameLabel.fontSize = 13;
            nameLabel.alignment = TextAlignmentOptions.Left;

            var priceLabel = MakeLabel(row, "Price", new Vector2(70, 0), new Vector2(90, 30));
            priceLabel.text = price;
            priceLabel.fontSize = 13;
            priceLabel.color = AccentGold;
            priceLabel.alignment = TextAlignmentOptions.Left;

            if (locked)
            {
                nameLabel.color = new Color(0.62f, 0.62f, 0.66f);
                priceLabel.color = new Color(0.62f, 0.62f, 0.66f);
                MakeLockedLabel(row, "Locked", new Vector2(220, 0), new Vector2(180, 36), lockedText);
                return row;
            }

            MakeButton(row, "Action", new Vector2(220, 0), new Vector2(180, 36),
                canAfford ? ActiveTabColor : InactiveTabColor,
                buttonText, () => ArmAction(rowName, label, price, buttonText, canAfford, onClick));
            var labelGo = row.transform.Find("Action").GetComponentInChildren<TextMeshProUGUI>();
            if (labelGo != null) labelGo.fontSize = 11;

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
            tmp.alignment = TextAlignmentOptions.Left;
            var font = Resources.Load<TMP_FontAsset>("Fonts & Materials/LiberationSans SDF");
            if (font != null) tmp.font = font;
            return tmp;
        }

        private TextMeshProUGUI MakeLockedLabel(GameObject parent, string name, Vector2 pos, Vector2 size, string text = "Bloqué")
        {
            var label = MakeLabel(parent, name, pos, size);
            label.text = text;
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

using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Systems;

namespace ElectronicsRepairTycoon.UI
{
    public enum ProgressionTab
    {
        Shop,
        Workbenches,
        Technicians,
        Training,
        Tools,
        Machines,
        Reception,
        Contracts,
        Suppliers,
        Decorations,
        Automation,
        Research,
        Stats
    }

    public class MainProgressionPanel : MonoBehaviour
    {
        private Canvas canvas;
        private GameObject panel;
        private GameObject tabBar;
        private GameObject contentArea;
        private TextMeshProUGUI moneyLabel;
        private TextMeshProUGUI repLabel;
        private TextMeshProUGUI shopLevelLabel;
        private Button toggleBtn;
        private TextMeshProUGUI newGameButtonText;
        private bool isOpen;
        private ProgressionTab activeTab = ProgressionTab.Shop;
        private Dictionary<ProgressionTab, GameObject> tabPages = new Dictionary<ProgressionTab, GameObject>();
        private bool confirmNewGame;
        private float confirmNewGameTime;

        private static readonly string[] TabNames = {
            "Boutique", "Établis", "Techniciens", "Formation",
            "Outils", "Machines", "Accueil", "Contrats",
            "Fournisseurs", "Déco", "Auto", "Recherche", "Stats"
        };

        private void Start()
        {
            CreateCanvas();
            CreateToggleButton();
            CreateNewGameButton();
            CreatePanel();
            CreateTabBar();
            CreateContentArea();
            Refresh();

            if (ProgressionManager.Instance != null)
                ProgressionManager.Instance.OnProgressionChanged += Refresh;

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

            var go = new GameObject("ProgressionCanvas", typeof(Canvas), typeof(CanvasScaler), typeof(GraphicRaycaster));
            canvas = go.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            var scaler = go.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920, 1080);
            go.transform.SetParent(transform);
        }

        private void CreateToggleButton()
        {
            toggleBtn = new GameObject("ProgressionToggle", typeof(RectTransform)).AddComponent<Button>();
            toggleBtn.transform.SetParent(canvas.transform, false);
            var rt = toggleBtn.GetComponent<RectTransform>();
            rt.anchoredPosition = new Vector2(120, -480);
            rt.sizeDelta = new Vector2(160, 40);

            var img = toggleBtn.gameObject.AddComponent<Image>();
            img.color = new Color(0.2f, 0.7f, 0.3f);

            var txt = MakeLabel(toggleBtn.gameObject, "Label", new Vector2(0, 0), new Vector2(160, 40));
            txt.text = "\u25B2 PROGRESSION \u25B2";
            txt.fontSize = 14;
            txt.alignment = TextAlignmentOptions.Center;
            txt.color = Color.white;

            toggleBtn.onClick.AddListener(Toggle);
        }

        private void CreateNewGameButton()
        {
            var newGameBtn = new GameObject("NewGameButton", typeof(RectTransform)).AddComponent<Button>();
            newGameBtn.transform.SetParent(canvas.transform, false);
            var rt = newGameBtn.GetComponent<RectTransform>();
            rt.anchoredPosition = new Vector2(290, -480);
            rt.sizeDelta = new Vector2(160, 40);

            var img = newGameBtn.gameObject.AddComponent<Image>();
            img.color = new Color(0.7f, 0.2f, 0.15f);

            newGameButtonText = MakeLabel(newGameBtn.gameObject, "Label", new Vector2(0, 0), new Vector2(160, 40));
            newGameButtonText.text = "NOUVELLE PARTIE";
            newGameButtonText.fontSize = 14;
            newGameButtonText.alignment = TextAlignmentOptions.Center;
            newGameButtonText.color = Color.white;

            newGameBtn.onClick.AddListener(OnNewGameClicked);
        }

        private void Update()
        {
            if (confirmNewGame && Time.time - confirmNewGameTime > 3f)
            {
                confirmNewGame = false;
                if (newGameButtonText != null)
                    newGameButtonText.text = "NOUVELLE PARTIE";
            }
        }

        private void OnNewGameClicked()
        {
            if (!confirmNewGame)
            {
                confirmNewGame = true;
                confirmNewGameTime = Time.time;
                if (newGameButtonText != null)
                    newGameButtonText.text = "CONFIRMER ?";
                return;
            }

            confirmNewGame = false;
            var restarter = new GameObject("NewGameRestarter");
            restarter.AddComponent<NewGameRestarter>().Run();
        }

        private void CreatePanel()
        {
            panel = new GameObject("MainPanel", typeof(RectTransform), typeof(Image));
            panel.transform.SetParent(canvas.transform, false);
            var rt = panel.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0.5f, 0.5f);
            rt.anchorMax = new Vector2(0.5f, 0.5f);
            rt.sizeDelta = new Vector2(900, 650);
            rt.anchoredPosition = Vector2.zero;

            var bg = panel.GetComponent<Image>();
            bg.color = new Color(0.06f, 0.06f, 0.08f, 0.97f);

            panel.SetActive(false);
        }

        private void CreateTabBar()
        {
            tabBar = new GameObject("TabBar", typeof(RectTransform));
            tabBar.transform.SetParent(panel.transform, false);
            var rt = tabBar.GetComponent<RectTransform>();
            rt.anchorMin = Vector2.zero;
            rt.anchorMax = new Vector2(1, 1);
            rt.offsetMin = new Vector2(0, 570);
            rt.offsetMax = new Vector2(0, 0);

            var headerGroup = new GameObject("HeaderGroup", typeof(RectTransform));
            headerGroup.transform.SetParent(panel.transform, false);
            var hRt = headerGroup.GetComponent<RectTransform>();
            hRt.anchorMin = Vector2.zero;
            hRt.anchorMax = new Vector2(1, 1);
            hRt.offsetMin = new Vector2(10, 600);
            hRt.offsetMax = new Vector2(-10, 0);

            shopLevelLabel = MakeLabel(headerGroup, "ShopLevel", new Vector2(0, 25), new Vector2(300, 25));
            shopLevelLabel.fontSize = 14;
            shopLevelLabel.alignment = TextAlignmentOptions.Left;

            moneyLabel = MakeLabel(headerGroup, "Money", new Vector2(350, 25), new Vector2(250, 25));
            moneyLabel.fontSize = 14;
            moneyLabel.alignment = TextAlignmentOptions.Left;

            repLabel = MakeLabel(headerGroup, "Rep", new Vector2(600, 25), new Vector2(250, 25));
            repLabel.fontSize = 14;
            repLabel.alignment = TextAlignmentOptions.Left;

            float tabWidth = 900f / TabNames.Length;
            for (int i = 0; i < TabNames.Length; i++)
            {
                var tabIdx = i;
                var tabBtn = new GameObject($"Tab_{TabNames[i]}", typeof(RectTransform)).AddComponent<Button>();
                tabBtn.transform.SetParent(tabBar.transform, false);
                var tRt = tabBtn.GetComponent<RectTransform>();
                tRt.anchorMin = new Vector2(0, 1);
                tRt.anchorMax = new Vector2(0, 1);
                tRt.sizeDelta = new Vector2(tabWidth - 2, 28);
                tRt.anchoredPosition = new Vector2(i * tabWidth + 1, -2);

                var img = tabBtn.gameObject.AddComponent<Image>();
                img.color = new Color(0.15f, 0.15f, 0.17f);

                var txt = MakeLabel(tabBtn.gameObject, "Label", new Vector2(0, 0), new Vector2(tabWidth - 2, 28));
                txt.text = TabNames[i];
                txt.fontSize = 10;
                txt.alignment = TextAlignmentOptions.Center;

                var capturedTab = (ProgressionTab)i;
                tabBtn.onClick.AddListener(() => SwitchTab(capturedTab));
            }
        }

        private void CreateContentArea()
        {
            contentArea = new GameObject("ContentArea", typeof(RectTransform));
            contentArea.transform.SetParent(panel.transform, false);
            var rt = contentArea.GetComponent<RectTransform>();
            rt.anchorMin = Vector2.zero;
            rt.anchorMax = Vector2.one;
            rt.offsetMin = new Vector2(10, 10);
            rt.offsetMax = new Vector2(-10, -60);
        }

        public void Toggle()
        {
            isOpen = !isOpen;
            panel.SetActive(isOpen);
            if (isOpen) Refresh();
        }

        private void SwitchTab(ProgressionTab tab)
        {
            activeTab = tab;
            Refresh();
        }

        private void Refresh()
        {
            if (contentArea == null) return;

            foreach (Transform child in contentArea.transform)
                Destroy(child.gameObject);

            var pm = ProgressionManager.Instance;
            var mm = MoneyManager.Instance;

            if (shopLevelLabel != null && pm != null)
            {
                var level = pm.CurrentShopLevel;
                shopLevelLabel.text = level != null ? $"<b>{level.name}</b>" : "";
            }
            if (moneyLabel != null)
                moneyLabel.text = mm != null ? $"<b>Fonds:</b> {Format(mm.Money)}" : "";
            if (repLabel != null)
                repLabel.text = mm != null ? $"<b>Réputation:</b> {mm.Reputation:F1}" : "";

            switch (activeTab)
            {
                case ProgressionTab.Shop: RenderShopTab(); break;
                case ProgressionTab.Workbenches: RenderWorkbenchesTab(); break;
                case ProgressionTab.Technicians: RenderTechniciansTab(); break;
                case ProgressionTab.Training: RenderTrainingTab(); break;
                case ProgressionTab.Tools: RenderToolsTab(); break;
                case ProgressionTab.Machines: RenderMachinesTab(); break;
                case ProgressionTab.Reception: RenderReceptionTab(); break;
                case ProgressionTab.Contracts: RenderContractsTab(); break;
                case ProgressionTab.Suppliers: RenderSuppliersTab(); break;
                case ProgressionTab.Decorations: RenderDecorationsTab(); break;
                case ProgressionTab.Automation: RenderAutomationTab(); break;
                case ProgressionTab.Research: RenderResearchTab(); break;
                case ProgressionTab.Stats: RenderStatsTab(); break;
            }
        }

        #region Tab Renderers

        private void RenderShopTab()
        {
            var pm = ProgressionManager.Instance;
            var mm = MoneyManager.Instance;
            if (pm?.content == null) { MakeBigLabel("Données de progression manquantes"); return; }

            MakeTitle("Évolution du Magasin");
            MakeDesc("Chaque niveau agrandit votre atelier et débloque de nouvelles capacités.");

            float y = 80;
            for (int i = 0; i < pm.content.shopLevels.Count; i++)
            {
                var level = pm.content.shopLevels[i];
                bool isCurrent = i == pm.CurrentShopLevelIndex;
                bool isNext = i == pm.CurrentShopLevelIndex + 1;
                bool isOwned = i <= pm.CurrentShopLevelIndex;
                bool canAfford = mm != null && mm.Money >= level.cost && mm.Reputation >= level.reputationRequired;

                var entry = CreateBaseEntry(level.id, contentArea, y, 80);
                y += 85;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                nameText.text = isCurrent
                    ? $"<b><color=#4ADE80>{level.name}</color> <color=#888>(actuel)</color></b>"
                    : $"<b>{level.name}</b>";

                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
                string info = $"Établis: {level.maxWorkbenches} | Techniciens: {level.maxTechnicians} | Stock: {level.maxStockSize}";
                descText.text = isNext ? $"{level.description}\n{info}" : info;

                var costLabel = CreateCostLabel(entry, level.cost, isOwned);
                if (costLabel != null)
                {
                    costLabel.text = isOwned ? "ACQUIS" : $"Rép: {level.reputationRequired} | {Format(level.cost)}";
                    costLabel.color = isOwned ? new Color(0.3f, 0.8f, 0.3f) : (canAfford ? Color.white : new Color(1f, 0.3f, 0.3f));
                }

                if (isNext)
                {
                    CreateBuyButton(entry, "Acheter", canAfford, () =>
                    {
                        if (pm.UpgradeShop()) Refresh();
                    });
                }
            }
        }

        private void RenderWorkbenchesTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Établis");
            MakeDesc($"Établis achetés: {pm.GetWorkbenchCount()} / {pm.GetMaxWorkbenches()}");

            float y = 80;
            foreach (var slot in pm.content.workbenchSlots)
            {
                if (slot == null) continue;
                bool owned = pm.IsWorkbenchOwned(slot.id);
                bool slotAvailable = pm.GetWorkbenchCount() < pm.GetMaxWorkbenches();

                var entry = CreateBaseEntry(slot.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();

                if (owned)
                {
                    var tier = pm.GetWorkbenchTier(slot.id);
                    var next = pm.GetNextWorkbenchTier(slot.id);
                    nameText.text = tier != null
                        ? $"<b>{tier.name}</b> <color=#4ADE80>ACTIF</color>"
                        : $"<b>{slot.id}</b> <color=#4ADE80>ACTIF</color>";

                    if (next != null)
                    {
                        string bonus = $"<color=#FFD700>Vitesse: +{(next.speedMultiplier - 1) * 100:F0}% | Qualité: +{(next.qualityMultiplier - 1) * 100:F0}%</color>";
                        descText.text = tier != null
                            ? $"{tier.description}\nProchain palier : <b>{next.name}</b> ({Format(next.cost)})\n{bonus}"
                            : $"Prochain palier : <b>{next.name}</b> ({Format(next.cost)})\n{bonus}";

                        bool canUpgrade = pm.CanUpgradeWorkbench(slot.id);
                        CreateCostLabel(entry, next.cost, !canUpgrade);
                        CreateBuyButton(entry, "Améliorer", canUpgrade, () =>
                        {
                            if (pm.UpgradeWorkbench(slot.id)) Refresh();
                        });
                    }
                    else
                    {
                        descText.text = tier != null
                            ? $"{tier.description}\n<color=#888>Niveau maximum atteint.</color>"
                            : "<color=#888>Niveau maximum atteint.</color>";
                    }
                }
                else
                {
                    var basic = pm.content.workbenchTiers.Count > 0 ? pm.content.workbenchTiers[0] : null;
                    string baseName = basic != null ? basic.name : "Établi Basique";
                    nameText.text = $"<b>{baseName}</b>";

                    if (slotAvailable)
                    {
                        bool canBuy = pm.CanPurchaseWorkbench();
                        descText.text = $"Nouvel établi (niveau Basique). Prix : {Format(pm.GetNewWorkbenchCost())}";
                        CreateCostLabel(entry, pm.GetNewWorkbenchCost(), !canBuy);
                        CreateBuyButton(entry, "Acheter", canBuy, () =>
                        {
                            if (pm.PurchaseWorkbench()) Refresh();
                        });
                    }
                    else
                    {
                        descText.text = "Emplacement indisponible : agrandissez l'atelier.";
                    }
                }
            }
        }

        private void RenderTechniciansTab()
        {
            var pm = ProgressionManager.Instance;
            var em = EmployeeManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Recrutement de Techniciens");
            MakeDesc($"Établis: {pm.GetWorkbenchCount()} | Techniciens: {pm.GetHiredTechnicianCount()} / {pm.GetMaxTechnicians()}");

            float y = 80;
            foreach (var role in pm.content.technicianRoles)
            {
                bool upgradeOnly = !string.IsNullOrEmpty(role.promoteFromId);
                bool promoted = pm.IsTechnicianPromoted(role.id);
                bool hired = pm.IsTechnicianHired(role.id);

                var entry = CreateBaseEntry(role.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();

                if (upgradeOnly)
                {
                    string stats = $"<color=#888>Salaire: {Format(role.promotionDailyWage)}/jour | Vitesse: {role.baseSpeed * 100:F0}% | Qualité: {role.baseQuality * 100:F0}%</color>";
                    if (promoted)
                    {
                        var emp = pm.GetTechnicianEmployee(role.id);
                        string liveStats = emp != null
                            ? $"<color=#888>Niveau: {emp.level} | Salaire: {Format(emp.dailyWage)}/jour | Vitesse: {emp.speedMultiplier * 100:F0}% | Qualité: {emp.qualityBonus * 100:F0}%</color>"
                            : stats;
                        nameText.text = $"<b>{role.roleName}</b> <color=#4ADE80>AMÉLIORÉ</color>";
                        descText.text = $"{role.description}\n{liveStats}";
                        AddLevelUpButton(entry, pm, role);
                    }
                    else
                    {
                        nameText.text = $"<b>{role.roleName}</b> <color=#FBBF24>PROMOTION</color>";
                        bool internHired = pm.IsTechnicianHired(role.promoteFromId);
                        string req = internHired ? "" : "\n<color=#F87171>Requiert un stagiaire embauché</color>";
                        descText.text = $"{role.description}\n{stats}{req}";

                        if (internHired)
                        {
                            bool canPromote = pm.CanPromoteTechnician(role.id);
                            var costLabel = CreateCostLabel(entry, role.promotionCost, !canPromote);
                            if (costLabel != null)
                            {
                                costLabel.text = $"Promotion: {Format(role.promotionCost)}";
                                costLabel.color = canPromote ? Color.white : new Color(1f, 0.3f, 0.3f);
                            }
                            CreateBuyButton(entry, "Améliorer", canPromote, () =>
                            {
                                if (pm.PromoteTechnician(role.id))
                                {
                                    var fx = FindAnyObjectByType<WorkshopEffects>();
                                    if (fx != null) fx.ShowStars(transform.position + new Vector3(0, 1, 0));
                                    Refresh();
                                }
                            });
                        }
                    }
                    continue;
                }

                int hiredCount = pm.GetHiredTechnicianCount(role.id);
                bool canHire = pm.CanHireTechnician(role.id);
                bool atCapacity = !canHire && pm.GetHiredTechnicianCount() >= pm.GetMaxTechnicians();
                bool noFreeBench = !canHire && pm.GetHiredTechnicianCount() >= pm.GetWorkbenchCount();

                nameText.text = hired
                    ? $"<b>{role.roleName}</b> <color=#4ADE80>EMBAUCHÉ ({hiredCount})</color>"
                    : $"<b>{role.roleName}</b>";

                double wage = role.dailyWage;
                float speed = role.baseSpeed;
                float quality = role.baseQuality;
                int level = 1;
                if (em != null)
                {
                    var emp = pm.GetTechnicianEmployee(role.id);
                    if (emp != null)
                    {
                        wage = emp.dailyWage;
                        speed = emp.speedMultiplier;
                        quality = emp.qualityBonus;
                        level = emp.level;
                    }
                }

                string assignmentText = "";
                if (hired && em != null)
                {
                    var assignedEmployee = pm.GetTechnicianEmployee(role.id);
                    string assignedBenchId = assignedEmployee != null
                        ? em.GetBenchAssignedToEmployee(assignedEmployee.id)
                        : null;
                    assignmentText = string.IsNullOrEmpty(assignedBenchId)
                        ? "<color=#FBBF24>Non assigné</color>"
                        : $"Assigné à : <color=#60A5FA>{assignedBenchId}</color>";
                }
                descText.text = $"{role.description}\n<color=#888>Niveau: {level} | Salaire: {Format(wage)}/jour | Spécialité: {role.specialization} | Vitesse: {speed * 100:F0}% | Qualité: {quality * 100:F0}%</color>\n{assignmentText}";

                if (canHire)
                {
                    var costLabel = CreateCostLabel(entry, role.hiringCost, false);
                    costLabel.text = hired
                        ? $"Encore : {Format(role.hiringCost)}"
                        : Format(role.hiringCost);
                    CreateBuyButton(entry, "Embaucher", true, () =>
                    {
                        if (pm.HireTechnician(role.id))
                        {
                            Refresh();
                        }
                    });
                }
                else if (atCapacity || noFreeBench)
                {
                    var costLabel = CreateCostLabel(entry, role.hiringCost, true);
                    costLabel.text = atCapacity ? "SLOT PLEIN" : "PAS D'ÉTABLI LIBRE";
                }
                if (hired && em != null)
                {
                    foreach (var employee in em.GetHiredEmployees())
                    {
                        if (employee == null) continue;
                        bool sameRole = employee.roleId == role.id ||
                            (string.IsNullOrEmpty(employee.roleId) && employee.id == role.id);
                        if (sameRole)
                            RenderHiredTechnicianRow(pm, role, employee, ref y);
                    }
                }
            }
        }

        private void RenderHiredTechnicianRow(ProgressionManager pm, TechnicianRoleDef role, EmployeeData employee, ref float y)
        {
            var entry = CreateBaseEntry($"employee_{employee.id}", contentArea, y, 58);
            y += 63;

            var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
            nameText.text = $"<b>{employee.employeeName}</b> <color=#60A5FA>{employee.id}</color>";

            var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
            string assignedBenchId = EmployeeManager.Instance?.GetBenchAssignedToEmployee(employee.id);
            descText.text = $"Niveau: {employee.level} | Salaire: {Format(employee.dailyWage)}/jour | " +
                $"<color=#888>Établi: {(string.IsNullOrEmpty(assignedBenchId) ? "Non assigné" : assignedBenchId)}</color>";

            AddLevelUpButton(entry, pm, role, employee.id);
        }

        private void AddLevelUpButton(GameObject entry, ProgressionManager pm, TechnicianRoleDef role)
        {
            var emp = pm.GetTechnicianEmployee(role.id);
            if (emp != null)
                AddLevelUpButton(entry, pm, role, emp.id);
        }

        private void AddLevelUpButton(GameObject entry, ProgressionManager pm, TechnicianRoleDef role, string employeeId)
        {
            var emp = pm.GetTechnicianEmployeeById(employeeId);
            if (emp == null) return;

            int maxLevel = pm.GetTechnicianMaxLevel(role.id);
            if (emp.level >= maxLevel)
            {
                var maxLabel = MakeLabel(entry, "LevelMax", new Vector2(470, 20), new Vector2(150, 25));
                maxLabel.text = "NIVEAU MAX";
                maxLabel.fontSize = 12;
                maxLabel.color = new Color(0.6f, 0.6f, 0.6f);
                maxLabel.alignment = TextAlignmentOptions.Left;
                return;
            }

            int cost = pm.GetTechnicianLevelUpCost(role.id, employeeId);
            bool canUpgrade = pm.CanUpgradeTechnician(role.id, employeeId);

            var costLabel = CreateCostLabel(entry, cost, !canUpgrade);
            costLabel.text = $"Niv {emp.level} → {emp.level + 1}: {Format(cost)}";
            CreateBuyButton(entry, "Améliorer", canUpgrade, () =>
            {
                if (pm.UpgradeTechnician(role.id, employeeId))
                {
                    var fx = FindAnyObjectByType<WorkshopEffects>();
                    if (fx != null) fx.ShowStars(transform.position + new Vector3(0, 1, 0));
                    Refresh();
                }
            });
        }

        private void RenderTrainingTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Formations");
            MakeDesc("Les formations débloquent de nouveaux appareils et améliorent vos techniciens.");

            float y = 80;
            foreach (var training in pm.content.trainingCourses)
            {
                bool done = pm.IsTrainingCompleted(training.id);
                bool canStart = pm.CanStartTraining(training.id);

                var entry = CreateBaseEntry(training.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                nameText.text = done
                    ? $"<b>{training.name}</b> <color=#4ADE80>VALIDÉ</color>"
                    : $"<b>{training.name}</b>";

                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
                string bonus = "";
                if (training.speedBonus > 0) bonus += $"Vitesse +{training.speedBonus * 100:F0}% ";
                if (training.qualityBonus > 0) bonus += $"Qualité +{training.qualityBonus * 100:F0}%";
                if (training.unlocksNewDevices) bonus += "\n<color=#60A5FA>Débloque de nouveaux appareils</color>";
                descText.text = $"{training.description}\n<color=#FFD700>{bonus}</color>";

                if (!done)
                {
                    var costLabel = CreateCostLabel(entry, training.cost, !canStart);
                    CreateBuyButton(entry, "Se former", canStart, () =>
                    {
                        if (pm.CompleteTraining(training.id))
                        {
                            var fx = FindAnyObjectByType<WorkshopEffects>();
                            if (fx != null) fx.ShowStars(transform.position + new Vector3(0, 1, 0));
                            Refresh();
                        }
                    });
                }
            }
        }

        private void RenderToolsTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Boutique d'Outils");
            MakeDesc("Les outils améliorent la vitesse et la qualité de vos réparations.");

            float y = 80;
            foreach (var tool in pm.content.tools)
            {
                RenderPurchasableItem(tool.id, tool.name, tool.description, tool.cost, pm.CanPurchaseTool(tool.id),
                    pm.IsPurchased(tool.id), () => pm.PurchaseTool(tool.id), ref y, tool.speedBonus, tool.qualityBonus);
            }
        }

        private void RenderMachinesTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Équipements & Machines");
            MakeDesc("Les machines débloquent des réparations complexes et améliorent votre atelier.");

            float y = 80;
            foreach (var machine in pm.content.machines)
            {
                RenderPurchasableItem(machine.id, machine.name, machine.description, machine.cost, pm.CanPurchaseMachine(machine.id),
                    pm.IsPurchased(machine.id), () => pm.PurchaseMachine(machine.id), ref y, machine.speedBonus, machine.qualityBonus);
            }
        }

        private void RenderReceptionTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Améliorations de l'Accueil");
            MakeDesc("Un meilleur accueil augmente la satisfaction et la patience des clients.");

            float y = 80;
            foreach (var recep in pm.content.receptionUpgrades)
            {
                RenderPurchasableItem(recep.id, recep.name, recep.description, recep.cost, pm.CanPurchaseReception(recep.id),
                    pm.IsPurchased(recep.id), () => pm.PurchaseReception(recep.id), ref y, 0, 0);
            }
        }

        private void RenderContractsTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Contrats");
            MakeDesc("Les contrats vous rapportent de l'argent et de la réputation.");

            float y = 80;
            foreach (var contract in pm.content.contracts)
            {
                bool completed = pm.IsContractCompleted(contract.id);
                bool canStart = pm.CanStartContract(contract.id);
                bool inProgress = pm.IsContractActive(contract.id);

                var entry = CreateBaseEntry(contract.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                if (completed)
                    nameText.text = $"<b>{contract.title}</b> <color=#4ADE80>TERMINÉ</color>";
                else if (inProgress)
                {
                    nameText.text = $"<b>{contract.title}</b> <color=#FBBF24>EN COURS</color>";
                }
                else
                    nameText.text = $"<b>{contract.title}</b>";

                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
                int progressVal = pm.GetContractProgress(contract.id);
                string progressStr = inProgress ? $"<color=#60A5FA>Progrès: {progressVal}/{contract.requiredRepairs}</color>\n" : "";
                descText.text = $"{progressStr}{contract.description}\n<color=#FFD700>Récompense: {Format(contract.financialReward)} + {contract.reputationReward}F Rép.</color>";

                if (!completed && !inProgress)
                {
                    CreateBuyButton(entry, "Démarrer", canStart, () =>
                    {
                        if (pm.StartContract(contract.id)) Refresh();
                    });
                }
            }
        }

        private void RenderSuppliersTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Fournisseurs");
            MakeDesc("Activez des fournisseurs pour obtenir de meilleures pièces et des réductions.");

            float y = 80;
            foreach (var supplier in pm.content.suppliers)
            {
                bool active = pm.IsSupplierActivated(supplier.id);
                bool canActivate = pm.CanActivateSupplier(supplier.id);

                var entry = CreateBaseEntry(supplier.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                nameText.text = active
                    ? $"<b>{supplier.name}</b> <color=#4ADE80>ACTIF</color>"
                    : $"<b>{supplier.name}</b>";

                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
                descText.text = $"{supplier.description}\n<color=#888>Remise: {supplier.discountMultiplier * 100:F0}% | Délai: x{supplier.deliveryTimeMultiplier:F1}</color>";

                if (!active)
                {
                    var costLabel = CreateCostLabel(entry, supplier.activationCost, !canActivate);
                    if (costLabel != null)
                    {
                        costLabel.text = $"Rép: {supplier.reputationRequired} | {Format(supplier.activationCost)}";
                        costLabel.color = canActivate ? Color.white : new Color(1f, 0.3f, 0.3f);
                    }
                    CreateBuyButton(entry, "Activer", canActivate, () =>
                    {
                        if (pm.ActivateSupplier(supplier.id)) Refresh();
                    });
                }
            }
        }

        private void RenderDecorationsTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Décoration");
            MakeDesc("La décoration améliore la réputation et la satisfaction des clients.");

            float y = 80;
            foreach (var deco in pm.content.decorations)
            {
                RenderPurchasableItem(deco.id, deco.name, deco.description, deco.cost, pm.CanPurchaseDecoration(deco.id),
                    pm.IsPurchased(deco.id), () => pm.PurchaseDecoration(deco.id), ref y, 0, 0);
            }
        }

        private void RenderAutomationTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Automatisation");
            MakeDesc("L'automatisation rend votre atelier plus efficace.");

            float y = 80;
            foreach (var auto in pm.content.automationUpgrades)
            {
                RenderPurchasableItem(auto.id, auto.name, auto.description, auto.cost, pm.CanPurchaseAutomation(auto.id),
                    pm.IsPurchased(auto.id), () => pm.PurchaseAutomation(auto.id), ref y, 0, 0);
            }
        }

        private void RenderResearchTab()
        {
            var pm = ProgressionManager.Instance;
            if (pm?.content == null) return;

            MakeTitle("Laboratoire de Recherche");
            MakeDesc("La recherche débloque des technologies de pointe.");

            float y = 80;
            foreach (var research in pm.content.researchProjects)
            {
                bool done = pm.IsResearchCompleted(research.id);
                bool canStart = pm.CanStartResearch(research.id);

                var entry = CreateBaseEntry(research.id, contentArea, y, 70);
                y += 75;

                var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
                nameText.text = done
                    ? $"<b>{research.name}</b> <color=#4ADE80>TERMINÉ</color>"
                    : $"<b>{research.name}</b>";

                var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
                string bonus = "";
                if (research.speedBonus > 0) bonus += $"Vitesse +{research.speedBonus * 100:F0}% ";
                if (research.qualityBonus > 0) bonus += $"Qualité +{research.qualityBonus * 100:F0}%";
                if (research.costReduction > 0) bonus += $"\n<color=#60A5FA>Réduction coûts: {research.costReduction * 100:F0}%</color>";
                descText.text = $"{research.description}\n<color=#FFD700>{bonus}</color>";

                if (!done)
                {
                    var costLabel = CreateCostLabel(entry, research.cost, !canStart);
                    CreateBuyButton(entry, "Rechercher", canStart, () =>
                    {
                        if (pm.StartResearch(research.id)) Refresh();
                    });
                }
            }
        }

        private void RenderStatsTab()
        {
            var mm = MoneyManager.Instance;
            if (mm == null) return;

            MakeTitle("Statistiques de l'Entreprise");

            var lines = new List<string>
            {
                $"<b>Réparations effectuées:</b> {mm.RepairsCompletedCount}",
                $"<b>Argent gagné:</b> {Format(mm.Money)}",
                $"<b>Clients servis:</b> {mm.ClientsServesCount}",
                $"<b>Réputation:</b> {mm.Reputation:F1}",
                $"<b>Niveau:</b> {mm.Level}",
                $"<b>XP:</b> {mm.XP}",
                $"<b>Employés:</b> {mm.EmployeesCount}",
                $"<b>Niveau de magasin:</b> {ProgressionManager.Instance?.CurrentShopLevel?.name ?? "N/A"}",
            };

            var pm = ProgressionManager.Instance;
            if (pm != null)
            {
                lines.Add($"<b>Établis achetés:</b> {pm.GetWorkbenchCount()}");
                lines.Add($"<b>Formations suivies:</b> {pm.GetCompletedTraining().Count}");
                lines.Add($"<b>Recherches terminées:</b> {pm.content?.researchProjects.FindAll(r => pm.IsResearchCompleted(r.id)).Count ?? 0}");
            }

            float y = 80;
            foreach (var line in lines)
            {
                var label = MakeLabel(contentArea, "Stat", new Vector2(10, -y - 25), new Vector2(400, 25));
                label.text = line;
                label.fontSize = 14;
                label.alignment = TextAlignmentOptions.Left;
                y += 30;
            }
        }

        #endregion

        #region Helpers

        private void RenderPurchasableItem(string id, string name, string desc, double cost, bool canBuy, bool owned,
            Action purchaseAction, ref float y, float speedBonus, float qualityBonus)
        {
            var entry = CreateBaseEntry(id, contentArea, y, 70);
            y += 75;

            var nameText = entry.transform.Find("Name").GetComponent<TextMeshProUGUI>();
            nameText.text = owned
                ? $"<b>{name}</b> <color=#4ADE80>POSSÉDÉ</color>"
                : $"<b>{name}</b>";

            var descText = entry.transform.Find("Desc").GetComponent<TextMeshProUGUI>();
            string bonus = "";
            if (speedBonus > 0) bonus += $"Vitesse +{speedBonus * 100:F0}% ";
            if (qualityBonus > 0) bonus += $"Qualité +{qualityBonus * 100:F0}%";
            descText.text = $"{desc}\n<color=#FFD700>{bonus}</color>";

            if (!owned)
            {
                var costLabel = CreateCostLabel(entry, cost, !canBuy);
                CreateBuyButton(entry, "Acheter", canBuy, () =>
                {
                    purchaseAction();
                    Refresh();
                });
            }
        }

        private GameObject CreateBaseEntry(string id, GameObject parent, float y, float height)
        {
            var go = new GameObject($"Entry_{id}", typeof(RectTransform));
            go.transform.SetParent(parent.transform, false);
            var rt = go.GetComponent<RectTransform>();
            rt.anchorMin = new Vector2(0, 1);
            rt.anchorMax = new Vector2(0, 1);
            rt.sizeDelta = new Vector2(860, height - 5);
            rt.anchoredPosition = new Vector2(10, -y);

            var bg = go.AddComponent<Image>();
            bg.color = new Color(0.12f, 0.12f, 0.14f);

            var nameText = MakeLabel(go, "Name", new Vector2(10, height - 25), new Vector2(350, 22));
            nameText.fontSize = 13;
            nameText.alignment = TextAlignmentOptions.Left;

            var descText = MakeLabel(go, "Desc", new Vector2(10, 5), new Vector2(450, height - 35));
            descText.fontSize = 10;
            descText.color = new Color(0.7f, 0.7f, 0.7f);
            descText.alignment = TextAlignmentOptions.Left;

            return go;
        }

        private TextMeshProUGUI CreateCostLabel(GameObject parent, double cost, bool locked)
        {
            var label = MakeLabel(parent, "Cost", new Vector2(470, 20), new Vector2(150, 25));
            label.text = Format(cost);
            label.fontSize = 12;
            label.color = locked ? new Color(1f, 0.3f, 0.3f) : Color.white;
            label.alignment = TextAlignmentOptions.Left;
            return label;
        }

        private void CreateBuyButton(GameObject parent, string text, bool interactable, Action onClick)
        {
            var btnGo = new GameObject("BuyBtn", typeof(RectTransform));
            btnGo.transform.SetParent(parent.transform, false);
            var btnRt = btnGo.GetComponent<RectTransform>();
            btnRt.anchorMin = new Vector2(1, 0);
            btnRt.anchorMax = new Vector2(1, 1);
            btnRt.offsetMin = new Vector2(-100, 5);
            btnRt.offsetMax = new Vector2(-10, -5);

            var btnImg = btnGo.AddComponent<Image>();
            btnImg.color = interactable ? new Color(0.2f, 0.6f, 0.9f) : new Color(0.3f, 0.3f, 0.3f);

            var btn = btnGo.AddComponent<Button>();
            btn.interactable = interactable;

            var btnText = MakeLabel(btnGo, "Label", new Vector2(0, 0), new Vector2(90, 60));
            btnText.text = text;
            btnText.fontSize = 11;
            btnText.alignment = TextAlignmentOptions.Center;
            btnText.color = Color.white;

            btn.onClick.AddListener(() => onClick());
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

        private void MakeTitle(string text)
        {
            var label = MakeLabel(contentArea, "Title", new Vector2(10, -5), new Vector2(600, 30));
            label.text = $"<b>{text}</b>";
            label.fontSize = 18;
            label.alignment = TextAlignmentOptions.Left;
        }

        private void MakeDesc(string text)
        {
            var label = MakeLabel(contentArea, "Desc", new Vector2(10, -30), new Vector2(800, 20));
            label.text = text;
            label.fontSize = 11;
            label.color = new Color(0.6f, 0.6f, 0.6f);
            label.alignment = TextAlignmentOptions.Left;
        }

        private void MakeBigLabel(string text)
        {
            var label = MakeLabel(contentArea, "Info", new Vector2(10, -50), new Vector2(800, 30));
            label.text = text;
            label.fontSize = 16;
            label.alignment = TextAlignmentOptions.Left;
        }

        private static string Format(double v)
        {
            if (v >= 1000000) return $"{v / 1000000:F1}M\u20AC";
            if (v >= 1000) return $"{v / 1000:F1}K\u20AC";
            return $"{v:F0}\u20AC";
        }

        #endregion
    }
}

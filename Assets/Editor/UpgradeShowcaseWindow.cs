using System.Collections.Generic;
using UnityEditor;
using UnityEngine;
using ElectronicsRepairTycoon.Data;

public class UpgradeShowcaseWindow : EditorWindow
{
    private class StepEntry
    {
        public string id;
        public string title;
        public string[] infoLines;
        public WorkbenchDef benchDef;
        public bool isBenchStep;
    }

    private class ChainEntry
    {
        public string title;
        public bool isBenchChain;
        public List<StepEntry> steps = new List<StepEntry>();
    }

    private readonly List<ChainEntry> chains = new List<ChainEntry>();
    private Vector2 scrollPos;
    private int selectedChainIndex = -1;
    private int selectedStepIndex = -1;

    private Color editColor = new Color(0.55f, 0.5f, 0.42f);
    private bool editDrawer = true;
    private bool editLamp;
    private bool editMonitor;
    private bool editShelf;

    private GUIStyle selectedStepStyle;
    private GUIStyle normalStepStyle;

    [MenuItem("Tools/Upgrades/Scène Upgrade")]
    public static void Open()
    {
        GetWindow<UpgradeShowcaseWindow>("Upgrade Showcase");
    }

    private void OnEnable()
    {
        minSize = new Vector2(560, 420);
        selectedStepStyle = new GUIStyle(EditorStyles.miniButton);
        selectedStepStyle.normal.textColor = Color.white;
        selectedStepStyle.normal.background = MakeTexture(new Color(0.15f, 0.45f, 0.7f));
        normalStepStyle = new GUIStyle(EditorStyles.miniButton);
        RebuildChains();
    }

    private void OnGUI()
    {
        if (chains.Count == 0) RebuildChains();

        EditorGUILayout.BeginHorizontal(EditorStyles.toolbar);
        if (GUILayout.Button("Actualiser les données", EditorStyles.toolbarButton))
            RebuildChains();
        EditorGUILayout.EndHorizontal();

        EditorGUILayout.BeginHorizontal();
        DrawStepList();
        DrawDetails();
        EditorGUILayout.EndHorizontal();

        GUILayout.FlexibleSpace();
        EditorGUILayout.BeginHorizontal();
        if (GUILayout.Button("Régénérer la scène upgrade"))
            UpgradeShowcaseBaker.RegenerateScene();
        if (GUILayout.Button("Sauvegarder la scène"))
            UpgradeShowcaseBaker.SaveShowcase();
        EditorGUILayout.EndHorizontal();
    }

    private void DrawStepList()
    {
        EditorGUILayout.BeginVertical(GUILayout.Width(280));
        EditorGUILayout.LabelField("Chaînes d'amélioration", EditorStyles.boldLabel);
        scrollPos = EditorGUILayout.BeginScrollView(scrollPos);
        for (int c = 0; c < chains.Count; c++)
        {
            EditorGUILayout.LabelField(chains[c].title, EditorStyles.boldLabel);
            for (int s = 0; s < chains[c].steps.Count; s++)
            {
                bool selected = c == selectedChainIndex && s == selectedStepIndex;
                var style = selected ? selectedStepStyle : normalStepStyle;
                if (GUILayout.Button(chains[c].steps[s].title, style))
                    SelectStep(c, s);
            }
            EditorGUILayout.Space(4);
        }
        EditorGUILayout.EndScrollView();
        EditorGUILayout.EndVertical();
    }

    private void DrawDetails()
    {
        EditorGUILayout.BeginVertical();
        var step = GetSelectedStep();
        if (step == null)
        {
            EditorGUILayout.HelpBox("Sélectionnez une étape dans la liste de gauche.", MessageType.Info);
            EditorGUILayout.EndVertical();
            return;
        }

        EditorGUILayout.LabelField(step.title, EditorStyles.boldLabel);
        foreach (var line in step.infoLines)
            EditorGUILayout.LabelField("• " + line);

        if (step.isBenchStep)
        {
            EditorGUILayout.Space(10);
            EditorGUILayout.LabelField("Modèle d'établi", EditorStyles.boldLabel);
            editColor = EditorGUILayout.ColorField("Couleur du plan de travail", editColor);
            editDrawer = EditorGUILayout.Toggle("Tiroir", editDrawer);
            editLamp = EditorGUILayout.Toggle("Lampe", editLamp);
            editMonitor = EditorGUILayout.Toggle("Écran", editMonitor);
            editShelf = EditorGUILayout.Toggle("Étagère à outils", editShelf);

            EditorGUILayout.Space(6);
            EditorGUILayout.BeginHorizontal();
            if (GUILayout.Button("Appliquer au showcase"))
                ApplyWorkbenchOverride();
            if (GUILayout.Button("Réinitialiser"))
                ResetWorkbenchOverride();
            EditorGUILayout.EndHorizontal();
        }
        else
        {
            EditorGUILayout.Space(10);
            EditorGUILayout.HelpBox("Chaîne informative : les valeurs viennent de ProgressionContent.CreateDefault().", MessageType.None);
        }

        EditorGUILayout.EndVertical();
    }

    private void SelectStep(int c, int s)
    {
        selectedChainIndex = c;
        selectedStepIndex = s;

        var step = chains[c].steps[s];
        if (step.isBenchStep)
        {
            var overrideData = GetOverrideFor(step.id);
            if (overrideData != null)
            {
                editColor = overrideData.tierColor;
                editDrawer = overrideData.showDrawer;
                editLamp = overrideData.showLamp;
                editMonitor = overrideData.showMonitor;
                editShelf = overrideData.showToolShelf;
            }
            else
            {
                editColor = step.benchDef != null ? step.benchDef.tierColor : new Color(0.55f, 0.5f, 0.42f);
                editDrawer = true;
                editLamp = false;
                editMonitor = false;
                editShelf = false;
            }
        }
        Repaint();
    }

    private void ApplyWorkbenchOverride()
    {
        var step = GetSelectedStep();
        if (step == null || !step.isBenchStep) return;

        var config = UpgradeVisualConfig.Load();
        if (config == null)
            config = UpgradeShowcaseBaker.EnsureConfigAsset();
        if (config == null) return;

        var overrideData = config.GetOrCreateWorkbenchOverride(step.id);
        overrideData.tierColor = editColor;
        overrideData.showDrawer = editDrawer;
        overrideData.showLamp = editLamp;
        overrideData.showMonitor = editMonitor;
        overrideData.showToolShelf = editShelf;

        EditorUtility.SetDirty(config);
        AssetDatabase.SaveAssets();
        UpgradeVisualConfig.ClearCache();
        UpgradeShowcaseBaker.RefreshWorkbenchStep(step.id);
        Debug.Log("[Dbg][Upgrade] Override appliqué : " + step.id);
    }

    private void ResetWorkbenchOverride()
    {
        var step = GetSelectedStep();
        if (step == null || !step.isBenchStep) return;

        editColor = step.benchDef != null ? step.benchDef.tierColor : new Color(0.55f, 0.5f, 0.42f);
        editDrawer = true;
        editLamp = false;
        editMonitor = false;
        editShelf = false;
        ApplyWorkbenchOverride();
    }

    private StepEntry GetSelectedStep()
    {
        if (selectedChainIndex < 0 || selectedChainIndex >= chains.Count) return null;
        var chain = chains[selectedChainIndex];
        if (selectedStepIndex < 0 || selectedStepIndex >= chain.steps.Count) return null;
        return chain.steps[selectedStepIndex];
    }

    private static WorkbenchVisualOverride GetOverrideFor(string tierId)
    {
        var config = UpgradeVisualConfig.Load();
        return config != null ? config.GetWorkbenchOverride(tierId) : null;
    }

    private void RebuildChains()
    {
        chains.Clear();
        selectedChainIndex = -1;
        selectedStepIndex = -1;

        var content = ProgressionContent.CreateDefault();

        var benchChain = new ChainEntry { title = "ÉTABLIS", isBenchChain = true };
        for (int i = 0; i < content.workbenchTiers.Count; i++)
        {
            var tier = content.workbenchTiers[i];
            benchChain.steps.Add(new StepEntry
            {
                id = tier.id,
                title = "Niveau " + (i + 1) + " — " + tier.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(tier.cost),
                    "Vitesse : x" + tier.speedMultiplier + " · Qualité : x" + tier.qualityMultiplier
                },
                benchDef = tier,
                isBenchStep = true
            });
        }
        chains.Add(benchChain);

        var shopChain = new ChainEntry { title = "BOUTIQUE" };
        for (int i = 0; i < content.shopLevels.Count; i++)
        {
            var def = content.shopLevels[i];
            shopChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = "Niveau " + (i + 1) + " — " + def.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.cost),
                    "Réputation : " + def.reputationRequired,
                    "Établis : " + def.maxWorkbenches + " · Techs : " + def.maxTechnicians,
                    "Caissiers : " + def.maxCashiers + " · Sièges : " + def.waitingSeatCount
                }
            });
        }
        chains.Add(shopChain);

        var techChain = new ChainEntry { title = "EMPLOYÉS — TECHNICIENS" };
        for (int i = 0; i < content.technicianRoles.Count; i++)
        {
            var def = content.technicianRoles[i];
            string promo = string.IsNullOrEmpty(def.promoteFromId)
                ? "Embauchable · " + FormatMoney(def.hiringCost)
                : "Promotion · " + FormatMoney(def.promotionCost);
            techChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.roleName,
                infoLines = new[]
                {
                    promo,
                    "Salaire : " + FormatMoney(def.dailyWage) + "/j",
                    "Vitesse : x" + def.baseSpeed + " · Qualité : x" + def.baseQuality,
                    "Spécialité : " + def.specialization
                }
            });
        }
        chains.Add(techChain);

        var cashierChain = new ChainEntry { title = "EMPLOYÉS — CAISSIERS" };
        for (int i = 0; i < content.cashierRoles.Count; i++)
        {
            var def = content.cashierRoles[i];
            string promo = string.IsNullOrEmpty(def.promoteFromId)
                ? "Embauchable · " + FormatMoney(def.hiringCost)
                : "Promotion · " + FormatMoney(def.promotionCost);
            cashierChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.roleName,
                infoLines = new[]
                {
                    promo,
                    "Salaire : " + FormatMoney(def.dailyWage) + "/j",
                    "Prise en charge : x" + def.intakeSpeed,
                    "Bonus téléphone : +" + def.phoneBonus
                }
            });
        }
        chains.Add(cashierChain);

        var deskChain = new ChainEntry { title = "CAISSE" };
        for (int i = 0; i < content.cashDeskLevels.Count; i++)
        {
            var def = content.cashDeskLevels[i];
            deskChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = "Niveau " + (i + 1) + " — " + def.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.cost),
                    "Réputation : " + def.reputationRequired,
                    "Caissiers : " + def.maxCashiers,
                    "Vitesse de caisse : x" + def.intakeSpeedMultiplier
                }
            });
        }
        chains.Add(deskChain);

        var trainingChain = new ChainEntry { title = "FORMATIONS" };
        for (int i = 0; i < content.trainingCourses.Count; i++)
        {
            var def = content.trainingCourses[i];
            trainingChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.cost),
                    "Vitesse : +" + Percent(def.speedBonus) + " · Qualité : +" + Percent(def.qualityBonus),
                    "Durée : " + def.durationDays + "j",
                    "Prérequis : " + (def.requiredTrainingIds != null && def.requiredTrainingIds.Length > 0 ? string.Join(", ", def.requiredTrainingIds) : "Aucun")
                }
            });
        }
        chains.Add(trainingChain);

        var toolChain = new ChainEntry { title = "OUTILS" };
        for (int i = 0; i < content.tools.Count; i++)
        {
            var def = content.tools[i];
            toolChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.cost),
                    "Vitesse : +" + Percent(def.speedBonus) + " · Qualité : +" + Percent(def.qualityBonus),
                    "Prérequis : " + (def.requiredUpgradeIds != null && def.requiredUpgradeIds.Length > 0 ? string.Join(", ", def.requiredUpgradeIds) : "Aucun")
                }
            });
        }
        chains.Add(toolChain);

        var machineChain = new ChainEntry { title = "MACHINES" };
        for (int i = 0; i < content.machines.Count; i++)
        {
            var def = content.machines[i];
            machineChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.name,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.cost),
                    "Vitesse : +" + Percent(def.speedBonus) + " · Qualité : +" + Percent(def.qualityBonus)
                }
            });
        }
        chains.Add(machineChain);

        var roomChain = new ChainEntry { title = "PIÈCES" };
        for (int i = 0; i < content.rooms.Count; i++)
        {
            var def = content.rooms[i];
            roomChain.steps.Add(new StepEntry
            {
                id = def.id,
                title = def.displayName,
                infoLines = new[]
                {
                    "Coût : " + FormatMoney(def.unlockCost),
                    "Niveau boutique : " + def.unlockShopLevel + " · Réputation : " + def.reputationRequired,
                    "Taille : " + def.size.x + " x " + def.size.z
                }
            });
        }
        chains.Add(roomChain);
    }

    private static string FormatMoney(double v)
    {
        if (v >= 1000000) return $"{v / 1000000:F1}M\u20AC";
        if (v >= 1000) return $"{v / 1000:F1}K\u20AC";
        return $"{v:F0}\u20AC";
    }

    private static string Percent(float f)
    {
        return (f * 100f).ToString("0");
    }

    private static Texture2D MakeTexture(Color color)
    {
        var tex = new Texture2D(1, 1);
        tex.SetPixel(0, 0, color);
        tex.Apply();
        return tex;
    }
}

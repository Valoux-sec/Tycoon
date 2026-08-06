using UnityEngine;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Utils;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopProgressionVisuals : MonoBehaviour
    {
        private const string RootName = "WorkshopProgressionVisuals";
        private WorkshopOperationsSystem subscribedOperations;
        private Transform displayRoot;
        private Renderer badgeRenderer;
        private TMPro.TextMeshPro label;
        private int shownPrestigeLevel = -1;
        private int shownMilestoneCount = -1;
        private int shownBadgeCount = -1;
        private float pulseUntil;
        private Vector3 baseScale = Vector3.one;

        private void Start()
        {
            EnsureDisplay();
            BindOperations();
            RefreshDisplay();
        }

        private void Update()
        {
            BindOperations();
            if (displayRoot == null) return;

            float pulse = Time.time < pulseUntil
                ? 1f + Mathf.Sin(Time.time * 10f) * 0.08f
                : 1f;
            displayRoot.localScale = baseScale * pulse;
        }

        private void OnDestroy()
        {
            UnbindOperations();
        }

        private void BindOperations()
        {
            var operations = WorkshopOperationsSystem.Instance;
            if (operations == null || subscribedOperations == operations) return;
            UnbindOperations();
            subscribedOperations = operations;
            subscribedOperations.OnMilestoneUnlocked += OnMilestoneUnlocked;
            subscribedOperations.OnBadgeUnlocked += OnBadgeUnlocked;
            subscribedOperations.OnOperationsChanged += RefreshDisplay;
        }

        private void UnbindOperations()
        {
            if (subscribedOperations == null) return;
            subscribedOperations.OnMilestoneUnlocked -= OnMilestoneUnlocked;
            subscribedOperations.OnBadgeUnlocked -= OnBadgeUnlocked;
            subscribedOperations.OnOperationsChanged -= RefreshDisplay;
            subscribedOperations = null;
        }

        private void EnsureDisplay()
        {
            var existing = GameObject.Find(RootName);
            if (existing != null)
            {
                displayRoot = existing.transform;
                badgeRenderer = existing.GetComponentInChildren<Renderer>();
                label = existing.GetComponentInChildren<TMPro.TextMeshPro>();
                baseScale = displayRoot.localScale;
                return;
            }

            var anchor = GameObject.Find("CounterDesk") ?? GameObject.Find("RepairBenchVisual");
            if (anchor == null) return;

            var root = new GameObject(RootName);
            root.transform.SetParent(anchor.transform, false);
            root.transform.localPosition = new Vector3(0f, 1.7f, 0f);
            root.transform.localScale = Vector3.one * 0.7f;
            displayRoot = root.transform;
            baseScale = root.transform.localScale;

            var badge = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            badge.name = "ProgressionBadge";
            badge.transform.SetParent(root.transform, false);
            badge.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            badge.transform.localScale = new Vector3(0.8f, 0.08f, 0.8f);
            badgeRenderer = badge.GetComponent<Renderer>();
            badgeRenderer.material = ModelGenerator.NewMat(new Color(0.2f, 0.6f, 0.9f), 0.65f);
            Destroy(badge.GetComponent<Collider>());

            var textObject = new GameObject("ProgressionBadgeLabel", typeof(TMPro.TextMeshPro));
            textObject.transform.SetParent(root.transform, false);
            textObject.transform.localPosition = new Vector3(0f, 0.1f, -0.05f);
            textObject.transform.localRotation = Quaternion.Euler(90f, 0f, 0f);
            textObject.transform.localScale = Vector3.one * 0.18f;
            label = textObject.GetComponent<TMPro.TextMeshPro>();
            label.alignment = TMPro.TextAlignmentOptions.Center;
            label.fontSize = 3f;
            label.color = Color.white;
            label.text = "ATELIER";
        }

        private void RefreshDisplay()
        {
            if (displayRoot == null || WorkshopOperationsSystem.Instance == null) return;
            var operations = WorkshopOperationsSystem.Instance;
            int prestige = operations.PrestigeLevel;
            int milestones = operations.MilestoneCount;
            int badges = operations.BadgeCount;
            if (prestige == shownPrestigeLevel && milestones == shownMilestoneCount && badges == shownBadgeCount)
                return;

            shownPrestigeLevel = prestige;
            shownMilestoneCount = milestones;
            shownBadgeCount = badges;
            Color color = Color.Lerp(new Color(0.2f, 0.6f, 0.9f), new Color(1f, 0.65f, 0.15f), prestige / 5f);
            if (badgeRenderer != null) badgeRenderer.material.color = color;
            if (label != null) label.text = $"P{prestige} · {badges}★";
            displayRoot.localScale = baseScale * (1f + Mathf.Min(0.25f, milestones * 0.01f));
        }

        private void OnMilestoneUnlocked(string milestoneId)
        {
            pulseUntil = Time.time + 2f;
            RefreshDisplay();
        }

        private void OnBadgeUnlocked(string badgeId)
        {
            pulseUntil = Time.time + 2f;
            RefreshDisplay();
        }
    }
}

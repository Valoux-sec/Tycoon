using UnityEngine;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;

namespace ElectronicsRepairTycoon.Systems
{
    public class WorkshopFeedback : MonoBehaviour
    {
        private AudioSource audioSource;
        private AudioClip successClip;
        private AudioClip deliveryClip;
        private AudioClip warningClip;
        private WorkshopOperationsSystem subscribedOperations;
        private string message;
        private float messageUntil;
        private GUIStyle style;
        private GUIStyle boxStyle;
        private GUIStyle badgeStyle;

        private void Awake()
        {
            audioSource = gameObject.AddComponent<AudioSource>();
            audioSource.playOnAwake = false;
            successClip = CreateTone("FeedbackSuccess", 880f, 0.16f);
            deliveryClip = CreateTone("FeedbackDelivery", 620f, 0.14f);
            warningClip = CreateTone("FeedbackWarning", 240f, 0.2f);
        }

        private void Start()
        {
            Building.OnAnyRepairCompleted += OnRepairCompleted;
            Building.OnAnyRepairStarted += OnRepairStarted;
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnContractCompleted += OnContractCompleted;
                ProgressionManager.Instance.OnContractExpired += OnContractExpired;
            }
            BindOperations();
        }

        private void OnDestroy()
        {
            Building.OnAnyRepairCompleted -= OnRepairCompleted;
            Building.OnAnyRepairStarted -= OnRepairStarted;
            if (ProgressionManager.Instance != null)
            {
                ProgressionManager.Instance.OnContractCompleted -= OnContractCompleted;
                ProgressionManager.Instance.OnContractExpired -= OnContractExpired;
            }
            UnbindOperations();
        }

        private void Update()
        {
            BindOperations();
        }

        private void BindOperations()
        {
            var operations = WorkshopOperationsSystem.Instance;
            if (operations == null || subscribedOperations == operations) return;
            UnbindOperations();
            subscribedOperations = operations;
            subscribedOperations.OnReviewReceived += OnReviewReceived;
            subscribedOperations.OnWarrantyClaim += OnWarrantyClaim;
            subscribedOperations.OnMarketEventStarted += OnMarketEventStarted;
            subscribedOperations.OnCertificationUnlocked += OnCertificationUnlocked;
            subscribedOperations.OnObjectiveCompleted += OnObjectiveCompleted;
            subscribedOperations.OnMilestoneUnlocked += OnMilestoneUnlocked;
            subscribedOperations.OnBadgeUnlocked += OnBadgeUnlocked;
            subscribedOperations.OnOfflineSummaryReady += OnOfflineSummaryReady;
        }

        private void UnbindOperations()
        {
            if (subscribedOperations == null) return;
            subscribedOperations.OnReviewReceived -= OnReviewReceived;
            subscribedOperations.OnWarrantyClaim -= OnWarrantyClaim;
            subscribedOperations.OnMarketEventStarted -= OnMarketEventStarted;
            subscribedOperations.OnCertificationUnlocked -= OnCertificationUnlocked;
            subscribedOperations.OnObjectiveCompleted -= OnObjectiveCompleted;
            subscribedOperations.OnMilestoneUnlocked -= OnMilestoneUnlocked;
            subscribedOperations.OnBadgeUnlocked -= OnBadgeUnlocked;
            subscribedOperations.OnOfflineSummaryReady -= OnOfflineSummaryReady;
            subscribedOperations = null;
        }

        private void OnRepairStarted(Building bench)
        {
            var job = bench != null ? bench.ActiveJob : null;
            if (job == null) return;
            Show($"Devis accepté · {job.quotedPrice:F0} € · {job.diagnosticSummary}", deliveryClip);
        }

        private void OnRepairCompleted(Building bench)
        {
            Show($"Réparation terminée · +{bench.LastCompletedPayout:F0} €", successClip);
        }

        private void OnContractCompleted(string contractId)
        {
            Show($"Contrat terminé · {contractId}", successClip);
        }

        private void OnContractExpired(string contractId)
        {
            Show($"Contrat expiré · {contractId}", warningClip);
        }

        private void OnReviewReceived(string rating)
        {
            Show($"Nouvel avis client · {rating}", successClip);
        }

        private void OnWarrantyClaim(string text)
        {
            Show(text, warningClip);
        }

        private void OnMarketEventStarted(string eventId)
        {
            Show($"Demande exceptionnelle · {eventId}", deliveryClip);
        }

        private void OnCertificationUnlocked(string certificationId)
        {
            Show($"Certification obtenue · {certificationId}", successClip);
        }

        private void OnObjectiveCompleted(string objectiveId)
        {
            Show($"Objectif terminé · +150 €", successClip);
        }

        private void OnMilestoneUnlocked(string milestoneId)
        {
            Show($"Jalon débloqué · {milestoneId}", successClip);
        }

        private void OnBadgeUnlocked(string badgeId)
        {
            Show($"Badge obtenu · {badgeId}", successClip);
        }

        private void OnOfflineSummaryReady(string summary)
        {
            Show($"Retour à l'atelier · {summary}", deliveryClip);
        }

        public void ShowWarning(string text)
        {
            Show(text, warningClip);
        }

        private void Show(string text, AudioClip clip)
        {
            message = text;
            messageUntil = Time.unscaledTime + 3f;
            if (audioSource != null && clip != null)
                audioSource.PlayOneShot(clip);
        }

        private void OnGUI()
        {
            if (string.IsNullOrEmpty(message) || Time.unscaledTime >= messageUntil)
                return;

            if (style == null)
            {
                style = new GUIStyle(GUI.skin.label)
                {
                    alignment = TextAnchor.MiddleLeft,
                    fontSize = Mathf.Max(14, Mathf.RoundToInt(Screen.height * 0.022f)),
                    fontStyle = FontStyle.Bold,
                    padding = new RectOffset(70, 20, 0, 0)
                };
                boxStyle = new GUIStyle(GUI.skin.box);
                badgeStyle = new GUIStyle(GUI.skin.label)
                {
                    alignment = TextAnchor.MiddleCenter,
                    fontSize = Mathf.Max(10, Mathf.RoundToInt(Screen.height * 0.014f)),
                    fontStyle = FontStyle.Bold
                };
            }

            float width = Mathf.Min(Screen.width * 0.72f, 720f);
            float height = 56f;
            var box = new Rect((Screen.width - width) * 0.5f, 76f, width, height);
            GUI.color = new Color(0f, 0f, 0f, 0.28f);
            GUI.Box(new Rect(box.x + 0f, box.y + 4f, box.width, box.height), GUIContent.none, boxStyle);
            GUI.color = new Color(0.035f, 0.055f, 0.075f, 0.97f);
            GUI.Box(box, GUIContent.none, boxStyle);
            GUI.color = new Color(0.98f, 0.68f, 0.20f, 1f);
            GUI.DrawTexture(new Rect(box.x, box.y, 6f, box.height), Texture2D.whiteTexture);
            GUI.color = new Color(0.18f, 0.62f, 0.82f, 1f);
            GUI.DrawTexture(new Rect(box.x + 6f, box.y, box.width - 6f, 2f), Texture2D.whiteTexture);
            GUI.color = new Color(0.98f, 0.68f, 0.20f, 1f);
            GUI.Label(new Rect(box.x + 14f, box.y + 7f, 42f, 20f), "INFO", badgeStyle);
            GUI.color = Color.white;
            GUI.Label(box, message, style);
        }

        private static AudioClip CreateTone(string clipName, float frequency, float duration)
        {
            int sampleRate = 22050;
            int sampleCount = Mathf.Max(1, Mathf.RoundToInt(sampleRate * duration));
            var clip = AudioClip.Create(clipName, sampleCount, 1, sampleRate, false);
            var samples = new float[sampleCount];
            for (int i = 0; i < sampleCount; i++)
            {
                float envelope = 1f - i / (float)sampleCount;
                samples[i] = Mathf.Sin(2f * Mathf.PI * frequency * i / sampleRate) * envelope * 0.18f;
            }
            clip.SetData(samples, 0);
            return clip;
        }
    }
}

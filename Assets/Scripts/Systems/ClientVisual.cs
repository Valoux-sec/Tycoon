using UnityEngine;
using System.Collections;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Managers;
using ElectronicsRepairTycoon.Buildings;

namespace ElectronicsRepairTycoon.Systems
{
    public enum ClientVisualState
    {
        Walking,
        Waiting,
        Repairing,
        Leaving
    }

    public class ClientVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.0f;
        [SerializeField] private float fadeOutDuration = 0.5f;
        [SerializeField] private float patienceThreshold = 0.3f;

        private string customerId;
        private ClientVisualState currentState = ClientVisualState.Walking;
        private Vector3 targetDestination;
        private bool isDestroying = false;
        private CharacterAnimator3D animator;
        private Renderer objectRenderer;

        public string CustomerId => customerId;
        public ClientVisualState CurrentState => currentState;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        private void Awake()
        {
            objectRenderer = GetComponent<Renderer>();
        }

        public void Initialize(string customerId, Vector3 spawnPos)
        {
            this.customerId = customerId;
            transform.position = spawnPos;

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            if (ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance != null)
                SetDestination(ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance.counterPoint.position, ClientVisualState.Walking);
        }

        private void Update()
        {
            if (isDestroying) return;

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            if (Vector3.Distance(transform.position, targetDestination) < 0.1f)
            {
                OnArrivedAtDestination();
            }

            UpdatePatienceVisuals();
        }

        private void SetDestination(Vector3 dest, ClientVisualState nextState)
        {
            targetDestination = dest;
            SetAnimState(nextState);
        }

        private void SetAnimState(ClientVisualState visState)
        {
            currentState = visState;
            if (animator == null) return;

            switch (visState)
            {
                case ClientVisualState.Walking:
                case ClientVisualState.Leaving:
                    animator.State = CharAnimState.Walk;
                    break;
                case ClientVisualState.Waiting:
                    animator.State = CharAnimState.Idle;
                    break;
                case ClientVisualState.Repairing:
                    animator.State = CharAnimState.Idle;
                    break;
            }
        }

        private void OnArrivedAtDestination()
        {
            if (currentState == ClientVisualState.Walking)
            {
                int queueIndex = GetQueueIndex();
                Transform seat = null;
                if (queueIndex >= 0 && ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance != null)
                    seat = ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance.GetWaitingSeat(queueIndex);
                if (seat != null)
                    SetDestination(seat.position, ClientVisualState.Waiting);
                else
                    SetDestination(transform.position, ClientVisualState.Waiting);
            }
            else if (currentState == ClientVisualState.Leaving)
            {
                isDestroying = true;
                StartCoroutine(FadeOutAndDestroy());
            }
        }

        private System.Collections.IEnumerator FadeOutAndDestroy()
        {
            float fadeSpeed = 1.0f / fadeOutDuration;
            Color originalColor = objectRenderer != null ? objectRenderer.material.color : Color.white;
            
            while (objectRenderer != null && objectRenderer.material.color.a > 0)
            {
                Color newColor = originalColor;
                newColor.a -= fadeSpeed * Time.deltaTime;
                if (objectRenderer != null && objectRenderer.material != null)
                    objectRenderer.material.color = newColor;
                yield return null;
            }
            
            if (objectRenderer != null && objectRenderer.material != null)
            {
                objectRenderer.material.color = originalColor;
            }
            
            Destroy(gameObject);
        }

        private int GetQueueIndex()
        {
            if (CustomerManager.Instance == null) return -1;
            var list = CustomerManager.Instance.GetActiveCustomers();
            return list.FindIndex(c => c.id == customerId);
        }

        private void UpdatePatienceVisuals()
        {
            if (CustomerManager.Instance == null) return;
            var customer = CustomerManager.Instance.GetCustomerById(customerId);

            if (customer != null)
            {
                if (currentState == ClientVisualState.Waiting || currentState == ClientVisualState.Repairing)
                {
                    float t = customer.satisfaction;
                    if (t < patienceThreshold && animator != null)
                        animator.State = CharAnimState.Idle;
                }
            }
            else
            {
                if (currentState != ClientVisualState.Leaving && ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance != null)
                {
                    // Clients leave through bottom wall (Wall_Bottom) and fade out
                    SetDestination(ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance.entrancePoint.position, ClientVisualState.Leaving);
                }
            }
        }

        public void LeaveShop()
        {
            if (ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance != null)
                SetDestination(ElectronicsRepairTycoon.Buildings.WorkshopLayout.Instance.entrancePoint.position, ClientVisualState.Leaving);
        }
    }
}

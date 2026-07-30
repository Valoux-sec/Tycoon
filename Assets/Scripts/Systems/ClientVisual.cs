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
        private bool hasArrived; // prevents OnArrivedAtDestination re-entry
        private CharacterAnimator3D animator;
        private Renderer[] childRenderers;
        private Transform occupiedSeat; // which seat the client is sitting on

        public string CustomerId => customerId;
        public ClientVisualState CurrentState => currentState;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
        }

        private void Awake()
        {
            childRenderers = GetComponentsInChildren<Renderer>(true);
        }

        public void Initialize(string customerId, Vector3 spawnPos)
        {
            this.customerId = customerId;
            transform.position = spawnPos;

            if (animator == null)
                animator = GetComponentInChildren<CharacterAnimator3D>();

            if (WorkshopLayout.Instance != null)
                SetDestination(WorkshopLayout.Instance.counterPoint.position, ClientVisualState.Walking);
        }

        private void Update()
        {
            if (isDestroying) return;

            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            float dist = Vector3.Distance(transform.position, targetDestination);
            if (dist < 0.1f && !hasArrived)
            {
                hasArrived = true;
                OnArrivedAtDestination();
            }
            else if (dist >= 0.1f)
            {
                hasArrived = false;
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
                    animator.State = CharAnimState.Sit;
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
                Transform seat = null;
                if (WorkshopLayout.Instance != null)
                    seat = WorkshopLayout.Instance.OccupyNextFreeSeat();
                if (seat != null)
                {
                    occupiedSeat = seat;
                    // Stand in front of the chair, not on top of it
                    // Stand in front of the chair (Z+ direction), not on top of it
                    Vector3 seatFront = seat.position + new Vector3(0, 0, 0.8f);
                    SetDestination(seatFront, ClientVisualState.Waiting);
                }
                else
                    SetDestination(transform.position, ClientVisualState.Waiting);
            }
            else if (currentState == ClientVisualState.Leaving)
            {
                isDestroying = true;
                // Release the seat so another client can use it
                if (occupiedSeat != null && WorkshopLayout.Instance != null)
                    WorkshopLayout.Instance.ReleaseSeat(occupiedSeat);
                StartCoroutine(FadeOutAndDestroy());
            }
        }

        private System.Collections.IEnumerator FadeOutAndDestroy()
        {
            float fadeSpeed = 1.0f / fadeOutDuration;
            
            if (childRenderers == null || childRenderers.Length == 0)
            {
                Destroy(gameObject);
                yield break;
            }
            
            // Store original colors for each child renderer
            Color[] originalColors = new Color[childRenderers.Length];
            Material[] instanceMats = new Material[childRenderers.Length];
            for (int i = 0; i < childRenderers.Length; i++)
            {
                if (childRenderers[i] != null)
                {
                    instanceMats[i] = childRenderers[i].material;
                    originalColors[i] = instanceMats[i].color;
                }
            }
            
            while (instanceMats[0] != null && instanceMats[0].color.a > 0)
            {
                for (int i = 0; i < instanceMats.Length; i++)
                {
                    if (instanceMats[i] != null)
                    {
                        Color c = instanceMats[i].color;
                        c.a -= fadeSpeed * Time.deltaTime;
                        instanceMats[i].color = c;
                    }
                }
                yield return null;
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
                        animator.State = CharAnimState.Sit;
                }
            }
            else
            {
                if (currentState != ClientVisualState.Leaving && WorkshopLayout.Instance != null)
                {
                    // Clients leave through bottom wall (Wall_Bottom) and fade out
                    SetDestination(WorkshopLayout.Instance.entrancePoint.position, ClientVisualState.Leaving);
                }
            }
        }

        public void LeaveShop()
        {
            if (WorkshopLayout.Instance != null)
                SetDestination(WorkshopLayout.Instance.entrancePoint.position, ClientVisualState.Leaving);
        }
    }
}

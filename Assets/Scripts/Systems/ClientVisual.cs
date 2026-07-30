using UnityEngine;
using ElectronicsRepairTycoon.Data;
using ElectronicsRepairTycoon.Buildings;
using ElectronicsRepairTycoon.Managers;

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

        private string customerId;
        private ClientVisualState currentState = ClientVisualState.Walking;
        private Vector3 targetDestination;
        private bool isDestroying = false;
        private CharacterAnimator3D animator;

        public string CustomerId => customerId;
        public ClientVisualState CurrentState => currentState;

        public void SetAnimator(CharacterAnimator3D a)
        {
            animator = a;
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
                if (queueIndex >= 0 && WorkshopLayout.Instance != null)
                    seat = WorkshopLayout.Instance.GetWaitingSeat(queueIndex);
                if (seat != null)
                    SetDestination(seat.position, ClientVisualState.Waiting);
                else
                    SetDestination(transform.position, ClientVisualState.Waiting);
            }
            else if (currentState == ClientVisualState.Leaving)
            {
                isDestroying = true;
                Destroy(gameObject);
            }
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
                    if (t < 0.3f && animator != null)
                        animator.State = CharAnimState.Idle;
                }
            }
            else
            {
                if (currentState != ClientVisualState.Leaving && WorkshopLayout.Instance != null)
                {
                    SetDestination(WorkshopLayout.Instance.exitPoint.position, ClientVisualState.Leaving);
                }
            }
        }

        public void LeaveShop()
        {
            if (WorkshopLayout.Instance != null)
                SetDestination(WorkshopLayout.Instance.exitPoint.position, ClientVisualState.Leaving);
        }
    }
}

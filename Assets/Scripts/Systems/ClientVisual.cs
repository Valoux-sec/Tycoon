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

    /// <summary>
    /// Handles the visual representation, movement, and animations of a customer in the shop.
    /// </summary>
    public class ClientVisual : MonoBehaviour
    {
        [Header("State & Config")]
        [SerializeField] private float speed = 3.0f;
        [SerializeField] private UnityEngine.UI.Image patienceIndicator; // Small 3D or UI slider above head
        
        private string customerId;
        private ClientVisualState currentState = ClientVisualState.Walking;
        private Vector3 targetDestination;
        private bool isDestroying = false;

        public string CustomerId => customerId;
        public ClientVisualState CurrentState => currentState;

        public void Initialize(string customerId, Vector3 spawnPos)
        {
            this.customerId = customerId;
            transform.position = spawnPos;
            
            // Move to counter first
            SetDestination(WorkshopLayout.Instance.counterPoint.position, ClientVisualState.Walking);
        }

        private void Update()
        {
            if (isDestroying) return;

            // Simple movement
            float step = speed * Time.deltaTime;
            transform.position = Vector3.MoveTowards(transform.position, targetDestination, step);

            // Check if arrived at destination
            if (Vector3.Distance(transform.position, targetDestination) < 0.1f)
            {
                OnArrivedAtDestination();
            }

            // Update patience slider/visuals above head if present
            UpdatePatienceVisuals();
        }

        private void SetDestination(Vector3 dest, ClientVisualState nextState)
        {
            targetDestination = dest;
            currentState = nextState;
        }

        private void OnArrivedAtDestination()
        {
            if (currentState == ClientVisualState.Walking)
            {
                // If arrived at counter, find seat in waiting area
                int queueIndex = GetQueueIndex();
                if (queueIndex >= 0)
                {
                    Transform seat = WorkshopLayout.Instance.GetWaitingSeat(queueIndex);
                    SetDestination(seat.position, ClientVisualState.Waiting);
                }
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
                // Update slider scale/color above head based on satisfaction (patience)
                if (patienceIndicator != null)
                {
                    patienceIndicator.fillAmount = customer.satisfaction;
                    patienceIndicator.color = Color.Lerp(Color.red, Color.green, customer.satisfaction);
                }
            }
            else
            {
                // Customer is no longer in manager (either completed or timed out), trigger departure
                if (currentState != ClientVisualState.Leaving)
                {
                    SetDestination(WorkshopLayout.Instance.exitPoint.position, ClientVisualState.Leaving);
                }
            }
        }

        /// <summary>
        /// Instructs the client to head towards the exit.
        /// </summary>
        public void LeaveShop()
        {
            SetDestination(WorkshopLayout.Instance.exitPoint.position, ClientVisualState.Leaving);
        }
    }
}
